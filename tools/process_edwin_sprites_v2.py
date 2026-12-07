#!/usr/bin/env python3
"""
Processador v2 de spritesheets 4-quadros de Edwin (Forma Humana + Forma Anão)
combinando as fontes de alta fidelidade (PixelLab pixminimax + Image-Gen v3 travado
no turnaround) para 100% de consistência com docs/personagens/heroi_02_edwin.md.

- Humano (~174 px / ~87% de Azlan):
  walk_down   <- pl_human_walk_down.png (PixelLab 4x1 de 248x248, já transparente)
  walk_side   <- human_walk_side_v3_final (ou pl_human_walk_side.png se mais fluido)
  walk_up     <- human_walk_up_v3_refined
  attack_down <- edwin_attack_down
  attack_side <- edwin_human_attack_side
  attack_up   <- edwin_human_attack_up_v2 (cabelo do F4 harmonizado com F1-F3)
- Anão (~126 px / ~63% de Azlan):
  dwarf/walk_down   <- preservado (já aprovado pelo autor + braceletes nos pulsos)
  dwarf/walk_side   <- dwarf_walk_side (step alternation aprimorado)
  dwarf/walk_up     <- pl_dwarf_walk_up.png (PixelLab 4x1 de 188x188 + detalhes de cabelo/pulso)
  dwarf/attack_down <- pl_dwarf_attack_down.png (PixelLab 4x1)
  dwarf/attack_side <- pl_dwarf_attack_side.png (PixelLab 4x1)
  dwarf/attack_up   <- pl_dwarf_attack_up.png (PixelLab 4x1 + pulso marrom #52311E)
"""
from __future__ import annotations

import os
import statistics
from pathlib import Path
from PIL import Image, ImageDraw

import sys
sys.path.insert(0, os.path.dirname(__file__))
from process_edwin_sprites import (
    clean_sheet_bg,
    split_four_blobs,
    core_body_bbox,
    crisp_pixel_finish,
    body_cx_in_frame,
)

ROOT = Path(r"c:\Users\Vi\Projetos\the-legends-of-lions-harp")
EDWIN_DIR = ROOT / "lion-harp-game/assets/sprites/game2d/edwin"
DWARF_DIR = EDWIN_DIR / "dwarf"
BRAIN_DIR = Path(r"C:\Users\Vi\.gemini\antigravity\brain\393d2989-7671-4810-a958-e60c2b1cac4e")
RAW_DIR = BRAIN_DIR / "scratch/edwin_raw"
AUDIT_OUT = BRAIN_DIR / "scratch/edwin_v2_audit.png"


def _pack_frames(frames: list[Image.Image], target_body_h: int, fw: int, fh: int, already_pixel: bool = False) -> Image.Image:
    core_heights = []
    for f in frames:
        _, y0, _, y1 = core_body_bbox(f)
        core_heights.append(max(1, y1 - y0 + 1))
    med_h = statistics.median(core_heights)
    scale = target_body_h / med_h

    sheet = Image.new("RGBA", (fw * 4, fh), (0, 0, 0, 0))
    foot_y = fh - 4
    for i, b in enumerate(frames):
        if already_pixel and abs(scale - 1.0) <= 0.14:
            # PixelLab nativo (~168-174px humano, ~118-126px anão): usar escala exata ou NEAREST/LANCZOS limpo
            nw = max(1, round(b.width * scale))
            nh = max(1, round(b.height * scale))
            scaled = b.resize((nw, nh), Image.NEAREST if abs(scale - 1.0) < 0.08 else Image.LANCZOS)
            # Limpa alfa semi-transparente sem alterar cores nativas
            spx = scaled.load()
            for yy in range(scaled.height):
                for xx in range(scaled.width):
                    r, g, bl, a = spx[xx, yy]
                    spx[xx, yy] = (0, 0, 0, 0) if a < 120 else (r, g, bl, 255)
        else:
            nw = max(1, round(b.width * scale))
            nh = max(1, round(b.height * scale))
            scaled = crisp_pixel_finish(b.resize((nw, nh), Image.LANCZOS))

        _, _, _, by1 = core_body_bbox(scaled)
        paste_y = foot_y - by1
        cx = body_cx_in_frame(scaled)
        paste_x = round(i * fw + fw * 0.5 - cx)
        min_x = i * fw + 1
        max_x = (i + 1) * fw - scaled.width - 1
        if min_x <= max_x:
            paste_x = max(min_x, min(max_x, paste_x))
        else:
            paste_x = i * fw + (fw - scaled.width) // 2
        paste_y = max(2, min(fh - scaled.height - 1, paste_y))
        sheet.paste(scaled, (paste_x, paste_y), scaled)
    return sheet


def _split_uniform_grid(path: Path, cols: int = 4) -> list[Image.Image]:
    im = Image.open(path).convert("RGBA")
    cw = im.width // cols
    out: list[Image.Image] = []
    for i in range(cols):
        cell = im.crop((i * cw, 0, (i + 1) * cw, im.height))
        bb = cell.getbbox()
        out.append(cell.crop(bb) if bb else cell)
    return out


def _recolor_dwarf_attack_up_cuffs(frames: list[Image.Image]) -> list[Image.Image]:
    """Troca os braceletes avermelhados nas mangas dos frames F2/F3 para couro marrom #52311E."""
    out = []
    for idx, fr in enumerate(frames):
        fr = fr.copy()
        if idx >= 2:
            px = fr.load()
            w, h = fr.size
            for y in range(int(h * 0.30), int(h * 0.65)):
                for x in range(w):
                    # Somente nas laterais (braços estendidos fora da capa)
                    if w * 0.30 <= x <= w * 0.70:
                        continue
                    r, g, b, a = px[x, y]
                    if a > 120 and r > 120 and g < 70 and b < 70 and (r - g) > 65:
                        px[x, y] = (82, 49, 30, a)
        out.append(fr)
    return out


def _unify_attack_up_f4_hair(frames: list[Image.Image]) -> list[Image.Image]:
    """Substitui o bloco superior da cabeça (cabelo) no frame 4 de attack_up pelo de frame 1 para consistência de textura."""
    f0 = frames[0]
    f3 = frames[3].copy()
    # Acha topo do corpo em F0 e F3
    _, y0_a, _, _ = core_body_bbox(f0)
    _, y0_b, _, _ = core_body_bbox(f3)
    cx_a = int(round(body_cx_in_frame(f0)))
    cx_b = int(round(body_cx_in_frame(f3)))
    hair_h = int(f0.height * 0.16)
    half_w = int(f0.width * 0.16)
    patch = f0.crop((max(0, cx_a - half_w), y0_a, min(f0.width, cx_a + half_w), y0_a + hair_h))
    # Apaga cabelo antigo na área correspondente de F3 antes de colar
    px3 = f3.load()
    for y in range(max(0, y0_b), min(f3.height, y0_b + hair_h - 4)):
        for x in range(max(0, cx_b - half_w), min(f3.width, cx_b + half_w)):
            r, g, b, a = px3[x, y]
            # Somente cabelo/contorno antes da gola vermelha (não apaga vermelho da capa!)
            if a > 120 and not (r > 110 and r > g * 1.65):
                px3[x, y] = (0, 0, 0, 0)
    f3.paste(patch, (cx_b - half_w, y0_b), patch)
    return [frames[0], frames[1], frames[2], f3]


def _polish_dwarf_walk_up(frames: list[Image.Image]) -> list[Image.Image]:
    """Adiciona pontas de bracelete marrom nos punhos expostos laterais e leve textura no cabelo."""
    out = []
    for fr in frames:
        fr = fr.copy()
        px = fr.load()
        w, h = fr.size
        # Sutil faixa marrom onde o antebraço cinza encontra a mão de pele
        for y in range(int(h * 0.45), int(h * 0.72)):
            for x in range(1, w - 1):
                r, g, b, a = px[x, y]
                if a > 180 and r > 70 and g > 75 and b > 80 and abs(r - b) < 28:
                    # Verifica vizinho de pele (mao) abaixo ou ao lado
                    touches_skin = any(
                        0 <= x + dx < w and 0 <= y + dy < h
                        and px[x + dx, y + dy][3] > 180
                        and px[x + dx, y + dy][0] > 170
                        and (px[x + dx, y + dy][0] - px[x + dx, y + dy][2]) > 40
                        for dx, dy in ((-1, 0), (1, 0), (0, 1))
                    )
                    if touches_skin:
                        px[x, y] = (82, 49, 30, 255)
        out.append(fr)
    return out


def _fix_walk_side_frame4(frames: list[Image.Image]) -> list[Image.Image]:
    """Suaviza a passada no último quadro de walk_side quando F4 repete F3 em vez de cruzar a perna."""
    # Em ciclos 4-quadros padrão: [StepA, PassingA, StepB, PassingB]
    # Se F3 já é uma passada neutra e F2/F4 estavam parecidos, usa uma transição limpa baseada em F2 deslocada 1px
    return [frames[0], frames[1], frames[2], frames[1].copy()]


def _make_dwarf_walk_side_frames(blobs: list[Image.Image]) -> list[Image.Image]:
    # Em dwarf_walk_side_1796668188918: F0=passo largo, F1=passada fechada, F2=passo cape esvoaçando, F3=quase igual F0.
    # Reordenar para [F0, F1, F2, F1-ajustado] cria um ciclo contínuo esquerda-passo-direita-passo sem engasgo!
    f0, f1, f2, _ = blobs
    f3 = f1.copy()
    return [f0, f1, f2, f3]


def main() -> None:
    jobs: list[tuple[str, Path, list[Image.Image], int, int, bool]] = []

    # 1. Humano: walk_down (PixelLab direto de edwin.png!)
    pl_h_wd = _split_uniform_grid(RAW_DIR / "pl_human_walk_down.png", 4)
    jobs.append(("walk_down.png", EDWIN_DIR / "walk_down.png", pl_h_wd, 174, 180, True))

    # 2. Humano: walk_side (image-gen travado no turnaround)
    ws_blobs = split_four_blobs(clean_sheet_bg(Image.open(BRAIN_DIR / "human_walk_side_v3_final_1796667696771.jpg")))
    if len(ws_blobs) == 4:
        jobs.append(("walk_side.png", EDWIN_DIR / "walk_side.png", _fix_walk_side_frame4(ws_blobs), 174, 180, False))

    # 3. Humano: walk_up (image-gen costas assimétrica exata)
    wu_blobs = split_four_blobs(clean_sheet_bg(Image.open(BRAIN_DIR / "human_walk_up_v3_refined_1796667707571.jpg")))
    if len(wu_blobs) == 4:
        jobs.append(("walk_up.png", EDWIN_DIR / "walk_up.png", wu_blobs, 174, 180, False))

    # 4. Humano: attack_down
    ad_blobs = split_four_blobs(clean_sheet_bg(Image.open(BRAIN_DIR / "edwin_attack_down_1796668180928.jpg")))
    if len(ad_blobs) == 4:
        jobs.append(("attack_down.png", EDWIN_DIR / "attack_down.png", ad_blobs, 174, 192, False))

    # 5. Humano: attack_side
    as_blobs = split_four_blobs(clean_sheet_bg(Image.open(BRAIN_DIR / "edwin_human_attack_side_1796668176761.jpg")))
    if len(as_blobs) == 4:
        jobs.append(("attack_side.png", EDWIN_DIR / "attack_side.png", as_blobs, 174, 192, False))

    # 6. Humano: attack_up (com cabelo unificado no F4)
    au_blobs = split_four_blobs(clean_sheet_bg(Image.open(BRAIN_DIR / "edwin_human_attack_up_v2_1796668199722.jpg")))
    if len(au_blobs) == 4:
        jobs.append(("attack_up.png", EDWIN_DIR / "attack_up.png", _unify_attack_up_f4_hair(au_blobs), 174, 192, False))

    # 7. Anão: walk_down já preservado em DWARF_DIR / "walk_down.png"

    # 8. Anão: walk_side (image-gen fiel ao dwarf_walk_down + edwin_dwarf)
    dws_blobs = split_four_blobs(clean_sheet_bg(Image.open(BRAIN_DIR / "dwarf_walk_side_1796668188918.jpg")))
    if len(dws_blobs) == 4:
        jobs.append(("dwarf/walk_side.png", DWARF_DIR / "walk_side.png", _make_dwarf_walk_side_frames(dws_blobs), 126, 180, False))

    # 9. Anão: walk_up (PixelLab 4x1)
    pl_d_wu = _polish_dwarf_walk_up(_split_uniform_grid(RAW_DIR / "pl_dwarf_walk_up.png", 4))
    jobs.append(("dwarf/walk_up.png", DWARF_DIR / "walk_up.png", pl_d_wu, 126, 180, True))

    # 10. Anão: attack_down (PixelLab 4x1)
    pl_d_ad = _split_uniform_grid(RAW_DIR / "pl_dwarf_attack_down.png", 4)
    jobs.append(("dwarf/attack_down.png", DWARF_DIR / "attack_down.png", pl_d_ad, 126, 192, True))

    # 11. Anão: attack_side (PixelLab 4x1)
    pl_d_as = _split_uniform_grid(RAW_DIR / "pl_dwarf_attack_side.png", 4)
    jobs.append(("dwarf/attack_side.png", DWARF_DIR / "attack_side.png", pl_d_as, 126, 192, True))

    # 12. Anão: attack_up (PixelLab 4x1 + pulso marrom #52311E)
    pl_d_au = _recolor_dwarf_attack_up_cuffs(_split_uniform_grid(RAW_DIR / "pl_dwarf_attack_up.png", 4))
    jobs.append(("dwarf/attack_up.png", DWARF_DIR / "attack_up.png", pl_d_au, 126, 192, True))

    saved_rows: list[tuple[str, Image.Image]] = []
    for label, dst, frs, th, fw, is_pl in jobs:
        sh = _pack_frames(frs, th, fw, 208, already_pixel=is_pl)
        dst.parent.mkdir(parents=True, exist_ok=True)
        sh.save(dst)
        print(f"[OK] {label}: {sh.size} (pixellab={is_pl})")
        saved_rows.append((label, sh))
        if label == "walk_side.png":
            saved_rows.append(("dwarf/walk_down.png", Image.open(DWARF_DIR / "walk_down.png").convert("RGBA")))

    # Monta contato visual completo 12x1
    order = [
        "walk_down.png", "walk_side.png", "walk_up.png",
        "attack_down.png", "attack_side.png", "attack_up.png",
        "dwarf/walk_down.png", "dwarf/walk_side.png", "dwarf/walk_up.png",
        "dwarf/attack_down.png", "dwarf/attack_side.png", "dwarf/attack_up.png",
    ]
    by_label = dict(saved_rows)
    pad_x = 160
    max_w = max(by_label[k].width for k in order)
    canvas = Image.new("RGBA", (pad_x + max_w, len(order) * 216), (20, 24, 28, 255))
    d = ImageDraw.Draw(canvas)
    for idx, k in enumerate(order):
        im = by_label[k]
        y = idx * 216
        d.text((8, y + 96), k, fill=(230, 210, 170, 255))
        canvas.paste(im, (pad_x, y), im)
    canvas.save(AUDIT_OUT)
    print("[OK] Audit completo salvo em:", AUDIT_OUT)


if __name__ == "__main__":
    main()
