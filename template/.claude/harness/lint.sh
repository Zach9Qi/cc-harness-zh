#!/usr/bin/env bash
# harness 自带的轻量检查, 与技术栈无关. Stop hook 每次会先跑它, 也可以放进 CI.
#
# 用法: bash .claude/harness/lint.sh          # 只查改动过的文件 (git 仓库内), 老代码不拦
#       bash .claude/harness/lint.sh --all    # 查全部文件
#
# 输出格式固定为: ERROR <文件>:<行> <原因>, 方便 agent 用 grep 定位.
set -u
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=../hooks/lib.sh
. "$here/../hooks/lib.sh"
cd "$PROJ" || exit 1
set -f   # 关闭通配展开, 下面要把配置里的通配模式当字符串用

mode=changed
[ "${1:-}" = "--all" ] && mode=all

list_files() {
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    if [ "$mode" = changed ] && git rev-parse --verify -q HEAD >/dev/null 2>&1; then
      git diff --name-only --diff-filter=ACMR HEAD
      git ls-files -o --exclude-standard
    else
      git ls-files -co --exclude-standard
    fi
  else
    find . \( -name .git -o -name node_modules -o -name dist -o -name build -o -name vendor \
              -o -name .venv -o -path ./.claude/state \) -prune -o -type f -print | sed 's#^\./##'
  fi | tr -d '\r' | sort -u
}

has_ext() {   # $1 文件 $2 扩展名列表
  local e="${1##*.}" x
  for x in $2; do [ "$e" = "$x" ] && return 0; done
  return 1
}
in_dirs() {   # $1 文件 $2 目录列表
  local d
  for d in $2; do case "$1" in "${d%/}"/*) return 0 ;; esac; done
  return 1
}
match_any() { # $1 文件 $2 case 通配列表
  local p
  for p in $2; do case "$1" in $p) return 0 ;; esac; done
  return 1
}

errors=0
report() { echo "ERROR $1"; errors=$((errors + 1)); }

text_files=(); ui_files=(); code_files=()
total=0
while IFS= read -r f; do
  [ -n "$f" ] && [ -f "$f" ] || continue
  total=$((total + 1))
  has_ext "$f" "${HARNESS_TEXT_EXT:-}" && text_files+=("$f")
  if [ -n "${HARNESS_LINT_UI_DIRS:-}" ] && in_dirs "$f" "$HARNESS_LINT_UI_DIRS" \
     && has_ext "$f" "css scss less vue svelte tsx jsx ts js html" \
     && ! match_any "$f" "${HARNESS_LINT_TOKEN_FILES:-}"; then
    ui_files+=("$f")
  fi
  in_dirs "$f" "${HARNESS_CODE_DIRS:-}" && code_files+=("$f")
done < <(list_files)

# 1. 编码: 必须是 UTF-8; shell 脚本不能是 CRLF (中文 Windows 上最常见的两个坑)
# 不用 iconv 校验: macOS 自带的 iconv 按 1024 字节分块, 多字节字符跨块时会把合法的 UTF-8 误判为非法.
# 改用 C locale 下的 grep, 按字节匹配「整行都是合法 UTF-8 序列」, 找出第一行不匹配的.
utf8_line=$(printf '^([\001-\177]|[\302-\337][\200-\277]|\340[\240-\277][\200-\277]|[\341-\354\356\357][\200-\277][\200-\277]|\355[\200-\237][\200-\277]|\360[\220-\277][\200-\277][\200-\277]|[\361-\363][\200-\277][\200-\277][\200-\277]|\364[\200-\217][\200-\277][\200-\277])*$')
for f in "${text_files[@]+"${text_files[@]}"}"; do
  # 整个管道都在 C locale 下跑: 输出里带着非法字节, macOS 的 cut 在 UTF-8 locale 下会报 Illegal byte sequence
  bad_line=$(LC_ALL=C; export LC_ALL; grep -naEv -- "$utf8_line" "$f" 2>/dev/null | head -n 1 | cut -d: -f1)
  [ -n "$bad_line" ] && report "$f:$bad_line 不是合法 UTF-8 (可能是 GBK), 请转成 UTF-8"
  case "$f" in
    # 不用 grep 找 \r: Git Bash 的 grep 会在文本模式下吞掉 CR
    *.sh) [ -n "$(tr -cd '\r' < "$f" | head -c 1)" ] && report "$f:1 shell 脚本含 CRLF 换行, 在 bash 下会出错, 请改成 LF" ;;
  esac
done

# 2. UI 目录里禁止硬编码颜色
if [ ${#ui_files[@]} -gt 0 ]; then
  while IFS= read -r hit; do
    report "${hit%%:*}:$(printf '%s' "$hit" | cut -d: -f2) 硬编码颜色, 请改用 docs/design/DESIGN.md 里的 token"
  done < <(grep -nHE '#([0-9a-fA-F]{8}|[0-9a-fA-F]{6}|[0-9a-fA-F]{3})\b|rgba?\(' -- "${ui_files[@]}" 2>/dev/null)
fi

# 3. 术语表里的禁用标识符
if [ -n "${HARNESS_FORBIDDEN_IDENTIFIERS:-}" ] && [ ${#code_files[@]} -gt 0 ]; then
  for pair in $HARNESS_FORBIDDEN_IDENTIFIERS; do
    bad="${pair%%:*}"; good="${pair#*:}"
    while IFS= read -r hit; do
      report "${hit%%:*}:$(printf '%s' "$hit" | cut -d: -f2) 使用了禁用标识符 $bad, 按 docs/glossary.md 应为 $good"
    done < <(grep -nHw -- "$bad" "${code_files[@]}" 2>/dev/null)
  done
fi

if [ "$errors" -gt 0 ]; then
  echo "[lint] $errors 个问题 (检查范围: $mode, $total 个文件)"
  exit 1
fi
echo "[lint] 通过 (检查范围: $mode, $total 个文件)"
