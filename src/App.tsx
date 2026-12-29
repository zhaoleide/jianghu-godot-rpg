import { useEffect, useState } from 'react';
import { STORY_EVENTS } from './data/events';
import { LOCATIONS } from './data/locations';
import {
  applyBattleDefeat,
  applyBattleVictory,
  applyDeferredEventRewards,
  applyEventChoice,
  buyCardInLibrary,
  buyItemInMarket,
  canBreakthrough,
  completeBreakthrough,
  createNewPlayer,
  getBreakthroughTraitOptions,
  giftNpc,
  makeCardInstance,
  removeCardInLibrary,
  resolveEndingForPlayer,
  restAtSect,
  travelToLocation,
  upgradeCardInLibrary,
} from './engine/cultivationEngine';
import { REALMS } from './data/cultivation';
import { clearSave, loadGame, saveGame } from './engine/saveManager';
import type { EndingId, LocationId, PlayerState, StoryChoice, StoryEventDef } from './types/game';
import { BattleScreen } from './components/BattleScreen';
import { BreakthroughModal } from './components/BreakthroughModal';
import { DialogueOverlay } from './components/DialogueOverlay';
import { LibraryShopModal } from './components/LibraryShopModal';
import { TitleDestinyScreen } from './components/TitleDestinyScreen';
import { WorldExploreView } from './components/WorldExploreView';

type ScreenMode = 'title' | 'explore' | 'battle';

export default function App() {
  const [existingSave, setExistingSave] = useState<PlayerState | null>(() => loadGame());
  const [player, setPlayer] = useState<PlayerState | null>(null);
  const [screen, setScreen] = useState<ScreenMode>('title');
  const [toast, setToast] = useState<string>('');

  const [activeEvent, setActiveEvent] = useState<StoryEventDef | null>(null);
  const [activeBattle, setActiveBattle] = useState<{
    enemyId: string;
    isBreakthrough: boolean;
    deferredChoice?: StoryChoice;
  } | null>(null);
  const [shopMode, setShopMode] = useState<'library' | 'market' | null>(null);
  const [rewardCards, setRewardCards] = useState<string[] | null>(null);
  const [pendingBreakthroughTraits, setPendingBreakthroughTraits] = useState<string[] | null>(null);
  const [activeEnding, setActiveEnding] = useState<EndingId | null>(null);

  // Auto-save whenever player state updates
  useEffect(() => {
    if (player) {
      saveGame(player);
      setExistingSave(player);
    }
  }, [player]);

  const showToast = (msg: string) => {
    setToast(msg);
  };

  const handleStartNew = (name: string, destinyIds: string[]) => {
    const fresh = createNewPlayer(name, destinyIds);
    setPlayer(fresh);
    setScreen('explore');
    setActiveEnding(null);
    showToast(`欢迎【${fresh.name}】踏入青云仙宗！点击右侧红颜立绘论道，或点击游历奇遇/斩妖历练。`);
  };

  const handleContinue = () => {
    if (!existingSave) return;
    setPlayer(existingSave);
    setScreen('explore');
    showToast(`已续接仙缘：欢迎回到【${LOCATIONS[existingSave.locationId].name}】！`);
  };

  const pickEvent = (locId: LocationId, npcId?: string) => {
    if (!player) return;
    const eligible = STORY_EVENTS.filter((ev) => {
      if (npcId && ev.npcId !== npcId) return false;
      if (!npcId && ev.locationId !== locId) return false;
      if (ev.minRealmIndex !== undefined && player.realmIndex < ev.minRealmIndex) return false;
      if (ev.onceFlag && player.flags[ev.onceFlag]) return false;
      return true;
    });
    const fallback = STORY_EVENTS.filter((ev) =>
      npcId ? ev.npcId === npcId : ev.locationId === locId
    );
    const pool = eligible.length > 0 ? eligible : fallback;
    if (pool.length === 0) {
      showToast('此处今日风平浪静，不妨前往其他仙境或点击历练斩妖。');
      return;
    }
    // Prefer uncompleted high-realm story events first
    const special = pool.find((e) => e.onceFlag && !player.flags[e.onceFlag]);
    const picked = special ?? pool[(player.month + player.battlesWon) % pool.length];
    setActiveEvent(picked);
  };

  const handleEventChoice = (choice: StoryChoice) => {
    if (!player) return;
    try {
      const res = applyEventChoice(player, choice);
      setPlayer(res.player);
      setActiveEvent(null);
      showToast(res.message);
      if (res.triggerBattleEnemyId) {
        setActiveBattle({
          enemyId: res.triggerBattleEnemyId,
          isBreakthrough: false,
          deferredChoice: res.deferredVictoryChoice,
        });
        setScreen('battle');
      }
    } catch (err) {
      showToast(err instanceof Error ? err.message : '无法选择该项');
    }
  };

  const handleGiftNpc = (npcId: string, itemId: string) => {
    if (!player) return;
    try {
      const res = giftNpc(player, npcId, itemId);
      setPlayer(res.player);
      showToast(res.message);
    } catch (err) {
      showToast(err instanceof Error ? err.message : '赠礼失败');
    }
  };

  const handleAttemptBreakthrough = () => {
    if (!player) return;
    const check = canBreakthrough(player);
    if (!check.ready) {
      showToast(check.reason ?? '尚未达到突破条件');
      return;
    }
    if (check.guardianEnemyId) {
      setActiveBattle({ enemyId: check.guardianEnemyId, isBreakthrough: true });
      setScreen('battle');
    } else {
      setPendingBreakthroughTraits(getBreakthroughTraitOptions(player));
    }
  };

  const handleBattleVictory = (remainingHp: number, updatedItems: Record<string, number>) => {
    if (!player || !activeBattle) return;
    const synced: PlayerState = { ...player, items: updatedItems };
    const win = applyBattleVictory(synced, activeBattle.enemyId, activeBattle.isBreakthrough, remainingHp);
    const rewardedPlayer = activeBattle.deferredChoice
      ? applyDeferredEventRewards(win.player, activeBattle.deferredChoice)
      : win.player;
    setPlayer(rewardedPlayer);
    setScreen('explore');
    const wasBreakthrough = activeBattle.isBreakthrough;
    setActiveBattle(null);

    if (wasBreakthrough) {
      setPendingBreakthroughTraits(getBreakthroughTraitOptions(rewardedPlayer));
    } else if (win.unlockedEnding) {
      setActiveEnding(win.unlockedEnding);
    } else {
      setRewardCards(win.rewardCardChoices);
    }
  };

  const handleBattleDefeat = (updatedItems: Record<string, number>) => {
    if (!player) return;
    const after = applyBattleDefeat({ ...player, items: updatedItems });
    setPlayer(after);
    setActiveBattle(null);
    setScreen('explore');
    showToast('已催动保命遁符返回青云仙宗休养，卡组、修为与红颜好感完好保留。');
  };

  if (screen === 'title' || !player) {
    return (
      <TitleDestinyScreen
        existingSave={existingSave}
        onContinue={handleContinue}
        onStartNew={handleStartNew}
      />
    );
  }

  if (screen === 'battle' && activeBattle) {
    const loc = LOCATIONS[player.locationId];
    return (
      <BattleScreen
        player={player}
        enemyId={activeBattle.enemyId}
        sceneBg={loc.sceneArt}
        isBreakthrough={activeBattle.isBreakthrough}
        onVictory={handleBattleVictory}
        onDefeat={handleBattleDefeat}
      />
    );
  }

  return (
    <>
      <WorldExploreView
        player={player}
        toast={toast}
        onTravel={(lid) => {
          try {
            const next = travelToLocation(player, lid);
            setPlayer(next);
            showToast(`御剑抵达【${LOCATIONS[lid].name}】。`);
          } catch (err) {
            showToast(err instanceof Error ? err.message : '无法前往');
          }
        }}
        onTalkNpc={(npcId) => pickEvent(player.locationId, npcId)}
        onTriggerExploreEvent={() => pickEvent(player.locationId)}
        onFightEnemy={(eid) => {
          setActiveBattle({ enemyId: eid, isBreakthrough: false });
          setScreen('battle');
        }}
        onOpenLibrary={() => setShopMode('library')}
        onOpenMarket={() => setShopMode('market')}
        onRest={() => {
          setPlayer(restAtSect(player));
          showToast('盘膝打坐吐纳一月，气血回满，修为 +24！');
        }}
        onAttemptBreakthrough={handleAttemptBreakthrough}
        onReturnTitle={() => setScreen('title')}
      />

      {activeEvent && (
        <DialogueOverlay
          event={activeEvent}
          player={player}
          onChoose={handleEventChoice}
          onGiftNpc={handleGiftNpc}
          onClose={() => setActiveEvent(null)}
        />
      )}

      {shopMode && (
        <LibraryShopModal
          mode={shopMode}
          player={player}
          onBuyCard={(cid) => {
            const next = buyCardInLibrary(player, cid);
            setPlayer(next);
          }}
          onUpgradeCard={(uid) => {
            const next = upgradeCardInLibrary(player, uid);
            setPlayer(next);
          }}
          onRemoveCard={(uid) => {
            const next = removeCardInLibrary(player, uid);
            setPlayer(next);
          }}
          onBuyItem={(iid) => {
            const next = buyItemInMarket(player, iid);
            setPlayer(next);
          }}
          onClose={() => setShopMode(null)}
        />
      )}

      {rewardCards && (
        <BreakthroughModal
          mode="reward_card"
          player={player}
          rewardCardIds={rewardCards}
          onSelectRewardCard={(cid) => {
            if (cid) {
              setPlayer((p) =>
                p ? { ...p, deck: [...p.deck, makeCardInstance(cid, false)] } : p
              );
              showToast('已将新秘籍收录卡组！');
            }
            setRewardCards(null);
          }}
        />
      )}

      {pendingBreakthroughTraits && (
        <BreakthroughModal
          mode="trait_pick"
          player={player}
          traitOptionIds={pendingBreakthroughTraits}
          onSelectTrait={(tid) => {
            let evolved = completeBreakthrough(player, tid);
            setPendingBreakthroughTraits(null);
            if (evolved.realmIndex === REALMS.length - 1) {
              const ending = resolveEndingForPlayer(evolved);
              evolved = { ...evolved, endingUnlocked: ending };
              setPlayer(evolved);
              setActiveEnding(ending);
              showToast('大乘飞升！已达至高万剑女帝境，见证你的终局仙途！');
            } else {
              setPlayer(evolved);
              showToast('恭喜渡劫突破成功！气血上限、灵气上限与造型威压全面飞跃！');
            }
          }}
        />
      )}

      {activeEnding && (
        <BreakthroughModal
          mode="ending"
          player={player}
          endingId={activeEnding}
          onCloseEnding={() => setActiveEnding(null)}
          onRestart={() => {
            clearSave();
            setExistingSave(null);
            setPlayer(null);
            setActiveEnding(null);
            setActiveEvent(null);
            setActiveBattle(null);
            setShopMode(null);
            setRewardCards(null);
            setPendingBreakthroughTraits(null);
            setToast('');
            setScreen('title');
          }}
        />
      )}
    </>
  );
}
