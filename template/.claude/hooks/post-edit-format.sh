#!/usr/bin/env bash
# PostToolUse hook (Edit|Write|MultiEdit): 对刚改过的文件运行 HARNESS_FORMAT_CMD.
# 格式化失败不阻断 (格式问题交给 Stop 检查), 只在 stderr 留一句.
set -u
. "$(dirname "$0")/lib.sh"
[ -z "${HARNESS_FORMAT_CMD:-}" ] && exit 0

file=$(json_tool_field file_path)
[ -z "$file" ] && exit 0
[ -f "$file" ] || file="$PROJ/$(rel_path "$file")"
[ -f "$file" ] || exit 0

# 统一成正斜杠 (Windows 也认), 再用单引号包起来; 不用 printf %q, 它遇到中文路径会产生 $'..' 转义
# 单引号用 sed 转义: bash 3.2 (macOS 自带) 处理 ${var//\'/...} 里引号的方式和新版不同, 结果会错
file=$(to_slash "$file")
q="'$(printf '%s' "$file" | sed "s/'/'\\\\''/g")'"
cmd="${HARNESS_FORMAT_CMD//\{file\}/$q}"
cd "$PROJ" || exit 0
bash -c "$cmd" >/dev/null 2>&1 || echo "格式化命令失败 (不影响本次编辑): $cmd" >&2
exit 0
