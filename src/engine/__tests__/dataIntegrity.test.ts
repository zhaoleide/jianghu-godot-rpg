import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { CARDS, STARTER_DECK_IDS } from '../../data/cards';
import { BREAKTHROUGH_TRAITS, DESTINIES, ITEMS, REALMS } from '../../data/cultivation';
import { ENEMIES } from '../../data/enemies';
import { STORY_EVENTS } from '../../data/events';
import { LOCATIONS, NPCS } from '../../data/locations';

const PUBLIC_DIR = path.resolve(process.cwd(), 'public');

function assertPublicAssetExists(relUrl: string) {
  const clean = relUrl.replace(/^\.?\//, '');
  const full = path.join(PUBLIC_DIR, clean);
  expect(fs.existsSync(full), `Missing public asset: ${full}`).toBe(true);
}

describe('Xianxia Game Data & Asset Integrity', () => {
  it('defines 22 unique cards across 4 styles with 3 ultimates and valid art paths', () => {
    const all = Object.values(CARDS);
    expect(all.length).toBe(22);
    expect(all.filter((c) => c.style === 'base').length).toBe(4);
    expect(all.filter((c) => c.style === 'sword').length).toBe(6);
    expect(all.filter((c) => c.style === 'thunder').length).toBe(6);
    expect(all.filter((c) => c.style === 'flame').length).toBe(6);
    expect(all.filter((c) => c.isUltimate && c.cost === 3).length).toBe(3);

    expect(STARTER_DECK_IDS.length).toBe(10);
    for (const id of STARTER_DECK_IDS) {
      expect(CARDS[id]).toBeDefined();
    }
    for (const c of all) {
      assertPublicAssetExists(c.art);
    }
  });

  it('defines 7 cultivation realms across 3 visual evolution tiers, 6 destinies, 6 traits, and 5 items', () => {
    expect(REALMS.length).toBe(7);
    expect(REALMS.map((r) => r.visualTier)).toEqual([1, 1, 2, 2, 3, 3, 3]);
    expect(DESTINIES.length).toBe(6);
    expect(BREAKTHROUGH_TRAITS.length).toBe(6);
    expect(ITEMS.length).toBe(5);
    for (const r of REALMS) {
      assertPublicAssetExists(r.heroPortrait);
      assertPublicAssetExists(r.heroFighterIdle);
      assertPublicAssetExists(r.heroFighterSlash);
      if (r.guardianEnemyId) {
        expect(ENEMIES[r.guardianEnemyId]).toBeDefined();
      }
    }
    for (const d of DESTINIES) {
      if (d.starterCardId) {
        expect(CARDS[d.starterCardId]).toBeDefined();
      }
    }
  });

  it('defines all-female enemies, 5 locations, 3 NPCs, and >= 12 story events with valid assets', () => {
    const enemyList = Object.values(ENEMIES);
    expect(enemyList.length).toBe(4);
    for (const e of enemyList) {
      assertPublicAssetExists(e.fighterArt);
      assertPublicAssetExists(e.portraitArt);
      expect(e.intents.length).toBeGreaterThanOrEqual(2);
    }

    const locList = Object.values(LOCATIONS);
    expect(locList.length).toBe(5);
    for (const loc of locList) {
      assertPublicAssetExists(loc.sceneArt);
      for (const npcId of loc.npcIds) {
        expect(NPCS[npcId]).toBeDefined();
      }
      for (const eid of loc.wildEnemyIds) {
        expect(ENEMIES[eid]).toBeDefined();
      }
    }

    const npcList = Object.values(NPCS);
    expect(npcList.length).toBe(3);
    for (const npc of npcList) {
      assertPublicAssetExists(npc.portrait);
      expect(CARDS[npc.giftBonusCardId]).toBeDefined();
      expect(ENEMIES[npc.sparEnemyId]).toBeDefined();
    }

    expect(STORY_EVENTS.length).toBeGreaterThanOrEqual(12);
    for (const ev of STORY_EVENTS) {
      assertPublicAssetExists(ev.portrait);
      expect(LOCATIONS[ev.locationId]).toBeDefined();
      expect(ev.choices.length).toBeGreaterThanOrEqual(2);
      for (const ch of ev.choices) {
        if (ch.grantCardId) expect(CARDS[ch.grantCardId]).toBeDefined();
        if (ch.triggerBattleEnemyId) expect(ENEMIES[ch.triggerBattleEnemyId]).toBeDefined();
      }
    }
  });
});
