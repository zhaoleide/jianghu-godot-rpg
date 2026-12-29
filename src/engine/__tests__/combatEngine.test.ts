import { describe, expect, it } from 'vitest';
import { endPlayerTurn, initCombat, playCard, useBattlePill } from '../combatEngine';
import { createNewPlayer } from '../cultivationEngine';

describe('combatEngine', () => {
  it('initializes combat with realm Qi, starter draw, and thunder_body first-turn thunder', () => {
    const p = createNewPlayer('云昭', ['thunder_body', 'sword_heart', 'elixir_prodigy']);
    const cs = initCombat(p, 'enemy_fox', () => 0.5);
    expect(cs.enemyHp).toBeGreaterThan(0);
    expect(cs.hand.length).toBe(5);
    expect(cs.playerQi).toBe(3);
    expect(cs.enemyThunderMark).toBe(3);
  });

  it('reshuffles discard into draw pile without losing cards and enforces max hand size 8', () => {
    const p = createNewPlayer('云昭', []);
    let cs = initCombat(p, 'enemy_fox', () => 0.5);
    const totalCards = cs.drawPile.length + cs.hand.length + cs.discardPile.length;
    // Empty draw pile into discard pile, then force draw via cloud_step
    cs = {
      ...cs,
      drawPile: [],
      discardPile: [
        { uid: 'd1', cardId: 'azure_slash', upgraded: false },
        { uid: 'd2', cardId: 'qi_guard', upgraded: false },
        { uid: 'd3', cardId: 'azure_slash', upgraded: false },
      ],
      hand: [
        { uid: 'h1', cardId: 'cloud_step', upgraded: false },
        { uid: 'h2', cardId: 'azure_slash', upgraded: false },
        { uid: 'h3', cardId: 'azure_slash', upgraded: false },
        { uid: 'h4', cardId: 'azure_slash', upgraded: false },
        { uid: 'h5', cardId: 'azure_slash', upgraded: false },
        { uid: 'h6', cardId: 'azure_slash', upgraded: false },
        { uid: 'h7', cardId: 'azure_slash', upgraded: false },
        { uid: 'h8', cardId: 'azure_slash', upgraded: false },
      ],
      playerQi: 3,
    };
    const res = playCard(cs, 0, () => 0.99);
    expect(res.state.hand.length).toBeLessThanOrEqual(8);
    expect(
      res.state.drawPile.length + res.state.hand.length + res.state.discardPile.length
    ).toBe(11);
    expect(totalCards).toBe(10);
  });

  it('applies swordIntent damage bonus, crit 1.6x, blood_lust heal, and myriad_passive free sword', () => {
    const p = createNewPlayer('云昭', []);
    p.traitIds = ['myriad_passive', 'blood_lust'];
    let cs = initCombat(p, 'enemy_witch', () => 0.5);
    cs = {
      ...cs,
      playerHp: 50,
      playerMaxHp: 85,
      swordIntent: 4, // +8 dmg, +20% crit -> 35% crit
      playerQi: 5,
      hand: [
        { uid: 'c1', cardId: 'azure_slash', upgraded: false },
        { uid: 'c2', cardId: 'azure_slash', upgraded: false },
        { uid: 'c3', cardId: 'azure_slash', upgraded: false },
      ],
    };
    // Force crit with rng=0.05 (< 0.35): base 9 + intent 8 = 17, * 1.6 = 27 (>=25 -> triggers blood_lust +10 HP once!)
    let res = playCard(cs, 0, () => 0.05);
    expect(res.events.some((e) => e.crit)).toBe(true);
    expect(res.state.playerHp).toBe(60);
    expect(res.state.bloodLustTriggeredThisTurn).toBe(true);

    // 2nd & 3rd attack cards trigger myriad_passive free flying sword!
    res = playCard(res.state, 0, () => 0.99);
    res = playCard(res.state, 0, () => 0.99);
    expect(res.events.some((e) => e.type === 'passive_sword')).toBe(true);
  });

  it('detonates thunderMark with thunder_echo Qi restore, applies taixu_body shield retention, burn & thorns', () => {
    const p = createNewPlayer('云昭', []);
    p.traitIds = ['thunder_echo', 'taixu_body'];
    let cs = initCombat(p, 'enemy_spider', () => 0.5);
    cs = {
      ...cs,
      enemyThunderMark: 4,
      enemyBurn: 6,
      thorns: 5,
      playerQi: 3,
      hand: [{ uid: 't1', cardId: 'thunder_dash', upgraded: false }],
    };
    // Play thunder_dash (cost 1 -> 2 Qi left, detonates 4 thunder -> thunder_echo +1 Qi -> 3 Qi!)
    const playRes = playCard(cs, 0, () => 0.99);
    expect(playRes.state.enemyThunderMark).toBe(0);
    expect(playRes.state.playerQi).toBe(3);

    // End turn: taixu_body converts 3 remaining Qi -> +21 shield, enemy attacks & takes thorns + burn!
    const hpBeforeEnd = playRes.state.enemyHp;
    const endRes = endPlayerTurn(playRes.state, () => 0.99);
    expect(endRes.state.enemyHp).toBeLessThan(hpBeforeEnd);
    expect(endRes.events.some((e) => e.type === 'enemy_burn')).toBe(true);
    expect(endRes.events.some((e) => e.type === 'thorns_reflect')).toBe(true);
  });

  it('allows using battle pills without consuming Qi', () => {
    const p = createNewPlayer('云昭', []);
    p.items = { pill_heal: 1, pill_qi: 1 };
    let cs = initCombat(p, 'enemy_fox', () => 0.5);
    cs = { ...cs, playerHp: 40, playerQi: 0 };
    const r1 = useBattlePill(cs, 'pill_heal');
    expect(r1.state.playerHp).toBe(75);
    expect(r1.state.items.pill_heal).toBe(0);
    const r2 = useBattlePill(r1.state, 'pill_qi');
    expect(r2.state.playerQi).toBe(2);
  });

  it('does not reshuffle and redraw the just-played draw card when draw and discard piles are empty', () => {
    const p = createNewPlayer('云昭', []);
    let cs = initCombat(p, 'enemy_fox', () => 0.5);
    cs = {
      ...cs,
      drawPile: [],
      discardPile: [],
      hand: [{ uid: 'sb1', cardId: 'spirit_breath', upgraded: false }],
      playerQi: 0,
    };
    const res = playCard(cs, 0, () => 0.5);
    expect(res.state.hand.length).toBe(0);
    expect(res.state.discardPile.map((c) => c.uid)).toEqual(['sb1']);
    expect(res.state.playerQi).toBe(1);
  });
});

