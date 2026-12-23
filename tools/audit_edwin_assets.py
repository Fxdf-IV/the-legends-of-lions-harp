#!/usr/bin/env python3
"""
Auditoria quantitativa dos spritesheets do Herói #02 Edwin (Humano + Anão).

Mede, por folha e por quadro:
  * bbox / linha de solo (foot_y) e desvio de baseline entre quadros;
  * movimento real entre quadros (diff global e diff restrito às pernas);
  * conformidade de paleta com as rampas canônicas de `docs/personagens/heroi_02_edwin.md`;
  * halo semitransparente e pixels soltos (componentes desconectados pequenos).

Uso: python tools/audit_edwin_assets.py
"""
from __future__ import annotations

from collections import deque
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
EDWIN_DIR = ROOT / "lion-harp-game/assets/sprites/game2d/edwin"
DWARF_DIR = EDWIN_DIR / "dwarf"

SHEETS = [
    ("human", EDWIN_DIR / "walk_down.png"),
    ("human", EDWIN_DIR / "walk_side.png"),
    ("human", EDWIN_DIR / "walk_up.png"),
    ("human", EDWIN_DIR / "attack_down.png"),
    ("human", EDWIN_DIR / "attack_side.png"),
    ("human", EDWIN_DIR / "attack_up.png"),
    ("human", EDWIN_DIR / "cast_jab_down.png"),
    ("human", EDWIN_DIR / "cast_jab_side.png"),
    ("human", EDWIN_DIR / "cast_jab_up.png"),
    ("human", EDWIN_DIR / "cast_sweep_down.png"),
    ("human", EDWIN_DIR / "cast_sweep_side.png"),
    ("human", EDWIN_DIR / "cast_sweep_up.png"),
    ("human", EDWIN_DIR / "cast_slam_down.png"),
    ("human", EDWIN_DIR / "cast_slam_side.png"),
    ("human", EDWIN_DIR / "cast_slam_up.png"),
    ("human", EDWIN_DIR / "cast_palm_down.png"),
    ("human", EDWIN_DIR / "cast_palm_side.png"),
    ("human", EDWIN_DIR / "cast_palm_up.png"),
    ("human", EDWIN_DIR / "cast_claw_down.png"),
    ("human", EDWIN_DIR / "cast_claw_side.png"),
    ("human", EDWIN_DIR / "cast_claw_up.png"),
    ("human", EDWIN_DIR / "cast_throw_down.png"),
    ("human", EDWIN_DIR / "cast_throw_side.png"),
    ("human", EDWIN_DIR / "cast_throw_up.png"),
    ("human", EDWIN_DIR / "cast_channel_down.png"),
    ("human", EDWIN_DIR / "cast_channel_side.png"),
    ("human", EDWIN_DIR / "cast_channel_up.png"),
    ("dwarf", DWARF_DIR / "walk_down.png"),
    ("dwarf", DWARF_DIR / "walk_side.png"),
    ("dwarf", DWARF_DIR / "walk_up.png"),
    ("dwarf", DWARF_DIR / "attack_down.png"),
    ("dwarf", DWARF_DIR / "attack_side.png"),
    ("dwarf", DWARF_DIR / "attack_up.png"),
]

# Rampas canônicas (heroi_02_edwin.md §2.3) + rampa oliva das calças travada em 07/12.
CANON = {
    "couro_escuro": [(0x1D, 0x19, 0x18), (0x2E, 0x27, 0x25), (0x45, 0x3B, 0x37)],
    "linho_ardosia": [(0x23, 0x2B, 0x30), (0x37, 0x43, 0x4A), (0x51, 0x60, 0x69)],
    "calca_oliva": [(0x2A, 0x2C, 0x23), (0x3F, 0x41, 0x34), (0x57, 0x59, 0x48)],
    "cabelo": [(0x4A, 0x31, 0x21), (0x6B, 0x48, 0x32), (0x8C, 0x62, 0x47)],
    "pele": [(0x8F, 0x5D, 0x46), (0xBA, 0x82, 0x67), (0xDB, 0xA5, 0x8A)],
    "couro_sela": [(0x33, 0x1E, 0x12), (0x52, 0x31, 0x1E), (0x70, 0x45, 0x2B)],
    "capa": [(0x5C, 0x28, 0x24), (0x82, 0x3B, 0x35), (0xA3, 0x52, 0x4B)],
    "arcano": [(0x6E, 0x45, 0xB8), (0x9B, 0x6D, 0xFF), (0xC7, 0xA6, 0xFF)],
    "realces": [
        (0x07, 0x09, 0x0C), (0x01, 0x01, 0x01), (0x9E, 0x7B, 0x42),
        (0xE5, 0xD9, 0xC0), (0xEE, 0x9B, 0x55), (0x83, 0xCB, 0xD4),
    ],
}
CANON_FLAT = [c for ramp in CANON.values() for c in ramp]


def infer_cols(img: Image.Image) -> int:
    w, h = img.size
    if h > 0 and w >= h * 2 and w % h == 0 and (w // h) in (4, 5, 6, 8):
        return w // h
    if w >= 512 and w % 4 == 0:
        return 4
    return 4


def frames(img: Image.Image, cols: int | None = None) -> list[Image.Image]:
    n_cols = cols if cols else infer_cols(img)
    w = img.width // n_cols
    return [img.crop((i * w, 0, (i + 1) * w, img.height)) for i in range(n_cols)]


def opaque_bbox(fr: Image.Image, alpha_min: int = 24) -> tuple[int, int, int, int] | None:
    px = fr.load()
    xs0, ys0, xs1, ys1 = fr.width, fr.height, -1, -1
    for y in range(fr.height):
        for x in range(fr.width):
            if px[x, y][3] >= alpha_min:
                if x < xs0:
                    xs0 = x
                if x > xs1:
                    xs1 = x
                if y < ys0:
                    ys0 = y
                if y > ys1:
                    ys1 = y
    if xs1 < 0:
        return None
    return xs0, ys0, xs1, ys1


def nearest_canon_dist(rgb: tuple[int, int, int]) -> float:
    best = 1e9
    for c in CANON_FLAT:
        d = (rgb[0] - c[0]) ** 2 + (rgb[1] - c[1]) ** 2 + (rgb[2] - c[2]) ** 2
        if d < best:
            best = d
    return best ** 0.5


def diff_ratio(a: Image.Image, b: Image.Image, y0: int, y1: int) -> float:
    """Fração de pixels que mudam de forma perceptível na faixa vertical [y0, y1)."""
    pa, pb = a.load(), b.load()
    changed = 0
    total = 0
    for y in range(max(0, y0), min(a.height, y1)):
        for x in range(a.width):
            ca, cb = pa[x, y], pb[x, y]
            if ca[3] < 24 and cb[3] < 24:
                continue
            total += 1
            if abs(ca[3] - cb[3]) > 40:
                changed += 1
                continue
            d = abs(ca[0] - cb[0]) + abs(ca[1] - cb[1]) + abs(ca[2] - cb[2])
            if d > 42:
                changed += 1
    return (changed / total) if total else 0.0


def stray_components(fr: Image.Image, min_size: int = 14) -> int:
    px = fr.load()
    seen = [[False] * fr.width for _ in range(fr.height)]
    sizes = []
    for y in range(fr.height):
        for x in range(fr.width):
            if seen[y][x] or px[x, y][3] < 24:
                continue
            q = deque([(x, y)])
            seen[y][x] = True
            n = 0
            while q:
                cx, cy = q.popleft()
                n += 1
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < fr.width and 0 <= ny < fr.height and not seen[ny][nx] and px[nx, ny][3] >= 24:
                        seen[ny][nx] = True
                        q.append((nx, ny))
            sizes.append(n)
    if not sizes:
        return 0
    sizes.sort(reverse=True)
    return sum(1 for s in sizes[1:] if s >= 2 and s < min_size) + sum(1 for s in sizes[1:] if s >= min_size)


def audit() -> None:
    for form, path in SHEETS:
        if not path.exists():
            print(f"!! AUSENTE {path}")
            continue
        img = Image.open(path).convert("RGBA")
        frs = frames(img)
        boxes = [opaque_bbox(f) for f in frs]
        foots = [b[3] if b else -1 for b in boxes]
        tops = [b[1] if b else -1 for b in boxes]
        h = img.height

        # paleta
        off = 0
        tot = 0
        halo = 0
        for f in frs:
            p = f.load()
            for y in range(f.height):
                for x in range(f.width):
                    c = p[x, y]
                    if c[3] == 0:
                        continue
                    if c[3] < 230:
                        halo += 1
                    if c[3] < 160:
                        continue
                    tot += 1
                    if nearest_canon_dist(c[:3]) > 34.0:
                        off += 1

        leg_y0 = int(h * 0.62)
        diffs = []
        legs = []
        n_frs = len(frs)
        for i in range(n_frs):
            j = (i + 1) % n_frs
            diffs.append(diff_ratio(frs[i], frs[j], 0, h))
            legs.append(diff_ratio(frs[i], frs[j], leg_y0, h))
        strays = [stray_components(f) for f in frs]

        rel = path.relative_to(ROOT).as_posix()
        print(f"\n== {rel}  ({form}, {img.width}x{img.height}, {n_frs}q)")
        print(f"   foot_y  : {foots}  (delta max {max(foots) - min(foots)})")
        print(f"   top_y   : {tops}   (delta max {max(tops) - min(tops)})")
        print(f"   diff    : " + "  ".join(f"{d * 100:5.1f}%" for d in diffs))
        print(f"   pernas  : " + "  ".join(f"{d * 100:5.1f}%" for d in legs))
        print(f"   paleta  : fora-da-rampa {off / max(tot, 1) * 100:5.1f}%  ({off}/{tot})  halo={halo}")
        print(f"   blobs   : {strays}")


if __name__ == "__main__":
    audit()
