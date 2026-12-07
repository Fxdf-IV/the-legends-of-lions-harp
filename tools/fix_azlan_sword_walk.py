#!/usr/bin/env python3
"""
Corrige as 3 folhas de caminhada da Espada Longa de Azlan (azlan/sword/walk_*.png):
- sword/walk_side.png: tronco 3/4 heroico de sword/attack_side.png (quadro 0)
  composto sobre as pernas animadas de azlan/walk_side.png sem corte horizontal
  no quadril, com cauda intacta, bounce vertical real e micro-oscilação da lâmina.
- sword/walk_down.png: remove pixels soltos, preserva punho esquerdo inteiro, elimina
  corte reto na cintura e aplica bounce vertical + micro-balanço na espada.
- sword/walk_up.png: preserva ambos os braços/punhos inteiros, destaca a espada
  para fora longe da cauda e aplica bounce vertical + balanço natural.
"""

from __future__ import annotations

import shutil
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(r"c:\Users\Vi\Projetos\the-legends-of-lions-harp")
AZLAN_DIR = ROOT / "lion-harp-game/assets/sprites/game2d/azlan"
SCRATCH = Path(r"C:\Users\Vi\.gemini\antigravity\brain\95ab0e2a-ea9b-43e8-ac4f-88e3d4e923c5\scratch")
BACKUP_DIR = SCRATCH / "backup_sword_walk"
AUDIT_PATH = SCRATCH / "azlan_sword_walk_audit.png"


def split_frames(im: Image.Image, n: int = 4) -> list[Image.Image]:
    w, h = im.size
    fw = w // n
    return [im.crop((i * fw, 0, (i + 1) * fw, h)).convert("RGBA") for i in range(n)]


def remove_small_islands(im: Image.Image, min_px: int = 16) -> Image.Image:
    im = im.copy()
    w, h = im.size
    px = im.load()
    seen = bytearray(w * h)
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if seen[idx] or px[x, y][3] < 24:
                continue
            comp: list[tuple[int, int]] = []
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[idx] = 1
            while q:
                ux, uy = q.popleft()
                comp.append((ux, uy))
                for vx in range(max(0, ux - 1), min(w, ux + 2)):
                    for vy in range(max(0, uy - 1), min(h, uy + 2)):
                        vidx = vy * w + vx
                        if not seen[vidx] and px[vx, vy][3] >= 24:
                            seen[vidx] = 1
                            q.append((vx, vy))
            if len(comp) < min_px:
                for ux, uy in comp:
                    px[ux, uy] = (0, 0, 0, 0)
    return im


def extract_masked(src: Image.Image, keep_fn) -> Image.Image:
    w, h = src.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sp = src.load()
    op = out.load()
    for y in range(h):
        for x in range(w):
            if sp[x, y][3] > 20 and keep_fn(x, y):
                op[x, y] = sp[x, y]
    return remove_small_islands(out, 12)


def sharpen_alpha(im: Image.Image, thresh: int = 128) -> Image.Image:
    im = im.copy()
    w, h = im.size
    px = im.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < thresh:
                px[x, y] = (0, 0, 0, 0)
            else:
                px[x, y] = (r, g, b, 255)
    return im


def rotate_crisp(im: Image.Image, angle_deg: float, pivot: tuple[float, float]) -> Image.Image:
    if abs(angle_deg) < 0.05:
        return im
    rot = im.rotate(angle_deg, resample=Image.Resampling.BILINEAR, center=pivot)
    return sharpen_alpha(rot, 128)


def build_walk_side() -> Image.Image:
    unarmed = split_frames(Image.open(AZLAN_DIR / "walk_side.png"))
    atk0 = split_frames(Image.open(AZLAN_DIR / "sword/attack_side.png"))[0]

    # Em attack_side[0] (332x252):
    # - cabeça y~46..85 (centro ~133), peito/cinto vai de y~140 na direita até y~146 no centro
    # - cortar seguindo uma curva natural logo abaixo da cintura (y<=144 no centro, subindo em direção às placas laterais)
    #   de modo que a saia/túnica/placas de walk_side.png fiquem visíveis por baixo sem emenda reta.
    def keep_atk_torso(x: int, y: int) -> bool:
        if y < 141:
            return True
        if x >= 146 and y <= 168 and (y - 141) <= (x - 138) * 1.5:
            return True
        if 126 <= x < 148 and y <= 147:
            return True
        return False

    torso_full = extract_masked(atk0, keep_atk_torso)

    def is_sword_hand(x: int, y: int) -> bool:
        if x >= 166 and y <= 168:
            return True
        if 138 <= x < 166 and 112 <= y <= 168:
            return True
        return False

    sword_part = extract_masked(torso_full, is_sword_hand)
    torso_only = extract_masked(torso_full, lambda x, y: not is_sword_hand(x, y))

    # Alinhamento: deslocar 2px a mais para a direita para alinhar o tronco ao quadril/pernas
    fw, fh = 256, 220
    leg_dx = 94 - 83       # +11
    leg_dy = 217 - 203     # +14
    torso_dx_base = 95 - 133  # -38 (alinhado ao centro da cintura/quadril de walk_side)
    torso_dy_base = (13 + leg_dy) - 46  # -19

    bounce_y = [1, -3, 1, -2]
    sword_angles = [-1.6, 1.3, 1.8, -1.0]
    sword_shift = [(0, 1), (1, -2), (1, 0), (-1, -1)]
    pivot_in_atk = (160.0, 140.0)

    out_frames: list[Image.Image] = []
    for i, u in enumerate(unarmed):
        canvas = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
        u_legs = u.copy()
        upx = u_legs.load()
        uw, uh = u_legs.size
        # Limpar apenas cabeça e ombros/braços de walk_side:
        # - tudo acima de y=100 vai embora
        # - entre y=100..124 limpar só os punhos/braços à frente/atrás (x > 106 ou 52 <= x < 59), mantendo a cauda (x < 56 e y >= 102) intacta!
        for y in range(uh):
            for x in range(uw):
                if y < 100:
                    upx[x, y] = (0, 0, 0, 0)
                elif y < 126:
                    if x > 104:
                        upx[x, y] = (0, 0, 0, 0)
                    elif 52 <= x < 58 and y < 114:
                        upx[x, y] = (0, 0, 0, 0)

        canvas.alpha_composite(u_legs, (leg_dx, leg_dy))

        tdx = torso_dx_base + (1 if i == 2 else 0)
        tdy = torso_dy_base + bounce_y[i]
        canvas.alpha_composite(torso_only, (tdx, tdy))

        sw_rot = rotate_crisp(sword_part, sword_angles[i], pivot_in_atk)
        canvas.alpha_composite(sw_rot, (tdx + sword_shift[i][0], tdy + sword_shift[i][1]))
        out_frames.append(canvas)

    sheet = Image.new("RGBA", (fw * 4, fh), (0, 0, 0, 0))
    for i, fr in enumerate(out_frames):
        sheet.paste(fr, (i * fw, 0))
    return sheet


def build_walk_down() -> Image.Image:
    unarmed = split_frames(Image.open(AZLAN_DIR / "walk_down.png"))
    old_down0 = split_frames(Image.open(BACKUP_DIR / "walk_down.png"))[0]
    old_down0 = remove_small_islands(old_down0, 20)

    # Em old_down0 (256x224):
    # - punho direito + guarda/pomo da espada vão até y=142 em x<=118
    # - punho esquerdo fechado pendendo vai até y=136 em x>=154
    # - centro da cintura/cinto termina em y=112..114
    def keep_down_torso(x: int, y: int) -> bool:
        if y < 112:
            return True
        if x <= 118 and y <= 142:
            return True
        if x >= 152 and y <= 138:
            return True
        return False

    torso_full = extract_masked(old_down0, keep_down_torso)

    def is_sword_arm_down(x: int, y: int) -> bool:
        return (x <= 118 and 80 <= y <= 142) or (x >= 152 and y <= 72)

    sword_fg = extract_masked(torso_full, is_sword_arm_down)
    torso_base = extract_masked(torso_full, lambda x, y: not is_sword_arm_down(x, y))

    fw, fh = 256, 224
    leg_dx = 128 - 81     # +47
    leg_dy = 221 - 203    # +18
    torso_dx_base = -2
    torso_dy_base = 10

    bounce_y = [1, -3, 1, -2]
    arm_shift = [(-1, 1), (0, -1), (1, 0), (0, -1)]

    out_frames: list[Image.Image] = []
    for i, u in enumerate(unarmed):
        canvas = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
        u_legs = u.copy()
        upx = u_legs.load()
        uw, uh = u_legs.size
        for y in range(uh):
            for x in range(uw):
                if y < 103:
                    upx[x, y] = (0, 0, 0, 0)
                elif y < 130 and (x < 57 or x > 105):
                    upx[x, y] = (0, 0, 0, 0)
        canvas.alpha_composite(u_legs, (leg_dx, leg_dy))

        tdx = torso_dx_base
        tdy = torso_dy_base + bounce_y[i]
        canvas.alpha_composite(torso_base, (tdx, tdy))
        canvas.alpha_composite(sword_fg, (tdx + arm_shift[i][0], tdy + arm_shift[i][1]))
        out_frames.append(canvas)

    sheet = Image.new("RGBA", (fw * 4, fh), (0, 0, 0, 0))
    for i, fr in enumerate(out_frames):
        sheet.paste(fr, (i * fw, 0))
    return sheet


def build_walk_up() -> Image.Image:
    unarmed = split_frames(Image.open(AZLAN_DIR / "walk_up.png"))
    old_up0 = split_frames(Image.open(BACKUP_DIR / "walk_up.png"))[0]
    old_up0 = remove_small_islands(old_up0, 20)

    # Em old_up0 (256x208):
    # - braço/punho esquerdo fechado desce até y=132 em x=86..114
    # - braço direito + espada ficam em x>=158, y=94..190
    def is_sword_right_up(x: int, y: int) -> bool:
        return x >= 161 and y >= 94

    sword_up = extract_masked(old_up0, is_sword_right_up)
    sword_up = rotate_crisp(sword_up, 10.0, (167.0, 106.0))

    def keep_up_torso(x: int, y: int) -> bool:
        if x >= 161 and y >= 94:
            return False
        if y < 110:
            return True
        if x <= 114 and y <= 134:
            return True
        return False

    torso_up = extract_masked(old_up0, keep_up_torso)

    fw, fh = 256, 208
    leg_dx = 135 - 80   # +55
    leg_dy = 0
    torso_dx_base = 0
    torso_dy_base = 0

    bounce_y = [1, -3, 1, -2]
    sword_angles = [-2.0, 1.5, 2.2, -1.2]
    sword_shifts = [(1, 1), (2, -2), (0, 0), (1, -1)]

    out_frames: list[Image.Image] = []
    for i, u in enumerate(unarmed):
        canvas = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
        u_legs = u.copy()
        upx = u_legs.load()
        uw, uh = u_legs.size
        for y in range(uh):
            for x in range(uw):
                if y < 103:
                    upx[x, y] = (0, 0, 0, 0)
                elif y < 130 and (x < 57 or x > 103):
                    upx[x, y] = (0, 0, 0, 0)
        canvas.alpha_composite(u_legs, (leg_dx, leg_dy))

        tdy = torso_dy_base + bounce_y[i]
        canvas.alpha_composite(torso_up, (torso_dx_base, tdy))

        sw_rot = rotate_crisp(sword_up, sword_angles[i], (167.0, 106.0))
        canvas.alpha_composite(sw_rot, (torso_dx_base + sword_shifts[i][0], tdy + sword_shifts[i][1]))
        out_frames.append(canvas)

    sheet = Image.new("RGBA", (fw * 4, fh), (0, 0, 0, 0))
    for i, fr in enumerate(out_frames):
        sheet.paste(fr, (i * fw, 0))
    return sheet


def build_audit(before_side: Image.Image, before_down: Image.Image, before_up: Image.Image) -> None:
    axe_side = Image.open(AZLAN_DIR / "axe/walk_side.png").convert("RGBA")
    new_side = Image.open(AZLAN_DIR / "sword/walk_side.png").convert("RGBA")
    new_down = Image.open(AZLAN_DIR / "sword/walk_down.png").convert("RGBA")
    new_up = Image.open(AZLAN_DIR / "sword/walk_up.png").convert("RGBA")

    rows = [
        ("REF: axe/walk_side (1024x220)", axe_side),
        ("ANTES: sword/walk_side", before_side),
        ("DEPOIS: sword/walk_side (3/4 + bounce + lamina viva)", new_side),
        ("ANTES: sword/walk_down", before_down),
        ("DEPOIS: sword/walk_down (sem corte reto + bounce)", new_down),
        ("ANTES: sword/walk_up", before_up),
        ("DEPOIS: sword/walk_up (espada aberta + cauda livre)", new_up),
    ]
    max_w = max(im.size[0] for _, im in rows) + 24
    total_h = sum(im.size[1] + 34 for _, im in rows) + 16
    sheet = Image.new("RGBA", (max_w, total_h), (28, 32, 38, 255))
    draw = ImageDraw.Draw(sheet)

    y = 12
    for label, im in rows:
        draw.text((14, y), label, fill=(235, 200, 120, 255))
        y += 18
        draw.rectangle([10, y, 10 + im.size[0], y + im.size[1]], fill=(44, 48, 54, 255), outline=(85, 92, 100, 255))
        sheet.alpha_composite(im, (10, y))
        fw = im.size[0] // 4
        for k in range(1, 4):
            draw.line([(10 + k * fw, y), (10 + k * fw, y + im.size[1])], fill=(120, 140, 160, 90))
        y += im.size[1] + 16

    SCRATCH.mkdir(parents=True, exist_ok=True)
    sheet.save(AUDIT_PATH)
    print(f"Saved audit sheet -> {AUDIT_PATH}")


def main() -> None:
    BACKUP_DIR.mkdir(parents=True, exist_ok=True)
    for name in ("walk_side.png", "walk_down.png", "walk_up.png"):
        src = AZLAN_DIR / "sword" / name
        dst = BACKUP_DIR / name
        if not dst.exists():
            shutil.copy2(src, dst)

    before_side = Image.open(BACKUP_DIR / "walk_side.png").convert("RGBA")
    before_down = Image.open(BACKUP_DIR / "walk_down.png").convert("RGBA")
    before_up = Image.open(BACKUP_DIR / "walk_up.png").convert("RGBA")

    side_new = build_walk_side()
    down_new = build_walk_down()
    up_new = build_walk_up()

    side_new.save(AZLAN_DIR / "sword/walk_side.png")
    down_new.save(AZLAN_DIR / "sword/walk_down.png")
    up_new.save(AZLAN_DIR / "sword/walk_up.png")
    print("Wrote sword/walk_side.png:", side_new.size)
    print("Wrote sword/walk_down.png:", down_new.size)
    print("Wrote sword/walk_up.png:", up_new.size)

    build_audit(before_side, before_down, before_up)


if __name__ == "__main__":
    main()
