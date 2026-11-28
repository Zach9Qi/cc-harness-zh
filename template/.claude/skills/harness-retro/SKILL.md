---
name: harness-retro
description: 调整 harness 本身：把反复出现的纠正升级到合适的层，或者定期做减法。用法：/harness-retro（升级）或 /harness-retro audit（减法）。
argument-hint: "[audit]"
disable-model-invocation: true
---

# 调整 harness

harness 的每个组件都对应一个“模型自己做不到什么”的假设。这个 skill 只做两件事：把真实发生的问题放到合适的层；把已经不起作用的东西删掉。

所有改动先列出来给用户确认，再动手。每次改动都在 `docs/harness/evolution-log.md` 的“变更记录”追加一行。

## 模式一：升级（默认）

1. **收集问题**：回顾本次对话里用户的纠正和返工；也可以请用户描述最近反复出现的问题。每个问题写成一句话：“在什么情况下，Claude 做了什么，应该做什么”。
2. **判断放在哪一层**（取能解决问题的最低一层）：
   | 情况 | 放哪里 |
   |---|---|
   | 第一次出现 | 不放。对话里纠正即可 |
   | 第二次出现，是项目知识或偏好 | `CLAUDE.md` 的“坑”，一行 |
   | 只和某些目录或文件类型有关 | `.claude/rules/<名字>.md`，加 `paths:` |
   | 业务概念叫法不统一 | `docs/glossary.md`，并同步 `HARNESS_FORBIDDEN_IDENTIFIERS` |
   | 找代码绕了很久，或者找错了地方 | 和业务概念有关 → `docs/glossary.md` 的“主要位置”；其他 → `CLAUDE.md` 的“代码导航”。只记 grep 找不到的位置 |
   | 写了还会犯，或者是零例外的规则 | lint（`.claude/harness/lint.sh` 或项目自己的 linter）、测试、`HARNESS_PROTECTED_*`、deny 规则 |
   | 是一段多步骤的固定流程 | 新 skill |
   | 是代码原则，可判断是否违反 | `docs/golden-principles.md` |
3. **写成具体改动**：给出要加或改的那几行，说明对应哪个问题。规则要写成“做什么/不做什么”，不要用“重要”“务必”之类的强调词。
4. 用户确认后修改，并记录到 evolution-log。

## 模式二：减法（`audit`）

建议在换模型后、或每 3 个月做一次。

1. `CLAUDE.md` 超过 100 行，或 skill 和子 agent 的描述太长：逐条问“读代码能不能发现？”“现在的模型不写也会这么做吗？”。
2. 找出指向不存在的文件、命令、目录的条目；找出互相矛盾的条目。也可以建议用户运行 `/doctor prompt-audit`。
3. 对每个 hook、lint 规则、受保护路径：最近有没有真正拦下过东西？拦下的是不是误报？没用的或者只是个人偏好的，建议删除。
4. 回看 evolution-log 里的指标。提议删减时一次只删一个组件，下个月看指标有没有变差。
5. 列出建议删除和合并的条目，用户确认后修改并记录。
