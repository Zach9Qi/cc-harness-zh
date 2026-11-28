#!/usr/bin/env bash
# SessionStart hook: 新会话开始时, 把「正在进行的大任务」和「上次检查是否失败」注入上下文.
# stdout 会成为 Claude 的上下文, 所以只输出几行; 没有活跃计划时什么都不输出.
set -u
. "$(dirname "$0")/lib.sh"
cd "$PROJ" || exit 0

lines=()
for plan in docs/plans/active/*/plan.md; do
  [ -f "$plan" ] || continue
  status=$(tr -d '\r' < "$plan" | awk '
    /^##[[:space:]]*当前状态/ { grab=1; next }
    grab && /^##/ { exit }
    grab && /^[[:space:]]*<!--/ { next }
    grab && NF { print; exit }')
  lines+=("- $plan: ${status:-(未填写当前状态)}")
done

if [ ${#lines[@]} -gt 0 ]; then
  echo "[harness] 进行中的大任务:"
  printf '%s\n' "${lines[@]}"
  echo "如果本次工作属于其中某个任务: 先读它的 plan.md 和 acceptance.json, 跑一遍检查确认基线是好的, 再从「下一步」开始."
fi

if [ -f "$STATE_DIR/last-fail" ]; then
  echo "[harness] 上次会话结束时检查未通过, 日志在 .claude/state/last-check.log, 开始新工作前先确认是否还需要修复."
fi
exit 0
