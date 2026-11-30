# 任务 12 当前承接入口

更新日期：2026-11-29（America/Los_Angeles）。当前唯一派发为 [任务12C：会话重绘失败后允许重试](tasks/task-012c-conversation-render-retry.md)。

## 当前事实

12A源码审阅已接收。12B的附件列表合并修复fcfe97b及独立验证5971d6a已接收；[CI46354173951](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46354173951)新增XML单测及两端全部基线通过。Windows本地脚本限制保持，实际XML单测证据来自现有CI，不冒充本机执行。

用户报告的小JSON导致Windows进程退出的原因仍未确认，实体GUI双机仍未完整验收。上述单点修复和合成检查不能覆盖该真实失败。

## 当前交付

仅修复UpdateConversation的界面重绘缓存：绘制失败后，下次同内容能够重试；成功后才提交缓存。使用实际生产辅助方法和内存中的模拟绘制委托单测，接入现有Windows CI；不运行客户端/引擎，不进行网络数据收发或日志/用户文件读取，不改变本机策略。完整范围和回执要求见12C任务单。

## 新对话可直接使用

> 请同步Lan_Trans最新main并保留本地修改，遵守AGENTS.md和协作规则，执行docs/tasks/task-012c-conversation-render-retry.md。只修会话重绘失败后的缓存与重试，用独立内存单测和现有CI验证；不启动客户端或引擎、不联网收发应用数据、不读取用户数据、不改系统设置。已知Windows本地脚本限制保持，不重试受限动作。完成后提交代码、测试和回执并正常推送，记录精确CI；原始JSON实机退出原因继续保留。
