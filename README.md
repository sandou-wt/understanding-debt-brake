# understanding-debt-brake

防止 AI 协作里不知不觉攒下「理解债务」——验证期大胆冲，长期复利与品味核心区主动轻刹车。

## 安装

两种方式，按你是否允许改全局规则文件来选。

### 方式一：自动主动提醒版（带安装脚本）

适合：希望 Agent 在对话中自动盯住 3 个理解债务信号、主动给出轻刹车提示。

```bash
curl -fsSL https://raw.githubusercontent.com/sandou-wt/understanding-debt-brake/main/install.sh | bash
```

脚本会安装 `SKILL.md`，并以带起止标记的幂等方式写入全局规则钩子。可重复运行。随时干净卸载：

```bash
curl -fsSL https://raw.githubusercontent.com/sandou-wt/understanding-debt-brake/main/install.sh | bash -s -- --uninstall
```

也可指定目标：`--claude` / `--codex` / `--cursor` / `--project`。本地克隆后可直接跑 `./install.sh`。

### 方式二：轻量只装 Skill 版（零侵入）

适合：习惯自己手动调用或按需触发，且不希望改动现有 `CLAUDE.md`、`AGENTS.md` 或 Cursor Rules。

```bash
npx skills add sandou-wt/understanding-debt-brake
```

这条命令只安装 Skill，不修改任何全局规则文件。

以后若要改成「自动主动提醒」，把仓库里 [HOOK.md](HOOK.md) 的 5 行内容自行贴进对应全局规则文件即可。

Grok Bot：直接导入 `SKILL.md` 到全局 Skill 库。

## 规则设计

- **放行区**：一次性交付、验证期 MVP、探索期向前连改、用户明确赶时间——保持安静，直接推进。
- **3 个触发信号**：连续两轮只剩「感觉不对」；同一卡点连改两轮以上仍在打补丁；准备把试水产物转成长线复用、打包成 Skill 或交付付费。
- **防吵约束**：每个实质任务最多提醒 1 次；用户选择放行后，同一卡点本轮不再打断。
- **为什么拆成 `SKILL.md` + `HOOK.md`**：`SKILL.md` 写完整判断与提醒格式，给 `npx skills add` 和各家 Skill 库用；`HOOK.md` 只有 5 行，贴进全局规则后，Agent 会在对话里主动检查信号，不必等用户手动点名 Skill。

## 典型场景

1. 搭出海工具 MVP，连改 5 轮：不打扰。准备接 Stripe 收费并打包成 Skill 时触发（信号③）。
2. 写个人品味长文，第 1 次说像 AI：不打扰。第 2 次仍只说「感觉怪怪的」：触发（信号①）。
3. 修同步脚本，连叠三层补丁、改东坏西：触发（信号②）。

## 参考与协议

MIT License
