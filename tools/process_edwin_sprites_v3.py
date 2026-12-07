#!/usr/bin/env python3
"""
Processamento e unificação visual v3 dos 14 assets do Herói #02 Edwin:
- Regenera attack_down (Humano) e dwarf/attack_{down,side} (Anão) a partir das
  bases oficiais no PixelLab sem saia vermelha e com capa assimétrica consistente.
- Re-aplica braceletes anatômicos em dwarf/attack_down e corrige recorte 3x2 em dwarf/attack_side.
- Preenche furos internos transparentes nas mãos de dwarf/attack_down F0/F1.
- Bloqueia e unifica 100% a cor das calças (oliva-ardósia escura #3E4033 do guia 01/02)
  e aproxima a lã terracota da capa (#823B35) em TODOS os 14 arquivos.
"""
from __future__ import annotations

import colorsys
import os
import sys
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(__file__))
from process_edwin_sprites_v2 import (
    _split_uniform_grid,
    _pack_frames,
)
from fix_dwarf_anchor_and_wrists import paint_anatomical_wrist_cuff, is_skin

ROOT = Path(r"c:\Users\Vi\Projetos\the-legends-of-lions-harp")
SPRITES = ROOT / "lion-harp-game/assets/sprites/game2d"
EDWIN_DIR = SPRITES / "edwin"
DWARF_DIR = EDWIN_DIR / "dwarf"
BRAIN = Path(r"C:\Users\Vi\.gemini\antigravity\brain\393d2989-7671-4810-a958-e60c2b1cac4e")
RAW_DIR = BRAIN / "scratch/edwin_raw"
AUDIT_OUT = BRAIN / "scratch/edwin_v3_audit.png"


def _split_grid_2d(path: Path, cols: int, rows: int, keep_indices: list[int]) -> list[Image.Image]:
    im = Image.open(path).convert("RGBA")
    cw = im.width // cols
    ch = im.height // rows
    out: list[Image.Image] = []
    for idx in keep_indices:
        r = idx // cols
        c = idx % cols
        cell = im.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
        bb = cell.getbbox()
        out.append(cell.crop(bb) if bb else cell)
    return out


def _fill_enclosed_hand_holes(frames: list[Image.Image]) -> list[Image.Image]:
    """Preenche buracos transparentes internos dentro do contorno das mãos/punhos."""
    out = []
    for fr in frames:
        fr = fr.copy()
        w, h = fr.size
        px = fr.load()
        # Acha todos os pixels transparentes alcançáveis a partir da borda da imagem
        ext = [[False] * w for _ in range(h)]
        q: deque[tuple[int, int]] = deque()
        for x in range(w):
            for y in (0, h - 1):
                if px[x, y][3] < 120 and not ext[y][x]:
                    ext[y][x] = True
                    q.append((x, y))
        for y in range(h):
            for x in (0, w - 1):
                if px[x, y][3] < 120 and not ext[y][x]:
                    ext[y][x] = True
                    q.append((x, y))
        while q:
            cx, cy = q.popleft()
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = cx + dx, cy + dy
                if 0 <= nx < w and 0 <= ny < h and not ext[ny][nx] and px[nx, ny][3] < 120:
                    ext[ny][nx] = True
                    q.append((nx, ny))

        # Qualquer buraco interno pequeno (não alcançável da borda) próximo a pele vira pele!
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                if not ext[y][x] and px[x, y][3] < 180:
                    skin_n = sum(
                        1 for dx in range(-4, 5) for dy in range(-4, 5)
                        if 0 <= x + dx < w and 0 <= y + dy < h and is_skin(*px[x + dx, y + dy])
                    )
                    if skin_n >= 4:
                        px[x, y] = (205, 146, 114, 255)
        # Também remove qualquer ponto escuro isolado bem no meio da mão de pele (ex: resquício da F2)
        patches = []
        for y in range(int(h * 0.30), int(h * 0.72)):
            for x in range(int(w * 0.25), int(w * 0.85)):
                r, g, b, a = px[x, y]
                if a > 180 and r < 60 and g < 60 and b < 68:
                    skin_n = sum(
                        1 for dx in range(-3, 4) for dy in range(-3, 4)
                        if 0 <= x + dx < w and 0 <= y + dy < h and is_skin(*px[x + dx, y + dy])
                    )
                    if skin_n >= 14:
                        patches.append((x, y))
        for x, y in patches:
            px[x, y] = (205, 146, 114, 255)
        out.append(fr)
    return out


def _unify_trousers_and_cloak(im: Image.Image, kind: str) -> Image.Image:
    """Padroniza a rampa exata das calças (#2A2C23 -> #3F4134 -> #575948) e harmoniza o vermelho
    terracota da capa (#823B35) em TODOS os 14 arquivos para máxima coesão visual.
    """
    im = im.convert("RGBA")
    px = im.load()
    w, h = im.size

    if kind == "human_sheet":
        leg_y0, leg_y1 = 143, 166
        vial_y0, vial_y1 = 60, 125
        cols = 4
    elif kind == "dwarf_sheet":
        leg_y0, leg_y1 = 162, 183
        vial_y0, vial_y1 = 98, 152
        cols = 4
    elif kind == "human_base":
        leg_y0, leg_y1 = 104, 134
        vial_y0, vial_y1 = 44, 88
        cols = 1
    else:  # dwarf_base
        leg_y0, leg_y1 = 80, 113
        vial_y0, vial_y1 = 46, 86
        cols = 1

    fw = w // cols

    for c in range(cols):
        ox = c * fw
        for y in range(h):
            for x in range(ox, ox + fw):
                r, g, b, a = px[x, y]
                if a < 120:
                    continue
                if max(r, g, b) < 28:
                    continue

                lum = 0.299 * r + 0.587 * g + 0.114 * b

                # 1. Calças unificadas
                if leg_y0 <= y <= leg_y1:
                    is_red_cloak = (r - g) >= 22 and r > 62
                    is_skin_tone = is_skin(r, g, b, a)
                    is_brass_or_paper = (r > 135 and g > 110)
                    is_leather_brown = (r - b) >= 26 and r > 58 and g < 68
                    is_pure_slate_tunic = (b - r) >= 12 and y <= leg_y0 + 5
                    is_dark_boot_edge = lum < 36 and (r >= b)
                    if not (is_red_cloak or is_skin_tone or is_brass_or_paper or is_leather_brown or is_pure_slate_tunic or is_dark_boot_edge):
                        # Escala normalizada mantendo contraste interno mas travando exatamente a tonalidade média (~63,65,51)
                        t = max(0.0, min(1.0, (lum - 36.0) / 56.0))
                        nr = int(round(44 + t * (84 - 44)))
                        ng = int(round(46 + t * (86 - 46)))
                        nb = int(round(36 + t * (68 - 36)))
                        px[x, y] = (nr, ng, nb, a)
                        continue

                # 2. Harmonização da capa terracota (#823B35)
                if r > 70 and (r - g) >= 28 and (r - b) >= 26 and not is_skin(r, g, b, a):
                    if vial_y0 <= y <= vial_y1 and g > 92:
                        continue
                    hh, ss, vv = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
                    deg = hh * 360.0
                    if deg <= 18.0 or deg >= 345.0:
                        cur_h = deg if deg <= 18.0 else deg - 360.0
                        blended_h = ((cur_h * 0.40 + 6.5 * 0.60) % 360.0) / 360.0
                        new_s = min(0.65, max(0.42, ss * 0.68 + 0.60 * 0.32))
                        new_v = min(0.70, max(0.22, vv * 0.94))
                        nr, ng, nb = colorsys.hsv_to_rgb(blended_h, new_s, new_v)
                        px[x, y] = (int(round(nr * 255)), int(round(ng * 255)), int(round(nb * 255)), a)
    return im


def main() -> None:
    # 1. Human attack_down.png via PixelLab v4 (capa torta consistente!)
    pl_h_ad = _split_uniform_grid(RAW_DIR / "pl_human_attack_down_v4.png", 4)
    sh_h_ad = _pack_frames(pl_h_ad, 174, 192, 208, already_pixel=True)
    sh_h_ad.save(EDWIN_DIR / "attack_down.png")

    # 2. Dwarf attack_down.png via PixelLab v3 ([0, 2, 3, 4], sem saia + furos nas mãos preenchidos + cuffs)
    pl_d_ad_all = _split_uniform_grid(RAW_DIR / "pl_dwarf_attack_down_v3.png", 5)
    picked_dad = _fill_enclosed_hand_holes(
        [pl_d_ad_all[0], pl_d_ad_all[2], pl_d_ad_all[3], pl_d_ad_all[4]]
    )
    sh_d_ad = _pack_frames(picked_dad, 126, 192, 208, already_pixel=True)
    fw_atk = 192
    for ci, boxes in [
        (1, ((1 * fw_atk + 55, 118, 1 * fw_atk + 84, 146), (1 * fw_atk + 102, 118, 1 * fw_atk + 132, 146))),
        (2, ((2 * fw_atk + 46, 122, 2 * fw_atk + 76, 152), (2 * fw_atk + 114, 122, 2 * fw_atk + 146, 152))),
        (3, ((3 * fw_atk + 44, 128, 3 * fw_atk + 76, 158), (3 * fw_atk + 114, 128, 3 * fw_atk + 148, 158))),
    ]:
        paint_anatomical_wrist_cuff(sh_d_ad, *boxes[0], thickness=5)
        paint_anatomical_wrist_cuff(sh_d_ad, *boxes[1], thickness=5)
    sh_d_ad.save(DWARF_DIR / "attack_down.png")

    # 3. Dwarf attack_side.png via PixelLab v3 (recorte correto 3x2, células [0, 1, 3, 4], zero saia!)
    pl_d_as_all = _split_grid_2d(RAW_DIR / "pl_dwarf_attack_side_v3.png", 3, 2, [0, 1, 3, 4])
    sh_d_as = _pack_frames(pl_d_as_all, 126, 192, 208, already_pixel=True)
    sh_d_as.save(DWARF_DIR / "attack_side.png")

    # 4. Passe global de unificação de calça + capa em TODOS os 14 arquivos
    targets: list[tuple[str, Path, str]] = [
        ("edwin.png", SPRITES / "edwin.png", "human_base"),
        ("edwin_dwarf.png", SPRITES / "edwin_dwarf.png", "dwarf_base"),
        ("walk_down.png", EDWIN_DIR / "walk_down.png", "human_sheet"),
        ("walk_side.png", EDWIN_DIR / "walk_side.png", "human_sheet"),
        ("walk_up.png", EDWIN_DIR / "walk_up.png", "human_sheet"),
        ("attack_down.png", EDWIN_DIR / "attack_down.png", "human_sheet"),
        ("attack_side.png", EDWIN_DIR / "attack_side.png", "human_sheet"),
        ("attack_up.png", EDWIN_DIR / "attack_up.png", "human_sheet"),
        ("dwarf/walk_down.png", DWARF_DIR / "walk_down.png", "dwarf_sheet"),
        ("dwarf/walk_side.png", DWARF_DIR / "walk_side.png", "dwarf_sheet"),
        ("dwarf/walk_up.png", DWARF_DIR / "walk_up.png", "dwarf_sheet"),
        ("dwarf/attack_down.png", DWARF_DIR / "attack_down.png", "dwarf_sheet"),
        ("dwarf/attack_side.png", DWARF_DIR / "attack_side.png", "dwarf_sheet"),
        ("dwarf/attack_up.png", DWARF_DIR / "attack_up.png", "dwarf_sheet"),
    ]
    sheet_imgs: list[tuple[str, Image.Image]] = []
    for label, p, kind in targets:
        im = Image.open(p)
        unified = _unify_trousers_and_cloak(im, kind)
        unified.save(p)
        if label not in ("edwin.png", "edwin_dwarf.png"):
            sheet_imgs.append((label, unified))

    pad_x = 165
    max_w = max(sh.width for _, sh in sheet_imgs)
    canvas = Image.new("RGBA", (pad_x + max_w, len(sheet_imgs) * 216), (20, 24, 28, 255))
    dr = ImageDraw.Draw(canvas)
    for idx, (label, sh) in enumerate(sheet_imgs):
        y = idx * 216
        dr.text((8, y + 96), label, fill=(230, 210, 170, 255))
        canvas.paste(sh, (pad_x, y), sh)
    canvas.save(AUDIT_OUT)
    print("[OK] Audit v3 regenerated cleanly:", AUDIT_OUT)


if __name__ == "__main__":
    main()
