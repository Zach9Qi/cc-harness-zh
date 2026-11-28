#!/usr/bin/env bash
# PreToolUse hook (Edit|Write|MultiEdit|NotebookEdit): 拦截对受保护路径的编辑.
# 规则在 .claude/harness/conf.sh: HARNESS_PROTECTED_ALWAYS / HARNESS_PROTECTED_EXISTING.
# exit 2 = 拒绝本次工具调用, stderr 的内容会发给 Claude.
set -u
. "$(dirname "$0")/lib.sh"
set -f

[ -z "${HARNESS_PROTECTED_ALWAYS:-}${HARNESS_PROTECTED_EXISTING:-}" ] && exit 0

input=$(cat)
file=$(printf '%s' "$input" | json_tool_field file_path)
[ -z "$file" ] && file=$(printf '%s' "$input" | json_tool_field notebook_path)
[ -z "$file" ] && exit 0
rel=$(rel_path "$file")

block() {
  {
    echo "已拦截: $rel 是受保护路径 ($1)."
    echo "不要绕过这个限制 (包括用 Bash 改文件). 如果确实需要修改, 停下来向用户说明为什么要改, 改什么, 由用户决定是否临时放开."
  } >&2
  exit 2
}

for pat in ${HARNESS_PROTECTED_ALWAYS:-}; do
  case "$rel" in $pat) block "规则 $pat: 任何情况下都不由 Claude 编辑" ;; esac
done
for pat in ${HARNESS_PROTECTED_EXISTING:-}; do
  case "$rel" in $pat) [ -e "$PROJ/$rel" ] && block "规则 $pat: 已存在的文件不可修改, 可以新建文件" ;; esac
done
exit 0
