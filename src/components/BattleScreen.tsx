import { useEffect, useRef, useState } from 'react';
import { AlertTriangle, Shield, Sparkles, Swords, Volume2, VolumeX, Zap, Flame } from 'lucide-react';
import { getRealmDef, ITEMS } from '../data/cultivation';
import { ENEMIES } from '../data/enemies';
import {
  endPlayerTurn,
  getEffectiveCardCost,
  initCombat,
  playCard,
  useBattlePill,
} from '../engine/combatEngine';
import { xianxiaAudio } from '../audio/xianxiaAudio';
import type { CombatActionEvent, CombatState, PlayerState } from '../types/game';
import { BattleCanvas } from './BattleCanvas';
import { SkillCard } from './SkillCard';

interface BattleScreenProps {
  player: PlayerState;
  enemyId: string;
  sceneBg: string;
  isBreakthrough?: boolean;
  onVictory: (remainingHp: number, updatedItems: Record<string, number>) => void;
  onDefeat: (updatedItems: Record<string, number>) => void;
}

export function BattleScreen({
  player,
  enemyId,
  sceneBg,
  isBreakthrough = false,
  onVictory,
  onDefeat,
}: BattleScreenProps) {
  const [combat, setCombat] = useState<CombatState>(() => initCombat(player, enemyId));
  const [eventBatch, setEventBatch] = useState<{ id: number; events: CombatActionEvent[] } | null>(
    null
  );
  const [isAnimating, setIsAnimating] = useState(false);
  const [muted, setMuted] = useState(xianxiaAudio.isMuted());
  const isAnimatingRef = useRef(false);
  const unlockTimerRef = useRef<number | null>(null);
  const batchIdRef = useRef(0);

  useEffect(() => {
    return () => {
      if (unlockTimerRef.current !== null) {
        window.clearTimeout(unlockTimerRef.current);
        unlockTimerRef.current = null;
      }
    };
  }, []);

  const realm = getRealmDef(player.realmIndex);
  const enemy = ENEMIES[enemyId];
  const currentIntent = enemy.intents[combat.intentIndex % enemy.intents.length];
  const displayedIntentDmg =
    combat.playerVulnerable > 0
      ? Math.round(currentIntent.damage * 1.3)
      : currentIntent.damage;
  const pills = ITEMS.filter((i) => i.kind === 'pill' && (combat.items[i.id] ?? 0) > 0);

  const lockDurationMs = (events: CombatActionEvent[]): number => {
    const hasCutin = events.some((e) => e.type === 'ultimate_cutin');
    const hasEnemy = events.some((e) => e.type === 'enemy_attack');
    if (hasCutin) return 1550;
    if (hasEnemy) return 680;
    return Math.min(950, 420 + events.length * 110);
  };

  const scheduleUnlock = (ms: number) => {
    if (unlockTimerRef.current !== null) {
      window.clearTimeout(unlockTimerRef.current);
    }
    isAnimatingRef.current = true;
    setIsAnimating(true);
    unlockTimerRef.current = window.setTimeout(() => {
      unlockTimerRef.current = null;
      isAnimatingRef.current = false;
      setIsAnimating(false);
    }, ms);
  };

  const handlePlayCard = (idx: number) => {
    if (isAnimatingRef.current || combat.status !== 'ongoing') return;
    const res = playCard(combat, idx);
    if (res.state === combat) return;
    setCombat(res.state);
    setEventBatch({ id: ++batchIdRef.current, events: res.events });
    scheduleUnlock(lockDurationMs(res.events));
  };

  const handleUsePill = (itemId: string) => {
    if (isAnimatingRef.current || combat.status !== 'ongoing') return;
    const res = useBattlePill(combat, itemId);
    if (res.state === combat) return;
    setCombat(res.state);
    setEventBatch({ id: ++batchIdRef.current, events: res.events });
    scheduleUnlock(260);
  };

  const handleEndTurn = () => {
    if (isAnimatingRef.current || combat.status !== 'ongoing') return;
    const res = endPlayerTurn(combat);
    setCombat(res.state);
    setEventBatch({ id: ++batchIdRef.current, events: res.events });
    scheduleUnlock(lockDurationMs(res.events));
  };

  return (
    <div className="min-h-screen bg-slate-950 text-amber-50 flex flex-col">
      {/* Main 16:9 Animated Battle Stage */}
      <div className="relative w-full max-w-6xl mx-auto aspect-[16/9] max-h-[62vh] overflow-hidden border-b-2 border-amber-400/50 shadow-2xl">
        <BattleCanvas
          sceneBg={sceneBg}
          realmIndex={player.realmIndex}
          enemyId={enemyId}
          eventBatch={eventBatch}
        />

        {/* Top Combat HUD Overlay */}
        <div className="absolute top-3 inset-x-3 flex items-start justify-between gap-2 pointer-events-none">
          {/* Hero Status */}
          <div className="bg-slate-950/75 backdrop-blur-md border border-emerald-400/45 rounded-xl px-3.5 py-2 min-w-[200px] sm:min-w-[250px] shadow-xl">
            <div className="flex items-center justify-between text-xs font-bold font-xianxia">
              <span className="text-emerald-200">
                {player.name} · {realm.name}
              </span>
              <span className="font-mono text-emerald-300">
                {combat.playerHp}/{combat.playerMaxHp}
              </span>
            </div>
            <div className="w-full h-2 bg-slate-800 rounded-full overflow-hidden mt-1">
              <div
                className="h-full bg-gradient-to-r from-emerald-500 to-cyan-400 transition-all duration-200"
                style={{ width: `${(combat.playerHp / combat.playerMaxHp) * 100}%` }}
              />
            </div>
            <div className="flex flex-wrap items-center gap-2 mt-1.5 text-[11px]">
              <span className="inline-flex items-center gap-0.5 text-amber-300 font-bold">
                <Sparkles className="w-3.5 h-3.5" /> 灵气 {combat.playerQi}/{combat.playerMaxQi}
              </span>
              {combat.playerShield > 0 && (
                <span className="inline-flex items-center gap-0.5 text-sky-300 font-bold">
                  <Shield className="w-3.5 h-3.5" /> 盾 {combat.playerShield}
                </span>
              )}
              {combat.swordIntent > 0 && (
                <span className="inline-flex items-center gap-0.5 text-cyan-300 font-bold">
                  <Swords className="w-3.5 h-3.5" /> 剑意 {combat.swordIntent}
                </span>
              )}
              {combat.thorns > 0 && (
                <span className="text-amber-200 font-semibold">反伤 {combat.thorns}</span>
              )}
              {combat.playerVulnerable > 0 && (
                <span className="inline-flex items-center gap-0.5 text-rose-300 font-bold">
                  <AlertTriangle className="w-3 h-3" /> 易伤 {combat.playerVulnerable}
                </span>
              )}
            </div>
          </div>

          {/* Center Turn Banner + Mute Toggle */}
          <div className="flex flex-col items-center gap-1">
            <div className="hidden md:block px-4 py-1 rounded-full bg-slate-950/75 border border-amber-300/50 text-xs font-xianxia text-amber-200 tracking-widest">
              {isBreakthrough ? '★ 境界渡劫守关战 ★' : `第 ${combat.turn} 回合 · ${realm.auraLabel}`}
            </div>
            <button
              type="button"
              onClick={() => setMuted(xianxiaAudio.toggleMute())}
              className="pointer-events-auto px-2.5 py-0.5 rounded-full bg-slate-950/70 border border-slate-600/60 text-[11px] text-slate-200 hover:border-amber-300 flex items-center gap-1 cursor-pointer"
            >
              {muted ? <VolumeX className="w-3 h-3" /> : <Volume2 className="w-3 h-3" />}
              {muted ? '静音' : '音效'}
            </button>
          </div>

          {/* Enemy Status */}
          <div className="bg-slate-950/75 backdrop-blur-md border border-rose-400/50 rounded-xl px-3.5 py-2 min-w-[200px] sm:min-w-[260px] shadow-xl">
            <div className="flex items-center justify-between text-xs font-bold font-xianxia">
              <span className="text-rose-200">
                {combat.enemyName} · {combat.enemyRealmLabel}
              </span>
              <span className="font-mono text-rose-300">
                {combat.enemyHp}/{combat.enemyMaxHp}
              </span>
            </div>
            <div className="w-full h-2 bg-slate-800 rounded-full overflow-hidden mt-1">
              <div
                className="h-full bg-gradient-to-r from-red-600 via-rose-500 to-amber-400 transition-all duration-200"
                style={{ width: `${(combat.enemyHp / combat.enemyMaxHp) * 100}%` }}
              />
            </div>
            <div className="flex flex-wrap items-center justify-between gap-1.5 mt-1.5 text-[11px]">
              <span className="text-amber-300 font-semibold">
                ⚔ 意图：{currentIntent.label} ({displayedIntentDmg}
                {currentIntent.hits && currentIntent.hits > 1 ? `×${currentIntent.hits}` : ''})
              </span>
              <div className="flex items-center gap-1.5">
                {combat.enemyShield > 0 && <span className="text-sky-300">盾{combat.enemyShield}</span>}
                {combat.enemyThunderMark > 0 && (
                  <span className="inline-flex items-center text-purple-300 font-bold">
                    <Zap className="w-3 h-3" /> 引雷{combat.enemyThunderMark}
                  </span>
                )}
                {combat.enemyBurn > 0 && (
                  <span className="inline-flex items-center text-orange-300 font-bold">
                    <Flame className="w-3 h-3" /> 灼烧{combat.enemyBurn}
                  </span>
                )}
                {combat.enemyVulnerable > 0 && (
                  <span className="text-rose-300 font-bold">易伤{combat.enemyVulnerable}</span>
                )}
              </div>
            </div>
          </div>
        </div>

        {/* Victory / Defeat Overlay (wait for final hit/cut-in animation to complete) */}
        {combat.status !== 'ongoing' && !isAnimating && (
          <div className="absolute inset-0 bg-slate-950/75 backdrop-blur-sm flex items-center justify-center p-4 z-40">
            <div className="bg-slate-900/95 border-2 border-amber-400/80 rounded-2xl p-6 max-w-md w-full text-center space-y-4 shadow-2xl">
              <h2 className="text-3xl font-black font-xianxia tracking-widest text-transparent bg-clip-text bg-gradient-to-b from-white via-amber-200 to-amber-500">
                {combat.status === 'victory' ? '大 获 全 胜' : '重 伤 遁 逃'}
              </h2>
              <p className="text-sm text-slate-200 leading-relaxed">
                {combat.status === 'victory'
                  ? `你成功击败了【${combat.enemyName}】！获得 ${enemy.xpReward} 点修为与 ${enemy.stoneReward} 灵石。`
                  : `不敌【${combat.enemyName}】，你催动遁符退回青云宗养伤（恢复半血、损失 10% 灵石，修为与卡组完好保留）。`}
              </p>
              <button
                type="button"
                onClick={() =>
                  combat.status === 'victory'
                    ? onVictory(combat.playerHp, combat.items)
                    : onDefeat(combat.items)
                }
                className="w-full py-2.5 rounded-xl bg-gradient-to-r from-amber-400 to-yellow-300 text-slate-950 font-bold font-xianxia text-base shadow-lg hover:brightness-110 cursor-pointer"
              >
                {combat.status === 'victory' ? '收取战利品' : '返回青云仙宗'}
              </button>
            </div>
          </div>
        )}
      </div>

      {/* Bottom Hand & Action Controls */}
      <div className="flex-1 w-full max-w-6xl mx-auto px-3 py-3 flex flex-col justify-between gap-2.5">
        {/* Pills & Deck Counters Bar */}
        <div className="flex flex-wrap items-center justify-between gap-2 text-xs">
          <div className="flex flex-wrap items-center gap-2">
            <span className="px-2.5 py-1 rounded-lg bg-slate-900 border border-slate-700 text-slate-300">
              牌库 {combat.drawPile.length} · 弃牌 {combat.discardPile.length}
            </span>
            {pills.map((pill) => (
              <button
                key={pill.id}
                type="button"
                disabled={isAnimating || combat.status !== 'ongoing'}
                onClick={() => handleUsePill(pill.id)}
                className="px-2.5 py-1 rounded-lg bg-emerald-950/90 border border-emerald-400/60 text-emerald-200 hover:bg-emerald-900 cursor-pointer disabled:opacity-45"
                title={pill.description}
              >
                服用 {pill.name} ×{combat.items[pill.id]}
              </button>
            ))}
          </div>

          <button
            type="button"
            disabled={isAnimating || combat.status !== 'ongoing'}
            onClick={handleEndTurn}
            className="px-5 py-2 rounded-xl bg-gradient-to-r from-amber-500 to-orange-500 text-slate-950 font-black font-xianxia text-sm tracking-wider shadow-lg hover:brightness-110 cursor-pointer disabled:opacity-45"
          >
            {isAnimating ? '招式施展中...' : '结束回合'}
          </button>
        </div>

        {/* Hand of Gilded Skill Cards */}
        <div className="flex items-stretch justify-center gap-2 sm:gap-3 overflow-x-auto pt-4 pb-2 px-1">
          {combat.hand.map((card, idx) => {
            const effCost = getEffectiveCardCost(combat, card);
            const cantAfford = combat.playerQi < effCost;
            return (
              <SkillCard
                key={card.uid}
                card={card}
                effectiveCost={effCost}
                disabled={isAnimating || cantAfford || combat.status !== 'ongoing'}
                onClick={() => handlePlayCard(idx)}
              />
            );
          })}
        </div>
      </div>
    </div>
  );
}
