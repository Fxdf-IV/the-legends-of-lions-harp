#!/usr/bin/env python3
"""
Ajuste cirúrgico de consistência visual na capa assimétrica ("torta") do Herói #02 Edwin:
- Garante em TODOS os sprites (Forma Humana e Forma Anão) que a capa tenha uma ponta
  visivelmente maior/mais longa que a outra, sem cortes retos/simétricos no rodapé:
  * Down / Front: ponta mais longa à esquerda do espectador (lado direito de Edwin), mais curta à direita.
  * Up   / Back : ponta mais curta à esquerda do espectador (revelando bota/calça esquerda no Anão),
                  varrendo diagonalmente para ponta longa à direita do espectador (arrastando no chão).
  * Side (olhando p/ direita): ponta longa atrás à esquerda, corte diagonal subindo para a perna dianteira.
- Também limpa manchas escuras ruidosas na capa de dwarf/attack_up.png (F2/F3).
"""
from __future__ import annotations

import shutil
from pathlib import Path
from PIL import Image

ROOT = Path(r"c:\Users\Vi\Projetos\the-legends-of-lions-harp")
SPRITES = ROOT / "lion-harp-game/assets/sprites/game2d"
EDWIN_DIR = SPRITES / "edwin"
DWARF_DIR = EDWIN_DIR / "dwarf"
SCRATCH = Path(r"C:\Users\Vi\.gemini\antigravity\brain\393d2989-7671-4810-a958-e60c2b1cac4e\scratch")
BACKUP_DIR = SCRATCH / "edwin_pre_cape"

OUTLINE = (7, 9, 12, 255)
CLOAK_DARK = (92, 40, 36, 255)    # #5C2824
CLOAK_BASE = (138, 60, 52, 255)   # ~#823B35
CLOAK_LITE = (168, 84, 74, 255)   # ~#A3524B
PANT_DARK = (42, 44, 35, 255)     # #2A2C23
PANT_MID = (63, 65, 52, 255)      # #3F4134
PANT_LITE = (86, 88, 71, 255)     # #575948
BOOT_DARK = (29, 25, 24, 255)     # #1D1918
BOOT_MID = (46, 39, 37, 255)      # #2E2725
BOOT_LITE = (69, 59, 55, 255)     # #453B37


def ensure_backups() -> None:
    if BACKUP_DIR.exists():
        return
    BACKUP_DIR.mkdir(parents=True, exist_ok=True)
    for rel in [
        "edwin.png", "edwin_dwarf.png",
        "edwin/walk_down.png", "edwin/walk_side.png", "edwin/walk_up.png",
        "edwin/attack_down.png", "edwin/attack_side.png", "edwin/attack_up.png",
        "edwin/dwarf/walk_down.png", "edwin/dwarf/walk_side.png", "edwin/dwarf/walk_up.png",
        "edwin/dwarf/attack_down.png", "edwin/dwarf/attack_side.png", "edwin/dwarf/attack_up.png",
    ]:
        src = SPRITES / rel
        dst = BACKUP_DIR / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, dst)


def load_backup(rel: str) -> Image.Image:
    return Image.open(BACKUP_DIR / rel).convert("RGBA")


def is_cloak_red(r: int, g: int, b: int, a: int) -> bool:
    if a < 120:
        return False
    # Red/terracotta cloak: strong red dominance over green & blue, excluding light skin
    if (r - g) >= 18 and (r - b) >= 16 and r >= 52 and not (r > 170 and g > 110):
        return True
    return False


def is_dark_outline(r: int, g: int, b: int, a: int) -> bool:
    return a >= 120 and r < 34 and g < 32 and b < 36


def _is_boot_or_trouser(r: int, g: int, b: int, a: int) -> bool:
    if a < 120:
        return False
    if is_cloak_red(r, g, b, a):
        return False
    # Skin / paper / vial / brass / slate tunic / olive pants / leather boots
    return not is_dark_outline(r, g, b, a)


def trim_cloak_below_curve(
    cell: Image.Image,
    x_min: int,
    x_max: int,
    y_cut_fn,
    protect_legs: bool = True,
) -> None:
    """Apaga pixels de capa (e seu contorno externo adjacente) abaixo da curva y_cut_fn(x),
    reaplicando contorno escuro de 1px e dobra sombreada exatamente ao longo da nova barra."""
    w, h = cell.size
    px = cell.load()
    erased: list[tuple[int, int]] = []

    for x in range(max(1, x_min), min(w - 1, x_max + 1)):
        yc = int(round(y_cut_fn(x)))
        for y in range(max(1, yc + 1), h - 1):
            r, g, b, a = px[x, y]
            if a < 80:
                continue
            if protect_legs and _is_boot_or_trouser(r, g, b, a):
                continue
            if is_cloak_red(r, g, b, a):
                px[x, y] = (0, 0, 0, 0)
                erased.append((x, y))
            elif is_dark_outline(r, g, b, a):
                # Erase outline only if adjacent to cloak and NOT protecting adjacent leg/boot pixels
                adj_leg = any(
                    0 <= x + dx < w and 0 <= y + dy < h and _is_boot_or_trouser(*px[x + dx, y + dy])
                    for dx in (-1, 0, 1) for dy in (-1, 0, 1)
                )
                adj_cloak_or_erased = any(
                    0 <= x + dx < w and 0 <= y + dy < h and (
                        is_cloak_red(*px[x + dx, y + dy]) or (x + dx, y + dy) in erased
                    )
                    for dx in (-2, -1, 0, 1, 2) for dy in (-2, -1, 0, 1, 2)
                )
                if adj_cloak_or_erased and not adj_leg:
                    px[x, y] = (0, 0, 0, 0)
                    erased.append((x, y))

    # Remove dangling 1px dark speckles left inside cut area
    for x in range(max(1, x_min), min(w - 1, x_max + 1)):
        yc = int(round(y_cut_fn(x)))
        for y in range(max(1, yc + 1), h - 1):
            if is_dark_outline(*px[x, y]):
                solid_n = sum(
                    1 for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))
                    if px[x + dx, y + dy][3] >= 120
                )
                if solid_n <= 1:
                    px[x, y] = (0, 0, 0, 0)

    # Re-stroke crisp 1px dark outline + 1px shadow edge where cloak meets newly opened air
    erased_set = set(erased)
    border_pts: list[tuple[int, int]] = []
    for x in range(max(1, x_min - 1), min(w - 1, x_max + 2)):
        for y in range(1, h - 1):
            if not is_cloak_red(*px[x, y]):
                continue
            touches_new_air = any(
                px[x + dx, y + dy][3] < 80 and (
                    (x + dx, y + dy) in erased_set or (x_min <= x <= x_max and y >= int(round(y_cut_fn(x))) - 2)
                )
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))
            )
            if touches_new_air:
                border_pts.append((x, y))
    for x, y in border_pts:
        px[x, y] = OUTLINE
        if y - 1 >= 0 and is_cloak_red(*px[x, y - 1]):
            px[x, y - 1] = CLOAK_DARK


def trim_cloak_right_region(cell: Image.Image, x_start: int, y_min: int = 120, y_max: int = 205) -> None:
    """Remove extensão horizontal excedente da capa para x >= x_start e fecha contorno esquerdo."""
    w, h = cell.size
    px = cell.load()
    erased: set[tuple[int, int]] = set()
    for y in range(max(1, y_min), min(h - 1, y_max + 1)):
        for x in range(max(1, x_start), w - 1):
            r, g, b, a = px[x, y]
            if a < 80:
                continue
            if _is_boot_or_trouser(r, g, b, a):
                continue
            if is_cloak_red(r, g, b, a) or is_dark_outline(r, g, b, a):
                if is_dark_outline(r, g, b, a):
                    adj_leg = any(
                        0 <= x + dx < w and 0 <= y + dy < h and _is_boot_or_trouser(*px[x + dx, y + dy])
                        for dx in (-1, 0, 1) for dy in (-1, 0, 1)
                    )
                    if adj_leg:
                        continue
                px[x, y] = (0, 0, 0, 0)
                erased.add((x, y))
    for y in range(max(1, y_min), min(h - 1, y_max + 1)):
        for x in range(max(1, x_start - 3), min(w - 1, x_start + 1)):
            if is_cloak_red(*px[x, y]):
                if any(px[x + dx, y + dy][3] < 80 for dx, dy in ((1, 0), (0, 1), (0, -1))):
                    px[x, y] = OUTLINE


def lerp(a: float, b: float, t: float) -> float:
    t = max(0.0, min(1.0, t))
    return a + (b - a) * t


def purge_floating_specks(cell: Image.Image, min_size: int = 28) -> None:
    """Remove ilhas isoladas pequenas (< min_size pixels opacos) deixadas no ar após recortes."""
    from collections import deque
    w, h = cell.size
    px = cell.load()
    seen = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if seen[y][x] or px[x, y][3] < 80:
                continue
            comp: list[tuple[int, int]] = []
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[y][x] = True
            while q:
                cx, cy = q.popleft()
                comp.append((cx, cy))
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        if dx == 0 and dy == 0:
                            continue
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and px[nx, ny][3] >= 80:
                            seen[ny][nx] = True
                            q.append((nx, ny))
            if len(comp) < min_size:
                for px_x, px_y in comp:
                    px[px_x, px_y] = (0, 0, 0, 0)


def draw_dwarf_side_rear_leg(cell: Image.Image, leg_cx: int, foot_y: int = 203, leg_top_y: int = 166) -> None:
    """Preenche calça oliva + bota traseira do Anão na visão lateral atrás da capa erguida,
    evitando que o pé traseiro pareça desconectado quando a capa sobe em diagonal."""
    leg = Image.new("RGBA", cell.size, (0, 0, 0, 0))
    px = leg.load()
    cuff_y = foot_y - 16
    for y in range(leg_top_y, cuff_y + 1):
        hw = 7
        for x in range(leg_cx - hw, leg_cx + hw + 1):
            if x == leg_cx - hw or x == leg_cx + hw:
                px[x, y] = OUTLINE
            elif x <= leg_cx - 2:
                px[x, y] = PANT_DARK
            else:
                px[x, y] = PANT_MID
    for y in range(cuff_y, foot_y + 1):
        hw = 7 if y < foot_y - 5 else 8
        for x in range(leg_cx - hw, leg_cx + hw + 3):
            is_edge = (x == leg_cx - hw or x == leg_cx + hw + 2 or y == cuff_y or y >= foot_y - 1)
            if is_edge:
                px[x, y] = OUTLINE
            elif y >= foot_y - 4:
                px[x, y] = BOOT_DARK
            else:
                px[x, y] = BOOT_MID if x > leg_cx - 2 else BOOT_DARK
    composed = Image.alpha_composite(leg, cell)
    cell.paste(composed, (0, 0))


def clean_back_cloak_noise(cell: Image.Image, x0: int, x1: int, y0: int, y1: int) -> None:
    """Limpa manchas marrons escuras ruidosas dentro da capa terracota (dwarf/attack_up F2/F3),
    convertendo manchas sujas em degraus limpos CLOAK_DARK / CLOAK_BASE."""
    px = cell.load()
    replacements: list[tuple[int, int, tuple[int, int, int, int]]] = []
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b, a = px[x, y]
            if a < 180:
                continue
            near_air = any(px[x + dx, y + dy][3] < 120 for dx in range(-2, 3) for dy in range(-2, 3))
            if near_air:
                continue
            # Detecta pixels marrons/sujos dentro do manto (escuridão média ou baixa saturação avermelhada)
            is_dirty_spot = (r < 126 and (r - b) < 62) or (r < 105 and (r - g) < 64)
            if not is_dirty_spot:
                continue
            # Mantém apenas linhas verticais nítidas de dobra (1px de largura bem definida)
            col_dark = sum(1 for dy in range(-3, 4) if px[x, y + dy][0] < 90)
            row_dark = sum(1 for dx in range(-2, 3) if px[x + dx, y][0] < 90)
            red_neighbors = [
                px[x + dx, y + dy]
                for dx in range(-4, 5) for dy in range(-4, 5)
                if px[x + dx, y + dy][3] > 180 and px[x + dx, y + dy][0] >= 118 and (px[x + dx, y + dy][0] - px[x + dx, y + dy][1]) >= 38
            ]
            if len(red_neighbors) >= 16 and not (col_dark >= 6 and row_dark <= 1):
                replacements.append((x, y, CLOAK_BASE if r >= 72 else CLOAK_DARK))
    for x, y, col in replacements:
        px[x, y] = col


def draw_dwarf_back_left_leg(cell: Image.Image, foot_x: int, foot_y: int, leg_top_y: int, stride_dy: int = 0) -> None:
    """Desenha perna esquerda traseira (calça oliva + bota couro escuro) sob a ponta curta da capa do Anão."""
    px = cell.load()
    fy = foot_y + stride_dy
    cuff_y = fy - 16
    sole_y = fy

    # Calça (olive-slate) do topo até topo da bota
    for y in range(leg_top_y, cuff_y + 1):
        hw = 7
        for x in range(foot_x - hw, foot_x + hw + 1):
            if px[x, y][3] >= 120:
                continue
            if x == foot_x - hw or x == foot_x + hw:
                px[x, y] = OUTLINE
            elif x <= foot_x - 3:
                px[x, y] = PANT_DARK
            elif x >= foot_x + 3:
                px[x, y] = PANT_MID
            else:
                px[x, y] = PANT_LITE if y < cuff_y - 3 else PANT_MID

    # Bota robusta de anão vista de costas (cano + sola larga arredondada)
    for y in range(cuff_y, sole_y + 1):
        t = (y - cuff_y) / max(1, sole_y - cuff_y)
        hw = 8 if t < 0.55 else 9
        for x in range(foot_x - hw, foot_x + hw + 1):
            # Não sobrescreve a própria capa se estiver acima da bainha nova
            if px[x, y][3] >= 120 and is_cloak_red(*px[x, y]):
                continue
            is_edge = (x == foot_x - hw or x == foot_x + hw or y == cuff_y or y >= sole_y - 1)
            if is_edge:
                px[x, y] = OUTLINE
            elif y == cuff_y + 1 or y == cuff_y + 2:
                # Dobra superior da bota
                px[x, y] = BOOT_MID if x > foot_x - 3 else BOOT_DARK
            elif y >= sole_y - 4:
                # Sola/calcanhar escuro
                px[x, y] = BOOT_DARK
            elif abs(x - (foot_x + 1)) <= 3:
                px[x, y] = BOOT_LITE if t < 0.45 else BOOT_MID
            else:
                px[x, y] = BOOT_DARK


def paint_cloak_right_tip_tail(cell: Image.Image, tip_x: int, top_y: int, bot_y: int) -> None:
    """Garante uma ponta longa diagonal bem definida no lado direito da visão de costas do Anão."""
    px = cell.load()
    # Garante preenchimento sólido da ponta longa à direita (x around tip_x-12 .. tip_x)
    for y in range(top_y, bot_y + 1):
        t = (y - top_y) / max(1, bot_y - top_y)
        xl = int(round(tip_x - 16 + t * 10))
        xr = int(round(tip_x + 3 - t * 2))
        for x in range(xl, xr + 1):
            if px[x, y][3] >= 120 and not is_dark_outline(*px[x, y]):
                continue
            if x == xl or x == xr or y == bot_y:
                px[x, y] = OUTLINE
            elif x <= xl + 3 or y >= bot_y - 2:
                px[x, y] = CLOAK_DARK
            elif x >= xr - 3:
                px[x, y] = CLOAK_LITE if t < 0.7 else CLOAK_BASE
            else:
                px[x, y] = CLOAK_BASE


def fix_human_sheets() -> None:
    # 1. edwin/attack_side.png: F0, F1, F3 tinham retalho reto longo atrás da perna dianteira (x=80..135)
    im = load_backup("edwin/attack_side.png")
    fw = 192
    for c, pts in [
        (0, (68, 178, 118, 146)),
        (1, (68, 178, 122, 146)),
        (3, (64, 176, 108, 142)),
    ]:
        cell = im.crop((c * fw, 0, (c + 1) * fw, im.height))
        x0, y0, x1, y1 = pts
        trim_cloak_below_curve(
            cell, x_min=74, x_max=138,
            y_cut_fn=lambda x, x0=x0, y0=y0, x1=x1, y1=y1: lerp(y0, y1, (x - x0) / max(1, x1 - x0)),
            protect_legs=True,
        )
        if c == 0:
            cpx = cell.load()
            for xx in range(126, 142):
                for yy in range(148, 200):
                    if is_dark_outline(*cpx[xx, yy]):
                        cpx[xx, yy] = (0, 0, 0, 0)
        purge_floating_specks(cell, 52)
        im.paste(cell, (c * fw, 0))
    im.save(EDWIN_DIR / "attack_side.png")

    # 2. edwin/walk_side.png: afina leve sobra atrás da panturrilha direita em F1/F3
    im = load_backup("edwin/walk_side.png")
    fw = 180
    for c in (1, 3):
        cell = im.crop((c * fw, 0, (c + 1) * fw, im.height))
        trim_cloak_below_curve(
            cell, x_min=86, x_max=118,
            y_cut_fn=lambda x: lerp(172, 152, (x - 84) / 32.0),
            protect_legs=True,
        )
        im.paste(cell, (c * fw, 0))
    im.save(EDWIN_DIR / "walk_side.png")

    # 3. edwin/attack_down.png: alinha ponta direita de F1 com F0/F2/F3 (sem baixar até panturrilha)
    im = load_backup("edwin/attack_down.png")
    fw = 192
    cell = im.crop((1 * fw, 0, 2 * fw, im.height))
    trim_cloak_below_curve(
        cell, x_min=110, x_max=142,
        y_cut_fn=lambda x: lerp(164, 154, (x - 110) / 26.0),
        protect_legs=True,
    )
    im.paste(cell, (1 * fw, 0))
    im.save(EDWIN_DIR / "attack_down.png")


def _clean_edwin_dwarf_saiote_and_wrists(im: Image.Image) -> None:
    """Remove integralmente o saiote comprido em edwin_dwarf.png de forma orgânica:
    - Mantém a cinta e o gibão originais até y=84; abaixo disso fecha suavemente uma bainha
      curta arredondada (sem caimento longo nos joelhos).
    - Apaga as duas abas compridas laterais (x=54..62 em y=89..114 e x=79..90 em y=88..112),
      revelando as coxas separadas (oliva escuro orgânico) conectando direto ao cano já
      existente da bota em y=103..123 e a dobra traseira da capa somente atrás da perna.
    - Adiciona o bracelete de couro curto com rebite no punho direito (mão esquerda do anão).
    """
    px = im.load()
    w, h = im.size

    # 1. Remove completamente as abas do saiote abaixo de y=88, preservando a ponta estreita
    #    da bainha da adaga em x=77..80 (y<=93) e a bota existente abaixo de y=104 (x=61..87).
    for y in range(86, 117):
        for x in range(54, 92):
            if 77 <= x <= 80 and y <= 93:
                continue  # bainha da adaga
            r, g, b, a = px[x, y]
            if a < 100:
                continue
            # Preserva apenas os pés/cano real da bota dianteira (x=61..85, y>=105) e o fundo externo da capa à esquerda (x<=54)
            if y >= 106 and 61 <= x <= 85 and (r < 92 and (r - g) <= 22):
                continue
            # Remove todo resto de retalho verde/vermelho que formava o saiote na frente
            px[x, y] = (0, 0, 0, 0)

    # 2. Fecha bainha curta orgânica da túnica/colete em y=85..89 (túnica ardósia discreta sob o cinto)
    tunic_dark = (35, 43, 48, 255)
    tunic_mid = (55, 67, 74, 255)
    # Faixa direita da túnica (entre o livro x=55 e a fenda central x=67)
    for x in range(55, 68):
        y_bot = 88 if 57 <= x <= 65 else 87
        for y in range(84, y_bot + 1):
            if y == y_bot:
                px[x, y] = OUTLINE
            elif y == 84 or x <= 56 or x >= 66:
                px[x, y] = tunic_dark
            else:
                px[x, y] = tunic_mid
    # Faixa esquerda da túnica (x=69..80, atrás/ao lado da bainha da adaga)
    for x in range(69, 81):
        if 77 <= x <= 80:
            continue
        y_bot = 88 if 71 <= x <= 76 else 87
        for y in range(84, y_bot + 1):
            if y == y_bot:
                px[x, y] = OUTLINE
            elif y == 84 or x <= 70 or x >= 79:
                px[x, y] = tunic_dark
            else:
                px[x, y] = tunic_mid

    # 3. Coxa direita (dobrada atrás/sob o livro em x=55..62) e capa caindo por trás até y=111
    #    À esquerda de x=60 (entre o livro e a perna dianteira), a capa vermelha desce atrás suavemente
    for y in range(89, 114):
        for x in range(55, 61):
            if y <= 112 and x <= 58:
                # Fundo de capa atrás da dobra esquerda (sombreado natural)
                px[x, y] = CLOAK_DARK if (x <= 56 or y >= 107) else CLOAK_BASE
            elif x == 59 and y <= 111:
                px[x, y] = OUTLINE

    # 4. Perna dianteira (coxa esquerda oliva curvilínea em x=63..81, y=89..106 conectando na bota real em y=106!)
    #    Contornos levemente curvos (largura varia suavemente com y) + sombreamento cel em 3 degraus
    for y in range(89, 107):
        t = (y - 89) / 17.0
        # Coxa afina suavemente em direção ao cano da bota em y=106
        xl = int(round(64 - 2.0 * (t * (1.0 - t) * 4.0) - t * 2.0))
        xr = int(round(80 - t * 1.0))
        for x in range(xl, xr + 1):
            if 77 <= x <= 80 and y <= 93:
                continue  # adaga em frente
            if x == xl or x == xr:
                px[x, y] = OUTLINE
            elif x <= xl + 2 or y >= 104:
                px[x, y] = PANT_DARK
            elif xl + 4 <= x <= xr - 4 and y <= 100:
                px[x, y] = PANT_LITE
            else:
                px[x, y] = PANT_MID

    # Conecta suavemente o topo da bota dianteira (y=105..109, x=61..82) para não deixar degrau
    for y in range(104, 109):
        xl = 61 if y >= 106 else 62
        xr = 81 if y <= 106 else 83
        for x in range(xl, xr + 1):
            if x == xl or x == xr or y == 104:
                px[x, y] = OUTLINE
            elif y == 105:
                px[x, y] = BOOT_LITE if xl + 3 <= x <= xr - 3 else BOOT_MID
            elif x <= xl + 3:
                px[x, y] = BOOT_DARK
            else:
                px[x, y] = BOOT_MID

    # Capa vermelha atrás da panturrilha direita da bota (curta, acima de y=101, atrás do joelho esquerdo)
    for y in range(86, 101):
        xr_c = int(round(88 - (y - 86) * 0.35))
        for x in range(80, xr_c + 1):
            if px[x, y][3] < 80:
                if x == xr_c or y == 100:
                    px[x, y] = OUTLINE
                elif x >= xr_c - 2 or y >= 98:
                    px[x, y] = CLOAK_DARK
                else:
                    px[x, y] = CLOAK_BASE

    # 5. Bracelete curto de couro no punho direito da imagem (mão esquerda do anão, x=84..90)
    leather_dark = (51, 30, 18, 255)
    leather_mid = (82, 49, 30, 255)
    leather_lite = (112, 69, 43, 255)
    brass = (158, 123, 66, 255)
    for idx, (cx, cy_mid) in enumerate([(85, 62), (86, 62), (87, 62), (88, 63), (89, 63)]):
        for dy in range(-4, 4):
            yy = cy_mid + dy
            if not (0 <= yy < h):
                continue
            if px[cx, yy][3] < 150:
                continue
            if idx == 0 or idx == 4 or dy == -4 or dy == 3:
                px[cx, yy] = OUTLINE
            elif dy <= -2:
                px[cx, yy] = leather_lite
            elif dy >= 1:
                px[cx, yy] = leather_dark
            else:
                px[cx, yy] = brass if idx == 2 and dy == 0 else leather_mid


def fix_dwarf_idle() -> None:
    # edwin_dwarf.png (109x128): mantém ponta longa à esquerda (x<45), encurta/ergue lado direito (x>=76)
    # e remove integralmente o saiote frontal comprido mantendo túnica curta + pernas/botas separadas.
    im = load_backup("edwin_dwarf.png")
    trim_cloak_below_curve(
        im, x_min=78, x_max=108,
        y_cut_fn=lambda x: lerp(112, 96, (x - 78) / 28.0),
        protect_legs=True,
    )
    trim_cloak_right_region(im, x_start=92, y_min=95, y_max=127)
    _clean_edwin_dwarf_saiote_and_wrists(im)
    purge_floating_specks(im, 48)
    im.save(SPRITES / "edwin_dwarf.png")


def fix_dwarf_walk_and_attack_down() -> None:
    # 1. dwarf/walk_down.png: preserva pose/botas/braceletes e apenas encurta a aba direita simétrica em F0..F3
    im = load_backup("edwin/dwarf/walk_down.png")
    fw = 180
    specs = {
        0: (118, 180, 134, 168, 132),
        1: (114, 182, 132, 170, 128),
        2: (118, 180, 134, 168, 132),
        3: (114, 182, 132, 170, 128),
    }
    for c, (x0, y0, x1, y1, xr) in specs.items():
        cell = im.crop((c * fw, 0, (c + 1) * fw, im.height))
        trim_cloak_below_curve(
            cell, x_min=x0 - 4, x_max=150,
            y_cut_fn=lambda x, x0=x0, y0=y0, x1=x1, y1=y1: lerp(y0, y1, (x - x0) / max(1, x1 - x0)),
            protect_legs=True,
        )
        trim_cloak_right_region(cell, x_start=xr, y_min=160, y_max=204)
        purge_floating_specks(cell, 55)
        im.paste(cell, (c * fw, 0))
    im.save(DWARF_DIR / "walk_down.png")

    # 2. dwarf/attack_down.png: remove simetria nos 4 frames (F0..F3 sempre mais longo à esquerda)
    im = load_backup("edwin/dwarf/attack_down.png")
    fw = 192
    # F0: corta leve ponta direita excessiva
    c0 = im.crop((0 * fw, 0, 1 * fw, im.height))
    trim_cloak_below_curve(c0, 124, 156, lambda x: lerp(180, 166, (x - 124) / 28.0), protect_legs=True)
    trim_cloak_right_region(c0, 138, 162, 204)
    purge_floating_specks(c0, 55)
    im.paste(c0, (0 * fw, 0))

    # F1: capa reta vertical direita (x>=122) sobe até altura do joelho
    c1 = im.crop((1 * fw, 0, 2 * fw, im.height))
    trim_cloak_below_curve(c1, 118, 152, lambda x: lerp(172, 158, (x - 118) / 28.0), protect_legs=True)
    trim_cloak_right_region(c1, 134, 156, 204)
    purge_floating_specks(c1, 55)
    im.paste(c1, (1 * fw, 0))

    # F2: encurta asa direita simétrica para ficar menor que a esquerda
    c2 = im.crop((2 * fw, 0, 3 * fw, im.height))
    trim_cloak_below_curve(c2, 120, 156, lambda x: lerp(164, 150, (x - 120) / 30.0), protect_legs=True)
    trim_cloak_right_region(c2, 136, 146, 200)
    purge_floating_specks(c2, 55)
    im.paste(c2, (2 * fw, 0))

    # F3: encurta e recolhe a asa superior direita para quebrar simetria de "morcego"
    c3 = im.crop((3 * fw, 0, 4 * fw, im.height))
    trim_cloak_right_region(c3, 140, 82, 190)
    trim_cloak_below_curve(c3, 120, 146, lambda x: lerp(112, 102, (x - 120) / 22.0), protect_legs=True)
    purge_floating_specks(c3, 55)
    im.paste(c3, (3 * fw, 0))

    im.save(DWARF_DIR / "attack_down.png")


def fix_dwarf_side() -> None:
    # 1. dwarf/walk_side.png: ponta longa atrás (x=42..54, y=202), corte diagonal subindo para y=172 antes das botas
    im = load_backup("edwin/dwarf/walk_side.png")
    fw = 180
    for c in range(4):
        cell = im.crop((c * fw, 0, (c + 1) * fw, im.height))
        x_tip = 50 if c in (0, 2) else 54
        trim_cloak_below_curve(
            cell, x_min=x_tip, x_max=96,
            y_cut_fn=lambda x, xt=x_tip: lerp(203, 178, (x - xt) / 32.0),
            protect_legs=True,
        )
        draw_dwarf_side_rear_leg(cell, leg_cx=78 if c in (0, 2) else 84, foot_y=202, leg_top_y=168)
        purge_floating_specks(cell, 55)
        im.paste(cell, (c * fw, 0))
    im.save(DWARF_DIR / "walk_side.png")

    # 2. dwarf/attack_side.png: F0/F1 corte diagonal atrás das botas; F2/F3 barra inferior em ponta assimétrica
    im = load_backup("edwin/dwarf/attack_side.png")
    fw = 192
    for c in (0, 1):
        cell = im.crop((c * fw, 0, (c + 1) * fw, im.height))
        xt = 54 if c == 0 else 64
        trim_cloak_below_curve(
            cell, x_min=xt, x_max=104,
            y_cut_fn=lambda x, xt=xt: lerp(203, 178, (x - xt) / 30.0),
            protect_legs=True,
        )
        draw_dwarf_side_rear_leg(cell, leg_cx=86 if c == 0 else 92, foot_y=202, leg_top_y=168)
        purge_floating_specks(cell, 55)
        im.paste(cell, (c * fw, 0))

    for c, (x0, y0, x1, y1, leg_x) in [
        (2, (34, 177, 88, 152, 86)),
        (3, (22, 176, 86, 150, 82)),
    ]:
        cell = im.crop((c * fw, 0, (c + 1) * fw, im.height))
        trim_cloak_below_curve(
            cell, x_min=x0, x_max=98,
            y_cut_fn=lambda x, x0=x0, y0=y0, x1=x1, y1=y1: lerp(y0, y1, (x - x0) / max(1, x1 - x0)),
            protect_legs=True,
        )
        draw_dwarf_side_rear_leg(cell, leg_cx=leg_x, foot_y=202, leg_top_y=164)
        purge_floating_specks(cell, 55)
        im.paste(cell, (c * fw, 0))
    im.save(DWARF_DIR / "attack_side.png")


def fix_dwarf_up() -> None:
    # 1. dwarf/walk_up.png: corte diagonal canônico (mais curto à esquerda, bota esquerda visível,
    #    ponta longa arrastando no chão à direita)
    im = load_backup("edwin/dwarf/walk_up.png")
    fw = 180
    # [stride_dy]: leve alternância de passo na perna esquerda
    strides = [0, -2, 1, -1]
    for c in range(4):
        cell = im.crop((c * fw, 0, (c + 1) * fw, im.height))
        px = cell.load()
        xs160 = [x for x in range(fw) if px[x, 160][3] > 120]
        xl, xr = min(xs160), max(xs160)
        # Curva diagonal da barra: esquerda ~165, direita arrasta até 203
        x_peak = int(xl + (xr - xl) * 0.78)
        trim_cloak_below_curve(
            cell, x_min=xl - 6, x_max=x_peak + 8,
            y_cut_fn=lambda x, xl=xl, xp=x_peak: lerp(164, 203, (x - xl) / max(1, xp - xl)),
            protect_legs=False,
        )
        # Limpa qualquer resto de sola/capa abaixo de y=170 na metade esquerda antes de desenhar a perna
        for x in range(max(0, xl - 10), int(xl + (xr - xl) * 0.56)):
            yc = int(round(lerp(164, 203, (x - xl) / max(1, x_peak - xl))))
            for y in range(yc + 1, im.height):
                if px[x, y][3] > 0:
                    px[x, y] = (0, 0, 0, 0)
        # Re-contorna onde limpou manualmente
        for x in range(max(1, xl - 6), int(xl + (xr - xl) * 0.56)):
            yc = int(round(lerp(164, 203, (x - xl) / max(1, x_peak - xl))))
            for y in range(max(1, yc - 2), yc + 2):
                if is_cloak_red(*px[x, y]) and px[x, y + 1][3] < 80:
                    px[x, y] = OUTLINE
                    if is_cloak_red(*px[x, y - 1]):
                        px[x, y - 1] = CLOAK_DARK

        foot_x = int(xl + (xr - xl) * 0.25)
        draw_dwarf_back_left_leg(cell, foot_x=foot_x, foot_y=203, leg_top_y=165, stride_dy=strides[c])
        paint_cloak_right_tip_tail(cell, tip_x=xr + 2, top_y=186, bot_y=203)
        purge_floating_specks(cell, 55)
        im.paste(cell, (c * fw, 0))
    im.save(DWARF_DIR / "walk_up.png")

    # 2. dwarf/attack_up.png: limpa manchas marrons em F2/F3 + aplica corte diagonal assimétrico + bota esquerda
    im = load_backup("edwin/dwarf/attack_up.png")
    fw = 192
    for c in range(4):
        cell = im.crop((c * fw, 0, (c + 1) * fw, im.height))
        clean_back_cloak_noise(cell, 45, 165, 110, 204)
        px = cell.load()
        xs155 = [x for x in range(fw) if px[x, 155][3] > 120]
        xl, xr = min(xs155), max(xs155)
        if c in (0, 1):
            x_peak = int(xl + (xr - xl) * 0.80)
            y_start = 164
            y_end = 203
            foot_x = int(xl + (xr - xl) * 0.26)
        else:
            # F2/F3 esvoaçando para a direita com barra bem inclinada
            x_peak = int(xl + (xr - xl) * 0.84)
            y_start = 158
            y_end = 198 if c == 2 else 196
            foot_x = int(xl + (xr - xl) * 0.24)

        trim_cloak_below_curve(
            cell, x_min=xl - 8, x_max=x_peak + 8,
            y_cut_fn=lambda x, xl=xl, xp=x_peak, ys=y_start, ye=y_end: lerp(ys, ye, (x - xl) / max(1, xp - xl)),
            protect_legs=False,
        )
        # Remove quaisquer sobras de capa/sola desconectada na metade esquerda abaixo do corte diagonal
        for x in range(max(0, xl - 12), int(xl + (xr - xl) * 0.54)):
            yc = int(round(lerp(y_start, y_end, (x - xl) / max(1, x_peak - xl))))
            for y in range(yc + 1, im.height):
                if px[x, y][3] > 0:
                    px[x, y] = (0, 0, 0, 0)
        for x in range(max(1, xl - 8), int(xl + (xr - xl) * 0.56)):
            yc = int(round(lerp(y_start, y_end, (x - xl) / max(1, x_peak - xl))))
            for y in range(max(1, yc - 2), yc + 2):
                if is_cloak_red(*px[x, y]) and px[x, y + 1][3] < 80:
                    px[x, y] = OUTLINE
                    if is_cloak_red(*px[x, y - 1]):
                        px[x, y - 1] = CLOAK_DARK

        draw_dwarf_back_left_leg(cell, foot_x=foot_x, foot_y=203, leg_top_y=y_start, stride_dy=0)
        if c in (0, 1):
            paint_cloak_right_tip_tail(cell, tip_x=xr, top_y=184, bot_y=203)
        else:
            # Em F3 limpa eventual dente irregular no rodapé direito da capa esvoaçante
            for x in range(114, 144):
                for y in range(182, 198):
                    if c == 3 and px[x, y][3] < 80 and px[x, y - 3][3] > 180 and px[x + 3, y][3] > 180:
                        px[x, y] = CLOAK_BASE
            if c == 3:
                trim_cloak_below_curve(cell, 110, 156, lambda x: lerp(180, 194, (x - 110) / 36.0), protect_legs=False)
        purge_floating_specks(cell, 55)
        im.paste(cell, (c * fw, 0))
    im.save(DWARF_DIR / "attack_up.png")


def build_audit() -> Path:
    targets = [
        ("edwin_dwarf", SPRITES / "edwin_dwarf.png", 1, 0),
        ("h_walk_side", EDWIN_DIR / "walk_side.png", 4, 90),
        ("h_atk_side", EDWIN_DIR / "attack_side.png", 4, 90),
        ("h_atk_down", EDWIN_DIR / "attack_down.png", 4, 90),
        ("d_walk_down", DWARF_DIR / "walk_down.png", 4, 120),
        ("d_walk_side", DWARF_DIR / "walk_side.png", 4, 120),
        ("d_walk_up", DWARF_DIR / "walk_up.png", 4, 120),
        ("d_atk_down", DWARF_DIR / "attack_down.png", 4, 120),
        ("d_atk_side", DWARF_DIR / "attack_side.png", 4, 120),
        ("d_atk_up", DWARF_DIR / "attack_up.png", 4, 120),
    ]
    S = 2
    W = 768 * S + 140
    H = sum((Image.open(p).height - y0) * S + 20 for _, p, _, y0 in targets)
    canvas = Image.new("RGBA", (W, H), (22, 26, 32, 255))
    y = 6
    from PIL import ImageDraw
    dr = ImageDraw.Draw(canvas)
    for name, p, cols, y0 in targets:
        im = Image.open(p).convert("RGBA")
        crop = im.crop((0, y0, im.width, im.height))
        up = crop.resize((crop.width * S, crop.height * S), Image.NEAREST)
        dr.text((6, y + 6), name, fill=(240, 225, 190, 255))
        canvas.alpha_composite(up, (124, y))
        y += up.height + 20
    out = SCRATCH / "cape_fixed_audit.png"
    canvas.save(out)
    return out


def main() -> None:
    ensure_backups()
    fix_human_sheets()
    fix_dwarf_idle()
    fix_dwarf_walk_and_attack_down()
    fix_dwarf_side()
    fix_dwarf_up()
    out = build_audit()
    print("OK:", out)


if __name__ == "__main__":
    main()
