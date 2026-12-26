#!/usr/bin/env bash
#
# 恢复工具链缓存后，修正源码/戳记时间戳。两个 workflow 共用这份实现：
#   .github/workflows/openwrt-builder.yml
#   .github/workflows/toolchain-builder.yml
#
# 源码是本次刚 clone 的（mtime = 现在），缓存里的戳记是几天前；make 按
# 「prereq 比 target 新就重编」判断，会把工具链全部重编。分两批 touch：
#   1. 普通文件 → 现在
#   2. 戳记（stamp/、.built、.prepared…）→ 未来同一个绝对时刻（now + 6h）
#
# 第 2 批必须推到未来，而不是现在：tmp/ 不在缓存里，每次 make 都新建，
# tmp/.build 的 mtime = 本次构建开始时刻；只推到现在会让 staging_dir/.prepared
# 被判过期，进而把 tools 和 toolchain 都拖着重编。6 小时是安全余量（实测最长
# 构建约 3h12m）。必须用同一个绝对时间，避免 .prepared 与 .gcc_final_installed
# 之间出现微秒差。
#
# 用了 $1 指定的源码目录；默认 /workdir/openwrt。
set -euo pipefail

cd "${1:-/workdir/openwrt}"
DIRS="staging_dir/host build_dir/host"
for d in staging_dir/toolchain-* build_dir/toolchain-*; do
	[ -d "$d" ] && DIRS="$DIRS $d"
done

FUT=$(date -d 'now + 6 hours' '+%Y-%m-%d %H:%M:%S')
echo "戳记统一推到: ${FUT}"

echo "--- touch 前 ---"
ls -ld --time-style=+%F_%T staging_dir/host/stamp/.tools_compile_* 2>/dev/null | head -3 || true

# 第 1 批：非戳记文件 → 现在
find $DIRS -type f \
  ! -path '*/stamp/*' ! -name '.built*' ! -name '.configured*' \
  ! -name '.prepared*' ! -name '.installed*' \
  -exec touch -h {} + 2>/dev/null || true

# 第 2 批：戳记 → 未来同一个时刻
find $DIRS \( -path '*/stamp/*' -o -name '.built*' -o -name '.configured*' \
     -o -name '.prepared*' -o -name '.installed*' \) \
  -exec touch -h -d "$FUT" {} + 2>/dev/null || true

# staging_dir/.prepared 不在 DIRS 里（DIRS 只有 staging_dir/host/*），单独补。
# 它正是 tools/Makefile 里 $(STAGING_DIR)/.prepared: $(TMP_DIR)/.build 的目标。
for f in staging_dir/.prepared staging_dir/host/.prepared; do
	if [ -e "$f" ]; then
		touch -h -d "$FUT" "$f"
		echo "✅ 已推到未来: $f"
	else
		echo "::warning::$f 不存在（tools 大概没编完过，tools 阶段会重跑）"
	fi
done

echo "--- touch 后 ---"
ls -ld --time-style=+%F_%T staging_dir/host/stamp/.tools_compile_* 2>/dev/null | head -3 || true
ls -ld --time-style=+%F_%T staging_dir/.prepared 2>/dev/null || true
echo "✅ tools 戳记: $(ls staging_dir/host/stamp/.tools_compile_* 2>/dev/null | wc -l) 个"
echo "✅ host 编译戳记: $(find build_dir/host -name '.built' 2>/dev/null | wc -l) 个"
echo "✅ 工具链完成戳: $(ls staging_dir/toolchain-*/stamp/.gcc_final_installed 2>/dev/null | wc -l) 个"
