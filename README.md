# orca-pet

一只蹲在屏幕角落的橘猫桌宠。有 Orca agent 在等你（权限确认或需要你回复）时，它会醒来、举起写着数量的小牌子并上下蹦跳；点它就能看到是哪些 agent，选一个就跳到 Orca 里对应的位置。

An orange tabby desktop pet for macOS that tells you which Orca agents are waiting for you.

| 打盹：没人在等 / Napping | 举牌：3 个在等 / 3 waiting | 只有 bot 事项 / Only bot items | 连不上 Orca / Offline |
| :---: | :---: | :---: | :---: |
| <img src="docs/images/cat-napping.png" width="140" alt="打盹的橘猫"> | <img src="docs/images/cat-alert.png" width="140" alt="举着数字 3 的橘猫"> | <img src="docs/images/cat-alert-bots.png" width="140" alt="举着数字 0、牌角有蓝色圆标 2 的橘猫"> | <img src="docs/images/cat-offline.png" width="140" alt="灰色、举着问号的橘猫"> |

## 中文

### 它做什么

- 每 3 秒读一次 `orca agent list --json`。状态是 `blocked` 或 `waiting` 的 agent 算作“在等你”。
- 没有 agent 在等：橘猫闭眼打盹。
- 有 agent 在等：橘猫睁眼，举起写着数量的牌子并蹦跳。
- 每次读状态时也读各个 bot 的“Needs you”事项（`orca bot list --json`，再对每个 bot 读 `orca bot item list --bot <id> --status needs-you --json`），你暂停（snooze）中的事项不算。事项数显示在牌子右上角的蓝色小圆标里，牌子上的数仍然只算 agent；只有 bot 事项时橘猫也会醒，牌子写 0、角上带圆标。某个 bot 读不到或很慢时，agent 部分照常、不等它，橘猫不变灰，菜单里会写出读不到哪个 bot；整个 bot 列表读不到时，圆标保留上一次的数最多 60 秒，之后消失，菜单里会注明读不到。
- 找不到 `orca` 命令或 Orca 没开：橘猫变灰，牌子上是“?”。这时左键点它，菜单会写出原因和下一步：
  - 找不到 `orca` 命令：把 Orca 装进“应用程序”。“查找过的位置”子菜单写出查过 `PATH` 里的几个目录，再列出固定位置（主目录写成 `~`），不列出 `PATH` 的具体内容，截图也不会带出你的环境；
  - 找到了 `orca` 但启动不了（不是可执行程序、架构不对等）：重新安装 Orca；
  - Orca 没在运行：打开 Orca；
  - Orca 报了别的错：显示 Orca 给的说明；
  - 超时、`orca` 非零退出或输出读不懂：分别建议重开 Orca、先打开 Orca、更新 Orca 或橘猫。
  - 它会自动重试，Orca 恢复后橘猫自己恢复，不用重启橘猫。
- **左键点击**：列出在等你的 agent。每行开头标明在等什么（“权限”是等你批准，“输入”是等你回复），然后是“仓库 / 工作区 · 标题”。下面一行小字先写点击后会怎样（“→ 终端”“→ worktree，再点聊天”“→ 只开 Orca”），再写它最后说的话；这一行合起来最多约 50 个英文字母宽（中文约 25 个字），超出的部分截断，悬停可看全文。两个 agent 的仓库、工作区和标题都相同时，行尾会加上会话 ID 的前几位（如 `#a1b2c3`）来区分。选中一个后：
  - 终端 agent：切到它所在的终端标签页；
  - git worktree 里的聊天 agent：打开那个 worktree；
  - 文件夹工作区里的 agent：只把 Orca 窗口带到前面。
  - 最后都会把 Orca 主窗口带到前面。
  - 如果切终端标签或打开 worktree 没成功（比如找不到它的终端），橘猫头上会冒出一条提示，写明哪一步没成功和原因，几秒后自己消失；Orca 仍会被带到前面，橘猫照常每 3 秒读一次状态。
- agent 下面是“bot 需要你”一栏，每个事项一行，带对话气泡图标，写“bot 名：事项标题”，下面一行小字写“→ bot 对话”和 bot 问你的问题。选中一行会在那个 bot 的标签栏里打开事项所在的对话并切过去（`orca bot chats open <对话 id> --bot <bot id> --focus`），再把 Orca 带到前面；打不开时同样冒出提示。橘猫只打开对话，不会替你回答或改动事项。
- **右键点击**：“登录时启动”开关、“暂停 30 分钟”、“暂停 1 小时”和“退出”。暂停期间橘猫隐藏、不再轮询，菜单栏会出现一个小图标，显示剩余时间和“恢复”。重启应用后不再暂停。
- **拖动**：把橘猫拖到任意位置，下次启动还在那里。

它对 Orca 只读：只读状态、请 Orca 显示某个标签页，从不替你批准或回复任何 agent。

### 安装

需要 macOS 13 或更高版本、Xcode（或 Xcode Command Line Tools，带 Swift 5.10+），以及已安装的 Orca。

```sh
git clone https://github.com/Torres7707/orca-pet.git
cd orca-pet
scripts/build-app.sh --install   # 构建并复制到 /Applications，然后启动
```

只构建、不安装：`scripts/build-app.sh`，产物在 `build/OrcaPet.app`。开发时也可以直接 `swift run OrcaPet`。

### 权限与注意事项

- 不需要辅助功能、屏幕录制等额外权限。
- 应用是本地构建、ad-hoc 签名的，没有公证。自己构建的副本可以直接打开；如果从别人那里拿到 `.app`，第一次需要在 Finder 里右键 →“打开”。
- “登录时启动”只在以 `.app` 运行时可用（`swift run` 时是灰的）。第一次打开后，macOS 可能会在“系统设置 → 通用 → 登录项”里要求你允许。
- 应用会依次在 `PATH`、`/Applications/Orca.app/Contents/Resources/bin/orca`、`~/Applications/Orca.app/...`、`/opt/homebrew/bin` 和 `/usr/local/bin` 里找 `orca` 命令；运行中装好 Orca 后，橘猫会自己恢复。

### 已知限制

- Orca CLI 目前没有“聚焦某个聊天标签页”的命令，所以聊天 agent 只能打开到它所在的 worktree，需要你再点一下那个聊天标签。
- 文件夹工作区目前不能从 CLI 打开，只能把 Orca 带到前面。
- 只统计本机 Orca 的 agent 和 bot，不包括远程主机。

### 开发

```sh
swift build
swift test                        # 单元测试，使用 Tests/OrcaPetCoreTests/Fixtures 里的脱敏样本
ORCA_PET_LIVE=1 swift test        # 额外跑只读的真实 orca CLI 测试（agent 和 bot）
scripts/snapshot.sh               # 重新生成 docs/images 下的橘猫图片
```

需求和设计见 [docs/spec.md](docs/spec.md)。

## English

### What it does

- Polls `orca agent list --json` every 3 seconds. Agents in state `blocked` or `waiting` count as waiting for you.
- Nothing waiting: the cat naps.
- Agents waiting: the cat wakes up, holds up a sign with the count and bounces.
- Each poll also reads the bots' "Needs you" items (`orca bot list --json`, then `orca bot item list --bot <id> --status needs-you --json` per bot), leaving out items you snoozed. Their count is in a small blue badge on the sign's top-right corner; the sign itself still counts only agents. With only bot items the cat wakes too, showing 0 and the badge. If one bot can't be read or is slow, the agent part works as usual without waiting for it, the cat doesn't turn grey, and the menu names that bot. If the bot list itself can't be read, the badge keeps its last count for at most 60 s and then goes, and the menu says the list couldn't be read.
- `orca` missing or Orca not running: the cat turns grey and its sign shows "?". Left-click it and the menu says why and what to do:
  - `orca` not found: put Orca in Applications. The "Searched paths" submenu says how many `PATH` directories it tried, then lists the fixed locations with your home directory as `~`. It never lists `PATH` itself, so a screenshot doesn't show your environment;
  - `orca` found but it won't start (not a program, wrong architecture and so on): reinstall Orca;
  - Orca not running: open Orca;
  - any other Orca error: Orca's own explanation;
  - a timeout, a non-zero exit or unreadable output: reopen Orca, open Orca first, or update Orca or the pet.
  - It keeps retrying, and the cat recovers by itself when Orca is back; no restart needed.
- **Left-click**: lists the waiting agents. Each row starts with what it waits for ("Permission" for an approval, "Input" for a reply), then "repo / workspace · title". The small line below first says what a click does ("→ Terminal", "→ worktree, then chat", "→ Orca only"), then the agent's last message. The whole line is cut at about 50 Latin letters wide (about 25 Chinese characters); hover for all of it. When two agents share repo, workspace and title, the row ends with the start of the session ID (such as `#a1b2c3`) to tell them apart. Choosing one:
  - terminal agent: switches Orca to its terminal tab;
  - chat agent in a git worktree: opens that worktree;
  - agent in a folder workspace: only brings Orca forward.
  - Every choice ends by bringing Orca's main window to the front.
- Under the agents, a "Bots need you" section has one row per item, with a speech-bubble icon: "bot name：item title", and below it "→ bot chat" and the bot's question. Choosing one opens the item's chat as the active tab in that bot's tab bar (`orca bot chats open <chat id> --bot <bot id> --focus`), then brings Orca forward; if that fails, a notice says so. The pet only opens the chat; it never answers or changes the item.
  - If switching the terminal tab or opening the worktree fails (for example, its terminal is gone), a bubble above the cat says which step failed and why, then disappears after a few seconds. Orca still comes forward and the cat keeps reading status every 3 seconds.
- **Right-click**: "Launch at login" toggle, "Snooze 30 min", "Snooze 1 hour" and "Quit". While snoozed the cat is hidden and stops polling; a small menu bar icon shows the time left and "Resume". Restarting the app ends the snooze.
- **Drag**: move the cat anywhere; it stays there across launches.

It is read-only toward Orca. It reads status and asks Orca to show a tab. It never approves or answers an agent for you.

### Install

Needs macOS 13 or later, Xcode or the Command Line Tools (Swift 5.10+), and Orca.

```sh
git clone https://github.com/Torres7707/orca-pet.git
cd orca-pet
scripts/build-app.sh --install   # builds, copies to /Applications, launches
```

Build without installing: `scripts/build-app.sh` writes `build/OrcaPet.app`. During development, `swift run OrcaPet` also works.

### Permissions and notes

- No Accessibility or Screen Recording permission is needed.
- The app is built locally and ad-hoc signed, not notarised. A copy you built yourself opens directly; a copy from someone else needs right-click → Open the first time.
- "Launch at login" works only when running the `.app` (it is greyed out under `swift run`). macOS may ask you to allow it in System Settings → General → Login Items.
- The app looks for `orca` on `PATH`, then in `/Applications/Orca.app/Contents/Resources/bin/orca`, `~/Applications/Orca.app/...`, `/opt/homebrew/bin` and `/usr/local/bin`. If you install Orca while the pet runs, the cat recovers on its own.

### Known limits

- The Orca CLI has no command to focus one chat tab yet, so for a chat agent the pet opens its worktree and you click the chat tab.
- Folder workspaces can't be opened from the CLI yet; the pet only brings Orca forward.
- Only agents and bots on this Mac's Orca are counted: no remote hosts.

### Development

```sh
swift build
swift test                        # unit tests against anonymised fixtures
ORCA_PET_LIVE=1 swift test        # also runs read-only tests against the real orca CLI (agents and bots)
scripts/snapshot.sh               # re-renders the cat images in docs/images
```

Requirements and design: [docs/spec.md](docs/spec.md).

## License

MIT
