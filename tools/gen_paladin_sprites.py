#!/usr/bin/env python3
"""
Gera os sprites HD-2D de Aldric, o Paladino (4o heroi jogavel sobre HeroBase):
  - assets/sprites/game2d/paladin.png (retrato/idle)
  - assets/sprites/game2d/paladin/{walk,attack}_{down,up,side}.png (4 quadros 208x208 = 832x208)
  - assets/sprites/game2d/{weapon_mace,weapon_hammer}.png (icones)
  (tambem garante assets/sprites/game2d/weapon_spear.png caso falte)
"""

from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SPRITES_DIR = ROOT / "lion-harp-game" / "assets" / "sprites" / "game2d"
PALADIN_DIR = SPRITES_DIR / "paladin"

OUTLINE = (20, 18, 28, 255)
ARMOR_STEEL = (196, 206, 224, 255)
ARMOR_DARK = (108, 122, 148, 255)
ARMOR_LIGHT = (238, 244, 255, 255)
GOLD_MID = (232, 186, 68, 255)
GOLD_BRIGHT = (255, 224, 124, 255)
GOLD_DARK = (158, 112, 32, 255)
TABARD_WHITE = (242, 238, 226, 255)
TABARD_ROYAL = (56, 86, 158, 255)
CLOAK_CRIMSON = (156, 40, 48, 255)
SKIN = (232, 194, 162, 255)
HAIR_SILVER = (208, 214, 226, 255)
EYE_GOLD = (255, 218, 86, 255)
WOOD_HAFT = (116, 74, 42, 255)


def draw_aldric_frame(direction: str, action: str, frame_idx: int) -> Image.Image:
    w, h = 208, 208
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    cx = 104
    base_y = 200  # Alinha pes com CharacterRig2D fallback offset (-fh/2)
    bob = 0
    step_l = 0
    step_r = 0
    lunge = 0
    slam_vis = False

    if action == "walk":
        bob = [0, -3, 0, -3][frame_idx]
        step_l = [-6, 0, 6, 0][frame_idx]
        step_r = [6, 0, -6, 0][frame_idx]
    elif action == "attack":
        bob = [2, -5, -2, 0][frame_idx]
        lunge = [-5, 14, 20, 4][frame_idx]
        slam_vis = frame_idx in (1, 2)

    # Grevas blindadas
    if direction == "side":
        bx_l = cx - 10 + int(step_l * 1.15)
        bx_r = cx + 10 + int(step_r * 1.15)
        draw.rounded_rectangle([bx_l - 9, base_y - 18, bx_l + 9, base_y], radius=4, fill=ARMOR_DARK, outline=OUTLINE, width=3)
        draw.rounded_rectangle([bx_r - 9, base_y - 18, bx_r + 9, base_y], radius=4, fill=ARMOR_STEEL, outline=OUTLINE, width=3)
    else:
        draw.rounded_rectangle([cx - 22, base_y - 18 + min(0, step_l // 2), cx - 5, base_y + min(0, step_l // 2)], radius=4, fill=ARMOR_STEEL, outline=OUTLINE, width=3)
        draw.rounded_rectangle([cx + 5, base_y - 18 + min(0, step_r // 2), cx + 22, base_y + min(0, step_r // 2)], radius=4, fill=ARMOR_STEEL, outline=OUTLINE, width=3)

    lean_x = int(lunge * 0.45) if direction == "side" else 0
    body_top = 102 + bob
    body_bot = base_y - 14

    # Manto carmesim + dourado nas costas
    cape_pts = [
        (cx - 28 + lean_x // 2, body_top + 6),
        (cx + 28 + lean_x // 2, body_top + 6),
        (cx + 34 - lean_x // 3, body_bot + 2),
        (cx - 34 - lean_x // 3, body_bot + 2),
    ]
    draw.polygon(cape_pts, fill=CLOAK_CRIMSON, outline=OUTLINE)
    draw.line(cape_pts + [cape_pts[0]], fill=OUTLINE, width=3)

    # Armadura peitoral + tabardo branco-real
    draw.rounded_rectangle([cx - 25 + lean_x, body_top, cx + 25 + lean_x, body_bot - 4], radius=7, fill=ARMOR_STEEL, outline=OUTLINE, width=3)
    draw.rectangle([cx - 12 + lean_x, body_top + 4, cx + 12 + lean_x, body_bot - 4], fill=TABARD_WHITE, outline=OUTLINE, width=2)
    # Cruz solar no tabardo
    if direction != "up":
        draw.rectangle([cx - 3 + lean_x, body_top + 14, cx + 3 + lean_x, body_bot - 14], fill=GOLD_MID)
        draw.rectangle([cx - 9 + lean_x, body_top + 24, cx + 9 + lean_x, body_top + 30], fill=GOLD_MID)

    # Ombreiras douradas de Bastião
    for s in (-1, 1):
        ox = cx + lean_x + s * 26
        oy = body_top + 6
        draw.ellipse([ox - 13, oy - 10, ox + 13, oy + 12], fill=GOLD_MID, outline=OUTLINE, width=3)
        draw.arc([ox - 10, oy - 7, ox + 10, oy + 8], start=200, end=340, fill=GOLD_BRIGHT, width=3)

    # Elmo aberto + Pluma / Coroa solar
    hx = cx + lean_x
    hy = 74 + bob
    draw.rounded_rectangle([hx - 20, hy - 22, hx + 20, hy + 20], radius=12, fill=ARMOR_STEEL, outline=OUTLINE, width=3)
    draw.polygon([(hx - 8, hy - 22), (hx, hy - 36), (hx + 8, hy - 22)], fill=GOLD_BRIGHT, outline=OUTLINE)
    if direction == "up":
        draw.rounded_rectangle([hx - 16, hy - 14, hx + 16, hy + 16], radius=8, fill=ARMOR_DARK)
    elif direction == "side":
        draw.rectangle([hx + 2, hy - 8, hx + 18, hy + 12], fill=SKIN, outline=OUTLINE, width=2)
        draw.ellipse([hx + 10, hy - 3, hx + 15, hy + 2], fill=EYE_GOLD)
        draw.polygon([(hx - 20, hy - 4), (hx + 18, hy - 10), (hx + 18, hy - 4)], fill=GOLD_MID, outline=OUTLINE)
    else:
        draw.rectangle([hx - 12, hy - 8, hx + 12, hy + 12], fill=SKIN, outline=OUTLINE, width=2)
        draw.ellipse([hx - 8, hy - 2, hx - 3, hy + 3], fill=EYE_GOLD)
        draw.ellipse([hx + 3, hy - 2, hx + 8, hy + 3], fill=EYE_GOLD)
        draw.line([(hx - 18, hy - 10), (hx + 18, hy - 10)], fill=GOLD_MID, width=4)

    # Escudo Torre dourado no braco esquerdo + Maça Sagrada no direito
    if direction == "side":
        # Maça estendida para frente
        mx0 = hx + 18 + lunge
        my0 = body_top + 18
        draw.line([(mx0 - 12, my0 + 10), (mx0 + 22, my0 - 12)], fill=WOOD_HAFT, width=6)
        draw.ellipse([mx0 + 14, my0 - 24, mx0 + 34, my0 - 4], fill=GOLD_MID, outline=OUTLINE, width=3)
        draw.ellipse([mx0 + 18, my0 - 20, mx0 + 26, my0 - 12], fill=GOLD_BRIGHT)
        # Escudo torre na frente do ombro
        sx0 = hx + 4
        sy0 = body_top + 10
        draw.rounded_rectangle([sx0 - 10, sy0, sx0 + 10, sy0 + 46], radius=6, fill=TABARD_ROYAL, outline=GOLD_BRIGHT, width=4)
    else:
        # Escudo a esquerda
        sx0 = cx - 32
        sy0 = body_top + 12
        draw.polygon([(sx0 - 12, sy0), (sx0 + 12, sy0), (sx0 + 10, sy0 + 36), (sx0, sy0 + 48), (sx0 - 10, sy0 + 36)], fill=TABARD_ROYAL, outline=GOLD_MID)
        draw.line([(sx0, sy0 + 6), (sx0, sy0 + 40)], fill=GOLD_BRIGHT, width=3)
        # Maça a direita
        mx0 = cx + 32
        my0 = body_top + 22 + (lunge if direction == "down" else -lunge)
        draw.line([(mx0 - 4, my0 + 10), (mx0 + 6, my0 - 18)], fill=WOOD_HAFT, width=5)
        draw.ellipse([mx0 - 2, my0 - 30, mx0 + 16, my0 - 12], fill=GOLD_MID, outline=OUTLINE, width=3)

    if slam_vis:
        sx = (hx + 34 + lunge) if direction == "side" else cx
        sy = body_top + (26 if direction != "up" else -12)
        draw.arc([sx - 38, sy - 30, sx + 38, sy + 30], start=-60, end=100, fill=(255, 232, 130, 230), width=5)

    return img


def build_paladin_weapon_icons() -> None:
    # 1. Maça Sagrada (56x56)
    mace = Image.new("RGBA", (56, 56), (0, 0, 0, 0))
    d = ImageDraw.Draw(mace)
    d.line([(10, 46), (38, 18)], fill=OUTLINE, width=9)
    d.line([(10, 46), (38, 18)], fill=WOOD_HAFT, width=5)
    d.ellipse([28, 6, 50, 28], fill=GOLD_MID, outline=OUTLINE, width=3)
    d.polygon([(39, 2), (43, 8), (35, 8)], fill=GOLD_BRIGHT, outline=OUTLINE)
    d.polygon([(52, 17), (46, 21), (46, 13)], fill=GOLD_BRIGHT, outline=OUTLINE)
    d.ellipse([33, 11, 41, 19], fill=GOLD_BRIGHT)
    mace.save(SPRITES_DIR / "weapon_mace.png")

    # 2. Martelo da Aurora (64x56)
    ham = Image.new("RGBA", (64, 56), (0, 0, 0, 0))
    d2 = ImageDraw.Draw(ham)
    d2.line([(12, 48), (44, 16)], fill=OUTLINE, width=9)
    d2.line([(12, 48), (44, 16)], fill=WOOD_HAFT, width=5)
    d2.polygon([(26, 10), (42, 4), (58, 22), (44, 34), (24, 18)], fill=ARMOR_STEEL, outline=OUTLINE)
    d2.line([(28, 12), (54, 24)], fill=GOLD_BRIGHT, width=4)
    d2.rounded_rectangle([34, 8, 52, 26], radius=4, fill=GOLD_MID, outline=OUTLINE, width=2)
    ham.save(SPRITES_DIR / "weapon_hammer.png")

    # 3. Garante weapon_spear.png caso nao exista ainda
    spear_path = SPRITES_DIR / "weapon_spear.png"
    if not spear_path.exists():
        sp = Image.new("RGBA", (64, 48), (0, 0, 0, 0))
        d3 = ImageDraw.Draw(sp)
        d3.line([(6, 40), (48, 12)], fill=OUTLINE, width=7)
        d3.line([(6, 40), (48, 12)], fill=WOOD_HAFT, width=4)
        d3.polygon([(42, 10), (60, 4), (50, 22)], fill=ARMOR_LIGHT, outline=OUTLINE)
        d3.ellipse([36, 12, 44, 20], fill=GOLD_BRIGHT)
        sp.save(spear_path)


def main() -> None:
    PALADIN_DIR.mkdir(parents=True, exist_ok=True)
    portrait_full = draw_aldric_frame("down", "walk", 0)
    portrait_crop = portrait_full.crop((40, 30, 168, 202))
    portrait_crop.save(SPRITES_DIR / "paladin.png")

    for action in ("walk", "attack"):
        for direction in ("down", "up", "side"):
            sheet = Image.new("RGBA", (208 * 4, 208), (0, 0, 0, 0))
            for i in range(4):
                fr = draw_aldric_frame(direction, action, i)
                sheet.alpha_composite(fr, (i * 208, 0))
            sheet.save(PALADIN_DIR / f"{action}_{direction}.png")

    build_paladin_weapon_icons()
    print("Generated paladin portrait, 6 sheets (832x208) and weapon_mace/hammer icons.")


if __name__ == "__main__":
    main()
