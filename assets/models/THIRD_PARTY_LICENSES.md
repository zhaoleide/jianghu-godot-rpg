# Third-Party Asset Licenses

All external 3D models and sky HDRIs bundled in this repository under `assets/models/` and `assets/textures/` are released under the **CC0 1.0 Universal (Public Domain Dedication)** license. No attribution is legally required, and we credit creators here for transparency.

## Pixiv VRoid Studio Sample Models (CC0 1.0)
- **Author**: pixiv Inc. / VRoid Project (<https://vroid.pixiv.help/hc/en-us/articles/4402614652569-Do-VRoid-Studio-s-sample-models-come-with-conditions-of-use->)
- **Mirror**: `madjin/vrm-samples` (<https://github.com/madjin/vrm-samples>)
- **License**: CC0 1.0 Universal (<https://creativecommons.org/publicdomain/zero/1.0/>)
- **Models Used** (restyled with wuxia garments, silk textures, proportions, and animations via `tools/blender_build_wuxia_characters.py`):
  - `Sakurada_Fumiriya.vrm` (`player/hero.glb`, `npcs/xuanbo_master.glb`, `npcs/daojianxiao.glb`)
  - `Sendagaya_Shino.vrm` (`npcs/jinxiangyu.glb`)
  - `Sendagaya_Shibu.vrm` (`npcs/weidabao.glb`)

## Quaternius (CC0 1.0)
- **Author**: Tomás Laulhé / Quaternius (<https://quaternius.com>)
- **License**: CC0 1.0 Universal (<https://creativecommons.org/publicdomain/zero/1.0/>)
- **Packs Used**:
  - *Stylized Nature MegaKit* (`tree_peach_*`, `tree_green_*`, `tree_pine_*`, `tree_twisted_*`, `rock_*`, `bush_flower_*`, `fern_1`, `grass_*`, `flower_*`, `petal_1`)
  - *Single Knight Pack* (armored base stylized into `enemies/bandit_boss.glb`)
  - *Easy Enemy Pack* (`enemies/frog.glb`)
  - *Ultimate Animated Animal Pack* (`enemies/wolf.glb`, base bull rig stylized into `enemies/boar.glb`)
  - *Modular Weapons Pack* & *Medieval Village Pack* (reference/props: `Barrel.glb`, `Crate.glb`, `MarketStand_1.glb`, `Bonfire_Lit.glb`, `Axe_Double.glb`)

## Poly Haven (CC0 1.0)
- **Author**: Poly Haven (<https://polyhaven.com>)
- **License**: CC0 1.0 Universal (<https://creativecommons.org/publicdomain/zero/1.0/>)
- **Asset Used**:
  - `kloofendal_48d_partly_cloudy_puresky_1k.hdr` -> `assets/textures/sky_xuanbo_puresky_1k.hdr`

## Original / Project-Generated Assets
- East-Asian martial-arts architecture (`xuanbo_main_hall`, `xuanbo_paifang`, `xuanbo_smith`, `xuanbo_inn`, `xuanbo_lantern_post`, `xuanbo_banner`, `xuanbo_wall_segment`, `xuanbo_corner_tower`, `xuanbo_signpost`) built procedurally via Blender 4.0.2 (`tools/blender_build_architecture.py`).
- Five classic weapons (`weapon_blade`, `weapon_sword`, `weapon_spear`, `weapon_bow`, `weapon_staff`) sculpted procedurally via Blender 4.0.2 (`tools/blender_build_weapons.py`).
- Seven 3D VFX meshes (`vfx_slash_crescent`, `vfx_vortex_helix`, `vfx_spirit_sword`, `vfx_lightning_bolt`, `vfx_shockwave_dome`, `vfx_arrow_streak`, `vfx_talisman_scroll`) built via Blender 4.0.2 (`tools/blender_build_vfx_meshes.py`).
- Seamless painted textures and VFX alpha masks under `assets/textures/`.
