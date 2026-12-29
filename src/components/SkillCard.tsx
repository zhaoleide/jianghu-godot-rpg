import { getCardDef } from '../data/cards';
import type { CardInstance, CardStyle } from '../types/game';

interface SkillCardProps {
  card: CardInstance;
  effectiveCost?: number;
  disabled?: boolean;
  onClick?: () => void;
  compact?: boolean;
  priceTag?: number;
}

const STYLE_META: Record<CardStyle, { label: string; border: string; badge: string }> = {
  base: {
    label: '基础',
    border: 'border-slate-400/70',
    badge: 'bg-slate-600 text-slate-100',
  },
  sword: {
    label: '御剑',
    border: 'border-cyan-400/85',
    badge: 'bg-cyan-500/90 text-slate-950',
  },
  thunder: {
    label: '雷劫',
    border: 'border-purple-400/85',
    badge: 'bg-purple-400 text-slate-950',
  },
  flame: {
    label: '丹火',
    border: 'border-rose-400/85',
    badge: 'bg-rose-500 text-white',
  },
};

export function SkillCard({
  card,
  effectiveCost,
  disabled = false,
  onClick,
  compact = false,
  priceTag,
}: SkillCardProps) {
  const def = getCardDef(card.cardId);
  const cost = effectiveCost !== undefined ? effectiveCost : def.cost;
  const meta = STYLE_META[def.style];
  const isMythic = def.rarity === 'mythic' || def.isUltimate;

  return (
    <button
      type="button"
      disabled={disabled}
      onClick={onClick}
      className={`xianxia-card-hover relative flex flex-col text-left rounded-xl overflow-hidden border-2 bg-slate-950 shadow-xl select-none cursor-pointer disabled:opacity-45 disabled:cursor-not-allowed ${
        isMythic ? 'border-amber-300 ring-1 ring-amber-400/60' : meta.border
      } ${compact ? 'w-36 sm:w-40' : 'w-36 sm:w-44'}`}
    >
      {/* Card Art Banner */}
      <div className={`relative w-full ${compact ? 'h-24' : 'h-28 sm:h-32'} overflow-hidden bg-slate-900`}>
        <img
          src={def.art}
          alt={def.name}
          className="w-full h-full object-cover"
          loading="lazy"
        />
        <div
          className="absolute inset-0 pointer-events-none"
          style={{
            background:
              'linear-gradient(to top, rgba(2,6,23,0.95) 0%, rgba(2,6,23,0.2) 55%, transparent 100%)',
          }}
        />
        {isMythic && (
          <div
            className="anim-sheen absolute inset-y-0 w-1/3 pointer-events-none"
            style={{
              background:
                'linear-gradient(90deg, transparent, rgba(254,240,138,0.55), transparent)',
            }}
          />
        )}

        {/* Cost Gem */}
        <div className="absolute top-1.5 left-1.5 w-7 h-7 rounded-full bg-gradient-to-br from-amber-200 via-amber-400 to-amber-600 text-slate-950 font-black text-sm flex items-center justify-center shadow-lg border border-amber-100">
          {cost}
        </div>

        {/* Style Badge */}
        <span
          className={`absolute top-1.5 right-1.5 px-1.5 py-0.5 rounded text-[10px] font-bold tracking-wide shadow ${
            isMythic ? 'bg-gradient-to-r from-amber-300 to-yellow-200 text-slate-950' : meta.badge
          }`}
        >
          {def.isUltimate ? '★绝技' : meta.label}
        </span>

        {/* Card Name */}
        <div className="absolute bottom-1 inset-x-2 flex items-baseline justify-between">
          <span className="font-xianxia font-bold text-sm text-amber-50 drop-shadow truncate">
            {def.name}
            {card.upgraded && <span className="text-amber-300 ml-0.5">+1</span>}
          </span>
        </div>
      </div>

      {/* Card Body */}
      <div className="p-2 flex-1 flex flex-col justify-between bg-gradient-to-b from-slate-950 to-slate-900">
        <p className="text-[11px] leading-snug text-slate-200/90">
          {card.upgraded ? def.upgradedDescription : def.description}
        </p>
        {priceTag !== undefined && (
          <div className="mt-2 pt-1 border-t border-amber-400/20 text-xs font-bold text-amber-300 flex items-center justify-between">
            <span>灵石</span>
            <span>{priceTag}</span>
          </div>
        )}
      </div>
    </button>
  );
}
