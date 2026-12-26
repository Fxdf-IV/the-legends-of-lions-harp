#!/usr/bin/env python3
"""
Monta TODAS as folhas da Konan (#03) geradas no Google Flow com a prancha aprovada como
referência: células 256x256, chão em y=232, alfa binário e paleta travada única.

Entrada : output/konan_flow_raw/<anim>_<dir>_<variação>.png  (3x2, fundo #00FF00, fora do Git)
Saída   : lion-harp-game/assets/sprites/game2d/konan/<anim>_<dir>.png + anim_anchors.json,
          game2d/konan.png (em pé, menu) e assets/ui/konan_portrait.png

Uso: python tools/build_konan_sheets.py [--repalette] [anim_dir ...]
As âncoras saem daqui (não rode normalize_spritesheets.py nesta pasta): os quadros já são
alinhados na montagem e o salto desenhado não pode ser achatado pela sola de cada quadro.
"""
from __future__ import annotations

import argparse
import json
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

from build_edwin_cast_variants import _components, _key_green, _quantize, _resize
from normalize_spritesheets import compute_frame_anchor, head_center_x
from quantize_edwin_palette import ROOT, strip_strays

RAW_DIR = ROOT / "output/konan_flow_raw"
OUT_DIR = ROOT / "lion-harp-game/assets/sprites/game2d/konan"
PALETTE_FILE = ROOT / "tools/konan_palette.json"
CELL, FOOT_Y, STAND = 256, 232, 170
DIRS = ("side", "down", "up")

# Rampas da ficha (§2.3) que precisam existir na paleta mesmo com poucos pixels.
CANON = ["#010101", "#121519", "#1E232A", "#2E353F", "#181515", "#272221", "#3A3331", "#0D0F12",
         "#9BA3AF", "#CDD4DE", "#EEF3F8", "#6E7278", "#8F949C", "#AEB3BC", "#6B2229", "#A33944", "#C95B66"]

# anim -> (altura-alvo da fileira de cima, quadro medido, idem fileira de baixo, alinhamento)
#   A altura-alvo é a do quadro medido (None = o mais alto da fileira). O gerador desenha a
#   fileira de baixo ~5% maior; medir cada uma evita o "pulo" no meio do ciclo.
FAMILY: dict[str, tuple[float, int | None, float, int | None, str]] = {
    "idle": (STAND, None, STAND, None, "head"),
    "walk": (168, None, 168, None, "head"),
    "run": (158, None, 158, None, "run"),
    "sneak_idle": (142, None, 142, None, "head"),
    "sneak_walk": (142, None, 142, None, "head"),
    "dagger_idle": (166, None, 166, None, "head"),
    "dagger_walk": (166, None, 166, None, "head"),
    "dagger_run": (158, None, 158, None, "run"),
    "xbow_idle": (160, None, 160, None, "head"),
    "xbow_walk": (160, None, 160, None, "head"),
    "xbow_run": (155, None, 155, None, "run"),
    "throw": (166, 0, 170, 5, "body"),
    "fan": (166, 0, 170, 5, "body"),
    "slash_a": (166, 0, 166, 5, "body"),
    "slash_b": (152, 0, 166, 5, "body"),
    "stab": (166, 0, 168, 5, "body"),
    "backstab": (120, 0, 158, 5, "body"),
    "xstrike": (150, 0, 164, 5, "body"),
    "xstrike_end": (146, 0, 170, 5, "body"),
    "smoke": (170, 0, 156, 3, "body"),
    "dash": (128, 0, 154, 5, "body"),
    "shoot": (160, 0, 160, 5, "body"),
}
# Exceções de altura (agachada de frente a cabeça avança para a câmera e saía grande)
HEIGHT = {"sneak_idle_down": 128, "sneak_walk_down": 130, "sneak_idle_side": 131, "sneak_walk_side": 138, "sneak_idle_up": 136, "sneak_walk_up": 138}
# Paradas: todo quadro na mesma altura (os pés não saem do chão); quem respira é o rig
STILL = {"idle", "dagger_idle", "xbow_idle"}
# Nome do arquivo no jogo quando difere do bruto
RENAME = {"sneak_idle": "stealth_idle", "sneak_walk": "stealth_walk"}
# Altura do salto em cada quadro (px na folha)
LIFT = {
    "run": (0, 0, 6, 0, 0, 6), "dagger_run": (0, 0, 6, 0, 0, 6), "xbow_run": (0, 0, 5, 0, 0, 5),
    "backstab": (0, 12, 20, 0, 0, 0), "dash": (0, 6, 16, 12, 0, 0),
}
# Quadros escolhidos à mão entre as duas variações: (variação, célula[, "m" = espelhado]).
# De frente e de costas o gerador repete a mesma perna de apoio; como o traje é simétrico, a
# segunda metade do passo é a primeira espelhada — é isso que faz as pernas alternarem.
def _step(v: int, *cells: int) -> list[tuple]:
    return [(v, c) for c in cells] + [(v, c, "m") for c in cells]


def _one(v: int, *cells: int) -> list[tuple]:
    return [(v, c) for c in (cells or range(6))]


RECIPES: dict[str, list[tuple]] = {
    "idle_side": _one(1), "idle_down": _one(1, 0, 1, 2, 1, 0, 0), "idle_up": _one(1, 0, 1, 2, 1, 0, 0),
    "walk_side": [(1, 0), (0, 1), (1, 1), (1, 3), (0, 4), (1, 4)],
    "walk_down": _step(0, 0, 1, 3), "walk_up": _step(0, 1, 2, 4),
    "run_side": _one(1), "run_down": _step(1, 1, 0, 2), "run_up": _step(0, 0, 1, 2),
    "sneak_idle_side": _one(1, 3, 4, 1, 2, 1, 4), "sneak_idle_down": _one(1, 3, 4, 1, 2, 1, 4), "sneak_idle_up": _one(0, 4, 5, 3, 3, 3, 5),
    "sneak_walk_side": _one(1), "sneak_walk_down": _step(0, 0, 1, 3), "sneak_walk_up": _step(0, 0, 1, 2),
    "dagger_idle_down": _one(0, 0, 1, 2, 1, 0, 0),
    "dagger_walk_side": [(0, 0), (0, 1), (1, 2), (0, 3), (1, 1), (1, 5)],
    "dagger_walk_down": _step(1, 0, 1, 3), "dagger_walk_up": _step(0, 1, 2, 4),
    "dagger_run_side": [(1, 0), (1, 4), (1, 1), (1, 2), (1, 4), (1, 5)],
    "dagger_run_down": _step(1, 0, 1, 5), "dagger_run_up": _step(1, 0, 1, 2),
    "xbow_idle_side": _one(1),
    "xbow_walk_down": _one(0, 0, 1, 2, 4, 1, 3), "xbow_walk_up": _one(0, 4, 1, 5, 2, 3, 5),
    "xbow_run_down": _one(0, 0, 3, 2, 1, 1, 5),
    "fan_side": _one(1), "slash_a_side": _one(1), "slash_a_up": _one(1),
    "backstab_down": _one(1), "xstrike_end_side": _one(1), "xstrike_end_down": _one(1), "xstrike_end_up": _one(1),
    "shoot_side": _one(1), "shoot_up": _one(1), "dash_side": _one(1), "dash_up": _one(1),
}
# Folhas refeitas: nome no jogo -> bruto que venceu
SOURCE = {
    "walk_up": "walkb_up", "run_up": "runb_up", "dagger_run_up": "dagger_runb_up",
    "sneak_walk_down": "stealth_walk_down", "sneak_idle_up": "stealth_idle_up", "sneak_walk_up": "stealth_walk_up",
}
# De costas a besta saiu apontando para a esquerda; o jogo espelha a partir da direita
FLIPPED = {"xbow_idle_up", "xbow_walk_up", "xbow_run_up", "shoot_up"}
# Ponta da mão/arma no quadro de contato, medida na folha pronta (relativa ao pé)
TIPS: dict[str, tuple[int, int, int]] = {
    "throw_side": (3, 88, -131), "throw_down": (3, 82, -117), "throw_up": (3, 85, -152),
    "fan_side": (3, 100, -128), "fan_down": (3, 88, -120), "fan_up": (3, 80, -132),
    "shoot_side": (2, 75, -123), "shoot_down": (2, 72, -122), "shoot_up": (2, 45, -138),
}
ICONS = ("weapon_twin_daggers", "weapon_throwing_knives", "weapon_light_crossbow")


def key(img: Image.Image) -> np.ndarray:
    return _key_green(img)


def cut_frames(raw: Path, loose: bool) -> list[np.ndarray]:
    """6 recortes em alta (3x2) por componente conexo; `loose` mantém a esfera já solta da mão."""
    full = key(Image.open(raw))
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
        for r in rest:
            inside = r[:, 0].min() >= y0 and r[:, 0].max() < y1 and r[:, 1].min() >= x0 and r[:, 1].max() < x1
            near = loose and len(r) >= 8 and y0 <= r[:, 0].mean() < y1 + 4 and 0 <= r[:, 1].min() - x1 < 14
            if (len(r) >= 6 and inside) or near:
                keep[r[:, 0], r[:, 1]] = True
        fat = keep.copy()
        for ax in (0, 1):
            fat |= np.roll(fat, 1, ax) | np.roll(fat, -1, ax)
        mask = np.repeat(np.repeat(fat, 4, 0), 4, 1)[: full.shape[0], : full.shape[1]]
        cut = full[: mask.shape[0], : mask.shape[1]].copy()
        cut[~mask] = 0
        ys, xs = np.nonzero(cut[..., 3])
        out.append(cut[ys.min(): ys.max() + 1, xs.min(): xs.max() + 1])
    return out


def scaled(anim: str, d: str, v: int) -> list[np.ndarray]:
    name = f"{anim}_{d}"
    cuts = cut_frames(RAW_DIR / f"{SOURCE.get(name, name)}_{v}.png", anim == "smoke")
    t0, i0, t1, i1, _ = FAMILY[anim]
    t0, t1 = HEIGHT.get(name, t0), HEIGHT.get(name, t1)
    if anim in STILL:
        return [_resize(c, t0 / c.shape[0]) for c in cuts]
    s0 = t0 / (cuts[i0].shape[0] if i0 is not None else max(c.shape[0] for c in cuts[:3]))
    s1 = t1 / (cuts[i1].shape[0] if i1 is not None else max(c.shape[0] for c in cuts[3:]))
    # Só o quadro medido é confiável: as duas fileiras nunca divergem mais que 8%
    s0 = min(max(s0, s1 * 0.98), s1 * 1.08) if i0 is not None else s0
    return [_resize(c, s0 if i < 3 else s1) for i, c in enumerate(cuts)]


def load_palette() -> np.ndarray:
    return np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in json.loads(PALETTE_FILE.read_text())], np.float32)


def make_palette(k: int = 30) -> None:
    """k-means determinístico sobre todas as folhas; depois disto a paleta fica travada no Git."""
    rng = np.random.default_rng(3)
    px = []
    for raw in sorted(RAW_DIR.glob("*_*_[01].png")):
        a = _resize(key(Image.open(raw)), 0.45)
        q = a[a[..., 3] > 0][:, :3].astype(np.float32)
        px.append(q[rng.choice(len(q), min(2500, len(q)), replace=False)])
    p = np.concatenate(px)
    w = np.sqrt(np.array([2.0, 4.0, 3.0], np.float32))
    pts = p * w
    cen = pts[rng.choice(len(pts), 1)]
    for _ in range(k - 1):  # k-means++: pega também as cores raras (olho, aço)
        dd = ((pts[:, None] - cen[None]) ** 2).sum(-1).min(1)
        cen = np.vstack([cen, pts[rng.choice(len(pts), p=dd / dd.sum())]])
    for _ in range(18):
        lab = ((pts[:, None] - cen[None]) ** 2).sum(-1).argmin(1)
        cen = np.array([pts[lab == i].mean(0) if (lab == i).any() else cen[i] for i in range(k)])
    cols = {"#%02X%02X%02X" % tuple(int(round(v)) for v in np.clip(c / w, 0, 255)) for c in cen
            if c[1] / w[1] <= max(c[0] / w[0], c[2] / w[2]) + 1.5}  # descarta respingo do fundo verde
    pal = sorted(cols | set(CANON), key=lambda h: sum(int(h[i:i + 2], 16) * m for i, m in ((1, 2), (3, 4), (5, 3))))
    PALETTE_FILE.write_text(json.dumps(pal, indent=1) + "\n")
    print(f"paleta travada: {len(pal)} cores")


def build(name: str) -> tuple[str, list[dict]]:
    anim, d = name.rsplit("_", 1)
    pal = load_palette()
    recipe = RECIPES.get(name, _one(0))
    align = FAMILY[anim][4]
    vars_ = {v: scaled(anim, d, v) for v in {r[0] for r in recipe}}
    sheet = Image.new("RGBA", (CELL * len(recipe), CELL))
    for i, (v, c, *mir) in enumerate(recipe):
        fr = Image.fromarray(_quantize(vars_[v][c], pal), "RGBA")
        if bool(mir) != (name in FLIPPED):
            fr = fr.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        if anim != "smoke":
            fr = strip_strays(fr, 1)[0]
        fr = fr.crop(fr.getbbox())
        if align == "body":
            cx = compute_frame_anchor(fr, 0, fr.width, fr.height)["ax"] + fr.width * 0.5
        else:  # tronco estável: alinha pela cabeça (de perfil ela vai à frente dos pés)
            lead = {"side": 6.0, "down": 0.0, "up": 0.0}[d] if align == "head" else {"side": 24.0, "down": 0.0, "up": 0.0}[d]
            cx = head_center_x(fr, 0, fr.width, fr.height) - lead
        lift = LIFT.get(anim, (0,) * 6)[i]
        x = round(CELL * 0.5 - cx)
        if fr.width > CELL or fr.height + lift > FOOT_Y:
            raise SystemExit(f"{name}: quadro {i} {fr.size} não cabe na célula {CELL}")
        x = max(0, min(CELL - fr.width, x))
        sheet.paste(fr, (i * CELL + x, FOOT_Y - lift - fr.height), fr)
    out = f"{RENAME.get(anim, anim)}_{d}.png"
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT_DIR / out)
    frames = [{"ax": 0.0, "ay": float(FOOT_Y)} for _ in recipe]
    if name in TIPS:
        f, tx, ty = TIPS[name]
        frames[f]["tip"] = [tx, ty]
    return out, frames


def icons() -> None:
    """Ícones 64x48 das três armas, na paleta travada da personagem."""
    full = key(Image.open(RAW_DIR / "icons_konan_1.png"))
    w = full.shape[1] // 3
    pal = load_palette()
    for i, name in enumerate(ICONS):
        c = full[:, i * w:(i + 1) * w]
        ys, xs = np.nonzero(c[..., 3] > 0)
        c = c[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        c = _quantize(_resize(c, min(60 / c.shape[1], 46 / c.shape[0])), pal)
        ic = Image.new("RGBA", (64, 48))
        im = Image.fromarray(c, "RGBA")
        ic.paste(im, ((64 - im.width) // 2, (48 - im.height) // 2))
        ic.save(OUT_DIR.parent / f"{name}.png")


def stills() -> None:
    """Sprite em pé (menu) e retrato 64x64 recortados da própria folha parada."""
    s = Image.open(OUT_DIR / "idle_down.png").crop((0, 0, CELL, CELL))
    s = s.crop(s.getbbox())
    s.save(OUT_DIR.parent / "konan.png")
    head = head_center_x(s, 0, s.width, s.height)
    bust = s.crop((round(head) - 32, -4, round(head) + 32, 60))
    port = Image.new("RGBA", (64, 64), (13, 15, 18, 255))
    port.alpha_composite(bust)
    port.save(ROOT / "lion-harp-game/assets/ui/konan_portrait.png")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--repalette", action="store_true")
    ap.add_argument("sheets", nargs="*")
    args = ap.parse_args()
    if args.repalette:
        make_palette()
    names = args.sheets or [f"{a}_{d}" for a in FAMILY for d in DIRS]
    path = OUT_DIR / "anim_anchors.json"
    man = json.loads(path.read_text()) if path.exists() else {}
    with ProcessPoolExecutor(6) as ex:
        for out, frames in ex.map(build, names):
            man[out] = {"cols": 6, "fw": CELL, "fh": CELL, "frames": frames}
            print("OK", out)
    path.write_text(json.dumps(dict(sorted(man.items())), indent=1) + "\n")
    if (OUT_DIR / "idle_down.png").exists():
        stills()
        icons()


if __name__ == "__main__":
    main()
