#!/usr/bin/env python3
"""
Gera planilhas multi-frame (4 quadros) de walk e attack para inimigos e chefes
em lion-harp-game/assets/sprites/game2d/enemies/ a partir dos sprites originais.
"""

from pathlib import Path
from PIL import Image, ImageEnhance, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SPRITES_DIR = ROOT / "lion-harp-game" / "assets" / "sprites" / "game2d"
OUT_DIR = SPRITES_DIR / "enemies"


def split_articulated_frame(
    src: Image.Image,
    dx_top: int,
    dy_top: int,
    dx_leg_l: int,
    dy_leg_l: int,
    dx_leg_r: int,
    dy_leg_r: int,
    rot_deg: float = 0.0,
    bright: float = 1.0,
    slash_fx: bool = False,
) -> Image.Image:
    w, h = src.size
    pad_w = max(w + 36, 156)
    canvas = Image.new("RGBA", (pad_w, h), (0, 0, 0, 0))
    cx_off = (pad_w - w) // 2

    # Divide corpo (0..68% h) e pernas esquerda/direita (68%..100% h)
    leg_y = int(h * 0.68)
    mid_x = w // 2

    leg_l = src.crop((0, leg_y, mid_x, h))
    leg_r = src.crop((mid_x, leg_y, w, h))
    upper = src.crop((0, 0, w, leg_y))

    if abs(rot_deg) > 0.1:
        upper = upper.rotate(rot_deg, resample=Image.Resampling.NEAREST, expand=False, center=(mid_x, leg_y - 8))

    canvas.alpha_composite(leg_l, (cx_off + dx_leg_l, leg_y + max(-4, dy_leg_l)))
    canvas.alpha_composite(leg_r, (cx_off + mid_x + dx_leg_r, leg_y + max(-4, dy_leg_r)))
    canvas.alpha_composite(upper, (cx_off + dx_top, dy_top))

    if abs(bright - 1.0) > 0.01:
        canvas = ImageEnhance.Brightness(canvas).enhance(bright)

    if slash_fx:
        draw = ImageDraw.Draw(canvas)
        sx = pad_w - 30
        sy = int(h * 0.44)
        draw.arc([sx - 34, sy - 28, sx + 12, sy + 28], start=-70, end=80, fill=(255, 225, 165, 210), width=4)
        draw.arc([sx - 30, sy - 22, sx + 8, sy + 22], start=-65, end=75, fill=(255, 250, 230, 235), width=2)

    return canvas


def build_enemy_sheets(name: str) -> None:
    src = Image.open(SPRITES_DIR / f"{name}.png").convert("RGBA")
    is_boss = "boss" in name

    # Walk (4 frames): passada alternada esquerda/direita + bob vertical sutil
    walk_specs = [
        (0, 0, -4, -3, 3, 0, 1.8, 1.0),
        (1, -2, -1, 0, -1, -2, 0.0, 1.03),
        (0, 0, 3, 0, -4, -3, -1.8, 1.0),
        (-1, -2, -1, -2, 0, -1, 0.0, 1.02),
    ]
    walk_frames = [split_articulated_frame(src, *sp) for sp in walk_specs]

    # Attack (4 frames): 0=prepara/recua, 1=bote, 2=impacto + brilho, 3=retorno
    atk_specs = [
        (-7, 2, -2, 0, -4, 0, 5.5 if not is_boss else 4.0, 0.96, False),
        (10, -3, -3, 0, 5, -3, -7.5 if not is_boss else -5.5, 1.14, True),
        (14, -2, -2, 0, 6, -1, -9.0 if not is_boss else -6.5, 1.22, True),
        (3, 0, 0, 0, 2, 0, -2.0, 1.03, False),
    ]
    atk_frames = [split_articulated_frame(src, *sp) for sp in atk_specs]

    fw, fh = walk_frames[0].size
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    walk_sheet = Image.new("RGBA", (fw * 4, fh), (0, 0, 0, 0))
    for i, fr in enumerate(walk_frames):
        walk_sheet.alpha_composite(fr, (i * fw, 0))
    walk_sheet.save(OUT_DIR / f"{name}_walk.png")

    atk_sheet = Image.new("RGBA", (fw * 4, fh), (0, 0, 0, 0))
    for i, fr in enumerate(atk_frames):
        atk_sheet.alpha_composite(fr, (i * fw, 0))
    atk_sheet.save(OUT_DIR / f"{name}_attack.png")
    print(f"Generated {name}: {fw*4}x{fh} walk + attack")


def main() -> None:
    for name in ["zombie_common", "zombie_runner", "zombie_elite", "boss_zombie_elite"]:
        build_enemy_sheets(name)


if __name__ == "__main__":
    main()
