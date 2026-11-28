#!/usr/bin/env bash
# 公共函数: 项目根目录, 读取配置, 解析 hook 输入, 路径归一化.
# 只依赖 bash + coreutils (Git Bash / macOS / Linux 都有), jq 可选.

PROJ="${CLAUDE_PROJECT_DIR:-$(pwd)}"
STATE_DIR="$PROJ/.claude/state"
CONF="$PROJ/.claude/harness/conf.sh"

# 读取配置; 去掉 CR, 防止 Windows 换行导致变量值末尾带 \r.
# 用 eval 而不是 `. <(...)`: macOS 自带的 bash 3.2 source 进程替换时什么都读不到, 也不报错.
if [ -f "$CONF" ]; then
  eval "$(tr -d '\r' < "$CONF")"
fi

is_windows() {
  case "$(uname -s 2>/dev/null)" in MINGW*|MSYS*|CYGWIN*) return 0 ;; *) return 1 ;; esac
}

# 从 stdin 的 hook JSON 里取 tool_input 下的字符串字段. $1 = 字段名
json_tool_field() {
  local key="$1" raw
  raw=$(cat)
  if command -v jq >/dev/null 2>&1; then
    printf '%s' "$raw" | jq -r --arg k "$key" '.tool_input[$k] // empty' 2>/dev/null | tr -d '\r'
    return
  fi
  # 无 jq 的兜底: 匹配 "key": "value" (支持 value 里的转义字符), 再反转义 \\ 和 \"
  printf '%s' "$raw" \
    | grep -oE "\"$key\"[[:space:]]*:[[:space:]]*\"([^\"\\\\]|\\\\.)*\"" \
    | head -n 1 \
    | sed -E "s/^\"$key\"[[:space:]]*:[[:space:]]*\"//; s/\"\$//" \
    | sed -E 's/\\\\/\x01/g; s/\\"/"/g; s/\x01/\\/g'
}

# 反斜杠转正斜杠; Windows 下把 /c/xxx 统一成 c:/xxx
to_slash() {
  local p="${1//\\//}"
  if is_windows; then
    p=$(printf '%s' "$p" | sed -E 's#^/([a-zA-Z])/#\1:/#')
  fi
  printf '%s' "$p"
}

lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# 把文件路径转成相对项目根目录的路径 (不在项目内则原样返回)
rel_path() {
  local p root lp lr
  p=$(to_slash "$1")
  root=$(to_slash "$PROJ")
  root="${root%/}"
  if is_windows; then lp=$(lower "$p"); lr=$(lower "$root"); else lp="$p"; lr="$root"; fi
  case "$lp" in
    "$lr"/*) p="${p:${#root}+1}" ;;
  esac
  p="${p#./}"
  printf '%s' "$p"
}
