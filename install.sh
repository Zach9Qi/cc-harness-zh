#!/usr/bin/env bash
# 把 template/ 下的骨架复制到目标项目. 已存在的文件一律跳过 (不覆盖), 最后列出来让你手动合并.
# 用法: bash install.sh <目标项目目录>
set -eu
src="$(cd "$(dirname "$0")/template" && pwd)"
dst="${1:?用法: bash install.sh <目标项目目录>}"
[ -d "$dst" ] || { echo "目标目录不存在: $dst" >&2; exit 1; }
dst="$(cd "$dst" && pwd)"

copied=0; skipped=()
while IFS= read -r -d '' f; do
  rel="${f#"$src"/}"
  target="$dst/$rel"
  if [ -e "$target" ]; then
    skipped+=("$rel")
    continue
  fi
  mkdir -p "$(dirname "$target")"
  cp "$f" "$target"
  copied=$((copied + 1))
done < <(find "$src" -type f -print0)

chmod +x "$dst"/.claude/hooks/*.sh "$dst"/.claude/harness/*.sh 2>/dev/null || true

# 记下跳过了哪些文件和模板在哪, 供 /harness-setup 合并 (.claude/state/ 已被 .gitignore 忽略)
skipped_list="$dst/.claude/state/install-skipped.txt"
if [ ${#skipped[@]} -gt 0 ]; then
  mkdir -p "$(dirname "$skipped_list")"
  # Git Bash 下用 pwd -W 记成 C:/... 形式, Claude 的 Read 工具才能直接打开; 其他系统 pwd -W 会失败, 退回原路径
  src_native="$(cd "$src" && pwd -W 2>/dev/null)" || src_native="$src"
  { echo "$src_native"; printf '%s\n' "${skipped[@]}"; } > "$skipped_list"
else
  rm -f "$skipped_list"
fi

echo "已复制 $copied 个文件到 $dst"
if [ ${#skipped[@]} -gt 0 ]; then
  echo "以下文件已存在, 未覆盖 (清单已写入 .claude/state/install-skipped.txt, /harness-setup 会协助合并):"
  printf '  %s\n' "${skipped[@]}"
fi
echo
echo "下一步: 在目标项目里打开 Claude Code, 运行 /harness-setup."
echo "        也可以按 cc-harness-zh/README.md 的「首日配置清单」手动填写 CLAUDE.md 和 .claude/harness/conf.sh."
