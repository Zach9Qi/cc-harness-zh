# harness 配置 (bash 语法, 会被 hooks 和 lint.sh 读取)
# 原则: 默认几乎全关, 出了具体问题再打开对应项, 并在 docs/harness/evolution-log.md 记一笔.

# -- L3 验证 ----------------------------------------------
# 全量检查命令. Claude 每次想结束一轮时, 如果工作区有「还没验证过」的改动, Stop hook 会先跑 lint.sh 再跑它.
# 失败就把错误摘要打回给 Claude, 让它继续修. 留空 = 只跑 lint.sh.
# 例: HARNESS_CHECK_CMD="docker compose run --rm test"
#     HARNESS_CHECK_CMD="pnpm tsc --noEmit && pnpm vitest run"
HARNESS_CHECK_CMD=""

# 检查超时 (秒). 要小于 .claude/settings.json 里 Stop hook 的 timeout (默认配的 900).
HARNESS_CHECK_TIMEOUT=600

# 1 = 开启 Stop 检查; 0 = 暂时关掉 (建议写在 .claude/settings.local.json 的 env 里, 而不是改这里)
HARNESS_STOP_CHECK="${HARNESS_STOP_CHECK:-1}"

# 每次 Edit/Write 后运行的格式化命令, {file} 会替换成文件路径. 失败不阻断. 留空 = 不格式化.
# 例: HARNESS_FORMAT_CMD="npx prettier --write --ignore-unknown {file}"
HARNESS_FORMAT_CMD=""

# -- L4 约束: 受保护路径 (bash case 通配, * 可跨目录, 空格分隔, 相对项目根目录) --
# 完全不允许 Claude 编辑的路径 (生成代码, 第三方代码等)
# 例: HARNESS_PROTECTED_ALWAYS="src/gen/* vendor/*"
HARNESS_PROTECTED_ALWAYS=""

# 已存在的文件不允许编辑, 但允许新建 (典型用途: 已有测试不许改, 新测试可以写)
# 例: HARNESS_PROTECTED_EXISTING="tests/* *.test.* *_test.go */migrations/*"
HARNESS_PROTECTED_EXISTING=""

# -- L4 约束: lint.sh 的检查范围 -------------------------
# 业务代码目录 (禁用标识符检查用), 空格分隔
HARNESS_CODE_DIRS="src"

# UI 目录: 这里面禁止硬编码颜色 (#hex / rgb()), 必须用设计 token. 留空 = 不检查.
# 例: HARNESS_LINT_UI_DIRS="src/components src/pages"
HARNESS_LINT_UI_DIRS=""

# 定义 token 的文件, 不做硬编码颜色检查 (case 通配, 空格分隔)
# 例: HARNESS_LINT_TOKEN_FILES="*tokens* *theme*"
HARNESS_LINT_TOKEN_FILES="*tokens* *theme*"

# 禁用标识符: 从 docs/glossary.md 的「禁用写法」一栏同步过来. 格式为 `错误写法:正确写法`, 空格分隔, 按整词匹配.
# 例: HARNESS_FORBIDDEN_IDENTIFIERS="Customer:Member customerId:memberId"
HARNESS_FORBIDDEN_IDENTIFIERS=""

# 编码检查 (必须是 UTF-8, .sh 不能是 CRLF) 覆盖的扩展名
HARNESS_TEXT_EXT="md sh json yaml yml toml txt ts tsx js jsx vue svelte py go rs java kt cs css scss html sql"
