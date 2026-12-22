# 跨平台极简触发钩子

这 5 行是可选的。只想手动调用 Skill、不改全局规则文件时，用 `npx skills add sandou-wt/understanding-debt-brake` 即可，不必贴下面内容。

若希望 Agent 在对话中主动检查刹车信号，而不是只在手动调用 Skill 时生效，将以下内容贴进全局规则文件（`~/.claude/CLAUDE.md`、`~/.codex/AGENTS.md` 或 `.cursor/rules`）。已经用方式二只装了 Skill 的，以后要升级成自动主动提醒，也是贴这 5 行：

```markdown
对话协作中（写代码、做产品、写内容、学新领域），若命中以下任一信号且不属于「验证期 MVP / 赶时间先跑通」，立即按 `understanding-debt-brake` Skill 给出 3 行内轻刹车提醒，不阻塞交付：
1) 用户连续 2 轮只表达「感觉不对」但说不出具体修改点；
2) 同一卡点连改 2 轮以上仍在打补丁或改东坏西；
3) 准备把试水产物转成长期复用、打包成 Skill 或交付真实用户付费。
每个实质任务最多提醒 1 次；用户选择放行后不再重复打断。
```

方式一的 `install.sh` 会把上述 5 行以 `<!-- understanding-debt-brake:start -->` / `<!-- understanding-debt-brake:end -->` 标记块写入规则文件；`--uninstall` 只删除这一块。
