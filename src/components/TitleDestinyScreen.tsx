import { useState } from 'react';
import { Sparkles, RefreshCw, Play, RotateCcw } from 'lucide-react';
import { DESTINIES, REALMS } from '../data/cultivation';
import { xianxiaAudio } from '../audio/xianxiaAudio';
import type { PlayerState } from '../types/game';

interface TitleDestinyScreenProps {
  existingSave: PlayerState | null;
  onContinue: () => void;
  onStartNew: (name: string, destinyIds: string[]) => void;
}

export function TitleDestinyScreen({
  existingSave,
  onContinue,
  onStartNew,
}: TitleDestinyScreenProps) {
  const [name, setName] = useState('云昭');
  const [selected, setSelected] = useState<string[]>([
    'sword_heart',
    'fortune_stones',
    'beloved_charm',
  ]);

  const toggleDestiny = (id: string) => {
    xianxiaAudio.playUiClick();
    setSelected((prev) => {
      if (prev.includes(id)) return prev.filter((x) => x !== id);
      if (prev.length >= 3) return [...prev.slice(1), id];
      return [...prev, id];
    });
  };

  const rollRandom = () => {
    xianxiaAudio.playUiClick();
    const ids = [...DESTINIES.map((d) => d.id)].sort(() => Math.random() - 0.5);
    setSelected(ids.slice(0, 3));
  };

  const previewTiers = [REALMS[0], REALMS[2], REALMS[4]];

  return (
    <div className="relative min-h-screen w-full overflow-hidden flex items-center justify-center p-4 sm:p-6">
      {/* Full-bleed Sunlit Sect Gate Backdrop */}
      <img
        src="./assets/scenes/sect_gate.jpg"
        alt="青云仙宗"
        className="absolute inset-0 w-full h-full object-cover scale-105"
      />
      <div
        className="absolute inset-0"
        style={{
          background:
            'linear-gradient(135deg, rgba(6,13,26,0.78) 0%, rgba(12,20,38,0.62) 50%, rgba(16,12,28,0.82) 100%)',
        }}
      />

      <div className="relative z-10 max-w-6xl w-full grid grid-cols-1 lg:grid-cols-12 gap-5 items-center">
        {/* Left: Game Title + 3-Tier Visual Ascension Showcase */}
        <div className="lg:col-span-5 space-y-4 text-center lg:text-left">
          <div className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-amber-400/20 border border-amber-300/60 text-amber-200 text-xs font-semibold">
            <Sparkles className="w-3.5 h-3.5" /> 全女角高精立绘 · 7 阶境界蜕变 · 仙侠卡牌修仙
          </div>
          <h1 className="text-5xl sm:text-6xl font-black font-xianxia tracking-[0.16em] text-transparent bg-clip-text bg-gradient-to-b from-white via-amber-100 to-amber-400 drop-shadow-2xl">
            问道青云
          </h1>
          <p className="text-sm text-amber-100/85 leading-relaxed">
            择先天气运踏入仙途，结识寒梅剑仙苏清璃、青丘狐仙涂山灵儿、药王谷霓裳仙子，历经七大境界蜕变与逆天改命，登顶九霄决战血月魔后墨璃！
          </p>

          {/* 3-Tier Visual Evolution Preview */}
          <div className="bg-slate-950/65 backdrop-blur-md border border-amber-300/35 rounded-2xl p-3">
            <div className="text-xs text-amber-200/90 font-xianxia mb-2 flex items-center justify-between">
              <span>主角境界造型三阶蜕变预览</span>
              <span className="text-[11px] text-cyan-200">境界越高 · 威压越盛</span>
            </div>
            <div className="grid grid-cols-3 gap-2">
              {previewTiers.map((r, i) => (
                <div
                  key={r.id}
                  className="relative rounded-xl overflow-hidden border border-amber-300/45 aspect-[3/4] group"
                >
                  <img
                    src={r.heroPortrait}
                    alt={r.stageTitle}
                    className="w-full h-full object-cover object-top group-hover:scale-105 transition duration-500"
                  />
                  <div
                    className="absolute inset-x-0 bottom-0 pt-6 pb-1.5 px-1.5 text-center"
                    style={{
                      background:
                        'linear-gradient(to top, rgba(4,9,20,0.92), rgba(4,9,20,0.2) 70%, transparent)',
                    }}
                  >
                    <div className="text-[10px] text-amber-300 font-bold">
                      {i === 0 ? '初阶·炼气' : i === 1 ? '中阶·金丹' : '终阶·化神'}
                    </div>
                    <div className="text-xs font-xianxia font-bold text-white">{r.stageTitle}</div>
                  </div>
                </div>
              ))}
            </div>
          </div>

          {existingSave && (
            <button
              type="button"
              onClick={() => {
                xianxiaAudio.playUiClick();
                onContinue();
              }}
              className="w-full py-3 rounded-xl bg-gradient-to-r from-emerald-400 to-cyan-300 text-slate-950 font-black font-xianxia text-base tracking-wider shadow-xl hover:brightness-110 flex items-center justify-center gap-2 cursor-pointer"
            >
              <RotateCcw className="w-4 h-4" />
              续接仙缘（{existingSave.name} · {REALMS[existingSave.realmIndex]?.name} · 第{existingSave.year}年{existingSave.month}月）
            </button>
          )}
        </div>

        {/* Right: 《鬼谷八荒》 Innate Destiny Selector */}
        <div className="lg:col-span-7 bg-slate-950/75 backdrop-blur-xl border-2 border-amber-400/50 rounded-2xl p-5 shadow-2xl space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-3 pb-3 border-b border-amber-300/20">
            <div>
              <h2 className="text-xl font-bold font-xianxia text-amber-100">
                择定先天气运（选择 3 项）
              </h2>
              <p className="text-xs text-slate-300 mt-0.5">
                已选 {selected.length}/3 项 · 气运将永久影响初始功法、灵石、战斗机制与红颜初印象
              </p>
            </div>
            <div className="flex items-center gap-2">
              <label className="text-xs text-amber-200 flex items-center gap-1.5">
                道号：
                <input
                  value={name}
                  onChange={(e) => setName(e.target.value)}
                  maxLength={8}
                  className="w-24 px-2.5 py-1 rounded-lg bg-slate-900 border border-amber-300/45 text-amber-50 text-xs focus:outline-none focus:border-amber-300"
                />
              </label>
              <button
                type="button"
                onClick={rollRandom}
                className="px-2.5 py-1 rounded-lg bg-slate-800 hover:bg-slate-700 border border-amber-300/40 text-xs text-amber-200 flex items-center gap-1 cursor-pointer"
              >
                <RefreshCw className="w-3.5 h-3.5" /> 随机洗命
              </button>
            </div>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
            {DESTINIES.map((d) => {
              const isPicked = selected.includes(d.id);
              const badgeStyle =
                d.rarity === 'mythic'
                  ? 'bg-gradient-to-r from-amber-300 to-rose-400 text-slate-950'
                  : d.rarity === 'epic'
                    ? 'bg-purple-400 text-slate-950'
                    : 'bg-sky-400 text-slate-950';
              return (
                <button
                  key={d.id}
                  type="button"
                  onClick={() => toggleDestiny(d.id)}
                  className={`p-3 rounded-xl border-2 text-left transition cursor-pointer ${
                    isPicked
                      ? 'border-amber-300 bg-amber-500/15 shadow-lg ring-1 ring-amber-300/50'
                      : 'border-slate-700/80 bg-slate-900/70 hover:border-amber-300/50'
                  }`}
                >
                  <div className="flex items-center justify-between gap-2">
                    <span className="font-xianxia font-bold text-base text-amber-100">
                      {d.name}
                    </span>
                    <span className={`px-1.5 py-0.5 rounded text-[10px] font-bold ${badgeStyle}`}>
                      {d.tag}
                    </span>
                  </div>
                  <p className="text-xs text-slate-300 mt-1.5 leading-relaxed">{d.description}</p>
                </button>
              );
            })}
          </div>

          <button
            type="button"
            disabled={selected.length !== 3}
            onClick={() => {
              xianxiaAudio.playBreakthrough();
              onStartNew(name, selected);
            }}
            className="w-full py-3.5 rounded-xl bg-gradient-to-r from-amber-400 via-yellow-300 to-amber-500 text-slate-950 font-black font-xianxia text-lg tracking-[0.2em] shadow-2xl hover:brightness-110 disabled:opacity-40 flex items-center justify-center gap-2 cursor-pointer"
          >
            <Play className="w-5 h-5 fill-current" /> 踏 入 仙 途
          </button>
        </div>
      </div>
    </div>
  );
}
