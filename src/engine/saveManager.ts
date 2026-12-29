import type { PlayerState } from '../types/game';
import { SAVE_VERSION } from './cultivationEngine';

const SAVE_KEY = 'wendao_qingyun_save_v1';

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
    if (!parsed || typeof parsed !== 'object') return null;
    const obj = parsed as Partial<PlayerState>;
    if (
      obj.version !== SAVE_VERSION ||
      typeof obj.name !== 'string' ||
      typeof obj.realmIndex !== 'number' ||
      !Array.isArray(obj.deck) ||
      obj.deck.length === 0
    ) {
      return null;
    }
    return obj as PlayerState;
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
