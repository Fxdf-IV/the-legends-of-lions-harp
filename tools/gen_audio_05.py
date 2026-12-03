#!/usr/bin/env python3
"""
Gera faixas e efeitos sonoros procedurais originais (domínio livre) para Demo HD-2D 0.5:
  - music_boss.wav (tema loopável ~15 s em Ré frígio, 128 BPM)
  - shield_block.wav, ice_hit.wav, poison_hit.wav, dodge.wav, portal_open.wav
Formato: 22050 Hz, 16-bit PCM mono.
"""

import math
import random
import struct
import wave
from pathlib import Path

SR = 22050
OUT_DIR = Path(r"c:\Users\Vi\Projetos\the-legends-of-lions-harp\lion-harp-game\assets\audio\game2d")


def write_wav(filename: str, samples: list[float], peak: float = 0.88) -> None:
    if not samples:
        return
    max_val = max(abs(x) for x in samples)
    scale = (peak / max_val) if max_val > 1e-6 else 1.0
    pcm = bytearray()
    for x in samples:
        v = max(-1.0, min(1.0, x * scale))
        pcm.extend(struct.pack("<h", int(v * 32767.0)))
    out_path = OUT_DIR / filename
    with wave.open(str(out_path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(bytes(pcm))
    print(f"OK {out_path.name}: {len(samples) / SR:.2f}s ({out_path.stat().st_size} bytes)")


def env_ad(t: float, a: float, d: float) -> float:
    if t < a:
        return t / max(a, 1e-5)
    return max(0.0, math.exp(-(t - a) / max(d, 1e-5)))


def gen_music_boss() -> list[float]:
    # 128 BPM -> 1 batida = 0.46875 s; 32 batidas = 15.0 s exatos
    bpm = 128.0
    beat = 60.0 / bpm
    total_beats = 32
    dur = total_beats * beat
    n = int(SR * dur)
    buf = [0.0] * n
    rng = random.Random(2026)

    # Escala Ré frígio (D2=73.42, Eb2=77.78, F2=87.31, G2=98.0, A2=110.0, Bb2=116.54, C3=130.81, D3=146.83)
    bass_seq = [73.42, 73.42, 77.78, 73.42, 87.31, 77.78, 110.0, 77.78]
    harp_seq = [293.66, 349.23, 440.0, 466.16, 440.0, 349.23, 311.13, 293.66]

    step = beat * 0.5
    steps = int(round(dur / step))
    for s in range(steps):
        t0 = s * step
        i0 = int(t0 * SR)
        # Kick pesado nos tempos fortes
        if s % 2 == 0:
            k_len = int(0.18 * SR)
            for k in range(k_len):
                idx = i0 + k
                if idx >= n:
                    break
                lt = k / SR
                f_k = 125.0 * math.exp(-lt * 26.0) + 42.0
                buf[idx] += math.sin(2.0 * math.pi * f_k * lt) * env_ad(lt, 0.004, 0.065) * 0.65
        # Caixa metálica nos contra-tempos
        if s % 4 == 2:
            s_len = int(0.12 * SR)
            for k in range(s_len):
                idx = i0 + k
                if idx >= n:
                    break
                lt = k / SR
                noise = rng.uniform(-1.0, 1.0)
                clang = math.sin(2.0 * math.pi * 410.0 * lt) * 0.4 + math.sin(2.0 * math.pi * 635.0 * lt) * 0.25
                buf[idx] += (noise * 0.55 + clang) * env_ad(lt, 0.002, 0.032) * 0.42

        # Baixo ostinato pulsante
        bf = bass_seq[(s // 4) % len(bass_seq)]
        b_len = int(step * 0.92 * SR)
        for k in range(b_len):
            idx = i0 + k
            if idx >= n:
                break
            lt = k / SR
            sub = math.sin(2.0 * math.pi * bf * lt) + 0.42 * math.sin(2.0 * math.pi * bf * 2.0 * lt)
            grit = math.tanh(sub * 1.35)
            buf[idx] += grit * env_ad(lt, 0.008, 0.14) * 0.34

        # Harpa sombria (arpejo tenso)
        hf = harp_seq[s % len(harp_seq)] * (1.0 if (s // 16) % 2 == 0 else 1.5)
        h_len = int(0.32 * SR)
        for k in range(h_len):
            idx = i0 + k
            if idx >= n:
                break
            lt = k / SR
            pluck = math.sin(2.0 * math.pi * hf * lt) + 0.32 * math.sin(2.0 * math.pi * hf * 2.0 * lt)
            buf[idx] += pluck * env_ad(lt, 0.005, 0.09) * 0.24

    # Crossfade curto nas pontas para loop perfeito sem estalo
    fade = int(0.035 * SR)
    for k in range(fade):
        w = k / fade
        buf[k] *= w
        buf[n - 1 - k] *= w
    return buf


def gen_shield_block() -> list[float]:
    dur = 0.24
    n = int(SR * dur)
    rng = random.Random(11)
    out = []
    for i in range(n):
        t = i / SR
        clang = (
            math.sin(2.0 * math.pi * 320.0 * t) * 0.45
            + math.sin(2.0 * math.pi * 518.0 * t) * 0.35
            + math.sin(2.0 * math.pi * 890.0 * t) * 0.25
        )
        noise = rng.uniform(-1.0, 1.0) * math.exp(-t * 45.0) * 0.35
        out.append((clang + noise) * env_ad(t, 0.003, 0.07))
    return out


def gen_ice_hit() -> list[float]:
    dur = 0.22
    n = int(SR * dur)
    rng = random.Random(22)
    out = []
    for i in range(n):
        t = i / SR
        chime = (
            math.sin(2.0 * math.pi * 1380.0 * t) * 0.45
            + math.sin(2.0 * math.pi * 2090.0 * t) * 0.35
            + math.sin(2.0 * math.pi * 2780.0 * t) * 0.22
        )
        crackle = rng.uniform(-1.0, 1.0) * math.exp(-t * 36.0) * 0.28
        out.append((chime + crackle) * env_ad(t, 0.002, 0.055))
    return out


def gen_poison_hit() -> list[float]:
    dur = 0.26
    n = int(SR * dur)
    rng = random.Random(33)
    out = []
    prev = 0.0
    for i in range(n):
        t = i / SR
        raw = rng.uniform(-1.0, 1.0)
        hp = raw - prev * 0.82
        prev = raw
        bubble = math.sin(2.0 * math.pi * (280.0 + 180.0 * math.sin(t * 58.0)) * t) * 0.38
        out.append((hp * 0.55 + bubble) * env_ad(t, 0.008, 0.085))
    return out


def gen_dodge() -> list[float]:
    dur = 0.18
    n = int(SR * dur)
    rng = random.Random(44)
    out = []
    for i in range(n):
        t = i / SR
        whoosh = rng.uniform(-1.0, 1.0) * 0.32 + math.sin(2.0 * math.pi * (620.0 - t * 1800.0) * t) * 0.5
        out.append(whoosh * env_ad(t, 0.012, 0.055))
    return out


def gen_portal_open() -> list[float]:
    dur = 0.65
    n = int(SR * dur)
    freqs = [293.66, 440.0, 587.33, 880.0]
    out = [0.0] * n
    for idx_n, f in enumerate(freqs):
        t_start = idx_n * 0.075
        i0 = int(t_start * SR)
        for k in range(n - i0):
            lt = k / SR
            tone = math.sin(2.0 * math.pi * f * lt) * 0.6 + math.sin(2.0 * math.pi * f * 1.5 * lt) * 0.25
            out[i0 + k] += tone * env_ad(lt, 0.018, 0.22) * 0.45
    return out


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    write_wav("music_boss.wav", gen_music_boss(), peak=0.78)
    write_wav("shield_block.wav", gen_shield_block(), peak=0.86)
    write_wav("ice_hit.wav", gen_ice_hit(), peak=0.82)
    write_wav("poison_hit.wav", gen_poison_hit(), peak=0.80)
    write_wav("dodge.wav", gen_dodge(), peak=0.82)
    write_wav("portal_open.wav", gen_portal_open(), peak=0.84)


if __name__ == "__main__":
    main()
