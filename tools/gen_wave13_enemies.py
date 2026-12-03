#!/usr/bin/env python3
"""
Gera os spritesheets HD-2D 4-quadros exclusivos para os 2 arquetipos da Wave 11+:
  - assets/sprites/game2d/zombie_summoner.png + enemies/zombie_summoner_{walk,attack}.png
  - assets/sprites/game2d/zombie_bomber.png   + enemies/zombie_bomber_{walk,attack}.png
Cada folha tem 832x208 (4 quadros de 208x208 com base nos pes em y=198).
"""

from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SPRITES_DIR = ROOT / "lion-harp-game" / "assets" / "sprites" / "game2d"
ENEMIES_DIR = SPRITES_DIR / "enemies"

OUTLINE = (20, 14, 26, 255)


def draw_summoner(action: str, frame_idx: int) -> Image.Image:
    img = Image.new("RGBA", (208, 208), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, base_y = 104, 198
    bob = [0, -4, -1, -4][frame_idx] if action == "walk" else [0, -7, -10, -2][frame_idx]
    sway = [-4, 0, 4, 0][frame_idx] if action == "walk" else 0
    cast = frame_idx in (1, 2) and action == "attack"

    CLOAK_D = (44, 22, 64, 255)
    CLOAK_M = (78, 40, 114, 255)
    TRIM_V = (196, 116, 255, 255)
    GLOW_V = (228, 174, 255, 255)
    BONE = (218, 214, 198, 255)

    body_top = 92 + bob
    pts = [(cx - 26, body_top + 10), (cx + 26, body_top + 10), (cx + 38 + sway, base_y), (cx - 38 + sway, base_y)]
    d.polygon(pts, fill=CLOAK_D, outline=OUTLINE)
    d.line(pts + [pts[0]], fill=OUTLINE, width=3)
    d.polygon([(cx - 14, body_top + 14), (cx + 14, body_top + 14), (cx + 18 + sway, base_y - 6), (cx - 18 + sway, base_y - 6)], fill=CLOAK_M)
    d.line([(cx, body_top + 16), (cx + sway // 2, base_y - 12)], fill=TRIM_V, width=4)

    # Capuz pontudo + chifres rúnicos
    hy = 68 + bob
    d.polygon([(cx - 26, hy + 26), (cx - 24, hy - 14), (cx, hy - 34), (cx + 24, hy - 14), (cx + 26, hy + 26)], fill=CLOAK_M, outline=OUTLINE)
    d.polygon([(cx - 24, hy - 14), (cx - 38, hy - 28), (cx - 18, hy - 20)], fill=BONE, outline=OUTLINE)
    d.polygon([(cx + 24, hy - 14), (cx + 38, hy - 28), (cx + 18, hy - 20)], fill=BONE, outline=OUTLINE)
    d.ellipse([cx - 13, hy - 8, cx + 13, hy + 16], fill=(22, 16, 30, 255))
    d.ellipse([cx - 9, hy - 2, cx - 3, hy + 4], fill=GLOW_V)
    d.ellipse([cx + 3, hy - 2, cx + 9, hy + 4], fill=GLOW_V)

    # Cajado com cranio necromantico
    sx = cx + 34
    lift = -14 if cast else 0
    d.line([(sx, base_y - 8), (sx, 54 + bob + lift)], fill=OUTLINE, width=7)
    d.line([(sx, base_y - 8), (sx, 54 + bob + lift)], fill=(110, 80, 128, 255), width=3)
    d.ellipse([sx - 11, 36 + bob + lift, sx + 11, 58 + bob + lift], fill=BONE, outline=OUTLINE, width=2)
    d.ellipse([sx - 6, 44 + bob + lift, sx + 6, 52 + bob + lift], fill=GLOW_V)
    if cast:
        d.arc([sx - 24, 24 + bob + lift, sx + 24, 72 + bob + lift], start=0, end=360, fill=TRIM_V, width=3)
    return img


def draw_bomber(action: str, frame_idx: int) -> Image.Image:
    img = Image.new("RGBA", (208, 208), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, base_y = 104, 198
    bob = [0, -5, 1, -5][frame_idx] if action == "walk" else [0, -4, -9, -2][frame_idx]
    swell = [0, 3, 6, 2][frame_idx] if action == "attack" else [0, 2, 0, -1][frame_idx]
    step = [-8, 0, 8, 0][frame_idx]

    FLESH_D = (86, 54, 42, 255)
    FLESH_M = (132, 78, 52, 255)
    EMBER_CORE = (255, 138, 42, 255)
    EMBER_HOT = (255, 224, 118, 255)

    # Pernas atarracadas
    d.rounded_rectangle([cx - 24, base_y - 22 + min(0, step // 2), cx - 6, base_y + min(0, step // 2)], radius=5, fill=FLESH_D, outline=OUTLINE, width=3)
    d.rounded_rectangle([cx + 6, base_y - 22 + min(0, -step // 2), cx + 24, base_y + min(0, -step // 2)], radius=5, fill=FLESH_D, outline=OUTLINE, width=3)

    # Corpo inchado de esporo
    by = 136 + bob
    r = 34 + swell
    d.ellipse([cx - r, by - r, cx + r, by + r], fill=FLESH_M, outline=OUTLINE, width=4)
    # Pustulas incandescentes
    for px, py, pr in [(-18, -12, 12), (14, -14, 14), (-4, 8, 13), (20, 8, 10)]:
        d.ellipse([cx + px - pr - swell // 2, by + py - pr - swell // 2, cx + px + pr + swell // 2, by + py + pr + swell // 2], fill=EMBER_CORE, outline=OUTLINE, width=2)
        d.ellipse([cx + px - pr // 2, by + py - pr // 2, cx + px + pr // 2, by + py + pr // 2], fill=EMBER_HOT)

    # Cabeca curvada a frente
    hx, hy = cx, by - 26
    d.ellipse([hx - 18, hy - 16, hx + 18, hy + 16], fill=FLESH_D, outline=OUTLINE, width=3)
    d.ellipse([hx - 9, hy - 4, hx - 3, hy + 2], fill=EMBER_HOT)
    d.ellipse([hx + 3, hy - 4, hx + 9, hy + 2], fill=EMBER_HOT)
    return img


def main() -> None:
    ENEMIES_DIR.mkdir(parents=True, exist_ok=True)
    for eid, fn in [("summoner", draw_summoner), ("bomber", draw_bomber)]:
        portrait = fn("walk", 0).crop((36, 30, 172, 202))
        portrait.save(SPRITES_DIR / f"zombie_{eid}.png")
        for action in ("walk", "attack"):
            sheet = Image.new("RGBA", (208 * 4, 208), (0, 0, 0, 0))
            for i in range(4):
                sheet.alpha_composite(fn(action, i), (i * 208, 0))
            sheet.save(ENEMIES_DIR / f"zombie_{eid}_{action}.png")
    print("Generated bespoke 4-frame spritesheets for zombie_summoner and zombie_bomber.")


if __name__ == "__main__":
    main()
