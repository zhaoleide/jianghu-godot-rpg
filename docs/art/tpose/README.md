# 5 头身轻 Q 版角色与野怪 T-Pose 设定图

本目录存放由云端 AI 生成的纯白底设定图，用于通过 **免费 3D 工具** 快速产出真实带贴图 `.glb` 模型并热替换进游戏。

## 文件清单

| 图片文件 | 对应热替换槽位 | 建议工具 |
| --- | --- | --- |
| `tpose_hero_wuxia.png` | `player/hero.glb` | 腾讯混元 3D / Tripo 网页版 / VRoid Studio |
| `tpose_monster_frog.png` | `enemies/frog.glb` | 腾讯混元 3D / Tripo 网页版 |
| `tpose_monster_boar.png` | `enemies/boar.glb` | 腾讯混元 3D / Tripo 网页版 |
| `tpose_monster_wolf.png` | `enemies/wolf.glb` | 腾讯混元 3D / Tripo 网页版 |
| `tpose_boss_bandit.png` | `enemies/bandit_boss.glb` | 腾讯混元 3D / Tripo 网页版 |

## 免费图生 3D + 自动绑骨流程

1. 打开 **腾讯混元 3D** 或 **Tripo 网页版**，上传对应 `.png` 设定图，选择「图生 3D（带贴图 PBR/手绘）」，导出 `.glb`（或 `.fbx`）。
2. 人形角色（主角 / 山贼首领）可上传至 **Mixamo**（免费）自动绑骨，并导出 Idle / Run / Attack 动作；四足/兽形怪可直接静态或简易骨骼导出 `.glb`。
3. 重命名为表格右侧文件名，放入以下任意位置即可生效（零代码）：
   - 免重打包：`~/Library/Application Support/Godot/app_userdata/热血江湖 · Jianghu RPG/custom_models/<分类>/<槽位名>.glb`
   - 源码打包：`assets/models/<分类>/<槽位名>.glb`
