#!/usr/bin/env bash
# 跨平台冒烟测试: 在临时目录里安装骨架, 逐项验证 install.sh / lint.sh / 四个 hook.
# 用法: bash tests/run.sh
#       BASH_BIN=/bin/bash /bin/bash tests/run.sh   # macOS: 用系统自带的 bash 3.2 跑 hook (Claude Code 默认调用的就是它)
# 本文件自身也要兼容 bash 3.2: 不用关联数组, ${x,,}, mapfile 等.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# 指定了 BASH_BIN 时, 把它放到 PATH 最前面, 让 hook 内部再调用的 bash (lint.sh, bash -c) 也是它
BASH_BIN="${BASH_BIN:-bash}"
if [ "$BASH_BIN" != bash ]; then
  mkdir -p "$WORK/bin"
  ln -s "$BASH_BIN" "$WORK/bin/bash"
  PATH="$WORK/bin:$PATH"; export PATH
fi
echo "系统: $(uname -s)    bash: $(bash --version | head -n 1)"
for t in jq timeout gtimeout git; do
  printf '  %-9s %s\n' "$t" "$(command -v "$t" 2>/dev/null || echo '(无)')"
done
echo

pass=0; fail=0; skip=0
ok()   { echo "PASS  $1"; pass=$((pass + 1)); }
ng()   { echo "FAIL  $1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | sed 's/^/        | /'; fail=$((fail + 1)); }
sk()   { echo "SKIP  $1"; skip=$((skip + 1)); }
check() { # $1 描述, $2.. 条件命令; 失败时把 $out 打出来方便排查
  local name="$1"; shift
  if "$@"; then ok "$name"; else ng "$name" "${out:-}"; fi
}
has() { printf '%s' "$out" | grep -qF -- "$1"; }
cond() { eval "$1"; }   # 复合条件: check "描述" cond '[ a ] && [ b ]'

# Windows 下 Claude Code 传进来的是 C:\... 形式的路径, 测试也用这种形式
native() { if command -v cygpath >/dev/null 2>&1; then cygpath -w "$1"; else printf '%s' "$1"; fi; }
json_str() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }

new_proj() { # $1 名字 → 安装好骨架的项目目录
  local d="$WORK/$1"
  mkdir -p "$d" && bash "$ROOT/install.sh" "$d" >/dev/null && printf '%s' "$d"
}
set_conf() { # $1 项目 $2 变量名 $3 值; 追加一行, 后写的覆盖前面的
  printf '%s=%q\n' "$2" "$3" >> "$1/.claude/harness/conf.sh"
}
run_hook() { # $1 项目 $2 hook 文件名; stdin 是 hook 输入; 结果在 $rc / $out
  local p; p=$(native "$1")
  out=$(cd "$1" && CLAUDE_PROJECT_DIR="$p" bash "$1/.claude/hooks/$2" 2>&1); rc=$?
}
run_hook_without() { # $1 要隐藏的命令 $2 项目 $3 hook 文件名; hook 里 `command -v $1` 会找不到它
  local p; p=$(native "$2")
  out=$(cd "$2" && CLAUDE_PROJECT_DIR="$p" HIDE_CMD="$1" bash -c '
    command() { if [ "$1" = -v ] && [ "$2" = "$HIDE_CMD" ]; then return 1; fi; builtin command "$@"; }
    . "$0"' "$2/.claude/hooks/$3" 2>&1); rc=$?
}
run_hook_nojq() { run_hook_without jq "$@"; }   # 走无 jq 的兜底解析
edit_json() { # $1 文件绝对路径 → Edit 工具的 hook 输入
  printf '{"tool_name":"Edit","tool_input":{"file_path":"%s","old_string":"a","new_string":"b"}}' \
    "$(json_str "$(native "$1")")"
}
run_lint() { # $1 项目; 其余参数传给 lint.sh
  local p="$1"; shift
  out=$(cd "$p" && CLAUDE_PROJECT_DIR="$(native "$p")" bash .claude/harness/lint.sh "$@" 2>&1); rc=$?
}
git_q() { git -c user.name=test -c user.email=test@example.com -c core.autocrlf=false "$@"; }

echo "== install.sh =="
P=$(new_proj fresh)
out=""
n_tpl=$(find "$ROOT/template" -type f | wc -l); n_got=$(cd "$P" && find . -type f | wc -l)
check "全新安装复制了全部文件 ($((n_tpl)) 个)" [ "$((n_tpl))" = "$((n_got))" ]
check "全新安装不留跳过清单" [ ! -e "$P/.claude/state/install-skipped.txt" ]
check "hook 和 lint 有执行权限" cond '[ -x "$P/.claude/hooks/stop-check.sh" ] && [ -x "$P/.claude/harness/lint.sh" ]'

D="$WORK/existing"; mkdir -p "$D"; echo "# 原有内容" > "$D/CLAUDE.md"
out=$(bash "$ROOT/install.sh" "$D" 2>&1)
list="$D/.claude/state/install-skipped.txt"
check "已存在的 CLAUDE.md 不被覆盖" grep -qx "# 原有内容" "$D/CLAUDE.md"
check "跳过清单列出 CLAUDE.md" grep -qx "CLAUDE.md" "$list"
check "跳过清单第一行是可访问的模板目录" [ -f "$(head -n 1 "$list")/CLAUDE.md" ]
readme=$(printf '%s\n' "$out" | sed -n 's/^  读 \(.*README\.md\)，.*/\1/p')
check "安装结束时提示的 README 路径可访问" grep -q "^## 初始化" "$readme"
check "模板里不再有 harness-setup" [ ! -e "$P/.claude/skills/harness-setup" ]

echo "== lint.sh =="
run_lint "$P" --all
check "全新安装 lint --all 通过" [ "$rc" = 0 ]

L=$(new_proj lintbad)
mkdir -p "$L/src/ui"
printf 'echo hi\r\n' > "$L/bad.sh"
printf 'ok\n\304\343\272\303\n' > "$L/gbk.md"                   # 第 2 行是 GBK 编码的“你好”
# 合法 UTF-8, 但多字节字符正好跨在第 1024 字节上 (macOS 的 iconv 会误判这种文件)
{ head -c 1023 /dev/zero | tr '\0' a; printf '中文 ✓ 😀\n'; } > "$L/boundary.md"
echo 'const m = new Customer()' > "$L/src/a.ts"
echo '.a { color: #ff0000; }' > "$L/src/ui/a.css"
set_conf "$L" HARNESS_FORBIDDEN_IDENTIFIERS "Customer:Member"
set_conf "$L" HARNESS_LINT_UI_DIRS "src/ui"
run_lint "$L" --all
check "有问题时 lint 返回非 0" [ "$rc" != 0 ]
check "lint 发现 CRLF 的 shell 脚本" has "bad.sh:1 shell 脚本含 CRLF"
check "lint 发现非 UTF-8 文件并报出行号" has "gbk.md:2 不是合法 UTF-8"
check "lint 不误报跨 1024 字节边界的 UTF-8" cond '! has "boundary.md"'
check "lint 读到 conf.sh 并拦截禁用标识符" has "src/a.ts:1 使用了禁用标识符 Customer"
check "lint 读到 conf.sh 并拦截硬编码颜色" has "src/ui/a.css:1 硬编码颜色"

echo "== protect-paths.sh =="
G=$(new_proj protect)
mkdir -p "$G/tests"; touch "$G/tests/old.test.ts"
set_conf "$G" HARNESS_PROTECTED_ALWAYS "src/gen/*"
set_conf "$G" HARNESS_PROTECTED_EXISTING "tests/*"
for mode in jq nojq; do
  if [ "$mode" = jq ] && ! command -v jq >/dev/null 2>&1; then sk "有 jq 时的解析 (没有 jq)"; continue; fi
  runner=run_hook; [ "$mode" = nojq ] && runner=run_hook_nojq
  $runner "$G" protect-paths.sh < <(edit_json "$G/src/gen/a.ts")
  check "[$mode] 拦截 HARNESS_PROTECTED_ALWAYS" [ "$rc" = 2 ]
  $runner "$G" protect-paths.sh < <(edit_json "$G/src/app.ts")
  check "[$mode] 放行普通文件" [ "$rc" = 0 ]
  $runner "$G" protect-paths.sh < <(edit_json "$G/tests/old.test.ts")
  check "[$mode] 拦截修改已存在的测试" [ "$rc" = 2 ]
  $runner "$G" protect-paths.sh < <(edit_json "$G/tests/new.test.ts")
  check "[$mode] 放行新建测试" [ "$rc" = 0 ]
done

echo "== post-edit-format.sh =="
F=$(new_proj format)
set_conf "$F" HARNESS_FORMAT_CMD "touch {file}.fmt"
mkdir -p "$F/src"
for name in "中文 文件.ts" "it's.ts"; do
  touch "$F/src/$name"
  run_hook "$F" post-edit-format.sh < <(edit_json "$F/src/$name")
  check "格式化命令能处理文件名: $name" [ -f "$F/src/$name.fmt" ]
done

echo "== stop-check.sh =="
if command -v git >/dev/null 2>&1; then
  S=$(new_proj stop)
  set_conf "$S" HARNESS_CHECK_CMD "exit 1"
  (cd "$S" && git_q init -q && git_q add -A && git_q commit -qm init)
  run_hook "$S" stop-check.sh <<< '{}'
  check "工作区干净时直接放行" [ "$rc" = 0 ]

  echo change > "$S/a.txt"
  run_hook "$S" stop-check.sh <<< '{}'
  check "检查失败时打回 (exit 2)" cond '[ "$rc" = 2 ] && has "检查未通过"'
  run_hook "$S" stop-check.sh <<< '{"stop_hook_active": true}'
  check "失败后没有新改动又结束时放行" [ "$rc" = 0 ]

  set_conf "$S" HARNESS_CHECK_CMD "echo x >> $(printf '%q' "$WORK/ran")"
  run_hook "$S" stop-check.sh <<< '{}'
  check "检查通过时放行" [ "$rc" = 0 ]
  run_hook "$S" stop-check.sh <<< '{}'
  out="检查命令运行次数: $(cat "$WORK/ran" 2>/dev/null | wc -l)"
  check "同一状态通过后不再重复检查" [ "$(($(cat "$WORK/ran" 2>/dev/null | wc -l)))" = 1 ]

  if command -v timeout >/dev/null 2>&1 || command -v gtimeout >/dev/null 2>&1; then
    set_conf "$S" HARNESS_CHECK_CMD "sleep 8"
    set_conf "$S" HARNESS_CHECK_TIMEOUT "2"
    start=$SECONDS
    run_hook "$S" stop-check.sh <<< '{}'
    took=$((SECONDS - start))
    out="$out
耗时 ${took} 秒"
    check "检查超时会被中断并报告" cond '[ "$rc" = 2 ] && [ "$took" -lt 7 ] && has "超时"'
  else
    sk "检查超时 (没有 timeout / gtimeout)"
  fi

  # 装了 coreutils 的 Mac 上可能只有 gtimeout; 遮住 timeout, 确认会改用 gtimeout
  if command -v gtimeout >/dev/null 2>&1; then
    start=$SECONDS
    run_hook_without timeout "$S" stop-check.sh <<< '{}'
    took=$((SECONDS - start))
    out="$out
耗时 ${took} 秒"
    check "没有 timeout 时改用 gtimeout 中断超时" cond '[ "$rc" = 2 ] && [ "$took" -lt 7 ] && has "超时"'
  else
    sk "只有 gtimeout 时的超时 (没有 gtimeout)"
  fi
else
  sk "git 项目里的 Stop 检查 (没有 git)"
fi

N=$(new_proj nogit)
set_conf "$N" HARNESS_CHECK_CMD "exit 1"
run_hook "$N" stop-check.sh <<< '{}'
check "非 git 项目: 检查失败时打回" [ "$rc" = 2 ]
set_conf "$N" HARNESS_CHECK_CMD "true"
run_hook "$N" stop-check.sh <<< '{}'
check "非 git 项目: 检查通过时放行" [ "$rc" = 0 ]

echo "== session-start.sh =="
T=$(new_proj session)
mkdir -p "$T/docs/plans/active/demo"
printf '# 计划\n\n## 当前状态\n<!-- 说明 -->\n阶段 2 进行中\n\n## 下一步\n' > "$T/docs/plans/active/demo/plan.md"
mkdir -p "$T/.claude/state"; touch "$T/.claude/state/last-fail"
run_hook "$T" session-start.sh < /dev/null
check "注入进行中的计划状态" has "阶段 2 进行中"
check "提示上次检查未通过" has "上次会话结束时检查未通过"

echo
echo "通过 $pass, 失败 $fail, 跳过 $skip"
[ "$fail" = 0 ]
