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

# 记下跳过了哪些文件和模板在哪, 供初始化时合并 (见 README「初始化」第 4 步; .claude/state/ 已被 .gitignore 忽略)
skipped_list="$dst/.claude/state/install-skipped.txt"
# Git Bash 下用 pwd -W 记成 C:/... 形式, Claude 的 Read 工具才能直接打开; 其他系统 pwd -W 会失败, 退回原路径
native_path() { (cd "$1" && pwd -W 2>/dev/null) || (cd "$1" && pwd); }
if [ ${#skipped[@]} -gt 0 ]; then
  mkdir -p "$(dirname "$skipped_list")"
  { native_path "$src"; printf '%s\n' "${skipped[@]}"; } > "$skipped_list"
else
  rm -f "$skipped_list"
fi

echo "已复制 $copied 个文件到 $dst"
if [ ${#skipped[@]} -gt 0 ]; then
  echo "以下文件已存在, 未覆盖 (清单已写入 .claude/state/install-skipped.txt, 初始化时 AI 会协助合并):"
  printf '  %s\n' "${skipped[@]}"
fi
echo
echo "下一步: 在目标项目里打开 Claude Code (首次打开要信任这个文件夹), 对它说:"
echo
echo "  读 $(native_path "$src/..")/README.md，按「初始化」一节给这个项目做初始化"
echo
echo "新项目也一样: 初始化只填项目说明; 项目能跑起来以后再说一遍, AI 会把检查命令配上."
