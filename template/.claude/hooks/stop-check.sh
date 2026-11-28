#!/usr/bin/env bash
# Stop hook: Claude 想结束一轮时, 如果有「还没验证过」的改动, 就跑 lint.sh + HARNESS_CHECK_CMD.
# 失败 → exit 2, 把错误摘要发回给 Claude, 它会继续修; 通过 → 记下指纹, 同样的状态不再重复跑.
# 没改动, 已验证过, 或关掉了检查 → 直接放行.
set -u
. "$(dirname "$0")/lib.sh"
input=$(cat)

[ "${HARNESS_STOP_CHECK:-1}" = "0" ] && exit 0
cd "$PROJ" || exit 0
mkdir -p "$STATE_DIR"
pass_file="$STATE_DIR/last-pass"
fail_file="$STATE_DIR/last-fail"
log="$STATE_DIR/last-check.log"

in_git=0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 && in_git=1

if [ "$in_git" = 1 ]; then
  [ -z "$(git status --porcelain 2>/dev/null)" ] && exit 0          # 工作区干净, 无需检查
  fp=$( { git status --porcelain -uall; git diff; git diff --cached
          git ls-files -o --exclude-standard -z | xargs -0 cat 2>/dev/null; } | cksum)
  [ "$fp" = "$(cat "$pass_file" 2>/dev/null)" ] && exit 0           # 这个状态已经验证通过
  # 上一轮失败后 Claude 没做任何改动就再次结束: 说明它决定停下来向用户说明, 放行, 避免空转
  if printf '%s' "$input" | grep -qE '"stop_hook_active"[[:space:]]*:[[:space:]]*true' \
     && [ "$fp" = "$(cat "$fail_file" 2>/dev/null)" ]; then
    exit 0
  fi
else
  # 非 git 项目: 有文件比上次通过时新才检查
  if [ -f "$pass_file" ]; then
    newer=$(find . \( -name .git -o -name node_modules -o -path ./.claude/state \) -prune \
                 -o -type f -newer "$pass_file" -print 2>/dev/null | head -n 1)
    [ -z "$newer" ] && exit 0
  fi
fi

lint_rc=0; check_rc=0
{
  echo "== harness lint =="
  bash "$PROJ/.claude/harness/lint.sh"; lint_rc=$?
  if [ -n "${HARNESS_CHECK_CMD:-}" ]; then
    echo "== $HARNESS_CHECK_CMD =="
    # macOS 默认没有 timeout; 装了 coreutils (brew install coreutils) 后叫 gtimeout
    tmo=""
    if command -v timeout >/dev/null 2>&1; then tmo=timeout
    elif command -v gtimeout >/dev/null 2>&1; then tmo=gtimeout; fi
    if [ -n "$tmo" ]; then
      "$tmo" "${HARNESS_CHECK_TIMEOUT:-600}" bash -c "$HARNESS_CHECK_CMD"; check_rc=$?
      [ "$check_rc" = 124 ] && echo "ERROR 检查命令超时 (${HARNESS_CHECK_TIMEOUT:-600} 秒)"
    else
      bash -c "$HARNESS_CHECK_CMD"; check_rc=$?
    fi
  fi
} > "$log" 2>&1

if [ "$lint_rc" = 0 ] && [ "$check_rc" = 0 ]; then
  if [ "$in_git" = 1 ]; then echo "$fp" > "$pass_file"; else touch "$pass_file"; fi
  rm -f "$fail_file"
  exit 0
fi

[ "$in_git" = 1 ] && echo "$fp" > "$fail_file"
{
  echo "检查未通过, 先修复再结束本轮. 完整日志: .claude/state/last-check.log"
  echo "如果判断本轮修不好: 不要改测试, 不要放宽检查, 停下来向用户说明原因和已尝试的办法."
  echo "--- 错误行 ---"
  grep -nE '^ERROR|FAIL|[Ee]rror[: ]' "$log" | grep -v '^[0-9]*:== ' | head -n 30
  echo "--- 日志末尾 ---"
  tail -n 30 "$log"
} >&2
exit 2
