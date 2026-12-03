#!/usr/bin/env python3
"""
Gera os sprites HD-2D de Lyra, a Arcanista (2o heroi jogavel sobre HeroBase):
  - assets/sprites/game2d/mage.png (retrato/idle)
  - assets/sprites/game2d/mage/{walk,attack}_{down,up,side}.png (4 quadros 208x208 cada = 832x208)
  - assets/sprites/game2d/{weapon_staff,weapon_tome,weapon_orb}.png (icones de armas arcanas)
"""

from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SPRITES_DIR = ROOT / "lion-harp-game" / "assets" / "sprites" / "game2d"
MAGE_DIR = SPRITES_DIR / "mage"

# Paleta HD-2D da Arcanista Lyra
OUTLINE = (24, 18, 36, 255)
CLOAK_DARK = (38, 42, 92, 255)
CLOAK_MID = (58, 68, 138, 255)
CLOAK_LIGHT = (92, 110, 188, 255)
GOLD_DARK = (166, 118, 42, 255)
GOLD_LIGHT = (238, 198, 96, 255)
SKIN = (242, 206, 178, 255)
SKIN_SHAD = (204, 158, 132, 255)
HAIR = (212, 224, 246, 255)
EYE = (72, 232, 255, 255)
STAFF_WOOD = (98, 62, 42, 255)
STAFF_WOOD_L = (138, 92, 60, 255)
GEM_CORE = (145, 245, 255, 255)
GEM_EDGE = (56, 165, 238, 255)
BOOT = (44, 34, 52, 255)


def draw_lyra_frame(direction: str, action: str, frame_idx: int) -> Image.Image:
    """Desenha um quadro 208x208 (escala sprite 0.5 -> ~104px na arena), pes em y=200."""
    w, h = 208, 208
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    cx = 104
    base_y = 200

    bob = 0
    step_l = 0
    step_r = 0
    cast_fwd = 0
    staff_tilt = 0
    glow_r = 0

    if action == "walk":
        bob = [0, -5, 0, -5][frame_idx]
        step_l = [-7, 0, 7, 0][frame_idx]
        step_r = [7, 0, -7, 0][frame_idx]
    elif action == "attack":
        bob = [2, -6, -4, 0][frame_idx]
        cast_fwd = [-6, 14, 18, 5][frame_idx]
        staff_tilt = [-10, 16, 22, 6][frame_idx]
        glow_r = [4, 13, 18, 7][frame_idx]

    # Botas
    if direction == "side":
        bx_l = cx - 10 + int(step_l * 1.2)
        bx_r = cx + 6 + int(step_r * 1.2)
        draw.rounded_rectangle([bx_l - 8, base_y - 16, bx_l + 8, base_y], radius=4, fill=BOOT, outline=OUTLINE, width=3)
        draw.rounded_rectangle([bx_r - 8, base_y - 16, bx_r + 8, base_y], radius=4, fill=BOOT, outline=OUTLINE, width=3)
    else:
        draw.rounded_rectangle([cx - 22, base_y - 16 + min(0, step_l // 2), cx - 6, base_y + min(0, step_l // 2)], radius=4, fill=BOOT, outline=OUTLINE, width=3)
        draw.rounded_rectangle([cx + 6, base_y - 16 + min(0, step_r // 2), cx + 22, base_y + min(0, step_r // 2)], radius=4, fill=BOOT, outline=OUTLINE, width=3)

    # Manto (corpo principal com sombra & dobra dourada)
    robe_top = 104 + bob
    robe_bot = base_y - 10
    lean_x = int(cast_fwd * 0.45) if direction == "side" else 0
    robe_pts = [
        (cx - 22 + lean_x, robe_top + 12),
        (cx + 22 + lean_x, robe_top + 12),
        (cx + 34 + lean_x // 2, robe_bot),
        (cx - 34 + lean_x // 2, robe_bot),
    ]
    draw.polygon(robe_pts, fill=CLOAK_MID, outline=OUTLINE)
    draw.line(robe_pts + [robe_pts[0]], fill=OUTLINE, width=4)
    # Faixa frontal / lateral e borda dourada
    if direction == "side":
        draw.polygon([(cx + lean_x, robe_top + 14), (cx + 20 + lean_x, robe_top + 14), (cx + 28, robe_bot - 4), (cx + 4, robe_bot - 4)], fill=CLOAK_LIGHT)
    else:
        draw.polygon([(cx - 10, robe_top + 16), (cx + 10, robe_top + 16), (cx + 16, robe_bot - 4), (cx - 16, robe_bot - 4)], fill=CLOAK_LIGHT)
    draw.line([(cx - 32 + lean_x // 2, robe_bot - 6), (cx + 32 + lean_x // 2, robe_bot - 6)], fill=GOLD_LIGHT, width=4)
    # Cinto dourado
    draw.rectangle([cx - 22 + lean_x, robe_top + 30, cx + 22 + lean_x, robe_top + 38], fill=GOLD_DARK, outline=OUTLINE, width=2)
    draw.rectangle([cx - 5 + lean_x, robe_top + 28, cx + 5 + lean_x, robe_top + 40], fill=GOLD_LIGHT, outline=OUTLINE, width=2)

    # Capuz e Cabeça
    hx = cx + lean_x
    hy = 76 + bob
    # Capuz externo
    draw.polygon([
        (hx - 26, hy + 28),
        (hx - 28, hy - 8),
        (hx - 10, hy - 34),
        (hx + 12, hy - 32),
        (hx + 28, hy - 6),
        (hx + 26, hy + 28),
    ], fill=CLOAK_MID, outline=OUTLINE)
    draw.line([
        (hx - 26, hy + 28), (hx - 28, hy - 8), (hx - 10, hy - 34),
        (hx + 12, hy - 32), (hx + 28, hy - 6), (hx + 26, hy + 28),
    ], fill=OUTLINE, width=4)
    draw.arc([hx - 24, hy - 28, hx + 24, hy + 20], start=200, end=340, fill=GOLD_LIGHT, width=3)

    if direction == "up":
        # Costas do capuz e mechas prateadas
        draw.polygon([(hx - 18, hy - 14), (hx, hy - 26), (hx + 18, hy - 14), (hx + 16, hy + 22), (hx - 16, hy + 22)], fill=CLOAK_DARK)
        draw.line([(hx - 10, hy + 20), (hx + 10, hy + 20)], fill=GOLD_DARK, width=3)
    elif direction == "side":
        # Rosto de perfil voltado para +X (padrão CharacterRig2D side = RIGHT)
        draw.ellipse([hx - 10, hy - 14, hx + 20, hy + 18], fill=SKIN, outline=OUTLINE, width=3)
        draw.polygon([(hx - 18, hy - 10), (hx + 4, hy - 22), (hx + 8, hy - 4), (hx - 14, hy + 16)], fill=HAIR, outline=OUTLINE)
        draw.ellipse([hx + 8, hy - 3, hx + 14, hy + 4], fill=EYE)
        draw.ellipse([hx + 9, hy - 2, hx + 12, hy + 1], fill=(255, 255, 255, 255))
    else:
        # Frente (down)
        draw.ellipse([hx - 16, hy - 14, hx + 16, hy + 18], fill=SKIN, outline=OUTLINE, width=3)
        draw.polygon([(hx - 17, hy - 6), (hx - 12, hy - 18), (hx, hy - 12), (hx + 12, hy - 18), (hx + 17, hy - 6), (hx + 13, hy + 10), (hx - 13, hy + 10)], fill=CLOAK_DARK)
        draw.ellipse([hx - 14, hy - 12, hx + 14, hy + 16], fill=SKIN)
        draw.polygon([(hx - 16, hy - 6), (hx, hy - 18), (hx + 16, hy - 6), (hx + 14, hy - 15), (hx - 14, hy - 15)], fill=HAIR)
        draw.ellipse([hx - 9, hy - 2, hx - 3, hy + 4], fill=EYE)
        draw.ellipse([hx + 3, hy - 2, hx + 9, hy + 4], fill=EYE)

    # Cajado Arcano e brilho mágico
    if direction == "side":
        sx0 = hx + 14 + cast_fwd // 2
        sy0 = robe_top + 48
        sx1 = hx + 30 + staff_tilt + cast_fwd
        sy1 = hy - 20 + (8 if action == "attack" and frame_idx in (1, 2) else 0)
    elif direction == "up":
        sx0 = hx + 26
        sy0 = robe_top + 46
        sx1 = hx + 34 + staff_tilt // 2
        sy1 = hy - 24
    else:
        sx0 = hx + 28
        sy0 = robe_top + 48
        sx1 = hx + 34 + staff_tilt // 2
        sy1 = hy - 18 + (6 if action == "attack" and frame_idx in (1, 2) else 0)

    # Haste do cajado
    draw.line([(sx0 - (sx1 - sx0) // 2, sy0 + 28), (sx1, sy1)], fill=OUTLINE, width=9)
    draw.line([(sx0 - (sx1 - sx0) // 2, sy0 + 28), (sx1, sy1)], fill=STAFF_WOOD, width=5)
    draw.line([(sx0, sy0), (sx1, sy1)], fill=STAFF_WOOD_L, width=3)

    # Coroa dourada + cristal do cajado
    if glow_r > 0:
        draw.ellipse([sx1 - 10 - glow_r, sy1 - 10 - glow_r, sx1 + 10 + glow_r, sy1 + 10 + glow_r], fill=(95, 225, 255, 110))
    draw.ellipse([sx1 - 11, sy1 - 11, sx1 + 11, sy1 + 11], fill=GOLD_LIGHT, outline=OUTLINE, width=3)
    draw.ellipse([sx1 - 7, sy1 - 7, sx1 + 7, sy1 + 7], fill=GEM_EDGE)
    draw.ellipse([sx1 - 4, sy1 - 4, sx1 + 4, sy1 + 4], fill=GEM_CORE)

    return img


def build_arcane_weapon_icons() -> None:
    # 1. Cajado Arcano (96x32)
    staff = Image.new("RGBA", (96, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(staff)
    d.line([(8, 16), (72, 16)], fill=OUTLINE, width=8)
    d.line([(8, 16), (72, 16)], fill=STAFF_WOOD_L, width=4)
    d.ellipse([66, 5, 88, 27], fill=GOLD_LIGHT, outline=OUTLINE, width=3)
    d.ellipse([71, 10, 83, 22], fill=GEM_EDGE)
    d.ellipse([74, 13, 80, 19], fill=GEM_CORE)
    staff.save(SPRITES_DIR / "weapon_staff.png")

    # 2. Tomo de Chamas (48x48)
    tome = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    d2 = ImageDraw.Draw(tome)
    d2.rounded_rectangle([8, 6, 40, 42], radius=5, fill=(142, 34, 28, 255), outline=OUTLINE, width=3)
    d2.rectangle([10, 8, 16, 40], fill=GOLD_DARK)
    d2.polygon([(26, 14), (34, 26), (26, 34), (19, 26)], fill=(255, 152, 48, 255), outline=OUTLINE)
    d2.polygon([(26, 18), (30, 26), (26, 30), (22, 26)], fill=(255, 232, 132, 255))
    tome.save(SPRITES_DIR / "weapon_tome.png")

    # 3. Orbe Voltaico (48x48)
    orb = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    d3 = ImageDraw.Draw(orb)
    d3.ellipse([6, 6, 42, 42], fill=(60, 140, 225, 110))
    d3.ellipse([10, 10, 38, 38], fill=(64, 178, 245, 255), outline=OUTLINE, width=3)
    d3.ellipse([15, 15, 33, 33], fill=GEM_CORE)
    d3.line([(16, 24), (23, 18), (25, 29), (32, 22)], fill=(255, 255, 255, 255), width=2)
    orb.save(SPRITES_DIR / "weapon_orb.png")


def main() -> None:
    MAGE_DIR.mkdir(parents=True, exist_ok=True)
    # Retrato/idle base (recortado como azlan.png para UI e fallback)
    portrait_full = draw_lyra_frame("down", "walk", 0)
    portrait_crop = portrait_full.crop((44, 34, 172, 204))
    portrait_crop.save(SPRITES_DIR / "mage.png")

    for action in ("walk", "attack"):
        for direction in ("down", "up", "side"):
            sheet = Image.new("RGBA", (208 * 4, 208), (0, 0, 0, 0))
            for i in range(4):
                fr = draw_lyra_frame(direction, action, i)
                sheet.alpha_composite(fr, (i * 208, 0))
            sheet.save(MAGE_DIR / f"{action}_{direction}.png")

    build_arcane_weapon_icons()
    print("Generated mage portrait, 6 sheets (832x208) and 3 arcane weapon icons.")


if __name__ == "__main__":
    main()
