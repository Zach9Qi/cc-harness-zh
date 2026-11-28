# 执行计划

只有“大”档任务才建计划目录；中档任务用 Plan mode 即可，不留文件。

```
plans/
├── active/<slug>/        进行中
│   ├── plan.md           研究结论 + 分阶段计划 + 当前状态 + 进度日志
│   └── acceptance.json   验收清单，来自 spec 的验收标准
├── completed/<slug>/     完成后整个目录移过来
└── _template/            新建时复制
```

规则：
- **计划可以丢掉重写**：计划乱了、方向错了、spec 改了，直接重新生成，比在旧计划上打补丁便宜。
- **acceptance.json 只改 `passes` 和 `evidence`**：不删条目、不改描述。条目有问题，回到 spec 去改，再重新生成。
- `passes` 只有在实际验证过后才能改成 `true`，`evidence` 写验证命令和结果摘要，或者截图的路径。
- **当前状态**一节每次收尾时**重写**（不是追加），SessionStart hook 会把它的第一行注入新会话。
- **进度日志**只追加，每条一两行。
