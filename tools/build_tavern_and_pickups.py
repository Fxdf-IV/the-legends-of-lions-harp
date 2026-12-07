#!/usr/bin/env python3
"""
Gera e/ou processa o lote final de props HD-2D da Taverna, coletáveis, projéteis e
pilares exclusivos por bioma em lion-harp-game/assets/sprites/game2d/, além de montar
a folha de auditoria em scratch/tavern_pickups_contact_sheet.png.
"""

from __future__ import annotations

import math
import random
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(r"c:\Users\Vi\Projetos\the-legends-of-lions-harp")
OUT_DIR = ROOT / "lion-harp-game/assets/sprites/game2d"
SCRATCH = Path(r"C:\Users\Vi\.gemini\antigravity\brain\95ab0e2a-ea9b-43e8-ac4f-88e3d4e923c5\scratch")
RAW_TAVERN = SCRATCH / "tavern_raw"
CONTACT_SHEET = SCRATCH / "tavern_pickups_contact_sheet.png"

OUTLINE = (22, 18, 26, 255)


def _avg_corner_bg(im: Image.Image) -> tuple[float, float, float]:
    w, h = im.size
    px = im.load()
    samples: list[tuple[int, int, int]] = []
    for y in range(min(6, h)):
        for x in range(min(6, w)):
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


def remove_border_background(im: Image.Image, color_tol: float = 48.0) -> Image.Image:
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    bg_r, bg_g, bg_b = _avg_corner_bg(im)

    def is_bg(x: int, y: int) -> bool:
        r, g, b, a = px[x, y]
        if a < 16:
            return True
        dist = math.sqrt((r - bg_r) ** 2 + (g - bg_g) ** 2 + (b - bg_b) ** 2)
        sat = max(r, g, b) - min(r, g, b)
        lum = 0.299 * r + 0.587 * g + 0.114 * b
        return dist <= color_tol and sat < 42 and lum > 168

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

    # Remove ilhas minúsculas isoladas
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
                for vx, vy in ((ux - 1, uy), (ux + 1, uy), (ux, uy - 1), (ux, uy + 1)):
                    if 0 <= vx < w and 0 <= vy < h:
                        vidx = vy * w + vx
                        if not seen[vidx] and px[vx, vy][3] > 0:
                            seen[vidx] = 1
                            cq.append((vx, vy))
            if len(comp) < 14:
                for ux, uy in comp:
                    px[ux, uy] = (0, 0, 0, 0)

    # Descontamina borda clara 1px
    to_dark: list[tuple[int, int]] = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if px[x - 1, y][3] == 0 or px[x + 1, y][3] == 0 or px[x, y - 1][3] == 0 or px[x, y + 1][3] == 0:
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                if lum > 155 or a < 210:
                    to_dark.append((x, y))
    for x, y in to_dark:
        px[x, y] = (24, 20, 26, 255)

    bbox = im.getbbox()
    return im.crop(bbox) if bbox else im


def fit_box(im: Image.Image, target_w: int, target_h: int) -> Image.Image:
    bbox = im.getbbox()
    if bbox:
        im = im.crop(bbox)
    w, h = im.size
    scale = min(target_w / max(1, w), target_h / max(1, h))
    nw = max(1, int(round(w * scale)))
    nh = max(1, int(round(h * scale)))
    resized = im.resize((nw, nh), Image.Resampling.LANCZOS)
    # Crisp pixel alpha
    px = resized.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = px[x, y]
            px[x, y] = (0, 0, 0, 0) if a < 115 else (r, g, b, 255)
    canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    canvas.alpha_composite(resized, ((target_w - nw) // 2, target_h - nh))
    return canvas


def build_biome_pillars() -> None:
    """Deriva pillar_frost.png e pillar_plague.png do pillar.png HD-2D mantendo silhueta e escala 47x140."""
    base = Image.open(OUT_DIR / "pillar.png").convert("RGBA")
    w, h = base.size

    # Frost pillar: pedra azulada fria + crostas de gelo ciano + brilho no capitel e estalactites
    frost = base.copy()
    fpx = frost.load()
    rng = random.Random(42)
    for y in range(h):
        for x in range(w):
            r, g, b, a = fpx[x, y]
            if a == 0:
                continue
            lum = (r + g + b) / 3.0
            if lum < 40:
                fpx[x, y] = (18, 22, 34, a)
                continue
            nr = int(min(255, r * 0.72 + 12))
            ng = int(min(255, g * 0.90 + 26))
            nb = int(min(255, b * 1.18 + 48))
            # Camada de gelo no topo do capitel (y < 24) e base inferior (y > 118)
            if (y < 20 and lum > 80) or (y > 122 and lum > 75 and (x + y) % 3 != 0):
                nr = min(255, nr + 70)
                ng = min(255, ng + 82)
                nb = min(255, nb + 75)
            # Veio de gelo brilhante na banda central
            elif 42 <= y <= 108 and 16 <= x <= 31 and ((x * 3 + y) % 17 == 0):
                nr, ng, nb = 140, 225, 255
            fpx[x, y] = (nr, ng, nb, a)
    # Estalactites de gelo sob o capitel
    d = ImageDraw.Draw(frost)
    for sx, sy, ln in [(9, 32, 8), (15, 34, 6), (31, 34, 7), (37, 32, 9)]:
        for k in range(ln):
            col = (180, 240, 255, 255) if k < ln - 2 else (105, 195, 235, 255)
            d.point((sx, sy + k), fill=col)
            if k < ln // 2:
                d.point((sx + 1, sy + k), fill=(115, 195, 230, 255))
    frost.save(OUT_DIR / "pillar_frost.png")

    # Plague pillar: pedra esverdeada úmida + veios néon tóxicos + musgo e cogumelos na base/capitel
    plague = base.copy()
    ppx = plague.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = ppx[x, y]
            if a == 0:
                continue
            lum = (r + g + b) / 3.0
            if lum < 40:
                ppx[x, y] = (18, 24, 18, a)
                continue
            nr = int(min(255, r * 0.72 + 10))
            ng = int(min(255, g * 1.02 + 22))
            nb = int(min(255, b * 0.68 + 8))
            # Musgo no capitel e na base
            if (y < 22 and (x * 5 + y * 3) % 7 < 3 and lum > 65) or (y > 118 and (x + y) % 4 == 0):
                nr, ng, nb = 58, 128, 52
            ppx[x, y] = (nr, ng, nb, a)
    dp = ImageDraw.Draw(plague)
    # Runa/rachadura verde-tóxica brilhando no fuste
    crack_pts = [(22, 72), (23, 76), (25, 80), (24, 84), (22, 88), (21, 93), (23, 97)]
    for px0, py0 in crack_pts:
        dp.point((px0, py0), fill=(132, 255, 92, 255))
        dp.point((px0 + 1, py0), fill=(72, 195, 64, 255))
    # Pequenos cogumelos bioluminescentes na base e no capitel
    for mx, my in [(10, 122), (35, 118), (11, 14)]:
        dp.rectangle([mx, my, mx + 3, my + 1], fill=(110, 245, 98, 255))
        dp.point((mx + 1, my + 2), fill=(70, 140, 74, 255))
        dp.point((mx + 1, my - 1), fill=(26, 40, 24, 255))
    plague.save(OUT_DIR / "pillar_plague.png")
    print("Built pillar_frost.png & pillar_plague.png")


def _add_dark_outline(im: Image.Image, col: tuple[int, int, int, int] = OUTLINE) -> Image.Image:
    w, h = im.size
    src = im.load()
    out = im.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] > 0:
                continue
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 180:
                    dst[x, y] = col
                    break
    return out


def build_pickups_and_projectiles() -> None:
    """Pixel art HD-2D direto em grade exata para pickups (21-24px), projéteis e tocha."""
    # 1. gold.png (21x21): pilha de 3 moedas douradas nítidas
    g = Image.new("RGBA", (21, 21), (0, 0, 0, 0))
    d = ImageDraw.Draw(g)
    # Moeda traseira esq
    d.ellipse([2, 6, 12, 15], fill=(208, 142, 34, 255))
    d.ellipse([3, 6, 11, 12], fill=(246, 198, 72, 255))
    # Moeda traseira dir
    d.ellipse([8, 7, 18, 16], fill=(190, 124, 28, 255))
    d.ellipse([9, 7, 17, 13], fill=(242, 190, 62, 255))
    # Moeda frontal destaque
    d.ellipse([4, 9, 15, 18], fill=(214, 148, 36, 255))
    d.ellipse([5, 9, 14, 15], fill=(255, 224, 108, 255))
    d.point((8, 11), fill=(255, 252, 210, 255))
    d.point((9, 11), fill=(255, 252, 210, 255))
    d.point((10, 12), fill=(215, 146, 38, 255))
    _add_dark_outline(g).save(OUT_DIR / "gold.png")

    # 2. xp_gem.png (21x27): cristal losango ciano facetado
    xp = Image.new("RGBA", (21, 27), (0, 0, 0, 0))
    dx = ImageDraw.Draw(xp)
    dx.polygon([(10, 2), (17, 13), (10, 24), (3, 13)], fill=(48, 178, 232, 255))
    dx.polygon([(10, 2), (10, 24), (3, 13)], fill=(88, 224, 255, 255))
    dx.polygon([(10, 2), (10, 13), (17, 13)], fill=(36, 140, 204, 255))
    dx.polygon([(10, 13), (17, 13), (10, 24)], fill=(24, 104, 172, 255))
    dx.polygon([(10, 6), (13, 13), (10, 19), (7, 13)], fill=(195, 248, 255, 255))
    dx.point((8, 9), fill=(255, 255, 255, 255))
    dx.point((9, 8), fill=(255, 255, 255, 255))
    _add_dark_outline(xp).save(OUT_DIR / "xp_gem.png")

    # 3. xp_gem_big.png (24x30): cristal grande azul-real + borda dourada no núcleo
    xpb = Image.new("RGBA", (24, 30), (0, 0, 0, 0))
    dxb = ImageDraw.Draw(xpb)
    dxb.polygon([(12, 2), (20, 14), (12, 27), (4, 14)], fill=(64, 196, 255, 255))
    dxb.polygon([(12, 2), (12, 27), (4, 14)], fill=(116, 238, 255, 255))
    dxb.polygon([(12, 14), (20, 14), (12, 27)], fill=(32, 114, 196, 255))
    dxb.polygon([(12, 7), (16, 14), (12, 21), (8, 14)], fill=(224, 252, 255, 255))
    dxb.point((10, 10), fill=(255, 255, 255, 255))
    dxb.point((11, 9), fill=(255, 255, 255, 255))
    _add_dark_outline(xpb).save(OUT_DIR / "xp_gem_big.png")

    # 4. projectile.png (20x20): orbe arcano afiado para tiros de inimigo
    pr = Image.new("RGBA", (20, 20), (0, 0, 0, 0))
    dpr = ImageDraw.Draw(pr)
    dpr.ellipse([3, 3, 16, 16], fill=(42, 185, 195, 255))
    dpr.ellipse([5, 5, 14, 14], fill=(128, 245, 235, 255))
    dpr.ellipse([7, 7, 12, 12], fill=(235, 255, 252, 255))
    _add_dark_outline(pr, (18, 38, 52, 255)).save(OUT_DIR / "projectile.png")

    # 5. boss_orb.png (24x24): orbe necrótico com braços em espiral para rotação no projectile.gd
    bo = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    dbo = ImageDraw.Draw(bo)
    for ang_deg in (0, 90, 180, 270):
        a0 = math.radians(ang_deg)
        for r in range(5, 11):
            a = a0 + (r - 5) * 0.22
            px0 = int(round(12 + math.cos(a) * r))
            py0 = int(round(12 + math.sin(a) * r))
            dbo.ellipse([px0 - 1, py0 - 1, px0 + 1, py0 + 1], fill=(168, 58, 224, 255))
    dbo.ellipse([6, 6, 17, 17], fill=(198, 76, 244, 255))
    dbo.ellipse([8, 8, 15, 15], fill=(246, 178, 255, 255))
    dbo.ellipse([10, 10, 13, 13], fill=(255, 245, 255, 255))
    _add_dark_outline(bo, (36, 12, 48, 255)).save(OUT_DIR / "boss_orb.png")

    # 6. torch.png (24x54): arandela medieval de ferro forjado com cesto para o fogo PixelFX em y=-34
    tr = Image.new("RGBA", (24, 54), (0, 0, 0, 0))
    dtr = ImageDraw.Draw(tr)
    # Suporte na parede (y=36..48)
    dtr.rectangle([9, 36, 14, 48], fill=(74, 78, 88, 255))
    dtr.rectangle([10, 38, 13, 46], fill=(106, 112, 124, 255))
    # Haste de madeira/ferro (y=18..38)
    dtr.rectangle([10, 18, 13, 38], fill=(112, 68, 40, 255))
    dtr.line([(11, 19), (11, 37)], fill=(154, 98, 58, 255))
    # Cesto/taça superior da tocha (y=10..19)
    dtr.polygon([(6, 10), (17, 10), (15, 19), (8, 19)], fill=(64, 68, 78, 255))
    dtr.line([(6, 10), (17, 10)], fill=(138, 146, 160, 255))
    # Brasa quente no cesto
    dtr.rectangle([8, 10, 15, 12], fill=(238, 118, 36, 255))
    dtr.rectangle([10, 10, 13, 11], fill=(255, 210, 90, 255))
    _add_dark_outline(tr).save(OUT_DIR / "torch.png")
    print("Built gold, xp_gem, xp_gem_big, projectile, boss_orb, torch")


def make_forge_variants(base_clean: Image.Image) -> None:
    """Gera forge_0..3 (120x102) coerentes a partir de uma forja base HD-2D limpa."""
    base = fit_box(base_clean, 120, 102)
    w, h = base.size
    # forge_0: apagada / fria (tons escuros acinzentados onde havia brasa laranja)
    f0 = base.copy()
    px0 = f0.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px0[x, y]
            if a == 0:
                continue
            # Apagar pixels quentes/laranja da boca da fornalha
            if r > 150 and r - b > 65:
                avg = int((r * 0.25 + g * 0.25 + b * 0.2) * 0.65)
                px0[x, y] = (avg, avg, avg + 4, a)
            else:
                px0[x, y] = (int(r * 0.85), int(g * 0.85), int(b * 0.88), a)
    f0.save(OUT_DIR / "forge_0.png")

    # forge_1: brasas iniciais (brilho mais contido)
    f1 = base.copy()
    px1 = f1.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px1[x, y]
            if a == 0:
                continue
            if r > 170 and r - b > 70:
                px1[x, y] = (int(r * 0.82), int(g * 0.66), int(b * 0.6), a)
    f1.save(OUT_DIR / "forge_1.png")

    # forge_2: forja viva padrão (imagem base nítida)
    base.save(OUT_DIR / "forge_2.png")

    # forge_3: forja mestra (detalhes de ferro reforçados para dourado/brasa intensa)
    f3 = base.copy()
    px3 = f3.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px3[x, y]
            if a == 0:
                continue
            if r > 160 and r - b > 60:
                px3[x, y] = (min(255, int(r * 1.12)), min(255, int(g * 1.15)), min(255, b + 16), a)
            elif y < h // 2 and 42 <= x <= 78 and max(r, g, b) > 95 and abs(r - b) < 25:
                # Ornamento dourado na coifa/arco
                px3[x, y] = (min(255, r + 48), min(255, g + 26), max(0, b - 24), a)
    f3.save(OUT_DIR / "forge_3.png")
    print("Built forge_0..3 (120x102)")


def make_altar_variants(base_clean: Image.Image) -> None:
    """Gera altar_0..3 (96x96) coerentes a partir de um altar rúnico base HD-2D limpo."""
    base = fit_box(base_clean, 96, 96)
    w, h = base.size
    # altar_0: adormecido (sem brilho ciano)
    a0 = base.copy()
    px0 = a0.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px0[x, y]
            if a == 0:
                continue
            if b > 140 and b - r > 35:
                lum = int(0.3 * r + 0.5 * g + 0.2 * b) // 2 + 24
                px0[x, y] = (lum, lum + 3, lum + 8, a)
            else:
                px0[x, y] = (int(r * 0.88), int(g * 0.88), int(b * 0.90), a)
    a0.save(OUT_DIR / "altar_0.png")

    # altar_1: despertar sutil
    a1 = base.copy()
    px1 = a1.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px1[x, y]
            if a == 0:
                continue
            if b > 145 and b - r > 40:
                px1[x, y] = (int(r * 0.85), int(g * 0.85), int(b * 0.88), a)
    a1.save(OUT_DIR / "altar_1.png")

    # altar_2: runas ativas
    base.save(OUT_DIR / "altar_2.png")

    # altar_3: altar elevado com ornamentos dourados e brilho intenso
    a3 = base.copy()
    px3 = a3.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px3[x, y]
            if a == 0:
                continue
            if b > 135 and b - r > 35:
                px3[x, y] = (min(255, r + 30), min(255, g + 34), min(255, b + 30), a)
            elif y < int(h * 0.42) and (x < 28 or x > 68) and r > 80:
                px3[x, y] = (min(255, r + 42), min(255, g + 26), max(0, b - 18), a)
    a3.save(OUT_DIR / "altar_3.png")
    print("Built altar_0..3 (96x96)")


def process_raw_tavern_props() -> None:
    """Processa imagens brutas em scratch/tavern_raw/ -> game2d/*.png nas dimensões exatas."""
    raw_specs = {
        "anvil": (72, 42),
        "table": (108, 66),
        "barrel": (48, 60),
        "harp_sign": (84, 72),
        "brazier": (44, 56),
    }
    for name, (tw, th) in raw_specs.items():
        found = None
        for ext in (".png", ".jpg", ".jpeg", ".webp"):
            p = RAW_TAVERN / f"{name}{ext}"
            if p.is_file():
                found = p
                break
        if found:
            clean = remove_border_background(Image.open(found))
            out = fit_box(clean, tw, th)
            out.save(OUT_DIR / f"{name}.png")
            print(f"Processed {name}.png ({tw}x{th}) from {found.name}")

    for base_name, fn in [("forge", make_forge_variants), ("altar", make_altar_variants)]:
        for ext in (".png", ".jpg", ".jpeg", ".webp"):
            p = RAW_TAVERN / f"{base_name}{ext}"
            if p.is_file():
                clean = remove_border_background(Image.open(p))
                fn(clean)
                break


def build_contact_sheet() -> None:
    names = [
        "forge_0", "forge_1", "forge_2", "forge_3",
        "altar_0", "altar_1", "altar_2", "altar_3",
        "anvil", "table", "barrel", "harp_sign",
        "brazier", "torch", "pillar_frost", "pillar_plague",
        "gold", "xp_gem", "xp_gem_big", "projectile", "boss_orb",
    ]
    cols = 4
    cell_w, cell_h = 180, 175
    rows = math.ceil(len(names) / cols)
    sheet = Image.new("RGBA", (cols * cell_w + 20, rows * cell_h + 20), (30, 34, 40, 255))
    draw = ImageDraw.Draw(sheet)

    for idx, name in enumerate(names):
        p = OUT_DIR / f"{name}.png"
        if not p.is_file():
            continue
        r = idx // cols
        c = idx % cols
        x0 = 10 + c * cell_w
        y0 = 10 + r * cell_h
        draw.rectangle([x0 + 4, y0 + 4, x0 + cell_w - 6, y0 + cell_h - 6], fill=(48, 42, 38, 255), outline=(92, 98, 108, 255))
        im = Image.open(p).convert("RGBA")
        # Ampliar sprites muito pequenos (<= 36px) em 2x NEAREST apenas na prévia para inspeção visual fácil
        disp = im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST) if max(im.size) <= 36 else im
        ix = x0 + (cell_w - disp.width) // 2
        iy = y0 + (cell_h - 24 - disp.height) // 2 + 4
        sheet.alpha_composite(disp, (ix, iy))
        draw.text((x0 + 10, y0 + cell_h - 24), f"{name} ({im.width}x{im.height})", fill=(235, 205, 130, 255))

    SCRATCH.mkdir(parents=True, exist_ok=True)
    sheet.save(CONTACT_SHEET)
    print(f"Saved contact sheet -> {CONTACT_SHEET}")


def main() -> None:
    build_biome_pillars()
    build_pickups_and_projectiles()
    process_raw_tavern_props()
    build_contact_sheet()


if __name__ == "__main__":
    main()
