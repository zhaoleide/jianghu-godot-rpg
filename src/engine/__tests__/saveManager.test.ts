import { beforeEach, describe, expect, it } from 'vitest';
import { createNewPlayer } from '../cultivationEngine';
import { clearSave, loadGame, saveGame } from '../saveManager';

// Simple in-memory localStorage mock for Node Vitest environment
const mem = new Map<string, string>();
Object.defineProperty(globalThis, 'localStorage', {
  value: {
    getItem: (k: string) => mem.get(k) ?? null,
    setItem: (k: string, v: string) => {
      mem.set(k, v);
    },
    removeItem: (k: string) => {
      mem.delete(k);
    },
    clear: () => mem.clear(),
  },
  configurable: true,
});

describe('saveManager', () => {
  beforeEach(() => {
    mem.clear();
  });

  it('round-trips a valid PlayerState cleanly', () => {
    const p = createNewPlayer('云昭', ['sword_heart']);
    saveGame(p);
    const loaded = loadGame();
    expect(loaded).not.toBeNull();
    expect(loaded?.name).toBe('云昭');
    expect(loaded?.deck.length).toBe(p.deck.length);
    clearSave();
    expect(loadGame()).toBeNull();
  });

  it('returns null safely when localStorage contains corrupted JSON or invalid schema', () => {
    localStorage.setItem('wendao_qingyun_save_v1', '{broken-json');
    expect(loadGame()).toBeNull();

    localStorage.setItem('wendao_qingyun_save_v1', JSON.stringify({ version: 999, name: 123 }));
    expect(loadGame()).toBeNull();
  });
});
