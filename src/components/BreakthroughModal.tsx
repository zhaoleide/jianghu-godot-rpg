import { Sparkles, Crown, ArrowRight, RotateCcw } from 'lucide-react';
import { BREAKTHROUGH_TRAITS, getRealmDef } from '../data/cultivation';
import { xianxiaAudio } from '../audio/xianxiaAudio';
import type { EndingId, PlayerState } from '../types/game';
import { SkillCard } from './SkillCard';

interface BreakthroughModalProps {
  mode: 'trait_pick' | 'reward_card' | 'ending';
  player: PlayerState;
  traitOptionIds?: string[];
  rewardCardIds?: string[];
  endingId?: EndingId;
  onSelectTrait?: (traitId: string) => void;
  onSelectRewardCard?: (cardId: string | null) => void;
  onRestart?: () => void;
  onCloseEnding?: () => void;
}

const ENDING_COPY: Record<
  EndingId,
  { title: string; subtitle: string; desc: string; art: string }
> = {
  righteous_goddess: {
    title: '九天玄女 · 剑镇山河',
    subtitle: '正道飞升大结局',
    desc: '血月散尽，你在九霄登仙台以万剑斩破魔劫。紫金八卦神环照耀九州，苏清璃与青云同道恭迎新任剑尊——你的威名与剑道永垂仙史！',
    art: './assets/portraits/hero_tier3.jpg',
  },
  demonic_empress: {
    title: '血月女帝 · 统御九幽',
    subtitle: '魔道至尊大结局',
    desc: '黑金魔剑折服于你的锋芒之下，血月甘为冠冕。你以无上修为君临九幽魔宫与青丘妖域，红颜相伴，天下修士莫敢仰视！',
    art: './assets/portraits/boss_moli.jpg',
  },
  wandering_immortal: {
    title: '逍遥红尘 · 绝代双绝',
    subtitle: '逍遥隐仙大结局',
    desc: '斩落魔劫后你并未留恋仙帝尊位，而是携涂山灵儿、霓裳仙子与苏清璃泛舟青莲仙镇、醉卧落樱剑坪，真正活成了快意恩仇的绝世散仙！',
    art: './assets/portraits/tushan_linger.jpg',
  },
};

export function BreakthroughModal({
  mode,
  player,
  traitOptionIds = [],
  rewardCardIds = [],
  endingId,
  onSelectTrait,
  onSelectRewardCard,
  onRestart,
  onCloseEnding,
}: BreakthroughModalProps) {
  const curRealm = getRealmDef(player.realmIndex);
  const nextRealm = getRealmDef(player.realmIndex + 1);
  const willEvolveArt = nextRealm.visualTier > curRealm.visualTier;

  if (mode === 'reward_card') {
    return (
      <div className="fixed inset-0 z-50 bg-slate-950/80 backdrop-blur-md flex items-center justify-center p-4">
        <div className="bg-slate-950 border-2 border-amber-400/75 rounded-2xl p-6 max-w-3xl w-full text-center space-y-5 shadow-2xl">
          <div>
            <div className="text-xs text-amber-300 tracking-[0.25em]">战 利 秘 籍</div>
            <h2 className="text-2xl font-black font-xianxia text-amber-100 mt-1">
              择一卷功法收录卡组
            </h2>
          </div>
          <div className="flex flex-wrap justify-center gap-4">
            {rewardCardIds.map((cid) => (
              <SkillCard
                key={cid}
                card={{ uid: cid, cardId: cid, upgraded: false }}
                onClick={() => {
                  xianxiaAudio.playUiClick();
                  onSelectRewardCard?.(cid);
                }}
              />
            ))}
          </div>
          <button
            type="button"
            onClick={() => onSelectRewardCard?.(null)}
            className="px-5 py-2 rounded-xl bg-slate-800 hover:bg-slate-700 text-xs text-slate-300 cursor-pointer"
          >
            放弃收录（保持卡组精简）
          </button>
        </div>
      </div>
    );
  }

  if (mode === 'ending' && endingId) {
    const info = ENDING_COPY[endingId];
    return (
      <div className="fixed inset-0 z-50 bg-slate-950/90 backdrop-blur-lg flex items-center justify-center p-4">
        <div className="bg-slate-950 border-2 border-amber-300 rounded-2xl max-w-4xl w-full overflow-hidden grid grid-cols-1 md:grid-cols-12 shadow-2xl">
          <div className="md:col-span-5 aspect-[3/4] md:aspect-auto">
            <img src={info.art} alt={info.title} className="w-full h-full object-cover" />
          </div>
          <div className="md:col-span-7 p-6 sm:p-8 flex flex-col justify-between space-y-5">
            <div className="space-y-3">
              <div className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-amber-400/20 border border-amber-300/60 text-xs text-amber-200 font-bold">
                <Crown className="w-3.5 h-3.5" /> {info.subtitle}
              </div>
              <h2 className="text-3xl sm:text-4xl font-black font-xianxia text-transparent bg-clip-text bg-gradient-to-r from-white via-amber-200 to-amber-400">
                {info.title}
              </h2>
              <p className="text-sm text-amber-50/90 leading-relaxed font-xianxia">{info.desc}</p>
              <div className="grid grid-cols-3 gap-2 pt-3 text-center text-xs">
                <div className="p-2.5 rounded-xl bg-slate-900 border border-amber-300/25">
                  <div className="text-slate-400">最终境界</div>
                  <div className="font-bold text-amber-200 mt-0.5">{curRealm.name}</div>
                </div>
                <div className="p-2.5 rounded-xl bg-slate-900 border border-amber-300/25">
                  <div className="text-slate-400">修道历时</div>
                  <div className="font-bold text-cyan-200 mt-0.5">
                    {player.year}年{player.month}月
                  </div>
                </div>
                <div className="p-2.5 rounded-xl bg-slate-900 border border-amber-300/25">
                  <div className="text-slate-400">胜场统计</div>
                  <div className="font-bold text-emerald-300 mt-0.5">{player.battlesWon} 战</div>
                </div>
              </div>
            </div>
            <div className="flex flex-wrap gap-3">
              <button
                type="button"
                onClick={onCloseEnding}
                className="flex-1 py-2.5 rounded-xl bg-slate-800 hover:bg-slate-700 border border-amber-300/40 text-amber-100 font-bold text-sm cursor-pointer"
              >
                继续游历九州
              </button>
              <button
                type="button"
                onClick={onRestart}
                className="flex-1 py-2.5 rounded-xl bg-gradient-to-r from-amber-400 to-yellow-300 text-slate-950 font-black font-xianxia text-sm flex items-center justify-center gap-1.5 cursor-pointer"
              >
                <RotateCcw className="w-4 h-4" /> 重开新轮回
              </button>
            </div>
          </div>
        </div>
      </div>
    );
  }

  // Trait pick + Realm Visual Evolution Reveal!
  const traits = traitOptionIds
    .map((id) => BREAKTHROUGH_TRAITS.find((t) => t.id === id))
    .filter((t): t is NonNullable<typeof t> => Boolean(t));

  return (
    <div className="fixed inset-0 z-50 bg-slate-950/85 backdrop-blur-md flex items-center justify-center p-4">
      <div className="bg-slate-950 border-2 border-amber-300 rounded-2xl p-6 max-w-4xl w-full space-y-5 shadow-2xl max-h-[92vh] overflow-y-auto">
        <div className="text-center space-y-1">
          <div className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-amber-400/20 border border-amber-300 text-xs font-bold text-amber-200">
            <Sparkles className="w-3.5 h-3.5" /> 渡 劫 成 功 · 境 界 突 破
          </div>
          <h2 className="text-3xl font-black font-xianxia text-transparent bg-clip-text bg-gradient-to-b from-white via-amber-200 to-amber-500">
            {curRealm.name} ⟶ {nextRealm.name}（{nextRealm.stageTitle}）
          </h2>
          <p className="text-xs text-cyan-200">
            气血上限提升至 {nextRealm.maxHp} · 灵气上限 {nextRealm.maxQi} · 护身飞剑增至 {nextRealm.orbitSwords} 把 · {nextRealm.auraLabel}
          </p>
        </div>

        {/* Visual Evolution Before/After Preview when advancing visual tier! */}
        {willEvolveArt && (
          <div className="flex items-center justify-center gap-4 bg-gradient-to-r from-slate-900 via-amber-950/35 to-slate-900 border border-amber-300/45 rounded-2xl p-4">
            <div className="text-center">
              <img
                src={curRealm.heroPortrait}
                alt={curRealm.stageTitle}
                className="w-28 h-36 object-cover object-top rounded-xl border border-slate-600 opacity-75"
              />
              <div className="text-xs text-slate-400 mt-1">{curRealm.stageTitle}</div>
            </div>
            <div className="flex flex-col items-center text-amber-300">
              <ArrowRight className="w-7 h-7" />
              <span className="text-[11px] font-bold">造型蜕变</span>
            </div>
            <div className="text-center">
              <img
                src={nextRealm.heroPortrait}
                alt={nextRealm.stageTitle}
                className="w-32 h-40 object-cover object-top rounded-xl border-2 border-amber-300 shadow-lg shadow-amber-400/30"
              />
              <div className="text-xs text-amber-300 font-bold mt-1">★ {nextRealm.stageTitle} ★</div>
            </div>
          </div>
        )}

        <div className="space-y-2.5">
          <div className="text-center text-sm font-xianxia font-bold text-amber-100">
            择选一项【逆天改命】永久被动词条：
          </div>
          <div className="grid grid-cols-1 md:grid-cols-3 gap-3">
            {traits.map((tr) => (
              <button
                key={tr.id}
                type="button"
                onClick={() => {
                  xianxiaAudio.playBreakthrough();
                  onSelectTrait?.(tr.id);
                }}
                className="p-4 rounded-xl border-2 border-amber-300/60 bg-gradient-to-b from-slate-900 to-slate-950 hover:border-amber-200 hover:bg-amber-950/35 text-left transition shadow-lg cursor-pointer"
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="font-xianxia font-black text-base text-amber-200">
                    {tr.name}
                  </span>
                  <span className="px-1.5 py-0.5 rounded bg-amber-400/25 text-[10px] text-amber-200 font-bold">
                    {tr.rarity === 'mythic' ? '红品逆天' : '紫品改命'}
                  </span>
                </div>
                <p className="text-xs text-slate-200 mt-2 leading-relaxed">{tr.description}</p>
              </button>
            ))}
          </div>
          {traits.length === 0 && (
            <button
              type="button"
              onClick={() => {
                xianxiaAudio.playBreakthrough();
                onSelectTrait?.('');
              }}
              className="w-full py-3 rounded-xl bg-amber-400 text-slate-950 font-black font-xianxia cursor-pointer"
            >
              圆满晋升【{nextRealm.name}】
            </button>
          )}
        </div>
      </div>
    </div>
  );
}
