# cc-harness-zh：面向中文团队的 Claude Code harness 骨架

一套不绑定语言和技术栈的起步骨架，老项目和全新项目都能用。装进项目后让 AI 按本文「初始化」一节填好占位符；之后的增减按真实遇到的问题来，不靠事先设计。

## 快速开始（给人看）

1. 安装。在 Git Bash 里运行（新项目先建一个空目录，建议先 `git init`）：
   ```bash
   bash cc-harness-zh/install.sh <项目目录>
   ```
2. 在项目目录里打开 Claude Code，信任这个文件夹（项目级 hook 才会运行），然后对它说：
   ```
   读 <cc-harness-zh 的完整路径>/README.md，按「初始化」一节给这个项目做初始化
   ```
   `install.sh` 结束时会打印这句话，路径已经填好，直接复制即可。
3. 新项目：初始化只会填项目说明，之后直接开始写。等项目能跑起来、有了测试，或者换了技术栈，再对 AI 说一遍同样的话，它会把检查命令配上。

## 初始化（给 AI 的执行说明）

> 用户让你按这一节初始化时，在**目标项目**（不是 cc-harness-zh 仓库）里按顺序执行下面的步骤。这一节可以重复执行，每次都按项目当前的状态来。

### 规则
- 推断不出来的保持 `<填写>` 或留空，不要编。宁可少填。
- 每个拟填值都要有出处：`文件:行号`，或“用户回答”。
- `HARNESS_CHECK_CMD` 写入前必须实际跑过。
- `.claude/harness/conf.sh` 的原则是“默认几乎全关”。可选项只列出建议，用户明确要开才写入。
- 每个文件写入前，先给用户看 diff。

### 第 0 步：判断项目状态
harness 自带的文件是：`CLAUDE.md`、`.claude/`、`docs/`、`.editorconfig`、`.gitattributes`。除此之外：

- **没有任何代码或项目配置文件（全新项目）**：问用户一两句话的项目说明，写进 `CLAUDE.md` 开头；`HARNESS_CHECK_CMD` 保持为空；有 `.claude/state/install-skipped.txt` 就做第 4 步；然后做第 6、7 步。其余步骤跳过。结尾告诉用户：检查命令为空时，Stop hook 只做编码检查，不会拦着他写原型；项目能跑起来以后，再让你按这一节做一次。
- **否则**：从第 1 步开始。

### 第 1 步：只读调查
用 Explore 子 agent 并行调查下表各项。每项只返回“值 + 出处”或“未找到”，不要方案。

| 项 | 填到哪 | 怎么找 |
|---|---|---|
| 全量检查命令 | `.claude/harness/conf.sh` 的 `HARNESS_CHECK_CMD` | 优先照抄 CI 配置（`.github/workflows/`、`.gitlab-ci.yml`、`Jenkinsfile` 等）里实际跑的 lint、类型检查、测试步骤；其次是 `package.json` 的 scripts、`Makefile`、`pyproject.toml` 之类。合成一条命令 |
| 安装依赖、跑单个测试、启动应用 | `CLAUDE.md`「命令」 | 同上，再加项目 README |
| 项目一句话说明 | `CLAUDE.md` 开头 | 项目 README；没有就问用户 |
| 业务代码目录 | `HARNESS_CODE_DIRS` | 目录结构 |
| UI 文件位置 | `.claude/rules/ui.md` 的 `paths:` | 前端框架的约定目录 |
| 测试文件位置 | `.claude/rules/tests.md` 的 `paths:` | 测试框架配置、已有测试文件 |
| grep 搜不到或容易搜错的位置 | `CLAUDE.md`「代码导航」 | 用户可见文案、错误码的统一定义处；生成代码和第三方代码目录（以及它们的源头）；配置驱动的路由、依赖注入或插件的注册处；monorepo 里业务模块和包的对应关系。项目里没有的就不填 |
| 可选：格式化命令 | `HARNESS_FORMAT_CMD` | 项目里已经配置好的 formatter（有配置文件才算） |
| 可选：受保护路径 | `HARNESS_PROTECTED_ALWAYS` / `HARNESS_PROTECTED_EXISTING` | 生成代码、vendor、已有测试目录 |

项目没有 UI 时，建议删掉 `.claude/rules/ui.md`；没有测试时，`tests.md` 也一样处理。删之前先问用户。

### 第 2 步：列表请用户确认
给出一张表：`项 | 拟填值 | 依据 | 把握（高/低）`。把握低的、有多个候选的，用 AskUserQuestion 给选项问。

“代码导航”的每一条都要说明为什么 grep 找不到。说不出来的，就是读代码能发现的，不要写。

### 第 3 步：跑通检查命令
实际运行拟定的 `HARNESS_CHECK_CMD`（耗时长就放到后台运行），记录能不能跑、耗时多少、基线是不是全绿。

- 跑不起来（缺依赖、缺环境）：不写入，告诉用户缺什么。
- 能跑但基线不绿：先告诉用户，写入后每轮结束 Stop hook 都会因为已有的失败把 Claude 打回去。让用户选：先修基线；暂时把命令缩小到能通过的部分；先在 `.claude/settings.local.json` 的 `env` 里设 `"HARNESS_STOP_CHECK": "0"` 关掉 Stop 检查。
- 耗时超过 `HARNESS_CHECK_TIMEOUT`：建议缩小范围，或者调大超时。调大时要同时改 `.claude/settings.json` 里 Stop hook 的 `timeout`。

### 第 4 步：合并安装时跳过的文件
读 `.claude/state/install-skipped.txt`。这个文件由 `install.sh` 写入：第一行是模板目录（即本 README 旁边的 `template/`），后面每行是一个被跳过的文件。文件不存在就跳过这一步；模板目录已经不在了，就问用户 cc-harness-zh 放在哪。和模板内容完全相同的文件直接忽略（重复运行 `install.sh` 时，所有文件都会被列进来）。

- `CLAUDE.md`：保留项目原有的内容，把模板里有、原文件没有的节并进去。同一个主题两边都写了的，以原有内容为准，并把差异指出来。合并后仍然控制在 100 行左右。
- `.claude/settings.json`：按键合并。`hooks` 里追加模板的四个 hook，不删已有的 hook；`permissions.deny` 取并集；`env` 里已有的键不覆盖。
- `.gitattributes`、`.editorconfig`：追加模板里有、原文件没有的规则。和已有规则冲突的（比如换行符），列出来问用户。
- 其他文件：给出差异，问用户怎么处理。

### 第 5 步：写入
- 只写用户确认过的项。
- `CLAUDE.md` 里要填的内容写成正文，不要写在 `<!-- -->` 注释里。Claude Code 加载 `CLAUDE.md` 时会去掉 HTML 注释，写在注释里的模型看不到。注释里的填写说明保留，给人看。

### 第 6 步：记录
- 在 `docs/harness/evolution-log.md` 的“初始化”那一行补上日期（已经有日期就不动），再追加一行，记录这次填了哪些项、哪些留空。
- 删掉 `.claude/state/install-skipped.txt`。

### 第 7 步：结尾
用几行话告诉用户：

- 填了什么、留空了什么。留空的项对照下面「之后按需打开」，说明什么时候需要再填。
- 基线检查的结果（没跑的说明原因）。
- 还需要手动做的事：重开会话后运行 `/hooks`，确认四个 hook 都已加载。

### 之后按需打开
出现对应问题时再做，不要在初始化时预先打开：

- 开始出现命名不统一 → 填 `docs/glossary.md`，同步 `HARNESS_FORBIDDEN_IDENTIFIERS`。
- 找代码绕路或找错地方 → 业务概念的位置填进 `docs/glossary.md` 的“主要位置”，其他 grep 找不到的位置（生成代码、配置驱动的入口、文案和错误码定义处等）写进 `CLAUDE.md` 的“代码导航”。
- 仓库大、文本搜索噪音多 → 给 Claude Code 装对应语言的 LSP 插件，用“跳转到定义 / 查找引用”代替 grep；把生成代码和 vendor 目录加进忽略文件。
- 有 UI → 填 `docs/design/DESIGN.md` 的 token 和范例页面，设置 `HARNESS_LINT_UI_DIRS`。
- 模型改过不该改的测试或生成代码 → 设置 `HARNESS_PROTECTED_EXISTING` / `HARNESS_PROTECTED_ALWAYS`。
- 格式经常不对 → 设置 `HARNESS_FORMAT_CMD`。
- 个人偏好 → 写在 `CLAUDE.local.md`（加进 `.gitignore`），不要写进 `CLAUDE.md`。

## 三个原则
1. **只补模型看不见、做不到、做不稳的东西。** 每个组件都对应一个“模型做不到什么”的假设。说不出这个假设的组件不加；模型升级后假设不成立了，就删掉。
2. **能用机器检验的，就不用文字要求。** CLAUDE.md 是建议，模型可以判断某条不适用；hook、lint、测试是硬约束。凡是出错就会返工的地方，最后都要落到能跑出通过/失败的检查上。
3. **规则从失败里长出来。** 初始几乎是空的。每次纠正都问一句“这个该放在哪一层”（见 `/harness-retro`），并定期做减法。

## 结构：六层分别对应哪些文件

| 层 | 解决什么 | 文件 |
|---|---|---|
| L0 环境 | 能安全地放手跑、不被编码问题坑 | `.claude/settings.json`（deny 规则、UTF-8 环境变量）、`.gitattributes`、`.editorconfig` |
| L1 知识 | 记住模型自己看不到的东西（包括 grep 找不到的代码位置） | `CLAUDE.md`（含“代码导航”）、`.claude/rules/`、`docs/glossary.md`（含“主要位置”）、`docs/decisions/`、`docs/design/DESIGN.md`、`docs/golden-principles.md` |
| L2 流程 | 先想清楚再动手（按任务大小分档） | `CLAUDE.md` 的分档说明、skill：`/spec`、`/exec-plan`、`/handoff`；`docs/specs/`、`docs/plans/` |
| L3 验证 | 防止“看起来做完了” | Stop hook `stop-check.sh`、`acceptance.json`、子 agent `verifier`、`reviewer` |
| L4 约束 | 防止各个局部各写各的 | `.claude/harness/lint.sh`（编码 / 硬编码颜色 / 禁用标识符）、`protect-paths.sh`、设计 token |
| L5 熵治理 | 防止越写越乱 | 子 agent `gardener` |
| 演进 | 让 harness 本身跟着问题和模型变化 | 本文「初始化」、skill `/harness-retro`、`docs/harness/evolution-log.md` |

```
template/
├── CLAUDE.md                       ≤100 行：命令、任务分档、完成的定义、文档权威、语言约定、代码导航
├── .gitattributes / .editorconfig  统一 UTF-8 + LF
├── .claude/
│   ├── settings.json               hooks 注册、deny 规则、UTF-8 环境变量
│   ├── harness/conf.sh             所有可调项都在这一个文件
│   ├── harness/lint.sh             与技术栈无关的轻量检查
│   ├── hooks/                      session-start / protect-paths / post-edit-format / stop-check
│   ├── rules/                      ui.md、tests.md（按路径自动加载）
│   ├── skills/                     spec、exec-plan、handoff、harness-retro
│   └── agents/                     reviewer、verifier、gardener
└── docs/
    ├── README.md                   文档地图 + 冲突时听谁的
    ├── glossary.md                 术语 → 唯一标识符 → 主要位置
    ├── golden-principles.md
    ├── specs/_template.md
    ├── plans/{active,completed,_template}/
    ├── decisions/                  只追加的决策记录
    ├── design/DESIGN.md            token（YAML）+ 规则（正文）
    └── harness/evolution-log.md    harness 变更记录 + 月度指标
```

## 安装细节

需要 bash（Windows 上就是 Claude Code 依赖的 Git Bash）。Windows 下请在 Git Bash 里运行；在 PowerShell 里直接输入 `bash`，可能调到的是 WSL 的 bash。

hooks 由 Claude Code 通过 bash 执行（Windows 上是 Git Bash），无需额外配置；只依赖 bash 和 coreutils，`jq` 有就用，没有也能工作。Linux、macOS（包括系统自带的 bash 3.2 和 BSD 工具）、Windows Git Bash 都支持，见下面的“测试”。

macOS 默认没有 `timeout` 命令，这时 `HARNESS_CHECK_TIMEOUT` 不生效，检查卡住只能等 Stop hook 自己的超时。需要的话运行 `brew install coreutils`，脚本会自动改用 `gtimeout`。

已存在的文件不会被覆盖，脚本最后会列出跳过的文件（常见的是 `CLAUDE.md`、`.gitattributes`、`.claude/settings.json`），清单同时写进 `.claude/state/install-skipped.txt`，初始化时由 AI 合并（见「初始化」第 4 步）。

## 日常怎么用

| 档位 | 什么时候 | 怎么做 |
|---|---|---|
| 小 | 单文件、意图明确 | 直接说。结束时 Stop hook 自动检查 |
| 中 | 几个文件、有设计选择 | 用 Plan mode 出计划 → 你看一眼 → 实现 |
| 大 | 跨模块、跨会话、要无人值守 | `/spec` → **新会话** `/exec-plan <spec>` → **新会话**逐阶段实现 → `verifier` 验证 + `reviewer` 审查 → `/handoff` |

判断依据是“这个决定做错会污染多少后续代码”，而不是代码量。

几个习惯：
- **同一件事纠正两次还不对**：别纠正第三次，`/clear` 后把学到的东西写进一个新 prompt；如果是规律性问题，运行 `/harness-retro`。
- **要证据**：“完成”必须附带检查命令和输出。Stop hook 管的是“检查能不能过”，“检查是否覆盖了需求”要靠 `acceptance.json` 和 `verifier`。
- **同一个页面、功能或模块只让一个 agent 写**。要并行就按模块切，每个模块一个 worktree 会话。
- **每月**在 `docs/harness/evolution-log.md` 填一次指标；**换模型后**运行 `/harness-retro audit` 做减法。

## 中文团队的几处特殊设计

- **文档用中文，标识符用英文，命令和路径原样保留。** 人审 spec 和计划最有价值，用母语审得更快，也更容易看出理解偏差。
- **术语表放在 L1 的核心位置，并且能由 lint 强制。** 中文同义词多（用户/客户/会员/账号），再加一层中英翻译，同一个概念在不同会话里被翻成不同名字，是前后矛盾的主要来源之一。
- **“最小改动”和“放开做”两个固定说法。** 对应中文口语里“优化一下”“完善下”这类范围模糊的要求。没说时默认最小改动，但结尾要列出注意到但没做的事。
- **skill 和子 agent 的 description 用中文写，触发词里保留团队常说的英文词（review、spec、handoff 等）。** Claude 根据 description 的语义决定是否自动调用，只写英文时，中文指令可能匹配不上；再写一遍英文翻译则只会多占上下文。`name` 仍用英文，因为它是斜杠命令，属于标识符。
- **编码问题放在 L0 处理。** 中文 Windows 控制台默认 GBK，脚本输出乱码时，agent 会在误读的输出上推理，看起来就像幻觉。所以统一了 UTF-8 环境变量、LF 换行，lint 也会检查非 UTF-8 文件和带 CRLF 的 shell 脚本。
- **验证依赖要预先装好。** 浏览器自动化、包管理源、MCP 服务在国内网络下可能不稳定，验证工具一旦不可用，agent 就会退回到“看起来做完了”。验证环境应该放在本地或容器里，不要在运行时临时下载。

## 关键取舍

| 取舍 | 选择 | 理由 |
|---|---|---|
| 安装方式 | 脚本复制固定文件，AI 按本文「初始化」只负责按项目填空和合并 | hook 和 lint 里有踩坑后才写对的细节，每次让 agent 重新生成会丢，各项目的 harness 也会越来越不一样 |
| 代码位置信息 | 只记 grep 找不到的，从“找错地方”的失败里补 | 完整的代码地图过时快，大部分内容读代码就能得到 |
| 流程轻重 | 三档，只有大任务走完整流程 | 每个改动都走全流程，团队很快会绕开它 |
| spec 写什么 | 验收标准和约束，不写实现 | 规格写得太细，一处错会层层传导 |
| 状态放哪 | 文件和 git；压缩摘要不作为唯一来源 | 压缩有损，而且看不到丢了什么 |
| 计划 vs 决策 | 计划可以丢掉重写，决策只追加 | 前后矛盾多半是因为没人记得当初为什么这么定 |
| 子 agent | 读、审、验证可以并行；写只给一个 | 并行写会产生互相冲突的隐含决策 |
| 子 agent 模型 | gardener、verifier 用 sonnet；reviewer 用 inherit | 巡检和验证以执行为主，结论由人或主会话复核，可以用便宜的模型；审查要抓写代码时漏掉的问题，推理能力不能低于写代码的模型，又不想写死 opus，所以跟随主会话 |
| 角色扮演式“AI 团队” | 不做 | 交接损耗大，又不带来新信息 |
| 状态文件格式 | 验收清单用 JSON，叙述用 Markdown | JSON 更不容易被模型随手改写 |
| hook 数量 | 4 个，配置默认几乎全关 | 每个 hook 都会误伤，也需要有人维护 |
| lint 范围 | 默认只查改动过的文件 | 不让历史问题挡住当前工作，同时新代码不再变坏 |
| 检查频率 | 只在有“未验证的改动”时跑，同一状态通过一次就不再跑 | 光是回答问题也跑全量测试，代价太高 |

## Stop hook 的行为细节

- 工作区干净、或者当前改动已经验证通过过 → 直接放行。
- 先跑 `lint.sh`，再跑 `HARNESS_CHECK_CMD`。完整日志写到 `.claude/state/last-check.log`，只把错误行和日志末尾发回给 Claude，避免把上下文塞满。
- 失败 → 打回给 Claude 继续修。如果 Claude 在失败后**没做任何改动**又结束了，说明它决定停下来向你说明情况，这时放行，避免空转（Claude Code 自身还有连续 8 次拦截的上限）。
- 临时关闭：在 `.claude/settings.local.json` 里加 `"env": { "HARNESS_STOP_CHECK": "0" }`。
- 非 git 项目会退化成“有文件比上次通过时新就检查”。

## 测试

`tests/run.sh` 是冒烟测试：在临时目录里安装骨架，逐项验证 `install.sh`、`lint.sh` 和四个 hook（包括无 jq 的兜底解析、中文和带引号的文件名、检查超时）。

```bash
bash tests/run.sh
```

`.github/workflows/harness-test.yml` 会在每次 push 和 PR 时，在 Linux、macOS（系统自带的 `/bin/bash` 3.2 和 BSD 工具；另一份额外装了 coreutils，用来验证 `gtimeout`）、Windows Git Bash 上各跑一遍。改了 hook 或 lint 之后，没有 Mac 也能靠它确认 macOS 上没坏。

## 已知局限和可以加的东西

- `acceptance.json` 的“只改 passes”目前靠说明约束。如果发现模型改了描述，可以再加一个 PreToolUse hook 去比对。
- `protect-paths.sh` 只拦截文件编辑工具，拦不住用 Bash 改文件。真正的安全边界要靠 deny 规则和沙箱。
- harness 自身的文件（`.claude/`）没有加保护，以便 `/harness-retro` 修改。团队规模大了以后，可以用 `HARNESS_PROTECTED_ALWAYS` 把它保护起来，改为人工修改。
- 硬编码颜色的检查是基于正则的，会有误报（比如注释里的 `#123`），只建议在 UI 目录里开启。项目有自己的 linter（如 stylelint）时，应该优先用它。
- “主要位置”和“代码导航”里的路径过时了不会被立即发现，目前靠 `gardener` 巡检。如果出现过时路径把 agent 带偏的情况，可以给 `lint.sh` 加一项：检查这两处引用的路径是否存在。
- 没有内置浏览器自动化。有 UI 的项目建议接一个浏览器 MCP 或使用 Claude Code 的 Chrome 集成，让 `verifier` 能真正点击页面。
