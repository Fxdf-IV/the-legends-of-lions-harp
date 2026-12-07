#!/usr/bin/env python3
"""
Processa as 12 folhas nativas 4-quadros de Edwin (6 Forma Humana + 6 Forma Anão)
geradas em scratch/edwin_raw/ para lion-harp-game/assets/sprites/game2d/edwin/:
- Remove fundo sólido branco e bolsos brancos internos fechados.
- Segmenta os 4 quadros por componentes conectados 2D (preserva centelhas arcanas
  desconectadas próximas às mãos atribuindo-as ao corpo mais próximo).
- Padroniza escala proporcional ao Azlan (198 px):
  - Forma Humana: altura corporal ~174 px (1,78 m / 2,05 m = 87%)
  - Forma Anão: altura corporal ~126 px (1,30 m / 2,05 m = 63%)
- Aplica contorno externo 1px #040406 nítido sem halo claro e salva sheets 4x1.
- Gera folha de auditoria em scratch/edwin_audit_2x.png.
"""

from __future__ import annotations

import math
import statistics
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance

ROOT = Path(r"c:\Users\Vi\Projetos\the-legends-of-lions-harp")
EDWIN_DIR = ROOT / "lion-harp-game/assets/sprites/game2d/edwin"
DWARF_DIR = EDWIN_DIR / "dwarf"
RAW_DIR = Path(
    r"C:\Users\Vi\.gemini\antigravity\brain\393d2989-7671-4810-a958-e60c2b1cac4e\scratch\edwin_raw"
)
AUDIT_PATH = RAW_DIR.parent / "edwin_audit_2x.png"

# (src_name, dst_rel_path, target_body_h, frame_w, frame_h)
SHEETS = [
    ("human_walk_down_v2.png", "walk_down.png", 174, 180, 208),
    ("human_walk_up.png", "walk_up.png", 174, 180, 208),
    ("human_walk_side.png", "walk_side.png", 174, 180, 208),
    ("human_attack_down.png", "attack_down.png", 174, 192, 208),
    ("human_attack_up.png", "attack_up.png", 174, 192, 208),
    ("human_attack_side.png", "attack_side.png", 174, 192, 208),
    ("dwarf_walk_down.png", "dwarf/walk_down.png", 126, 180, 208),
    ("dwarf_walk_up.png", "dwarf/walk_up.png", 126, 180, 208),
    ("dwarf_walk_side.png", "dwarf/walk_side.png", 126, 180, 208),
    ("dwarf_attack_down.png", "dwarf/attack_down.png", 126, 192, 208),
    ("dwarf_attack_up.png", "dwarf/attack_up.png", 126, 192, 208),
    ("dwarf_attack_side.png", "dwarf/attack_side.png", 126, 192, 208),
]


def _avg_corner_bg(im: Image.Image) -> tuple[float, float, float]:
    w, h = im.size
    px = im.load()
    samples: list[tuple[int, int, int]] = []
    for y in range(min(8, h)):
        for x in range(min(8, w)):
            samples.append(px[x, y][:3])
            samples.append(px[w - 1 - x, y][:3])
            samples.append(px[x, h - 1 - y][:3])
            samples.append(px[w - 1 - x, h - 1 - y][:3])
    n = len(samples)
    return (
        sum(s[0] for s in samples) / n,
        sum(s[1] for s in samples) / n,
        sum(s[2] for s in samples) / n,
    )


def clean_sheet_bg(im: Image.Image) -> Image.Image:
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    bg_r, bg_g, bg_b = _avg_corner_bg(im)

    def is_bg(x: int, y: int) -> bool:
        r, g, b, a = px[x, y]
        if a < 20:
            return True
        dist = math.sqrt((r - bg_r) ** 2 + (g - bg_g) ** 2 + (b - bg_b) ** 2)
        sat = max(r, g, b) - min(r, g, b)
        lum = 0.299 * r + 0.587 * g + 0.114 * b
        return dist <= 52.0 and sat < 36 and lum > 185

    visited = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg(x, y):
                visited[y * w + x] = 1
                q.append((x, y))
    for y in range(1, h - 1):
        for x in (0, w - 1):
            if is_bg(x, y):
                visited[y * w + x] = 1
                q.append((x, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                idx = ny * w + nx
                if not visited[idx] and is_bg(nx, ny):
                    visited[idx] = 1
                    q.append((nx, ny))

    # Limpar bolsos brancos internos entre pernas/braços/capa (somente branco neutro puro)
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            sat = max(r, g, b) - min(r, g, b)
            lum = 0.299 * r + 0.587 * g + 0.114 * b
            if lum > 236 and sat < 14:
                px[x, y] = (0, 0, 0, 0)

    return im


def split_four_blobs(im: Image.Image) -> list[Image.Image]:
    """Segmenta os 4 personagens via componentes conectados 2D, anexando centelhas próximas."""
    w, h = im.size
    px = im.load()
    seen = bytearray(w * h)
    comps: list[tuple[int, float, float, list[tuple[int, int]]]] = []

    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if seen[idx] or px[x, y][3] <= 20:
                continue
            pts: list[tuple[int, int]] = []
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[idx] = 1
            while q:
                ux, uy = q.popleft()
                pts.append((ux, uy))
                for vx in range(max(0, ux - 2), min(w, ux + 3)):
                    for vy in range(max(0, uy - 2), min(h, uy + 3)):
                        vidx = vy * w + vx
                        if not seen[vidx] and px[vx, vy][3] > 20:
                            seen[vidx] = 1
                            q.append((vx, vy))
            if len(pts) >= 6:
                cx = sum(p[0] for p in pts) / len(pts)
                cy = sum(p[1] for p in pts) / len(pts)
                comps.append((len(pts), cx, cy, pts))

    majors = sorted(sorted(comps, key=lambda c: c[0], reverse=True)[:4], key=lambda c: c[1])
    groups: list[list[tuple[int, int]]] = [list(m[3]) for m in majors]
    major_bboxes = [
        (min(p[0] for p in g), min(p[1] for p in g), max(p[0] for p in g), max(p[1] for p in g))
        for g in groups
    ]
    major_keys = {(m[0], m[1], m[2]) for m in majors}

    for sz, cx, cy, pts in comps:
        if (sz, cx, cy) in major_keys:
            continue
        best_i = -1
        best_d = 1e9
        for i, (bx0, by0, bx1, by1) in enumerate(major_bboxes):
            dx = max(bx0 - cx, 0.0, cx - bx1)
            dy = max(by0 - cy, 0.0, cy - by1)
            d = math.hypot(dx, dy)
            if d < best_d:
                best_d = d
                best_i = i
        if best_i >= 0 and best_d <= 80.0:
            groups[best_i].extend(pts)

    blobs: list[Image.Image] = []
    for g in groups:
        x0 = max(0, min(p[0] for p in g) - 1)
        y0 = max(0, min(p[1] for p in g) - 1)
        x1 = min(w - 1, max(p[0] for p in g) + 1)
        y1 = min(h - 1, max(p[1] for p in g) + 1)
        sub = Image.new("RGBA", (x1 - x0 + 1, y1 - y0 + 1), (0, 0, 0, 0))
        spx = sub.load()
        for ux, uy in g:
            spx[ux - x0, uy - y0] = px[ux, uy]
        blobs.append(sub)
    return blobs


def core_body_bbox(blob: Image.Image) -> tuple[int, int, int, int]:
    """Mede altura do corpo ignorando centelhas soltas fora do contorno principal."""
    w, h = blob.size
    px = blob.load()
    seen = bytearray(w * h)
    best_pts: list[tuple[int, int]] = []
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if seen[idx] or px[x, y][3] <= 40:
                continue
            pts: list[tuple[int, int]] = []
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[idx] = 1
            while q:
                ux, uy = q.popleft()
                pts.append((ux, uy))
                for nx, ny in ((ux - 1, uy), (ux + 1, uy), (ux, uy - 1), (ux, uy + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        nidx = ny * w + nx
                        if not seen[nidx] and px[nx, ny][3] > 40:
                            seen[nidx] = 1
                            q.append((nx, ny))
            if len(pts) > len(best_pts):
                best_pts = pts
    if not best_pts:
        return (0, 0, w - 1, h - 1)
    return (
        min(p[0] for p in best_pts),
        min(p[1] for p in best_pts),
        max(p[0] for p in best_pts),
        max(p[1] for p in best_pts),
    )


def crisp_pixel_finish(im: Image.Image) -> Image.Image:
    r_ch, g_ch, b_ch, a_ch = im.split()
    rgb = ImageEnhance.Contrast(Image.merge("RGB", (r_ch, g_ch, b_ch))).enhance(1.14)
    rgb = ImageEnhance.Color(rgb).enhance(1.06)
    out = Image.merge("RGBA", (*rgb.split(), a_ch))
    w, h = out.size
    px = out.load()

    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 120:
                px[x, y] = (0, 0, 0, 0)
            else:
                px[x, y] = (r, g, b, 255)

    # Remover halos claros na borda e reforçar contorno #040406 sem engolir centelhas violetas
    outline_pts: list[tuple[int, int]] = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                # Contorno somente nos pixels adjacentes ao corpo (não ao redor de brilho roxo puro)
                has_solid = False
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nr, ng, nb, na = px[x + dx, y + dy]
                    if na > 0 and not (nb > nr + 35 and nb > ng + 40):
                        has_solid = True
                        break
                if has_solid:
                    outline_pts.append((x, y))
            else:
                touches_alpha = any(px[x + dx, y + dy][3] == 0 for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)))
                if touches_alpha:
                    sat = max(r, g, b) - min(r, g, b)
                    lum = 0.299 * r + 0.587 * g + 0.114 * b
                    if lum > 175 and sat < 35:
                        px[x, y] = (0, 0, 0, 0)
                    elif lum > 105 and sat < 32:
                        px[x, y] = (int(r * 0.25), int(g * 0.22), int(b * 0.24), 255)

    for x, y in outline_pts:
        px[x, y] = (4, 4, 6, 255)
    return out


def body_cx_in_frame(im: Image.Image) -> float:
    w, h = im.size
    px = im.load()
    ys = [y for y in range(h) for x in range(w) if px[x, y][3] > 20]
    if not ys:
        return w * 0.5
    min_y, max_y = min(ys), max(ys)
    bh = max(1, max_y - min_y)
    y0 = min_y + int(bh * 0.18)
    y1 = min_y + int(bh * 0.92)
    cols = [sum(1 for y in range(y0, y1 + 1) if px[x, y][3] > 25) for x in range(w)]
    m = max(cols) if cols else 0
    if m <= 0:
        return w * 0.5
    thr = m * 0.44
    ws = sum((c - thr) ** 2 for c in cols if c > thr)
    wxs = sum(((c - thr) ** 2) * (x + 0.5) for x, c in enumerate(cols) if c > thr)
    return wxs / ws if ws > 0 else w * 0.5


def process_one(src_name: str, dst_rel: str, target_body_h: int, fw: int, fh: int) -> Image.Image:
    raw = Image.open(RAW_DIR / src_name)
    cleaned = clean_sheet_bg(raw)
    blobs = split_four_blobs(cleaned)
    assert len(blobs) == 4, f"{src_name}: esperado 4 blobs, obteve {len(blobs)}"

    core_heights = []
    for b in blobs:
        _, y0, _, y1 = core_body_bbox(b)
        core_heights.append(max(1, y1 - y0 + 1))
    med_h = statistics.median(core_heights)
    scale = target_body_h / med_h

    sheet = Image.new("RGBA", (fw * 4, fh), (0, 0, 0, 0))
    foot_y = fh - 4

    for i, b in enumerate(blobs):
        nw = max(1, round(b.width * scale))
        nh = max(1, round(b.height * scale))
        if nw > fw - 4:
            # Clamp extremo mantendo proporção se centelha for muito larga
            pass
        scaled = crisp_pixel_finish(b.resize((nw, nh), Image.LANCZOS))
        bx0, by0, bx1, by1 = core_body_bbox(scaled)
        # Ancorar sola dos pés do corpo principal em foot_y
        paste_y = foot_y - by1
        cx = body_cx_in_frame(scaled)
        paste_x = round(i * fw + fw * 0.5 - cx)
        # Evitar vazar para frame vizinho
        min_x = i * fw + 1
        max_x = (i + 1) * fw - scaled.width - 1
        if min_x <= max_x:
            paste_x = max(min_x, min(max_x, paste_x))
        else:
            paste_x = i * fw + (fw - scaled.width) // 2
        paste_y = max(2, min(fh - scaled.height - 1, paste_y))
        sheet.paste(scaled, (paste_x, paste_y), scaled)

    dst = EDWIN_DIR / dst_rel
    dst.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(dst)
    print(f"OK {dst_rel}: {sheet.size} (scale={scale:.3f}, med_h={med_h:.1f})")
    return sheet


def main() -> None:
    results: list[tuple[str, Image.Image]] = []
    for src_name, dst_rel, target_h, fw, fh in SHEETS:
        sh = process_one(src_name, dst_rel, target_h, fw, fh)
        results.append((dst_rel, sh))

    # Auditoria visual 2x sobre #0e1417
    row_h = 228
    max_w = max(sh.width for _, sh in results)
    canvas = Image.new("RGBA", (max_w + 40, row_h * len(results) + 40), (14, 20, 23, 255))
    draw = ImageDraw.Draw(canvas)
    for idx, (label, sh) in enumerate(results):
        y = 20 + idx * row_h
        draw.text((20, y), label, fill=(220, 210, 185, 255))
        canvas.paste(sh, (20, y + 16), sh)
    canvas.save(AUDIT_PATH)
    print("Audit salvo em:", AUDIT_PATH)


if __name__ == "__main__":
    main()
