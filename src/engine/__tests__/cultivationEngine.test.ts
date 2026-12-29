import { describe, expect, it } from 'vitest';
import {
  applyBattleDefeat,
  applyBattleVictory,
  buyCardInLibrary,
  buyItemInMarket,
  canBreakthrough,
  completeBreakthrough,
  createNewPlayer,
  giftNpc,
  removeCardInLibrary,
  travelToLocation,
  upgradeCardInLibrary,
} from '../cultivationEngine';

describe('cultivationEngine', () => {
  it('creates player with destinies applied and supports 7-realm breakthrough with visual tier ascension', () => {
    let p = createNewPlayer('云昭', ['fortune_stones', 'beloved_charm', 'elixir_prodigy']);
    expect(p.realmIndex).toBe(0);
    expect(p.spiritStones).toBeGreaterThanOrEqual(260);
    expect(p.affinity.su_qingli).toBeGreaterThanOrEqual(20);
    expect(p.maxHp).toBe(110); // 85 + 25

    // Not ready before XP reaches 80
    expect(canBreakthrough(p).ready).toBe(false);

    p = { ...p, xp: 90 };
    const check = canBreakthrough(p);
    expect(check.ready).toBe(true);
    expect(check.guardianEnemyId).toBe('enemy_fox');

    p = completeBreakthrough(p, 'myriad_passive');
    expect(p.realmIndex).toBe(1);
    expect(p.traitIds).toContain('myriad_passive');
    expect(p.hp).toBe(p.maxHp);
  });

  it('enforces soft RPG defeat: returns to sect_gate at 50% HP, advances month, loses 10% stones, keeps XP/deck/affinity', () => {
    let p = createNewPlayer('云昭', ['beloved_charm']);
    p = { ...p, locationId: 'demon_forest', xp: 85, spiritStones: 200, hp: 0 };
    const after = applyBattleDefeat(p);
    expect(after.locationId).toBe('sect_gate');
    expect(after.hp).toBe(Math.ceil(after.maxHp * 0.5));
    expect(after.spiritStones).toBe(180);
    expect(after.xp).toBe(85); // never soft-locks breakthrough!
    expect(after.month).toBe(2);
    expect(after.deck.length).toBe(p.deck.length);
  });

  it('guards minimum deck size 8 in 藏经阁 and supports buying, upgrading, market items & gifting NPCs', () => {
    let p = createNewPlayer('云昭', ['fortune_stones']);
    // Remove 2 cards down to 8
    p = removeCardInLibrary(p, p.deck[0].uid);
    p = removeCardInLibrary(p, p.deck[0].uid);
    expect(p.deck.length).toBe(8);
    // Removing below 8 must throw
    expect(() => removeCardInLibrary(p, p.deck[0].uid)).toThrow();

    // Buy card and upgrade it
    p = buyCardInLibrary(p, 'flying_sword_art');
    expect(p.deck.length).toBe(9);
    const lastUid = p.deck[p.deck.length - 1].uid;
    p = upgradeCardInLibrary(p, lastUid);
    expect(p.deck.find((c) => c.uid === lastUid)?.upgraded).toBe(true);

    // Market gift + NPC affinity + high-affinity bonus card
    p = buyItemInMarket(p, 'gift_jade');
    p = { ...p, affinity: { ...p.affinity, su_qingli: 50 } };
    const g = giftNpc(p, 'su_qingli', 'gift_jade');
    expect(g.player.affinity.su_qingli).toBe(88);
    expect(g.player.deck.some((c) => c.cardId === 'ult_myriad_swords')).toBe(true);
  });

  it('gates ascension_peak until Golden Core and unlocks righteous/demonic/wandering endings on defeating boss_moli', () => {
    let p = createNewPlayer('云昭', []);
    expect(() => travelToLocation(p, 'ascension_peak')).toThrow();

    p = { ...p, realmIndex: 2, righteous: 45 };
    p = travelToLocation(p, 'ascension_peak');
    expect(p.locationId).toBe('ascension_peak');

    const win = applyBattleVictory(p, 'boss_moli', false);
    expect(win.unlockedEnding).toBe('righteous_goddess');
  });
});
