import { CARDS, STARTER_DECK_IDS } from '../data/cards';
import { BREAKTHROUGH_TRAITS, DESTINIES, getRealmDef, ITEMS, REALMS } from '../data/cultivation';
import { ENEMIES } from '../data/enemies';
import { LOCATIONS, NPCS } from '../data/locations';
import type {
  CardInstance,
  EndingId,
  LocationId,
  PlayerState,
  StoryChoice,
} from '../types/game';

export const SAVE_VERSION = 1;
const MIN_DECK_SIZE = 8;

let uidCounter = 1;
export function makeCardInstance(cardId: string, upgraded = false): CardInstance {
  uidCounter += 1;
  return { uid: `${cardId}_${Date.now().toString(36)}_${uidCounter}`, cardId, upgraded };
}

export function getShopPrice(player: PlayerState, basePrice: number): number {
  const hasDiscount = player.destinyIds.includes('fortune_stones');
  return hasDiscount ? Math.round(basePrice * 0.8) : basePrice;
}

export function createNewPlayer(name: string, destinyIds: string[]): PlayerState {
  const cleanName = name.trim() || '云昭';
  const baseRealm = REALMS[0];
  let maxHp = baseRealm.maxHp;
  let spiritStones = 100;
  let bonusAffinity = 0;
  const deck: CardInstance[] = STARTER_DECK_IDS.map((id) => makeCardInstance(id, false));

  for (const did of destinyIds) {
    const d = DESTINIES.find((x) => x.id === did);
    if (!d) continue;
    if (d.bonusMaxHp) maxHp += d.bonusMaxHp;
    if (d.bonusSpiritStones) spiritStones += d.bonusSpiritStones;
    if (d.bonusAffinityAll) bonusAffinity += d.bonusAffinityAll;
    if (d.starterCardId && CARDS[d.starterCardId]) {
      deck.push(makeCardInstance(d.starterCardId, false));
    }
  }

  const affinity: Record<string, number> = {};
  for (const npcId of Object.keys(NPCS)) {
    affinity[npcId] = 10 + bonusAffinity;
  }

  return {
    version: SAVE_VERSION,
    name: cleanName,
    destinyIds: [...destinyIds],
    realmIndex: 0,
    xp: 0,
    hp: maxHp,
    maxHp,
    spiritStones,
    year: 1,
    month: 1,
    righteous: 10,
    locationId: 'sect_gate',
    deck,
    traitIds: [],
    items: { pill_heal: 1 },
    affinity,
    monthlyTalkedNpcIds: [],
    flags: {},
    battlesWon: 0,
  };
}

export function advanceMonth(player: PlayerState): PlayerState {
  const nextMonth = player.month >= 12 ? 1 : player.month + 1;
  const nextYear = player.month >= 12 ? player.year + 1 : player.year;
  return {
    ...player,
    year: nextYear,
    month: nextMonth,
    monthlyTalkedNpcIds: [],
  };
}

export function travelToLocation(player: PlayerState, locId: LocationId): PlayerState {
  const loc = LOCATIONS[locId];
  if (!loc) throw new Error(`Unknown location: ${locId}`);
  if (player.realmIndex < loc.unlockRealmIndex) {
    const reqRealm = getRealmDef(loc.unlockRealmIndex);
    throw new Error(`需突破至【${reqRealm.name}】方可踏足${loc.name}`);
  }
  return { ...player, locationId: locId };
}

export function restAtSect(player: PlayerState): PlayerState {
  const advanced = advanceMonth(player);
  return {
    ...advanced,
    hp: advanced.maxHp,
    xp: advanced.xp + 24,
  };
}

export function resolveEndingForPlayer(player: PlayerState): EndingId {
  return player.righteous >= 30
    ? 'righteous_goddess'
    : player.righteous <= -15
      ? 'demonic_empress'
      : 'wandering_immortal';
}

export function applyDeferredEventRewards(
  player: PlayerState,
  choice: StoryChoice
): PlayerState {
  const next: PlayerState = {
    ...player,
    deck: [...player.deck],
    items: { ...player.items },
    affinity: { ...player.affinity },
    flags: { ...player.flags },
  };
  if (choice.spiritStonesDelta && choice.spiritStonesDelta > 0) {
    next.spiritStones += choice.spiritStonesDelta;
  }
  if (choice.xpDelta && choice.xpDelta > 0) {
    next.xp += choice.xpDelta;
  }
  if (choice.hpDelta && choice.hpDelta > 0) {
    next.hp = Math.min(next.maxHp, next.hp + choice.hpDelta);
  }
  if (choice.affinityNpcId && choice.affinityDelta) {
    const mult = next.destinyIds.includes('beloved_charm') ? 1.25 : 1;
    const cur = next.affinity[choice.affinityNpcId] ?? 0;
    next.affinity[choice.affinityNpcId] = Math.min(
      100,
      Math.max(0, cur + Math.round(choice.affinityDelta * mult))
    );
  }
  if (choice.grantCardId && CARDS[choice.grantCardId]) {
    next.deck.push(makeCardInstance(choice.grantCardId, false));
  }
  if (choice.grantItemId) {
    next.items[choice.grantItemId] = (next.items[choice.grantItemId] ?? 0) + 1;
  }
  return next;
}

export function applyEventChoice(
  player: PlayerState,
  choice: StoryChoice
): {
  player: PlayerState;
  triggerBattleEnemyId?: string;
  deferredVictoryChoice?: StoryChoice;
  message: string;
} {
  if (choice.spiritStonesDelta && choice.spiritStonesDelta < 0) {
    if (player.spiritStones + choice.spiritStonesDelta < 0) {
      throw new Error(`灵石不足（需 ${Math.abs(choice.spiritStonesDelta)} 灵石）`);
    }
  }

  let next: PlayerState = {
    ...player,
    deck: [...player.deck],
    items: { ...player.items },
    affinity: { ...player.affinity },
    flags: { ...player.flags },
  };

  if (choice.righteousDelta) {
    next.righteous += choice.righteousDelta;
  }
  if (choice.setFlag) {
    next.flags[choice.setFlag] = true;
  }

  // If this choice triggers a battle, deduct any upfront cost now,
  // but defer positive rewards until the player actually wins the battle.
  if (choice.triggerBattleEnemyId) {
    if (choice.spiritStonesDelta && choice.spiritStonesDelta < 0) {
      next.spiritStones = Math.max(0, next.spiritStones + choice.spiritStonesDelta);
    }
    if (choice.hpDelta && choice.hpDelta < 0) {
      next.hp = Math.max(1, next.hp + choice.hpDelta);
    }
    next = advanceMonth(next);
    const hasDeferredRewards = Boolean(
      (choice.spiritStonesDelta && choice.spiritStonesDelta > 0) ||
        (choice.xpDelta && choice.xpDelta > 0) ||
        (choice.hpDelta && choice.hpDelta > 0) ||
        (choice.affinityNpcId && choice.affinityDelta) ||
        choice.grantCardId ||
        choice.grantItemId
    );
    return {
      player: next,
      triggerBattleEnemyId: choice.triggerBattleEnemyId,
      deferredVictoryChoice: hasDeferredRewards ? choice : undefined,
      message: choice.outcomeText,
    };
  }

  if (choice.spiritStonesDelta) {
    next.spiritStones = Math.max(0, next.spiritStones + choice.spiritStonesDelta);
  }
  if (choice.xpDelta) {
    next.xp = Math.max(0, next.xp + choice.xpDelta);
  }
  if (choice.hpDelta) {
    next.hp = Math.max(1, Math.min(next.maxHp, next.hp + choice.hpDelta));
  }
  if (choice.affinityNpcId && choice.affinityDelta) {
    const mult = next.destinyIds.includes('beloved_charm') ? 1.25 : 1;
    const cur = next.affinity[choice.affinityNpcId] ?? 0;
    next.affinity[choice.affinityNpcId] = Math.min(
      100,
      Math.max(0, cur + Math.round(choice.affinityDelta * mult))
    );
  }
  if (choice.grantCardId && CARDS[choice.grantCardId]) {
    next.deck.push(makeCardInstance(choice.grantCardId, false));
  }
  if (choice.grantItemId) {
    next.items[choice.grantItemId] = (next.items[choice.grantItemId] ?? 0) + 1;
  }
  next = advanceMonth(next);

  return {
    player: next,
    message: choice.outcomeText,
  };
}

export function canBreakthrough(player: PlayerState): {
  ready: boolean;
  guardianEnemyId?: string;
  reason?: string;
} {
  if (player.realmIndex >= REALMS.length - 1) {
    return { ready: false, reason: '已达至高大乘飞升境' };
  }
  const cur = getRealmDef(player.realmIndex);
  const next = getRealmDef(player.realmIndex + 1);
  if (player.xp < cur.xpRequired) {
    return {
      ready: false,
      reason: `修为尚差 ${cur.xpRequired - player.xp} 点方能冲击【${next.name}】`,
    };
  }
  return { ready: true, guardianEnemyId: next.guardianEnemyId };
}

export function getBreakthroughTraitOptions(player: PlayerState): string[] {
  const remaining = BREAKTHROUGH_TRAITS.filter((t) => !player.traitIds.includes(t.id));
  if (remaining.length <= 3) return remaining.map((t) => t.id);
  const pool = [...remaining];
  for (let i = pool.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [pool[i], pool[j]] = [pool[j], pool[i]];
  }
  return pool.slice(0, 3).map((t) => t.id);
}

export function completeBreakthrough(player: PlayerState, traitId: string): PlayerState {
  if (player.realmIndex >= REALMS.length - 1) return player;
  const cur = getRealmDef(player.realmIndex);
  const nextIndex = player.realmIndex + 1;
  const nextRealm = getRealmDef(nextIndex);

  let destinyHpBonus = 0;
  for (const did of player.destinyIds) {
    const d = DESTINIES.find((x) => x.id === did);
    if (d?.bonusMaxHp) destinyHpBonus += d.bonusMaxHp;
  }
  const newMaxHp = Math.max(40, nextRealm.maxHp + destinyHpBonus);
  const nextTraits =
    traitId && !player.traitIds.includes(traitId)
      ? [...player.traitIds, traitId]
      : [...player.traitIds];

  return {
    ...advanceMonth(player),
    realmIndex: nextIndex,
    xp: Math.max(0, player.xp - cur.xpRequired),
    maxHp: newMaxHp,
    hp: newMaxHp,
    traitIds: nextTraits,
  };
}

export function applyBattleVictory(
  player: PlayerState,
  enemyId: string,
  isBreakthrough: boolean,
  remainingHp?: number
): { player: PlayerState; rewardCardChoices: string[]; unlockedEnding?: EndingId } {
  const enemy = ENEMIES[enemyId];
  if (!enemy) throw new Error(`Unknown enemy: ${enemyId}`);

  const baseHp = remainingHp !== undefined ? Math.max(1, Math.min(player.maxHp, remainingHp)) : player.hp;
  const healRatio = player.destinyIds.includes('elixir_prodigy') ? 0.2 : 0.08;
  const restoredHp = Math.min(player.maxHp, baseHp + Math.round(player.maxHp * healRatio));

  let unlockedEnding: EndingId | undefined;
  if (enemy.id === 'boss_moli' && !isBreakthrough) {
    unlockedEnding = resolveEndingForPlayer(player);
  }

  const next: PlayerState = {
    ...advanceMonth(player),
    xp: player.xp + enemy.xpReward,
    spiritStones: player.spiritStones + enemy.stoneReward,
    hp: restoredHp,
    battlesWon: player.battlesWon + 1,
    endingUnlocked: unlockedEnding ?? player.endingUnlocked,
  };

  // Pick 3 varied non-base reward cards
  const pool = Object.values(CARDS)
    .filter((c) => c.style !== 'base')
    .map((c) => c.id);
  const offset = (player.battlesWon * 3 + player.month) % Math.max(1, pool.length - 3);
  const rewardCardChoices = [
    pool[offset % pool.length],
    pool[(offset + 5) % pool.length],
    pool[(offset + 11) % pool.length],
  ];

  return { player: next, rewardCardChoices, unlockedEnding };
}

export function applyBattleDefeat(player: PlayerState): PlayerState {
  const lostStones = Math.floor(player.spiritStones * 0.1);
  return {
    ...advanceMonth(player),
    locationId: 'sect_gate',
    hp: Math.ceil(player.maxHp * 0.5),
    spiritStones: Math.max(0, player.spiritStones - lostStones),
  };
}

export function buyCardInLibrary(player: PlayerState, cardId: string): PlayerState {
  const def = CARDS[cardId];
  if (!def) throw new Error(`Unknown cardId: ${cardId}`);
  const price = getShopPrice(player, def.price);
  if (player.spiritStones < price) throw new Error('灵石不足');
  return {
    ...player,
    spiritStones: player.spiritStones - price,
    deck: [...player.deck, makeCardInstance(cardId, false)],
  };
}

export function upgradeCardInLibrary(player: PlayerState, uid: string): PlayerState {
  const target = player.deck.find((c) => c.uid === uid);
  if (!target) throw new Error('未找到该卡牌');
  if (target.upgraded) throw new Error('该卡牌已参悟至圆满');
  const price = getShopPrice(player, 60);
  if (player.spiritStones < price) throw new Error('灵石不足');
  return {
    ...player,
    spiritStones: player.spiritStones - price,
    deck: player.deck.map((c) => (c.uid === uid ? { ...c, upgraded: true } : c)),
  };
}

export function removeCardInLibrary(player: PlayerState, uid: string): PlayerState {
  if (player.deck.length <= MIN_DECK_SIZE) {
    throw new Error(`卡组最少保留 ${MIN_DECK_SIZE} 张牌，不可继续遗忘`);
  }
  const price = getShopPrice(player, 40);
  if (player.spiritStones < price) throw new Error('灵石不足');
  const exists = player.deck.some((c) => c.uid === uid);
  if (!exists) throw new Error('未找到该卡牌');
  return {
    ...player,
    spiritStones: player.spiritStones - price,
    deck: player.deck.filter((c) => c.uid !== uid),
  };
}

export function buyItemInMarket(player: PlayerState, itemId: string): PlayerState {
  const item = ITEMS.find((i) => i.id === itemId);
  if (!item) throw new Error(`Unknown item: ${itemId}`);
  const price = getShopPrice(player, item.price);
  if (player.spiritStones < price) throw new Error('灵石不足');
  return {
    ...player,
    spiritStones: player.spiritStones - price,
    items: { ...player.items, [itemId]: (player.items[itemId] ?? 0) + 1 },
  };
}

export function giftNpc(
  player: PlayerState,
  npcId: string,
  itemId: string
): { player: PlayerState; message: string } {
  const npc = NPCS[npcId];
  const item = ITEMS.find((i) => i.id === itemId && i.kind === 'gift');
  if (!npc || !item) throw new Error('无效的赠礼对象或物品');
  const qty = player.items[itemId] ?? 0;
  if (qty <= 0) throw new Error('背包中暂无此礼品');

  const curAff = player.affinity[npcId] ?? 0;
  const gain = item.affinityGain ?? 15;
  const nextAff = Math.min(100, curAff + gain);
  const bonusFlag = `npc_gift_ult_${npcId}`;
  let deck = [...player.deck];
  const flags = { ...player.flags };
  let msg = `向【${npc.name}】赠出【${item.name}】，好感度 +${gain}（当前 ${nextAff}）！`;

  if (nextAff >= 75 && !flags[bonusFlag]) {
    flags[bonusFlag] = true;
    deck = [...deck, makeCardInstance(npc.giftBonusCardId, false)];
    const bonusCard = CARDS[npc.giftBonusCardId];
    msg += ` ${npc.name}倾心相赠秘传绝技【${bonusCard.name}】！`;
  }

  return {
    player: {
      ...player,
      items: { ...player.items, [itemId]: qty - 1 },
      affinity: { ...player.affinity, [npcId]: nextAff },
      deck,
      flags,
    },
    message: msg,
  };
}
