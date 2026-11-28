---
name: harness-setup
description: 安装后初始化 harness：读这个项目，推断检查命令、目录和代码导航信息，合并安装时跳过的文件，经用户确认、实际跑通后写入。刚装完 harness 时手动运行一次。
disable-model-invocation: true
---

# 初始化 harness

目标：把 README「首日配置清单」里要人填的占位符，换成从这个项目里查出来、用户确认过、实际跑通过的值。

- 推断不出来的保持 `<填写>` 或留空，不要编。宁可少填。
- 每个拟填值都要有出处（`文件:行号`）。
- 检查命令写进去之前必须实际跑过。
- `conf.sh` 的原则是“默认几乎全关”。可选项只列出建议，用户明确要开才写入。

## 1. 只读调查

用 Explore 子 agent 并行调查下表各项。每项只返回“值 + 出处”或“未找到”，不要方案。

| 项 | 填到哪 | 怎么找 |
|---|---|---|
| 全量检查命令 | `.claude/harness/conf.sh` 的 `HARNESS_CHECK_CMD` | 优先照抄 CI 配置（`.github/workflows/`、`.gitlab-ci.yml`、`Jenkinsfile` 等）里实际跑的 lint、类型检查、测试步骤；其次是 `package.json` 的 scripts、`Makefile`、`pyproject.toml` 之类。合成一条命令 |
| 安装依赖、跑单个测试、启动应用 | `CLAUDE.md`「命令」 | 同上，再加 README |
| 项目一句话说明 | `CLAUDE.md` 开头 | README |
| 业务代码目录 | `HARNESS_CODE_DIRS` | 目录结构 |
| UI 文件位置 | `.claude/rules/ui.md` 的 `paths:` | 前端框架的约定目录 |
| 测试文件位置 | `.claude/rules/tests.md` 的 `paths:` | 测试框架配置、已有测试文件 |
| grep 搜不到或容易搜错的位置 | `CLAUDE.md`「代码导航」 | 用户可见文案、错误码的统一定义处；生成代码和第三方代码目录（以及它们的源头）；配置驱动的路由、依赖注入或插件的注册处；monorepo 里业务模块和包的对应关系。项目里没有的就不填 |
| 可选：格式化命令 | `HARNESS_FORMAT_CMD` | 项目里已经配置好的 formatter（有配置文件才算） |
| 可选：受保护路径 | `HARNESS_PROTECTED_ALWAYS` / `HARNESS_PROTECTED_EXISTING` | 生成代码、vendor、已有测试目录 |

项目没有 UI 时，建议删掉 `.claude/rules/ui.md`；没有测试时，`tests.md` 也一样处理。删之前先问用户。

## 2. 列表请用户确认

给出一张表：`项 | 拟填值 | 依据 | 把握（高/低）`。把握低的、有多个候选的，用 AskUserQuestion 给选项问。

“代码导航”的每一条都要说明为什么 grep 找不到。说不出来的，就是读代码能发现的，不要写。

## 3. 跑通检查命令

实际运行拟定的 `HARNESS_CHECK_CMD`（耗时长就放到后台运行），记录能不能跑、耗时多少、基线是不是全绿。

- 跑不起来（缺依赖、缺环境）：不写入，告诉用户缺什么。
- 能跑但基线不绿：先告诉用户，写入后每轮结束 Stop hook 都会因为已有的失败把 Claude 打回去。让用户选：先修基线；暂时把命令缩小到能通过的部分；先在 `.claude/settings.local.json` 的 `env` 里设 `"HARNESS_STOP_CHECK": "0"` 关掉 Stop 检查。
- 耗时超过 `HARNESS_CHECK_TIMEOUT`：建议缩小范围，或者调大超时。调大时要同时改 `.claude/settings.json` 里 Stop hook 的 `timeout`。

## 4. 合并安装时跳过的文件

读 `.claude/state/install-skipped.txt`。这个文件由 `install.sh` 写入：第一行是模板目录，后面每行是一个被跳过的文件。文件不存在就跳过这一步；模板目录已经不在了，就问用户 cc-harness-zh 放在哪。和模板内容完全相同的文件直接忽略（重复运行 `install.sh` 时，所有文件都会被列进来）。

- `CLAUDE.md`：保留项目原有的内容，把模板里有、原文件没有的节并进去。同一个主题两边都写了的，以原有内容为准，并把差异指出来。合并后仍然控制在 100 行左右。
- `.claude/settings.json`：按键合并。`hooks` 里追加模板的四个 hook，不删已有的 hook；`permissions.deny` 取并集；`env` 里已有的键不覆盖。
- `.gitattributes`、`.editorconfig`：追加模板里有、原文件没有的规则。和已有规则冲突的（比如换行符），列出来问用户。
- 其他文件：给出差异，问用户怎么处理。

每个文件写入前，先给用户看合并后的 diff。

## 5. 写入并记录

- 只写用户确认过的项。
- `CLAUDE.md` 里要填的内容写成正文，不要写在 `<!-- -->` 注释里。Claude Code 加载 `CLAUDE.md` 时会去掉 HTML 注释，写在注释里的模型看不到。注释里的填写说明保留，给人看。
- 在 `docs/harness/evolution-log.md` 的“初始化”那一行补上日期，再追加一行，记录 `/harness-setup` 填了哪些项、哪些留空。
- 删掉 `.claude/state/install-skipped.txt`。

## 6. 结尾

用几行话告诉用户：

- 填了什么、留空了什么。留空的项对照 README「首日配置清单」的“按需”部分，说明什么时候需要再填。
- 基线检查的结果。
- 还需要手动做的事：重开会话后运行 `/hooks`，确认四个 hook 都已加载；第一次打开时要信任这个文件夹，项目级 hook 才会运行。
