# 热血江湖风 3D 武侠动作 RPG（`jianghu-godot-rpg`）

全新立项的 **Godot 4.8-stable（GDScript）** 3D 武侠动作 RPG 工程仓库，定位还原经典网游《热血江湖》明快讨喜的手绘 Q 版武侠风味，专为新对话从零清爽起步准备。

## 已确认项目规划

### 1. 目标画风与体验
- **美术风格**：《热血江湖》式 **5～5.5 头身轻 Q 版韩式武侠手绘风**
  - 明快暖阳蓝天白云、起伏翠绿草坡、青石主城（泫勃派风格：大殿 / 客栈 / 铁匠铺 / 城门牌楼）、朱红木柱与青/黄瓦飞檐
  - 标志性视觉要素：门派披风换装、轻功疾奔跳跃、**武器强化流光（`+6 / +8 / +10`）**、城外分区刷野怪（野猪 / 灵蛙 / 灰狼 / 山贼 / 首领）与爆装成长

### 2. 技术栈与发布目标
- **引擎**：Godot `4.8-stable`（Standard，**原生 GDScript**，零 `.NET` 依赖）
- **渲染**：`Forward Plus`（macOS 原生 `Metal`），着色器兼顾 `gl_compatibility`（便于云端无头/虚拟屏实机截图验证）
- **目标平台与打包**：**macOS Universal（Apple Silicon + Intel）**，通过 GitHub Actions 自动导入、校验并打包 `.app` / `.dmg` / `.zip` 发布到 Releases
- **架构原则**：无战争迷雾小地图、类型显式标注的整洁 GDScript

### 3. 免费美术生产工作流
- **场景贴图与建筑/兵器**：云端 AI 生成**手绘武侠无缝贴图**（青瓦、木雕、石板、草地、灯笼、旗帜）+ 脚本/建模工具生成带 UV 贴图的 `.glb` 古建与刀/剑/枪/弓/杖
- **主角 / NPC / 野怪**：云端先绘制统一 5 头身 Q 版武侠 **T-Pose 设定图** → 通过免费工具（**VRoid Studio / 腾讯混元 3D / Tripo 网页版**）生成带贴图 `.glb` → **Mixamo**（免费）自动绑骨取动作 → 放入工程预留的 **零代码热替换槽位**（同时支持外部 `user://custom_models/` 免重打包替换）

---

## 新对话建议开场（直接复制使用）

> 这是一个全新的《热血江湖》画风 Godot 4.8（GDScript + macOS 自动打包）3D 武侠 RPG 项目 `zhaoleide/jianghu-godot-rpg`。请按 README 规划从零开始推进第 1 步：搭建 Godot 4.8 工程骨架与 macOS CI、生成泫勃派手绘无缝贴图与带 UV 古建/兵器 `.glb`、做出起伏绿草坡与武器强化流光场景，并同时产出 5 头身 Q 版主角与 3 种经典城外野怪的 T-Pose 设定图供我生成免费 3D 模型。

## 参考前作仓库（只读参考）
- 网页 2.5D 原型：[zhaoleide/cloud-sword-chime](https://github.com/zhaoleide/cloud-sword-chime)
- Godot 4.8 首轮验证工程：[zhaoleide/cloud-sword-chime-godot](https://github.com/zhaoleide/cloud-sword-chime-godot)（已完成 macOS 自动打包链路与 NPR/槽位验证）

---

## 当前进度（Phase 1 垂直切片 · 方案 A）

- **泫勃派主城与城外 4 大刷怪区**：带手绘无缝贴图与 UV `.glb` 的门主大殿、南门牌坊、刀剑笑铁匠铺、金香玉客栈 + 4 位可交互 NPC；城外灵蛙坡（Lv.2）/ 野猪林（Lv.5）/ 灰狼岭（Lv.8）/ 山贼据点首领（Lv.12）。
- **五职业 15 个招牌武功特效**：刀客 / 剑客 / 枪客 / 弓手 / 医生可随时切换，各带 3 个高表现力武功（含 10 级一转解锁的 `F3` 绝技）+ 怒气爆发 + 轻功残影 + 多段跳字。
- **武器强化与门派披风**：刀剑笑 `+0～+10` 强化（`+6` 寒青流光 / `+8` 鎏金紫芒 / `+10` 炽焰龙纹，含演武试光预览）+ 韦大宝 3 款经典披风。
- **免费美术资产**：6 张手绘无缝贴图与法线、11 个带 UV `.glb`（6 座古建/道具 + 5 把兵器）、5 张 5 头身 Q 版 T-Pose / 怪物设定图（见 [docs/art/tpose/README.md](docs/art/tpose/README.md) 与 [assets/models/README.md](assets/models/README.md)）。

### 操控说明（经典网游内核 + 现代顺滑操控）
- `WASD` / 方向键 / 鼠标左键点地：移动（带地面点击光圈）
- `Tab` / 鼠标左键点怪：锁定怪物；`J` 或再次左键点击已锁定怪物：普攻（积攒怒气）
- 鼠标右键拖拽 / 滚轮：旋转与缩放视角
- `F1～F10`（同步绑定 `1～9, 0`，免 macOS 按 `Fn`）：武功 / 轻功 / 怒气爆发 / 金创药 / 野生人参 / 打坐 / 换职业 / 角色与热替换槽位面板
- `F` / `E` 或鼠标左键点击 NPC：交互（门主一转、刀剑笑强化、金香玉客栈、韦大宝披风）；`C`：打开角色/槽位面板

### 本地运行与校验命令
```bash
gdlint scripts tests
godot --headless --path . --import --quit
godot --headless --path . --script res://tests/headless_verify.gd
```

