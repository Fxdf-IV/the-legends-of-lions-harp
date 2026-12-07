#!/usr/bin/env python3
"""
1. Reconstrói edwin/dwarf/walk_down.png limpo de dwarf_walk_down.png (raw) e pinta
   braceletes curtos de couro marrom anatômicos (#331E12 / #52311E / #70452B + #9E7B42)
   exatamente na junção punho-mão (sem sobra de manga abaixo e sem flutuar no meio do braço).
2. Refina edwin_dwarf.png removendo a 'saia' vermelha frontal entre as pernas (mantendo a capa
   estritamente atrás das botas) e aplicando braceletes contornados.
3. Gera start frames para PixelLab pixminimax (dwarf_attack_down e dwarf_attack_side).
"""
from __future__ import annotations

import os
import sys
from pathlib import Path
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(__file__))
from process_edwin_sprites import process_one

ROOT = Path(r"c:\Users\Vi\Projetos\the-legends-of-lions-harp")
SPRITES = ROOT / "lion-harp-game/assets/sprites/game2d"
SCRATCH = Path(r"C:\Users\Vi\.gemini\antigravity\brain\393d2989-7671-4810-a958-e60c2b1cac4e\scratch")
RAW_DIR = SCRATCH / "edwin_raw"

OUTLINE = (7, 9, 12, 255)
DARK_L = (51, 30, 18, 255)    # #331E12
BASE_L = (82, 49, 30, 255)    # #52311E
LITE_L = (112, 69, 43, 255)   # #70452B
BRASS  = (158, 123, 66, 255)  # #9E7B42

# Paleta unificada de calça (#2A2C24 / #3F4135 / #565847)
PANT_DARK = (42, 44, 36)
PANT_MID  = (63, 65, 53)
PANT_LITE = (86, 88, 71)


def is_skin(r: int, g: int, b: int, a: int) -> bool:
    return a > 160 and r > 145 and g > 88 and (r - b) > 34 and r > g


def paint_anatomical_wrist_cuff(im: Image.Image, x0: int, y0: int, x1: int, y1: int, thickness: int = 6) -> None:
    """Encontra em cada coluna X da box o limite superior exato da pele da mão e
    desenha o bracelete de couro logo acima dele, cobrindo toda a largura da manga até a borda.
    """
    px = im.load()
    w, h = im.size
    placed_cols: list[tuple[int, int, int]] = []

    for x in range(max(1, x0), min(w - 1, x1 + 1)):
        # Acha menor Y de pele nesta coluna
        hand_y = None
        for y in range(max(1, y0), min(h - 1, y1 + 1)):
            if is_skin(*px[x, y]):
                hand_y = y
                break
        if hand_y is None:
            continue
        # Volta até 1-2px de contorno preto entre mão e manga
        cuff_bot = hand_y - 1
        while cuff_bot > y0 and px[x, cuff_bot][0] < 30 and px[x, cuff_bot][1] < 30 and px[x, cuff_bot][2] < 32 and px[x, cuff_bot][3] > 180:
            cuff_bot -= 1
        cuff_top = cuff_bot - (thickness - 1)
        # Só pinta pixels de manga cinza/contorno sólido (nunca fundo transparente)
        ys_paint = []
        for yy in range(max(1, cuff_top), min(h - 1, cuff_bot + 1)):
            r, g, b, a = px[x, yy]
            if a < 180 or is_skin(r, g, b, a):
                continue
            ys_paint.append(yy)
        if ys_paint:
            placed_cols.append((x, min(ys_paint), max(ys_paint)))

    if not placed_cols:
        return
    min_x = placed_cols[0][0]
    max_x = placed_cols[-1][0]
    span_x = max(1, max_x - min_x)

    for idx, (x, yt, yb) in enumerate(placed_cols):
        rel_x = (x - min_x) / span_x
        is_edge_x = (x == min_x or x == max_x)
        for yy in range(yt, yb + 1):
            if is_edge_x or yy == yt or yy == yb:
                px[x, yy] = OUTLINE
            else:
                rel_y = (yy - yt) / max(1, (yb - yt))
                # Sombra cilíndrica + luz zenital-esquerda 45°
                if rel_x < 0.25 or rel_y > 0.72:
                    px[x, yy] = DARK_L
                elif rel_x < 0.62 and rel_y < 0.45:
                    px[x, yy] = LITE_L
                else:
                    px[x, yy] = BASE_L

    # Rebite metálico de latão no centro do bracelete
    mid = placed_cols[len(placed_cols) // 2]
    mx = mid[0]
    my = (mid[1] + mid[2]) // 2
    for dx in (0, 1):
        if min_x < mx + dx < max_x:
            px[mx + dx, my] = BRASS


def _remove_dwarf_front_skirt_on_idle(edw: Image.Image) -> None:
    """Remove os retalhos frontais vermelhos da capa entre as pernas em edwin_dwarf.png
    substituindo por calça escura oliva-ardósia e sombra natural atrás da bainha.
    """
    px = edw.load()
    w, h = edw.size
    # Faixa frontal entre coxa/joelhos: x=50..92, y=77..114
    for y in range(77, 114):
        for x in range(52, 91):
            r, g, b, a = px[x, y]
            if a < 180:
                continue
            # Vermelho vivo/médio da capa caindo na frente sobre a região central das pernas
            # Mantém a capa nas extremidades laterais (x < 56 atrás do livro ou x > 86 caindo atrás da bota)
            if x >= 56 and x <= 86 and r > 75 and (r - g) > 28 and (r - b) > 26:
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                t = max(0.0, min(1.0, (lum - 45.0) / 110.0))
                if t < 0.35:
                    px[x, y] = (*PANT_DARK, a)
                elif t < 0.75:
                    px[x, y] = (*PANT_MID, a)
                else:
                    px[x, y] = (*PANT_LITE, a)


def main() -> None:
    # 1. Refaz dwarf/walk_down.png limpo a partir do raw (sem braceletes borrados antigos)
    dwd = process_one("dwarf_walk_down.png", "dwarf/walk_down.png", 126, 180, 208)
    # Limpa apenas furo interno (não alcançável de fora do contorno) se houver na mão F1
    from collections import deque as _dq
    _w, _h = dwd.size
    dpx = dwd.load()
    _ext = [[False] * _w for _ in range(_h)]
    _q: _dq[tuple[int, int]] = _dq()
    for _x in range(_w):
        for _y in (0, _h - 1):
            if dpx[_x, _y][3] < 120:
                _ext[_y][_x] = True
                _q.append((_x, _y))
    for _y in range(_h):
        for _x in (0, _w - 1):
            if dpx[_x, _y][3] < 120 and not _ext[_y][_x]:
                _ext[_y][_x] = True
                _q.append((_x, _y))
    while _q:
        _cx, _cy = _q.popleft()
        for _dx, _dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            _nx, _ny = _cx + _dx, _cy + _dy
            if 0 <= _nx < _w and 0 <= _ny < _h and not _ext[_ny][_nx] and dpx[_nx, _ny][3] < 120:
                _ext[_ny][_nx] = True
                _q.append((_nx, _ny))
    for _y in range(145, 180):
        for _x in range(290, 340):
            if not _ext[_y][_x] and dpx[_x, _y][3] < 180:
                dpx[_x, _y] = (205, 146, 114, 255)

    # Regiões exatas dos 8 pulsos (esquerda / direita de cada um dos 4 frames 180x208)
    fw = 180
    wrist_boxes = [
        # Frame 0
        ((0 * fw + 26, 126, 0 * fw + 50, 152), (0 * fw + 120, 124, 0 * fw + 144, 150)),
        # Frame 1
        ((1 * fw + 34, 134, 1 * fw + 58, 162), (1 * fw + 116, 136, 1 * fw + 142, 164)),
        # Frame 2
        ((2 * fw + 26, 130, 2 * fw + 50, 158), (2 * fw + 122, 126, 2 * fw + 146, 154)),
        # Frame 3
        ((3 * fw + 32, 132, 3 * fw + 56, 162), (3 * fw + 120, 132, 3 * fw + 144, 160)),
    ]
    for lbox, rbox in wrist_boxes:
        paint_anatomical_wrist_cuff(dwd, *lbox, thickness=6)
        paint_anatomical_wrist_cuff(dwd, *rbox, thickness=6)

    dwd_path = SPRITES / "edwin/dwarf/walk_down.png"
    dwd.save(dwd_path)
    print("[OK] Saved perfected dwarf/walk_down.png with fitted wrist cuffs")

    # Salva zoom 3x para inspeção visual imediata
    z = Image.new("RGBA", dwd.size, (24, 28, 32, 255))
    z.alpha_composite(dwd)
    z.crop((0, 115, dwd.width, 200)).resize((dwd.width * 2, 85 * 2), Image.Resampling.NEAREST).save(
        SCRATCH / "check_dwd_wrists.png"
    )

    # Salva start_frame_1 (F1, stance neutra de pé firme) de dwarf/walk_down para PixelLab attack_down
    f1 = dwd.crop((1 * fw, 0, 2 * fw, 208))
    sq1 = Image.new("RGBA", (188, 188), (0, 0, 0, 0))
    sq1.paste(f1, ((188 - fw) // 2, 188 - 208 + 16), f1)  # cola ancorando pés perto da base
    # Melhor usar bbox tight e centralizar em 188x188 para max qualidade
    bb = f1.getbbox()
    f1c = f1.crop(bb)
    sq1 = Image.new("RGBA", (188, 188), (0, 0, 0, 0))
    sq1.paste(f1c, ((188 - f1c.width) // 2, 188 - f1c.height - 16), f1c)
    sq1.save(RAW_DIR / "start_dwarf_down.png")

    # Start frame de dwarf/walk_side F0 para PixelLab attack_side
    dws = Image.open(SPRITES / "edwin/dwarf/walk_side.png").convert("RGBA")
    f0s = dws.crop((0, 0, fw, 208))
    bb0 = f0s.getbbox()
    f0c = f0s.crop(bb0)
    sq0 = Image.new("RGBA", (188, 188), (0, 0, 0, 0))
    sq0.paste(f0c, ((188 - f0c.width) // 2, 188 - f0c.height - 16), f0c)
    sq0.save(RAW_DIR / "start_dwarf_side.png")
    print("[OK] Saved PixelLab start frames (188x188)")

    # 2. Refina edwin_dwarf.png sem a saia vermelha e com braceletes contornados
    edw_clean = Image.open(RAW_DIR / "edwin_dwarf_clean_test.png").convert("RGBA")
    _remove_dwarf_front_skirt_on_idle(edw_clean)
    # Para edwin_dwarf (braços horizontais), pinta bracelete vertical contornado na junção mão-manga
    epx = edw_clean.load()
    for (x0, y0, x1, y1, tx) in [(28, 52, 37, 70, -1), (80, 52, 90, 68, 1)]:
        # Percorre cada Y e acha borda horizontal da pele da mão
        rows = []
        for y in range(y0, y1 + 1):
            xs_skin = [x for x in range(x0 - 2, x1 + 6) if 0 <= x < edw_clean.width and is_skin(*epx[x, y])]
            if not xs_skin:
                continue
            hand_x = min(xs_skin) if tx == -1 else max(xs_skin)
            cx1 = hand_x + tx
            cx0 = cx1 + tx * 4
            a_x0, a_x1 = min(cx0, cx1), max(cx0, cx1)
            xs_p = [
                x for x in range(max(1, a_x0), min(edw_clean.width - 1, a_x1 + 1))
                if epx[x, y][3] > 180 and not is_skin(*epx[x, y])
            ]
            if xs_p:
                rows.append((y, min(xs_p), max(xs_p)))
        if rows:
            my0, my1 = rows[0][0], rows[-1][0]
            for y, rx0, rx1 in rows:
                for x in range(rx0, rx1 + 1):
                    if y == my0 or y == my1 or x == rx0 or x == rx1:
                        epx[x, y] = OUTLINE
                    else:
                        epx[x, y] = BASE_L if (y - my0) > 2 else LITE_L
            midy, mrx0, mrx1 = rows[len(rows) // 2]
            epx[(mrx0 + mrx1) // 2, midy] = BRASS
    edw_clean.save(SPRITES / "edwin_dwarf.png")
    print("[OK] Saved skirt-free edwin_dwarf.png with hand-fitted cuffs")


if __name__ == "__main__":
    main()
