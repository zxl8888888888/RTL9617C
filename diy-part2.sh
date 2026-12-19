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

echo "=========================================="
echo "默认值定制：时区 (diy-part2.sh)"
echo "=========================================="

# ---------------------------------------------------------
# 0b. 固件发布版本标识：此 fork 的 Kconfig 未启用 IMAGEOPT，CONFIG_VERSION_NUMBER
#     会被 make defconfig 丢弃，因此直接在 include/version.mk 设默认值 r11。
# ---------------------------------------------------------
VMF="include/version.mk"
if [ -f "$VMF" ]; then
  before=$(grep -c '^VERSION_NUMBER:=$(if $(VERSION_NUMBER),$(VERSION_NUMBER),SNAPSHOT)$' "$VMF" || true)
  if [ "$before" = "1" ]; then
    sed -i 's/^VERSION_NUMBER:=$(if $(VERSION_NUMBER),$(VERSION_NUMBER),SNAPSHOT)$/VERSION_NUMBER:=$(if $(VERSION_NUMBER),$(VERSION_NUMBER),r11)/' "$VMF"
  fi
  grep -q 'VERSION_NUMBER),r11)' "$VMF" || { echo "::error::版本号 r11 注入失败"; exit 1; }
  echo "✅ 固件版本号 -> r11"
else
  echo "::error::未找到 $VMF，无法注入 r11 版本号"
  exit 1
fi

# ---------------------------------------------------------
# 1. 修改 config_generate 的默认值（首次开机生成的 /etc/config/system）
#   只动时区，LAN / 主机名等保持上游。
# ---------------------------------------------------------
CFG="package/base-files/files/bin/config_generate"

if [ -f "$CFG" ]; then
  sed -i "s/option timezone.*/option timezone 'CST-8'/" "$CFG"
  sed -i "s/option zonename.*/option zonename 'Asia\/Shanghai'/" "$CFG"
  echo "✅ config_generate 默认时区 -> CST-8 / Asia/Shanghai"
else
  echo "::warning::未找到 $CFG，跳过默认值修改"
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
