export type CardStyle = 'base' | 'sword' | 'thunder' | 'flame';
export type CardRarity = 'common' | 'rare' | 'epic' | 'mythic';
export type VfxKind =
  | 'slash'
  | 'multi_slash'
  | 'flying_swords'
  | 'thunder'
  | 'flame'
  | 'shield'
  | 'heal'
  | 'ultimate_sword'
  | 'ultimate_thunder'
  | 'ultimate_flame';

export interface CardEffectSpec {
  damage?: number;
  hits?: number;
  shield?: number;
  heal?: number;
  draw?: number;
  gainQi?: number;
  gainSwordIntent?: number;
  consumeSwordIntentMultiplier?: number;
  applyThunderMark?: number;
  detonateThunder?: boolean;
  applyBurn?: number;
  gainThorns?: number;
  applyVulnerable?: number;
}

export interface CardDef {
  id: string;
  name: string;
  style: CardStyle;
  rarity: CardRarity;
  cost: number;
  art: string;
  vfx: VfxKind;
  isUltimate?: boolean;
  price: number;
  description: string;
  upgradedDescription: string;
  effect: CardEffectSpec;
  upgradedEffect: CardEffectSpec;
}

export interface CardInstance {
  uid: string;
  cardId: string;
  upgraded: boolean;
}

export interface InnateDestiny {
  id: string;
  name: string;
  tag: string;
  rarity: 'rare' | 'epic' | 'mythic';
  description: string;
  bonusMaxHp?: number;
  bonusSpiritStones?: number;
  bonusAffinityAll?: number;
  starterCardId?: string;
  shopDiscount?: number;
  firstTurnThunder?: number;
  firstCardCostReduction?: boolean;
  bonusSwordIntentOnGain?: number;
  postBattleHealRatio?: number;
}

export type RealmTier = 1 | 2 | 3;

export interface RealmDef {
  index: number;
  id: string;
  name: string;
  stageTitle: string;
  visualTier: RealmTier;
  xpRequired: number;
  maxHp: number;
  maxQi: number;
  baseDraw: number;
  orbitSwords: number;
  damageBonus: number;
  guardianEnemyId?: string;
  heroPortrait: string;
  heroFighterIdle: string;
  heroFighterSlash: string;
  auraLabel: string;
  accentColor: string;
}

export interface BreakthroughTrait {
  id: string;
  name: string;
  rarity: 'epic' | 'mythic';
  description: string;
}

export interface ItemDef {
  id: string;
  name: string;
  kind: 'pill' | 'gift';
  price: number;
  description: string;
  heal?: number;
  gainQi?: number;
  gainSwordIntent?: number;
  gainShield?: number;
  affinityGain?: number;
}

export interface EnemyIntent {
  kind: 'attack' | 'heavy_attack' | 'shield_attack' | 'debuff_attack';
  label: string;
  damage: number;
  hits?: number;
  shield?: number;
  applyVulnerable?: number;
}

export interface EnemyDef {
  id: string;
  name: string;
  title: string;
  realmLabel: string;
  maxHp: number;
  fighterArt: string;
  portraitArt: string;
  xpReward: number;
  stoneReward: number;
  isBoss?: boolean;
  accentColor: string;
  intents: EnemyIntent[];
}

export type LocationId =
  | 'sect_gate'
  | 'sword_terrace'
  | 'jade_town'
  | 'demon_forest'
  | 'ascension_peak';

export interface NpcDef {
  id: string;
  name: string;
  title: string;
  ascendedTitle: string;
  locationId: LocationId;
  portrait: string;
  ascendedAuraColor: string;
  personality: string;
  greeting: string;
  giftBonusCardId: string;
  sparEnemyId: string;
}

export interface LocationDef {
  id: LocationId;
  name: string;
  subtitle: string;
  description: string;
  sceneArt: string;
  unlockRealmIndex: number;
  npcIds: string[];
  wildEnemyIds: string[];
  hasLibrary?: boolean;
  hasMarket?: boolean;
  isFinalArena?: boolean;
  particleTheme: 'gold_mist' | 'sakura' | 'lantern' | 'violet_wisp' | 'blood_ember';
}

export interface StoryChoice {
  id: string;
  text: string;
  hint: string;
  spiritStonesDelta?: number;
  xpDelta?: number;
  hpDelta?: number;
  righteousDelta?: number;
  affinityNpcId?: string;
  affinityDelta?: number;
  grantCardId?: string;
  grantItemId?: string;
  triggerBattleEnemyId?: string;
  setFlag?: string;
  outcomeText: string;
}

export interface StoryEventDef {
  id: string;
  title: string;
  locationId: LocationId;
  npcId?: string;
  speakerName: string;
  speakerTitle: string;
  portrait: string;
  text: string;
  minRealmIndex?: number;
  onceFlag?: string;
  choices: StoryChoice[];
}

export type EndingId = 'righteous_goddess' | 'demonic_empress' | 'wandering_immortal';

export interface PlayerState {
  version: number;
  name: string;
  destinyIds: string[];
  realmIndex: number;
  xp: number;
  hp: number;
  maxHp: number;
  spiritStones: number;
  year: number;
  month: number;
  righteous: number;
  locationId: LocationId;
  deck: CardInstance[];
  traitIds: string[];
  items: Record<string, number>;
  affinity: Record<string, number>;
  monthlyTalkedNpcIds: string[];
  flags: Record<string, boolean>;
  battlesWon: number;
  endingUnlocked?: EndingId;
}

export interface CombatActionEvent {
  type:
    | 'hero_slash'
    | 'flying_swords'
    | 'thunder_strike'
    | 'flame_burst'
    | 'hero_shield'
    | 'hero_heal'
    | 'ultimate_cutin'
    | 'enemy_attack'
    | 'enemy_burn'
    | 'thorns_reflect'
    | 'passive_sword';
  damage?: number;
  crit?: boolean;
  heavy?: boolean;
  label?: string;
  swordCount?: number;
  color?: string;
}

export interface CombatState {
  enemyId: string;
  enemyName: string;
  enemyTitle: string;
  enemyRealmLabel: string;
  enemyHp: number;
  enemyMaxHp: number;
  enemyShield: number;
  enemyThunderMark: number;
  enemyBurn: number;
  enemyVulnerable: number;
  intentIndex: number;
  turn: number;
  playerHp: number;
  playerMaxHp: number;
  playerShield: number;
  playerQi: number;
  playerMaxQi: number;
  swordIntent: number;
  thorns: number;
  playerVulnerable: number;
  attacksPlayedThisTurn: number;
  cardsPlayedThisTurn: number;
  bloodLustTriggeredThisTurn: boolean;
  drawPile: CardInstance[];
  hand: CardInstance[];
  discardPile: CardInstance[];
  traitIds: string[];
  destinyIds: string[];
  realmIndex: number;
  items: Record<string, number>;
  status: 'ongoing' | 'victory' | 'defeat';
  log: string[];
}
