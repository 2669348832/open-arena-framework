# Open Arena Framework — 项目状态与续接文档

> 更新：2026-12-15 20:05（Asia/Shanghai）  
> 当前版本：`0.5.0`  
> 网络协议：`5`  
> 代码基线提交：`91ef526`  
> 用途：上下文压缩或新会话时先读本文件，不要重读完整对话。

## 1. 项目定位

- 项目：**Open Arena Framework**，一个开源、数据驱动的 3D 竞技游戏框架。
- 长期方向：社区创作角色/地图 → 自定义房间 → 社区联赛；官方只维护工具、引擎和基础设施。
- 官方暂时**不做**常驻排位、不做角色编辑器、不做官网；排位以后最多做小规模精选池。
- 角色内容走 **B 创作型**：玩家用官方骨架和内容格式创作角色；早期不开放自由代码/模型上传。
- 开源立场：代码 MIT，原创内容资产 CC BY-SA 4.0；官方服务规则与开源许可证分开，社区可以分叉/自建服。
- 禁止把“荣耀”/《全职高手》的 IP 名称、角色、技能、地名用于公开产品；宣传中也不要写“几乎完全开源”，要么说完全开源，要么明确哪些不开源。

## 2. 当前已经实现

### 工程

- Godot **4.8** 工程，主场景 `res://game/main.tscn`。
- 目录：`game/`（主逻辑）、`net/`（会话/网络）、`content/`（角色/骨架）、`tools/`（校验器）、`docs/`。
- 角色数据 schema v0.1，两个占位角色共用一套 `humanoid_a` 人形骨架。
- 两个占位角色：
  - 房主：`placeholder_striker`，HP 100，移速 5.5，1 号槽 `slash`：12 伤害、2.2 范围、90° 弧。
  - 客户端：`placeholder_warden`，HP 130，移速 4.5，1 号槽 `heavy_sweep`：18 伤害、2.4 范围、110° 弧。
- 角色数据校验器 `tools/validate_characters.py`，目前两个角色包都通过。

### 联机

- ENet 直连，IP + UDP 端口，1v1。
- Host / Join 面板；房主权威模拟；客户端只发输入/状态请求。
- 协议版本 + 游戏版本握手；版本不一致会拒绝连接。
- 20 Hz 快照，客户端位置/朝向插值。
- 攻击、跳跃、Shift 状态切换、重赛都走可靠 RPC；移动和朝向走输入包。
- 当前协议 `5`，游戏版本 `0.5.0`。旧客户端会不兼容。

### 操作和规则（已实现）

- `WASD`：相对相机朝向移动。
- 鼠标：第三人称相机 yaw/pitch；角色朝向和攻击方向跟随相机 yaw。
- 鼠标左键：普通攻击。
- `Space`：跳跃；跳跃高度 = 站立身高的一半 = **0.90**。
- `Shift`：**切换键，不是按住键**。
  - 地面按一次：下蹲；上界从 1.80 降到 0.90（下界保持 0.00），移速变为站立时的 **2/3**；再按一次起身。
  - 空中按一次：收腿；下界从 0.00 升到 0.60（上界保持 1.80），高度变 1.20；再按一次取消。
  - 跳跃本身不会自动收腿，空中默认仍是站立边界 `0.00..1.80`。
  - 空中收腿如果一直不取消，落地后自动切到下蹲；空中已取消则落地站立。
  - 空中不能下蹲；从下蹲起跳会清除下蹲，不会自动收腿。
- `R`：比赛结束后重赛。
- `Esc`：释放/重新捕获鼠标（鼠标被捕获时才能用左键攻击和转动视角）。
- 回合：先赢 2 回合；回合结束重置生命和站位；HUD 显示生命条/比分/回合/结果。
- 目前只接入了每个角色的 1 号槽普通攻击；没有格挡、2/3 号技能、被动效果。

### 相机与判定

- 第三人称相机固定在本地角色上，鼠标控制 yaw/pitch；相机目标跟角色的**上界**，收腿时不会把视角往下拉。
- 攻击由房主判定：距离 + 朝向扇形；按数据里的 startup/active/recovery 计时。
- 命中后扣血、判定胜负、回合重置；没有击退、硬直、顿帧、相机震动、命中特效/音效。

## 3. 本机运行方式

- Godot 4.8 位于：
  `C:\Users\26693\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe`
- 项目目录：
  `C:\Users\26693\Documents\deepseek-harness\default-workspace\open-arena-framework`
- 桌面快捷方式：
  - **Open Arena Framework**：打开 Godot 编辑器。
  - **Play Open Arena Framework**：直接运行游戏窗口。
- 编辑器 F5 有时不响应；可以直接点右上角 ▶，或双击 Play 快捷方式。
- 两个窗口测试：一个点 Host，另一个点 Join，IP `127.0.0.1`，端口 `7777`。
- 如果旧游戏窗口还开着，必须全部关掉再重开，才能加载新代码。
- 修改后建议跑：
  - `python tools/validate_characters.py`
  - `godot --headless --path . --editor --quit`
  - `godot --headless --path . --quit-after 2`

## 4. 测试命令和已验证项

两个无头进程自动对战：

```text
godot --headless --path . -- --host --port=7780 --auto-duel --auto-quit=40 --net-log
godot --headless --path . -- --join=127.0.0.1 --port=7780 --auto-duel --auto-quit=38 --net-log
```

其他测试参数：

- `--auto-rematch`：客户端在比赛结束后自动请求重赛。
- `--test-crouch`：客户端加入后按一次 Shift（测试地面下蹲）。
- `--test-jump`：加入后跳一次（测试普通跳跃，不会自动收腿）。
- `--test-tuck`：加入后跳，并在空中按一次 Shift（测试收腿；落地自动切下蹲）。
- `--test-tuck-cancel`：加入后跳，空中按两次 Shift（测试收腿取消；落地站立）。
- `--test-input=<x>,<z>`：固定移动输入，测试移动速度。
- `--test-protocol=<n>` / `--test-version=<s>`：测试版本拒绝。
- `--net-log`：输出网络/命中/状态日志。

已验证：

- 角色数据校验通过。
- 两个无头进程 loopback 连接、握手、移动、攻击、扣血、回合、重赛通过。
- 协议不匹配的客户端会被拒绝。
- 地面下蹲：边界 `0.00..0.90`，移速 2/3（5.5 移速实测约 3.67）。
- 普通跳跃：空中边界 `0.00..1.80`，不会自动收腿。
- 空中 Shift：收腿边界 `0.60..1.80`；落地自动下蹲 `0.00..0.90`。
- 空中再按 Shift：取消收腿，边界恢复 `0.00..1.80`，落地站立。
- 自动对战在最近的 stance 改动后仍能命中。

**尚未验证：** 最新版本在两台物理机器上的完整战斗/操作测试；鼠标视角手感需要实际运行确认。

## 5. 已知限制 / 还没做

- 角色仍是胶囊体，没有正式模型、骨骼动画、VFX、SFX、音乐。
- 只有 1 号槽普通攻击；没有格挡、2/3 技能、被动。
- 没有击退、硬直、顿帧、相机震动、命中闪白、受击反馈等打击反馈。
- 没有相机碰撞/遮挡处理。
- 没有障碍物碰撞、跳跃碰撞；跳跃只是竖直物理。
- 没有客户端预测/回滚；没有中继/穿透 NAT；没有专用服务器。
- 没有账号、自动匹配、排位、角色编辑器、官网。
- 没有角色专属受击框变化（下蹲只改变可视/边界，不影响命中框）。
- 两机 LAN 最新版本测试未做。

## 6. 下一步（按优先级）

1. 用手动双窗口或两台机器测试当前版本：Host/Join、WASD、鼠标视角、左键攻击、Space 跳跃、Shift 下蹲/收腿/取消、R 重赛。
2. 打击反馈：命中闪白/顿帧、镜头震动、受击动画、命中 VFX/SFX。
3. 接入格挡、2/3 号技能、被动；保持数据驱动。
4. Week 1 尚未完成的美术任务：基础人形骨架和灰盒地图（#3）。
5. 补角色资产管线、角色编辑器/投稿/校验的后续设计（目前只到 schema v0.1）。
6. 官方社区门户/联赛入口放到更后面；不要先做排位。

## 7. 仓库和协作注意

- GitHub：https://github.com/2669348832/open-arena-framework
- 分支：`main`
- 本机已装 `git` 和 `gh`，并已用仓库 deploy key 配置推送。
- 由于 `github.com:443` / 22 端口不稳定，remote 使用：
  `ssh://git@ssh.github.com:443/2669348832/open-arena-framework.git`
- 不要把密码、token、SSH 私钥写进仓库。
- Week 1 issue：#1、#2 已关闭；#3（基础人形骨架和灰盒地图）、#4（直连测试计划/版本规则）、#5（首篇 devlog）仍是早期遗留项，后续按需处理。
- 素材必须登记到 `ASSETS_LICENSE.md`；不要提交未授权 IP、音乐、模型。
- 场景/脚本 `.uid` 文件是 Godot 生成的，正常提交。

## 8. 关键文件

- 主逻辑：`game/main.gd`
- 网络会话：`net/network_session.gd`
- 角色数据读取：`game/character_data.gd`
- 角色包：`content/characters/placeholder_striker/character.json`、`content/characters/placeholder_warden/character.json`
- 共享骨架：`content/rigs/humanoid_a.json`
- 校验器：`tools/validate_characters.py`
- 角色数据规范：`docs/character-schema.md`
- 战斗/操作说明：`docs/combat-spike.md`
- 网络验证说明：`docs/network-spike.md`
- Week 1/2 清单：`docs/week-1.md`、`docs/week-2.md`

## 9. 新会话续接提示

读本文件 + `git log --oneline -5` + 当前文件状态即可续接，不需要重读完整对话。

如果用户说“继续”或“下一步”，默认先检查当前工作区是否有未提交修改，再继续第 6 节的优先级。不要自动开始排位/官网/账号系统；当前明确处于灰盒原型阶段。
