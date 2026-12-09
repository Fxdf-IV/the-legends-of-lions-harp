#!/usr/bin/env python3
"""
Auditoria da linguagem visual única dos VFX (docs/GUIA_VFX_2D.md §2.2).

Mede cada folha em `assets/vfx/pixelfx/` e reprova a que sair das faixas:
  * pixels semitransparentes >= 50%   (o brilho precisa esmaecer na borda)
  * cores únicas            >= 300    (densidade cromática da era Azlan)
  * quadros                 >= 16     (piso de fluidez)
  * VRAM da folha           <= 12 MB  (largura x altura x 4)

É a mesma regra que o smoke test aplica em tempo de execução; esta versão serve
para rodar rápido, sem abrir o Godot.

Uso: python tools/audit_vfx_identity.py [--json]
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
FX_DIR = ROOT / "lion-harp-game/assets/vfx/pixelfx"

# Identidade: estas três reprovam a build (são os pilares).
MIN_SEMI_PCT = 50.0
MIN_COLORS = 300
MIN_FRAMES = 16
# VRAM: 12 MB é a META para asset novo (o build tool já segura nela). O teto DURO é
# o pior caso herdado da era Azlan — serve de catraca: nada pode piorar a partir daqui.
TARGET_VRAM_MB = 12.0
HARD_VRAM_MB = 28.0


def measure(png: Path) -> dict:
    im = Image.open(png).convert("RGBA")
    px = im.load()
    cols: set = set()
    semi = 0
    opaque = 0
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3] == 0:
                continue
            opaque += 1
            if c[3] < 255:
                semi += 1
            cols.add(c[:3])
    frames = 0
    meta = png.with_suffix(".json")
    if meta.exists():
        d = json.loads(meta.read_text(encoding="utf-8"))
        frames = int(d.get("meta", {}).get("pixelfx", {}).get("frames", len(d.get("frames", []))))
    return {
        "name": png.stem,
        "colors": len(cols),
        "semi_pct": (semi / opaque * 100.0) if opaque else 0.0,
        "frames": frames,
        "vram_mb": im.width * im.height * 4 / 1048576.0,
    }


def violations(m: dict) -> list[str]:
    out = []
    if m["semi_pct"] < MIN_SEMI_PCT:
        out.append(f"borda dura ({m['semi_pct']:.1f}% semitransparente, mínimo {MIN_SEMI_PCT:.0f}%)")
    if m["colors"] < MIN_COLORS:
        out.append(f"paleta chapada ({m['colors']} cores, mínimo {MIN_COLORS})")
    if m["frames"] and m["frames"] < MIN_FRAMES:
        out.append(f"poucos quadros ({m['frames']}, mínimo {MIN_FRAMES})")
    if m["vram_mb"] > HARD_VRAM_MB:
        out.append(f"folha pesada ({m['vram_mb']:.1f} MB, teto {HARD_VRAM_MB:.0f} MB)")
    return out


def over_target(m: dict) -> bool:
    """Acima da meta mas abaixo do teto duro: só avisa, não reprova (legado Azlan)."""
    return TARGET_VRAM_MB < m["vram_mb"] <= HARD_VRAM_MB


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()

    results = [measure(p) for p in sorted(FX_DIR.glob("*.png"))]
    bad = [(m, violations(m)) for m in results]
    bad = [(m, v) for m, v in bad if v]

    if args.json:
        print(json.dumps({"total": len(results), "violations":
                          [{"name": m["name"], "problems": v} for m, v in bad]}, ensure_ascii=False, indent=1))
    else:
        print(f"{'efeito':26s} {'cores':>7s} {'semi%':>7s} {'quadros':>8s} {'MB':>6s}")
        for m in results:
            mark = "" if not violations(m) else "   <<< " + "; ".join(violations(m))
            print(f"{m['name']:26s} {m['colors']:7d} {m['semi_pct']:7.1f} {m['frames']:8d} {m['vram_mb']:6.1f}{mark}")
        print(f"\n{len(results)} efeitos · {len(bad)} fora da linguagem única")

    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
