#!/bin/bash
#
# 基于 P3TERX/Actions-OpenWrt 模板改造
# File name: diy-part2.sh
# Description: RTL9617C OpenWrt DIY script part 2（在 .config 加载之后运行，cwd = openwrt 根目录）
#
#   1) 时区 Asia/Shanghai (CST-8)
#   2) 校验 files/www/iptv.m3u8 是否被带入（只校验，不生成）
#
# 本仓库原则：**除下面这两项，其余全部保持上游默认**。
#   - 不改默认 LAN 地址（上游 192.168.1.1）
#   - 不改主机名（上游 OpenWrt）
#   - 不改主题（上游 ImmortalWrt luci feeds 默认已是 argon）
#   - 不加固件版本后缀（保持上游 DISTRIB_DESCRIPTION 原样）
#
# 想改其中任何一项时，在对应位置显式加回改写逻辑即可。

set -euo pipefail

echo "=========================================="
echo "默认值定制：时区 (diy-part2.sh)"
echo "=========================================="

# ---------------------------------------------------------
# 1. 修改 config_generate 的默认值（首次开机生成的 /etc/config/system）
#   只动时区，LAN / 主机名等保持上游。
# ---------------------------------------------------------
CFG="package/base-files/files/bin/config_generate"

if [ -f "$CFG" ]; then
  # 上游写的是 set system.@system[-1].timezone='GMT0' / .zonename='UTC'，
  # 不是 option timezone 行；这里匹配真实行并强制校验，确保默认值生效。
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
