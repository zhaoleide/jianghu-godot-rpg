# 零代码 3D 模型热替换槽位说明

所有角色、NPC、怪物、建筑和 5 把兵器均支持直接替换 `.glb` / `.gltf` / `.vrm` 文件，无需修改代码。

## 方式一：免重打包热替换（macOS 已打包 `.app` 推荐）

将模型放到用户数据目录后重启游戏即可自动加载（游戏内按 `C` 可查看实时路径与加载状态）：

```text
~/Library/Application Support/Godot/app_userdata/热血江湖 · Jianghu RPG/custom_models/<分类>/<槽位名>.glb
```

## 方式二：工程内置替换（参与 GitHub Actions 打包）

将文件放入本仓库对应目录并提交推送：

```text
assets/models/<分类>/<槽位名>.glb
```

## 槽位清单

| 槽位 ID | 路径 | 目标高度 | 当前默认状态 |
| --- | --- | --- | --- |
| `player/hero` | `assets/models/player/hero.glb` | `1.70 m` | 5 头身轻 Q 版程序化角色（可替换 T-Pose 生成模型） |
| `weapons/weapon_blade` | `assets/models/weapons/weapon_blade.glb` | `1.45 m` | 内置带 UV 霸王大刀 `.glb` |
| `weapons/weapon_sword` | `assets/models/weapons/weapon_sword.glb` | `1.35 m` | 内置带 UV 青锋长剑 `.glb` |
| `weapons/weapon_spear` | `assets/models/weapons/weapon_spear.glb` | `2.25 m` | 内置带 UV 盘龙长枪 `.glb` |
| `weapons/weapon_bow` | `assets/models/weapons/weapon_bow.glb` | `1.50 m` | 内置带 UV 追风雕弓 `.glb` |
| `weapons/weapon_staff` | `assets/models/weapons/weapon_staff.glb` | `1.95 m` | 内置带 UV 太极玄杖 `.glb` |
| `npcs/xuanbo_master` | `assets/models/npcs/xuanbo_master.glb` | `1.82 m` | 泫勃派门主 |
| `npcs/daojianxiao` | `assets/models/npcs/daojianxiao.glb` | `1.78 m` | 刀剑笑（铁匠强化） |
| `npcs/jinxiangyu` | `assets/models/npcs/jinxiangyu.glb` | `1.68 m` | 金香玉（客栈补给） |
| `npcs/weidabao` | `assets/models/npcs/weidabao.glb` | `1.72 m` | 韦大宝（披风杂货） |
| `enemies/frog` | `assets/models/enemies/frog.glb` | `1.25 m` | 巨臂灵蛙（Lv.2） |
| `enemies/boar` | `assets/models/enemies/boar.glb` | `1.25 m` | 狂暴野猪（Lv.5） |
| `enemies/wolf` | `assets/models/enemies/wolf.glb` | `1.30 m` | 荒原灰狼（Lv.8） |
| `enemies/bandit_boss` | `assets/models/enemies/bandit_boss.glb` | `2.35 m` | 血斧山贼首领（Lv.12） |
| `architecture/xuanbo_main_hall` | `assets/models/architecture/xuanbo_main_hall.glb` | `11.5 m` | 内置带 UV 泫勃门主大殿 `.glb` |
| `architecture/xuanbo_paifang` | `assets/models/architecture/xuanbo_paifang.glb` | `8.0 m` | 内置带 UV 南门牌坊 `.glb` |
| `architecture/xuanbo_smith` | `assets/models/architecture/xuanbo_smith.glb` | `6.2 m` | 内置带 UV 刀剑笑铁匠铺 `.glb` |
| `architecture/xuanbo_inn` | `assets/models/architecture/xuanbo_inn.glb` | `8.8 m` | 内置带 UV 金香玉客栈 `.glb` |
| `architecture/xuanbo_lantern_post` | `assets/models/architecture/xuanbo_lantern_post.glb` | `3.8 m` | 内置带 UV 灯笼柱 `.glb` |
| `architecture/xuanbo_banner` | `assets/models/architecture/xuanbo_banner.glb` | `4.6 m` | 内置带 UV 门派旗帜 `.glb` |

> 加载器会自动计算 AABB，将模型底部对齐到 `Y = 0` 并等比缩放到目标高度（兵器类仅等比缩放、保持握点在原点）。
