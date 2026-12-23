#!/usr/bin/env python3
"""
Trava de paleta HD-2D do Herói #02 Edwin.

Problema corrigido: 8 das 12 folhas de Edwin saíram da geração com milhares de cores
anti-aliased (3.6k–21.6k únicas), enquanto as 4 folhas aprovadas pelo autor mantêm a
disciplina pixel art de 46–79 cores. Isso quebra o §2 de `docs/personagens/heroi_02_edwin.md`
(22 cores estruturais + realces, 3 degraus tonais) e embaça a silhueta em `sprite_scale = 0.5`.

Solução: construir a paleta-mestre a partir das folhas limpas aprovadas (Humano e Anão,
separadamente) + rampas canônicas do guia, e remapear cada pixel das folhas ruidosas para
a cor mais próxima dessa paleta (distância RGB ponderada por luma), preservando o alfa binário.

Também remove pixels soltos (componentes desconectados minúsculos) em todas as folhas.

Uso:
  python tools/quantize_edwin_palette.py --preview   # grava só em scratch, não toca no repo
  python tools/quantize_edwin_palette.py --apply     # aplica nas folhas do jogo (com backup)
"""
from __future__ import annotations

import argparse
import shutil
import tempfile
from collections import Counter, deque
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
EDWIN_DIR = ROOT / "lion-harp-game/assets/sprites/game2d/edwin"
DWARF_DIR = EDWIN_DIR / "dwarf"
SCRATCH = Path(tempfile.gettempdir()) / "edwin_quantize"
BACKUP_DIR = SCRATCH / "edwin_pre_quantize"
PREVIEW_DIR = SCRATCH / "edwin_quantize_preview"

# Folhas já disciplinadas (aprovadas pelo autor) que definem a paleta de cada forma.
REFERENCE_SHEETS = {
    "human": [EDWIN_DIR / "walk_down.png"],
    "dwarf": [DWARF_DIR / "walk_up.png"],
}

# Folhas alvo que precisam ser remapeadas para a paleta-mestre e ter blobs limpos.
TARGET_SHEETS = {
    "human": [
        EDWIN_DIR / "walk_side.png",
        EDWIN_DIR / "walk_up.png",
        EDWIN_DIR / "attack_down.png",
        EDWIN_DIR / "attack_side.png",
        EDWIN_DIR / "attack_up.png",
        EDWIN_DIR / "cast_jab_down.png",
        EDWIN_DIR / "cast_jab_side.png",
        EDWIN_DIR / "cast_jab_up.png",
        EDWIN_DIR / "cast_sweep_down.png",
        EDWIN_DIR / "cast_sweep_side.png",
        EDWIN_DIR / "cast_sweep_up.png",
        EDWIN_DIR / "cast_slam_down.png",
        EDWIN_DIR / "cast_slam_side.png",
        EDWIN_DIR / "cast_slam_up.png",
        EDWIN_DIR / "cast_palm_down.png",
        EDWIN_DIR / "cast_palm_side.png",
        EDWIN_DIR / "cast_palm_up.png",
        EDWIN_DIR / "cast_claw_down.png",
        EDWIN_DIR / "cast_claw_side.png",
        EDWIN_DIR / "cast_claw_up.png",
        EDWIN_DIR / "cast_throw_down.png",
        EDWIN_DIR / "cast_throw_side.png",
        EDWIN_DIR / "cast_throw_up.png",
        EDWIN_DIR / "cast_channel_down.png",
        EDWIN_DIR / "cast_channel_side.png",
        EDWIN_DIR / "cast_channel_up.png",
    ],
    "dwarf": [
        DWARF_DIR / "walk_down.png",
        DWARF_DIR / "walk_side.png",
        DWARF_DIR / "attack_down.png",
        DWARF_DIR / "attack_side.png",
        DWARF_DIR / "attack_up.png",
    ],
}

# Rampas canônicas do guia visual (§2.3) — sempre presentes na paleta-mestre.
CANON_RAMPS = [
    (0x1D, 0x19, 0x18), (0x2E, 0x27, 0x25), (0x45, 0x3B, 0x37),   # couro escuro
    (0x23, 0x2B, 0x30), (0x37, 0x43, 0x4A), (0x51, 0x60, 0x69),   # linho ardósia
    (0x2A, 0x2C, 0x23), (0x3F, 0x41, 0x34), (0x57, 0x59, 0x48),   # calça oliva-ardósia
    (0x4A, 0x31, 0x21), (0x6B, 0x48, 0x32), (0x8C, 0x62, 0x47),   # cabelo / barba
    (0x8F, 0x5D, 0x46), (0xBA, 0x82, 0x67), (0xDB, 0xA5, 0x8A),   # pele
    (0x33, 0x1E, 0x12), (0x52, 0x31, 0x1E), (0x70, 0x45, 0x2B),   # couro sela
    (0x5C, 0x28, 0x24), (0x82, 0x3B, 0x35), (0xA3, 0x52, 0x4B),   # capa terracota
    (0x6E, 0x45, 0xB8), (0x9B, 0x6D, 0xFF), (0xC7, 0xA6, 0xFF),   # arcano selvagem
    (0x07, 0x09, 0x0C), (0x04, 0x04, 0x06),                        # contorno
    (0x9E, 0x7B, 0x42), (0xE5, 0xD9, 0xC0),                        # latão / pergaminho
    (0xEE, 0x9B, 0x55), (0x83, 0xCB, 0xD4),                        # vidro âmbar / ciano
]

MIN_REF_COUNT = 6       # cor da folha de referência precisa aparecer ao menos N vezes
MIN_BLOB_PX = 12        # componentes menores que isso (fora do corpo principal) são ruído
ALPHA_CUT = 128


def luma_weighted_dist(a: tuple[int, int, int], b: tuple[int, int, int]) -> float:
    dr = a[0] - b[0]
    dg = a[1] - b[1]
    db = a[2] - b[2]
    return 2.0 * dr * dr + 4.0 * dg * dg + 3.0 * db * db


def build_palette(form: str) -> list[tuple[int, int, int]]:
    counts: Counter = Counter()
    for sheet in REFERENCE_SHEETS[form]:
        img = Image.open(sheet).convert("RGBA")
        px = img.load()
        for y in range(img.height):
            for x in range(img.width):
                c = px[x, y]
                if c[3] >= ALPHA_CUT:
                    counts[c[:3]] += 1
    palette = [c for c, n in counts.items() if n >= MIN_REF_COUNT]
    for c in CANON_RAMPS:
        if c not in palette:
            palette.append(c)
    return palette


def quantize(img: Image.Image, palette: list[tuple[int, int, int]]) -> Image.Image:
    out = Image.new("RGBA", img.size)
    src = img.load()
    dst = out.load()
    cache: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    for y in range(img.height):
        for x in range(img.width):
            c = src[x, y]
            if c[3] < ALPHA_CUT:
                dst[x, y] = (0, 0, 0, 0)
                continue
            rgb = c[:3]
            hit = cache.get(rgb)
            if hit is None:
                best = palette[0]
                best_d = luma_weighted_dist(rgb, best)
                for p in palette[1:]:
                    d = luma_weighted_dist(rgb, p)
                    if d < best_d:
                        best_d = d
                        best = p
                cache[rgb] = best
                hit = best
            dst[x, y] = (hit[0], hit[1], hit[2], 255)
    return out


def infer_cols(img: Image.Image) -> int:
    w, h = img.size
    if h > 0 and w >= h * 2 and w % h == 0 and (w // h) in (4, 5, 6, 8):
        return w // h
    if w >= 512 and w % 4 == 0:
        return 4
    return 4


def strip_strays(img: Image.Image, cols: int | None = None) -> tuple[Image.Image, int]:
    """Remove componentes desconectados minúsculos, quadro a quadro."""
    out = img.copy()
    px = out.load()
    n_cols = cols if cols else infer_cols(out)
    fw = img.width // n_cols
    removed = 0
    for col in range(n_cols):
        x0, x1 = col * fw, (col + 1) * fw
        seen = [[False] * (x1 - x0) for _ in range(img.height)]
        comps: list[list[tuple[int, int]]] = []
        for y in range(img.height):
            for x in range(x0, x1):
                if seen[y][x - x0] or px[x, y][3] < ALPHA_CUT:
                    continue
                q = deque([(x, y)])
                seen[y][x - x0] = True
                comp = []
                while q:
                    cx, cy = q.popleft()
                    comp.append((cx, cy))
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                        nx, ny = cx + dx, cy + dy
                        if x0 <= nx < x1 and 0 <= ny < img.height and not seen[ny][nx - x0] and px[nx, ny][3] >= ALPHA_CUT:
                            seen[ny][nx - x0] = True
                            q.append((nx, ny))
                comps.append(comp)
        if not comps:
            continue
        comps.sort(key=len, reverse=True)
        for comp in comps[1:]:
            if len(comp) < MIN_BLOB_PX:
                for cx, cy in comp:
                    px[cx, cy] = (0, 0, 0, 0)
                removed += len(comp)
    return out, removed


def unique_colors(img: Image.Image) -> int:
    px = img.load()
    s = set()
    for y in range(img.height):
        for x in range(img.width):
            c = px[x, y]
            if c[3] >= ALPHA_CUT:
                s.add(c[:3])
    return len(s)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--apply", action="store_true", help="grava nas folhas do jogo (com backup)")
    ap.add_argument("--preview", action="store_true", help="grava só em scratch para auditoria")
    args = ap.parse_args()
    if not args.apply and not args.preview:
        args.preview = True

    out_dir = PREVIEW_DIR
    out_dir.mkdir(parents=True, exist_ok=True)
    if args.apply:
        BACKUP_DIR.mkdir(parents=True, exist_ok=True)

    for form in ("human", "dwarf"):
        palette = build_palette(form)
        print(f"\n[{form}] paleta-mestre: {len(palette)} cores (de folhas aprovadas + rampas canônicas)")
        for sheet in TARGET_SHEETS[form]:
            img = Image.open(sheet).convert("RGBA")
            before = unique_colors(img)
            q = quantize(img, palette)
            q, removed = strip_strays(q, infer_cols(q))
            after = unique_colors(q)
            tag = f"{form}_{sheet.name}"
            q.save(out_dir / tag)
            print(f"   {sheet.relative_to(ROOT).as_posix():62s} {before:6d} -> {after:4d} cores, {removed:3d} px soltos")
            if args.apply:
                bak = BACKUP_DIR / tag
                if not bak.exists():
                    shutil.copy2(sheet, bak)
                q.save(sheet)

        # Folhas já limpas: só passam pela remoção de pixels soltos.
        for sheet in REFERENCE_SHEETS[form]:
            img = Image.open(sheet).convert("RGBA")
            cleaned, removed = strip_strays(img, infer_cols(img))
            if removed:
                print(f"   {sheet.relative_to(ROOT).as_posix():62s} (referência) {removed:3d} px soltos")
                cleaned.save(out_dir / f"{form}_ref_{sheet.name}")
                if args.apply:
                    bak = BACKUP_DIR / f"{form}_ref_{sheet.name}"
                    if not bak.exists():
                        shutil.copy2(sheet, bak)
                    cleaned.save(sheet)

    print(f"\nSaída: {out_dir}")
    if args.apply:
        print(f"Backups: {BACKUP_DIR}")


if __name__ == "__main__":
    main()
