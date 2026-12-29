import { CARDS } from '../data/cards';
import { REALMS } from '../data/cultivation';
import { LOCATIONS } from '../data/locations';
import type { EndingId, PlayerState } from '../types/game';
import { SAVE_VERSION } from './cultivationEngine';

const SAVE_KEY = 'wendao_qingyun_save_v1';
const VALID_ENDINGS = new Set<EndingId>([
  'righteous_goddess',
  'demonic_empress',
  'wandering_immortal',
]);

function isPlainRecord(val: unknown): val is Record<string, unknown> {
  return typeof val === 'object' && val !== null && !Array.isArray(val);
}

function isStringArray(val: unknown): val is string[] {
  return Array.isArray(val) && val.every((x) => typeof x === 'string');
}

function isValidPlayerState(parsed: unknown): parsed is PlayerState {
  if (!isPlainRecord(parsed)) return false;

  if (parsed.version !== SAVE_VERSION) return false;
  if (typeof parsed.name !== 'string' || parsed.name.trim().length === 0) return false;
  if (
    typeof parsed.realmIndex !== 'number' ||
    !Number.isInteger(parsed.realmIndex) ||
    parsed.realmIndex < 0 ||
    parsed.realmIndex >= REALMS.length
  ) {
    return false;
  }
  if (typeof parsed.locationId !== 'string' || !(parsed.locationId in LOCATIONS)) {
    return false;
  }

  const finiteNums = [
    parsed.xp,
    parsed.hp,
    parsed.maxHp,
    parsed.spiritStones,
    parsed.year,
    parsed.month,
    parsed.righteous,
    parsed.battlesWon,
  ];
  if (!finiteNums.every((n) => typeof n === 'number' && Number.isFinite(n))) {
    return false;
  }
  if ((parsed.maxHp as number) <= 0 || (parsed.hp as number) < 0) return false;
  if ((parsed.year as number) < 1) return false;
  if ((parsed.month as number) < 1 || (parsed.month as number) > 12) return false;

  if (!Array.isArray(parsed.deck) || parsed.deck.length === 0) return false;
  for (const entry of parsed.deck) {
    if (!isPlainRecord(entry)) return false;
    if (
      typeof entry.uid !== 'string' ||
      typeof entry.cardId !== 'string' ||
      typeof entry.upgraded !== 'boolean' ||
      !(entry.cardId in CARDS)
    ) {
      return false;
    }
  }

  if (
    !isStringArray(parsed.destinyIds) ||
    !isStringArray(parsed.traitIds) ||
    !isStringArray(parsed.monthlyTalkedNpcIds)
  ) {
    return false;
  }

  if (
    !isPlainRecord(parsed.items) ||
    !isPlainRecord(parsed.affinity) ||
    !isPlainRecord(parsed.flags)
  ) {
    return false;
  }

  if (
    parsed.endingUnlocked !== undefined &&
    (typeof parsed.endingUnlocked !== 'string' ||
      !VALID_ENDINGS.has(parsed.endingUnlocked as EndingId))
  ) {
    return false;
  }

  return true;
}

export function saveGame(player: PlayerState): void {
  try {
    localStorage.setItem(SAVE_KEY, JSON.stringify(player));
  } catch {
    // Ignore quota errors in restricted sandboxes
  }
}

export function loadGame(): PlayerState | null {
  try {
    const raw = localStorage.getItem(SAVE_KEY);
    if (!raw) return null;
    const parsed: unknown = JSON.parse(raw);
    if (!isValidPlayerState(parsed)) return null;
    return parsed;
  } catch {
    return null;
  }
}

export function clearSave(): void {
  try {
    localStorage.removeItem(SAVE_KEY);
  } catch {
    // Ignore storage errors
  }
}
