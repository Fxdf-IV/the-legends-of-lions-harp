#!/usr/bin/env python3
"""
Gera os sprites HD-2D de Elara, a Cleriga / Oraculo de Luz (5o heroi jogavel do GDD):
  - assets/sprites/game2d/cleric.png (retrato/idle)
  - assets/sprites/game2d/cleric/{walk,attack}_{down,up,side}.png (4 quadros 208x208 = 832x208)
  - assets/sprites/game2d/{weapon_censer,weapon_holy_bolt}.png (icones)
"""

from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SPRITES_DIR = ROOT / "lion-harp-game" / "assets" / "sprites" / "game2d"
CLERIC_DIR = SPRITES_DIR / "cleric"

OUTLINE = (22, 18, 30, 255)
ROBE_WHITE = (242, 240, 234, 255)
ROBE_SHADOW = (198, 202, 218, 255)
STOLE_GOLD = (238, 192, 68, 255)
STOLE_CYAN = (108, 216, 242, 255)
HALO_BRIGHT = (255, 240, 148, 255)
SKIN = (236, 198, 168, 255)
HAIR_PLAT = (232, 224, 204, 255)
EYE_SOLAR = (255, 224, 96, 255)
WOOD = (122, 78, 46, 255)


def draw_elara_frame(direction: str, action: str, frame_idx: int) -> Image.Image:
    w, h = 208, 208
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    cx = 104
    base_y = 200  # Alinha pes com CharacterRig2D fallback offset (-fh/2)
    bob = 0
    step_l = 0
    step_r = 0
    cast_lift = 0
    radiance = False

    if action == "walk":
        bob = [0, -3, 0, -3][frame_idx]
        step_l = [-6, 0, 6, 0][frame_idx]
        step_r = [6, 0, -6, 0][frame_idx]
    elif action == "attack":
        bob = [1, -6, -4, 0][frame_idx]
        cast_lift = [0, -14, -18, -4][frame_idx]
        radiance = frame_idx in (1, 2)

    # Aureola solar sagrada atras da cabeca
    hx = cx
    hy = 76 + bob
    draw.arc([hx - 24, hy - 34, hx + 24, hy + 14], start=170, end=370, fill=STOLE_GOLD, width=4)
    draw.arc([hx - 21, hy - 31, hx + 21, hy + 11], start=180, end=360, fill=HALO_BRIGHT, width=2)

    # Sandalias / pes sob a tunica
    draw.rounded_rectangle([cx - 18 + step_l // 2, base_y - 12, cx - 4 + step_l // 2, base_y], radius=3, fill=STOLE_GOLD, outline=OUTLINE, width=2)
    draw.rounded_rectangle([cx + 4 + step_r // 2, base_y - 12, cx + 18 + step_r // 2, base_y], radius=3, fill=STOLE_GOLD, outline=OUTLINE, width=2)

    # Batina branca com estola dourada + ciano
    body_top = 102 + bob
    body_bot = base_y - 8
    sway = step_l // 2
    robe_pts = [
        (cx - 22, body_top + 2),
        (cx + 22, body_top + 2),
        (cx + 30 + sway, body_bot),
        (cx - 30 + sway, body_bot),
    ]
    draw.polygon(robe_pts, fill=ROBE_WHITE, outline=OUTLINE)
    draw.line(robe_pts + [robe_pts[0]], fill=OUTLINE, width=3)
    # Sombreamento lateral
    draw.polygon([(cx + 10, body_top + 6), (cx + 22, body_top + 4), (cx + 29 + sway, body_bot - 2), (cx + 12, body_bot - 2)], fill=ROBE_SHADOW)

    if direction != "up":
        draw.rectangle([cx - 6, body_top + 4, cx + 6, body_bot - 4], fill=STOLE_GOLD, outline=OUTLINE, width=2)
        draw.line([(cx - 18, body_top + 22), (cx + 18, body_top + 22)], fill=STOLE_CYAN, width=4)

    # Cabeca + Capuz/Veu leve
    draw.ellipse([hx - 18, hy - 20, hx + 18, hy + 18], fill=HAIR_PLAT, outline=OUTLINE, width=3)
    if direction == "up":
        draw.ellipse([hx - 15, hy - 15, hx + 15, hy + 15], fill=ROBE_SHADOW)
    elif direction == "side":
        draw.ellipse([hx - 4, hy - 12, hx + 16, hy + 12], fill=SKIN, outline=OUTLINE, width=2)
        draw.ellipse([hx + 8, hy - 4, hx + 13, hy + 2], fill=EYE_SOLAR)
    else:
        draw.ellipse([hx - 13, hy - 12, hx + 13, hy + 12], fill=SKIN, outline=OUTLINE, width=2)
        draw.ellipse([hx - 8, hy - 3, hx - 3, hy + 2], fill=EYE_SOLAR)
        draw.ellipse([hx + 3, hy - 3, hx + 8, hy + 2], fill=EYE_SOLAR)
    # Tiara solar
    draw.polygon([(hx - 7, hy - 14), (hx, hy - 22), (hx + 7, hy - 14)], fill=STOLE_GOLD, outline=OUTLINE)

    # Turibulo / Cetro radiante
    staff_x = (hx + 26) if direction != "side" else (hx + 22)
    staff_y = body_top + 14 + cast_lift
    draw.line([(staff_x, staff_y + 42), (staff_x, staff_y - 16)], fill=OUTLINE, width=6)
    draw.line([(staff_x, staff_y + 42), (staff_x, staff_y - 16)], fill=STOLE_GOLD, width=3)
    draw.ellipse([staff_x - 10, staff_y - 28, staff_x + 10, staff_y - 8], fill=HALO_BRIGHT, outline=OUTLINE, width=2)

    if radiance:
        draw.ellipse([staff_x - 18, staff_y - 36, staff_x + 18, staff_y], outline=HALO_BRIGHT, width=3)
        draw.arc([cx - 38, body_top - 22, cx + 38, body_top + 38], start=190, end=350, fill=(255, 244, 170, 225), width=4)

    return img


def build_cleric_weapon_icons() -> None:
    # 1. Turibulo / Chama Sagrada (56x56)
    cen = Image.new("RGBA", (56, 56), (0, 0, 0, 0))
    d = ImageDraw.Draw(cen)
    d.line([(28, 6), (28, 22)], fill=OUTLINE, width=4)
    d.ellipse([14, 20, 42, 46], fill=STOLE_GOLD, outline=OUTLINE, width=3)
    d.polygon([(22, 24), (28, 12), (34, 24)], fill=HALO_BRIGHT, outline=OUTLINE)
    d.ellipse([22, 28, 34, 38], fill=(255, 198, 72, 255))
    cen.save(SPRITES_DIR / "weapon_censer.png")

    # 2. Raio Guiado (56x56)
    hb = Image.new("RGBA", (56, 56), (0, 0, 0, 0))
    d2 = ImageDraw.Draw(hb)
    d2.line([(10, 46), (38, 18)], fill=OUTLINE, width=7)
    d2.line([(10, 46), (38, 18)], fill=STOLE_CYAN, width=3)
    d2.polygon([(28, 8), (48, 8), (48, 28), (36, 20)], fill=HALO_BRIGHT, outline=OUTLINE)
    d2.ellipse([34, 14, 44, 24], fill=ROBE_WHITE)
    hb.save(SPRITES_DIR / "weapon_holy_bolt.png")


def main() -> None:
    CLERIC_DIR.mkdir(parents=True, exist_ok=True)
    portrait_full = draw_elara_frame("down", "walk", 0)
    portrait_crop = portrait_full.crop((42, 30, 166, 202))
    portrait_crop.save(SPRITES_DIR / "cleric.png")

    for action in ("walk", "attack"):
        for direction in ("down", "up", "side"):
            sheet = Image.new("RGBA", (208 * 4, 208), (0, 0, 0, 0))
            for i in range(4):
                fr = draw_elara_frame(direction, action, i)
                sheet.alpha_composite(fr, (i * 208, 0))
            sheet.save(CLERIC_DIR / f"{action}_{direction}.png")

    build_cleric_weapon_icons()
    print("Generated cleric portrait, 6 sheets (832x208) and weapon_censer/holy_bolt icons.")


if __name__ == "__main__":
    main()
