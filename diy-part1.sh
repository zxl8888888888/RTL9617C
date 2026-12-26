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
#     - luci-app-zerotier（官方 OpenWrt luci 缺此包，从 immortalwrt/luci 稀疏拉取）+ zerotier（官方 packages feed）
#

set -o pipefail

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
# 优先使用 crysister/openwrt-fttr @ main（已原生兼容 TARGET_taurus 与
# TARGET_rtl9617c）；拉取失败时回退 LazuliKao/openwrt-fttr 并补双目标兼容。
# 原先克隆的 fengUi/PonWRT-TYFZA1-FTTR 只保留 tyfza1-fttr-olt，
# 而该包被 required-packages.txt 的 !tyfza1-fttr-olt 禁用，故已移除。
# ---------------------------------------------------------
FTTR_CORE_FEED="${GITHUB_WORKSPACE:-$PWD}/fttr_core-feed"
if ! clone https://github.com/crysister/openwrt-fttr.git "$FTTR_CORE_FEED" main; then
  echo "::warning::crysister/openwrt-fttr 拉取失败，回退上游 LazuliKao/openwrt-fttr"
  rm -rf "$FTTR_CORE_FEED"
  if ! clone https://github.com/LazuliKao/openwrt-fttr.git "$FTTR_CORE_FEED" main; then
    echo "::error::openwrt-fttr (main) 拉取失败"
    exit 1
  fi
  sed -i 's/\bTARGET_rtl9617c\b/TARGET_taurus || TARGET_rtl9617c/g' "$FTTR_CORE_FEED/fttr/Makefile"
  sed -i 's/@TARGET_rtl9617c/@(TARGET_taurus||TARGET_rtl9617c)/g' "$FTTR_CORE_FEED/tyfza1-cane-fpga/Makefile"
fi
if [ -f "$FTTR_CORE_FEED/fttr/Makefile" ] && [ -f "$FTTR_CORE_FEED/tyfza1-cane-fpga/Makefile" ]; then
  if ! grep -q 'src-link fttr_core ' feeds.conf.default; then
    echo "src-link fttr_core $FTTR_CORE_FEED" >> feeds.conf.default
    echo "✅ 已追加 FTTR core feed: $FTTR_CORE_FEED"
  fi
else
  echo "::error::openwrt-fttr 缺少 fttr/Makefile 或 tyfza1-cane-fpga/Makefile"
  exit 1
fi

# 配套 LuCI（crysister/luci-app-rtl9617c-fttr）已由 rtl9617c feed 的子模块
# luci-app-fttr 提供，不再单独 src-link 该仓库根目录（它本身是 package，不是 feed）。

# ---------------------------------------------------------
# 插件开关
# ---------------------------------------------------------
ADD_ZEROTIER_LUCI=true  # luci-app-zerotier（若上游 feeds 已用 immortalwrt/luci 则自动跳过防撞车）

USES_IMMORTAL_LUCI=false
if [ -f feeds.conf.default ] && grep -qi 'immortalwrt/luci' feeds.conf.default; then
  USES_IMMORTAL_LUCI=true
  echo "ℹ️ 检测到上游 feeds 使用 immortalwrt/luci（自带 luci-app-zerotier）"
fi

# ---------------------------------------------------------
# luci-app-zerotier（官方 OpenWrt luci 无此包，从 immortalwrt/luci 稀疏拉取）
# ⚠ 必须将 Makefile 里的 `include ../../luci.mk` 改为 `include $(TOPDIR)/feeds/luci/luci.mk`
# ---------------------------------------------------------
if [ "$ADD_ZEROTIER_LUCI" = "true" ]; then
  if [ "$USES_IMMORTAL_LUCI" = "true" ]; then
    echo "⏭️ 跳过 clone luci-app-zerotier（immortalwrt/luci feed 已自带，避免重名包冲突）"
  else
    ZT_TMP="$(mktemp -d)/immortal-luci"
    echo "--- sparse clone immortalwrt/luci applications/luci-app-zerotier ---"
    if git clone --depth 1 --filter=blob:none --sparse -b master https://github.com/immortalwrt/luci "$ZT_TMP" 2>&1 | tail -3 \
       && git -C "$ZT_TMP" sparse-checkout set applications/luci-app-zerotier \
       && [ -f "$ZT_TMP/applications/luci-app-zerotier/Makefile" ]; then
      rm -rf "$PKG_DIR/luci-app-zerotier"
      cp -r "$ZT_TMP/applications/luci-app-zerotier" "$PKG_DIR/luci-app-zerotier"
      sed -i 's|include \.\./\.\./luci\.mk|include $(TOPDIR)/feeds/luci/luci.mk|' "$PKG_DIR/luci-app-zerotier/Makefile"
      if grep -q '\.\./\.\./luci\.mk' "$PKG_DIR/luci-app-zerotier/Makefile"; then
        echo "::error::luci-app-zerotier Makefile 里的 ../../luci.mk 替换失败"
        exit 1
      fi
      echo "✅ 已就绪: luci-app-zerotier（luci.mk 路径已修正）"
    else
      echo "::error::luci-app-zerotier 拉取失败"
      rm -rf "$ZT_TMP"
      exit 1
    fi
    rm -rf "$ZT_TMP"
  fi
fi

# ---------------------------------------------------------
# 校验：默认开启的插件必须拉到，否则 defconfig 会静默剔除
# ---------------------------------------------------------
if [ "$USES_IMMORTAL_LUCI" != "true" ]; then
  if [ "$ADD_ZEROTIER_LUCI" = "true" ] && [ ! -f "$PKG_DIR/luci-app-zerotier/Makefile" ]; then
    echo "::error::luci-app-zerotier 未拉到"
    exit 1
  fi
fi

echo "=========================================="
echo "diy-part1.sh 完成"
echo "=========================================="
