#!/bin/bash
#
# 基于 P3TERX/Actions-OpenWrt 模板改造
# File name: diy-part1.sh
# Description: RTL9617C OpenWrt DIY script part 1（在 feeds update 之前运行，cwd = openwrt 根目录）
#
# 本仓库（Actions-OpenWrt-RTL9617C）用途：
#   把 crysister/rtl9617c-immortalwrt（默认 master 分支，也兼容 lyq1996/rtl9617c-openwrt refactor）编成固件，内置常用插件组合：
#     - RTL9617C 全套原生 PON / PE / QoS-v2 / FXS / WFO（来自 feeds/rtl9617c）
#     - luci-app-frpc + frpc（官方 luci / packages feed）
#     - MYOS-NEW UI 面板；OpenClash（Clash 透明代理）
#

set -o pipefail

# ---------------------------------------------------------
# 本地移植包：MYOS-NEW UI 面板
# （源码来自 zxl8888888888/an7581-an7583）
#
# 注：OAF 家长控制（OpenAppFilter / oaf-feature）已于 r16c 彻底移除。
#     实机取证确认 OAF 会破坏转发面：WAN1 优先时 accept_to_wan 的
#     ct state invalid 丢包占转发包 57%，且 lan1 发包量是 pon0 收包量的
#     6~14 倍（内部重复发包）；卸载 OAF 后两项分别归 0 与 0.991。
#     其 fwx.config 的 disable_hnat=1 还会每次开机写入
#     flow_offloading/hw/fullcone=0，抹掉硬件流卸载。
# ---------------------------------------------------------
REPO_ROOT="${GITHUB_WORKSPACE:-$(cd "$(dirname "$0")" && pwd)}"
for p in luci-theme-m-os; do
  if [ ! -d "$REPO_ROOT/package/$p" ]; then
    echo "::error::缺少本地包目录 $REPO_ROOT/package/$p"
    exit 1
  fi
  rm -rf "package/$p"
  cp -a "$REPO_ROOT/package/$p" "package/$p"
  echo "✅ 已复制本地包: package/$p"
done

# ---------------------------------------------------------
# OpenClash（Clash 透明代理，r16d 起替换 OpenWrt-nikki）
#
# 引入方式见下方「插件开关」的 ADD_OPENCLASH：clone vernesong/OpenClash 后
# 把 luci-app-openclash 移到 package/custom/。这里不再追加 nikki feed。
# 注意：OpenClash 不随包内置 clash 内核，首次在 LuCI 启用时由
#       /usr/share/openclash/openclash_core.sh 联网下载。
# ---------------------------------------------------------

echo "=========================================="
echo "拉取可选插件 (diy-part1.sh - RTL9617C)"
echo "=========================================="

# 修复 crysister/rtl9617c-immortalwrt 上游 image/Makefile 中的包名拼写错误：
# net/conntrack-tools 只产出 conntrack / conntrackd，没有名为 conntrack-tools 的包，
# 在 PER_DEVICE_ROOTFS=y 下会导致最后 apk 组装 rootfs 报 "conntrack-tools (no such package)"。
# 上游 crysister master 已把 target/linux/rtl9617c 改名为 target/linux/taurus，
# 两个名字都探测，旧的 lyq1996 源码树仍然可用。
IMG_MK="target/linux/taurus/image/Makefile"
[ -f "$IMG_MK" ] || IMG_MK="target/linux/rtl9617c/image/Makefile"
if [ -f "$IMG_MK" ] && grep -qw 'conntrack-tools' "$IMG_MK"; then
  sed -i 's/\bconntrack-tools\b/conntrack/g' "$IMG_MK"
  echo "✅ 已修正 $IMG_MK 中的 conntrack-tools -> conntrack"
fi

# ---------------------------------------------------------
# 按机型硬件能力注入功能包（无 WiFi / 无电话 / 无 FTTR 的机型不带对应包）
#
# 上游 image/Makefile 已用 DEVICE_PACKAGES 把 WiFi 限定在带无线的机型；
# 这里把同样按硬件裁剪的 FXS 扩展包和 FTTR 包补进对应机型的 DEVICE_PACKAGES：
#   - FXS：仅带电话口的机型，补 kmod-sound-core / H.248 / LuCI / 中文
#   - FTTR：仅天邑 TYFZA1 四款（2.5G/4GE × FPGA/ASIC），补 openwrt-fttr + LuCI + 驱动
# 无 WiFi / 无电话 / 无 FTTR 的机型不会从全局配置继承这些包。
# 旧 fork（如 jsntit）没有汇总变量时跳过并发出 warning。
# ---------------------------------------------------------
if [ -f "$IMG_MK" ]; then
  PYTHONIOENCODING=utf-8 python3 - "$IMG_MK" <<'PY'
import re
import sys

path = sys.argv[1]
s = open(path, encoding="utf-8").read()

if "RTL9617C_FXS_PACKAGES :=" not in s:
    print("::warning::源码 image/Makefile 没有 RTL9617C_FXS_PACKAGES，跳过按机型功能包注入")
    sys.exit(2)

FTTR_VAR = "RTL9617C_TYFZA1_FTTR_PACKAGES"

if FTTR_VAR not in s:
    m = re.search(
        r"(?m)^RTL9617C_FXS_PACKAGES[ \t]*:=[ \t]*\\\n"
        r"[ \t]*audio-support kmod-rtl9617c-fxs rtl9617c-fxs-tools[ \t]*$",
        s,
    )
    if not m:
        print("::error::RTL9617C_FXS_PACKAGES 定义与预期不符，无法注入机型功能包")
        sys.exit(1)
    replacement = (
        "RTL9617C_FXS_PACKAGES := \\\n"
        "\taudio-support kmod-sound-core kmod-rtl9617c-fxs rtl9617c-fxs-tools \\\n"
        "\trtl9617c-fxs-h248 luci-app-rtl9617c-fxs luci-i18n-rtl9617c-fxs-zh-cn\n"
        "\n"
        "RTL9617C_TYFZA1_FTTR_PACKAGES := \\\n"
        "\topenwrt-fttr luci-app-fttr kmod-tyfza1-cane-fpga\n"
    )
    s = s[:m.start()] + replacement + s[m.end():]

FTTR_DEVICES = [
    "tianyi_tyfza1_2p5g",
    "tianyi_tyfza1_4ge",
    "tianyi_tyfza1_2p5g_asic",
    "tianyi_tyfza1_4ge_asic",
]

for dev in FTTR_DEVICES:
    start = s.find(f"define Device/{dev}\n")
    if start < 0:
        print(f"::error::image/Makefile 缺少 Device/{dev} 定义")
        sys.exit(1)
    end = s.find("\nendef", start)
    if end < 0:
        print(f"::error::image/Makefile Device/{dev} 缺少 endef")
        sys.exit(1)
    block = s[start:end]
    if FTTR_VAR in block:
        continue
    m = re.search(r"(?m)^[ \t]*DEVICE_PACKAGES[ \t]*:=[^\n]*", block)
    if not m:
        print(f"::error::image/Makefile Device/{dev} 缺少 DEVICE_PACKAGES")
        sys.exit(1)
    line = m.group(0).rstrip()
    if line.endswith("\\"):
        line = line[:-1].rstrip() + f" $({FTTR_VAR}) \\"
    else:
        line += f" $({FTTR_VAR})"
    block = block[:m.start()] + line + block[m.end():]
    s = s[:start] + block + s[end:]

# 自检：功能包分组与机型硬件能力必须一一对应，防止上游改动机型表后悄悄串台
CAPS = {
    "FXS": (
        "RTL9617C_FXS_PACKAGES",
        {
            "youhua_pt1500_h10_2p5g",
            "youhua_pt1570_h10_cu_2p5g",
            "youhua_pt1570_h10_ct_2p5g",
            "tianyi_tyfza1_2p5g",
            "tianyi_tyfza1_4ge",
            "tianyi_tyfza1_2p5g_asic",
            "tianyi_tyfza1_4ge_asic",
        },
    ),
    "WIFI": (
        "RTL9617C_WIFI_PACKAGES",
        {
            "youhua_pt1570_h10_cu_2p5g",
            "youhua_pt1570_h10_ct_2p5g",
            "tianyi_tyfza1_2p5g",
            "tianyi_tyfza1_4ge",
            "tianyi_tyfza1_2p5g_asic",
            "tianyi_tyfza1_4ge_asic",
            "tianyi_tyfca1_2p5g",
            "youhua_pt1570_r10_4ge",
        },
    ),
    "FTTR": (
        FTTR_VAR,
        set(FTTR_DEVICES),
    ),
}

blocks = {}
for m in re.finditer(r"(?ms)^define Device/([A-Za-z0-9_]+)\n(.*?)^endef", s):
    blocks[m.group(1)] = m.group(2)
if not blocks:
    print("::error::image/Makefile 中没有解析到任何 Device 定义")
    sys.exit(1)

for label, (var, expected) in CAPS.items():
    actual = {dev for dev, blk in blocks.items() if var in blk}
    missing = expected - actual
    extra = actual - expected
    if missing or extra:
        print(f"::error::image/Makefile {label} 机型分组与预期不符")
        if missing:
            print("::error::  缺少:", " ".join(sorted(missing)))
        if extra:
            print("::error::  多出:", " ".join(sorted(extra)))
        sys.exit(1)

open(path, "w", encoding="utf-8", newline="\n").write(s)
print("✅ 已按机型注入 FXS/FTTR 功能包，并完成 WiFi/FXS/FTTR 机型分组自检")
PY
  rc=$?
  if [ "$rc" -eq 2 ]; then
    echo "⚠️  跳过按机型功能包注入（源码结构不同）"
  elif [ "$rc" -ne 0 ]; then
    exit 1
  fi
fi

PKG_DIR="package/custom"
mkdir -p "$PKG_DIR"

clone() {  # clone <url> <dir> [branch]
  local url="$1" dir="$2" br="$3"
  [ -d "$dir" ] && { echo "已存在，跳过: $dir"; return 0; }
  echo "--- git clone $url -> $dir ---"
  if [ -n "$br" ]; then
    git clone --depth 1 -b "$br" "$url" "$dir" 2>&1 | tail -3
  else
    git clone --depth 1 "$url" "$dir" 2>&1 | tail -3
  fi
  if [ -d "$dir" ]; then
    echo "✅ 克隆成功: $dir"
    return 0
  fi
  echo "::error::克隆失败: $url"
  return 1
}

# ---------------------------------------------------------
# FTTR feeds（设备：天邑 TYFZA1 / RTL9617C）
#
# 1) fengUi/PonWRT-TYFZA1-FTTR：只保留 tyfza1-fttr-olt（当前默认关闭，
#    留着方便切换）。它与下面两个包都会装 luci-app-fttr.json，不能同时开；
#    其余 4 个目录要么不是独立 OpenWrt 包，要么与新 feed 同名，全部清掉。
# 2) LazuliKao/openwrt-fttr @ main：Rust 后端 + TYFZA1 FPGA 驱动
# 配套 LuCI（crysister/luci-app-rtl9617c-fttr）已由 rtl9617c feed 的子模块
# luci-app-fttr 提供。不要再单独 src-link 该仓库根目录：那里本身就是一个
# package（根目录直接是 Makefile），不是 feed，会导致 feeds update 生成
# .files-packageinfo.mk 失败（target pattern contains no '%'），进而被静默忽略。
# ---------------------------------------------------------
FTTR_FEED="${GITHUB_WORKSPACE:-$PWD}/fttr-feed"
if [ ! -d "$FTTR_FEED" ]; then
  if ! clone https://github.com/fengUi/PonWRT-TYFZA1-FTTR.git "$FTTR_FEED" main; then
    echo "::error::FTTR feed 源码拉取失败"
    exit 1
  fi
fi
if [ -d "$FTTR_FEED/fttr" ]; then
  rm -rf "$FTTR_FEED/fttr/luci-app-fttr-src" \
         "$FTTR_FEED/fttr/tyfza1-fttr-ni" \
         "$FTTR_FEED/fttr/luci-app-fttr" \
         "$FTTR_FEED/fttr/openwrt-fttr"
  if ! grep -q 'src-link fttr ' feeds.conf.default; then
    echo "src-link fttr $FTTR_FEED/fttr" >> feeds.conf.default
    echo "✅ 已追加 FTTR feed: $FTTR_FEED/fttr"
  fi
  echo "   FTTR 可用包: $(find "$FTTR_FEED/fttr" -mindepth 1 -maxdepth 1 -type d -printf '%f ' 2>/dev/null)"
else
  echo "::error::$FTTR_FEED/fttr 不存在，FTTR feed 未添加"
  exit 1
fi

FTTR_CORE_FEED="${GITHUB_WORKSPACE:-$PWD}/fttr_core-feed"
# 上游 rtl9617c-packages 已把 openwrt-fttr 子模块分支从 feat/tianyi-tyfza1
# 切到 main（TYFZA1 优化已合入 main 并带安全加固），这里跟随保持一致。
if ! clone https://github.com/LazuliKao/openwrt-fttr.git "$FTTR_CORE_FEED" main; then
  echo "::error::openwrt-fttr (main) 拉取失败"
  exit 1
fi
if [ -f "$FTTR_CORE_FEED/fttr/Makefile" ] && [ -f "$FTTR_CORE_FEED/tyfza1-cane-fpga/Makefile" ]; then
  # 上游把 target 改名 taurus 后，feed 里写死的 TARGET_rtl9617c 不再成立，
  # defconfig 会静默剔除 openwrt-fttr / kmod-tyfza1-cane-fpga。这里补双目标兼容。
  sed -i 's/\bTARGET_rtl9617c\b/TARGET_taurus || TARGET_rtl9617c/g' "$FTTR_CORE_FEED/fttr/Makefile"
  sed -i 's/@TARGET_rtl9617c/@(TARGET_taurus||TARGET_rtl9617c)/g' "$FTTR_CORE_FEED/tyfza1-cane-fpga/Makefile"
  if ! grep -q 'src-link fttr_core ' feeds.conf.default; then
    echo "src-link fttr_core $FTTR_CORE_FEED" >> feeds.conf.default
    echo "✅ 已追加 FTTR core feed: $FTTR_CORE_FEED"
  fi
else
  echo "::error::openwrt-fttr 缺少 fttr/Makefile 或 tyfza1-cane-fpga/Makefile"
  exit 1
fi

# ---------------------------------------------------------
# 编译适配：openwrt-fttr 改用宿主 rustup 工具链
#
# 上游 fttr/Makefile 的 DEPENDS 使用 $(RUST_ARCH_DEPENDS)，该变量定义里带
# @!USE_RUST_TOOLCHAIN；而 OpenWrt 默认 RUST_TOOLCHAIN_PREBUILT 会置
# USE_RUST_TOOLCHAIN=y，导致 defconfig 静默剔除 openwrt-fttr（以及依赖它的
# luci-app-fttr），编到 rootfs 组装时才报：
#   openwrt-fttr (no such package) / luci-app-fttr (no such package)
# 本构建环境已通过 rustup 安装 cargo 与 aarch64-unknown-linux-musl，这里直接
# 复用宿主 rustup 工具链，不再拉取 rust/host 从源码编译 Rust。
# ---------------------------------------------------------
FTTR_MK="$FTTR_CORE_FEED/fttr/Makefile"
if [ -f "$FTTR_MK" ]; then
  python3 - "$FTTR_MK" <<'PY'
import sys

p = sys.argv[1]
s = open(p, encoding="utf-8").read()

if "PKG_NAME:=openwrt-fttr" not in s:
    print("::error::fttr/Makefile 不是预期的 openwrt-fttr 包")
    sys.exit(1)

# 2026-12-24 起 openwrt-fttr 已适配 main-tree Rust：include/rust-package.mk
# + RUST_PKG_DEPENDS（默认 USE_RUST_PREBUILT=y 时由 tools/rust 提供宿主工具链）。
# 不再套用旧的“改回宿主 rustup + DEPENDS 去掉 USE_RUST_TOOLCHAIN”补丁。
if "include $(INCLUDE_DIR)/rust-package.mk" in s:
    print("✅ main-tree Rust 布局：保留上游 Rust 依赖")
    sys.exit(0)

if "RTL9617C_HOST_CARGO" in s and "@!USE_RUST_TOOLCHAIN" not in s:
    print("✅ fttr/Makefile 已适配，跳过")
    sys.exit(0)

old_dep = "DEPENDS:=$(RUST_ARCH_DEPENDS) "
if old_dep not in s:
    print("::error::fttr/Makefile 的 DEPENDS 与预期不符，无法解除 USE_RUST_TOOLCHAIN 限制")
    sys.exit(1)
s = s.replace(old_dep, "DEPENDS:=@(aarch64) ", 1)

old_bd = "PKG_BUILD_DEPENDS:=rust/host\n"
if old_bd in s:
    s = s.replace(old_bd, "PKG_BUILD_DEPENDS:=\n", 1)

anchor = "include $(TOPDIR)/feeds/packages/lang/rust/rust-package.mk\n"
if anchor not in s:
    print("::error::fttr/Makefile 缺少 rust-package.mk include")
    sys.exit(1)
inject = (
    anchor
    + "\n"
    + "# RTL9617C 构建适配：使用宿主 rustup 工具链（含 aarch64-unknown-linux-musl）\n"
    + "RTL9617C_HOST_CARGO:=$(firstword $(wildcard $(HOME)/.cargo/bin/cargo) $(shell command -v cargo 2>/dev/null))\n"
    + "ifeq ($(RTL9617C_HOST_CARGO),)\n"
    + "  $(error openwrt-fttr 需要宿主 cargo（rustup + aarch64-unknown-linux-musl）)\n"
    + "endif\n"
    + "CARGO_PKG_VARS+= RUSTC=$(dir $(RTL9617C_HOST_CARGO))rustc PATH=$(dir $(RTL9617C_HOST_CARGO)):$(PATH)\n"
)
s = s.replace(anchor, inject, 1)
open(p, "w", encoding="utf-8").write(s)
print("✅ 已适配 fttr/Makefile：openwrt-fttr 改用宿主 rustup 工具链编译")
PY
else
  echo "::error::$FTTR_MK 不存在"
  exit 1
fi

# ---------------------------------------------------------
# 插件开关
# ---------------------------------------------------------
ADD_PASSWALL2=false     # luci-app-passwall2
ADD_OPENCLASH=true      # luci-app-openclash（r16d 起默认启用；依赖 Ruby，编译较慢）
ADD_MOSDNS=false        # luci-app-mosdns
ADD_LUCKY=false         # luci-app-lucky（DDNS + socat）

# ---------------------------------------------------------
# passwall2
# ---------------------------------------------------------
if [ "$ADD_PASSWALL2" = "true" ]; then
  clone https://github.com/Openwrt-Passwall/openwrt-passwall2 "$PKG_DIR/openwrt-passwall2" main
  clone https://github.com/xiaorouji/openwrt-passwall-packages "$PKG_DIR/openwrt-passwall-packages" main
fi

# ---------------------------------------------------------
# openclash
# ---------------------------------------------------------
if [ "$ADD_OPENCLASH" = "true" ]; then
  echo "--- 引入 OpenClash（依赖 ruby / ruby-yaml / dnsmasq-full，编译较慢）---"
  rm -rf "$PKG_DIR/OpenClash" "$PKG_DIR/luci-app-openclash"
  clone https://github.com/vernesong/OpenClash "$PKG_DIR/OpenClash" master
  if [ ! -f "$PKG_DIR/OpenClash/luci-app-openclash/Makefile" ]; then
    echo "::error::OpenClash 仓库结构变化，找不到 luci-app-openclash/Makefile"
    exit 1
  fi
  mv "$PKG_DIR/OpenClash/luci-app-openclash" "$PKG_DIR/luci-app-openclash"
  rm -rf "$PKG_DIR/OpenClash"
  echo "✅ 已引入: package/custom/luci-app-openclash"
fi

# ---------------------------------------------------------
# mosdns
# ---------------------------------------------------------
if [ "$ADD_MOSDNS" = "true" ]; then
  MD_TMP="$(mktemp -d)/mosdns"
  if clone https://github.com/sbwml/luci-app-mosdns "$MD_TMP" v5 \
     && [ -f "$MD_TMP/luci-app-mosdns/Makefile" ]; then
    rm -rf "$PKG_DIR/luci-app-mosdns" "$PKG_DIR/geo2txt"
    cp -r "$MD_TMP/luci-app-mosdns" "$PKG_DIR/"
    if [ -f "$MD_TMP/geo2txt/Makefile" ]; then
      cp -r "$MD_TMP/geo2txt" "$PKG_DIR/"
      echo "✅ 已拷贝: geo2txt（luci-app-mosdns 依赖）"
    fi
    echo "✅ 已拷贝: luci-app-mosdns（本体用 feeds）"
  else
    echo "::error::luci-app-mosdns 拉取失败或结构变化"
  fi
  rm -rf "$MD_TMP"
fi

# --- lucky ---
if [ "$ADD_LUCKY" = "true" ]; then
  clone https://github.com/sirpdboy/luci-app-lucky "$PKG_DIR/luci-app-lucky" main
fi

echo "=========================================="
echo "diy-part1.sh 完成"
echo "=========================================="
