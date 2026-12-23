#!/usr/bin/env python3
"""
Reconstrói os VFX do Herói #02 Edwin na MESMA linguagem visual dos VFX do Azlan.

Contexto (auditoria de 08/12/2026): os 24 efeitos da era Azlan vieram da biblioteca
`pixelfx` (https://github.com/patch-gg/pixelfx) — pintados, com brilho que esmaece nas
bordas (2.545–54.582 cores, 87–95% de pixels semitransparentes, 16–97 quadros). Os 16
efeitos do Edwin tinham sido feitos à mão com 6–17 cores, borda dura e 7–32 quadros,
produzindo o efeito de "recorte / colagem de revista" apontado pelo autor.

Este script refaz os 16 pela mesma via da era Azlan: escolhe o efeito equivalente no
catálogo da biblioteca, aplica a rampa canônica de Edwin (`heroi_02_edwin.md` §2.3) e
exporta o spritesheet + JSON direto para `assets/vfx/pixelfx/`.

Pré-requisito: checkout da biblioteca em PIXELFX_DIR (abaixo), que roda só com Node.

Uso:
  python tools/build_edwin_pixelfx.py --list     # mostra o mapeamento
  python tools/build_edwin_pixelfx.py --dry-run  # renderiza em records/, não copia
  python tools/build_edwin_pixelfx.py --apply    # renderiza e instala no jogo
"""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GAME_FX = ROOT / "lion-harp-game/assets/vfx/pixelfx"
PIXELFX_DIR = Path(r"C:\Users\Vi\.gemini\tools\pixelfx")
BACKUP = Path(r"C:\WINDOWS\TEMP\claude\C--Users-Vi-Projetos-the-legends-of-lions-harp\6ef7ca88-5155-4def-93e1-562426d75044\scratchpad\edwin_pre_pixelfx")

# ── Rampas canônicas de Edwin (docs/personagens/heroi_02_edwin.md §2.3) ──────────
# Escuro → claro, como a biblioteca espera. Ancoradas nas cores oficiais do guia:
#   Arcano Selvagem #6E45B8 / #9B6DFF / #C7A6FF · Vidro #83CBD4 · Fogo #EE9B55
ARCANE = ["#0E0A1A", "#1D1033", "#3A2170", "#5C36A0", "#6E45B8", "#9B6DFF", "#C7A6FF", "#FFFFFF"]
CHILL = ["#06161C", "#0B2A33", "#124A57", "#1E6B78", "#2E8E9C", "#83CBD4", "#C2ECF0", "#FFFFFF"]
FIRE = ["#1A0A0E", "#3A1012", "#6B2318", "#9C4420", "#CC6E2C", "#EE9B55", "#F8C994", "#FFF4DC"]
GALVANIC = ["#06161C", "#0C2A3A", "#14507A", "#1E7FA8", "#35A8C4", "#83CBD4", "#D2F2F7", "#FFFFFF"]
# Graxa Arcana: poça oleosa escura que precisa ler como "chão", não como luz
GREASE = ["#060410", "#0D0820", "#161038", "#241A52", "#36276E", "#4E3A94", "#6E45B8", "#9B6DFF"]
# Rajada Prismática: neutro brilhante de propósito — o jogo tinge cada um dos 7 feixes
# com EdwinVFX.PRISMATIC_COLORS via `modulate`, então a folha não pode ter cor própria.
NEUTRAL = ["#101018", "#20203A", "#3A3A66", "#5C5C99", "#8484C4", "#B8B8E4", "#E2E2F6", "#FFFFFF"]

# Teto de VRAM por folha (docs/GUIA_VFX_2D.md). Acima disso o efeito precisa de
# `__fps` menor ou `__trim` — não de uma folha gigante entrando calada no jogo.
VRAM_BUDGET_MB = 12.0

# alvo no jogo -> (efeito da biblioteca, paleta, opções extras, por que este)
MAPPING: dict[str, tuple[str, list[str], dict, str]] = {
    "wild-cast-orb":        ("arcane/spell-charge",          ARCANE,   {}, "energia reunindo na mão antes de soltar a magia"),
    "arcane-shockwave":     ("arcane/mana-burst",            ARCANE,   {}, "estouro radial com runas — a Onda de Choque"),
    "wild-arcane-circle":   ("arcane/rune-circle",           ARCANE,   {}, "círculo de runas girando no chão em perspectiva"),
    "arcane-blink-burst":   ("arcane/blink-out",             ARCANE,   {}, "colapso em linha de luz e pop de faíscas do Blink"),
    "arcane-missile-bolt":  ("projectiles/magic-missile",    ARCANE,   {}, "orbe que serpenteia com fita torcida até estourar"),
    "chromatic-orb":        ("arcane/arcane-orb",            ARCANE,   {}, "orbe de vidro esfumaçado com dois anéis orbitando"),
    "wild-ignition":        ("explosions/plasma-explosion",  ARCANE,   {}, "estouro de energia sem fumaça, com arcos — Ignição"),
    # Os dois mais longos saem a 18–20 fps para respeitar o teto de VRAM por efeito
    # (ver docs/GUIA_VFX_2D.md): a 30 fps davam 27 MB e 46 MB de folha.
    "polymorph-poof":       ("explosions/smoke-bomb",        ARCANE,   {"__fps": 18, "__trim": 60}, "baforada densa que engole o corpo na Polimorfia"),
    "glacial-spike-ray":    ("arcane/arcane-beam",           CHILL,    {"__strip_floor_shadow": True}, "mesmo feixe na rampa gélida — o Raio Glacial hitscan (sem sombra de chão assada)"),
    "prismatic-spray-beam": ("arcane/arcane-beam",           NEUTRAL,  {"__strip_floor_shadow": True}, "feixe neutro: o jogo tinge os 7 com PRISMATIC_COLORS (sem sombra de chão assada)"),
    "chill-touch-impact":   ("ice/snowflake-burst",          CHILL,    {}, "pop frio em anel com flocos — acento secundário de gelo"),
    "chill-claw-slash":     ("melee/sword-slash",            CHILL,    {"__fps": 26}, "corte gélido ágil de contato — golpes 1 e 2 do Toque Gelado"),
    "chill-reap":           ("melee/spin-slash",             CHILL,    {"__fps": 26}, "varredura circular gélida — finisher (golpe 3) do Toque Gelado"),
    "frost-bloom":          ("ice/ice-spikes",               CHILL,    {}, "lâminas de gelo irrompendo na linha do acerto"),
    "galvanic-strike":      ("melee/thrust",                 GALVANIC, {"__fps": 26}, "estocada elétrica perfurante — golpe 1 do Toque Galvânico"),
    "galvanic-slash":       ("melee/double-slash",           GALVANIC, {"__fps": 26}, "corte cruzado elétrico — golpe 2 do Toque Galvânico"),
    "galvanic-burst":       ("lightning/thunderclap",        GALVANIC, {"__fps": 18, "__trim": 24}, "trovão radial — finisher (golpe 3) do Toque Galvânico"),
    "galvanic-chain":       ("lightning/zap-hit",            GALVANIC, {"__fps": 24}, "choque de contato nos alvos encadeados (sem marcas de chão falsas)"),
    "ember-breath":         ("fire/fire-breath",             FIRE,     {"__fps": 18}, "cone contínuo de chamas — Cone de Brasas (sem polígono BladeTrailFX)"),
    "arcane-bonfire":       ("shadow/shadow-flames",         FIRE,     {"__fps": 16}, "chamas mágicas vivas sem toras de madeira — Fogueira Arcana"),
    "bonfire-eruption":     ("fire/fire-ring",               FIRE,     {"__fps": 18, "__trim": 30}, "anel expansivo de chamas na erupção inicial da Fogueira Arcana"),
    "arcane-grease":        ("nature/toxic-puddle",          GREASE,   {}, "poça oleosa com brilho interno e bolhas"),
    # ── Corpos de projétil em voo ───────────────────────────────────────────
    # Antes o projétil era desenhado em GDScript com polígonos (`_draw`), o que
    # reintroduzia a borda dura/paleta chapada dentro do próprio combate. Agora o
    # corpo voador também é sprite da biblioteca, como tudo mais.
    "proj-flame-dart":      ("fire/fireball",                FIRE,     {}, "cabeça branca-quente com cauda rasgada de chama"),
    # 36 fps: o loop de 0,5 s rende 18 quadros e respeita o piso de 16 do guia
    "proj-arcane-missile":  ("projectiles/laser-bolt",       ARCANE,   {"__fps": 36}, "bolt curto de miolo branco com pulsos correndo"),
    "proj-chromatic-orb":   ("projectiles/plasma-shot",      ARCANE,   {}, "blob com corona crepitante e cauda em gotas"),
    # `small-explosion` termina numa coluna de fumaça de ~4 s. Para um impacto que se
    # repete a cada 0,48 s durante a Chuva de Meteoros isso vira ruído: cortamos na
    # parte legível (clarão + fogo + brasas) e ainda ficamos sob o teto de VRAM.
    "meteor-blast":         ("explosions/small-explosion",   FIRE,     {"__fps": 24, "__trim": 36}, "impacto de solo com clarão, fogo e brasas"),
}


def run_render(lib_id: str, palette: list[str], extra: dict) -> Path:
    opts = {"palette": palette}
    opts.update({k: v for k, v in extra.items() if not k.startswith("__")})
    cmd = ["node", "tools/render.mjs", lib_id, "--sheet", "--no-actor", "--opts", json.dumps(opts)]
    if "__fps" in extra:
        cmd += ["--fps", str(extra["__fps"])]
    res = subprocess.run(cmd, cwd=PIXELFX_DIR, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"render falhou para {lib_id}:\n{res.stdout}\n{res.stderr}")
    name = lib_id.split("/")[-1]
    out = PIXELFX_DIR / "records" / lib_id.replace("/", "\\") / f"{name}.png"
    if not out.exists():
        out = PIXELFX_DIR / "records" / Path(lib_id) / f"{name}.png"
    if not out.exists():
        raise FileNotFoundError(f"folha não encontrada para {lib_id}: {out}")
    return out


def trim_sheet(sheet_png: Path, keep: int) -> None:
    """Mantém os primeiros `keep` quadros e reempacota a folha numa grade quadrada."""
    from PIL import Image
    sheet_json = sheet_png.with_suffix(".json")
    data = json.loads(sheet_json.read_text(encoding="utf-8"))
    frames = data["frames"][:keep]
    pfx = data["meta"]["pixelfx"]
    fw, fh = pfx["frameSize"]
    src = Image.open(sheet_png).convert("RGBA")

    cols = max(1, int(len(frames) ** 0.5 + 0.999))
    rows = (len(frames) + cols - 1) // cols
    out = Image.new("RGBA", (cols * fw, rows * fh), (0, 0, 0, 0))
    for i, fr in enumerate(frames):
        r = fr["frame"]
        tile = src.crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"]))
        nx, ny = (i % cols) * fw, (i // cols) * fh
        out.paste(tile, (nx, ny))
        fr["frame"] = {"x": nx, "y": ny, "w": fw, "h": fh}
    out.save(sheet_png)

    data["frames"] = frames
    data["meta"]["size"] = {"w": out.width, "h": out.height}
    pfx["frames"] = len(frames)
    pfx["columns"] = cols
    for tag in data["meta"].get("frameTags", []):
        tag["to"] = len(frames) - 1
    sheet_json.write_text(json.dumps(data, indent=1), encoding="utf-8")


def strip_floor_shadow(sheet_png: Path, y_start: int = 72) -> int:
    """Remove apenas a sombra neutra escura de chão assada sob feixes horizontais."""
    from PIL import Image
    sheet_json = sheet_png.with_suffix(".json")
    data = json.loads(sheet_json.read_text(encoding="utf-8"))
    im = Image.open(sheet_png).convert("RGBA")
    px = im.load()
    removed = 0
    for fr in data.get("frames", []):
        r = fr["frame"]
        x0, y0, w, h = int(r["x"]), int(r["y"]), int(r["w"]), int(r["h"])
        for ly in range(y_start, h):
            gy = y0 + ly
            for lx in range(w):
                gx = x0 + lx
                cr, cg, cb, ca = px[gx, gy]
                if ca == 0:
                    continue
                sat = max(cr, cg, cb) - min(cr, cg, cb)
                if sat < 28 and max(cr, cg, cb) < 130:
                    px[gx, gy] = (0, 0, 0, 0)
                    removed += 1
    if removed:
        im.save(sheet_png)
    return removed


def install(target: str, sheet_png: Path) -> tuple[int, int, int]:
    sheet_json = sheet_png.with_suffix(".json")
    BACKUP.mkdir(parents=True, exist_ok=True)
    for ext in (".png", ".json"):
        src = GAME_FX / f"{target}{ext}"
        if src.exists():
            bak = BACKUP / f"{target}{ext}"
            if not bak.exists():
                shutil.copy2(src, bak)

    shutil.copy2(sheet_png, GAME_FX / f"{target}.png")
    data = json.loads(sheet_json.read_text(encoding="utf-8"))
    # O nome interno precisa casar com o alvo no jogo, não com o id da biblioteca
    data.setdefault("meta", {})["image"] = f"{target}.png"
    for tag in data.get("meta", {}).get("frameTags", []):
        tag["name"] = target
    for i, fr in enumerate(data.get("frames", [])):
        fr["filename"] = f"{target} {i}"
    (GAME_FX / f"{target}.json").write_text(json.dumps(data, indent=1), encoding="utf-8")

    pfx = data.get("meta", {}).get("pixelfx", {})
    size = data.get("meta", {}).get("size", {})
    return int(pfx.get("frames", 0)), int(size.get("w", 0)), int(size.get("h", 0))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--apply", action="store_true")
    args = ap.parse_args()

    if args.list or not (args.dry_run or args.apply):
        print(f"{'alvo no jogo':24s} {'efeito da biblioteca':30s} por quê")
        for tgt, (lib, _pal, _o, why) in MAPPING.items():
            print(f"{tgt:24s} {lib:30s} {why}")
        if not (args.dry_run or args.apply):
            return

    for tgt, (lib, pal, extra, _why) in MAPPING.items():
        sheet = run_render(lib, pal, extra)
        if "__trim" in extra:
            trim_sheet(sheet, int(extra["__trim"]))
        if extra.get("__strip_floor_shadow"):
            strip_floor_shadow(sheet, 72)
        if args.apply:
            n, w, h = install(tgt, sheet)
            mb = w * h * 4 / 1048576
            flag = "" if mb <= VRAM_BUDGET_MB else f"  <<< ACIMA DO TETO ({VRAM_BUDGET_MB} MB)"
            print(f"  {tgt:24s} <- {lib:30s} {n:3d} quadros  folha {w}x{h}  {mb:5.1f} MB{flag}")
        else:
            print(f"  {tgt:24s} <- {lib:30s} (renderizado em {sheet})")

    if args.apply:
        print(f"\nBackups dos antigos: {BACKUP}")


if __name__ == "__main__":
    main()
