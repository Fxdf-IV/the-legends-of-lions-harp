#!/usr/bin/env python3
"""
Monta as folhas de Edwin geradas no Google Flow (Nano Banana, com o sprite aprovado como
referência) no formato do jogo: células 224x224, sola em y=204, alfa binário e paleta-mestre.

Entrada : output/edwin_flow_raw/<gesto>_<dir>_<variação>.png  (fundo #00FF00, fora do Git)
Saída   : lion-harp-game/assets/sprites/game2d/edwin/<folha>.png

Uso: python tools/build_edwin_cast_variants.py [--out DIR] [folha ...]
Depois: python tools/normalize_spritesheets.py lion-harp-game/assets/sprites/game2d/edwin
"""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image

from normalize_spritesheets import HEAD_LEAD, compute_frame_anchor, head_center_x
from quantize_edwin_palette import EDWIN_DIR, ROOT, build_palette, strip_strays

RAW_DIR = ROOT / "output/edwin_flow_raw"
CELL, FOOT_Y, STAND_H = 224, 204, 175

SEQ = [0, 1, 2, 3, 4, 5]
# folha -> (gesto bruto, colunas, linhas, [(variação, célula), ...])
RECIPES: dict[str, tuple[str, int, int, list[tuple[int, int]]]] = {
    # Contato -> peso -> passagem para cada perna, sempre alternando a perna de apoio.
    "walk_down": ("walk_down", 4, 2, [(0, 0), (0, 1), (0, 7), (0, 3), (0, 5), (0, 2)]),
    "walk_side": ("walk_side", 4, 2, [(0, 0), (1, 1), (0, 2), (0, 3), (0, 1), (1, 2)]),
    "cast_palm_down": ("palm_down", 3, 2, [(0, i) for i in SEQ]),
    "cast_palm_side": ("palm_side", 3, 2, [(1, i) for i in SEQ]),
    "cast_palm_up": ("palm_up", 3, 2, [(1, i) for i in SEQ]),
    "cast_claw_down": ("claw_down", 3, 2, [(0, i) for i in SEQ]),
    "cast_claw_side": ("claw_side", 3, 2, [(1, 0), (1, 1), (0, 2), (1, 3), (1, 4), (1, 5)]),
    "cast_claw_up": ("claw_up", 3, 2, [(1, 0), (1, 1), (1, 2), (1, 4), (1, 3), (1, 5)]),
    "cast_throw_down": ("throwb_down", 3, 2, [(1, i) for i in SEQ]),
    "cast_throw_side": ("throw_side", 3, 2, [(1, i) for i in SEQ]),
    "cast_throw_up": ("throw_up", 3, 2, [(1, i) for i in SEQ]),
    "cast_channel_down": ("channel_down", 3, 2, [(0, i) for i in SEQ]),
    "cast_channel_side": ("channel_side", 3, 2, [(1, i) for i in SEQ]),
    "cast_channel_up": ("channel_up", 3, 2, [(1, i) for i in SEQ]),
}

# As 4 folhas frontais antigas repetiam no quadro 4 uma mesma pose com a perna no ar
# ("tropeço"). Ele vira a guarda de pés plantados de cast_claw_down.
WALKS = {"walk_down", "walk_side"}  # tronco estável: alinhadas pela cabeça e com metade do sobe-e-desce
STUMBLE_SHEETS = ["attack_down", "cast_jab_down", "cast_sweep_down", "cast_slam_down"]


def _key_green(img: Image.Image) -> np.ndarray:
    a = np.asarray(img.convert("RGB")).astype(np.float32)
    other = np.maximum(a[..., 0], a[..., 2])
    alpha = (a[..., 1] - other < 38).astype(np.float32)
    a[..., 1] = np.minimum(a[..., 1], other + 8)  # tira o respingo verde da borda
    return np.dstack([a, alpha * 255.0])


def _components(mask: np.ndarray) -> list[np.ndarray]:
    seen = np.zeros_like(mask)
    h, w = mask.shape
    out = []
    for y, x in zip(*np.nonzero(mask)):
        if seen[y, x]:
            continue
        seen[y, x] = True
        stack, pts = [(y, x)], []
        while stack:
            cy, cx = stack.pop()
            pts.append((cy, cx))
            for ny in range(max(0, cy - 1), min(h, cy + 2)):
                for nx in range(max(0, cx - 1), min(w, cx + 2)):
                    if mask[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        stack.append((ny, nx))
        out.append(np.array(pts))
    return out


def _resize(rgba: np.ndarray, scale: float) -> np.ndarray:
    """Redução por área com alfa pré-multiplicado, para o verde não vazar na borda."""
    al = rgba[..., 3:] / 255.0
    size = (round(rgba.shape[1] * scale), round(rgba.shape[0] * scale))
    chans = [np.asarray(Image.fromarray(c, "F").resize(size, Image.Resampling.BOX))
             for c in np.moveaxis(np.dstack([rgba[..., :3] * al, al]).astype(np.float32), -1, 0)]
    a = chans[3]
    rgb = np.dstack(chans[:3]) / np.maximum(a, 1e-4)[..., None]
    return np.dstack([np.clip(rgb, 0, 255), (a >= 0.5) * 255.0]).astype(np.uint8)


def _quantize(rgba: np.ndarray, pal: np.ndarray) -> np.ndarray:
    px = rgba[..., :3].reshape(-1, 3).astype(np.float32)
    uniq, inv = np.unique(px, axis=0, return_inverse=True)
    d = ((uniq[:, None] - pal[None]) ** 2 * np.array([2.0, 4.0, 3.0])).sum(-1)
    out = rgba.copy()
    out[..., :3] = pal[d.argmin(1)][inv.reshape(-1)].reshape(rgba.shape[:2] + (3,))
    out[out[..., 3] == 0] = 0
    return out


def extract(raw: Path, cols: int, rows: int, bob: float = 1.0) -> list[Image.Image]:
    """Separa os personagens por componente conexo (a capa pode passar da célula)."""
    full = _key_green(Image.open(raw))
    small = _resize(full, 0.25)
    n = cols * rows
    comps = sorted(_components(small[..., 3] > 0), key=len, reverse=True)[:n]
    if len(comps) < n or len(comps[-1]) < 0.3 * len(comps[0]):
        raise SystemExit(f"{raw.name}: esperava {n} personagens separados")
    boxes = [(c[:, 1].min() * 4 - 6, c[:, 0].min() * 4 - 6, c[:, 1].max() * 4 + 10, c[:, 0].max() * 4 + 10) for c in comps]
    boxes.sort(key=lambda b: (b[1] + b[3]) / 2)
    ordered = [b for r in range(rows) for b in sorted(boxes[r * cols:(r + 1) * cols])]
    scale = STAND_H / max(b[3] - b[1] - 16 for b in ordered)
    mean_h = sum(b[3] - b[1] - 16 for b in ordered) / n
    frames = []
    for x0, y0, x1, y1 in ordered:
        cut = full[max(0, y0):y1, max(0, x0):x1]
        im = Image.fromarray(_resize(cut, scale * (bob + (1.0 - bob) * mean_h / (y1 - y0 - 16))), "RGBA")
        frames.append(strip_strays(im, 1)[0])
    return frames


def pack(frames: list[Image.Image], pal: np.ndarray, by_head: bool = False) -> Image.Image:
    sheet = Image.new("RGBA", (CELL * len(frames), CELL))
    for i, fr in enumerate(frames):
        fr = Image.fromarray(_quantize(np.asarray(fr), pal), "RGBA")
        fr = fr.crop(fr.getbbox())
        if fr.width > CELL - 2:
            raise SystemExit(f"quadro {i} com {fr.width}px não cabe na célula")
        cx = compute_frame_anchor(fr, 0, fr.width, fr.height)["ax"] + fr.width * 0.5
        if by_head:
            cx = head_center_x(fr, 0, fr.width, fr.height) - HEAD_LEAD
        x = max(1, min(CELL - 1 - fr.width, round(CELL * 0.5 - cx)))
        sheet.paste(fr, (i * CELL + x, FOOT_Y - fr.height))
    return sheet


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=Path, default=EDWIN_DIR)
    ap.add_argument("sheets", nargs="*")
    args = ap.parse_args()
    pal = np.array(build_palette("human"), dtype=np.float32)
    for name in args.sheets or RECIPES:
        raw, cols, rows, order = RECIPES[name]
        fr = {v: extract(RAW_DIR / f"{raw}_{v}.png", cols, rows, 0.5 if name in WALKS else 1.0) for v in {v for v, _ in order}}
        sheet = pack([fr[v][i] for v, i in order], pal, name in WALKS)
        sheet.save(args.out / f"{name}.png")
        print(f"OK {name}.png <- {raw} ({len(order)}q)")
    if not args.sheets:
        guard = Image.open(args.out / "cast_claw_down.png").crop((5 * CELL, 0, 6 * CELL, CELL))
        for name in STUMBLE_SHEETS:
            sheet = Image.open(EDWIN_DIR / f"{name}.png").convert("RGBA")
            sheet.paste(guard, (4 * CELL, 0))
            sheet.save(args.out / f"{name}.png")
            print(f"OK {name}.png: quadro 4 replantado")


if __name__ == "__main__":
    main()
