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

    const valid = createNewPlayer('云昭', ['sword_heart']);
    // Invalid deck entries (raw strings or unknown cardId)
    localStorage.setItem(
      'wendao_qingyun_save_v1',
      JSON.stringify({ ...valid, deck: ['azure_slash'] })
    );
    expect(loadGame()).toBeNull();

    localStorage.setItem(
      'wendao_qingyun_save_v1',
      JSON.stringify({
        ...valid,
        deck: [{ uid: 'x1', cardId: 'nonexistent_card', upgraded: false }],
      })
    );
    expect(loadGame()).toBeNull();

    // Unknown locationId
    localStorage.setItem(
      'wendao_qingyun_save_v1',
      JSON.stringify({ ...valid, locationId: 'missing_place' })
    );
    expect(loadGame()).toBeNull();

    // Out-of-range or NaN realmIndex
    localStorage.setItem(
      'wendao_qingyun_save_v1',
      JSON.stringify({ ...valid, realmIndex: 99 })
    );
    expect(loadGame()).toBeNull();

    localStorage.setItem(
      'wendao_qingyun_save_v1',
      JSON.stringify({ ...valid, realmIndex: -1 })
    );
    expect(loadGame()).toBeNull();

    // Non-object items/affinity/flags or invalid maxHp
    localStorage.setItem(
      'wendao_qingyun_save_v1',
      JSON.stringify({ ...valid, items: null })
    );
    expect(loadGame()).toBeNull();

    localStorage.setItem(
      'wendao_qingyun_save_v1',
      JSON.stringify({ ...valid, maxHp: 0 })
    );
    expect(loadGame()).toBeNull();
  });
});

