# 《问道青云》仙侠单人修仙立绘卡牌 RPG Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebuild `zhaoleide/jianghu-godot-rpg` from scratch into a complete, GitHub-Pages-deployed Chinese Xianxia single-protagonist cultivation & illustrated card RPG (《问道青云》) featuring 《三国志幻想大陆》-tier luminous splash art and Approach 1 multi-pose sword-slash + flying-sword Canvas combat VFX.

**Architecture:** Clean React 19 + TypeScript 5 + Vite 6 + Tailwind CSS v4 frontend where pure, deterministic TypeScript game engines (`src/engine/`) handle combat, deckbuilding, cultivation breakthroughs, monthly exploration, and `localStorage` persistence with 100% Vitest unit coverage, while React views (`src/components/`) and a dedicated 60 FPS HTML5 Canvas battle VFX renderer (`BattleCanvas.tsx`) deliver multi-pose character animations, razor-tapered crescent slashes, orbiting/salvo flying swords, full-screen Ultimate Cut-ins, and Web Audio metallic/thunder SFX.

**Tech Stack:** React 19, TypeScript 5, Vite 6, Tailwind CSS v4, Vitest, HTML5 Canvas 2D, Web Audio API, Python (`PIL`/`numpy`/`scipy`) chroma-key sprite cutout tool, GitHub Actions → GitHub Pages.

**Spec:** `docs/superpowers/specs/2026-12-29-xianxia-card-rpg-design.md`

## Global Constraints

- Legacy Godot files (`project.godot`, `export_presets.cfg`, `scenes/`, `scripts/`, `shaders/`, `assets/`, `tools/`, `tests/`, `.github/workflows/build-macos.yml`, `docs/art/`) must be removed cleanly while preserving `.git` history and `docs/superpowers/`.
- **100% All-Female Distinct Cast**: Protagonist (`云昭`), all 3 NPC heroines (`苏清璃` moon-plum sapphire, `涂山灵儿` crimson-gold nine-tailed fox, `霓裳仙子` orchid-emerald wisteria alchemist), final boss (`魔后·墨璃` silver-hair eclipse empress), and all 3 wild enemies (`赤焰狐姬`, `幽林蛛姬`, `血煞魔女`) are distinct female characters matching `tushan_linger` / `v2_su_qingli_moon`'s ultra-rich painterly craftsmanship (ZERO plain black portrait backgrounds, ZERO generic browser-game templates).
- **7 Cultivation Realms + 3-Tier Visual Ascension**: `炼气期` → `筑基期` → `金丹期` → `元婴期` → `化神期` → `渡劫期` → `大乘飞升`. Crossing into `金丹期` (Tier 2) and `化神期` (Tier 3) visibly evolves the protagonist's Splash Art, title, battlefield fighter sprite/aura (1 -> 3 -> 6 orbiting spirit swords + divine rotating golden Bagua halo at Tier 3!), and unlocks higher-tier combat power; NPCs also gain higher-realm aura frames & titles as affinity/realms ascend.
- All Chinese UI and Canvas text must render crisply with `"Songti SC", "STSong", "Noto Serif SC", "PingFang SC", serif` + sans fallback (zero missing CJK glyphs).
- `vite.config.ts` must use `base: './'` so assets resolve cleanly on both GitHub Pages subpaths and local previews.
- Unified combat mechanics: `shield` unifies 罡气 & 护盾; base crit rate is `15%` (`1.6x` damage), each stack of `swordIntent` adds `+5%` crit rate and `+2` attack damage; `blood_lust` trait triggers once per turn on crit or single hit `>= 25`.
- Soft RPG defeat only (no permadeath): defeat returns player to `sect_gate` at 50% HP, advances 1 month, loses 10% `spiritStones`, keeps all cards, realm, cultivation XP, and NPC affinity.
- Verification gate before completion: `npx tsc --noEmit`, `npx vitest run`, `npm run build`, and real headless Chrome end-to-end visual verification screenshots across all core screens.

## Review Focus

- **Empty draw/discard reshuffle & hand cap**: Drawing when draw pile runs dry mid-card must reshuffle discard pile seamlessly without losing cards or exceeding hand size 8.
- **Corrupted or outdated `localStorage` save**: Loading malformed JSON or missing fields must safely fall back to `null` (new game) without crashing boot.
- **Realm breakthrough gating & soft-lock prevention**: Player with full cultivation XP failing a breakthrough duel must retain XP (never drop below threshold) so they can heal/upgrade and retry without soft-locking.
- **Deck minimum size guard in 藏经阁**: Attempting to remove/forget a card when `deck.length <= 8` or with insufficient `spiritStones` must be rejected cleanly with UI feedback.
- **Mid-animation double-click / double-play race condition**: Rapidly clicking multiple cards or End Turn while a combat slash animation is active must be locked out until the current card action completes.

---

## File Structure

```text
.github/workflows/deploy-pages.yml   # CI: tsc + vitest + vite build + GitHub Pages deploy
index.html                           # Root HTML with zh-CN, title, serif/sans font styles
package.json                         # React 19, Vite 6, TS 5, Tailwind v4, Vitest
vite.config.ts                       # base: './', React + Tailwind plugins
tsconfig.json                        # Strict TypeScript config
scripts/cutout_sprites.py            # Reusable chroma-key (magenta/green) + despill PNG extractor
public/assets/
  scenes/                            # 5 bright 16:9 Xianxia backgrounds (JPEG)
  portraits/                         # 3-Tier Hero Yun Zhao (tier1/tier2/tier3) + Su Qingli + Tushan Linger + Lady Nishang + Empress Mo Li + hero_cutin.jpg
  fighters/                          # Clean transparent PNGs: hero_t1/t2/t3 idle & slash, boss_moli, 3 female demoness enemies, flying_sword
  cards/                             # 9 spell card illustrations (JPEG)
src/
  main.tsx                           # React bootstrap
  index.css                          # Tailwind v4 + Xianxia gilded scrollbar/typography/card utilities
  types/game.ts                      # All shared domain interfaces (Card, Trait, Enemy, Event, SaveState, CombatState)
  data/
    cards.ts                         # 22 cards across Base (4), Sword (6), Thunder (6), Flame (6) + upgrade specs
    cultivation.ts                   # 6 innate destinies (先天气运), 7 realms (炼气→大乘飞升, 3 visual tiers), 6 breakthrough traits (逆天改命), 5 items (丹药/礼品)
    enemies.ts                       # 4 female rival/demoness/empress enemy definitions with intent patterns & rewards
    locations.ts                     # 5 world locations + 3 iconic female NPC profiles (苏清璃, 涂山灵儿, 霓裳仙子)
    events.ts                        # 12 multi-branch illustrated story dialogues & random encounters
  engine/
    combatEngine.ts                  # Pure deterministic turn-based combat reducer & damage/status/crit/trait math
    cultivationEngine.ts             # 7-realm breakthrough, visual tier unlock, monthly advance, shop/library/gift transactions, endings
    saveManager.ts                   # Versioned localStorage save/load/reset with schema validation
  audio/
    xianxiaAudio.ts                  # Web Audio pentatonic guzheng/wind ambience + steel slash/thunder/heal SFX
  components/
    TitleDestinyScreen.tsx           # Splash title + 《鬼谷八荒》 6-choose-3 innate destiny selector + Continue Save
    WorldExploreView.tsx             # Full-screen sunlit scene + Canvas petals/motes + Hero current-realm evolution card + NPC splash cards + World Map modal
    DialogueOverlay.tsx              # Luminous high-detail female portrait card + ancient gilded dialogue box + moral/affinity choices
    BattleCanvas.tsx                 # Approach 1 60 FPS Canvas renderer: realm-evolved female hero dash/slash, afterimages, 1/3/6 orbiting & salvo flying swords, Tier-3 divine golden Bagua halo, razor crescents, Cut-in, hitstop, white flash
    BattleScreen.tsx                 # Combat HUD, 3D hover fan hand of SkillCards, battle pills (丹药), action lock & victory/retreat overlays
    SkillCard.tsx                    # Gilded Xianxia jade-slip card UI with spell illustration, cost gem, flow tag, upgrade shimmer
    LibraryShopModal.tsx             # 藏经阁 (learn/upgrade/forget cards) & 红尘坊市 (buy pills & NPC gifts)
    BreakthroughModal.tsx            # 闭关渡劫界面 + 境界造型蜕变展示 + 逆天改命 3-choose-1 modal + 3-Ending epilogue screen
  App.tsx                            # Top-level state orchestration (Title -> Explore -> Dialogue/Battle/Breakthrough/Ending)
src/engine/__tests__/
  dataIntegrity.test.ts              # Asset path & schema integrity checks
  combatEngine.test.ts               # Combat, deck reshuffle, crit/intent/thunder/burn/shield/traits tests
  cultivationEngine.test.ts          # 7-realm breakthrough, visual tier evolution, soft defeat, shop/library deck-min-8, ending tests
  saveManager.test.ts                # Round-trip save, corrupt JSON fallback tests
```

---

### Task 1: Clean Legacy Godot Workspace & Scaffold Vite + React + TypeScript + Vitest Project

**Files:**
- Delete: `project.godot`, `export_presets.cfg`, `scenes/`, `scripts/`, `shaders/`, `assets/`, `tools/`, `tests/`, `.github/workflows/build-macos.yml`, `docs/art/`
- Create: `package.json`, `tsconfig.json`, `vite.config.ts`, `index.html`, `src/index.css`, `src/main.tsx`, `src/App.tsx`, `src/types/game.ts`, `.github/workflows/deploy-pages.yml`

**Interfaces:**
- Produces: Complete TypeScript domain types in `src/types/game.ts`: `CardStyle`, `CardDef`, `CardInstance`, `InnateDestiny`, `RealmDef`, `BreakthroughTrait`, `ItemDef`, `EnemyIntent`, `EnemyDef`, `NpcDef`, `LocationId`, `LocationDef`, `StoryChoice`, `StoryEventDef`, `PlayerState`, `CombatState`, `CombatActionEvent`, `EndingId`.

- [ ] **Step 1: Remove legacy Godot files cleanly and verify `docs/superpowers/` and `.git/` remain intact**

Run: `git rm -rf project.godot export_presets.cfg scenes scripts shaders assets tools tests .github/workflows/build-macos.yml docs/art` (and clean any untracked `.godot/` cache).
Expected: Clean workspace containing only `.git/`, `docs/superpowers/`, and root docs.

- [ ] **Step 2: Create `package.json`, `tsconfig.json`, `vite.config.ts`, `index.html`, `src/index.css`, and `.github/workflows/deploy-pages.yml`**

Pin React 19, Vite 6, TypeScript 5, `@vitejs/plugin-react`, `tailwindcss` + `@tailwindcss/vite`, and `vitest`. Configure `vite.config.ts` with `base: './'`. Configure `.github/workflows/deploy-pages.yml` to run `npm ci`, `npx tsc --noEmit`, `npx vitest run`, `npm run build`, and publish `dist/` to GitHub Pages on push to `main`.

- [ ] **Step 3: Install dependencies and write `src/types/game.ts` + minimal `src/main.tsx` / `src/App.tsx`**

Run: `npm install && npx tsc --noEmit && npm run build`
Expected: 0 TypeScript errors and `dist/index.html` built cleanly.

- [ ] **Step 4: Commit scaffold**

```bash
git add -A
git commit -m "chore: reset repo from Godot to React+TS+Vite Xianxia Card RPG scaffold"
```

---

### Task 2: Complete All 23+ Approved 《三国志幻想大陆》 Art Assets & Chroma-Key Fighter Cutouts

**Files:**
- Create: `scripts/cutout_sprites.py`
- Create: `public/assets/scenes/*.jpg` (5 scenes: `sect_gate`, `sword_terrace`, `jade_town`, `demon_forest`, `ascension_peak`)
- Create: `public/assets/portraits/*.jpg` (5 luminous SSR/UR portraits: `su_qingli`, `tushan_linger`, `elder_xuanyang`, `hero_jianxian`, `boss_moyou` + `hero_cutin.jpg`)
- Create: `public/assets/fighters/*.png` (7 clean transparent PNGs: `hero_idle`, `hero_slash`, `boss_moyou`, `enemy_wolf`, `enemy_spider`, `enemy_cultivator`, `flying_sword`)
- Create: `public/assets/cards/*.jpg` (9 spell card artworks across Sword, Thunder, Flame styles)

**Interfaces:**
- Produces: Verified asset manifest at deterministic paths under `public/assets/` referenced by `src/data/*.ts`.

- [ ] **Step 1: Reuse already-approved high-res assets from the artifact directory and generate all remaining missing assets in parallel batches**

Already approved & ready to copy/optimize immediately:
- Scenes: `sect_gate`, `sword_terrace` → generate remaining 3 (`jade_town`, `demon_forest`, `ascension_peak`, 16:9 sunlit/atmospheric).
- Portraits: `su_qingli` (`sgzh_su_qingli_v2`), `tushan_linger` (`sgzh_tushan_linger`), `hero_jianxian` (`sgzh_hero_jianxian`), `boss_moyou` (`sgzh_boss_moyou`), `hero_cutin` (`sample_hero_cutin_ult`) → generate remaining 1 (`elder_xuanyang`, luminous sunlit Sanguozhi style, NO black background).
- Fighters (chroma-key transparent PNGs): `hero_idle`, `hero_slash`, `boss_moyou`, `flying_sword` → generate remaining 3 enemies facing LEFT on flat solid chroma key (`enemy_wolf` on green, `enemy_spider` on green, `enemy_cultivator` on green).
- Cards: `card_myriad_swords` (`sample_card_myriad_swords`) → generate remaining 8 card spell artworks (`card_sword_slash`, `card_sword_lotus`, `card_thunder_palm`, `card_thunder_nine`, `card_flame_talisman`, `card_flame_samadhi`, `card_shield_bagua`, `card_heal_elixir`, 3:4 glossy Xianxia spell art, no borders/text).

- [ ] **Step 2: Write `scripts/cutout_sprites.py` (magenta & green chroma-key floodfill + edge despill + tight crop) and run it on all 7 fighter/weapon sprites**

Run: `python3 scripts/cutout_sprites.py`
Expected: All 7 PNGs written under `public/assets/fighters/` with clean alpha and zero chroma halos.

- [ ] **Step 3: Visually inspect every newly generated enemy cutout and portrait via `view_file`**

Confirm exact anatomy (two arms on humanoids), zero black backgrounds on portraits, and clean edges on cutouts; regenerate any flawed image before proceeding.

- [ ] **Step 4: Commit art pipeline and assets**

```bash
git add scripts/cutout_sprites.py public/assets/
git commit -m "feat(art): add 23+ Sanguozhi-style Xianxia scenes, portraits, cards & transparent fighters"
```

---

### Task 3: Author Complete Strongly-Typed Xianxia Game Data (`src/data/`)

**Files:**
- Create: `src/data/cards.ts`, `src/data/cultivation.ts`, `src/data/enemies.ts`, `src/data/locations.ts`, `src/data/events.ts`
- Test: `src/engine/__tests__/dataIntegrity.test.ts`

**Interfaces:**
- Produces:
  - `CARDS: Record<string, CardDef>`, `STARTER_DECK_IDS: string[]`, `getCardDef(id: string): CardDef`
  - `DESTINIES: InnateDestiny[]` (6), `REALMS: RealmDef[]` (4: `qi_refining`, `foundation`, `golden_core`, `nascent_soul`), `BREAKTHROUGH_TRAITS: BreakthroughTrait[]` (6), `ITEMS: ItemDef[]` (5: 3 battle pills + 2 NPC gifts)
  - `ENEMIES: Record<string, EnemyDef>` (4: `crimson_wolf`, `ghost_spider`, `blood_cultivator`, `boss_moyou`)
  - `LOCATIONS: Record<LocationId, LocationDef>` (5), `NPCS: Record<string, NpcDef>` (4)
  - `STORY_EVENTS: StoryEventDef[]` (12 multi-branch dialogues & random encounters)

- [ ] **Step 1: Write `src/engine/__tests__/dataIntegrity.test.ts` verifying every card, enemy, location, NPC, and story event references valid IDs and existing asset paths on disk**

Assert: 22 unique cards (4 base, 6 sword, 6 thunder, 6 flame), 3 ult cards (`cost === 3 && isUltimate === true`), 6 destinies, 4 realms (`100 / 220 / 380` thresholds), 6 breakthrough traits, 5 locations, 4 NPCs, >= 12 story events, and every `assets/...` path exists in `public/`.

- [ ] **Step 2: Run test to verify it fails**

Run: `npx vitest run src/engine/__tests__/dataIntegrity.test.ts`
Expected: FAIL (modules not found).

- [ ] **Step 3: Implement all 5 data files in `src/data/`**

Follow exact spec card roster, realms, destinies, traits, enemies, locations, NPCs, and rich Xianxia Chinese copy.

- [ ] **Step 4: Run data integrity test to verify it passes**

Run: `npx vitest run src/engine/__tests__/dataIntegrity.test.ts`
Expected: PASS (0 failures).

- [ ] **Step 5: Commit data layer**

```bash
git add src/data/ src/engine/__tests__/dataIntegrity.test.ts
git commit -m "feat(data): add 22 cards, 4 realms, 6 destinies, 6 traits, 5 locations & 12 Xianxia events"
```

---

### Task 4: Build & TDD-Verify Core Pure Engines (`combatEngine.ts`, `cultivationEngine.ts`, `saveManager.ts`)

**Files:**
- Create: `src/engine/combatEngine.ts`, `src/engine/cultivationEngine.ts`, `src/engine/saveManager.ts`
- Test: `src/engine/__tests__/combatEngine.test.ts`, `src/engine/__tests__/cultivationEngine.test.ts`, `src/engine/__tests__/saveManager.test.ts`

**Interfaces:**
- Consumes: `src/types/game.ts`, `src/data/*`
- Produces:
  - `combatEngine.ts`: `initCombat(player: PlayerState, enemyId: string, rng?: () => number): CombatState`, `playCard(state: CombatState, handIndex: number, rng?: () => number): { state: CombatState; events: CombatActionEvent[] }`, `useBattlePill(state: CombatState, itemId: string): { state: CombatState; events: CombatActionEvent[] }`, `endPlayerTurn(state: CombatState, rng?: () => number): { state: CombatState; events: CombatActionEvent[] }`
  - `cultivationEngine.ts`: `createNewPlayer(name: string, destinyIds: string[]): PlayerState`, `travelToLocation(player: PlayerState, loc: LocationId): PlayerState`, `applyEventChoice(player: PlayerState, choice: StoryChoice): { player: PlayerState; triggerBattleEnemyId?: string; message: string }`, `applyBattleVictory(player: PlayerState, enemyId: string, isBreakthrough: boolean): { player: PlayerState; rewardCardChoices: string[]; unlockedEnding?: EndingId }`, `applyBattleDefeat(player: PlayerState): PlayerState`, `canBreakthrough(player: PlayerState): { ready: boolean; guardianEnemyId?: string; reason?: string }`, `completeBreakthrough(player: PlayerState, traitId: string): PlayerState`, `buyCardInLibrary(player: PlayerState, cardId: string): PlayerState`, `upgradeCardInLibrary(player: PlayerState, instanceId: string): PlayerState`, `removeCardInLibrary(player: PlayerState, instanceId: string): PlayerState`, `buyItemInMarket(player: PlayerState, itemId: string): PlayerState`, `giftNpc(player: PlayerState, npcId: string, itemId: string): { player: PlayerState; message: string }`
  - `saveManager.ts`: `saveGame(player: PlayerState): void`, `loadGame(): PlayerState | null`, `clearSave(): void`

- [ ] **Step 1: Write failing unit tests covering all spec mechanics AND all 5 Review Focus edge cases**

Tests must assert:
- Draw pile reshuffles discard when empty and caps hand at 8;
- `swordIntent` adds `+2` damage and `+5%` crit per stack, crit multiplies `1.6x`;
- `thunderMark` triggers bonus lightning detonation + `thunder_echo` trait restores +1 Qi;
- `burn` ticks on enemy turn, `thorns` reflects damage, `shield` absorbs enemy attacks and retains 50% with `taixu_body` trait;
- `myriad_passive` fires free 10-dmg flying sword every 3 attack cards; `blood_lust` heals +8 once per turn on crit or >=25 hit;
- Breakthrough gating (`100 / 220 / 380`), soft defeat retains XP/deck/affinity & loses 10% stones & heals to 50% HP;
- `removeCardInLibrary` throws/rejects when `deck.length <= 8` or stones insufficient;
- `loadGame()` returns `null` safely on corrupt JSON or wrong schema version.

- [ ] **Step 2: Run tests to verify they fail**

Run: `npx vitest run src/engine/__tests__/`
Expected: FAIL (engines not implemented).

- [ ] **Step 3: Implement `combatEngine.ts`, `cultivationEngine.ts`, and `saveManager.ts`**

Keep every engine function pure (returns new state + structured `CombatActionEvent[]` describing slashes, flying swords, thunderbolts, shields, cut-ins, and damage popups so `BattleCanvas.tsx` animates exact combat results!).

- [ ] **Step 4: Run all Vitest tests to verify 100% pass**

Run: `npx vitest run`
Expected: All test suites PASS with 0 failures.

- [ ] **Step 5: Commit core engines**

```bash
git add src/engine/
git commit -m "feat(engine): implement deterministic combat, cultivation, breakthrough & save engines with TDD"
```

---

### Task 5: Build Audio Synthesizer & Approach 1 60 FPS Canvas Battle Stage (`xianxiaAudio.ts`, `BattleCanvas.tsx`, `SkillCard.tsx`, `BattleScreen.tsx`)

**Files:**
- Create: `src/audio/xianxiaAudio.ts`, `src/components/BattleCanvas.tsx`, `src/components/SkillCard.tsx`, `src/components/BattleScreen.tsx`

**Interfaces:**
- Consumes: `combatEngine.ts`, `src/data/cards.ts`, `src/data/enemies.ts`, `public/assets/fighters/*`, `public/assets/scenes/*`, `public/assets/cards/*`
- Produces:
  - `xianxiaAudio`: `toggleMute()`, `isMuted()`, `playSlash(pitch, heavy)`, `playSwordLaunch(i)`, `playThunder()`, `playShield()`, `playHeal()`, `playUiClick()`, `playBreakthrough()`
  - `BattleScreen`: Props `{ player: PlayerState; enemyId: string; sceneBg: string; isBreakthrough?: boolean; onVictory: (remainingHp: number) => void; onDefeat: () => void }`

- [ ] **Step 1: Implement `src/audio/xianxiaAudio.ts`**

Multi-layer filtered steel whoosh + metallic ring + sub-bass thunder + crisp guzheng chime on card play/breakthrough (safe auto-unlock on first user gesture + mute toggle).

- [ ] **Step 2: Implement `src/components/BattleCanvas.tsx`**

Port and generalize the verified Approach 1 demo renderer into a reusable React Canvas component driven by `CombatActionEvent[]`:
- Sunlit 16:9 arena background + drifting sakura petals / spirit motes;
- Hero `hero_idle.png` ↔ `hero_slash.png` dash + cyan ghost afterimages + 3 orbiting idle flying swords;
- Dynamic enemy fighter cutout (`boss_moyou.png`, `enemy_wolf.png`, `enemy_spider.png`, `enemy_cultivator.png`) with pure-white hit-flash, knockback, and counterattack lunge;
- Razor-tapered multi-layer crescent slashes, 8–22 real `flying_sword.png` salvos with comet trails, rotating golden Bagua formations, jagged sky thunderbolts, flame bursts, shield barriers, 45–65ms hitstop, screen shake, crit popups, and 0.95s full-width `hero_cutin.jpg` Ultimate Banner!

- [ ] **Step 3: Implement `src/components/SkillCard.tsx` and `src/components/BattleScreen.tsx`**

- `SkillCard.tsx`: Gilded Xianxia jade-slip card frame with spell illustration, cost orb, style badge (`御剑/雷劫/丹火/基础`), dynamic damage preview (reflecting `swordIntent`), `+1` gold upgrade glow, and smooth 3D hover lift.
- `BattleScreen.tsx`: Full 16:9 `BattleCanvas` + top Hero/Enemy status & intent bars + bottom fan hand + instant Battle Pill (`丹药`) tray + **strict `isAnimating` input lock** (preventing double-click race conditions during card playback) + Victory reward card 3-choose-1 / Retreat overlay.

- [ ] **Step 4: Run typecheck & build**

Run: `npx tsc --noEmit && npm run build`
Expected: PASS with 0 errors.

- [ ] **Step 5: Commit battle UI & VFX**

```bash
git add src/audio/ src/components/BattleCanvas.tsx src/components/SkillCard.tsx src/components/BattleScreen.tsx
git commit -m "feat(combat-ui): add Approach 1 BattleCanvas VFX, SkillCard hand & metallic Web Audio"
```

---

### Task 6: Build 《鬼谷八荒》 Title/Destiny, World Exploration, Luminous Portrait Dialogue, 藏经阁/坊市 & Breakthrough/Ending Screens

**Files:**
- Create: `src/components/TitleDestinyScreen.tsx`, `src/components/WorldExploreView.tsx`, `src/components/DialogueOverlay.tsx`, `src/components/LibraryShopModal.tsx`, `src/components/BreakthroughModal.tsx`
- Modify: `src/App.tsx`

**Interfaces:**
- Consumes: `cultivationEngine.ts`, `saveManager.ts`, `src/data/*`, `BattleScreen.tsx`, `xianxiaAudio.ts`
- Produces: Complete playable game loop wired in `src/App.tsx` with automatic `saveGame()` after every exploration/dialogue/shop/battle/breakthrough transition.

- [ ] **Step 1: Implement `TitleDestinyScreen.tsx`**

Full-screen sunlit `sect_gate.jpg` backdrop with drifting golden motes, serif calligraphy title **《问道青云》**, Continue Save button (when `loadGame()` exists), Daoist name input, and 《鬼谷八荒》-style **先天气运 6 选 3 + 随机洗点** panel.

- [ ] **Step 2: Implement `WorldExploreView.tsx` & `DialogueOverlay.tsx`**

- `WorldExploreView.tsx`: Full-screen parallax 16:9 location scene + ambient Canvas petals/sparks + top cultivation HUD (realm, HP, cultivation XP progress bar, spirit stones, month calendar, Righteous/Demonic Dao alignment, Deck viewer, Mute) + interactive **九州舆图** location switcher (`九霄登仙台` locked until 金丹期) + NPC luminous Splash Art cards (click to talk/gift/spar) + Location action buttons (`历练斩妖` / `触发奇遇` / `宗门藏经阁` / `红尘坊市` / `闭关突破`).
- `DialogueOverlay.tsx`: Full-bleed luminous 《三国志幻想大陆》 NPC Splash Art card (ZERO black background!) framed in ornate gold with gentle breathing scale, ancient translucent dialogue box, affinity heart bar, and branching choices with visible reward/moral indicators.

- [ ] **Step 3: Implement `LibraryShopModal.tsx` & `BreakthroughModal.tsx` and wire full loop in `src/App.tsx`**

- `LibraryShopModal.tsx`: Dual-mode modal for `藏经阁` (learn new cards, upgrade `+1`, forget cards with `>= 8` guard) and `坊市` (buy battle pills & NPC gifts with destiny discount applied).
- `BreakthroughModal.tsx`: Shows realm tribulation ceremony, triggers guardian duel when required (`筑基`/`金丹`), presents **逆天改命 3 选 1** golden plaques on success, and renders the 3-Ending illustrated epilogue (`正道剑仙` / `魔道霸主` / `逍遥隐仙`) after defeating Boss Moyou on `九霄登仙台`.

- [ ] **Step 4: Run full typecheck, tests, and production build**

Run: `npx tsc --noEmit && npx vitest run && npm run build`
Expected: 0 TS errors, all unit tests pass, clean `dist/` bundle.

- [ ] **Step 5: Commit full gameplay UI**

```bash
git add src/components/ src/App.tsx
git commit -m "feat(ui): complete Xianxia exploration, Sanguozhi portrait dialogue, library/market & breakthrough loop"
```

---

### Task 7: Real Browser End-to-End Visual Verification & GitHub Pages Deployment

**Files:**
- Modify: `.github/workflows/deploy-pages.yml` (if any adjustment needed)
- Verify: Live screenshots across Title/Destiny, World Explore, Portrait Dialogue, Combat Mid-Slash/Cut-in, and Library/Breakthrough screens.

- [ ] **Step 1: Start local `vite preview`, capture real headless Chrome screenshots of all 5 core game screens, and visually inspect every frame via `view_file`**

Verify:
- Crisp Chinese serif/sans typography (zero missing glyphs, zero text overflow);
- All 5 scenes & luminous 《三国志幻想大陆》 portraits load cleanly with ZERO black boxes;
- Battle screen shows clean transparent cutouts, razor crescent slashes, flying swords, and legible cards;
- Zero console errors or uncaught exceptions.

- [ ] **Step 2: Push to GitHub, enable/verify GitHub Pages workflow run (`gh run watch`), and confirm live playable URL**

Run: `git push` → `gh run watch <id> --exit-status`
Expected: Green workflow build & live GitHub Pages URL ready for instant click-to-play on macOS/mobile/desktop!
