import { Heart, Gift, X } from 'lucide-react';
import { ITEMS } from '../data/cultivation';
import { NPCS } from '../data/locations';
import { xianxiaAudio } from '../audio/xianxiaAudio';
import type { PlayerState, StoryChoice, StoryEventDef } from '../types/game';

interface DialogueOverlayProps {
  event: StoryEventDef;
  player: PlayerState;
  onChoose: (choice: StoryChoice) => void;
  onGiftNpc: (npcId: string, itemId: string) => void;
  onClose: () => void;
}

export function DialogueOverlay({
  event,
  player,
  onChoose,
  onGiftNpc,
  onClose,
}: DialogueOverlayProps) {
  const npc = event.npcId ? NPCS[event.npcId] : undefined;
  const affinity = npc ? (player.affinity[npc.id] ?? 0) : null;
  const isAscendedNpc = npc && (affinity ?? 0) >= 60;
  const gifts = ITEMS.filter((i) => i.kind === 'gift' && (player.items[i.id] ?? 0) > 0);

  return (
    <div className="fixed inset-0 z-50 bg-slate-950/75 backdrop-blur-md flex items-center justify-center p-3 sm:p-6">
      <div className="max-w-5xl w-full grid grid-cols-1 md:grid-cols-12 gap-4 items-center">
        {/* Left: Full-bleed Luminous Sanguozhi Portrait Card (ZERO black backdrop!) */}
        <div className="md:col-span-5 flex justify-center">
          <div className="relative w-full max-w-[360px] aspect-[3/4] rounded-2xl overflow-hidden border-2 border-amber-300/80 shadow-2xl bg-slate-900">
            <img
              src={event.portrait}
              alt={event.speakerName}
              className="w-full h-full object-cover anim-float"
            />
            {isAscendedNpc && (
              <div
                className="anim-sheen absolute inset-y-0 w-1/3 pointer-events-none"
                style={{
                  background:
                    'linear-gradient(90deg, transparent, rgba(254,240,138,0.55), transparent)',
                }}
              />
            )}
            <div className="absolute inset-2 rounded-xl border border-amber-200/40 pointer-events-none" />
            <div
              className="absolute inset-x-0 bottom-0 pt-14 pb-3 px-4"
              style={{
                background:
                  'linear-gradient(to top, rgba(6,10,22,0.92), rgba(6,10,22,0.4) 60%, transparent)',
              }}
            >
              <div className="text-xs text-amber-300 font-semibold">
                {isAscendedNpc && npc ? npc.ascendedTitle : event.speakerTitle}
              </div>
              <div className="flex items-center justify-between mt-0.5">
                <span className="text-2xl font-black font-xianxia text-white tracking-wider">
                  {event.speakerName}
                </span>
                {affinity !== null && (
                  <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full bg-rose-500/25 border border-rose-300/60 text-xs text-rose-200 font-bold">
                    <Heart className="w-3.5 h-3.5 fill-rose-400 text-rose-400" /> 好感 {affinity}
                  </span>
                )}
              </div>
            </div>
          </div>
        </div>

        {/* Right: Ancient Gilded Dialogue Box & Branching Choices */}
        <div className="md:col-span-7 bg-slate-950/90 border-2 border-amber-400/60 rounded-2xl p-5 sm:p-6 shadow-2xl space-y-4">
          <div className="flex items-start justify-between gap-3 border-b border-amber-300/25 pb-3">
            <div>
              <span className="text-xs text-amber-300/90 tracking-widest">仙 途 奇 遇</span>
              <h2 className="text-xl sm:text-2xl font-black font-xianxia text-amber-50 mt-0.5">
                {event.title}
              </h2>
            </div>
            <button
              type="button"
              onClick={onClose}
              className="p-1.5 rounded-lg bg-slate-800 hover:bg-slate-700 text-slate-300 cursor-pointer"
              title="暂离"
            >
              <X className="w-4 h-4" />
            </button>
          </div>

          <p className="text-sm sm:text-base text-amber-50/95 leading-relaxed font-xianxia bg-slate-900/70 border border-amber-300/20 rounded-xl p-4">
            {event.text}
          </p>

          {/* Direct Gift Bar when speaking with an NPC */}
          {npc && gifts.length > 0 && (
            <div className="flex flex-wrap items-center gap-2 bg-rose-950/35 border border-rose-400/35 rounded-xl px-3 py-2">
              <span className="text-xs text-rose-200 inline-flex items-center gap-1 font-semibold">
                <Gift className="w-3.5 h-3.5" /> 赠予礼品（好感≥75获秘传绝技）：
              </span>
              {gifts.map((g) => (
                <button
                  key={g.id}
                  type="button"
                  onClick={() => {
                    xianxiaAudio.playHeal();
                    onGiftNpc(npc.id, g.id);
                  }}
                  className="px-2.5 py-1 rounded-lg bg-rose-500/25 hover:bg-rose-500/45 border border-rose-300/60 text-xs text-rose-100 cursor-pointer"
                >
                  {g.name} ×{player.items[g.id]} (+{g.affinityGain})
                </button>
              ))}
            </div>
          )}

          {/* Branching Story Choices */}
          <div className="space-y-2.5">
            {event.choices.map((ch, idx) => {
              const cost = ch.spiritStonesDelta && ch.spiritStonesDelta < 0 ? Math.abs(ch.spiritStonesDelta) : 0;
              const unaffordable = cost > 0 && player.spiritStones < cost;
              return (
                <button
                  key={ch.id}
                  type="button"
                  disabled={unaffordable}
                  onClick={() => {
                    if (unaffordable) return;
                    xianxiaAudio.playUiClick();
                    onChoose(ch);
                  }}
                  className={`w-full p-3.5 rounded-xl border text-left transition shadow-md group ${
                    unaffordable
                      ? 'border-slate-700/70 bg-slate-900/60 opacity-55 cursor-not-allowed'
                      : 'border-amber-300/45 bg-gradient-to-r from-slate-900 to-slate-800/90 hover:border-amber-300 hover:from-amber-950/60 hover:to-slate-900 cursor-pointer'
                  }`}
                >
                  <div className="flex items-center justify-between gap-2">
                    <span className="font-xianxia font-bold text-sm sm:text-base text-amber-100 group-hover:text-amber-300">
                      {idx + 1}. {ch.text}
                    </span>
                    {unaffordable && (
                      <span className="text-[11px] font-bold px-2 py-0.5 rounded bg-rose-950/90 border border-rose-400/50 text-rose-300 shrink-0">
                        灵石不足 ({player.spiritStones}/{cost})
                      </span>
                    )}
                  </div>
                  <div className="text-xs text-cyan-200/85 mt-1">{ch.hint}</div>
                </button>
              );
            })}
          </div>
        </div>
      </div>
    </div>
  );
}
