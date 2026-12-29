import { useEffect, useRef } from 'react';
import { getRealmDef } from '../data/cultivation';
import { ENEMIES } from '../data/enemies';
import { xianxiaAudio } from '../audio/xianxiaAudio';
import type { CombatActionEvent } from '../types/game';

interface BattleCanvasProps {
  sceneBg: string;
  realmIndex: number;
  enemyId: string;
  eventBatch: { id: number; events: CombatActionEvent[] } | null;
}

const W = 1280;
const H = 720;
const HERO_HOME = { x: 305, y: 590 };
const ENEMY_HOME = { x: 965, y: 590 };

interface Afterimage {
  x: number;
  y: number;
  pose: 'idle' | 'slash' | 'enemy';
  alpha: number;
}
interface SlashArc {
  x: number;
  y: number;
  radius: number;
  angle: number;
  sweep: number;
  color1: string;
  color2: string;
  thickness: number;
  life: number;
}
interface SwordProj {
  x: number;
  y: number;
  sx: number;
  sy: number;
  tx: number;
  ty: number;
  angle: number;
  delay: number;
  charge: number;
  flying: boolean;
  progress: number;
  trail: { x: number; y: number }[];
  scale: number;
  ult: boolean;
}
interface Bolt {
  pts: { x: number; y: number }[];
  life: number;
  color: string;
}
interface Ring {
  x: number;
  y: number;
  r: number;
  maxR: number;
  life: number;
  color: string;
}
interface Bagua {
  x: number;
  y: number;
  r: number;
  targetR: number;
  rot: number;
  life: number;
  color: string;
}
interface Spark {
  x: number;
  y: number;
  vx: number;
  vy: number;
  life: number;
  decay: number;
  size: number;
  color: string;
  streak: boolean;
}
interface Popup {
  x: number;
  y: number;
  vy: number;
  text: string;
  crit: boolean;
  color: string;
  life: number;
}

export function BattleCanvas({ sceneBg, realmIndex, enemyId, eventBatch }: BattleCanvasProps) {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const realm = getRealmDef(realmIndex);
  const enemy = ENEMIES[enemyId];

  const imgsRef = useRef<Record<string, HTMLImageElement>>({});
  const stateRef = useRef({
    hitstop: 0,
    shake: 0,
    skyDim: 0,
    hero: { x: HERO_HOME.x, y: HERO_HOME.y, pose: 'idle' as 'idle' | 'slash', flash: 0, shieldTimer: 0, rot: 0 },
    enemy: { x: ENEMY_HOME.x, y: ENEMY_HOME.y, flash: 0, knockX: 0 },
    afterimages: [] as Afterimage[],
    slashes: [] as SlashArc[],
    projectiles: [] as SwordProj[],
    bolts: [] as Bolt[],
    rings: [] as Ring[],
    baguas: [] as Bagua[],
    sparks: [] as Spark[],
    popups: [] as Popup[],
    petals: Array.from({ length: 30 }, () => ({
      x: Math.random() * W,
      y: Math.random() * H,
      vx: -0.65 - Math.random() * 1.0,
      vy: 0.45 + Math.random() * 0.85,
      size: 4.5 + Math.random() * 6.5,
      rot: Math.random() * 6.28,
      vrot: (Math.random() - 0.5) * 0.05,
      phase: Math.random() * 6.28,
    })),
    cutin: { active: false, t: 0, dur: 0.9, title: '万 剑 归 宗', sub: '绝 技 发 动' },
    timers: [] as number[],
  });

  // Load images whenever realm/scene/enemy changes
  useEffect(() => {
    const sources: Record<string, string> = {
      bg: sceneBg,
      heroIdle: realm.heroFighterIdle,
      heroSlash: realm.heroFighterSlash,
      enemy: enemy.fighterArt,
      flyingSword: './assets/fighters/flying_sword.png',
      cutin: './assets/portraits/hero_cutin.jpg',
    };
    for (const [key, src] of Object.entries(sources)) {
      const im = new Image();
      im.onload = () => {
        imgsRef.current[key] = im;
      };
      im.src = src;
    }
  }, [sceneBg, realm.heroFighterIdle, realm.heroFighterSlash, enemy.fighterArt]);

  // Play CombatActionEvents whenever a new card/turn batch arrives
  useEffect(() => {
    if (!eventBatch || eventBatch.events.length === 0) return;
    const st = stateRef.current;
    const schedule = (fn: () => void, ms: number) => {
      const id = window.setTimeout(fn, ms);
      st.timers.push(id);
    };

    const spawnSparks = (x: number, y: number, count: number, c1: string, c2: string, spd = 11) => {
      for (let i = 0; i < count; i++) {
        const ang = Math.random() * Math.PI * 2;
        const v = (0.35 + Math.random() * 0.95) * spd;
        st.sparks.push({
          x,
          y,
          vx: Math.cos(ang) * v,
          vy: Math.sin(ang) * v - 1.5,
          life: 1,
          decay: 0.025 + Math.random() * 0.03,
          size: 3 + Math.random() * 6,
          color: Math.random() < 0.5 ? c1 : c2,
          streak: Math.random() < 0.65,
        });
      }
    };

    const spawnLightning = (x1: number, y1: number, x2: number, y2: number, color: string) => {
      const pts = [{ x: x1, y: y1 }];
      for (let i = 1; i < 7; i++) {
        const t = i / 7;
        pts.push({
          x: x1 + (x2 - x1) * t + (Math.random() - 0.5) * 72,
          y: y1 + (y2 - y1) * t + (Math.random() - 0.5) * 28,
        });
      }
      pts.push({ x: x2, y: y2 });
      st.bolts.push({ pts, life: 1, color });
    };

    const spawnPopup = (x: number, y: number, text: string, crit: boolean, color: string) => {
      st.popups.push({
        x: x + (Math.random() - 0.5) * 55,
        y: y + (Math.random() - 0.5) * 32,
        vy: crit ? -2.6 : -2.0,
        text,
        crit,
        color,
        life: 1,
      });
    };

    let delayMs = 0;
    const hasCutin = eventBatch.events.some((e) => e.type === 'ultimate_cutin');
    const hasDash = eventBatch.events.some((e) => e.type === 'hero_slash');

    if (hasCutin) {
      const cEv = eventBatch.events.find((e) => e.type === 'ultimate_cutin')!;
      st.skyDim = 0.68;
      st.cutin = {
        active: true,
        t: 0,
        dur: 0.9,
        title: (cEv.label ?? '万剑归宗').split('').join(' '),
        sub: `${realm.name} · ${realm.stageTitle}`,
      };
      xianxiaAudio.playSlash(0.76, true);
      delayMs = 820;
    }

    if (hasDash) {
      const dashDelay = delayMs;
      const targetX = ENEMY_HOME.x - 215;
      for (let step = 1; step <= 5; step++) {
        schedule(() => {
          st.afterimages.push({
            x: st.hero.x,
            y: st.hero.y,
            pose: step > 2 ? 'slash' : 'idle',
            alpha: 0.58,
          });
          const p = step / 5;
          st.hero.x = HERO_HOME.x + (targetX - HERO_HOME.x) * (1 - Math.pow(1 - p, 2));
          if (step >= 3) st.hero.pose = 'slash';
        }, dashDelay + step * 26);
      }
      delayMs += 155;
    }

    let hitCounter = 0;
    for (const ev of eventBatch.events) {
      if (ev.type === 'ultimate_cutin') continue;
      const myDelay = delayMs;

      if (ev.type === 'hero_slash') {
        const idx = hitCounter++;
        schedule(() => {
          st.hero.pose = 'slash';
          st.hero.rot = idx % 2 === 0 ? 0.08 : -0.09;
          const isHeavy = Boolean(ev.heavy || ev.crit);
          xianxiaAudio.playSlash(1.1 + idx * 0.14, isHeavy);
          const col1 = realm.visualTier === 3 ? '#fbbf24' : '#38bdf8';
          const col2 = ev.crit ? '#fef08a' : '#ffffff';
          st.slashes.push({
            x: ENEMY_HOME.x - 32,
            y: ENEMY_HOME.y - 220,
            radius: isHeavy ? 220 : 180,
            angle: idx % 2 === 0 ? -1.05 : 0.65,
            sweep: idx % 2 === 0 ? 2.25 : -2.25,
            color1: col1,
            color2: col2,
            thickness: isHeavy ? 52 : 40,
            life: 1,
          });
          st.enemy.flash = 1;
          st.enemy.knockX = isHeavy ? 42 : 24;
          st.shake = Math.max(st.shake, isHeavy ? 18 : 11);
          st.hitstop = Math.max(st.hitstop, isHeavy ? 0.055 : 0.035);
          spawnSparks(ENEMY_HOME.x - 10, ENEMY_HOME.y - 215, isHeavy ? 28 : 16, col1, '#fef08a', isHeavy ? 14 : 10);
          st.rings.push({
            x: ENEMY_HOME.x - 10,
            y: ENEMY_HOME.y - 215,
            r: 20,
            maxR: isHeavy ? 220 : 145,
            life: 1,
            color: ev.crit ? '#fde047' : col1,
          });
          if (ev.damage) {
            spawnPopup(
              ENEMY_HOME.x - 15,
              ENEMY_HOME.y - 315,
              ev.crit ? `暴击 ${ev.damage}!` : `${ev.damage}`,
              Boolean(ev.crit),
              ev.crit ? '#fde047' : '#e0f2fe'
            );
          }
        }, myDelay);
        delayMs += 150;
      } else if (ev.type === 'flying_swords' || ev.type === 'passive_sword') {
        const count = ev.swordCount ?? (ev.type === 'passive_sword' ? 2 : 5);
        schedule(() => {
          st.hero.pose = 'slash';
          st.baguas.push({
            x: hasCutin ? ENEMY_HOME.x - 15 : HERO_HOME.x + 25,
            y: hasCutin ? 115 : HERO_HOME.y - 225,
            r: 20,
            targetR: hasCutin ? 210 : 155,
            rot: 0,
            life: 1.15,
            color: realm.visualTier === 3 || hasCutin ? '#fde047' : '#38bdf8',
          });
          for (let k = 0; k < count; k++) {
            const sx = hasCutin
              ? ENEMY_HOME.x - 180 + Math.random() * 340
              : HERO_HOME.x + 25 + Math.cos(-1.4 + (k / Math.max(1, count - 1)) * 2.4) * 130;
            const sy = hasCutin
              ? 45 + Math.random() * 85
              : HERO_HOME.y - 230 + Math.sin(-1.4 + (k / Math.max(1, count - 1)) * 2.4) * 130;
            const tx = ENEMY_HOME.x - 15 + (Math.random() - 0.5) * 65;
            const ty = ENEMY_HOME.y - 215 + (Math.random() - 0.5) * 125;
            st.projectiles.push({
              x: sx,
              y: sy,
              sx,
              sy,
              tx,
              ty,
              angle: Math.atan2(ty - sy, tx - sx),
              delay: k * 0.05,
              charge: hasCutin ? 0.05 : 0.14,
              flying: false,
              progress: 0,
              trail: [],
              scale: hasCutin ? 0.48 : 0.54,
              ult: hasCutin,
            });
          }
        }, myDelay);

        schedule(() => {
          xianxiaAudio.playSlash(1.25, Boolean(ev.heavy || ev.crit));
          st.enemy.flash = 1;
          st.enemy.knockX = ev.heavy ? 36 : 20;
          st.shake = Math.max(st.shake, ev.heavy ? 16 : 10);
          spawnSparks(ENEMY_HOME.x - 10, ENEMY_HOME.y - 210, 22, '#38bdf8', '#fde047', 12);
          if (ev.damage) {
            spawnPopup(
              ENEMY_HOME.x - 10,
              ENEMY_HOME.y - 310,
              ev.crit ? `暴击 ${ev.damage}!` : `${ev.damage}`,
              Boolean(ev.crit),
              ev.crit ? '#fde047' : '#a5f3fc'
            );
          }
        }, myDelay + 240);
        delayMs += 170;
      } else if (ev.type === 'thunder_strike') {
        schedule(() => {
          st.hero.pose = 'slash';
          xianxiaAudio.playThunder();
          spawnLightning(ENEMY_HOME.x - 45, 35, ENEMY_HOME.x - 10, ENEMY_HOME.y - 165, '#c084fc');
          spawnLightning(ENEMY_HOME.x + 35, 35, ENEMY_HOME.x - 5, ENEMY_HOME.y - 175, '#fde047');
          st.enemy.flash = 1;
          st.enemy.knockX = 32;
          st.shake = Math.max(st.shake, 18);
          st.hitstop = Math.max(st.hitstop, 0.045);
          spawnSparks(ENEMY_HOME.x - 10, ENEMY_HOME.y - 210, 26, '#c084fc', '#fde047', 14);
          st.rings.push({ x: ENEMY_HOME.x - 10, y: ENEMY_HOME.y - 190, r: 22, maxR: 210, life: 1, color: '#c084fc' });
          if (ev.damage) {
            spawnPopup(
              ENEMY_HOME.x - 15,
              ENEMY_HOME.y - 315,
              ev.crit ? `雷劫暴击 ${ev.damage}!` : `${ev.damage}`,
              Boolean(ev.crit || ev.heavy),
              '#e9d5ff'
            );
          }
        }, myDelay);
        delayMs += 190;
      } else if (ev.type === 'flame_burst' || ev.type === 'enemy_burn') {
        schedule(() => {
          if (ev.type === 'flame_burst') st.hero.pose = 'slash';
          xianxiaAudio.playSlash(0.85, Boolean(ev.heavy));
          st.enemy.flash = 0.85;
          st.enemy.knockX = 18;
          st.shake = Math.max(st.shake, 12);
          spawnSparks(ENEMY_HOME.x - 10, ENEMY_HOME.y - 190, 28, '#fb7185', '#fbbf24', 13);
          st.rings.push({ x: ENEMY_HOME.x - 10, y: ENEMY_HOME.y - 190, r: 24, maxR: 190, life: 1, color: '#fb7185' });
          if (ev.damage && ev.damage > 0) {
            spawnPopup(
              ENEMY_HOME.x - 15,
              ENEMY_HOME.y - 300,
              ev.type === 'enemy_burn' ? `灼烧 ${ev.damage}` : `${ev.damage}`,
              Boolean(ev.crit),
              '#fda4af'
            );
          } else if (ev.label) {
            spawnPopup(ENEMY_HOME.x - 15, ENEMY_HOME.y - 300, ev.label, false, '#fda4af');
          }
        }, myDelay);
        delayMs += 160;
      } else if (ev.type === 'hero_shield') {
        schedule(() => {
          xianxiaAudio.playShield();
          st.hero.shieldTimer = 0.7;
          spawnSparks(HERO_HOME.x + 15, HERO_HOME.y - 210, 14, '#fde047', '#38bdf8', 7);
          if (ev.label) spawnPopup(HERO_HOME.x + 15, HERO_HOME.y - 310, ev.label, false, '#fde047');
        }, myDelay);
        delayMs += 110;
      } else if (ev.type === 'hero_heal') {
        schedule(() => {
          xianxiaAudio.playHeal();
          spawnSparks(HERO_HOME.x + 10, HERO_HOME.y - 210, 18, '#34d399', '#fef08a', 7);
          if (ev.label) spawnPopup(HERO_HOME.x + 10, HERO_HOME.y - 320, ev.label, false, '#6ee7b7');
        }, myDelay);
        delayMs += 110;
      } else if (ev.type === 'enemy_attack') {
        schedule(() => {
          const tx = HERO_HOME.x + 225;
          for (let step = 1; step <= 5; step++) {
            schedule(() => {
              st.afterimages.push({ x: st.enemy.x, y: st.enemy.y, pose: 'enemy', alpha: 0.45 });
              st.enemy.x = ENEMY_HOME.x + (tx - ENEMY_HOME.x) * (step / 5);
            }, step * 24);
          }
          schedule(() => {
            xianxiaAudio.playSlash(0.68, Boolean(ev.heavy));
            st.slashes.push({
              x: HERO_HOME.x + 25,
              y: HERO_HOME.y - 210,
              radius: ev.heavy ? 225 : 185,
              angle: 2.55,
              sweep: -2.4,
              color1: enemy.accentColor,
              color2: '#fef08a',
              thickness: ev.heavy ? 54 : 38,
              life: 1,
            });
            st.hero.flash = 0.85;
            st.hero.shieldTimer = 0.45;
            st.hero.x = HERO_HOME.x - 26;
            st.shake = Math.max(st.shake, ev.heavy ? 18 : 11);
            spawnSparks(HERO_HOME.x + 20, HERO_HOME.y - 210, 22, enemy.accentColor, '#fde047', 11);
            if (ev.label) spawnPopup(HERO_HOME.x + 10, HERO_HOME.y - 315, ev.label, Boolean(ev.heavy), '#fda4af');
          }, 150);
          schedule(() => {
            st.hero.x = HERO_HOME.x;
            st.enemy.x = ENEMY_HOME.x;
          }, 420);
        }, myDelay);
        delayMs += 460;
      } else if (ev.type === 'thorns_reflect') {
        schedule(() => {
          st.enemy.flash = 0.7;
          spawnSparks(ENEMY_HOME.x - 10, ENEMY_HOME.y - 200, 14, '#fde047', '#34d399', 9);
          if (ev.label) spawnPopup(ENEMY_HOME.x - 10, ENEMY_HOME.y - 290, ev.label, false, '#fde047');
        }, myDelay);
      }
    }

    // Return hero cleanly to stance
    schedule(() => {
      st.hero.x = HERO_HOME.x;
      st.hero.y = HERO_HOME.y;
      st.hero.pose = 'idle';
      st.hero.rot = 0;
      st.enemy.x = ENEMY_HOME.x;
      st.skyDim = 0;
    }, Math.max(460, delayMs + 220));
  }, [eventBatch, enemy.accentColor, realm.name, realm.stageTitle, realm.visualTier]);

  // 60 FPS Canvas render loop
  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    let rafId = 0;
    let lastTs = performance.now();

    const drawBagua = (cx: number, cy: number, r: number, rot: number, alpha: number, color: string) => {
      ctx.save();
      ctx.translate(cx, cy);
      ctx.rotate(rot);
      ctx.globalAlpha = alpha;
      ctx.globalCompositeOperation = 'lighter';
      ctx.strokeStyle = color;
      ctx.lineWidth = 3;
      ctx.beginPath();
      ctx.arc(0, 0, r, 0, Math.PI * 2);
      ctx.stroke();
      ctx.lineWidth = 1.8;
      ctx.beginPath();
      ctx.arc(0, 0, r * 0.78, 0, Math.PI * 2);
      ctx.stroke();
      ctx.beginPath();
      ctx.arc(0, 0, r * 0.36, 0, Math.PI * 2);
      ctx.stroke();
      for (let i = 0; i < 8; i++) {
        ctx.save();
        ctx.rotate((i * Math.PI) / 4);
        ctx.lineWidth = 2.6;
        for (let b = 0; b < 3; b++) {
          const y = -r * (0.83 + b * 0.045);
          if ((i + b) % 2 === 0) {
            ctx.beginPath();
            ctx.moveTo(-14, y);
            ctx.lineTo(14, y);
            ctx.stroke();
          } else {
            ctx.beginPath();
            ctx.moveTo(-14, y);
            ctx.lineTo(-3, y);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(3, y);
            ctx.lineTo(14, y);
            ctx.stroke();
          }
        }
        ctx.restore();
      }
      ctx.restore();
    };

    const drawTaperedCrescent = (
      rBase: number,
      a0: number,
      sw: number,
      maxW: number,
      fillStyle: string,
      blurPx: number,
      alpha: number
    ) => {
      const segs = 26;
      ctx.save();
      ctx.globalAlpha = alpha;
      if (blurPx > 0) {
        ctx.shadowColor = fillStyle;
        ctx.shadowBlur = blurPx;
      }
      ctx.fillStyle = fillStyle;
      ctx.beginPath();
      for (let k = 0; k <= segs; k++) {
        const u = k / segs;
        const a = a0 + sw * u;
        const taper = Math.pow(Math.sin(u * Math.PI), 0.72) * (0.45 + 0.55 * u);
        const rOut = rBase + maxW * 0.55 * taper;
        const px = Math.cos(a) * rOut;
        const py = Math.sin(a) * rOut;
        if (k === 0) ctx.moveTo(px, py);
        else ctx.lineTo(px, py);
      }
      for (let k = segs; k >= 0; k--) {
        const u = k / segs;
        const a = a0 + sw * u;
        const taper = Math.pow(Math.sin(u * Math.PI), 0.72) * (0.45 + 0.55 * u);
        const rIn = rBase - maxW * 0.45 * taper;
        ctx.lineTo(Math.cos(a) * rIn, Math.sin(a) * rIn);
      }
      ctx.closePath();
      ctx.fill();
      ctx.restore();
    };

    const drawFighter = (
      img: HTMLImageElement | undefined,
      x: number,
      y: number,
      targetH: number,
      flash = 0,
      rot = 0,
      alpha = 1,
      ghost = false
    ) => {
      if (!img) return;
      const sc = targetH / img.height;
      const dw = img.width * sc;
      const dh = img.height * sc;
      ctx.save();
      ctx.translate(x, y);
      ctx.rotate(rot);
      ctx.globalAlpha = alpha;
      if (ghost) {
        ctx.filter = 'brightness(1.4) saturate(1.8)';
        ctx.drawImage(img, -dw * 0.5, -dh, dw, dh);
        ctx.filter = 'none';
      } else {
        ctx.drawImage(img, -dw * 0.5, -dh, dw, dh);
        if (flash > 0.02) {
          ctx.globalCompositeOperation = 'lighter';
          ctx.globalAlpha = flash * 0.92;
          ctx.filter = 'brightness(3.8) contrast(0.3)';
          ctx.drawImage(img, -dw * 0.5, -dh, dw, dh);
          ctx.filter = 'none';
        }
      }
      ctx.restore();
    };

    const drawShadow = (x: number, y: number, rx: number, ry: number, auraCol: string) => {
      ctx.save();
      const g = ctx.createRadialGradient(x, y, 4, x, y, rx);
      g.addColorStop(0, 'rgba(6,10,20,0.62)');
      g.addColorStop(0.65, 'rgba(6,10,20,0.22)');
      g.addColorStop(1, 'rgba(6,10,20,0)');
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.ellipse(x, y, rx, ry, 0, 0, Math.PI * 2);
      ctx.fill();
      ctx.globalCompositeOperation = 'lighter';
      const ag = ctx.createRadialGradient(x, y, 6, x, y, rx * 1.15);
      ag.addColorStop(0, auraCol);
      ag.addColorStop(1, 'rgba(0,0,0,0)');
      ctx.fillStyle = ag;
      ctx.beginPath();
      ctx.ellipse(x, y, rx * 1.15, ry * 1.15, 0, 0, Math.PI * 2);
      ctx.fill();
      ctx.restore();
    };

    const frame = (now: number) => {
      const rawDt = Math.min(0.05, (now - lastTs) * 0.001);
      lastTs = now;
      const t = now * 0.001;
      const st = stateRef.current;

      if (st.hitstop > 0) {
        st.hitstop = Math.max(0, st.hitstop - rawDt);
        rafId = requestAnimationFrame(frame);
        return;
      }
      const dt = rawDt;
      st.shake = Math.max(0, st.shake - dt * 55);
      st.hero.flash = Math.max(0, st.hero.flash - dt * 4.5);
      st.hero.shieldTimer = Math.max(0, st.hero.shieldTimer - dt);
      st.enemy.flash = Math.max(0, st.enemy.flash - dt * 5.2);
      st.enemy.knockX *= Math.pow(0.001, dt);

      const sx = (Math.random() - 0.5) * st.shake;
      const sy = (Math.random() - 0.5) * st.shake;

      ctx.save();
      ctx.translate(sx, sy);

      // 1. Arena Background
      const bg = imgsRef.current.bg;
      if (bg) {
        const bgSc = 1.03 + Math.sin(t * 0.45) * 0.012;
        const bw = W * bgSc;
        const bh = H * bgSc;
        ctx.drawImage(bg, (W - bw) * 0.5, (H - bh) * 0.5, bw, bh);
      } else {
        ctx.fillStyle = '#0f172a';
        ctx.fillRect(0, 0, W, H);
      }
      if (st.skyDim > 0.01) {
        ctx.fillStyle = `rgba(6, 10, 24, ${st.skyDim})`;
        ctx.fillRect(0, 0, W, H);
      }

      // 2. Tier-3 Goddess Permanent Rotating Golden Bagua Sun-Halo behind Hero!
      const heroBob = st.hero.pose === 'idle' ? Math.sin(t * 2.5) * 5.5 : 0;
      const enemyBob = Math.sin(t * 2.1 + 1.2) * 5.5;

      if (realm.visualTier === 3) {
        drawBagua(st.hero.x - 5, st.hero.y - 255 + heroBob, 148, t * 0.55, 0.58, '#fde047');
      } else if (realm.visualTier === 2) {
        drawBagua(st.hero.x - 5, st.hero.y - 240 + heroBob, 108, t * 0.45, 0.28, '#38bdf8');
      }

      // Active spell Bagua arrays
      for (let i = st.baguas.length - 1; i >= 0; i--) {
        const b = st.baguas[i];
        b.life -= dt;
        b.rot += dt * 1.4;
        b.r += (b.targetR - b.r) * Math.min(1, dt * 10);
        if (b.life <= 0) {
          st.baguas.splice(i, 1);
          continue;
        }
        drawBagua(b.x, b.y, b.r, b.rot, Math.min(0.85, b.life * 1.4), b.color);
      }

      // 3. Shadows & Realm Floor Auras
      drawShadow(
        st.hero.x,
        st.hero.y - 6,
        realm.visualTier === 3 ? 118 : 95,
        24,
        realm.visualTier === 3 ? 'rgba(251, 191, 36, 0.36)' : 'rgba(56, 189, 248, 0.25)'
      );
      drawShadow(st.enemy.x + st.enemy.knockX, st.enemy.y - 6, 112, 25, 'rgba(244, 63, 94, 0.30)');

      // 4. Ghost Afterimages
      for (let i = st.afterimages.length - 1; i >= 0; i--) {
        const g = st.afterimages[i];
        g.alpha -= dt * 3.4;
        if (g.alpha <= 0) {
          st.afterimages.splice(i, 1);
          continue;
        }
        const im =
          g.pose === 'enemy'
            ? imgsRef.current.enemy
            : g.pose === 'slash'
              ? imgsRef.current.heroSlash
              : imgsRef.current.heroIdle;
        drawFighter(im, g.x, g.y, g.pose === 'enemy' ? 420 : 380, 0, 0, g.alpha, true);
      }

      // 5. Realm-Evolving Orbiting Jade Spirit Swords behind Hero (1 -> 2 -> 3 -> 4 -> 6 -> 8!)
      const swImg = imgsRef.current.flyingSword;
      if (swImg && st.hero.pose === 'idle') {
        const count = realm.orbitSwords;
        for (let k = 0; k < count; k++) {
          const oa = t * 1.55 + k * ((Math.PI * 2) / count);
          const radX = realm.visualTier === 3 ? 132 : 90;
          const radY = realm.visualTier === 3 ? 72 : 52;
          const ox = st.hero.x - 15 + Math.cos(oa) * radX;
          const oy = st.hero.y - 240 + Math.sin(oa) * radY;
          ctx.save();
          ctx.translate(ox, oy);
          ctx.rotate(-0.32 + Math.sin(t * 2.4 + k) * 0.14);
          ctx.globalAlpha = 0.9;
          const sw = swImg.width * 0.4;
          const sh = swImg.height * 0.4;
          ctx.drawImage(swImg, -sw * 0.5, -sh * 0.5, sw, sh);
          ctx.restore();
        }
      }

      // 6. Draw Enemy & Realm-Evolved Female Hero Cutouts
      drawFighter(
        imgsRef.current.enemy,
        st.enemy.x + st.enemy.knockX,
        st.enemy.y + enemyBob,
        enemy.isBoss ? 445 : 405,
        st.enemy.flash
      );
      const heroIm = st.hero.pose === 'slash' ? imgsRef.current.heroSlash : imgsRef.current.heroIdle;
      drawFighter(
        heroIm,
        st.hero.x,
        st.hero.y + heroBob,
        st.hero.pose === 'slash' ? 385 : 395,
        st.hero.flash,
        st.hero.rot
      );

      if (st.hero.shieldTimer > 0) {
        drawBagua(st.hero.x + 48, st.hero.y - 205, 130, -t * 3, Math.min(0.92, st.hero.shieldTimer * 2), '#fde047');
      }

      // 7. Flying Sword Projectiles
      for (let i = st.projectiles.length - 1; i >= 0; i--) {
        const p = st.projectiles[i];
        if (p.delay > 0) {
          p.delay -= dt;
          continue;
        }
        if (p.charge > 0) {
          p.charge -= dt;
          ctx.save();
          ctx.globalCompositeOperation = 'lighter';
          ctx.strokeStyle = 'rgba(103, 232, 249, 0.78)';
          ctx.lineWidth = 2.5;
          ctx.beginPath();
          ctx.arc(p.x, p.y, 16 + p.charge * 55, 0, Math.PI * 2);
          ctx.stroke();
          ctx.restore();
        } else {
          if (!p.flying) {
            p.flying = true;
            xianxiaAudio.playSwordLaunch(i);
          }
          p.progress += dt * (p.ult ? 5.2 : 4.4);
          p.x = p.sx + (p.tx - p.sx) * Math.min(1, p.progress);
          p.y = p.sy + (p.ty - p.sy) * Math.min(1, p.progress);
          p.trail.unshift({ x: p.x, y: p.y });
          if (p.trail.length > 9) p.trail.pop();
        }

        if (p.trail.length > 1) {
          ctx.save();
          ctx.globalCompositeOperation = 'lighter';
          for (let j = 0; j < p.trail.length - 1; j++) {
            const a = 1 - j / p.trail.length;
            ctx.strokeStyle = p.ult ? `rgba(253,224,71,${a * 0.8})` : `rgba(56,189,248,${a * 0.8})`;
            ctx.lineWidth = a * 11;
            ctx.lineCap = 'round';
            ctx.beginPath();
            ctx.moveTo(p.trail[j].x, p.trail[j].y);
            ctx.lineTo(p.trail[j + 1].x, p.trail[j + 1].y);
            ctx.stroke();
          }
          ctx.restore();
        }
        if (swImg) {
          ctx.save();
          ctx.translate(p.x, p.y);
          ctx.rotate(p.angle);
          const sw = swImg.width * p.scale;
          const sh = swImg.height * p.scale;
          ctx.drawImage(swImg, -sw * 0.5, -sh * 0.5, sw, sh);
          ctx.restore();
        }
        if (p.progress >= 1) {
          st.projectiles.splice(i, 1);
        }
      }

      // 8. Razor-Tapered Anime Crescent Slashes
      for (let i = st.slashes.length - 1; i >= 0; i--) {
        const s = st.slashes[i];
        s.life -= dt * 2.9;
        if (s.life <= 0) {
          st.slashes.splice(i, 1);
          continue;
        }
        const prog = 1 - s.life;
        const rCur = s.radius * (0.9 + prog * 0.28);
        const curW = s.thickness * (0.45 + 0.65 * s.life);
        const aStart = s.angle + s.sweep * (prog * 0.35);
        const aSweep = s.sweep * (0.65 + 0.35 * Math.min(1, prog * 3.5));

        ctx.save();
        ctx.translate(s.x, s.y);
        drawTaperedCrescent(rCur - 4, aStart, aSweep, curW * 1.15, 'rgba(12, 22, 42, 0.78)', 6, s.life * 0.55);
        ctx.globalCompositeOperation = 'lighter';
        drawTaperedCrescent(rCur, aStart, aSweep, curW * 1.18, s.color1, 24, s.life * 0.92);
        drawTaperedCrescent(rCur - curW * 0.4, aStart + aSweep * 0.08, aSweep * 0.86, curW * 0.3, s.color1, 14, s.life * 0.65);
        drawTaperedCrescent(rCur + curW * 0.14, aStart + aSweep * 0.12, aSweep * 0.84, curW * 0.34, s.color2, 16, s.life);
        ctx.restore();
      }

      // 9. Expanding Shockwave Rings & Sky Lightning
      for (let i = st.rings.length - 1; i >= 0; i--) {
        const r = st.rings[i];
        r.life -= dt * 3.2;
        r.r += (r.maxR - r.r) * Math.min(1, dt * 11);
        if (r.life <= 0) {
          st.rings.splice(i, 1);
          continue;
        }
        ctx.save();
        ctx.globalCompositeOperation = 'lighter';
        ctx.globalAlpha = r.life;
        ctx.strokeStyle = r.color;
        ctx.lineWidth = 6 * r.life;
        ctx.beginPath();
        ctx.arc(r.x, r.y, r.r, 0, Math.PI * 2);
        ctx.stroke();
        ctx.restore();
      }

      for (let i = st.bolts.length - 1; i >= 0; i--) {
        const b = st.bolts[i];
        b.life -= dt * 3.5;
        if (b.life <= 0) {
          st.bolts.splice(i, 1);
          continue;
        }
        ctx.save();
        ctx.globalCompositeOperation = 'lighter';
        ctx.globalAlpha = b.life;
        ctx.strokeStyle = b.color;
        ctx.lineWidth = 14 * b.life;
        ctx.lineJoin = 'round';
        ctx.beginPath();
        b.pts.forEach((pt, idx) => (idx === 0 ? ctx.moveTo(pt.x, pt.y) : ctx.lineTo(pt.x, pt.y)));
        ctx.stroke();
        ctx.strokeStyle = '#ffffff';
        ctx.lineWidth = 4.5 * b.life;
        ctx.stroke();
        ctx.restore();
      }

      // 10. Sparks & Ambient Drifting Petals
      ctx.save();
      ctx.globalCompositeOperation = 'lighter';
      for (let i = st.sparks.length - 1; i >= 0; i--) {
        const p = st.sparks[i];
        p.x += p.vx;
        p.y += p.vy;
        p.vy += 0.26;
        p.life -= p.decay;
        if (p.life <= 0) {
          st.sparks.splice(i, 1);
          continue;
        }
        ctx.globalAlpha = p.life;
        ctx.strokeStyle = p.color;
        ctx.fillStyle = p.color;
        if (p.streak) {
          ctx.lineWidth = p.size * 0.55;
          ctx.lineCap = 'round';
          ctx.beginPath();
          ctx.moveTo(p.x, p.y);
          ctx.lineTo(p.x - p.vx * 2.2, p.y - p.vy * 2.2);
          ctx.stroke();
        } else {
          ctx.beginPath();
          ctx.arc(p.x, p.y, p.size * p.life, 0, Math.PI * 2);
          ctx.fill();
        }
      }
      ctx.restore();

      for (const pt of st.petals) {
        pt.x += pt.vx + Math.sin(t * 1.4 + pt.phase) * 0.4;
        pt.y += pt.vy;
        pt.rot += pt.vrot;
        if (pt.x < -20) pt.x = W + 20;
        if (pt.y > H + 20) {
          pt.y = -20;
          pt.x = Math.random() * W;
        }
        ctx.save();
        ctx.translate(pt.x, pt.y);
        ctx.rotate(pt.rot);
        ctx.fillStyle = 'rgba(255, 215, 230, 0.72)';
        ctx.beginPath();
        ctx.ellipse(0, 0, pt.size, pt.size * 0.48, 0, 0, Math.PI * 2);
        ctx.fill();
        ctx.restore();
      }

      // 11. Damage Popups
      for (let i = st.popups.length - 1; i >= 0; i--) {
        const d = st.popups[i];
        d.y += d.vy;
        d.vy *= 0.94;
        d.life -= dt * 1.1;
        if (d.life <= 0) {
          st.popups.splice(i, 1);
          continue;
        }
        ctx.save();
        ctx.globalAlpha = Math.min(1, d.life * 2);
        const fsize = d.crit ? 46 : 34;
        ctx.font = `900 ${fsize}px "Songti SC", "Noto Serif SC", serif`;
        ctx.textAlign = 'center';
        ctx.lineWidth = 6;
        ctx.strokeStyle = 'rgba(10, 18, 36, 0.92)';
        ctx.strokeText(d.text, d.x, d.y);
        ctx.fillStyle = d.color;
        ctx.fillText(d.text, d.x, d.y);
        ctx.restore();
      }

      // 12. Full-Width Diagonal Female Hero Cut-In Banner!
      if (st.cutin.active) {
        st.cutin.t += dt;
        const p = st.cutin.t / st.cutin.dur;
        if (p >= 1) {
          st.cutin.active = false;
        } else {
          const slideIn = Math.min(1, p / 0.16);
          const fadeOut = p > 0.78 ? 1 - (p - 0.78) / 0.22 : 1;
          ctx.save();
          ctx.globalAlpha = fadeOut;
          ctx.beginPath();
          ctx.moveTo(0, 145);
          ctx.lineTo(W, 105);
          ctx.lineTo(W, 565);
          ctx.lineTo(0, 605);
          ctx.closePath();
          ctx.clip();
          const cutIm = imgsRef.current.cutin;
          if (cutIm) {
            ctx.drawImage(cutIm, (1 - slideIn) * -180, 40, W, H * 0.9);
          }
          ctx.fillStyle = 'rgba(10, 20, 40, 0.18)';
          ctx.fillRect(0, 0, W, H);
          ctx.restore();

          ctx.save();
          ctx.globalAlpha = fadeOut;
          ctx.strokeStyle = '#fde047';
          ctx.lineWidth = 6;
          ctx.beginPath();
          ctx.moveTo(0, 145);
          ctx.lineTo(W, 105);
          ctx.stroke();
          ctx.beginPath();
          ctx.moveTo(0, 605);
          ctx.lineTo(W, 565);
          ctx.stroke();

          ctx.textAlign = 'right';
          ctx.font = '700 22px "Songti SC", serif';
          ctx.fillStyle = '#a5f3fc';
          ctx.fillText(st.cutin.sub, W - 75, 445);
          ctx.font = '900 76px "Songti SC", "Noto Serif SC", serif';
          ctx.lineWidth = 9;
          ctx.strokeStyle = 'rgba(10, 18, 36, 0.92)';
          ctx.strokeText(st.cutin.title, W - 70, 528);
          const tg = ctx.createLinearGradient(0, 460, 0, 540);
          tg.addColorStop(0, '#ffffff');
          tg.addColorStop(0.55, '#fef08a');
          tg.addColorStop(1, '#f59e0b');
          ctx.fillStyle = tg;
          ctx.fillText(st.cutin.title, W - 70, 528);
          ctx.restore();
        }
      }

      ctx.restore();
      rafId = requestAnimationFrame(frame);
    };

    rafId = requestAnimationFrame(frame);
    return () => {
      cancelAnimationFrame(rafId);
      stateRef.current.timers.forEach((id) => clearTimeout(id));
      stateRef.current.timers = [];
    };
  }, [enemy.isBoss, realm.orbitSwords, realm.visualTier]);

  return (
    <canvas
      ref={canvasRef}
      width={W}
      height={H}
      className="w-full h-full block object-cover"
    />
  );
}
