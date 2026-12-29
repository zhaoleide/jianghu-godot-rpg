import { getCardDef } from '../data/cards';
import { DESTINIES, getRealmDef, ITEMS } from '../data/cultivation';
import { ENEMIES } from '../data/enemies';
import type {
  CardInstance,
  CombatActionEvent,
  CombatState,
  PlayerState,
} from '../types/game';

const MAX_HAND_SIZE = 8;

function shuffleCards(cards: CardInstance[], rng: () => number): CardInstance[] {
  const arr = [...cards];
  for (let i = arr.length - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i + 1));
    [arr[i], arr[j]] = [arr[j], arr[i]];
  }
  return arr;
}

function drawCards(
  drawPile: CardInstance[],
  discardPile: CardInstance[],
  hand: CardInstance[],
  count: number,
  rng: () => number
): { drawPile: CardInstance[]; discardPile: CardInstance[]; hand: CardInstance[] } {
  let dPile = [...drawPile];
  let disc = [...discardPile];
  const h = [...hand];

  for (let i = 0; i < count; i++) {
    if (h.length >= MAX_HAND_SIZE) break;
    if (dPile.length === 0) {
      if (disc.length === 0) break;
      dPile = shuffleCards(disc, rng);
      disc = [];
    }
    const next = dPile.shift();
    if (next) h.push(next);
  }
  return { drawPile: dPile, discardPile: disc, hand: h };
}

export function getEffectiveCardCost(state: CombatState, card: CardInstance): number {
  const def = getCardDef(card.cardId);
  let cost = def.cost;
  if (state.cardsPlayedThisTurn === 0 && state.destinyIds.includes('guigu_legacy')) {
    cost = Math.max(0, cost - 1);
  }
  return cost;
}

export function initCombat(
  player: PlayerState,
  enemyId: string,
  rng: () => number = Math.random
): CombatState {
  const enemy = ENEMIES[enemyId];
  if (!enemy) throw new Error(`Unknown enemyId: ${enemyId}`);
  const realm = getRealmDef(player.realmIndex);
  const shuffled = shuffleCards(player.deck, rng);

  const hasShrinkEarth = player.traitIds.includes('shrink_earth');
  const initialDrawCount = realm.baseDraw + (hasShrinkEarth ? 1 : 0);
  const drawn = drawCards(shuffled, [], [], initialDrawCount, rng);

  let enemyThunderMark = 0;
  for (const did of player.destinyIds) {
    const d = DESTINIES.find((x) => x.id === did);
    if (d?.firstTurnThunder) enemyThunderMark += d.firstTurnThunder;
  }

  return {
    enemyId: enemy.id,
    enemyName: enemy.name,
    enemyTitle: enemy.title,
    enemyRealmLabel: enemy.realmLabel,
    enemyHp: enemy.maxHp,
    enemyMaxHp: enemy.maxHp,
    enemyShield: 0,
    enemyThunderMark,
    enemyBurn: 0,
    enemyVulnerable: 0,
    intentIndex: 0,
    turn: 1,
    playerHp: player.hp,
    playerMaxHp: player.maxHp,
    playerShield: 0,
    playerQi: realm.maxQi,
    playerMaxQi: realm.maxQi,
    swordIntent: hasShrinkEarth ? 1 : 0,
    thorns: 0,
    playerVulnerable: 0,
    attacksPlayedThisTurn: 0,
    cardsPlayedThisTurn: 0,
    bloodLustTriggeredThisTurn: false,
    drawPile: drawn.drawPile,
    hand: drawn.hand,
    discardPile: drawn.discardPile,
    traitIds: [...player.traitIds],
    destinyIds: [...player.destinyIds],
    realmIndex: player.realmIndex,
    items: { ...player.items },
    status: 'ongoing',
    log: [`遭遇【${enemy.name}】（${enemy.realmLabel}），战斗开始！`],
  };
}

function applyDamageToEnemy(
  state: CombatState,
  rawDmg: number,
  isCrit: boolean
): { nextState: CombatState; dealt: number; hpLost: number } {
  let dmg = rawDmg;
  if (state.enemyVulnerable > 0) {
    dmg = Math.round(dmg * 1.35);
  }
  if (isCrit) {
    dmg = Math.round(dmg * 1.6);
  }
  const blocked = Math.min(state.enemyShield, dmg);
  const hpLost = Math.max(0, dmg - blocked);
  const nextShield = state.enemyShield - blocked;
  const nextHp = Math.max(0, state.enemyHp - hpLost);
  const nextState: CombatState = {
    ...state,
    enemyShield: nextShield,
    enemyHp: nextHp,
    status: nextHp <= 0 ? 'victory' : state.status,
  };
  return { nextState, dealt: dmg, hpLost };
}

export function playCard(
  prevState: CombatState,
  handIndex: number,
  rng: () => number = Math.random
): { state: CombatState; events: CombatActionEvent[] } {
  if (prevState.status !== 'ongoing') return { state: prevState, events: [] };
  const card = prevState.hand[handIndex];
  if (!card) return { state: prevState, events: [] };

  const def = getCardDef(card.cardId);
  const cost = getEffectiveCardCost(prevState, card);
  if (prevState.playerQi < cost) return { state: prevState, events: [] };

  const eff = card.upgraded ? def.upgradedEffect : def.effect;
  const realm = getRealmDef(prevState.realmIndex);
  const events: CombatActionEvent[] = [];

  let state: CombatState = {
    ...prevState,
    playerQi: prevState.playerQi - cost,
    cardsPlayedThisTurn: prevState.cardsPlayedThisTurn + 1,
    hand: prevState.hand.filter((_, i) => i !== handIndex),
    discardPile: [...prevState.discardPile],
    log: [...prevState.log],
  };

  if (def.isUltimate) {
    events.push({
      type: 'ultimate_cutin',
      label: def.name,
      color: def.style === 'thunder' ? '#c084fc' : def.style === 'flame' ? '#fb7185' : '#38bdf8',
    });
  }

  const hits = eff.hits ?? (eff.damage ? 1 : 0);
  const isAttack = hits > 0;
  const hasResonance = def.cost >= 2 && state.traitIds.includes('treasure_resonance');
  let intentExtraPerHit = 0;

  if (eff.consumeSwordIntentMultiplier && state.swordIntent > 0) {
    intentExtraPerHit = state.swordIntent * eff.consumeSwordIntentMultiplier;
    state.swordIntent = 0;
  }

  if (isAttack && eff.damage) {
    state.attacksPlayedThisTurn += 1;
    for (let h = 0; h < hits; h++) {
      if (state.status !== 'ongoing') break;
      let base = eff.damage + realm.damageBonus + state.swordIntent * 2 + (h === 0 ? intentExtraPerHit : 0);
      if (hasResonance) base = Math.round(base * 1.35);
      const critChance = Math.min(0.85, 0.15 + state.swordIntent * 0.05);
      const isCrit = rng() < critChance;
      const res = applyDamageToEnemy(state, base, isCrit);
      state = res.nextState;

      // Check blood_lust trait (once per turn on crit or >=25 hit)
      if (
        !state.bloodLustTriggeredThisTurn &&
        state.traitIds.includes('blood_lust') &&
        (isCrit || res.dealt >= 25)
      ) {
        state = {
          ...state,
          playerHp: Math.min(state.playerMaxHp, state.playerHp + 10),
          bloodLustTriggeredThisTurn: true,
        };
        events.push({ type: 'hero_heal', damage: 10, label: '血魔嗜战 +10' });
      }

      const evtType: CombatActionEvent['type'] =
        def.vfx === 'flying_swords' || def.vfx === 'ultimate_sword'
          ? 'flying_swords'
          : def.vfx === 'thunder' || def.vfx === 'ultimate_thunder'
            ? 'thunder_strike'
            : def.vfx === 'flame' || def.vfx === 'ultimate_flame'
              ? 'flame_burst'
              : 'hero_slash';

      events.push({
        type: evtType,
        damage: res.dealt,
        crit: isCrit,
        heavy: Boolean(def.isUltimate || h === hits - 1 && hits >= 3 || isCrit),
        swordCount: def.vfx === 'ultimate_sword' ? 6 : def.vfx === 'flying_swords' ? 4 : undefined,
        label: def.name,
      });
    }
  }

  // Status effects & buffs
  if (eff.applyThunderMark && state.status === 'ongoing') {
    state.enemyThunderMark += eff.applyThunderMark;
  }
  if (eff.detonateThunder && state.enemyThunderMark > 0 && state.status === 'ongoing') {
    const stacks = state.enemyThunderMark;
    const detDmg = stacks * 5 + realm.damageBonus;
    state.enemyThunderMark = 0;
    const res = applyDamageToEnemy(state, detDmg, false);
    state = res.nextState;
    events.push({
      type: 'thunder_strike',
      damage: res.dealt,
      heavy: true,
      label: `引雷爆破 x${stacks}`,
    });
    if (state.traitIds.includes('thunder_echo')) {
      state.playerQi += 1;
      const drawn = drawCards(state.drawPile, state.discardPile, state.hand, 1, rng);
      state.drawPile = drawn.drawPile;
      state.discardPile = drawn.discardPile;
      state.hand = drawn.hand;
    }
  }
  if (eff.applyBurn && state.status === 'ongoing') {
    state.enemyBurn += eff.applyBurn;
    if (!isAttack) {
      events.push({ type: 'flame_burst', damage: 0, label: `灼烧 +${eff.applyBurn}` });
    }
  }
  if (eff.applyVulnerable && state.status === 'ongoing') {
    state.enemyVulnerable += eff.applyVulnerable;
  }
  if (eff.shield) {
    const gain = eff.shield + Math.floor(realm.damageBonus * 0.6);
    state.playerShield += gain;
    events.push({ type: 'hero_shield', damage: gain, label: `护盾 +${gain}` });
  }
  if (eff.heal) {
    const actual = Math.min(state.playerMaxHp - state.playerHp, eff.heal);
    state.playerHp += actual;
    events.push({ type: 'hero_heal', damage: eff.heal, label: `回血 +${eff.heal}` });
  }
  if (eff.gainThorns) {
    state.thorns += eff.gainThorns;
  }
  if (eff.gainQi) {
    state.playerQi += eff.gainQi;
  }
  if (eff.gainSwordIntent) {
    const bonus = state.destinyIds.includes('sword_heart') ? 1 : 0;
    state.swordIntent = Math.min(12, state.swordIntent + eff.gainSwordIntent + bonus);
  }
  if (eff.draw) {
    const drawn = drawCards(state.drawPile, state.discardPile, state.hand, eff.draw, rng);
    state.drawPile = drawn.drawPile;
    state.discardPile = drawn.discardPile;
    state.hand = drawn.hand;
  }

  // Place the played card into discardPile AFTER all draw effects finish so it cannot redraw itself
  state.discardPile = [...state.discardPile, card];

  // Myriad Passive: every 3 attack cards fires a free 12-dmg jade flying sword!
  if (
    isAttack &&
    state.status === 'ongoing' &&
    state.traitIds.includes('myriad_passive') &&
    state.attacksPlayedThisTurn % 3 === 0
  ) {
    const pRes = applyDamageToEnemy(state, 12 + realm.damageBonus, false);
    state = pRes.nextState;
    events.push({
      type: 'passive_sword',
      damage: pRes.dealt,
      swordCount: 2,
      label: '万剑归宗·剑影',
    });
  }

  state.log = [...state.log.slice(-8), `施展【${def.name}${card.upgraded ? '+1' : ''}】`];
  return { state, events };
}

export function useBattlePill(
  prevState: CombatState,
  itemId: string
): { state: CombatState; events: CombatActionEvent[] } {
  if (prevState.status !== 'ongoing') return { state: prevState, events: [] };
  const qty = prevState.items[itemId] ?? 0;
  if (qty <= 0) return { state: prevState, events: [] };
  const item = ITEMS.find((i) => i.id === itemId && i.kind === 'pill');
  if (!item) return { state: prevState, events: [] };

  const events: CombatActionEvent[] = [];
  const next: CombatState = {
    ...prevState,
    items: { ...prevState.items, [itemId]: qty - 1 },
    log: [...prevState.log.slice(-8), `服用【${item.name}】`],
  };

  if (item.heal) {
    next.playerHp = Math.min(next.playerMaxHp, next.playerHp + item.heal);
    events.push({ type: 'hero_heal', damage: item.heal, label: `${item.name} +${item.heal}` });
  }
  if (item.gainQi) {
    next.playerQi += item.gainQi;
    events.push({ type: 'hero_shield', damage: 0, label: `灵气 +${item.gainQi}` });
  }
  if (item.gainSwordIntent) {
    next.swordIntent = Math.min(12, next.swordIntent + item.gainSwordIntent);
  }
  if (item.gainShield) {
    next.playerShield += item.gainShield;
    events.push({ type: 'hero_shield', damage: item.gainShield, label: `护盾 +${item.gainShield}` });
  }

  return { state: next, events };
}

export function endPlayerTurn(
  prevState: CombatState,
  rng: () => number = Math.random
): { state: CombatState; events: CombatActionEvent[] } {
  if (prevState.status !== 'ongoing') return { state: prevState, events: [] };
  const enemy = ENEMIES[prevState.enemyId];
  const realm = getRealmDef(prevState.realmIndex);
  const events: CombatActionEvent[] = [];

  let state: CombatState = {
    ...prevState,
    discardPile: [...prevState.discardPile, ...prevState.hand],
    hand: [],
    log: [...prevState.log],
  };

  // Taixu Body: convert unused Qi to shield
  if (state.traitIds.includes('taixu_body') && state.playerQi > 0) {
    const bonusShield = state.playerQi * 7;
    state.playerShield += bonusShield;
    events.push({ type: 'hero_shield', damage: bonusShield, label: `太虚金身 +${bonusShield}` });
  }

  // Burn tick on enemy
  if (state.enemyBurn > 0 && state.status === 'ongoing') {
    const burnDmg = state.enemyBurn;
    const res = applyDamageToEnemy(state, burnDmg, false);
    state = {
      ...res.nextState,
      enemyBurn: Math.max(0, state.enemyBurn - 2),
    };
    events.push({ type: 'enemy_burn', damage: res.dealt, label: `丹火灼烧 ${res.dealt}` });
  }

  // Enemy acts if still alive
  if (state.status === 'ongoing') {
    const intent = enemy.intents[state.intentIndex % enemy.intents.length];
    if (intent.shield) {
      state.enemyShield += intent.shield;
    }
    const hits = intent.hits ?? 1;
    for (let h = 0; h < hits; h++) {
      if (state.status !== 'ongoing') break;
      let inc = intent.damage;
      if (state.playerVulnerable > 0) inc = Math.round(inc * 1.3);
      const absorbed = Math.min(state.playerShield, inc);
      const hpDmg = Math.max(0, inc - absorbed);
      state.playerShield -= absorbed;
      state.playerHp = Math.max(0, state.playerHp - hpDmg);
      events.push({
        type: 'enemy_attack',
        damage: inc,
        heavy: intent.kind === 'heavy_attack',
        label: hpDmg === 0 ? `罡气格挡 (${inc})` : `${intent.label} -${hpDmg}`,
      });

      // Thorns reflect!
      if (state.thorns > 0 && state.enemyHp > 0) {
        const ref = applyDamageToEnemy(state, state.thorns, false);
        state = ref.nextState;
        events.push({
          type: 'thorns_reflect',
          damage: ref.dealt,
          label: `四两反震 ${ref.dealt}`,
        });
      }

      if (state.playerHp <= 0) {
        state.status = 'defeat';
      }
    }
    if (intent.applyVulnerable && state.status === 'ongoing') {
      state.playerVulnerable += intent.applyVulnerable;
    }
  }

  // Prepare next player turn if ongoing
  if (state.status === 'ongoing') {
    const retainShield = state.traitIds.includes('taixu_body')
      ? Math.floor(state.playerShield * 0.5)
      : 0;
    const hasShrinkEarth = state.traitIds.includes('shrink_earth');
    const drawCount = realm.baseDraw + (hasShrinkEarth ? 1 : 0);
    const drawn = drawCards(state.drawPile, state.discardPile, [], drawCount, rng);

    state = {
      ...state,
      turn: state.turn + 1,
      intentIndex: (state.intentIndex + 1) % enemy.intents.length,
      playerShield: retainShield,
      playerQi: state.playerMaxQi,
      thorns: Math.floor(state.thorns * 0.5),
      enemyVulnerable: Math.max(0, state.enemyVulnerable - 1),
      playerVulnerable: Math.max(0, state.playerVulnerable - 1),
      attacksPlayedThisTurn: 0,
      cardsPlayedThisTurn: 0,
      bloodLustTriggeredThisTurn: false,
      swordIntent: Math.min(12, state.swordIntent + (hasShrinkEarth ? 1 : 0)),
      drawPile: drawn.drawPile,
      hand: drawn.hand,
      discardPile: drawn.discardPile,
    };
  }

  return { state, events };
}
