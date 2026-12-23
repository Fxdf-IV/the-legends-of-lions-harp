#!/usr/bin/env python3
"""
Monta as folhas de CORRIDA (run_<dir>.png, 6 quadros) de todas as formas jogáveis a partir
das folhas geradas no Google Flow com o próprio sprite do jogo como referência.

Entrada : output/run_flow_raw/run_<forma>_<dir>_<variação>.png  (fundo #00FF00, fora do Git)
Saída   : assets/sprites/game2d/<pasta da forma>/run_<dir>.png

Uso: python tools/build_run_sheets.py [--out DIR] [forma_dir ...]      ex.: edwin_side azsword_up
Depois: python tools/normalize_spritesheets.py em assets/sprites/game2d/azlan e .../edwin
"""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image

from build_edwin_cast_variants import _components, _key_green, _quantize, _resize
from normalize_spritesheets import HEAD_LEAD, RUN_FOOT, head_center_x
from quantize_edwin_palette import ROOT, build_palette, strip_strays

RAW_DIR = ROOT / "output/run_flow_raw"
LEAN_LEAD = 20.0  # de perfil o tronco vai inclinado: a cabeça fica à frente dos pés
SPRITES = ROOT / "lion-harp-game/assets/sprites/game2d"

# forma -> (pasta, célula, altura do quadro mais alto em px, paleta travada)
FORMS = {
    "edwin": ("edwin", 224, 172, "human"),
    "dwarf": ("edwin/dwarf", 224, 126, "dwarf"),
    "azlan": ("azlan", 256, 188, None),
    "azsword": ("azlan/sword", 256, 188, None),
    "azaxe": ("azlan/axe", 256, 190, None),
    "azspear": ("azlan/spear", 256, 190, None),
    "azraged": ("azlan/raged", 256, 188, None),
}
DIRS = ("down", "side", "up")
# Ciclo: contato, apoio, voo de cada perna. (variação, célula do bruto, altura do salto em px)
DEFAULT = [(0, 0, 0), (0, 1, 0), (0, 2, 7), (0, 3, 0), (0, 4, 0), (0, 5, 7)]
RECIPES = {
    "edwin_down": [(1, 0, 0), (1, 4, 0), (1, 2, 5), (1, 3, 0), (1, 1, 0), (1, 5, 5)],
    "edwin_up": [(0, 0, 0), (0, 1, 0), (0, 2, 5), (0, 3, 0), (0, 4, 0), (0, 5, 5)],
    "edwin_side": [(1, 3, 0), (0, 1, 0), (0, 2, 7), (0, 5, 0), (1, 4, 0), (1, 5, 7)],
    "dwarf_side": [(0, 0, 0), (0, 1, 0), (0, 2, 6), (0, 3, 0), (1, 4, 0), (0, 5, 6)],
    "dwarf_down": [(0, 0, 0), (0, 4, 0), (1, 2, 4), (1, 0, 0), (0, 3, 0), (0, 2, 4)],
    "dwarf_up": [(0, 0, 0), (1, 1, 0), (1, 2, 4), (0, 3, 0), (1, 4, 0), (1, 5, 4)],
    "azlan_down": [(0, 3, 0), (0, 4, 0), (0, 2, 5), (0, 0, 0), (0, 1, 0), (0, 3, 5)],
    "azlan_up": [(0, 3, 0), (1, 1, 0), (1, 2, 5), (0, 0, 0), (1, 4, 0), (1, 5, 5)],
    "azraged_down": [(1, 2, 0), (1, 1, 0), (0, 2, 5), (0, 3, 0), (0, 1, 0), (1, 2, 5)],
    "azraged_up": [(0, 4, 0), (0, 1, 0), (0, 2, 5), (1, 2, 0), (1, 1, 0), (1, 5, 5)],
    "azsword_down": [(0, 0, 0), (0, 1, 0), (1, 2, 5), (1, 5, 0), (1, 4, 0), (0, 2, 5)],
    "azsword_up": [(1, 0, 0), (0, 1, 0), (0, 2, 5), (0, 3, 0), (1, 2, 0), (1, 3, 5)],
    "azaxe_side": [(1, 0, 0), (1, 1, 0), (1, 2, 7), (1, 3, 0), (1, 4, 0), (1, 5, 7)],
    "azaxe_down": [(0, 0, 0), (0, 1, 0), (0, 2, 5), (0, 3, 0), (1, 3, 0), (1, 5, 5)],
    "azaxe_up": [(0, 0, 0), (0, 1, 0), (0, 2, 5), (0, 3, 0), (1, 3, 0), (0, 5, 5)],
    "azspear_side": [(0, 0, 0), (0, 1, 0), (1, 2, 7), (1, 3, 0), (0, 1, 0), (1, 5, 7)],
    "azspear_down": [(1, 0, 0), (1, 1, 0), (0, 2, 5), (1, 3, 0), (1, 4, 0), (1, 2, 5)],
    "azspear_up": [(0, 0, 0), (0, 1, 0), (0, 2, 5), (0, 3, 0), (0, 5, 0), (0, 0, 5)],
}


def cut_frames(raw: Path) -> list[np.ndarray]:
    """6 recortes em alta (3x2), separados por componente conexo; peças soltas perto do corpo entram."""
    full = _key_green(Image.open(raw))
    small = _resize(full, 0.25)
    comps = sorted(_components(small[..., 3] > 0), key=len, reverse=True)
    main, rest = comps[:6], comps[6:]
    if len(main) < 6 or len(main[-1]) < 0.3 * len(main[0]):
        raise SystemExit(f"{raw.name}: esperava 6 personagens separados")
    main.sort(key=lambda c: c[:, 0].mean())
    main = [c for r in range(2) for c in sorted(main[r * 3:r * 3 + 3], key=lambda c: c[:, 1].mean())]
    out = []
    for c in main:
        keep = np.zeros(small.shape[:2], bool)
        keep[c[:, 0], c[:, 1]] = True
        y0, x0 = np.maximum(c.min(0) - 1, 0)
        y1, x1 = c.max(0) + 2
        for r in rest:  # ponta de cauda/fita destacada, dentro da caixa do corpo
            if len(r) >= 6 and r[:, 0].min() >= y0 and r[:, 0].max() < y1 and r[:, 1].min() >= x0 and r[:, 1].max() < x1:
                keep[r[:, 0], r[:, 1]] = True
        fat = keep.copy()
        for ax in (0, 1):
            fat |= np.roll(fat, 1, ax) | np.roll(fat, -1, ax)
        mask = np.repeat(np.repeat(fat, 4, 0), 4, 1)[: full.shape[0], : full.shape[1]]
        cut = full[: mask.shape[0], : mask.shape[1]].copy()
        cut[~mask] = 0
        out.append(cut[y0 * 4 : y1 * 4, x0 * 4 : x1 * 4])
    return out


def build(name: str) -> Image.Image:
    form, d = name.rsplit("_", 1)
    _, cell, run_h, pal_name = FORMS[form]
    recipe = RECIPES.get(name, DEFAULT)
    pal = np.array(build_palette(pal_name), np.float32) if pal_name else None
    raws = {v: cut_frames(RAW_DIR / f"run_{form}_{d}_{v}.png") for v in {v for v, _, _ in recipe}}
    foot = cell - RUN_FOOT
    sheet = Image.new("RGBA", (cell * len(recipe), cell))
    scales = {v: run_h / max(_solid_h(c) for c in cuts) for v, cuts in raws.items()}
    for i, (v, c, lift) in enumerate(recipe):
        arr = _resize(raws[v][c], scales[v])
        if pal is not None:
            arr = _quantize(arr, pal)
        fr = Image.fromarray(arr, "RGBA")
        if pal is not None:
            fr = strip_strays(fr, 1)[0]
        fr = fr.crop(fr.getbbox())
        x = round(cell * 0.5 + (LEAN_LEAD if d == "side" else HEAD_LEAD) - head_center_x(fr, 0, fr.width, fr.height))
        x = max(0, min(cell - fr.width, x))
        if fr.width > cell or fr.height + lift > foot:
            raise SystemExit(f"{name}: quadro {i} ({fr.size}) não cabe na célula {cell}")
        sheet.paste(fr, (i * cell + x, foot - lift - fr.height))
    return sheet


def _solid_h(cut: np.ndarray) -> int:
    ys = np.nonzero(cut[..., 3].any(1))[0]
    return int(ys[-1] - ys[0] + 1)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=Path)
    ap.add_argument("sheets", nargs="*")
    args = ap.parse_args()
    for name in args.sheets or [f"{f}_{d}" for f in FORMS for d in DIRS]:
        form, d = name.rsplit("_", 1)
        dst = args.out / f"{name}.png" if args.out else SPRITES / FORMS[form][0] / f"run_{d}.png"
        build(name).save(dst)
        print(f"OK {name}")


if __name__ == "__main__":
    main()
