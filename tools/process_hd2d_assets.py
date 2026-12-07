#!/usr/bin/env python3
"""
Recorta, limpa fundo sólido, descontamina halo e padroniza os 14 novos sprites
HD-2D em lion-harp-game/assets/sprites/game2d/, além de gerar uma folha de
contato de auditoria em scratch/hd2d_contact_sheet.png.
"""

from __future__ import annotations

import math
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw

SCRATCH = Path(r"C:\Users\Vi\.gemini\antigravity\brain\95ab0e2a-ea9b-43e8-ac4f-88e3d4e923c5\scratch")
RAW_DIR = SCRATCH / "hd2d_raw"
OUT_DIR = Path(r"c:\Users\Vi\Projetos\the-legends-of-lions-harp\lion-harp-game\assets\sprites\game2d")
CONTACT_SHEET = SCRATCH / "hd2d_contact_sheet.png"

# name -> target_height_px
TARGETS: dict[str, int] = {
    # 3 Inimigos HD-2D
    "zombie_summoner": 220,
    "zombie_ranged": 218,
    "zombie_bomber": 184,
    # 11 Interativos & Props da Dungeon
    "chest_closed": 76,
    "chest_open": 76,
    "fountain_active": 110,
    "fountain_empty": 96,
    "altar_lore": 112,
    "altar_curse": 112,
    "portal_challenge": 128,
    "shrine_flame": 118,
    "shrine_frost": 118,
    "shrine_plague": 118,
    "pillar": 136,
}


def find_raw_image(name: str) -> Path | None:
    if not RAW_DIR.exists():
        return None
    for ext in (".png", ".jpg", ".jpeg", ".webp"):
        p = RAW_DIR / f"{name}{ext}"
        if p.is_file():
            return p
    return None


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


def remove_border_background(im: Image.Image, color_tol: float = 44.0) -> Image.Image:
    """Remove fundo claro conectado às 4 bordas sem tocar em brancos internos isolados."""
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    bg_r, bg_g, bg_b = _avg_corner_bg(im)

    def is_bg(x: int, y: int) -> bool:
        r, g, b, a = px[x, y]
        if a < 16:
            return True
        dist = math.sqrt((r - bg_r) ** 2 + (g - bg_g) ** 2 + (b - bg_b) ** 2)
        # Também exige que não seja um pixel saturado ou escuro forte
        sat = max(r, g, b) - min(r, g, b)
        lum = 0.299 * r + 0.587 * g + 0.114 * b
        return dist <= color_tol and sat < 38 and lum > 175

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

    # Remove ilhas opacas minúsculas isoladas (< 12 pixels)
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
            if len(comp) < 12:
                for ux, uy in comp:
                    px[ux, uy] = (0, 0, 0, 0)

    # Descontamina halo claro de 1px na borda externa
    border_halo: list[tuple[int, int]] = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            touches_alpha = (
                px[x - 1, y][3] == 0
                or px[x + 1, y][3] == 0
                or px[x, y - 1][3] == 0
                or px[x, y + 1][3] == 0
            )
            if touches_alpha:
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                sat = max(r, g, b) - min(r, g, b)
                if lum > 185 and sat < 35:
                    border_halo.append((x, y))
    for x, y in border_halo:
        px[x, y] = (0, 0, 0, 0)

    return im


def process_one(name: str, target_h: int) -> Image.Image | None:
    raw_p = find_raw_image(name)
    if raw_p is None:
        return None
    with Image.open(raw_p) as src:
        clean = remove_border_background(src)

    bbox = clean.getbbox()
    if bbox is None:
        raise RuntimeError(f"Imagem vazia após recorte: {raw_p}")
    cropped = clean.crop(bbox)
    cw, ch = cropped.size
    new_h = target_h
    new_w = max(12, round(cw * (new_h / float(ch))))
    resized = cropped.resize((new_w, new_h), Image.Resampling.LANCZOS)

    # Binariza alfa para bordas crisp no TEXTURE_FILTER_NEAREST
    rpx = resized.load()
    for y in range(new_h):
        for x in range(new_w):
            r, g, b, a = rpx[x, y]
            if a < 140:
                rpx[x, y] = (0, 0, 0, 0)
            else:
                rpx[x, y] = (r, g, b, 255)

    # Margem limpa de 2px
    final = Image.new("RGBA", (new_w + 4, new_h + 4), (0, 0, 0, 0))
    final.alpha_composite(resized, (2, 2))
    out_path = OUT_DIR / f"{name}.png"
    final.save(out_path)
    print(f"OK {name:18s} -> {final.size[0]}x{final.size[1]} ({out_path.stat().st_size // 1024} KB)")
    return final


def build_contact_sheet(items: list[tuple[str, Image.Image]]) -> None:
    # Inclui azlan e zombie_elite como referências de estilo/escala
    refs: list[tuple[str, Image.Image]] = []
    for ref_name in ("azlan", "zombie_elite"):
        rp = OUT_DIR / f"{ref_name}.png"
        if rp.is_file():
            with Image.open(rp) as im:
                refs.append((f"REF:{ref_name}", im.convert("RGBA")))
    all_items = refs + items
    cols = 4
    cell_w, cell_h = 260, 280
    rows = (len(all_items) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell_w, rows * cell_h), (28, 41, 43, 255))
    draw = ImageDraw.Draw(sheet)

    for idx, (label, sprite) in enumerate(all_items):
        r = idx // cols
        c = idx % cols
        x0, y0 = c * cell_w, r * cell_h
        draw.rectangle([x0 + 6, y0 + 6, x0 + cell_w - 6, y0 + cell_h - 6], outline=(89, 96, 82, 255), width=2)
        draw.text((x0 + 14, y0 + 12), f"{label} ({sprite.width}x{sprite.height})", fill=(240, 228, 200, 255))
        # Centraliza no quadrado útil sem distorcer (reduz se maior que 230x220)
        sw, sh = sprite.size
        scale = min(1.0, 230.0 / max(1, sw), 220.0 / max(1, sh))
        if scale < 1.0:
            disp = sprite.resize((int(sw * scale), int(sh * scale)), Image.Resampling.NEAREST)
        else:
            disp = sprite
        px = x0 + (cell_w - disp.width) // 2
        py = y0 + 38 + (230 - disp.height) // 2
        sheet.alpha_composite(disp, (px, py))

    CONTACT_SHEET.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(CONTACT_SHEET)
    print(f"Contact sheet salvo em: {CONTACT_SHEET}")


def main() -> int:
    processed: list[tuple[str, Image.Image]] = []
    for name, target_h in TARGETS.items():
        im = process_one(name, target_h)
        if im is not None:
            processed.append((name, im))
        else:
            print(f"MISSING RAW: {name}")
    if processed:
        build_contact_sheet(processed)
    print(f"Processados: {len(processed)}/{len(TARGETS)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
