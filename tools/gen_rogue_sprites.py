#!/usr/bin/env python3
"""
Gera os sprites HD-2D de Kael, o Rogue (3o heroi jogavel sobre HeroBase):
  - assets/sprites/game2d/rogue.png (retrato/idle)
  - assets/sprites/game2d/rogue/{walk,attack}_{down,up,side}.png (4 quadros 208x208 = 832x208)
  - assets/sprites/game2d/{weapon_dagger,weapon_bow,weapon_crossbow}.png (icones)
"""

from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SPRITES_DIR = ROOT / "lion-harp-game" / "assets" / "sprites" / "game2d"
ROGUE_DIR = SPRITES_DIR / "rogue"

OUTLINE = (18, 16, 26, 255)
CLOAK_DARK = (34, 30, 44, 255)
CLOAK_MID = (58, 48, 72, 255)
SCARF_RED = (168, 42, 52, 255)
SCARF_LIGHT = (218, 68, 76, 255)
LEATHER = (78, 52, 38, 255)
SKIN = (232, 196, 166, 255)
EYE = (118, 245, 168, 255)
BLADE = (218, 232, 246, 255)
BLADE_EDGE = (255, 255, 255, 255)
BOOT = (32, 28, 36, 255)


def draw_kael_frame(direction: str, action: str, frame_idx: int) -> Image.Image:
    w, h = 208, 208
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    cx = 104
    base_y = 200
    bob = 0
    step_l = 0
    step_r = 0
    lunge = 0
    slash_vis = False

    if action == "walk":
        bob = [0, -4, 0, -4][frame_idx]
        step_l = [-8, 0, 8, 0][frame_idx]
        step_r = [8, 0, -8, 0][frame_idx]
    elif action == "attack":
        bob = [2, -6, -3, 0][frame_idx]
        lunge = [-6, 18, 24, 6][frame_idx]
        slash_vis = frame_idx in (1, 2)

    # Botas ageis
    if direction == "side":
        bx_l = cx - 10 + int(step_l * 1.25)
        bx_r = cx + 8 + int(step_r * 1.25)
        draw.rounded_rectangle([bx_l - 8, base_y - 16, bx_l + 8, base_y], radius=4, fill=BOOT, outline=OUTLINE, width=3)
        draw.rounded_rectangle([bx_r - 8, base_y - 16, bx_r + 8, base_y], radius=4, fill=BOOT, outline=OUTLINE, width=3)
    else:
        draw.rounded_rectangle([cx - 20, base_y - 16 + min(0, step_l // 2), cx - 5, base_y + min(0, step_l // 2)], radius=4, fill=BOOT, outline=OUTLINE, width=3)
        draw.rounded_rectangle([cx + 5, base_y - 16 + min(0, step_r // 2), cx + 20, base_y + min(0, step_r // 2)], radius=4, fill=BOOT, outline=OUTLINE, width=3)

    # Capa esvoacante atras + Tunica de couro
    lean_x = int(lunge * 0.5) if direction == "side" else 0
    body_top = 108 + bob
    body_bot = base_y - 14
    cape_pts = [
        (cx - 24 + lean_x // 2, body_top + 10),
        (cx + 22 + lean_x // 2, body_top + 10),
        (cx + 30 - lean_x // 2, body_bot + 2),
        (cx - 32 - lean_x // 2, body_bot + 2),
    ]
    draw.polygon(cape_pts, fill=CLOAK_DARK, outline=OUTLINE)
    draw.line(cape_pts + [cape_pts[0]], fill=OUTLINE, width=3)

    # Peitoral
    draw.rounded_rectangle([cx - 20 + lean_x, body_top, cx + 20 + lean_x, body_bot - 6], radius=6, fill=LEATHER, outline=OUTLINE, width=3)
    # Echarpe carmesim no pescoco/ombros
    draw.polygon([
        (cx - 24 + lean_x, body_top - 2),
        (cx + 24 + lean_x, body_top - 2),
        (cx + 18 + lean_x, body_top + 18),
        (cx - 18 + lean_x, body_top + 18),
    ], fill=SCARF_RED, outline=OUTLINE)
    draw.line([(cx - 18 + lean_x, body_top + 6), (cx + 18 + lean_x, body_top + 6)], fill=SCARF_LIGHT, width=3)

    # Capuz + Mascara
    hx = cx + lean_x
    hy = 78 + bob
    draw.polygon([
        (hx - 24, hy + 24),
        (hx - 24, hy - 10),
        (hx, hy - 30),
        (hx + 24, hy - 10),
        (hx + 24, hy + 24),
    ], fill=CLOAK_MID, outline=OUTLINE)
    draw.line([(hx - 24, hy + 24), (hx - 24, hy - 10), (hx, hy - 30), (hx + 24, hy - 10), (hx + 24, hy + 24)], fill=OUTLINE, width=4)

    if direction == "up":
        draw.polygon([(hx - 14, hy - 8), (hx, hy - 22), (hx + 14, hy - 8), (hx + 12, hy + 18), (hx - 12, hy + 18)], fill=CLOAK_DARK)
    elif direction == "side":
        draw.ellipse([hx - 6, hy - 12, hx + 18, hy + 16], fill=SKIN, outline=OUTLINE, width=3)
        draw.polygon([(hx - 4, hy + 2), (hx + 18, hy + 2), (hx + 16, hy + 18), (hx - 4, hy + 18)], fill=SCARF_RED, outline=OUTLINE)
        draw.ellipse([hx + 8, hy - 4, hx + 14, hy + 2], fill=EYE)
    else:
        draw.ellipse([hx - 14, hy - 12, hx + 14, hy + 16], fill=SKIN, outline=OUTLINE, width=3)
        draw.polygon([(hx - 15, hy + 2), (hx + 15, hy + 2), (hx + 13, hy + 18), (hx - 13, hy + 18)], fill=SCARF_RED, outline=OUTLINE)
        draw.ellipse([hx - 8, hy - 4, hx - 3, hy + 2], fill=EYE)
        draw.ellipse([hx + 3, hy - 4, hx + 8, hy + 2], fill=EYE)

    # Adagas gemeas + lampejo no ataque
    if direction == "side":
        dx0 = hx + 14 + lunge
        dy0 = body_top + 22
        draw.polygon([(dx0, dy0), (dx0 + 28, dy0 - 6), (dx0 + 8, dy0 + 6)], fill=BLADE, outline=OUTLINE)
        draw.line([(dx0 + 2, dy0), (dx0 + 26, dy0 - 5)], fill=BLADE_EDGE, width=2)
    else:
        for side in (-1, 1):
            dx0 = hx + side * 26
            dy0 = body_top + 24 + (8 if direction == "down" else -8)
            ext = lunge if action == "attack" else 0
            draw.polygon([(dx0, dy0), (dx0 + side * (16 + ext // 2), dy0 + (12 if direction == "down" else -14)), (dx0 + side * 6, dy0 - 4)], fill=BLADE, outline=OUTLINE)

    if slash_vis:
        sx = (hx + 34 + lunge) if direction == "side" else cx
        sy = body_top + (20 if direction != "up" else -10)
        draw.arc([sx - 32, sy - 26, sx + 32, sy + 26], start=-70, end=80, fill=(220, 255, 235, 220), width=4)

    return img


def build_rogue_weapon_icons() -> None:
    # 1. Adagas Duplas (64x48)
    dag = Image.new("RGBA", (64, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(dag)
    for ox, oy, ang_y in [(6, 26, -12), (20, 34, -14)]:
        d.polygon([(ox, oy), (ox + 34, oy + ang_y), (ox + 12, oy + 6)], fill=BLADE, outline=OUTLINE)
        d.line([(ox + 4, oy), (ox + 31, oy + ang_y + 1)], fill=BLADE_EDGE, width=2)
        d.line([(ox - 4, oy + 3), (ox + 4, oy)], fill=SCARF_RED, width=5)
    dag.save(SPRITES_DIR / "weapon_dagger.png")

    # 2. Arco Curto (56x56)
    bow = Image.new("RGBA", (56, 56), (0, 0, 0, 0))
    d2 = ImageDraw.Draw(bow)
    d2.arc([12, 6, 46, 50], start=270, end=90, fill=OUTLINE, width=8)
    d2.arc([14, 8, 44, 48], start=270, end=90, fill=(148, 96, 54, 255), width=4)
    d2.line([(28, 8), (28, 48)], fill=(230, 230, 240, 255), width=2)
    d2.line([(16, 28), (48, 28)], fill=BLADE, width=3)
    d2.polygon([(46, 23), (53, 28), (46, 33)], fill=BLADE_EDGE, outline=OUTLINE)
    bow.save(SPRITES_DIR / "weapon_bow.png")

    # 3. Besta Pesada (64x48)
    xb = Image.new("RGBA", (64, 48), (0, 0, 0, 0))
    d3 = ImageDraw.Draw(xb)
    d3.line([(10, 24), (54, 24)], fill=OUTLINE, width=9)
    d3.line([(10, 24), (54, 24)], fill=LEATHER, width=5)
    d3.arc([28, 6, 56, 42], start=260, end=100, fill=OUTLINE, width=7)
    d3.arc([30, 8, 54, 40], start=260, end=100, fill=(142, 152, 168, 255), width=3)
    d3.line([(36, 8), (22, 24), (36, 40)], fill=(230, 235, 245, 255), width=2)
    xb.save(SPRITES_DIR / "weapon_crossbow.png")


def main() -> None:
    ROGUE_DIR.mkdir(parents=True, exist_ok=True)
    portrait_full = draw_kael_frame("down", "walk", 0)
    portrait_crop = portrait_full.crop((44, 34, 172, 204))
    portrait_crop.save(SPRITES_DIR / "rogue.png")

    for action in ("walk", "attack"):
        for direction in ("down", "up", "side"):
            sheet = Image.new("RGBA", (208 * 4, 208), (0, 0, 0, 0))
            for i in range(4):
                fr = draw_kael_frame(direction, action, i)
                sheet.alpha_composite(fr, (i * 208, 0))
            sheet.save(ROGUE_DIR / f"{action}_{direction}.png")

    build_rogue_weapon_icons()
    print("Generated rogue portrait, 6 sheets (832x208) and 3 rogue weapon icons.")


if __name__ == "__main__":
    main()
