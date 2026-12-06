#!/usr/bin/env python3
"""
Gera biblioteca completa de SFX de combate em 44100 Hz (16-bit PCM mono)
usando sintese fisica em camadas (ressonadores modais metalicos, varreduras
biquad de ar/aço, transientes de impacto, formantes de rugido e micro-reverb
para corpo) + normalizacao limpa.

Cobre:
  - Espada: sword_swing_1..3, swing
  - Machado: axe_swing_1..3, swing_heavy
  - Lanca: spear_thrust_1..3, thrust
  - Garras Bestiais: claw_swipe_1..2
  - Impactos: hit_1..3, hit, hit_heavy_1..2, crit, ground_slam
  - Heroi & Mundo: switch, dash, active, ultimate, step_1..3, hero_hurt,
    enemy_die, shield_block, explosion, chest, pickup, dodge, fire, zap,
    ice_hit, poison_hit, ui_click, ui_confirm, purchase, level_up, active_skill
"""

import math
import random
import struct
import wave
from pathlib import Path

SR = 44100
OUT_DIR = Path(r"c:\Users\Vi\Projetos\the-legends-of-lions-harp\lion-harp-game\assets\audio\game2d")


class Biquad:
    def __init__(self) -> None:
        self.b0 = 1.0
        self.b1 = 0.0
        self.b2 = 0.0
        self.a1 = 0.0
        self.a2 = 0.0
        self.x1 = 0.0
        self.x2 = 0.0
        self.y1 = 0.0
        self.y2 = 0.0

    def set_bandpass(self, fc: float, q: float) -> None:
        fc = max(30.0, min(SR * 0.45, fc))
        w0 = 2.0 * math.pi * fc / SR
        alpha = math.sin(w0) / (2.0 * max(0.25, q))
        c = math.cos(w0)
        a0 = 1.0 + alpha
        self.b0 = alpha / a0
        self.b1 = 0.0
        self.b2 = -alpha / a0
        self.a1 = (-2.0 * c) / a0
        self.a2 = (1.0 - alpha) / a0

    def set_lowpass(self, fc: float, q: float = 0.707) -> None:
        fc = max(30.0, min(SR * 0.45, fc))
        w0 = 2.0 * math.pi * fc / SR
        alpha = math.sin(w0) / (2.0 * max(0.25, q))
        c = math.cos(w0)
        a0 = 1.0 + alpha
        self.b0 = ((1.0 - c) * 0.5) / a0
        self.b1 = (1.0 - c) / a0
        self.b2 = ((1.0 - c) * 0.5) / a0
        self.a1 = (-2.0 * c) / a0
        self.a2 = (1.0 - alpha) / a0

    def set_highpass(self, fc: float, q: float = 0.707) -> None:
        fc = max(30.0, min(SR * 0.45, fc))
        w0 = 2.0 * math.pi * fc / SR
        alpha = math.sin(w0) / (2.0 * max(0.25, q))
        c = math.cos(w0)
        a0 = 1.0 + alpha
        self.b0 = ((1.0 + c) * 0.5) / a0
        self.b1 = -(1.0 + c) / a0
        self.b2 = ((1.0 + c) * 0.5) / a0
        self.a1 = (-2.0 * c) / a0
        self.a2 = (1.0 - alpha) / a0

    def step(self, x: float) -> float:
        y = self.b0 * x + self.b1 * self.x1 + self.b2 * self.x2 - self.a1 * self.y1 - self.a2 * self.y2
        self.x2 = self.x1
        self.x1 = x
        self.y2 = self.y1
        self.y1 = y
        return y


def add_room_tail(samples: list[float], wet: float = 0.16) -> list[float]:
    taps = [(int(0.011 * SR), 0.42), (int(0.023 * SR), 0.29), (int(0.039 * SR), 0.18), (int(0.061 * SR), 0.11)]
    out = list(samples)
    n = len(out)
    for d, g in taps:
        for i in range(d, n):
            out[i] += samples[i - d] * g * wet
    return out


def write_wav(name: str, samples: list[float], peak: float = 0.90) -> None:
    if not samples:
        return
    # Soft saturation + normalize
    sat = [math.tanh(x * 1.15) for x in samples]
    # Short fade-out at tail to avoid clicks
    fade = min(int(0.008 * SR), len(sat) // 4)
    for i in range(fade):
        w = i / max(1, fade)
        sat[-1 - i] *= w
    mv = max(abs(x) for x in sat)
    sc = (peak / mv) if mv > 1e-6 else 1.0
    pcm = bytearray()
    for x in sat:
        v = max(-1.0, min(1.0, x * sc))
        pcm.extend(struct.pack("<h", int(v * 32767.0)))
    p = OUT_DIR / f"{name}.wav"
    with wave.open(str(p), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(bytes(pcm))


def env_bell(t: float, dur: float, peak_frac: float = 0.32) -> float:
    p = t / max(1e-5, dur)
    if p <= 0.0 or p >= 1.0:
        return 0.0
    if p < peak_frac:
        return math.sin((p / peak_frac) * math.pi * 0.5) ** 1.4
    return math.cos(((p - peak_frac) / (1.0 - peak_frac)) * math.pi * 0.5) ** 1.6


def synth_whoosh(seed: int, dur: float, f_lo: float, f_hi: float, q: float, steel_freq: float, steel_amt: float, sub_thump: float) -> list[float]:
    rng = random.Random(seed)
    n = int(SR * dur)
    bp1, bp2, lp = Biquad(), Biquad(), Biquad()
    lp.set_lowpass(f_hi * 1.5, 0.7)
    out = [0.0] * n
    pink = 0.0
    phase_s = 0.0
    for i in range(n):
        t = i / SR
        p = t / dur
        w = rng.uniform(-1.0, 1.0)
        pink = 0.88 * pink + 0.12 * w
        # Air velocity curve swells up through the apex then drops smoothly
        vel = math.sin(min(1.0, p ** 0.75) * math.pi)
        fc = f_lo + (f_hi - f_lo) * (vel ** 1.2)
        bp1.set_bandpass(fc, q)
        bp2.set_bandpass(fc * 1.9, q * 1.2)
        air = bp1.step(pink * 2.2) + bp2.step(w * 0.55)
        air = lp.step(air) * env_bell(t, dur, 0.34)
        # Subtle metallic blade whistle
        sf = steel_freq * (0.9 + 0.24 * vel)
        phase_s += 2.0 * math.pi * sf / SR
        blade = (math.sin(phase_s) + 0.35 * math.sin(phase_s * 1.71)) * steel_amt * env_bell(t, dur, 0.30)
        # Low chest/shaft weight
        sub = math.sin(2.0 * math.pi * (82.0 - 32.0 * p) * t) * sub_thump * math.exp(-t * 14.0)
        out[i] = air + blade + sub
    return add_room_tail(out, 0.14)


def synth_impact(seed: int, dur: float, f_start: float, f_end: float, crunch_fc: float, crisp: float, metal_ring: float = 0.0) -> list[float]:
    rng = random.Random(seed)
    n = int(SR * dur)
    bp, lp_body = Biquad(), Biquad()
    bp.set_bandpass(crunch_fc, 1.4)
    lp_body.set_lowpass(520.0, 0.8)
    out = [0.0] * n
    phase = 0.0
    for i in range(n):
        t = i / SR
        freq = f_end + (f_start - f_end) * math.exp(-t * 48.0)
        phase += 2.0 * math.pi * freq / SR
        thud = lp_body.step(math.sin(phase) * math.exp(-t * 22.0)) * 1.15
        # Flesh/bone transient snap in the first 35 ms
        snap_noise = rng.uniform(-1.0, 1.0)
        crunch = bp.step(snap_noise) * math.exp(-t * 36.0) * crisp
        click = snap_noise * math.exp(-t * 160.0) * 0.55
        ring = 0.0
        if metal_ring > 0.0:
            r1 = math.sin(2.0 * math.pi * 1680.0 * t)
            r2 = 0.65 * math.sin(2.0 * math.pi * 2590.0 * t)
            r3 = 0.40 * math.sin(2.0 * math.pi * 3720.0 * t)
            ring = (r1 + r2 + r3) * math.exp(-t * 14.5) * metal_ring
        out[i] = thud + crunch + click + ring
    return add_room_tail(out, 0.16)


def synth_ground_slam(seed: int) -> list[float]:
    rng = random.Random(seed)
    dur = 0.52
    n = int(SR * dur)
    lp, bp = Biquad(), Biquad()
    lp.set_lowpass(360.0, 0.9)
    bp.set_bandpass(620.0, 1.1)
    out = [0.0] * n
    phase = 0.0
    for i in range(n):
        t = i / SR
        freq = 36.0 + 145.0 * math.exp(-t * 28.0)
        phase += 2.0 * math.pi * freq / SR
        sub = lp.step((math.sin(phase) + 0.38 * math.sin(phase * 1.5)) * math.exp(-t * 6.5)) * 1.4
        rubble = bp.step(rng.uniform(-1.0, 1.0)) * math.exp(-t * 11.0) * 0.72
        crack = rng.uniform(-1.0, 1.0) * math.exp(-t * 65.0) * 0.85
        out[i] = sub + rubble + crack
    return add_room_tail(out, 0.25)


def synth_lion_roar(seed: int) -> list[float]:
    rng = random.Random(seed)
    dur = 0.85
    n = int(SR * dur)
    f1, f2, growl_lp = Biquad(), Biquad(), Biquad()
    growl_lp.set_lowpass(1250.0, 0.8)
    out = [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / SR
        p = t / dur
        # Glottal pulse train modulated downward like a feline roar
        pitch = 132.0 - 48.0 * (p ** 0.8) + 6.0 * math.sin(2.0 * math.pi * 24.0 * t)
        ph += 2.0 * math.pi * pitch / SR
        saw = ((ph % (2.0 * math.pi)) / math.pi) - 1.0
        grit = saw + 0.42 * rng.uniform(-1.0, 1.0)
        f1.set_bandpass(380.0 - 110.0 * p, 2.2)
        f2.set_bandpass(860.0 - 200.0 * p, 2.5)
        roar = f1.step(grit) * 1.2 + f2.step(grit) * 0.85
        roar = growl_lp.step(roar)
        env = min(1.0, t / 0.055) * math.exp(-max(0.0, t - 0.18) * 3.1)
        # Initial fiery surge burst
        surge = rng.uniform(-1.0, 1.0) * math.exp(-t * 9.0) * 0.35
        out[i] = roar * env + surge
    return add_room_tail(out, 0.26)


def synth_steel_draw(seed: int) -> list[float]:
    rng = random.Random(seed)
    dur = 0.16
    n = int(SR * dur)
    hp = Biquad()
    hp.set_highpass(1600.0, 0.9)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        p = t / dur
        scrape = hp.step(rng.uniform(-1.0, 1.0)) * env_bell(t, dur, 0.22) * 0.45
        f0 = 2400.0 + 750.0 * p
        shimmer = (
            math.sin(2.0 * math.pi * f0 * t) * 0.42
            + math.sin(2.0 * math.pi * (f0 * 1.49) * t) * 0.30
            + math.sin(2.0 * math.pi * (f0 * 2.13) * t) * 0.18
        ) * math.exp(-t * 19.0)
        clink = math.sin(2.0 * math.pi * 4150.0 * t) * math.exp(-t * 55.0) * 0.35
        out[i] = scrape + shimmer + clink
    return add_room_tail(out, 0.18)


def synth_footstep(seed: int) -> list[float]:
    rng = random.Random(seed)
    dur = 0.095
    n = int(SR * dur)
    lp, bp = Biquad(), Biquad()
    lp.set_lowpass(420.0, 0.8)
    bp.set_bandpass(950.0 + (seed % 3) * 140.0, 1.6)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        heel = lp.step(math.sin(2.0 * math.pi * (95.0 * math.exp(-t * 35.0) + 48.0) * t) * math.exp(-t * 38.0))
        grit = bp.step(rng.uniform(-1.0, 1.0)) * math.exp(-t * 52.0) * 0.45
        out[i] = heel * 0.85 + grit
    return out


def synth_claw_swipe(seed: int) -> list[float]:
    w = synth_whoosh(seed, 0.21, 520.0, 2600.0, 1.5, 190.0, 0.24, 0.45)
    rng = random.Random(seed + 77)
    bp = Biquad()
    bp.set_bandpass(1350.0, 1.8)
    for i in range(len(w)):
        t = i / SR
        tear = bp.step(rng.uniform(-1.0, 1.0)) * (0.5 + 0.5 * math.sin(2.0 * math.pi * 48.0 * t)) * env_bell(t, 0.21, 0.25)
        w[i] = w[i] * 0.78 + tear * 0.42
    return w


def synth_tone_chime(freqs: list[float], dur: float, note_gap: float = 0.075, harmonic_bright: float = 0.35) -> list[float]:
    n = int(SR * dur)
    out = [0.0] * n
    for idx, f in enumerate(freqs):
        i0 = int(idx * note_gap * SR)
        for i in range(i0, n):
            lt = (i - i0) / SR
            env = min(1.0, lt / 0.008) * math.exp(-lt * 6.5)
            tone = (
                math.sin(2.0 * math.pi * f * lt)
                + harmonic_bright * math.sin(2.0 * math.pi * f * 2.0 * lt)
                + 0.14 * math.sin(2.0 * math.pi * f * 3.0 * lt)
            )
            out[i] += tone * env * 0.42
    return add_room_tail(out, 0.24)


def synth_elemental(kind: str) -> list[float]:
    rng = random.Random(hash(kind) & 0xFFFF)
    if kind == "fire":
        dur = 0.26
        n = int(SR * dur)
        bp = Biquad()
        bp.set_bandpass(620.0, 1.0)
        out = [0.0] * n
        for i in range(n):
            t = i / SR
            crackle = (1.0 if rng.random() < 0.015 else 0.0) * rng.uniform(0.4, 1.0)
            out[i] = (bp.step(rng.uniform(-1.0, 1.0)) * 0.8 + crackle * 0.55) * env_bell(t, dur, 0.22)
        return add_room_tail(out, 0.15)
    if kind == "zap":
        dur = 0.18
        n = int(SR * dur)
        hp = Biquad()
        hp.set_highpass(1400.0, 1.2)
        out = [0.0] * n
        for i in range(n):
            t = i / SR
            snap = hp.step(rng.uniform(-1.0, 1.0)) * math.exp(-t * 28.0)
            arc = math.sin(2.0 * math.pi * (1900.0 - 1100.0 * (t / dur)) * t + 3.0 * math.sin(2.0 * math.pi * 110.0 * t)) * math.exp(-t * 20.0)
            out[i] = snap * 0.7 + arc * 0.5
        return add_room_tail(out, 0.14)
    if kind == "ice_hit":
        return synth_impact(88, 0.22, 420.0, 120.0, 2600.0, 0.85, metal_ring=0.65)
    if kind == "poison_hit":
        dur = 0.24
        n = int(SR * dur)
        bp = Biquad()
        out = [0.0] * n
        for i in range(n):
            t = i / SR
            bp.set_bandpass(950.0 + 450.0 * math.sin(2.0 * math.pi * 22.0 * t), 2.5)
            out[i] = bp.step(rng.uniform(-1.0, 1.0)) * env_bell(t, dur, 0.2) * 0.9
        return add_room_tail(out, 0.12)
    return synth_impact(99, 0.2, 220.0, 75.0, 1200.0, 0.6)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    # 1. Weapon air whooshes (combos & variants)
    write_wav("sword_swing_1", synth_whoosh(101, 0.18, 420.0, 2050.0, 1.7, 740.0, 0.08, 0.28))
    write_wav("sword_swing_2", synth_whoosh(102, 0.19, 460.0, 2250.0, 1.8, 820.0, 0.09, 0.30))
    write_wav("sword_swing_3", synth_whoosh(103, 0.23, 520.0, 2750.0, 2.0, 960.0, 0.12, 0.34))
    write_wav("swing", synth_whoosh(104, 0.19, 440.0, 2150.0, 1.7, 780.0, 0.08, 0.28))

    write_wav("axe_swing_1", synth_whoosh(201, 0.28, 210.0, 1180.0, 1.3, 310.0, 0.07, 0.58))
    write_wav("axe_swing_2", synth_whoosh(202, 0.31, 190.0, 1080.0, 1.25, 270.0, 0.07, 0.65))
    write_wav("axe_swing_3", synth_whoosh(203, 0.42, 230.0, 1380.0, 1.4, 340.0, 0.09, 0.72))
    write_wav("swing_heavy", synth_whoosh(204, 0.30, 200.0, 1150.0, 1.3, 290.0, 0.07, 0.62))

    write_wav("spear_thrust_1", synth_whoosh(301, 0.14, 720.0, 3100.0, 2.1, 1150.0, 0.10, 0.22))
    write_wav("spear_thrust_2", synth_whoosh(302, 0.12, 820.0, 3450.0, 2.3, 1280.0, 0.11, 0.20))
    write_wav("spear_thrust_3", synth_whoosh(303, 0.21, 640.0, 3600.0, 2.2, 1380.0, 0.14, 0.35))
    write_wav("thrust", synth_whoosh(304, 0.15, 750.0, 3200.0, 2.1, 1180.0, 0.10, 0.24))

    write_wav("claw_swipe_1", synth_claw_swipe(401))
    write_wav("claw_swipe_2", synth_claw_swipe(402))

    # 2. Combat impacts (flesh/armor/crit/slam)
    write_wav("hit_1", synth_impact(501, 0.14, 195.0, 62.0, 1320.0, 0.85))
    write_wav("hit_2", synth_impact(502, 0.15, 215.0, 68.0, 1480.0, 0.90))
    write_wav("hit_3", synth_impact(503, 0.14, 180.0, 58.0, 1220.0, 0.82))
    write_wav("hit", synth_impact(504, 0.15, 200.0, 64.0, 1360.0, 0.85))

    write_wav("hit_heavy_1", synth_impact(511, 0.23, 165.0, 44.0, 920.0, 1.05, metal_ring=0.14))
    write_wav("hit_heavy_2", synth_impact(512, 0.24, 155.0, 42.0, 860.0, 1.10, metal_ring=0.16))
    write_wav("crit", synth_impact(521, 0.26, 230.0, 54.0, 1850.0, 1.05, metal_ring=0.58))
    write_wav("ground_slam", synth_ground_slam(531))

    # 3. Hero skills, footsteps & feedback
    write_wav("switch", synth_steel_draw(601))
    write_wav("dash", synth_whoosh(602, 0.18, 340.0, 1750.0, 1.2, 0.0, 0.0, 0.36))
    write_wav("dodge", synth_whoosh(603, 0.14, 650.0, 2600.0, 1.6, 0.0, 0.0, 0.18))
    # Ponteiro de Ferro (piercing lunge + steel shimmer)
    act = synth_whoosh(610, 0.22, 620.0, 3400.0, 2.1, 1480.0, 0.26, 0.44)
    draw = synth_steel_draw(611)
    for i in range(min(len(act), len(draw))):
        act[i] += draw[i] * 0.55
    write_wav("active", act)
    write_wav("ultimate", synth_lion_roar(620))

    write_wav("step_1", synth_footstep(701))
    write_wav("step_2", synth_footstep(702))
    write_wav("step_3", synth_footstep(703))

    write_wav("hero_hurt", synth_impact(710, 0.22, 170.0, 52.0, 740.0, 0.95, metal_ring=0.10))
    write_wav("shield_block", synth_impact(711, 0.24, 240.0, 80.0, 1950.0, 0.65, metal_ring=0.92))
    write_wav("enemy_die", synth_whoosh(712, 0.28, 380.0, 160.0, 1.3, 420.0, 0.15, 0.55))
    write_wav("explosion", synth_ground_slam(713))
    write_wav("fire", synth_elemental("fire"))
    write_wav("zap", synth_elemental("zap"))
    write_wav("ice_hit", synth_elemental("ice_hit"))
    write_wav("poison_hit", synth_elemental("poison_hit"))

    # UI & rewards
    write_wav("ui_click", synth_tone_chime([660.0], 0.065, 0.0, 0.15))
    write_wav("ui_confirm", synth_tone_chime([523.25, 659.25], 0.22, 0.055, 0.22))
    write_wav("purchase", synth_tone_chime([783.99, 1046.50, 1318.51], 0.34, 0.05, 0.28))
    write_wav("pickup", synth_tone_chime([987.77, 1318.51], 0.14, 0.032, 0.18))
    write_wav("chest", synth_tone_chime([392.0, 523.25, 659.25, 783.99], 0.55, 0.065, 0.32))
    write_wav("level_up", synth_tone_chime([440.0, 554.37, 659.25, 880.0], 0.65, 0.07, 0.30))
    write_wav("heal", synth_tone_chime([523.25, 659.25, 783.99], 0.48, 0.08, 0.16))
    print("Built 44.1 kHz SFX library in", OUT_DIR)


if __name__ == "__main__":
    main()
