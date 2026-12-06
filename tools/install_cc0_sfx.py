#!/usr/bin/env python3
"""
Instala e masteriza 51 efeitos sonoros CC0 reais (OpenGameArt) em
lion-harp-game/assets/audio/game2d/ via ffmpeg (44.1 kHz, 16-bit PCM mono,
sem silêncio inicial e com normalização de pico controlada).
Nunca sobrescreve music_*.wav.
"""

import math
import subprocess
import wave
from pathlib import Path

PACKS = Path(r"C:\Users\Vi\.gemini\antigravity\brain\f6ffa56e-5b30-4ceb-93cc-7612afdaf7b4\scratch\cc0_sfx_packs")
OUT_DIR = Path(r"c:\Users\Vi\Projetos\the-legends-of-lions-harp\lion-harp-game\assets\audio\game2d")

# (dest_name, source_rel_in_packs, peak_db, max_dur_s, pitch_mult)
SFX_MAP = [
    # Swings por arma
    ("sword_swing_1", "rpg_pack/RPG Sound Pack/battle/swing.wav", -4.0, 0.28, 1.00),
    ("sword_swing_2", "rpg_pack/RPG Sound Pack/battle/swing2.wav", -4.0, 0.25, 1.00),
    ("sword_swing_3", "rpg_pack/RPG Sound Pack/battle/swing3.wav", -4.0, 0.25, 1.00),
    ("swing", "swishes/swishes/swish-5.wav", -4.0, 0.25, 1.00),

    ("axe_swing_1", "battle_sfx/battle_sound_effects/swish_2.wav", -3.5, 0.42, 0.86),
    ("axe_swing_2", "battle_sfx/battle_sound_effects/swish_4.wav", -3.5, 0.42, 0.84),
    ("axe_swing_3", "battle_sfx/battle_sound_effects/swish_3.wav", -3.2, 0.50, 0.82),
    ("swing_heavy", "swishes/swishes/swish-9.wav", -3.5, 0.35, 0.85),

    ("spear_thrust_1", "swishes/swishes/swish-1.wav", -4.0, 0.22, 1.06),
    ("spear_thrust_2", "swishes/swishes/swish-2.wav", -4.0, 0.20, 1.12),
    ("spear_thrust_3", "swishes/swishes/swish-8.wav", -3.2, 0.26, 0.96),
    ("thrust", "swishes/swishes/swish-7.wav", -4.0, 0.25, 1.05),
    ("active", "rpg_80/blade_01.ogg", -3.0, 0.34, 1.00),

    ("claw_swipe_1", "rpg_80/blade_02.ogg", -3.2, 0.32, 1.02),
    ("claw_swipe_2", "rpg_80/blade_03.ogg", -3.2, 0.36, 0.95),

    # Impactos, críticos, bloqueio e ground slam
    ("hit", "breaking_75/bfh1_hit_05.ogg", -2.5, 0.28, 1.00),
    ("hit_1", "breaking_75/bfh1_hit_09.ogg", -2.5, 0.28, 1.00),
    ("hit_2", "breaking_75/bfh1_hit_10.ogg", -2.5, 0.28, 1.00),
    ("hit_3", "sfx_100/hit_01.ogg", -2.5, 0.28, 1.00),
    ("hit_heavy_1", "sfx_100/hit_03.ogg", -1.5, 0.42, 0.96),
    ("hit_heavy_2", "sfx_100/hit_04.ogg", -1.5, 0.42, 0.96),
    ("crit", "breaking_75/bfh1_metal_hit_01.ogg", -1.5, 0.32, 1.02),
    ("ground_slam", "breaking_75/bfh1_rock_breaking_03.ogg", -1.5, 0.55, 0.82),
    ("shield_block", "breaking_75/bfh1_metal_hit_03.ogg", -2.5, 0.38, 1.00),

    # Movimento, troca, dash e bestial/chefe
    ("step_1", "kenney_rpg/OGG/footstep01.ogg", -10.5, 0.22, 1.00),
    ("step_2", "kenney_rpg/OGG/footstep03.ogg", -10.5, 0.22, 1.00),
    ("step_3", "kenney_rpg/OGG/footstep06.ogg", -10.5, 0.22, 1.00),
    ("switch", "rpg_pack/RPG Sound Pack/battle/sword-unsheathe2.wav", -3.5, 0.36, 1.05),
    ("dash", "swishes/swishes/swish-6.wav", -4.5, 0.24, 1.10),
    ("dodge", "swishes/swishes/swish-11.wav", -5.0, 0.20, 1.15),
    ("ultimate", "creature_80/roar_02.ogg", -1.5, 0.85, 0.94),
    ("boss_roar", "rpg_80/creature_roar_03.ogg", -1.5, 1.05, 0.92),

    # Combate inimigo & elemental
    ("hero_hurt", "creature_80/hurt_04.ogg", -3.0, 0.35, 1.00),
    ("enemy_die", "rpg_80/creature_die_01.ogg", -4.0, 0.55, 1.00),
    ("enemy_shot", "rpg_80/spell_01.ogg", -5.0, 0.34, 1.10),
    ("explosion", "sfx_100/explosion.ogg", -2.0, 0.60, 1.00),
    ("fire", "rpg_80/spell_fire_07.ogg", -4.5, 0.48, 1.00),
    ("zap", "sfx_100_v2/sfx100v2_thunder_01.ogg", -3.5, 0.45, 1.35),
    ("ice_hit", "breaking_75/bfh1_glass_hit_01.ogg", -3.5, 0.30, 1.05),
    ("poison_hit", "sfx_100/splash_02.ogg", -4.5, 0.36, 1.12),
    ("telegraph", "sfx_100/bell_02.ogg", -5.5, 0.38, 1.00),
    ("portal_open", "rpg_pack/RPG Sound Pack/battle/magic1.wav", -3.5, 0.85, 1.00),

    # Economia, UI e fim de run
    ("chest", "sfx_100/wooded_box_open.ogg", -4.5, 0.40, 1.00),
    ("heal", "rpg_80/spell_02.ogg", -4.5, 0.55, 1.00),
    ("pickup", "rpg_80/item_gem_02.ogg", -6.0, 0.22, 1.00),
    ("purchase", "kenney_rpg/OGG/handleCoins2.ogg", -4.5, 0.36, 1.00),
    ("level_up", "sfx_100/bell_02.ogg", -3.5, 0.50, 1.25),
    ("ui_click", "rpg_pack/RPG Sound Pack/interface/interface1.wav", -6.5, 0.16, 1.00),
    ("ui_confirm", "rpg_pack/RPG Sound Pack/interface/interface4.wav", -5.0, 0.35, 1.00),
    ("victory", "sfx_100/gong_01.ogg", -2.5, 1.10, 1.05),
    ("defeat", "sfx_100/gong_02.ogg", -2.5, 1.10, 0.90),
]


def measure_peak(wav_path: Path) -> float:
    with wave.open(str(wav_path), "rb") as wf:
        raw = wf.readframes(wf.getnframes())
    if not raw:
        return 1.0
    import array
    samples = array.array("h", raw)
    pk = max((abs(s) for s in samples), default=1)
    return max(1, pk) / 32768.0


def process_one(dest_name: str, src_rel: str, peak_db: float, max_dur: float, pitch: float) -> float:
    src = PACKS / src_rel
    if not src.exists():
        raise FileNotFoundError(f"Fonte ausente: {src}")
    dst = OUT_DIR / f"{dest_name}.wav"
    tmp = OUT_DIR / f"_tmp_{dest_name}.wav"

    filters = [
        "silenceremove=start_periods=1:start_threshold=-42dB:start_silence=0.004",
    ]
    if abs(pitch - 1.0) > 0.005:
        filters.append(f"aresample=44100,asetrate=44100*{pitch:.4f},aresample=44100")
    else:
        filters.append("aresample=44100")

    fade_start = max(0.05, max_dur - 0.06)
    filters.append(f"atrim=0:{max_dur:.3f},afade=t=out:st={fade_start:.3f}:d=0.060")

    cmd1 = [
        "ffmpeg", "-y", "-v", "error", "-i", str(src),
        "-ac", "1", "-af", ",".join(filters),
        "-c:a", "pcm_s16le", "-ar", "44100", str(tmp),
    ]
    subprocess.run(cmd1, check=True)

    cur_pk = measure_peak(tmp)
    target_lin = math.pow(10.0, peak_db / 20.0)
    gain = target_lin / max(1e-4, cur_pk)

    cmd2 = [
        "ffmpeg", "-y", "-v", "error", "-i", str(tmp),
        "-af", f"volume={gain:.5f},alimiter=limit=0.96",
        "-c:a", "pcm_s16le", "-ar", "44100", str(dst),
    ]
    subprocess.run(cmd2, check=True)
    tmp.unlink(missing_ok=True)

    with wave.open(str(dst), "rb") as wf:
        return wf.getnframes() / float(wf.getframerate())


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    assert len(SFX_MAP) == 51
    for name, src_rel, peak_db, max_dur, pitch in SFX_MAP:
        dur = process_one(name, src_rel, peak_db, max_dur, pitch)
        print(f"OK {name:16s} <- {src_rel:48s} ({dur:.2f}s @ {peak_db:+.1f} dBFS)")
    print(f"Total instalados: {len(SFX_MAP)} SFX CC0 reais em {OUT_DIR}")


if __name__ == "__main__":
    main()
