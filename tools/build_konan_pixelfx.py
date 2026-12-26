#!/usr/bin/env python3
"""
VFX da Heroína #03 Konan, pela mesma via de Azlan e Edwin (docs/GUIA_VFX_2D.md §2.1):
efeito da biblioteca `pixelfx` + rampa canônica da ficha (`heroi_03_konan.md` §2.3).

Pré-requisito: checkout de https://github.com/patch-gg/pixelfx (só Node), indicado em
PIXELFX_DIR. Uso:
  PIXELFX_DIR=/caminho/pixelfx python tools/build_konan_pixelfx.py [--apply] [alvo ...]
Sem --apply só renderiza em records/ da biblioteca.
"""
from __future__ import annotations

import argparse
import os
import shutil
from pathlib import Path

import build_edwin_pixelfx as base

if "PIXELFX_DIR" in os.environ:
    base.PIXELFX_DIR = Path(os.environ["PIXELFX_DIR"])
base.BACKUP = base.ROOT / "output/pixelfx_backup"

# Escuro → claro. Capa carvão / ferro / cabelo lunar; olhos carmesim (só em crítico e ultimate).
SHADOW = ["#07090C", "#121519", "#1E232A", "#2E353F", "#59616B", "#9BA3AF", "#CDD4DE", "#EEF3F8"]
STEEL = ["#0D0F12", "#1E232A", "#3A4452", "#59616B", "#9BA3AF", "#CDD4DE", "#EEF3F8", "#FFFFFF"]
CRIMSON = ["#12060A", "#2A0C12", "#4A151C", "#6B2229", "#A33944", "#C95B66", "#F0B3B8", "#FFFFFF"]

MAPPING: dict[str, tuple[str, list[str], dict, str]] = {
    "konan-smoke-bomb": ("explosions/smoke-bomb", SHADOW, {"__fps": 18, "__trim": 62}, "Bomba de Fumaça: a esfera estoura e a fumaça engole o corpo"),
    "konan-shadow-step": ("projectiles/konan-shadow-step", SHADOW, {"__fps": 30}, "Passo de Sombra: o vulto se desfaz em fumaça na partida"),
    "konan-slash": ("melee/sword-slash", STEEL, {"__fps": 30}, "corte fino de aço das adagas"),
    "konan-flurry": ("melee/dagger-flurry", STEEL, {"__fps": 30}, "estocada dupla (golpe 4 do combo)"),
    "konan-backstab": ("impacts/crit-hit", CRIMSON, {"__fps": 30}, "Oportunista: impacto de crítico garantido"),
    "konan-x-strike": ("melee/double-slash", CRIMSON, {"__fps": 30}, "X-Strike: dois cortes que fecham em X"),
    "konan-x-finale": ("shadow/dark-explosion", CRIMSON, {"__fps": 18, "__trim": 38}, "encerramento do X-Strike"),
    # Autorais (tools/pixelfx_konan/), como o Passo de Sombra: a flecha da biblioteca reprovou na auditoria e não há faca nela.
    "proj-konan-bolt": ("projectiles/konan-bolt", STEEL, {"__fps": 30}, "virote da Besta Leve em voo"),
    "proj-konan-knife": ("projectiles/konan-knife", STEEL, {"__fps": 30}, "faca de arremesso em voo"),
}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--apply", action="store_true")
    ap.add_argument("targets", nargs="*")
    args = ap.parse_args()
    for js in (base.ROOT / "tools/pixelfx_konan").glob("*.js"):
        shutil.copy2(js, base.PIXELFX_DIR / "src/fx/projectiles" / js.name)
    for tgt in args.targets or MAPPING:
        lib, pal, extra, _why = MAPPING[tgt]
        sheet = base.run_render(lib, pal, extra)
        if "__trim" in extra:
            base.trim_sheet(sheet, int(extra["__trim"]))
        if not args.apply:
            print(f"{tgt} <- {lib}: {sheet}")
            continue
        n, w, h = base.install(tgt, sheet)
        mb = w * h * 4 / 1048576
        print(f"{tgt:20s} <- {lib:26s} {n:3d}q {w}x{h} {mb:5.1f} MB{'' if mb <= base.VRAM_BUDGET_MB else '  <<< ACIMA DO TETO'}")


if __name__ == "__main__":
    main()
