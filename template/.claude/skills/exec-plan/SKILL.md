---
name: exec-plan
description: 根据 spec 调研代码库，在 docs/plans/active/ 下写分阶段执行计划和验收清单。触发：出计划、做计划、拆任务、执行计划、exec plan。
argument-hint: <spec 路径>
---

# spec → 研究 → 执行计划

输入：一份状态为“已确认”的 spec（`$ARGUMENTS`）。没有 spec 或 spec 还有待定问题，先停下来让用户补齐。

这一步**不写代码**。

## 1. 研究（只读）
- 用 Explore 子 agent 并行调查：相关代码在哪、现在怎么工作、有哪些可复用的工具函数和组件、有哪些测试。每个子 agent 只返回带 `文件:行号` 的事实摘要，不要方案。
- 对照 `docs/glossary.md`、`docs/golden-principles.md`、`docs/design/DESIGN.md`、相关的 `docs/decisions/`。
- 先跑一遍全量检查，记录基线是否是绿的。基线不绿要先告诉用户。

## 2. 写计划
- 复制 `docs/plans/_template/` 到 `docs/plans/active/<slug>/`。
- “研究结论”只写事实，带出处。这一节错一行，后面错一片。
- 拆成阶段：每个阶段改完都能独立验证，并标明对应哪些验收项。按依赖顺序排，风险最大的尽量靠前。
- 写明涉及哪些文件。同一个文件尽量只出现在一个阶段里。
- 如果某些阶段互相独立、文件不重叠，可以标注“可并行”，否则默认串行。

## 3. 写验收清单
- 把 spec 的每条验收标准原样复制进 `acceptance.json`，补上 `verify`（具体怎么验证），`passes` 全部为 `false`。
- 不要改写 spec 的描述。觉得描述有问题，提出来让用户改 spec。

## 4. 请用户审
重点请用户看“研究结论”和阶段划分，这两处的错误代价最大。用户认可后，把“当前状态”写成“计划已确认。下一步：阶段 1”。

## 5. 结尾
建议用户开一个新会话开始实现。实现会话的做法：读 plan.md 和 acceptance.json → 跑检查确认基线 → 一次只做一个阶段 → 阶段做完让 `verifier` 验证、`reviewer` 审查 → `/handoff` 收尾。
