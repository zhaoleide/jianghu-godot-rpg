class XianxiaAudioEngine {
  private ctx: AudioContext | null = null;
  private muted = false;

  private getCtx(): AudioContext | null {
    if (this.muted || typeof window === 'undefined') return null;
    if (!this.ctx) {
      const AC =
        window.AudioContext ||
        (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
      if (AC) this.ctx = new AC();
    }
    if (this.ctx && this.ctx.state === 'suspended') {
      void this.ctx.resume();
    }
    return this.ctx;
  }

  public isMuted(): boolean {
    return this.muted;
  }

  public toggleMute(): boolean {
    this.muted = !this.muted;
    return this.muted;
  }

  public playUiClick(): void {
    const a = this.getCtx();
    if (!a) return;
    const now = a.currentTime;
    const osc = a.createOscillator();
    osc.type = 'sine';
    osc.frequency.setValueAtTime(660, now);
    osc.frequency.exponentialRampToValueAtTime(880, now + 0.06);
    const g = a.createGain();
    g.gain.setValueAtTime(0.06, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.08);
    osc.connect(g).connect(a.destination);
    osc.start(now);
    osc.stop(now + 0.09);
  }

  public playSlash(pitch = 1.0, heavy = false): void {
    const a = this.getCtx();
    if (!a) return;
    const now = a.currentTime;
    const dur = heavy ? 0.34 : 0.2;
    const buf = a.createBuffer(1, Math.floor(a.sampleRate * dur), a.sampleRate);
    const d = buf.getChannelData(0);
    for (let i = 0; i < d.length; i++) {
      d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / d.length, 1.8);
    }
    const src = a.createBufferSource();
    src.buffer = buf;
    const filt = a.createBiquadFilter();
    filt.type = 'bandpass';
    filt.frequency.setValueAtTime(1950 * pitch, now);
    filt.frequency.exponentialRampToValueAtTime(420 * pitch, now + dur);
    filt.Q.value = 2.4;
    const g = a.createGain();
    g.gain.setValueAtTime(heavy ? 0.32 : 0.2, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + dur);
    src.connect(filt).connect(g).connect(a.destination);
    src.start(now);

    const ring = a.createOscillator();
    ring.type = 'triangle';
    ring.frequency.setValueAtTime(1220 * pitch, now);
    ring.frequency.exponentialRampToValueAtTime(640 * pitch, now + 0.17);
    const rg = a.createGain();
    rg.gain.setValueAtTime(heavy ? 0.16 : 0.1, now);
    rg.gain.exponentialRampToValueAtTime(0.001, now + 0.22);
    ring.connect(rg).connect(a.destination);
    ring.start(now);
    ring.stop(now + 0.23);

    if (heavy) {
      const sub = a.createOscillator();
      sub.type = 'sine';
      sub.frequency.setValueAtTime(130, now);
      sub.frequency.exponentialRampToValueAtTime(38, now + 0.32);
      const sg = a.createGain();
      sg.gain.setValueAtTime(0.3, now);
      sg.gain.exponentialRampToValueAtTime(0.001, now + 0.34);
      sub.connect(sg).connect(a.destination);
      sub.start(now);
      sub.stop(now + 0.35);
    }
  }

  public playSwordLaunch(idx = 0): void {
    const a = this.getCtx();
    if (!a) return;
    const now = a.currentTime;
    const osc = a.createOscillator();
    osc.type = 'sine';
    osc.frequency.setValueAtTime(920 + (idx % 6) * 70, now);
    osc.frequency.exponentialRampToValueAtTime(1960 + (idx % 6) * 80, now + 0.08);
    const g = a.createGain();
    g.gain.setValueAtTime(0.08, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.11);
    osc.connect(g).connect(a.destination);
    osc.start(now);
    osc.stop(now + 0.12);
  }

  public playThunder(): void {
    this.playSlash(0.65, true);
  }

  public playShield(): void {
    const a = this.getCtx();
    if (!a) return;
    const now = a.currentTime;
    [523.25, 659.25, 783.99].forEach((freq, i) => {
      const osc = a.createOscillator();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(freq, now + i * 0.04);
      const g = a.createGain();
      g.gain.setValueAtTime(0.08, now + i * 0.04);
      g.gain.exponentialRampToValueAtTime(0.001, now + i * 0.04 + 0.25);
      osc.connect(g).connect(a.destination);
      osc.start(now + i * 0.04);
      osc.stop(now + i * 0.04 + 0.27);
    });
  }

  public playHeal(): void {
    const a = this.getCtx();
    if (!a) return;
    const now = a.currentTime;
    // Pentatonic guzheng upward flourish
    [523.25, 587.33, 659.25, 783.99, 1046.5].forEach((freq, i) => {
      const osc = a.createOscillator();
      osc.type = 'triangle';
      osc.frequency.setValueAtTime(freq, now + i * 0.055);
      const g = a.createGain();
      g.gain.setValueAtTime(0.075, now + i * 0.055);
      g.gain.exponentialRampToValueAtTime(0.001, now + i * 0.055 + 0.34);
      osc.connect(g).connect(a.destination);
      osc.start(now + i * 0.055);
      osc.stop(now + i * 0.055 + 0.36);
    });
  }

  public playBreakthrough(): void {
    const a = this.getCtx();
    if (!a) return;
    const now = a.currentTime;
    [392.0, 440.0, 523.25, 659.25, 783.99, 1046.5].forEach((freq, i) => {
      const osc = a.createOscillator();
      osc.type = 'triangle';
      osc.frequency.setValueAtTime(freq, now + i * 0.075);
      const g = a.createGain();
      g.gain.setValueAtTime(0.11, now + i * 0.075);
      g.gain.exponentialRampToValueAtTime(0.001, now + i * 0.075 + 0.55);
      osc.connect(g).connect(a.destination);
      osc.start(now + i * 0.075);
      osc.stop(now + i * 0.075 + 0.58);
    });
  }
}

export const xianxiaAudio = new XianxiaAudioEngine();
