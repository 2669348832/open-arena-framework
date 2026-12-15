# Open Arena Framework

一个以 Godot 4 为基础的开源、数据驱动的 3D 竞技框架。长期目标是做成社区驱动的平台：角色、地图和联赛属于社区，官方基础设施保持小而透明。

> **状态：战斗验证阶段。** 仓库目前包含 Godot 工程外壳、角色数据 v0.1 和局域网 1v1 灰盒战斗验证：两个胶囊体角色、第三人称鼠标视角、普通攻击、跳跃、下蹲、生命值、回合和重赛。还没有正式美术或角色编辑器。

## 为什么做这个项目

- **完全开放开发。** 代码、数据格式和工具全部开放。社区可以查看、分叉、自建服务器，也可以办自己的联赛。
- **数据驱动角色。** 目标是增加一个角色只需要数据和资源，不需要改游戏代码。
- **社区内容优先。** 第一版只做两个官方角色，用来验证框架；社区角色和地图随后加入。
- **非正式对战不设官方门槛。** 玩家可以自己开自定义房间、办社区联赛，规则由组织者定。官方排位是以后的事，是一个独立、可选的服。

## 第一版范围

- 1 张紧凑的竞技场地图。
- 2 个官方角色，共用一套人形骨架。
- 每个角色 3 个主动技能 + 1 个被动。
- 1v1 房间：创建/加入、直接连接、版本校验。
- 先做 Windows 构建。
- **第一版不做**：账号、自动匹配、官方排位、角色编辑器、官网。

## 角色数据

角色是数据包，不是写死在代码里的分支。Schema v0.1 见 [docs/character-schema.md](docs/character-schema.md)。

目前 `content/characters/` 下有两个占位角色包，都引用共享人形骨架 [content/rigs/humanoid_a.json](content/rigs/humanoid_a.json)。校验命令：

```text
python tools/validate_characters.py
```

两个占位角色目前只有数据；模型、动画、特效、音效字段仍然是 `null`。

## 战斗与网络验证

当前构建包含一个局域网 1v1 灰盒战斗验证：Host / Join、直接 IP + 端口、协议和游戏版本握手、房主权威移动与攻击、第三人称鼠标视角、跳跃、下蹲、生命值、先赢两回合、重赛。

两个占位角色来自 CharacterData 角色包（`placeholder_striker` 和 `placeholder_warden`）。目前只接入了每个角色 1 号槽的普通攻击。

操作：`WASD` 相机相对移动，鼠标控制视角，鼠标左键攻击，`SPACE` 跳跃，`SHIFT` 下蹲，`R` 重赛，`ESC` 释放鼠标。

操作、测试步骤和已知限制见 [docs/combat-spike.md](docs/combat-spike.md) 和 [docs/network-spike.md](docs/network-spike.md)。

## 开源许可

- **代码：** MIT，见 [LICENSE](LICENSE)。
- **原创内容资产：** 除非具体资源另有说明，使用 CC BY-SA 4.0。见 [ASSETS_LICENSE.md](ASSETS_LICENSE.md)。
- **第三方资产：** 保留各自许可证，并必须登记在资产许可清单里。
- **官方服务：** 如果以后运行官方门户或官方联赛服务，它属于独立服务，会另行公布规则；开源项目本身仍然可以分叉和自建。

本项目与任何现有游戏、IP、版权方均无关联，也未获得其认可。

## 仓库结构

```text
core/       与引擎无关的战斗/会话逻辑（计划）
content/    角色包、骨架、地图、数据（进行中）
net/        会话、房主权威、版本校验（计划）
tools/      校验器和内容工具（进行中）
game/       Godot 工程外壳：启动场景（战斗/UI 计划中）
docs/       架构、路线图、schema、决策记录
```

仓库目前包含 Godot 4.8 工程外壳、角色数据 v0.1 和局域网 1v1 灰盒战斗验证。下一个代码方向是打击反馈和剩余技能，等两台机器的战斗测试确认后再推进。

## 参与贡献

先读 [CONTRIBUTING.md](CONTRIBUTING.md) 和 [docs/architecture.md](docs/architecture.md)。

简单说：第一版保持小范围；角色保持数据驱动；不要提交有版权问题或没有授权的资源；每个资源都要有许可证记录。

## 路线图

见 [docs/roadmap.md](docs/roadmap.md)。前 8 周只证明一件事：两个玩家能用两个数据驱动角色打 1v1。

## English

See [README.md](README.md).
