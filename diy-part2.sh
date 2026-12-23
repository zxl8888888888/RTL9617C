#!/bin/bash
#
# 基于 P3TERX/Actions-OpenWrt 模板改造
# File name: diy-part2.sh
# Description: RTL9617C OpenWrt DIY script part 2（在 .config 加载之后运行，cwd = openwrt 根目录）
#
#   1) 时区 Asia/Shanghai (CST-8)
#   2) 校验 files/www/iptv.m3u8 是否被带入（只校验，不生成）
#
# 本仓库原则：**除下面这两项，其余全部保持 ponwrt 上游默认**。
#   - 不改默认 LAN 地址（上游 192.168.1.1）
#   - 不改主机名（上游 OpenWrt）
#   - 不改主题（ponwrt 用 ImmortalWrt 的 luci feeds，默认已是 argon）
#   - 不加固件版本后缀（保持上游 DISTRIB_DESCRIPTION 原样）
#
# 想改其中任何一项时，在对应位置显式加回改写逻辑即可。

set -euo pipefail

# ---------------------------------------------------------
# 0. openwrt-fttr 编译适配（patch 所有副本）
#
# feeds/rtl9617c 子模块会在 workflow 的 "Update feeds" 阶段才被递归拉出，
# diy-part1.sh 运行得更早，只能改到 workspace 里的 fttr_core-feed 副本；
# 真正被包索引扫描到的是 feeds/rtl9617c/openwrt-fttr，这里再统一打一遍。
#
# 上游 fttr/Makefile 的 DEPENDS 使用 $(RUST_ARCH_DEPENDS)，其中带
# @!USE_RUST_TOOLCHAIN；OpenWrt 默认 RUST_TOOLCHAIN_PREBUILT 会置
# USE_RUST_TOOLCHAIN=y，导致 defconfig 静默剔除 openwrt-fttr 及依赖它的
# luci-app-fttr，rootfs 组装时报 no such package。构建环境已用 rustup 装好
# cargo + aarch64-unknown-linux-musl，这里改为直接用宿主 rustup 工具链。
# ---------------------------------------------------------
for FTTR_MK in \
  "feeds/rtl9617c/openwrt-fttr/fttr/Makefile" \
  "feeds/fttr_core/fttr/Makefile" \
  "${GITHUB_WORKSPACE:-..}/fttr_core-feed/fttr/Makefile"
do
  [ -f "$FTTR_MK" ] || continue
  python3 - "$FTTR_MK" <<'PY'
import sys

p = sys.argv[1]
s = open(p, encoding="utf-8").read()

if "PKG_NAME:=openwrt-fttr" not in s:
    print("::error::%s 不是预期的 openwrt-fttr 包" % p)
    sys.exit(1)

if "RTL9617C_HOST_CARGO" in s and "@!USE_RUST_TOOLCHAIN" not in s:
    print("✅ 已适配: %s" % p)
    sys.exit(0)

old_dep = "DEPENDS:=$(RUST_ARCH_DEPENDS) "
if old_dep not in s:
    print("::error::%s 的 DEPENDS 与预期不符，无法解除 USE_RUST_TOOLCHAIN 限制" % p)
    sys.exit(1)
s = s.replace(old_dep, "DEPENDS:=@(aarch64) ", 1)

old_bd = "PKG_BUILD_DEPENDS:=rust/host\n"
if old_bd in s:
    s = s.replace(old_bd, "PKG_BUILD_DEPENDS:=\n", 1)

anchor = "include $(TOPDIR)/feeds/packages/lang/rust/rust-package.mk\n"
if anchor not in s:
    print("::error::%s 缺少 rust-package.mk include" % p)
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
print("✅ 已适配 fttr/Makefile: %s" % p)
PY
done

# ---------------------------------------------------------
# 0. 仅保留 m-os 主题：去掉 luci-light 对 luci-theme-bootstrap 的强制依赖
#    （配置中已写 CONFIG_PACKAGE_luci-theme-bootstrap is not set）
# ---------------------------------------------------------
LIGHT_MK="feeds/luci/collections/luci-light/Makefile"
if [ -f "$LIGHT_MK" ]; then
  if grep -q 'luci-theme-bootstrap' "$LIGHT_MK"; then
    sed -i '/luci-theme-bootstrap/d' "$LIGHT_MK"
    echo "✅ 已去除 luci-light 的 luci-theme-bootstrap 依赖"
  else
    echo "ℹ️ luci-light 已不依赖 luci-theme-bootstrap"
  fi
else
  echo "::error::未找到 $LIGHT_MK，无法移除 bootstrap 主题依赖"
  exit 1
fi

# ---------------------------------------------------------
# 0a. LuCI 主题选择框：UCI 选项名只允许 [A-Za-z0-9_]，不能存 m-os；
#     实际用 m_os 保存，并在系统界面页把显示标签映射成 m-os。
# ---------------------------------------------------------
SYS_JS="feeds/luci/modules/luci-mod-system/htdocs/luci-static/resources/view/system/system.js"
if [ -f "$SYS_JS" ]; then
  python3 - "$SYS_JS" <<'PY'
import sys
from pathlib import Path
p = Path(sys.argv[1])
s = p.read_text(encoding='utf-8')
old = "o.value(uci.get('luci', 'themes', t), t);"
new = "o.value(uci.get('luci', 'themes', t), t == 'm_os' ? 'm-os' : t);"
if new not in s:
    if old not in s:
        raise SystemExit('system.js: theme label expression not found')
    s = s.replace(old, new, 1)
    p.write_text(s, encoding='utf-8')
PY
  grep -q "t == 'm_os' ? 'm-os' : t" "$SYS_JS" || { echo "::error::主题显示名 m-os 注入失败"; exit 1; }
  echo "✅ 系统界面主题选择框显示 m-os"
else
  echo "::error::未找到 $SYS_JS，无法修正主题显示名"
  exit 1
fi

# ---------------------------------------------------------
# 0b. Nikki 页面加载：apk 数据库直读版本 + rpcd ucode 进程内缓存；
#     无 apk 数据库或解析失败时仍回退到原有 opkg/apk 命令。
# ---------------------------------------------------------
NIKKI_UC="feeds/nikki/luci-app-nikki/root/usr/share/rpcd/ucode/luci.nikki"
BUILDER_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -f "$NIKKI_UC" ] && [ -f "$BUILDER_ROOT/scripts/patch_nikki_load.py" ]; then
  python3 "$BUILDER_ROOT/scripts/patch_nikki_load.py" "$NIKKI_UC"
  grep -q 'package_version_from_apk' "$NIKKI_UC" || { echo "::error::Nikki 版本查询优化补丁失败"; exit 1; }
  echo "✅ Nikki 页面版本查询优化已应用"
else
  echo "::error::未找到 Nikki ucode 或补丁脚本"
  exit 1
fi

echo "=========================================="
echo "默认值定制：时区 (diy-part2.sh)"
echo "=========================================="

# ---------------------------------------------------------
# 0d. 固件发布版本标识：此 fork 的 Kconfig 未启用 IMAGEOPT，CONFIG_VERSION_NUMBER
#     会被 make defconfig 丢弃，因此直接在 include/version.mk 设默认值 r16b。
# ---------------------------------------------------------
VMF="include/version.mk"
FW_VERSION="r16b"
if [ -f "$VMF" ]; then
  before=$(grep -c '^VERSION_NUMBER:=$(if $(VERSION_NUMBER),$(VERSION_NUMBER),SNAPSHOT)$' "$VMF" || true)
  if [ "$before" = "1" ]; then
    NEW_VLINE='VERSION_NUMBER:=$(if $(VERSION_NUMBER),$(VERSION_NUMBER),'"${FW_VERSION}"')'
    sed -i -E "s|^VERSION_NUMBER:=.*,SNAPSHOT[)]\$|${NEW_VLINE}|" "$VMF"
  fi
  grep -q "VERSION_NUMBER),${FW_VERSION})" "$VMF" || { echo "::error::版本号 ${FW_VERSION} 注入失败"; exit 1; }
  echo "✅ 固件版本号 -> ${FW_VERSION}"
else
  echo "::error::未找到 $VMF，无法注入 ${FW_VERSION} 版本号"
  exit 1
fi

# ---------------------------------------------------------
# 1. 修改 config_generate 的默认值（首次开机生成的 /etc/config/system）
#   只动时区，LAN / 主机名等保持上游。
# ---------------------------------------------------------
CFG="package/base-files/files/bin/config_generate"

if [ -f "$CFG" ]; then
  # 上游写的是 set system.@system[-1].timezone='GMT0' / .zonename='UTC'，
  # 不是 option timezone 行；原来的 option 版 sed 匹配不到任何内容却返回 0，
  # 导致默认时区一直是 UTC 且日志仍打印“已修改”。这里改为匹配真实行并强制校验。
  if grep -q "set system\.@system\[-1\]\.timezone=" "$CFG" && grep -q "set system\.@system\[-1\]\.zonename=" "$CFG"; then
    sed -i -E "s|^([[:space:]]*set system\.@system\[-1\]\.timezone=).*|\1'CST-8'|" "$CFG"
    sed -i -E "s|^([[:space:]]*set system\.@system\[-1\]\.zonename=).*|\1'Asia/Shanghai'|" "$CFG"
    grep -q "set system\.@system\[-1\]\.timezone='CST-8'" "$CFG" || { echo "::error::config_generate 时区 CST-8 修改失败"; exit 1; }
    grep -q "set system\.@system\[-1\]\.zonename='Asia/Shanghai'" "$CFG" || { echo "::error::config_generate zonename Asia/Shanghai 修改失败"; exit 1; }
    echo "✅ config_generate 默认时区 -> CST-8 / Asia/Shanghai"
  else
    echo "::error::config_generate 未找到预期的 timezone/zonename 行，无法设置默认时区"
    exit 1
  fi
else
  echo "::error::未找到 $CFG，无法设置默认时区"
  exit 1
fi

# ---------------------------------------------------------
# 2. 校验 IPTV 列表已随 files/ 带入
#    workflow 在上一步已执行 `mv files openwrt/files`，OpenWrt 构建系统会把
#    files/ 的内容原样覆盖进 rootfs。这里只做存在性与内容校验，出问题早报错。
#    → 最终固件里的路径：/www/iptv.m3u8
#    → 访问地址：http://192.168.1.1/iptv.m3u8
# ---------------------------------------------------------
IPTV="files/www/iptv.m3u8"

if [ -f "$IPTV" ]; then
  if head -n 1 "$IPTV" | grep -q '^#EXTM3U'; then
    echo "✅ IPTV 列表已带入: /www/iptv.m3u8 ($(grep -c '^#EXTINF' "$IPTV") 个频道, $(wc -c < "$IPTV") 字节)"
  else
    echo "::error::$IPTV 首行不是 #EXTM3U，文件可能损坏"
    exit 1
  fi
else
  echo "::warning::files/www/iptv.m3u8 不存在，固件将不含 IPTV 列表"
fi

echo "=========================================="
echo "diy-part2.sh 完成"
echo "=========================================="
