# 历史分支材料归档（2026-12-15）

按用户授权归档五个旧分支的独有记录，然后删除这五个分支及无需归档的 `codex/review-pr146`。这些材料只用于历史追溯，不是当前任务、设备状态或发布依据。

归档基线：`45e1e824055fcdc95101a5125a8cf9e95b8d0f22`。现有 main 的交接、测试结果和包清单均不覆盖；旧准备状态、待执行指令、版本、IP/PID/包hash只表示当时情况。

- [codex/review-pr141-source-links / docs/handoff.md](review-pr141-source-links--handoff.md) — unique-handoff-excerpt

- [codex/review-pr141-source-links / docs/reviews/pr141-mac-source-links-review.md](review-pr141-source-links--pr141-mac-source-links-review.md) — complete-document

- [codex/task143-r4-metadata-replay / docs/handoff.md](task143-r4-metadata-replay--handoff.md) — unique-handoff-excerpt

- [codex/task-013c2b-windows-report / docs/reviews/task-013c2b-windows-prepare.md](task-013c2b-windows-report--task-013c2b-windows-prepare.md) — complete-document

- [codex/task-013e2b4e-windows-receipt / docs/reviews/task-013e2b4e-windows-receipt.md](task-013e2b4e-windows-receipt--task-013e2b4e-windows-receipt.md) — complete-document

- [codex/task-013f3-d8w-dispatch / docs/handoff.md](task-013f3-d8w-dispatch--handoff.md) — unique-handoff-excerpt

- [codex/task-013f3-d8w-dispatch / docs/tasks/task-013f3-d8w.md](task-013f3-d8w-dispatch--task-013f3-d8w.md) — complete-document

## 不归档的差异

旧包清单仅缺少 main 的 snapshot_stage/current_progress 字段；旧实机卡缺少 main 后续结果，因此不复制旧版本。review-pr146 的 handoff 无独有文本，仅缺少后续记录，无需归档。

## 验证与交接

本次只新增本目录，不修改 docs/handoff.md、docs/development.md 或任何原文件。完整源 SHA 和归档形式见 manifest.json。纯文档合并使用 [skip ci]，不触发产品双端全量构建。归档合并后才能删除相应远端分支；本地 worktree 和用户未提交测试文件不动。维护任务 #159 继续跟踪余下代码/测试分支。
