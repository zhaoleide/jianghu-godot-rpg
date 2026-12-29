import { useState } from 'react';
import { BookOpen, ShoppingBag, Trash2, ArrowUpCircle, X } from 'lucide-react';
import { CARDS } from '../data/cards';
import { ITEMS } from '../data/cultivation';
import { getShopPrice } from '../engine/cultivationEngine';
import { xianxiaAudio } from '../audio/xianxiaAudio';
import type { PlayerState } from '../types/game';
import { SkillCard } from './SkillCard';

interface LibraryShopModalProps {
  mode: 'library' | 'market';
  player: PlayerState;
  onBuyCard: (cardId: string) => void;
  onUpgradeCard: (uid: string) => void;
  onRemoveCard: (uid: string) => void;
  onBuyItem: (itemId: string) => void;
  onClose: () => void;
}

export function LibraryShopModal({
  mode,
  player,
  onBuyCard,
  onUpgradeCard,
  onRemoveCard,
  onBuyItem,
  onClose,
}: LibraryShopModalProps) {
  const [tab, setTab] = useState<'buy' | 'upgrade' | 'forget'>('buy');
  const [notice, setNotice] = useState<string>('');

  const libraryCards = Object.values(CARDS).filter((c) => c.style !== 'base');
  const upgradePrice = getShopPrice(player, 60);
  const forgetPrice = getShopPrice(player, 40);

  const runAction = (fn: () => void, successMsg: string) => {
    try {
      fn();
      xianxiaAudio.playUiClick();
      setNotice(successMsg);
    } catch (err) {
      setNotice(err instanceof Error ? err.message : '操作失败');
    }
  };

  return (
    <div className="fixed inset-0 z-50 bg-slate-950/80 backdrop-blur-md flex items-center justify-center p-3 sm:p-5">
      <div className="bg-slate-950 border-2 border-amber-400/65 rounded-2xl max-w-5xl w-full max-h-[88vh] flex flex-col overflow-hidden shadow-2xl">
        {/* Header */}
        <div className="px-5 py-3.5 border-b border-amber-300/25 flex flex-wrap items-center justify-between gap-2 bg-slate-900/90">
          <div className="flex items-center gap-2.5">
            {mode === 'library' ? (
              <BookOpen className="w-5 h-5 text-cyan-300" />
            ) : (
              <ShoppingBag className="w-5 h-5 text-amber-300" />
            )}
            <h2 className="text-xl font-black font-xianxia text-amber-100">
              {mode === 'library' ? '宗门 · 藏经剑阁' : '青莲仙镇 · 红尘坊市'}
            </h2>
            <span className="px-2.5 py-0.5 rounded-full bg-amber-400/20 border border-amber-300/50 text-xs font-bold text-amber-200">
              灵石：{player.spiritStones}
            </span>
          </div>

          <div className="flex items-center gap-2">
            {mode === 'library' && (
              <div className="flex rounded-lg bg-slate-800 p-0.5 text-xs">
                <button
                  type="button"
                  onClick={() => setTab('buy')}
                  className={`px-3 py-1 rounded-md cursor-pointer ${
                    tab === 'buy' ? 'bg-amber-400 text-slate-950 font-bold' : 'text-slate-300'
                  }`}
                >
                  参悟新诀
                </button>
                <button
                  type="button"
                  onClick={() => setTab('upgrade')}
                  className={`px-3 py-1 rounded-md cursor-pointer ${
                    tab === 'upgrade' ? 'bg-amber-400 text-slate-950 font-bold' : 'text-slate-300'
                  }`}
                >
                  功法升阶({upgradePrice})
                </button>
                <button
                  type="button"
                  onClick={() => setTab('forget')}
                  className={`px-3 py-1 rounded-md cursor-pointer ${
                    tab === 'forget' ? 'bg-amber-400 text-slate-950 font-bold' : 'text-slate-300'
                  }`}
                >
                  遗忘精简({forgetPrice})
                </button>
              </div>
            )}
            <button
              type="button"
              onClick={onClose}
              className="p-1.5 rounded-lg bg-slate-800 hover:bg-slate-700 text-slate-300 cursor-pointer"
            >
              <X className="w-4 h-4" />
            </button>
          </div>
        </div>

        {notice && (
          <div className="px-5 py-2 bg-amber-500/15 border-b border-amber-400/30 text-xs text-amber-200">
            {notice}
          </div>
        )}

        {/* Body */}
        <div className="p-4 sm:p-5 overflow-y-auto flex-1">
          {mode === 'market' ? (
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3">
              {ITEMS.map((item) => {
                const price = getShopPrice(player, item.price);
                const owned = player.items[item.id] ?? 0;
                return (
                  <div
                    key={item.id}
                    className="p-4 rounded-xl border border-amber-300/35 bg-slate-900/80 flex flex-col justify-between gap-3"
                  >
                    <div>
                      <div className="flex items-center justify-between">
                        <span className="font-xianxia font-bold text-base text-amber-100">
                          {item.name}
                        </span>
                        <span
                          className={`px-2 py-0.5 rounded text-[10px] font-bold ${
                            item.kind === 'pill'
                              ? 'bg-emerald-500/25 text-emerald-200 border border-emerald-400/40'
                              : 'bg-rose-500/25 text-rose-200 border border-rose-400/40'
                          }`}
                        >
                          {item.kind === 'pill' ? '战斗丹药' : '红颜赠礼'}
                        </span>
                      </div>
                      <p className="text-xs text-slate-300 mt-2 leading-relaxed">
                        {item.description}
                      </p>
                    </div>
                    <div className="flex items-center justify-between pt-2 border-t border-slate-700/70">
                      <span className="text-xs text-slate-400">已拥有：{owned}</span>
                      <button
                        type="button"
                        disabled={player.spiritStones < price}
                        onClick={() =>
                          runAction(() => onBuyItem(item.id), `购入【${item.name}】！`)
                        }
                        className="px-3.5 py-1.5 rounded-lg bg-amber-400 hover:bg-amber-300 text-slate-950 font-bold text-xs cursor-pointer disabled:opacity-40"
                      >
                        {price} 灵石购买
                      </button>
                    </div>
                  </div>
                );
              })}
            </div>
          ) : tab === 'buy' ? (
            <div className="flex flex-wrap justify-center gap-3">
              {libraryCards.map((c) => {
                const price = getShopPrice(player, c.price);
                return (
                  <SkillCard
                    key={c.id}
                    card={{ uid: c.id, cardId: c.id, upgraded: false }}
                    priceTag={price}
                    compact
                    disabled={player.spiritStones < price}
                    onClick={() =>
                      runAction(() => onBuyCard(c.id), `已收录功法【${c.name}】入卡组！`)
                    }
                  />
                );
              })}
            </div>
          ) : (
            <div className="space-y-3">
              <div className="text-xs text-slate-300 flex items-center gap-2">
                {tab === 'upgrade' ? (
                  <>
                    <ArrowUpCircle className="w-4 h-4 text-amber-300" />
                    点击任意未升阶卡牌消耗 {upgradePrice} 灵石参悟为【+1】圆满态：
                  </>
                ) : (
                  <>
                    <Trash2 className="w-4 h-4 text-rose-400" />
                    点击任意卡牌消耗 {forgetPrice} 灵石遗忘精简（当前 {player.deck.length} 张，最少保留 8 张）：
                  </>
                )}
              </div>
              <div className="flex flex-wrap justify-center gap-3">
                {player.deck.map((ci) => {
                  const def = CARDS[ci.cardId];
                  const disabled =
                    tab === 'upgrade'
                      ? ci.upgraded || player.spiritStones < upgradePrice
                      : player.deck.length <= 8 || player.spiritStones < forgetPrice;
                  return (
                    <SkillCard
                      key={ci.uid}
                      card={ci}
                      compact
                      disabled={disabled}
                      onClick={() =>
                        tab === 'upgrade'
                          ? runAction(
                              () => onUpgradeCard(ci.uid),
                              `【${def.name}】已参悟升级为 +1！`
                            )
                          : runAction(
                              () => onRemoveCard(ci.uid),
                              `已遗忘【${def.name}】，卡组更精纯！`
                            )
                      }
                    />
                  );
                })}
              </div>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
