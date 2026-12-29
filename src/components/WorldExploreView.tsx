import { useEffect, useRef, useState } from 'react';
import {
  BookOpen,
  Compass,
  Flame,
  Heart,
  Layers,
  Map as MapIcon,
  Moon,
  ShoppingBag,
  Sparkles,
  Swords,
  Volume2,
  VolumeX,
  X,
  Lock,
} from 'lucide-react';
import { BREAKTHROUGH_TRAITS, DESTINIES, getRealmDef, REALMS } from '../data/cultivation';
import { ENEMIES } from '../data/enemies';
import { LOCATIONS, NPCS } from '../data/locations';
import { canBreakthrough } from '../engine/cultivationEngine';
import { xianxiaAudio } from '../audio/xianxiaAudio';
import type { LocationId, PlayerState } from '../types/game';
import { SkillCard } from './SkillCard';

interface WorldExploreViewProps {
  player: PlayerState;
  toast: string;
  onTravel: (locId: LocationId) => void;
  onTalkNpc: (npcId: string) => void;
  onTriggerExploreEvent: () => void;
  onFightEnemy: (enemyId: string) => void;
  onOpenLibrary: () => void;
  onOpenMarket: () => void;
  onRest: () => void;
  onAttemptBreakthrough: () => void;
  onReturnTitle: () => void;
}

export function WorldExploreView({
  player,
  toast,
  onTravel,
  onTalkNpc,
  onTriggerExploreEvent,
  onFightEnemy,
  onOpenLibrary,
  onOpenMarket,
  onRest,
  onAttemptBreakthrough,
  onReturnTitle,
}: WorldExploreViewProps) {
  const [showMap, setShowMap] = useState(false);
  const [showDeck, setShowDeck] = useState(false);
  const [showProfile, setShowProfile] = useState(false);
  const [muted, setMuted] = useState(xianxiaAudio.isMuted());
  const ambientCanvasRef = useRef<HTMLCanvasElement | null>(null);

  const loc = LOCATIONS[player.locationId];
  const realm = getRealmDef(player.realmIndex);
  const btCheck = canBreakthrough(player);
  const xpPct = Math.min(100, Math.round((player.xp / realm.xpRequired) * 100));
  const daoLabel =
    player.righteous >= 30 ? '正道剑心' : player.righteous <= -15 ? '魔道霸心' : '逍遥散心';

  // Ambient floating particles matching current Xianxia location
  useEffect(() => {
    const canvas = ambientCanvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    const pts = Array.from({ length: 34 }, () => ({
      x: Math.random(),
      y: Math.random(),
      vx: (Math.random() - 0.5) * 0.0005,
      vy:
        loc.particleTheme === 'sakura'
          ? 0.0007 + Math.random() * 0.0008
          : -(0.0005 + Math.random() * 0.0008),
      size: 3 + Math.random() * 5,
      phase: Math.random() * 6.28,
    }));

    const colorMap: Record<typeof loc.particleTheme, string> = {
      gold_mist: 'rgba(254, 240, 138, 0.78)',
      sakura: 'rgba(255, 198, 222, 0.85)',
      lantern: 'rgba(253, 186, 116, 0.85)',
      violet_wisp: 'rgba(196, 181, 253, 0.8)',
      blood_ember: 'rgba(251, 113, 133, 0.85)',
    };

    let rafId = 0;
    const draw = (now: number) => {
      const w = canvas.clientWidth || 1280;
      const h = canvas.clientHeight || 720;
      if (canvas.width !== w || canvas.height !== h) {
        canvas.width = w;
        canvas.height = h;
      }
      ctx.clearRect(0, 0, w, h);
      const t = now * 0.001;
      ctx.save();
      ctx.globalCompositeOperation = 'lighter';
      ctx.fillStyle = colorMap[loc.particleTheme];
      for (const p of pts) {
        p.x += p.vx + Math.sin(t + p.phase) * 0.00025;
        p.y += p.vy;
        if (p.x < -0.02) p.x = 1.02;
        if (p.x > 1.02) p.x = -0.02;
        if (p.y < -0.03) p.y = 1.03;
        if (p.y > 1.03) p.y = -0.03;
        ctx.globalAlpha = 0.45 + 0.45 * Math.sin(t * 2.4 + p.phase);
        ctx.beginPath();
        if (loc.particleTheme === 'sakura') {
          ctx.ellipse(p.x * w, p.y * h, p.size, p.size * 0.5, t + p.phase, 0, Math.PI * 2);
        } else {
          ctx.arc(p.x * w, p.y * h, p.size * 0.65, 0, Math.PI * 2);
        }
        ctx.fill();
      }
      ctx.restore();
      rafId = requestAnimationFrame(draw);
    };
    rafId = requestAnimationFrame(draw);
    return () => cancelAnimationFrame(rafId);
  }, [loc.particleTheme]);

  return (
    <div className="relative min-h-screen w-full overflow-hidden flex flex-col text-amber-50">
      {/* Full-bleed Sunlit Location Scene */}
      <img
        src={loc.sceneArt}
        alt={loc.name}
        className="fixed inset-0 w-full h-full object-cover transition-all duration-700"
      />
      <div
        className="fixed inset-0 pointer-events-none"
        style={{
          background:
            'linear-gradient(to bottom, rgba(6,10,22,0.72) 0%, rgba(6,10,22,0.18) 38%, rgba(6,10,22,0.45) 75%, rgba(4,8,18,0.88) 100%)',
        }}
      />
      <canvas
        ref={ambientCanvasRef}
        className="fixed inset-0 w-full h-full pointer-events-none"
      />

      {/* Top Cultivation HUD Bar */}
      <header className="relative z-20 px-3 sm:px-5 py-2.5 bg-slate-950/70 backdrop-blur-md border-b border-amber-300/30 flex flex-wrap items-center justify-between gap-3">
        <div className="flex items-center gap-3">
          <button
            type="button"
            onClick={() => {
              xianxiaAudio.playUiClick();
              setShowProfile(true);
            }}
            className="flex items-center gap-2.5 px-2.5 py-1 rounded-xl bg-slate-900/80 border border-amber-300/50 hover:border-amber-200 transition cursor-pointer"
          >
            <img
              src={realm.heroPortrait}
              alt={player.name}
              className="w-10 h-10 rounded-lg object-cover object-top border border-amber-300/70"
            />
            <div className="text-left">
              <div className="flex items-center gap-1.5">
                <span className="font-xianxia font-black text-sm text-amber-100">
                  {player.name}
                </span>
                <span className="px-1.5 py-0.5 rounded bg-amber-400/25 text-amber-200 text-[10px] font-bold">
                  {realm.name} · {realm.stageTitle}
                </span>
              </div>
              <div className="flex items-center gap-2.5 text-[11px] text-slate-300 mt-0.5">
                <span className="text-emerald-300 font-semibold">
                  气血 {player.hp}/{player.maxHp}
                </span>
                <span className="text-amber-300 font-semibold">灵石 {player.spiritStones}</span>
                <span className="text-cyan-200 hidden sm:inline">
                  修为 {player.xp}/{realm.xpRequired} ({xpPct}%)
                </span>
              </div>
            </div>
          </button>

          <div className="hidden lg:flex items-center gap-2 text-xs text-amber-100/90 bg-slate-900/65 px-3 py-1.5 rounded-xl border border-slate-700/80">
            <span>
              仙历 第{player.year}年{player.month}月
            </span>
            <span className="text-slate-500">|</span>
            <span className="text-cyan-200">{daoLabel} ({player.righteous})</span>
          </div>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <button
            type="button"
            onClick={() => {
              xianxiaAudio.playUiClick();
              setShowMap(true);
            }}
            className="px-3 py-1.5 rounded-xl bg-amber-400/20 hover:bg-amber-400/35 border border-amber-300/60 text-xs font-bold text-amber-100 flex items-center gap-1.5 cursor-pointer"
          >
            <MapIcon className="w-3.5 h-3.5" /> 九州舆图
          </button>
          <button
            type="button"
            onClick={() => {
              xianxiaAudio.playUiClick();
              setShowDeck(true);
            }}
            className="px-3 py-1.5 rounded-xl bg-slate-900/80 hover:bg-slate-800 border border-slate-600/70 text-xs font-semibold text-slate-100 flex items-center gap-1.5 cursor-pointer"
          >
            <Layers className="w-3.5 h-3.5 text-cyan-300" /> 卡组 ({player.deck.length})
          </button>
          <button
            type="button"
            onClick={() => {
              xianxiaAudio.playUiClick();
              setShowProfile(true);
            }}
            className="px-3 py-1.5 rounded-xl bg-slate-900/80 hover:bg-slate-800 border border-slate-600/70 text-xs font-semibold text-amber-200 flex items-center gap-1.5 cursor-pointer"
          >
            <Sparkles className="w-3.5 h-3.5" /> 境界图鉴
          </button>
          <button
            type="button"
            onClick={() => setMuted(xianxiaAudio.toggleMute())}
            className="p-1.5 rounded-xl bg-slate-900/80 hover:bg-slate-800 border border-slate-600/70 text-slate-200 cursor-pointer"
            title="音效开关"
          >
            {muted ? <VolumeX className="w-4 h-4" /> : <Volume2 className="w-4 h-4" />}
          </button>
          <button
            type="button"
            onClick={onReturnTitle}
            className="px-2.5 py-1.5 rounded-xl bg-slate-900/80 hover:bg-slate-800 border border-slate-600/70 text-xs text-slate-300 cursor-pointer"
          >
            主界面
          </button>
        </div>
      </header>

      {/* Toast Notification */}
      {toast && (
        <div className="relative z-20 max-w-2xl mx-auto mt-3 px-4 py-2 rounded-full bg-slate-950/85 border border-amber-300/65 text-xs sm:text-sm text-amber-100 text-center shadow-xl backdrop-blur-md">
          {toast}
        </div>
      )}

      {/* Main Content Stage */}
      <main className="relative z-10 flex-1 max-w-6xl w-full mx-auto px-4 py-5 flex flex-col justify-between gap-5">
        {/* Location Banner + Hero & Local NPC Splash Cards */}
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-5 items-end flex-1">
          {/* Left: Location Title + Hero Current Realm Evolution Card */}
          <div className="lg:col-span-5 space-y-4">
            <div className="bg-slate-950/65 backdrop-blur-md border border-amber-300/35 rounded-2xl p-4 shadow-xl">
              <div className="text-xs text-amber-300 tracking-[0.25em]">{loc.subtitle}</div>
              <h1 className="text-2xl sm:text-3xl font-black font-xianxia text-white mt-0.5">
                {loc.name}
              </h1>
              <p className="text-xs sm:text-sm text-amber-50/85 mt-1.5 leading-relaxed">
                {loc.description}
              </p>

              {/* Cultivation XP Progress Bar + Breakthrough CTA */}
              <div className="mt-3 pt-3 border-t border-amber-300/20 space-y-1.5">
                <div className="flex items-center justify-between text-xs">
                  <span className="text-cyan-200 font-semibold">
                    当前修为（{realm.name} · 第 {realm.index + 1}/7 境）
                  </span>
                  <span className="font-mono text-amber-200">
                    {player.xp} / {realm.xpRequired}
                  </span>
                </div>
                <div className="w-full h-2.5 bg-slate-800/90 rounded-full overflow-hidden border border-amber-300/25">
                  <div
                    className="h-full bg-gradient-to-r from-cyan-400 via-emerald-400 to-amber-300 transition-all duration-300"
                    style={{ width: `${xpPct}%` }}
                  />
                </div>
                {btCheck.ready && (
                  <button
                    type="button"
                    onClick={() => {
                      xianxiaAudio.playBreakthrough();
                      onAttemptBreakthrough();
                    }}
                    className="w-full mt-2 py-2.5 rounded-xl bg-gradient-to-r from-amber-400 via-yellow-300 to-amber-500 text-slate-950 font-black font-xianxia text-sm tracking-widest shadow-xl hover:brightness-110 animate-pulse cursor-pointer"
                  >
                    ★ 灵气圆满 · 立即冲击【{getRealmDef(player.realmIndex + 1).name}】 ★
                  </button>
                )}
              </div>
            </div>

            {/* Hero Current-Realm Live Card */}
            <button
              type="button"
              onClick={() => {
                xianxiaAudio.playUiClick();
                setShowProfile(true);
              }}
              className="w-full bg-slate-950/70 backdrop-blur-md border-2 border-amber-300/50 hover:border-amber-200 rounded-2xl p-3 flex items-center gap-3.5 text-left transition shadow-xl cursor-pointer group"
            >
              <div className="relative w-20 h-26 rounded-xl overflow-hidden border border-amber-300/70 shrink-0">
                <img
                  src={realm.heroPortrait}
                  alt={realm.stageTitle}
                  className="w-full h-full object-cover object-top group-hover:scale-105 transition duration-500"
                />
              </div>
              <div className="min-w-0 flex-1 space-y-1">
                <div className="flex items-center gap-1.5">
                  <span className="px-1.5 py-0.5 rounded bg-amber-400 text-slate-950 text-[10px] font-black">
                    第{realm.visualTier}阶造型
                  </span>
                  <span className="text-xs text-cyan-200 truncate">{realm.auraLabel}</span>
                </div>
                <div className="font-xianxia font-black text-lg text-white">
                  {player.name} · {realm.stageTitle}
                </div>
                <div className="text-xs text-slate-300">
                  灵气上限 {realm.maxQi} · 护身飞剑 {realm.orbitSwords} 把 · 逆天改命 {player.traitIds.length} 项
                </div>
              </div>
            </button>
          </div>

          {/* Right: Luminous Female NPC Splash Cards + Wild Demoness Encounters */}
          <div className="lg:col-span-7 flex flex-col items-end justify-end gap-4">
            <div className="flex flex-wrap justify-end gap-4 w-full">
              {loc.npcIds.map((npcId) => {
                const npc = NPCS[npcId];
                const aff = player.affinity[npcId] ?? 0;
                const isAscended = aff >= 60;
                return (
                  <button
                    key={npc.id}
                    type="button"
                    onClick={() => {
                      xianxiaAudio.playUiClick();
                      onTalkNpc(npc.id);
                    }}
                    className="relative w-52 sm:w-56 aspect-[3/4] rounded-2xl overflow-hidden border-2 border-amber-300/80 hover:border-amber-200 shadow-2xl transition transform hover:-translate-y-2 cursor-pointer group text-left"
                  >
                    <img
                      src={npc.portrait}
                      alt={npc.name}
                      className="w-full h-full object-cover group-hover:scale-105 transition duration-500"
                    />
                    {isAscended && (
                      <div
                        className="anim-sheen absolute inset-y-0 w-1/3 pointer-events-none"
                        style={{
                          background:
                            'linear-gradient(90deg, transparent, rgba(254,240,138,0.55), transparent)',
                        }}
                      />
                    )}
                    <div className="absolute top-2.5 left-2.5 px-2 py-0.5 rounded-full bg-slate-950/75 border border-rose-300/60 text-[11px] text-rose-200 font-bold inline-flex items-center gap-1">
                      <Heart className="w-3 h-3 fill-rose-400 text-rose-400" /> {aff}
                    </div>
                    <div className="absolute top-2.5 right-2.5 px-2 py-0.5 rounded-full bg-amber-400 text-slate-950 text-[10px] font-black shadow">
                      对话 / 论道
                    </div>
                    <div
                      className="absolute inset-x-0 bottom-0 pt-14 pb-3 px-3.5"
                      style={{
                        background:
                          'linear-gradient(to top, rgba(4,8,18,0.94), rgba(4,8,18,0.35) 65%, transparent)',
                      }}
                    >
                      <div className="text-[11px] text-amber-300 font-semibold truncate">
                        {isAscended ? npc.ascendedTitle : npc.title}
                      </div>
                      <div className="text-xl font-black font-xianxia text-white">{npc.name}</div>
                    </div>
                  </button>
                );
              })}

              {/* On Final Boss Peak, display Empress Mo Li's intimidating card! */}
              {loc.isFinalArena && (
                <button
                  type="button"
                  onClick={() => {
                    xianxiaAudio.playSlash(0.75, true);
                    onTriggerExploreEvent();
                  }}
                  className="relative w-56 sm:w-64 aspect-[3/4] rounded-2xl overflow-hidden border-2 border-rose-400 shadow-2xl shadow-rose-600/35 transition transform hover:-translate-y-2 cursor-pointer group text-left"
                >
                  <img
                    src="./assets/portraits/boss_moli.jpg"
                    alt="魔后墨璃"
                    className="w-full h-full object-cover group-hover:scale-105 transition duration-500"
                  />
                  <div className="absolute top-2.5 right-2.5 px-2.5 py-0.5 rounded-full bg-rose-600 text-white text-[10px] font-black shadow">
                    ★ 终极魔后 Boss
                  </div>
                  <div
                    className="absolute inset-x-0 bottom-0 pt-14 pb-3 px-4"
                    style={{
                      background:
                        'linear-gradient(to top, rgba(16,4,10,0.95), rgba(16,4,10,0.35) 65%, transparent)',
                    }}
                  >
                    <div className="text-xs text-rose-300 font-bold">血月蚀天 · 大乘魔尊</div>
                    <div className="text-2xl font-black font-xianxia text-white">魔后 · 墨璃</div>
                  </div>
                </button>
              )}
            </div>
          </div>
        </div>

        {/* Bottom Action Dock */}
        <div className="bg-slate-950/80 backdrop-blur-xl border border-amber-300/40 rounded-2xl p-3 flex flex-wrap items-center justify-between gap-2.5 shadow-2xl">
          <div className="flex flex-wrap items-center gap-2">
            <button
              type="button"
              onClick={() => {
                xianxiaAudio.playUiClick();
                onTriggerExploreEvent();
              }}
              className="px-4 py-2.5 rounded-xl bg-gradient-to-r from-cyan-500 to-teal-400 text-slate-950 font-black font-xianxia text-sm flex items-center gap-1.5 shadow-lg hover:brightness-110 cursor-pointer"
            >
              <Compass className="w-4 h-4" /> 游历奇遇
            </button>

            {loc.wildEnemyIds.map((eid) => {
              const e = ENEMIES[eid];
              return (
                <button
                  key={eid}
                  type="button"
                  onClick={() => {
                    xianxiaAudio.playSlash(1.0, false);
                    onFightEnemy(eid);
                  }}
                  className={`px-4 py-2.5 rounded-xl font-bold font-xianxia text-sm flex items-center gap-1.5 shadow-lg hover:brightness-110 cursor-pointer ${
                    e.isBoss
                      ? 'bg-gradient-to-r from-rose-600 to-red-500 text-white border border-amber-300/70'
                      : 'bg-rose-950/90 border border-rose-400/60 text-rose-100 hover:bg-rose-900'
                  }`}
                >
                  <Swords className="w-4 h-4" /> 战 · {e.name}
                </button>
              );
            })}

            {loc.hasLibrary && (
              <button
                type="button"
                onClick={() => {
                  xianxiaAudio.playUiClick();
                  onOpenLibrary();
                }}
                className="px-4 py-2.5 rounded-xl bg-indigo-950/90 border border-cyan-300/60 text-cyan-100 hover:bg-indigo-900 font-bold font-xianxia text-sm flex items-center gap-1.5 cursor-pointer"
              >
                <BookOpen className="w-4 h-4" /> 藏经剑阁
              </button>
            )}

            {loc.hasMarket && (
              <button
                type="button"
                onClick={() => {
                  xianxiaAudio.playUiClick();
                  onOpenMarket();
                }}
                className="px-4 py-2.5 rounded-xl bg-amber-950/90 border border-amber-300/60 text-amber-100 hover:bg-amber-900 font-bold font-xianxia text-sm flex items-center gap-1.5 cursor-pointer"
              >
                <ShoppingBag className="w-4 h-4" /> 红尘坊市
              </button>
            )}
          </div>

          <button
            type="button"
            onClick={() => {
              xianxiaAudio.playHeal();
              onRest();
            }}
            className="px-4 py-2.5 rounded-xl bg-emerald-950/90 border border-emerald-400/60 text-emerald-100 hover:bg-emerald-900 font-bold font-xianxia text-sm flex items-center gap-1.5 cursor-pointer"
          >
            <Moon className="w-4 h-4" /> 打坐吐纳（满血 +24修为）
          </button>
        </div>
      </main>

      {/* World Map Modal */}
      {showMap && (
        <div className="fixed inset-0 z-50 bg-slate-950/80 backdrop-blur-md flex items-center justify-center p-4">
          <div className="bg-slate-950 border-2 border-amber-400/70 rounded-2xl max-w-4xl w-full p-5 space-y-4 shadow-2xl max-h-[88vh] overflow-y-auto">
            <div className="flex items-center justify-between border-b border-amber-300/25 pb-3">
              <h2 className="text-xl font-black font-xianxia text-amber-100 flex items-center gap-2">
                <MapIcon className="w-5 h-5 text-amber-300" /> 九州仙途舆图
              </h2>
              <button
                type="button"
                onClick={() => setShowMap(false)}
                className="p-1.5 rounded-lg bg-slate-800 text-slate-300 cursor-pointer"
              >
                <X className="w-4 h-4" />
              </button>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3">
              {(Object.keys(LOCATIONS) as LocationId[]).map((lid) => {
                const l = LOCATIONS[lid];
                const locked = player.realmIndex < l.unlockRealmIndex;
                const isHere = player.locationId === lid;
                return (
                  <button
                    key={lid}
                    type="button"
                    disabled={locked}
                    onClick={() => {
                      xianxiaAudio.playUiClick();
                      onTravel(lid);
                      setShowMap(false);
                    }}
                    className={`relative rounded-xl overflow-hidden border-2 text-left transition cursor-pointer disabled:opacity-55 disabled:cursor-not-allowed ${
                      isHere
                        ? 'border-amber-300 ring-2 ring-amber-400/50'
                        : 'border-slate-700 hover:border-amber-300/70'
                    }`}
                  >
                    <div className="h-28 w-full relative">
                      <img src={l.sceneArt} alt={l.name} className="w-full h-full object-cover" />
                      {locked && (
                        <div className="absolute inset-0 bg-slate-950/75 flex items-center justify-center gap-1 text-xs font-bold text-amber-300">
                          <Lock className="w-4 h-4" /> 需【{getRealmDef(l.unlockRealmIndex).name}】解锁
                        </div>
                      )}
                      {isHere && (
                        <span className="absolute top-2 right-2 px-2 py-0.5 rounded-full bg-amber-400 text-slate-950 text-[10px] font-black">
                          当前所在
                        </span>
                      )}
                    </div>
                    <div className="p-3 bg-slate-900">
                      <div className="font-xianxia font-bold text-sm text-amber-100">{l.name}</div>
                      <div className="text-[11px] text-slate-400 mt-0.5">{l.subtitle}</div>
                    </div>
                  </button>
                );
              })}
            </div>
          </div>
        </div>
      )}

      {/* Deck Inspector Modal */}
      {showDeck && (
        <div className="fixed inset-0 z-50 bg-slate-950/80 backdrop-blur-md flex items-center justify-center p-4">
          <div className="bg-slate-950 border-2 border-amber-400/70 rounded-2xl max-w-5xl w-full p-5 space-y-4 shadow-2xl max-h-[88vh] flex flex-col">
            <div className="flex items-center justify-between border-b border-amber-300/25 pb-3">
              <h2 className="text-xl font-black font-xianxia text-amber-100">
                当前功法卡组（共 {player.deck.length} 张）
              </h2>
              <button
                type="button"
                onClick={() => setShowDeck(false)}
                className="p-1.5 rounded-lg bg-slate-800 text-slate-300 cursor-pointer"
              >
                <X className="w-4 h-4" />
              </button>
            </div>
            <div className="flex flex-wrap justify-center gap-3 overflow-y-auto py-2">
              {player.deck.map((ci) => (
                <SkillCard key={ci.uid} card={ci} compact />
              ))}
            </div>
          </div>
        </div>
      )}

      {/* 7-Realm Visual Ascension & Traits Profile Modal */}
      {showProfile && (
        <div className="fixed inset-0 z-50 bg-slate-950/85 backdrop-blur-md flex items-center justify-center p-4">
          <div className="bg-slate-950 border-2 border-amber-300/80 rounded-2xl max-w-5xl w-full p-5 space-y-4 shadow-2xl max-h-[90vh] overflow-y-auto">
            <div className="flex items-center justify-between border-b border-amber-300/25 pb-3">
              <h2 className="text-xl font-black font-xianxia text-amber-100 flex items-center gap-2">
                <Flame className="w-5 h-5 text-amber-300" /> {player.name} · 七大修仙境界与造型图鉴
              </h2>
              <button
                type="button"
                onClick={() => setShowProfile(false)}
                className="p-1.5 rounded-lg bg-slate-800 text-slate-300 cursor-pointer"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            {/* 3 Visual Tiers Showcase */}
            <div className="grid grid-cols-1 md:grid-cols-3 gap-3">
              {[REALMS[0], REALMS[2], REALMS[4]].map((r) => {
                const unlocked = player.realmIndex >= r.index;
                return (
                  <div
                    key={r.id}
                    className={`rounded-2xl overflow-hidden border-2 ${
                      unlocked ? 'border-amber-300' : 'border-slate-700 opacity-65'
                    } bg-slate-900`}
                  >
                    <div className="relative aspect-[3/4]">
                      <img
                        src={r.heroPortrait}
                        alt={r.stageTitle}
                        className="w-full h-full object-cover object-top"
                      />
                      <span
                        className={`absolute top-2.5 left-2.5 px-2.5 py-0.5 rounded-full text-xs font-black ${
                          unlocked ? 'bg-amber-400 text-slate-950' : 'bg-slate-900/85 text-slate-300'
                        }`}
                      >
                        {unlocked ? '已解锁形态' : `突破【${r.name}】解锁`}
                      </span>
                    </div>
                    <div className="p-3">
                      <div className="font-xianxia font-black text-base text-amber-100">
                        第 {r.visualTier} 阶 · {r.stageTitle}
                      </div>
                      <div className="text-xs text-cyan-200 mt-0.5">{r.auraLabel}</div>
                    </div>
                  </div>
                );
              })}
            </div>

            {/* 7-Realm Ladder */}
            <div className="grid grid-cols-2 sm:grid-cols-4 lg:grid-cols-7 gap-2">
              {REALMS.map((r) => {
                const isCur = r.index === player.realmIndex;
                const isPassed = r.index < player.realmIndex;
                return (
                  <div
                    key={r.id}
                    className={`p-2 rounded-xl border text-center text-xs ${
                      isCur
                        ? 'border-amber-300 bg-amber-400/20 text-amber-100 font-bold'
                        : isPassed
                          ? 'border-emerald-500/50 bg-emerald-950/35 text-emerald-200'
                          : 'border-slate-800 bg-slate-900/60 text-slate-400'
                    }`}
                  >
                    <div className="font-xianxia font-bold">{r.name}</div>
                    <div className="text-[10px] mt-0.5">灵气 {r.maxQi} · 飞剑 {r.orbitSwords}</div>
                  </div>
                );
              })}
            </div>

            {/* Destinies & Traits */}
            <div className="grid grid-cols-1 md:grid-cols-2 gap-3 text-xs">
              <div className="p-3.5 rounded-xl bg-slate-900 border border-slate-700 space-y-2">
                <div className="font-bold text-amber-200">先天气运</div>
                {player.destinyIds.map((id) => {
                  const d = DESTINIES.find((x) => x.id === id);
                  return d ? (
                    <div key={id} className="text-slate-200">
                      <strong className="text-amber-300">【{d.name}】</strong> {d.description}
                    </div>
                  ) : null;
                })}
              </div>
              <div className="p-3.5 rounded-xl bg-slate-900 border border-slate-700 space-y-2">
                <div className="font-bold text-cyan-200">已获逆天改命（{player.traitIds.length}）</div>
                {player.traitIds.length === 0 ? (
                  <div className="text-slate-400">修为圆满后冲击更高境界，即可择选逆天改命！</div>
                ) : (
                  player.traitIds.map((id) => {
                    const tr = BREAKTHROUGH_TRAITS.find((x) => x.id === id);
                    return tr ? (
                      <div key={id} className="text-slate-200">
                        <strong className="text-cyan-300">【{tr.name}】</strong> {tr.description}
                      </div>
                    ) : null;
                  })
                )}
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
