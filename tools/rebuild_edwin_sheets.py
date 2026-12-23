#!/usr/bin/env python3
"""
Reconstrói e repara de forma determinística os spritesheets do Herói #02 Edwin
(Humano e Forma Anão) sem os defeitos introduzidos por scripts antigos de recorte:

- Humano (células 224x224, escala 1:1 nativa do PixelLab, foot_y = 204, 6 quadros curados):
  * attack_{down,side,up}.png     (6q): cast_lunge — empurrão de duas mãos / feixe (IMPACT_FRAME = 2)
  * cast_jab_{down,side,up}.png   (6q): jab rápido de 1 mão (IMPACT_FRAME = 2)
  * cast_sweep_{down,side,up}.png (6q): varredura marcial cruzada (IMPACT_FRAME = 3)
  * cast_slam_{down,side,up}.png  (6q): invocação pesada / slam no chão (IMPACT_FRAME = 3)
  * walk_side.png                 (4q): PixelLab human_walk_side_4f (sem fio preto na canela)
  * walk_down.png / walk_up.png: mantidos intactos (já limpos e aprovados).

- Anão (células 224x224, foot_y = 204, altura corporal ~126 px):
  * dwarf/attack_side.png (5 quadros): PixelLab pl_dwarf_attack_side_v3 (sem buraco na coxa)
  * dwarf/attack_down.png (5 quadros): PixelLab pl_dwarf_attack_down_v3 + preenchimento dos furos de pele nas mãos
  * dwarf/attack_up.png   (4 quadros): PixelLab pl_dwarf_attack_up + braceletes #52311E em F2/F3
  * dwarf/walk_down.png   (4 quadros): raw limpo via flood-fill de borda (sem comer branco interno das mãos)
  * dwarf/walk_side.png   (4 quadros): raw limpo via flood-fill de borda (sem rabiscos no tornozelo)
  * dwarf/walk_up.png: mantido intacto (já limpo, 46 cores).

Uso:
    python tools/rebuild_edwin_sheets.py
"""
from __future__ import annotations

import math
import os
import statistics
import sys
import urllib.request
from collections import deque
from pathlib import Path

from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from process_edwin_sprites import (
    core_body_bbox,
    body_cx_in_frame,
    crisp_pixel_finish,
    split_four_blobs,
    clean_sheet_bg,
)
from process_edwin_sprites_v2 import _recolor_dwarf_attack_up_cuffs
from fix_dwarf_anchor_and_wrists import paint_anatomical_wrist_cuff

ROOT = Path(__file__).resolve().parents[1]
EDWIN_DIR = ROOT / "lion-harp-game/assets/sprites/game2d/edwin"
DWARF_DIR = EDWIN_DIR / "dwarf"

RAW_DWARF_DIR = Path(
    r"C:\Users\Vi\.gemini\antigravity\brain\393d2989-7671-4810-a958-e60c2b1cac4e\scratch\edwin_raw"
)
PL_CACHE_DIR = Path(
    r"C:\Users\Vi\.t3\userdata\providers\antigravity\ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32\antigravity-acp\brain\373bf52a-e3bc-4a7f-baf3-af0f20943c97\scratch\pl_downloads"
)

PL_SOURCES = {
    "human_cast_side": (
        "https://backblaze.pixellab.ai/file/pixellab-characters/477b3334-c5e9-4254-b40e-4b8011f163a0/94390242-fa45-493a-8834-e4109e55ce65/animations/cdaaa162-5e3c-4267-953a-d3725dbbb128/east/{i}.png?t=1797300775062",
        8,
    ),
    "human_cast_down": (
        "https://backblaze.pixellab.ai/file/pixellab-characters/477b3334-c5e9-4254-b40e-4b8011f163a0/94390242-fa45-493a-8834-e4109e55ce65/animations/7889df68-8bbd-4cdd-8ec8-179fbe40d3a0/south/{i}.png?t=1797300873982",
        8,
    ),
    "human_cast_up": (
        "https://backblaze.pixellab.ai/file/pixellab-characters/477b3334-c5e9-4254-b40e-4b8011f163a0/94390242-fa45-493a-8834-e4109e55ce65/animations/6e0db5de-5042-47bc-a841-4a1ed2cca307/north/{i}.png?t=1797300967557",
        8,
    ),
    "human_walk_side": (
        "https://backblaze.pixellab.ai/file/pixellab-characters/477b3334-c5e9-4254-b40e-4b8011f163a0/94390242-fa45-493a-8834-e4109e55ce65/animations/9b187252-b325-4eb3-8961-b88151bc19db/east/{i}.png?t=1796680052968",
        4,
    ),
}

CELL_SIZE = 224
FOOT_Y = 204


def _fetch_if_missing(name: str) -> list[Image.Image]:
    url_tpl, count = PL_SOURCES[name]
    sub = PL_CACHE_DIR / name
    sub.mkdir(parents=True, exist_ok=True)
    frames: list[Image.Image] = []
    for i in range(count):
        dst = sub / f"f{i}.png"
        if not dst.exists():
            req = urllib.request.Request(
                url_tpl.format(i=i),
                headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"},
            )
            with urllib.request.urlopen(req, timeout=30) as resp:
                dst.write_bytes(resp.read())
        frames.append(Image.open(dst).convert("RGBA"))
    return frames


def _pack_native_frames(frames: list[Image.Image], fw: int = CELL_SIZE, fh: int = CELL_SIZE, foot_y: int = FOOT_Y) -> Image.Image:
    """Empacota quadros PixelLab em escala 1:1 (zero resize), alinhando sola em foot_y."""
    sheet = Image.new("RGBA", (fw * len(frames), fh), (0, 0, 0, 0))
    for i, fr in enumerate(frames):
        bb = fr.getbbox()
        cropped = fr.crop(bb) if bb else fr
        # Garante alfa binário limpo sem alterar cores nativas
        px = cropped.load()
        for y in range(cropped.height):
            for x in range(cropped.width):
                r, g, b, a = px[x, y]
                px[x, y] = (0, 0, 0, 0) if a < 120 else (r, g, b, 255)

        _, _, _, by1 = core_body_bbox(cropped)
        cx = body_cx_in_frame(cropped)
        paste_x = round(i * fw + fw * 0.5 - cx)
        paste_y = foot_y - by1
        paste_x = max(i * fw + 1, min((i + 1) * fw - cropped.width - 1, paste_x))
        paste_y = max(2, min(fh - cropped.height - 1, paste_y))
        sheet.paste(cropped, (paste_x, paste_y), cropped)
    return sheet


def _fill_skin_hand_holes(frames: list[Image.Image]) -> list[Image.Image]:
    """Preenche exclusivamente buracos fechados cercados por pixels de pele (sem tocar o exterior)."""
    out: list[Image.Image] = []
    for fr in frames:
        im = fr.copy()
        w, h = im.size
        px = im.load()

        ext = [[False] * w for _ in range(h)]
        q: deque[tuple[int, int]] = deque()
        for x in range(w):
            for y in (0, h - 1):
                if px[x, y][3] < 128 and not ext[y][x]:
                    ext[y][x] = True
                    q.append((x, y))
        for y in range(h):
            for x in (0, w - 1):
                if px[x, y][3] < 128 and not ext[y][x]:
                    ext[y][x] = True
                    q.append((x, y))
        while q:
            ux, uy = q.popleft()
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = ux + dx, uy + dy
                if 0 <= nx < w and 0 <= ny < h and not ext[ny][nx] and px[nx, ny][3] < 128:
                    ext[ny][nx] = True
                    q.append((nx, ny))

        seen = [[False] * w for _ in range(h)]
        for y in range(h):
            for x in range(w):
                if ext[y][x] or seen[y][x] or px[x, y][3] >= 128:
                    continue
                comp: list[tuple[int, int]] = []
                border: list[tuple[int, int, int]] = []
                cq: deque[tuple[int, int]] = deque([(x, y)])
                seen[y][x] = True
                while cq:
                    ux, uy = cq.popleft()
                    comp.append((ux, uy))
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nx, ny = ux + dx, uy + dy
                        if 0 <= nx < w and 0 <= ny < h:
                            if not ext[ny][nx] and not seen[ny][nx] and px[nx, ny][3] < 128:
                                seen[ny][nx] = True
                                cq.append((nx, ny))
                            elif px[nx, ny][3] >= 128:
                                border.append(px[nx, ny][:3])

                # Considera borda não-preta para distinguir mão (pele clara) de folga entre membros
                bright = [c for c in border if max(c) > 55]
                if not bright:
                    continue
                ar = sum(c[0] for c in bright) / len(bright)
                ag = sum(c[1] for c in bright) / len(bright)
                ab = sum(c[2] for c in bright) / len(bright)
                is_skin_border = ar > 130 and ag > 85 and ar > ag and (ar - ab) > 25
                if is_skin_border or len(comp) <= 4:
                    for cx, cy in comp:
                        # Realce de pele na região superior/esquerda do buraco, tom médio no restante
                        px[cx, cy] = (219, 165, 138, 255) if cy <= min(p[1] for p in comp) + 3 else (186, 130, 103, 255)
        out.append(im)
    return out


def _clean_white_sheet_preserve_highlights(path: Path) -> Image.Image:
    """Remove fundo branco externo por flood-fill + apenas bolsos internos puros (>= 12 px),
    preservando brilhos claros de olhos, frascos e nós dos dedos.
    """
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    px = im.load()

    def is_white_bg(x: int, y: int) -> bool:
        r, g, b, a = px[x, y]
        if a < 20:
            return True
        sat = max(r, g, b) - min(r, g, b)
        lum = 0.299 * r + 0.587 * g + 0.114 * b
        return lum > 224 and sat < 24

    ext = [[False] * w for _ in range(h)]
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_white_bg(x, y):
                ext[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if is_white_bg(x, y) and not ext[y][x]:
                ext[y][x] = True
                q.append((x, y))
    while q:
        ux, uy = q.popleft()
        px[ux, uy] = (0, 0, 0, 0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = ux + dx, uy + dy
            if 0 <= nx < w and 0 <= ny < h and not ext[ny][nx] and is_white_bg(nx, ny):
                ext[ny][nx] = True
                q.append((nx, ny))

    # Remove apenas bolsos brancos internos maiores (>= 12 px, entre braço/capa ou botas)
    seen = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if not ext[y][x] and not seen[y][x]:
                r, g, b, a = px[x, y]
                if a >= 20 and r > 235 and g > 235 and b > 235 and (max(r, g, b) - min(r, g, b)) < 18:
                    comp: list[tuple[int, int]] = []
                    cq: deque[tuple[int, int]] = deque([(x, y)])
                    seen[y][x] = True
                    while cq:
                        ux, uy = cq.popleft()
                        comp.append((ux, uy))
                        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                            nx, ny = ux + dx, uy + dy
                            if 0 <= nx < w and 0 <= ny < h and not ext[ny][nx] and not seen[ny][nx]:
                                cr, cg, cb, ca = px[nx, ny]
                                if ca >= 20 and cr > 235 and cg > 235 and cb > 235 and (max(cr, cg, cb) - min(cr, cg, cb)) < 18:
                                    seen[ny][nx] = True
                                    cq.append((nx, ny))
                    if len(comp) >= 12:
                        for cx, cy in comp:
                            px[cx, cy] = (0, 0, 0, 0)
    return im


def _pack_scaled_frames(blobs: list[Image.Image], target_body_h: int, fw: int = CELL_SIZE, fh: int = CELL_SIZE, foot_y: int = FOOT_Y) -> Image.Image:
    hs = []
    for b in blobs:
        _, y0, _, y1 = core_body_bbox(b)
        hs.append(max(1, y1 - y0 + 1))
    scale = target_body_h / statistics.median(hs)
    sheet = Image.new("RGBA", (fw * len(blobs), fh), (0, 0, 0, 0))
    for i, b in enumerate(blobs):
        nw = max(1, round(b.width * scale))
        nh = max(1, round(b.height * scale))
        scaled = crisp_pixel_finish(b.resize((nw, nh), Image.LANCZOS))
        _, _, _, by1 = core_body_bbox(scaled)
        cx = body_cx_in_frame(scaled)
        paste_x = max(i * fw + 1, min((i + 1) * fw - scaled.width - 1, round(i * fw + fw * 0.5 - cx)))
        paste_y = max(2, min(fh - scaled.height - 1, foot_y - by1))
        sheet.paste(scaled, (paste_x, paste_y), scaled)
    return sheet


def _split_grid(path: Path, cols: int, rows: int, count: int) -> list[Image.Image]:
    im = Image.open(path).convert("RGBA")
    cw = im.width // cols
    ch = im.height // rows
    out = []
    for idx in range(count):
        r, c = idx // cols, idx % cols
        cell = im.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
        out.append(cell)
    return out


def _split_strip(path: Path, cols: int) -> list[Image.Image]:
    im = Image.open(path).convert("RGBA")
    fw = im.width // cols
    return [im.crop((i * fw, 0, (i + 1) * fw, im.height)) for i in range(cols)]


def _harmonize_walk_side_cloak(frames: list[Image.Image]) -> list[Image.Image]:
    """Suaviza o vermelho vivo #CC563E da capa em folhas PixelLab para o terracota
    desbotado canônico (#9D463A / #823B35 / #5C2824), harmonizando com walk_down e walk_up
    sem alterar tons de pele.
    """
    out: list[Image.Image] = []
    for fr in frames:
        im = fr.copy()
        px = im.load()
        w, h = im.size
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                if a < 120:
                    continue
                if r >= 168 and (r - g) >= 62 and (r - b) >= 62:
                    px[x, y] = (157, 70, 58, a)
                elif 130 <= r < 168 and (r - g) >= 54 and (r - b) >= 54 and g < 90:
                    px[x, y] = (130, 59, 53, a)
        out.append(im)
    return out


def _load_cached_frames(name: str, count: int = 8) -> list[Image.Image]:
    sub = PL_CACHE_DIR / name
    frames: list[Image.Image] = []
    for i in range(count):
        dst = sub / f"f{i}.png"
        if not dst.exists():
            raise FileNotFoundError(f"Quadro em cache ausente: {dst}")
        frames.append(Image.open(dst).convert("RGBA"))
    return frames


def _strip_small_components(fr: Image.Image, min_size: int = 50) -> Image.Image:
    """Remove componentes opacos desconectados menores que `min_size` px (ex.: fiapos de smear)."""
    im = fr.copy()
    w, h = im.size
    px = im.load()
    seen = [[False] * w for _ in range(h)]
    comps: list[list[tuple[int, int]]] = []
    for y in range(h):
        for x in range(w):
            if seen[y][x] or px[x, y][3] < 40:
                continue
            comp: list[tuple[int, int]] = []
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[y][x] = True
            while q:
                ux, uy = q.popleft()
                comp.append((ux, uy))
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                    nx, ny = ux + dx, uy + dy
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and px[nx, ny][3] >= 40:
                        seen[ny][nx] = True
                        q.append((nx, ny))
            comps.append(comp)
    if len(comps) > 1:
        comps.sort(key=len, reverse=True)
        for comp in comps[1:]:
            if len(comp) < min_size:
                for cx, cy in comp:
                    px[cx, cy] = (0, 0, 0, 0)
    return im


def _clean_lunge_north_halo(fr: Image.Image) -> Image.Image:
    """Remove apenas o halo claro/pêssego desenhado acima da coroa em lunge_north[1..4],
    preservando cabelo castanho e capa terracota.
    """
    im = fr.copy()
    w, h = im.size
    px = im.load()
    for y in range(min(72, h)):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 40:
                continue
            # Halo de cima da cabeça: qualquer tom claro/pêssego/branco acima de y=58,
            # ou anel pastel de alta luminância até y=72 (nunca toca na capa em y>=76).
            is_brown_hair = r < 145 and g < 98 and b < 72
            is_above_crown = y < 58 and not is_brown_hair
            is_pastel_ring = y < 72 and r >= 185 and g >= 135 and b >= 95
            if is_above_crown or is_pastel_ring:
                px[x, y] = (0, 0, 0, 0)
    return _strip_small_components(im, min_size=50)


def _build_breathing_idle(frame: Image.Image, waist_ratio: float = 0.54, chest_ratio: float = 0.36) -> list[Image.Image]:
    """Gera 4 quadros sutis de respiração (exala -> inspira -> pico -> acomoda)
    em 1:1 nearest-neighbor com alfa binário e pés travados em foot_y.
    """
    packed = _pack_native_frames([frame])
    base = packed.crop((0, 0, CELL_SIZE, CELL_SIZE))
    bb = base.getbbox()
    if not bb:
        return [base.copy() for _ in range(4)]
    _, y0, _, y1 = bb
    bh = max(1, y1 - y0)
    waist_y = y0 + round(bh * waist_ratio)
    chest_y = y0 + round(bh * chest_ratio)

    def _lift_upper(im: Image.Image, cut_y: int, px_up: int) -> Image.Image:
        out = im.copy()
        if px_up <= 0:
            return out
        src = im.load()
        dst = out.load()
        # Limpa faixa superior deslocada
        for y in range(max(0, y0 - px_up - 1), cut_y):
            for x in range(CELL_SIZE):
                dst[x, y] = (0, 0, 0, 0)
        # Move região acima de cut_y para cima
        for y in range(y0, cut_y):
            ny = y - px_up
            if 0 <= ny < CELL_SIZE:
                for x in range(CELL_SIZE):
                    dst[x, ny] = src[x, y]
        # Preenche fenda criada em [cut_y - px_up, cut_y) replicando a linha estável da cintura
        fill_row = max(0, min(CELL_SIZE - 1, cut_y))
        for y in range(max(0, cut_y - px_up), cut_y):
            for x in range(CELL_SIZE):
                dst[x, y] = src[x, fill_row]
        return out

    def _sway_lower_cloak(im: Image.Image, dx: int) -> Image.Image:
        if dx == 0:
            return im
        out = im.copy()
        src = im.load()
        dst = out.load()
        # Sutil deslocamento lateral apenas na bainha inferior da capa (y entre 72% e 90% da altura)
        sy0 = y0 + round(bh * 0.72)
        sy1 = y0 + round(bh * 0.90)
        for y in range(sy0, sy1):
            for x in range(CELL_SIZE):
                r, g, b, a = src[x, y]
                if a >= 120 and (r - g) >= 32 and (r - b) >= 32 and r >= 70:
                    # Apenas borda externa da capa (evita abrir buraco no meio)
                    l_ext = x > 0 and src[x - 1, y][3] < 120
                    r_ext = x < CELL_SIZE - 1 and src[x + 1, y][3] < 120
                    if (dx < 0 and l_ext) or (dx > 0 and r_ext):
                        nx = x + dx
                        if 0 <= nx < CELL_SIZE and src[nx, y][3] < 120:
                            dst[nx, y] = (r, g, b, 255)
        return out

    f0 = base.copy()
    f1 = _lift_upper(base, waist_y, 1)
    f2 = _sway_lower_cloak(_lift_upper(_lift_upper(base, waist_y, 1), chest_y, 1), 1)
    f3 = _sway_lower_cloak(_lift_upper(base, waist_y, 1), -1)
    return [f0, f1, f2, f3]


def _is_walk_down_symmetric(sheet: Image.Image) -> bool:
    if sheet.size != (CELL_SIZE * 4, CELL_SIZE):
        return False
    def _is_cloak(r: int, g: int, b: int, a: int) -> bool:
        return a >= 100 and (r - g) >= 32 and (r - b) >= 32 and r >= 75
    boots = []
    for i in range(4):
        c = sheet.crop((i * CELL_SIZE, 0, (i + 1) * CELL_SIZE, CELL_SIZE))
        p = c.load()
        xs = [x for y in range(132, 162) for x in range(CELL_SIZE) if p[x, y][3] >= 100 and not _is_cloak(*p[x, y]) and sum(p[x, y][:3]) > 60]
        cx = int(sum(xs) / len(xs)) if xs else CELL_SIZE // 2
        ly = max((y for y in range(150, CELL_SIZE) for x in range(cx) if p[x, y][3] >= 100 and not _is_cloak(*p[x, y])), default=-1)
        ry = max((y for y in range(150, CELL_SIZE) for x in range(cx, CELL_SIZE) if p[x, y][3] >= 100 and not _is_cloak(*p[x, y])), default=-1)
        boots.append((ly, ry))
    return (boots[0][1] > boots[0][0] + 4 and boots[1][1] > boots[1][0] + 10
            and boots[2][0] > boots[2][1] + 4 and boots[3][0] > boots[3][1] + 10)


def _build_symmetric_walk_down(walk_down_path: Path) -> Image.Image:
    """Reordena e simetriza walk_down.png em 4 quadros 224x224 (foot_y=204):
    F0 = contato R (L erguida ~8px), F1 = passada alta R (L erguida ~17px),
    F2 = contato L (R erguida ~9px, quadro real F3),
    F3 = passada alta L (corpo superior + capa de F2 + pernas/botas espelhadas de F1).
    Idempotente: preserva se já estiver reconstruído e simétrico.
    """
    cur = Image.open(walk_down_path).convert("RGBA")
    if _is_walk_down_symmetric(cur):
        return cur
    fw = cur.width // 4
    packed = _pack_native_frames([cur.crop((i * fw, 0, (i + 1) * fw, cur.height)) for i in range(4)])
    cs = [packed.crop((i * CELL_SIZE, 0, (i + 1) * CELL_SIZE, CELL_SIZE)) for i in range(4)]

    def _is_cloak(r: int, g: int, b: int, a: int) -> bool:
        return a >= 100 and (r - g) >= 32 and (r - b) >= 32 and r >= 75

    def _is_leg(r: int, g: int, b: int, a: int) -> bool:
        return a >= 100 and not _is_cloak(r, g, b, a)

    def _leg_cx(im: Image.Image) -> int:
        p = im.load()
        xs = [x for y in range(136, 162) for x in range(CELL_SIZE) if _is_leg(*p[x, y]) and sum(p[x, y][:3]) > 70]
        return round(sum(xs) / len(xs)) if xs else CELL_SIZE // 2

    def _mirror_legs(base_im: Image.Image, src_im: Image.Image, y_start: int = 142, half_w: int = 21) -> Image.Image:
        src_cx = _leg_cx(src_im)
        dst_cx = _leg_cx(base_im)
        res = base_im.copy()
        rp = res.load()
        bp = base_im.load()
        sp = src_im.load()
        cor_l = max(0, dst_cx - half_w)
        cor_r = min(CELL_SIZE - 1, dst_cx + half_w)
        for y in range(y_start, CELL_SIZE):
            for x in range(cor_l, cor_r + 1):
                if _is_leg(*bp[x, y]):
                    has_l_cloak = any(_is_cloak(*bp[lx, y]) for lx in range(max(0, x - 28), x))
                    has_r_cloak = any(_is_cloak(*bp[rx, y]) for rx in range(x + 1, min(CELL_SIZE, x + 28)))
                    if y <= 183 and has_l_cloak and has_r_cloak:
                        rp[x, y] = (92, 40, 36, 255)
                    else:
                        rp[x, y] = (0, 0, 0, 0)
        for y in range(y_start, CELL_SIZE):
            for sx in range(max(0, src_cx - half_w), min(CELL_SIZE, src_cx + half_w + 1)):
                r, g, b, a = sp[sx, y]
                if not _is_leg(r, g, b, a):
                    continue
                dx = dst_cx + (src_cx - sx)
                if 0 <= dx < CELL_SIZE:
                    rp[dx, y] = (r, g, b, 255)
        return _strip_small_components(res, min_size=12)

    f0, f1, f2, f3 = cs[0], cs[1], cs[3], _mirror_legs(cs[2], cs[1])
    out = Image.new("RGBA", (CELL_SIZE * 4, CELL_SIZE), (0, 0, 0, 0))
    for i, fr in enumerate((f0, f1, f2, f3)):
        out.paste(fr, (i * CELL_SIZE, 0))
    return out


def _build_symmetric_dwarf_walk_down(sheet: Image.Image) -> Image.Image:
    """Simetriza dwarf/walk_down.png em 4 quadros 224x224 (foot_y=204):
    F0 = passada alta L, F1 = contato L, F2 = passada alta R (pernas espelhadas de F2),
    F3 = contato R (pernas espelhadas de F3). Preserva livro, adaga e abas da capa.
    """
    def _is_cloak(r: int, g: int, b: int, a: int) -> bool:
        return a >= 100 and r >= 78 and (r - g) >= 34 and (r - b) >= 36 and (g - b) <= 12

    def _is_leg(r: int, g: int, b: int, a: int) -> bool:
        if a < 100 or _is_cloak(r, g, b, a):
            return False
        if r > 180 and g > 160 and b > 120 and (r - b) > 25:
            return False
        return True

    def _mirror_dwarf_legs(base_im: Image.Image, y_start: int, half_w: int = 28) -> Image.Image:
        p = base_im.load()
        xs = [
            x
            for y in range(y_start, min(CELL_SIZE, y_start + 10))
            for x in range(90, 137)
            if p[x, y][3] >= 100 and p[x, y][2] > p[x, y][0] + 4 and p[x, y][2] >= 45
        ]
        cx = round((min(xs) + max(xs)) / 2) if xs else 114
        res = base_im.copy()
        rp = res.load()

        mask = [[False] * CELL_SIZE for _ in range(CELL_SIZE)]
        for y in range(y_start, CELL_SIZE):
            for side in (-1, 1):
                for d in range(0 if side == 1 else 1, half_w + 1):
                    x = cx + side * d
                    if not (0 <= x < CELL_SIZE):
                        break
                    r, g, b, a = p[x, y]
                    if _is_cloak(r, g, b, a):
                        if y <= 190 and d >= 10:
                            break
                        continue
                    if a < 100:
                        if y <= 185 and d >= 12:
                            break
                        continue
                    if _is_leg(r, g, b, a):
                        mask[y][x] = True

        for y in range(y_start, CELL_SIZE):
            for x in range(max(0, cx - half_w), min(CELL_SIZE, cx + half_w + 1)):
                if not mask[y][x]:
                    continue
                l_col = next((p[lx, y][:3] for lx in range(x - 1, max(-1, x - 34), -1) if _is_cloak(*p[lx, y])), None)
                r_col = next((p[rx, y][:3] for rx in range(x + 1, min(CELL_SIZE, x + 34)) if _is_cloak(*p[rx, y])), None)
                if y <= 190 and l_col is not None and r_col is not None:
                    pick = l_col if sum(l_col) <= sum(r_col) else r_col
                    rp[x, y] = (pick[0], pick[1], pick[2], 255)
                else:
                    rp[x, y] = (0, 0, 0, 0)

        for y in range(y_start, CELL_SIZE):
            for sx in range(max(0, cx - half_w), min(CELL_SIZE, cx + half_w + 1)):
                if not mask[y][sx]:
                    continue
                dx = 2 * cx - sx
                if 0 <= dx < CELL_SIZE:
                    r, g, b, _ = p[sx, y]
                    rp[dx, y] = (r, g, b, 255)

        return _strip_small_components(res, min_size=12)

    fs = [sheet.crop((i * CELL_SIZE, 0, (i + 1) * CELL_SIZE, CELL_SIZE)) for i in range(4)]
    out_fs = [fs[0], fs[1], _mirror_dwarf_legs(fs[2], 170), _mirror_dwarf_legs(fs[3], 174)]
    out = Image.new("RGBA", (CELL_SIZE * 4, CELL_SIZE), (0, 0, 0, 0))
    for i, fr in enumerate(out_fs):
        out.paste(fr, (i * CELL_SIZE, 0))
    return out


def _export_edwin_dwarf_neutral(dw_sheet: Image.Image, dst: Path, frame_idx: int = 1) -> tuple[int, int]:
    """Exporta edwin_dwarf.png recortado e limpo a partir do quadro neutro de dwarf/walk_down.png."""
    fr = dw_sheet.crop((frame_idx * CELL_SIZE, 0, (frame_idx + 1) * CELL_SIZE, CELL_SIZE))
    bb = fr.getbbox()
    cropped = fr.crop(bb) if bb else fr
    px = cropped.load()
    for y in range(cropped.height):
        for x in range(cropped.width):
            r, g, b, a = px[x, y]
            px[x, y] = (0, 0, 0, 0) if a < 128 else (r, g, b, 255)
    cropped.save(dst)
    return cropped.size


def _walk_up_frame0() -> Image.Image:
    wu = Image.open(EDWIN_DIR / "walk_up.png").convert("RGBA")
    fw = wu.width // 4
    return wu.crop((0, 0, fw, wu.height))


def main() -> None:
    print("== Reconstruindo Edwin Humano (1:1 nativo PixelLab, celulas 224x224, 6q curados) ==")
    human_cast_side = _fetch_if_missing("human_cast_side")
    human_cast_down = _fetch_if_missing("human_cast_down")
    human_cast_up = _fetch_if_missing("human_cast_up")
    jab_south = _load_cached_frames("edwin_cast_jab_south")
    jab_east = _load_cached_frames("edwin_cast_jab_east")
    jab_north = _load_cached_frames("edwin_cast_jab_north")
    sweep_south = _load_cached_frames("edwin_cast_sweep_south")
    sweep_east = _load_cached_frames("edwin_cast_sweep_east")
    sweep_north = _load_cached_frames("edwin_cast_sweep_north")
    slam_south = _load_cached_frames("edwin_cast_slam_south")
    slam_east = _load_cached_frames("edwin_cast_slam_east")
    slam_north = _load_cached_frames("edwin_cast_slam_north")
    lunge_south = _load_cached_frames("edwin_lunge_south")
    lunge_north = _load_cached_frames("edwin_lunge_north")
    wu0 = _walk_up_frame0()

    # Locomocao frontal simetrica (4q, 224x224, foot_y=204)
    wd_sheet = _build_symmetric_walk_down(EDWIN_DIR / "walk_down.png")
    wd_sheet.save(EDWIN_DIR / "walk_down.png")
    print(f"  OK lion-harp-game/assets/sprites/game2d/edwin/walk_down.png -> {wd_sheet.size} (4q)")

    # Idles com respiracao sutil de 4 quadros (896x224, foot_y=204)
    edwin_idle_front = Image.open(EDWIN_DIR.parent / "edwin.png").convert("RGBA")
    idle_targets = {
        "idle_down.png": _build_breathing_idle(edwin_idle_front),
        "idle_side.png": _build_breathing_idle(_harmonize_walk_side_cloak([_strip_small_components(jab_east[1], 40)])[0]),
        "idle_up.png":   _build_breathing_idle(_harmonize_walk_side_cloak([slam_north[0]])[0]),
    }
    for rel, frs in idle_targets.items():
        sheet = Image.new("RGBA", (CELL_SIZE * len(frs), CELL_SIZE), (0, 0, 0, 0))
        for i, fr in enumerate(frs):
            sheet.paste(fr, (i * CELL_SIZE, 0))
        dst = EDWIN_DIR / rel
        sheet.save(dst)
        print(f"  OK {dst.relative_to(ROOT).as_posix():52s} -> {sheet.size} ({len(frs)}q)")

    human_targets = {
        # Familia cast_jab (IMPACT_FRAME = 2): coil -> release -> follow-through -> recover
        "cast_jab_down.png": [jab_south[0], human_cast_down[1], jab_south[2], jab_south[4], human_cast_down[6], human_cast_down[7]],
        "cast_jab_side.png": [_strip_small_components(jab_east[1], 40), jab_east[3], jab_east[5], jab_east[7], jab_east[4], jab_east[2]],
        "cast_jab_up.png":   [jab_north[0], jab_north[1], jab_north[3], jab_north[2], human_cast_up[7], wu0],
        # Familia cast_sweep (IMPACT_FRAME = 3): neutral -> coil -> wide windup -> sweep -> recover
        "cast_sweep_down.png": [sweep_south[0], sweep_south[2], sweep_south[3], _strip_small_components(sweep_south[5], 50), human_cast_down[6], human_cast_down[7]],
        "cast_sweep_side.png": [sweep_east[0], _strip_small_components(sweep_east[2], 40), sweep_east[3], sweep_east[6], sweep_east[7], sweep_east[1]],
        "cast_sweep_up.png":   [wu0, sweep_north[0], sweep_north[1], sweep_north[3], human_cast_up[6], human_cast_up[7]],
        # Familia cast_slam (IMPACT_FRAME = 3): neutral -> raise -> apex -> slam -> rise/recover
        "cast_slam_down.png": [slam_south[0], slam_south[1], slam_south[3], slam_south[4], human_cast_down[6], human_cast_down[7]],
        "cast_slam_side.png": [slam_east[0], slam_east[1], slam_east[3], _strip_small_components(slam_east[4], 50), slam_east[7], human_cast_side[7]],
        "cast_slam_up.png":   [slam_north[0], slam_north[2], slam_north[4], slam_north[5], slam_north[7], human_cast_up[7]],
        # Familia attack / cast_lunge (IMPACT_FRAME = 2): neutral -> coil -> thrust -> follow-through -> recover
        "attack_down.png": [lunge_south[0], lunge_south[1], lunge_south[2], lunge_south[6], human_cast_down[6], human_cast_down[7]],
        "attack_side.png": [human_cast_side[0], human_cast_side[2], human_cast_side[3], human_cast_side[5], human_cast_side[6], human_cast_side[7]],
        "attack_up.png":   [
            human_cast_up[0],
            human_cast_up[1],
            human_cast_up[2],
            human_cast_up[4],
            human_cast_up[6],
            human_cast_up[7],
        ],
        # Locomocao lateral
        "walk_side.png": _harmonize_walk_side_cloak(_fetch_if_missing("human_walk_side")),
    }
    for rel, frs in human_targets.items():
        if rel != "walk_side.png":
            frs = _harmonize_walk_side_cloak(frs)
        sheet = _pack_native_frames(frs)
        dst = EDWIN_DIR / rel
        sheet.save(dst)
        print(f"  OK {dst.relative_to(ROOT).as_posix():52s} -> {sheet.size} ({len(frs)}q)")

    print("\n== Reparando Edwin Anao (raws limpos, sem furos nem cortes destrutivos) ==")
    # 1. dwarf/attack_side.png (5 quadros intactos do PixelLab 3x2)
    d_atk_side = _split_grid(RAW_DWARF_DIR / "pl_dwarf_attack_side_v3.png", 3, 2, 5)
    sh_d_side = _pack_native_frames(d_atk_side)
    sh_d_side.save(DWARF_DIR / "attack_side.png")
    print(f"  OK edwin/dwarf/attack_side.png                         -> {sh_d_side.size} (5q)")

    # 2. dwarf/attack_down.png (5 quadros + preenchimento dos furos internos de mao)
    d_atk_down = _fill_skin_hand_holes(_split_strip(RAW_DWARF_DIR / "pl_dwarf_attack_down_v3.png", 5))
    sh_d_down = _pack_native_frames(d_atk_down)
    sh_d_down.save(DWARF_DIR / "attack_down.png")
    print(f"  OK edwin/dwarf/attack_down.png                         -> {sh_d_down.size} (5q)")

    # 3. dwarf/attack_up.png (4 quadros intactos + braceletes marrom em F2/F3)
    d_atk_up = _recolor_dwarf_attack_up_cuffs(_split_strip(RAW_DWARF_DIR / "pl_dwarf_attack_up.png", 4))
    sh_d_up = _pack_native_frames(d_atk_up)
    sh_d_up.save(DWARF_DIR / "attack_up.png")
    print(f"  OK edwin/dwarf/attack_up.png                           -> {sh_d_up.size} (4q)")

    # 4. dwarf/walk_down.png (flood-fill seguro que preserva brilhos das maos + braceletes)
    cleaned_dw_down = _clean_white_sheet_preserve_highlights(RAW_DWARF_DIR / "dwarf_walk_down.png")
    blobs_dw_down = split_four_blobs(cleaned_dw_down)
    sh_dw_down = _pack_scaled_frames(blobs_dw_down, 126)
    for fi in range(4):
        ox = fi * CELL_SIZE
        # Pulso direito do sprite (esquerda do frame) e pulso esquerdo
        paint_anatomical_wrist_cuff(sh_dw_down, ox + 64, 122, ox + 90, 165, thickness=6)
        paint_anatomical_wrist_cuff(sh_dw_down, ox + 132, 122, ox + 162, 165, thickness=6)
    sh_dw_down = _build_symmetric_dwarf_walk_down(sh_dw_down)
    sh_dw_down.save(DWARF_DIR / "walk_down.png")
    print(f"  OK edwin/dwarf/walk_down.png                           -> {sh_dw_down.size} (4q simetrico)")
    dwarf_sz = _export_edwin_dwarf_neutral(sh_dw_down, EDWIN_DIR.parent / "edwin_dwarf.png", frame_idx=1)
    print(f"  OK edwin_dwarf.png                                     -> {dwarf_sz} (frame neutro limpo)")

    # 5. dwarf/walk_side.png (flood-fill seguro, zero rabiscos no tornozelo)
    cleaned_dw_side = _clean_white_sheet_preserve_highlights(RAW_DWARF_DIR / "dwarf_walk_side.png")
    blobs_dw_side = split_four_blobs(cleaned_dw_side)
    sh_dw_side = _pack_scaled_frames(blobs_dw_side, 126)
    sh_dw_side.save(DWARF_DIR / "walk_side.png")
    print(f"  OK edwin/dwarf/walk_side.png                           -> {sh_dw_side.size} (4q)")


if __name__ == "__main__":
    main()
