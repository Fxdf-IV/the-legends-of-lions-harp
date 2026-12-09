#!/usr/bin/env python3
"""
Pré-visualização offline da conjuração de Edwin, reproduzindo a MESMA matemática do
motor (`CharacterRig2D.set_action_pose` + `HeroMage._cast_act_pose`) sobre os sprites
reais, para julgar a animação sem abrir o jogo.

Serve para comparar honestamente "antes" (corpo travado: só a troca de quadros) com
"depois" (curva de act: recolhe, entra no golpe, torce, afunda e assenta).

Uso:
  python tools/preview_edwin_cast.py            # grava GIFs e tiras em scratch
"""
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SHEET = ROOT / "lion-harp-game/assets/sprites/game2d/edwin/attack_side.png"
OUT = Path(r"C:\WINDOWS\TEMP\claude\C--Users-Vi-Projetos-the-legends-of-lions-harp\6ef7ca88-5155-4def-93e1-562426d75044\scratchpad\artifact_assets")

COLS = 4
IMPACT_FRAME = 2
DURATION = 0.34      # weapon_spell_flame_dart.tres, golpe 1
HIT_FRAME = 6        # damage_frame
FPS = 60

# depois (hero_mage.gd CAST_ACT["projectile"] + edwin_anim_data cast_quick)
NEW = dict(windup_pow=1.05, hold_ratio=0.56,
           windup_lean=0.12, windup_lift=5.0, windup_push=-5.0,
           release_lean=0.17, release_dip=5.5, release_push=7.5,
           twist=0.11, settle=5.0)
# antes: a pose trocava de quadro, mas o corpo ficava parado
OLD = dict(windup_pow=1.45, hold_ratio=0.30,
           windup_lean=0.0, windup_lift=0.0, windup_push=0.0,
           release_lean=0.0, release_dip=0.0, release_push=0.0,
           twist=0.0, settle=1.0)


def pick_frame(p: float, h: float, cfg: dict) -> int:
    k = IMPACT_FRAME
    n = COLS
    if p < h:
        q = p / max(h, 1e-4)
        return max(0, min(k - 1, int(pow(q, cfg["windup_pow"]) * k)))
    hold_end = h + (1.0 - h) * cfg["hold_ratio"]
    if p < hold_end or k >= n - 1:
        return k
    r = (p - hold_end) / max(1.0 - hold_end, 1e-4)
    return max(k + 1, min(n - 1, k + 1 + int(r * (n - 1 - k))))


def act_pose(p: float, h: float, cfg: dict) -> tuple[float, float, float, float]:
    """Devolve (lean, lift, push, twist) — idêntico a HeroMage._cast_act_pose."""
    if p < h:
        t = pow(max(0.0, min(1.0, p / max(h, 1e-4))), 1.55)
        return (-cfg["windup_lean"] * t, cfg["windup_lift"] * t,
                cfg["windup_push"] * t, -cfg["twist"] * t * 0.6)
    r = max(0.0, min(1.0, (p - h) / max(1.0 - h, 1e-4)))
    env = math.exp(-r * cfg["settle"])
    osc = math.cos(r * 9.2)
    punch = env * osc
    return (cfg["release_lean"] * punch,
            -cfg["release_dip"] * env * (0.55 + 0.45 * osc),
            cfg["release_push"] * env,
            cfg["twist"] * punch)


def render(cfg: dict, pad: int = 60) -> list[Image.Image]:
    sheet = Image.open(SHEET).convert("RGBA")
    fw = sheet.width // COLS
    frames_src = [sheet.crop((i * fw, 0, (i + 1) * fw, sheet.height)) for i in range(COLS)]
    h = (HIT_FRAME / 60.0) / DURATION
    total = int(DURATION * FPS)
    out: list[Image.Image] = []
    for i in range(total):
        p = i / max(total - 1, 1)
        src = frames_src[pick_frame(p, h, cfg)]
        lean, lift, push, twist = act_pose(p, h, cfg)

        canvas = Image.new("RGBA", (fw + pad * 2, sheet.height + pad), (0, 0, 0, 0))
        # pés na base; o body_pivot translada (push, -lift) e gira/cisalha em torno deles
        foot_x = pad + fw // 2
        foot_y = sheet.height
        layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        layer.paste(src, (pad, 0))
        cos_t, sin_t = math.cos(-twist), math.sin(-twist)
        # matriz inversa (PIL transforma destino->origem): rotação + cisalhamento + translação
        a, b = cos_t, -sin_t + lean
        d, e = sin_t, cos_t
        cx = foot_x - (a * (foot_x + push) + b * (foot_y - lift))
        fy = foot_y - (d * (foot_x + push) + e * (foot_y - lift))
        out.append(layer.transform(canvas.size, Image.AFFINE, (a, b, cx, d, e, fy), Image.NEAREST))
    return out


def compose(frames_a: list[Image.Image], frames_b: list[Image.Image], bg=(16, 22, 26, 255)) -> list[Image.Image]:
    w, h = frames_a[0].size
    out = []
    for fa, fb in zip(frames_a, frames_b):
        c = Image.new("RGBA", (w * 2 + 14, h), bg)
        c.alpha_composite(fa, (0, 0))
        c.alpha_composite(fb, (w + 14, 0))
        out.append(c)
    return out


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    old, new = render(OLD), render(NEW)
    pair = compose(old, new)
    hold = [pair[-1]] * 10
    pair[0].save(OUT / "cast_ab.gif", save_all=True, append_images=pair[1:] + hold,
                 duration=int(1000 / FPS), loop=0, disposal=2)

    # tira de 6 instantes para leitura estática
    idx = [int(i * (len(old) - 1) / 5) for i in range(6)]
    for name, seq in (("cast_old", old), ("cast_new", new)):
        w, h = seq[0].size
        strip = Image.new("RGBA", (w * 6, h), (0, 0, 0, 0))
        for k, i in enumerate(idx):
            strip.alpha_composite(seq[i], (k * w, 0))
        strip.save(OUT / f"{name}.png")
    print("gravado em", OUT)


if __name__ == "__main__":
    main()
