#!/usr/bin/env python3
"""
Processa as folhas nativas 4-quadros geradas no Google Flow (scratch/azlan_walk_raw/)
em spritesheets oficiais limpos de Azlan com Espada Longa:
- Remove fundo sólido branco e halos residuais de anti-aliasing na borda externa.
- Segmenta os 4 quadros horizontais por vãos de colunas transparentes.
- Normaliza a escala corporal uniforme por direção (referência: axe/walk_side,
  azlan/walk_down e azlan/walk_up) preservando 100% os quadros nativos intactos.
- Recalcula anim_anchors.json e gera audit em zoom 2x sobre fundo #0e1417.
"""

from __future__ import annotations

import math
import statistics
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(r"c:\Users\Vi\Projetos\the-legends-of-lions-harp")
AZLAN_DIR = ROOT / "lion-harp-game/assets/sprites/game2d/azlan"
SCRATCH = Path(r"C:\Users\Vi\.gemini\antigravity\brain\95ab0e2a-ea9b-43e8-ac4f-88e3d4e923c5\scratch")
RAW_DIR = SCRATCH / "azlan_walk_raw"
AUDIT_V2 = SCRATCH / "azlan_sword_walk_v2_audit.png"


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
        return dist <= 56.0 and sat < 42 and lum > 170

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

    # Também limpar possíveis fundos brancos fechados entre braço/corpo/espada/cauda
    # (somente se quase branco puro: lum > 228 e sat < 18)
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            sat = max(r, g, b) - min(r, g, b)
            lum = 0.299 * r + 0.587 * g + 0.114 * b
            if lum > 230 and sat < 16:
                px[x, y] = (0, 0, 0, 0)

    # Remover pequenas ilhas isoladas (< 16 px)
    seen = bytearray(w * h)
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if seen[idx] or px[x, y][3] == 0:
                continue
            comp: list[tuple[int, int]] = []
            cq: deque[tuple[int, int]] = deque([(x, y)])
            seen[idx] = 1
            while cq:
                ux, uy = cq.popleft()
                comp.append((ux, uy))
                for vx in range(max(0, ux - 1), min(w, ux + 2)):
                    for vy in range(max(0, uy - 1), min(h, uy + 2)):
                        vidx = vy * w + vx
                        if not seen[vidx] and px[vx, vy][3] > 0:
                            seen[vidx] = 1
                            cq.append((vx, vy))
            if len(comp) < 16:
                for ux, uy in comp:
                    px[ux, uy] = (0, 0, 0, 0)

    # Descontaminar halo claro na borda externa (2 passes suaves: alpha < 160 vira contorno escuro, bordas muito claras escurecem)
    for _pass in range(2):
        erase: list[tuple[int, int]] = []
        darken: list[tuple[int, int]] = []
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                touches_alpha = (
                    px[x - 1, y][3] == 0 or px[x + 1, y][3] == 0 or
                    px[x, y - 1][3] == 0 or px[x, y + 1][3] == 0
                )
                if not touches_alpha:
                    continue
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                sat = max(r, g, b) - min(r, g, b)
                if (lum > 145 and sat < 35) or a < 140:
                    erase.append((x, y))
                elif lum > 95 and sat < 30:
                    darken.append((x, y))
        for x, y in erase:
            px[x, y] = (0, 0, 0, 0)
        for x, y in darken:
            r, g, b, a = px[x, y]
            px[x, y] = (int(r * 0.28), int(g * 0.25), int(b * 0.30), 255)

    return im


def split_four_blobs(im: Image.Image) -> list[Image.Image]:
    """Separa exatamente 4 personagens usando componentes conectados 2D (nunca vaza ponta da espada para o quadro vizinho)."""
    w, h = im.size
    px = im.load()

    # 1. Extrair todos os componentes conectados 8-vizinhos de pixels opacos (alpha > 20)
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
            if len(pts) >= 24:
                cx = sum(p[0] for p in pts) / len(pts)
                cy = sum(p[1] for p in pts) / len(pts)
                comps.append((len(pts), cx, cy, pts))

    # Os 4 maiores componentes são os 4 corpos ordenados da esquerda para a direita
    majors = sorted(sorted(comps, key=lambda c: c[0], reverse=True)[:4], key=lambda c: c[1])
    groups: list[list[tuple[int, int]]] = [list(m[3]) for m in majors]
    major_bboxes = [
        (min(p[0] for p in g), min(p[1] for p in g), max(p[0] for p in g), max(p[1] for p in g))
        for g in groups
    ]

    # Atribuir componentes secundários legítimos (ex.: cauda/ponta de espada desconectada) ao corpo mais próximo
    # Ignorar artefatos finos verticais na borda ou micro-ruídos isolados longe (> 35px) dos corpos
    major_ids = {id(m) for m in majors}
    for sz, cx, cy, pts in comps:
        if sz < 45:
            continue
        # Pular se já é um dos 4 principais
        if any(cx == m[1] and cy == m[2] and sz == m[0] for m in majors):
            continue
        # Calcular menor distância 2D do centroide/pontos ao bbox de cada corpo
        best_i = -1
        best_d = 1e9
        for i, (bx0, by0, bx1, by1) in enumerate(major_bboxes):
            dx = max(bx0 - cx, 0.0, cx - bx1)
            dy = max(by0 - cy, 0.0, cy - by1)
            d = math.hypot(dx, dy)
            if d < best_d:
                best_d = d
                best_i = i
        if best_i >= 0 and best_d <= 28.0:
            groups[best_i].extend(pts)

    crops: list[Image.Image] = []
    for pts in groups:
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        x0, x1 = max(0, min(xs) - 1), min(w - 1, max(xs) + 1)
        y0, y1 = max(0, min(ys) - 1), min(h - 1, max(ys) + 1)
        sub = Image.new("RGBA", (x1 - x0 + 1, y1 - y0 + 1), (0, 0, 0, 0))
        sp = sub.load()
        for ux, uy in pts:
            sp[ux - x0, uy - y0] = px[ux, uy]
        bbox = sub.getbbox()
        crops.append(sub.crop(bbox) if bbox else sub)
    return crops


def measure_core_scale(crop: Image.Image) -> float:
    w, h = crop.size
    px = crop.load()
    cnt = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 140:
                continue
            is_mane = (r < 42 and g < 42 and b < 46)
            is_fur = (r > 105 and 55 < g < 145 and b < 90 and (r - b) > 40)
            is_pants = (g > r + 6 and g > b + 6 and r < 145 and g < 165)
            is_cloth = (r > g + 30 and r > b + 28 and r > 75)
            if is_mane or is_fur or is_pants or is_cloth:
                cnt += 1
    return math.sqrt(max(1, cnt))


def body_anchor_x(crop: Image.Image) -> float:
    """Centro X do torso/quadril (faixa vertical de 30% a 65% da altura) imune à espada longa."""
    w, h = crop.size
    px = crop.load()
    y0, y1 = int(h * 0.25), int(h * 0.70)
    xs: list[int] = []
    for y in range(y0, y1):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 140:
                continue
            is_body = (
                (r < 45 and g < 45 and b < 48) or  # juba/contorno
                (r > 100 and 50 < g < 145 and b < 95 and (r - b) > 35) or  # pelo
                (r > g + 25 and r > b + 25 and r > 75) or  # túnica vermelha
                (g > r + 4 and g > b + 4 and r < 145)  # calça verde
            )
            if is_body:
                xs.append(x)
    return float(statistics.median(xs)) if xs else w * 0.5


def resize_crisp(im: Image.Image, scale: float) -> Image.Image:
    nw = max(1, int(round(im.width * scale)))
    nh = max(1, int(round(im.height * scale)))
    sc = im.resize((nw, nh), Image.Resampling.LANCZOS)
    px = sc.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = px[x, y]
            if a < 110:
                px[x, y] = (0, 0, 0, 0)
            else:
                px[x, y] = (r, g, b, 255)
    return sc


def build_direction(raw_name: str, out_name: str, ref_rel: str, fw: int, fh: int, ground_y: int, target_cx: float) -> None:
    raw = Image.open(RAW_DIR / raw_name)
    cleaned = clean_sheet_bg(raw)
    blobs = split_four_blobs(cleaned)

    # Medir mediana da escala corporal nos quadros de referência do jogo
    ref_im = Image.open(AZLAN_DIR / ref_rel).convert("RGBA")
    rw = ref_im.width // 4
    ref_scales = []
    for i in range(4):
        rf = ref_im.crop((i * rw, 0, (i + 1) * rw, ref_im.height))
        bb = rf.getbbox()
        if bb:
            ref_scales.append(measure_core_scale(rf.crop(bb)))
    target_sqrt = statistics.median(ref_scales)

    # Escala única uniforme para todos os 4 quadros gerados preservando exatamente suas proporções relativas
    raw_scales = [measure_core_scale(b) for b in blobs]
    scale = target_sqrt / statistics.median(raw_scales)
    print(f"{out_name}: target_sqrt={target_sqrt:.1f}, raw_med={statistics.median(raw_scales):.1f}, scale={scale:.3f}")

    # Calcular a altura máxima após escala para verificar margem inferior/superior
    scaled_blobs = [resize_crisp(b, scale) for b in blobs]
    max_h = max(sb.height for sb in scaled_blobs)
    if max_h > ground_y - 4:
        adj = (ground_y - 4) / max_h
        scale *= adj
        scaled_blobs = [resize_crisp(b, scale) for b in blobs]
        print(f"  clamped scale -> {scale:.3f} (max_h={max(sb.height for sb in scaled_blobs)})")

    sheet = Image.new("RGBA", (fw * 4, fh), (0, 0, 0, 0))
    for i, sb in enumerate(scaled_blobs):
        cx = body_anchor_x(sb)
        dx = int(round(target_cx - cx))
        dy = ground_y - sb.height
        # Garantir que nada saia pelas bordas do quadro
        dx = max(2, min(fw - sb.width - 2, dx))
        dy = max(2, min(fh - sb.height - 2, dy))
        sheet.alpha_composite(sb, (i * fw + dx, dy))

    sheet.save(AZLAN_DIR / "sword" / out_name)
    print(f"Saved azlan/sword/{out_name}: {sheet.size}")


def build_audit_v2() -> None:
    pairs = [
        ("REF: axe/walk_side (1024x220)", AZLAN_DIR / "axe/walk_side.png"),
        ("NOVO NATIVO: sword/walk_side (1024x220)", AZLAN_DIR / "sword/walk_side.png"),
        ("NOVO NATIVO: sword/walk_down (1024x224)", AZLAN_DIR / "sword/walk_down.png"),
        ("NOVO NATIVO: sword/walk_up (1024x208)", AZLAN_DIR / "sword/walk_up.png"),
    ]
    zoom = 2
    max_w = 1024 * zoom + 32
    row_hs = [Image.open(p).height * zoom + 44 for _, p in pairs]
    sheet = Image.new("RGBA", (max_w, sum(row_hs) + 16), (14, 20, 23, 255))
    draw = ImageDraw.Draw(sheet)

    y = 12
    for label, p in pairs:
        im = Image.open(p).convert("RGBA")
        big = im.resize((im.width * zoom, im.height * zoom), Image.Resampling.NEAREST)
        draw.text((16, y), label, fill=(217, 173, 96, 255))
        y += 20
        draw.rectangle([14, y, 14 + big.width, y + big.height], fill=(11, 17, 19, 255), outline=(65, 76, 82, 255))
        sheet.alpha_composite(big, (14, y))
        # Linha de piso dourada exatamente 3px acima da base (onde ficam as solas dos pés)
        fy = y + big.height - 6
        draw.line([(14, fy), (14 + big.width, fy)], fill=(217, 173, 96, 140))
        fw = big.width // 4
        for k in range(1, 4):
            draw.line([(14 + k * fw, y), (14 + k * fw, y + big.height)], fill=(120, 140, 160, 90))
        y += big.height + 24

    sheet.save(AUDIT_V2)
    print(f"Saved 2x dark-bg audit -> {AUDIT_V2}")


def main() -> None:
    build_direction("side_v1.png", "walk_side.png", "axe/walk_side.png", 256, 220, 217, 108.0)
    build_direction("down_v1.png", "walk_down.png", "walk_down.png", 256, 224, 221, 124.0)
    build_direction("up_v1.png", "walk_up.png", "walk_up.png", 256, 208, 205, 126.0)
    build_audit_v2()


if __name__ == "__main__":
    main()
