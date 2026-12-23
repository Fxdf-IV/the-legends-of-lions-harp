#!/usr/bin/env python3
"""
Gera os assets de UI dark-fantasy HD-2D (Nogueira / Latão Envelhecido / Pergaminho Escuro)
em lion-harp-game/assets/ui/:
  - Molduras 9-slice 64x64 (painéis, cartas, slots de habilidade) e 56x56 (botões)
    com veio orgânico de nogueira, bisel duplo de latão/bronze e rebites dourados nos cantos
  - 18 ícones pixel-art nítidos 32x32 RGBA para HUD, cartas e menus
  - Folha de auditoria visual (preview) com painéis, botões, slots e grade 4x dos 18 ícones

SEGURANÇA: Nunca toca em edwin_portrait*.png, azlan_portrait*.png nem em
icon_{blink,mana_flow,shockwave,wild_surge}.png.
"""

from __future__ import annotations

import argparse
import math
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
UI_DIR = ROOT / "lion-harp-game" / "assets" / "ui"
ICONS_DIR = UI_DIR / "icons"
DEFAULT_PREVIEW_PATH = Path(
    r"C:\Users\Vi\.t3\userdata\providers\antigravity\ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32\antigravity-acp\brain\3f503fb0-a20a-4181-b448-7de50e3d6d1c\scratch\ui_assets_preview.png"
)

PROTECTED_FILES = {
    "edwin_portrait.png",
    "edwin_portrait_dwarf.png",
    "azlan_portrait.png",
    "azlan_portrait_raged.png",
    "icon_blink.png",
    "icon_mana_flow.png",
    "icon_shockwave.png",
    "icon_wild_surge.png",
}

RGBA = tuple[int, int, int, int]
RGB = tuple[int, int, int]


def safe_save(im: Image.Image, dst: Path) -> None:
    if dst.name in PROTECTED_FILES:
        raise RuntimeError(f"Recusando sobrescrever asset protegido: {dst}")
    dst.parent.mkdir(parents=True, exist_ok=True)
    im.save(dst)


def clamp_byte(v: float) -> int:
    return max(0, min(255, int(round(v))))


def lerp_rgb(a: RGB, b: RGB, t: float) -> RGB:
    t = max(0.0, min(1.0, t))
    return (
        clamp_byte(a[0] * (1.0 - t) + b[0] * t),
        clamp_byte(a[1] * (1.0 - t) + b[1] * t),
        clamp_byte(a[2] * (1.0 - t) + b[2] * t),
    )


def add_rgb(c: RGB, delta: float, alpha: int = 255) -> RGBA:
    return (clamp_byte(c[0] + delta), clamp_byte(c[1] + delta), clamp_byte(c[2] + delta), alpha)


def wood_grain_delta(x: int, y: int, w: int, h: int, seed: int, strength: float = 1.0) -> float:
    """Veio orgânico de nogueira suave, discreto no centro para esticar bem em 9-slice."""
    nx = x / max(1.0, float(w - 1))
    ny = y / max(1.0, float(h - 1))
    # Ondulação longitudinal suave (horizontal)
    warp = math.sin(nx * math.tau + seed * 0.7) * 0.9 + math.sin(nx * math.tau * 2.0 + seed * 1.3) * 0.35
    rings = math.sin((y * 0.72 + warp) + math.sin(ny * math.pi) * 0.8)
    fine = math.sin(y * 1.95 + nx * 3.1 + seed) * 0.45
    # Poros finos determinísticos em traços horizontais
    hval = ((x * 37 + y * 91 + seed * 17) ^ ((x >> 1) * 19 + y * 13)) & 0xFF
    pore = -4.2 if (hval < 14 and ((x + seed) % 3 != 0)) else (1.8 if hval > 246 else 0.0)
    # Leve suavização no miolo para evitar repetição brusca ao esticar
    return (rings * 3.6 + fine * 1.6 + pore) * strength


def brass_variation(x: int, y: int, seed: int) -> float:
    hval = ((x * 53 + y * 97 + seed * 29) ^ (x * y + seed * 7)) & 0xFF
    return ((hval / 255.0) - 0.5) * 11.0


def make_nine_slice(
    w: int,
    h: int,
    bg_top: RGBA,
    bg_bot: RGBA,
    outer: RGBA,
    frame_main: RGB,
    frame_hi: RGB,
    frame_lo: RGB,
    rivet_hi: RGB,
    rivet_mid: RGB,
    rivet_lo: RGB,
    seed: int = 1,
    bevel: int = 3,
    double_trim: bool = True,
    inverted: bool = False,
    wood_strength: float = 1.0,
    inner_glow: float = 0.0,
    parchment_tint: bool = False,
) -> Image.Image:
    """
    Constrói moldura 9-slice com todas as quinas/rebites contidos em 0..9px da borda,
    garantindo zero distorção tanto em texture_margin=10 quanto em 12 ou 14.
    """
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()

    hi_use = frame_lo if inverted else frame_hi
    lo_use = frame_hi if inverted else frame_lo
    bg_a = bg_top[3]
    top_rgb: RGB = (bg_top[0], bg_top[1], bg_top[2])
    bot_rgb: RGB = (bg_bot[0], bg_bot[1], bg_bot[2])
    groove_rgb: RGB = (
        clamp_byte(frame_lo[0] * 0.34),
        clamp_byte(frame_lo[1] * 0.30),
        clamp_byte(frame_lo[2] * 0.28),
    )

    for y in range(h):
        ty = y / max(1.0, float(h - 1))
        base_bg = lerp_rgb(top_rgb, bot_rgb, ty)
        for x in range(w):
            dx_l = x
            dx_r = w - 1 - x
            dy_t = y
            dy_b = h - 1 - y
            edge = min(dx_l, dx_r, dy_t, dy_b)
            d_corner = min(dx_l + dy_t, dx_r + dy_t, dx_l + dy_b, dx_r + dy_b)

            if d_corner < bevel:
                continue

            # Contorno externo de tinta escura (1px)
            if d_corner == bevel or edge == 0:
                px[x, y] = outer
                continue

            # Anel principal de latão/bronze biselado (edge 1..3)
            if edge <= 3 or d_corner <= bevel + 2:
                bv = brass_variation(x, y, seed)
                is_tl = (dy_t <= 3 and dx_r > 3) or (dx_l <= 3 and dy_b > 3)
                is_br = (dy_b <= 3 and dx_l > 3) or (dx_r <= 3 and dy_t > 3)
                # Diagonal superior-esquerda / inferior-direita com luz coerente
                if edge == 1 or d_corner == bevel + 1:
                    if dy_t <= 2 or dx_l <= 2:
                        c = hi_use
                    elif dy_b <= 2 or dx_r <= 2:
                        c = lo_use
                    else:
                        c = frame_main
                    px[x, y] = add_rgb(c, bv * 0.65)
                elif edge == 2:
                    if is_tl and not is_br:
                        c = lerp_rgb(frame_main, hi_use, 0.38)
                    elif is_br and not is_tl:
                        c = lerp_rgb(frame_main, lo_use, 0.42)
                    else:
                        c = frame_main
                    px[x, y] = add_rgb(c, bv)
                else:
                    # Borda interna do aro metálico
                    if dy_t == 3 or dx_l == 3:
                        c = lerp_rgb(frame_main, lo_use, 0.50)
                    else:
                        c = lerp_rgb(frame_main, hi_use, 0.28)
                    px[x, y] = add_rgb(c, bv * 0.55)
                continue

            # Canaleta escura entre os dois filetes
            if edge == 4:
                px[x, y] = (groove_rgb[0], groove_rgb[1], groove_rgb[2], 255)
                continue

            # Segundo filete fino de latão/bronze envelhecido
            if edge == 5:
                if double_trim:
                    is_top_left = (dy_t == 5 and dx_r > 5) or (dx_l == 5 and dy_b > 5)
                    c = lerp_rgb(frame_main, hi_use, 0.45) if is_top_left else lerp_rgb(frame_main, lo_use, 0.45)
                    px[x, y] = add_rgb(c, brass_variation(x, y, seed + 3) * 0.45)
                else:
                    c = lerp_rgb(top_rgb, lo_use, 0.30) if (dy_t == 5 or dx_l == 5) else lerp_rgb(bot_rgb, hi_use, 0.14)
                    px[x, y] = (c[0], c[1], c[2], bg_a)
                continue

            # Sombra interna profunda / degrau de madeira entalhada
            if edge == 6:
                shad = -11.0 if (dy_t == 6 or dx_l == 6) else -6.0
                if inverted:
                    shad = 4.0 if (dy_b == 6 or dx_r == 6) else -10.0
                px[x, y] = add_rgb(base_bg, shad + wood_grain_delta(x, y, w, h, seed, wood_strength * 0.4), bg_a)
                continue

            # Interior: madeira de nogueira com leve textura orgânica ou pergaminho escuro
            grain = wood_grain_delta(x, y, w, h, seed, wood_strength)
            if parchment_tint:
                # Leve fibra cruzada de papel pergaminho escuro
                fiber = (((x * 17 ^ y * 31) % 5) - 2) * 0.8
                grain = grain * 0.45 + fiber
            rim_ao = -5.5 if edge == 7 else (-2.5 if edge == 8 else 0.0)
            # Reflexo quente sutil no topo (luz de vela)
            candle = (inner_glow * (1.0 - ty) * 0.55) if (not inverted and ty < 0.35) else 0.0
            warm_top = 4.0 if (edge == 7 and dy_t == 7 and not inverted and inner_glow > 0.0) else 0.0
            # Vinheta sutil em direção às bordas inferiores
            cur_a = clamp_byte(bg_a * (0.985 + 0.015 * ty))
            px[x, y] = (
                clamp_byte(base_bg[0] + grain + rim_ao + candle + warm_top),
                clamp_byte(base_bg[1] + grain * 0.82 + rim_ao + candle * 0.72 + warm_top * 0.65),
                clamp_byte(base_bg[2] + grain * 0.62 + rim_ao + candle * 0.30 + warm_top * 0.25),
                cur_a,
            )

    # Cantoneiras ornamentais de bronze em "L" + rebites dourados (tudo contido em 0..9px!)
    corners = [
        (0, 0, 1, 1),
        (w - 1, 0, -1, 1),
        (0, h - 1, 1, -1),
        (w - 1, h - 1, -1, -1),
    ]
    for cx0, cy0, sx, sy in corners:
        # Pequeno reforço angular de latão estendendo até 9px ao longo da borda
        for d in range(2, 9):
            bx = cx0 + sx * d
            by = cy0 + sy * 1
            if 1 <= bx < w - 1 and 1 <= by < h - 1:
                px[bx, by] = add_rgb(hi_use if (sy > 0 and d <= 6) else frame_main, 8.0 if double_trim else 2.0)
            bx2 = cx0 + sx * 1
            by2 = cy0 + sy * d
            if 1 <= bx2 < w - 1 and 1 <= by2 < h - 1:
                px[bx2, by2] = add_rgb(hi_use if (sx > 0 and d <= 6) else frame_main, 6.0 if double_trim else 1.0)
        # Rebite dourado 3x3 em (5..7, 5..7) espelhado — completamente dentro da margem 10px!
        rx0 = cx0 + sx * 5
        ry0 = cy0 + sy * 5
        for oy in (0, 1, 2):
            for ox in (0, 1, 2):
                px_x = rx0 + sx * ox
                px_y = ry0 + sy * oy
                # Sombra sutil sob o rebite
                if (ox == 2 and oy == 2):
                    px[px_x, px_y] = (groove_rgb[0], groove_rgb[1], groove_rgb[2], 255)
                elif ox == 0 and oy == 0:
                    px[px_x, px_y] = (rivet_hi[0], rivet_hi[1], rivet_hi[2], 255)
                elif (ox == 1 and oy == 0) or (ox == 0 and oy == 1):
                    px[px_x, px_y] = (rivet_mid[0], rivet_mid[1], rivet_mid[2], 255)
                elif ox == 1 and oy == 1:
                    px[px_x, px_y] = (rivet_hi[0], rivet_hi[1], rivet_hi[2], 255) if double_trim else (rivet_mid[0], rivet_mid[1], rivet_mid[2], 255)
                else:
                    px[px_x, px_y] = (rivet_lo[0], rivet_lo[1], rivet_lo[2], 255)

        # Cantinho de reforço em diagonal interna (4,4)
        ax = cx0 + sx * 4
        ay = cy0 + sy * 4
        px[ax, ay] = (rivet_lo[0], rivet_lo[1], rivet_lo[2], 255)
        if double_trim:
            px[cx0 + sx * 3, cy0 + sy * 4] = (frame_main[0], frame_main[1], frame_main[2], 255)
            px[cx0 + sx * 4, cy0 + sy * 3] = (frame_main[0], frame_main[1], frame_main[2], 255)

    return im


def build_frames() -> None:
    UI_DIR.mkdir(parents=True, exist_ok=True)
    ink: RGBA = (12, 8, 6, 255)

    # Paleta unificada: Nogueira escura (#231710 -> #140D09) + Latão envelhecido (#9E7640 / #E8C47E / #4E3518)
    walnut_hi: RGBA = (36, 23, 16, 248)   # ~#241710
    walnut_lo: RGBA = (20, 13, 9, 252)    # ~#140D09

    brass_main: RGB = (158, 118, 64)      # #9E7640
    brass_hi: RGB = (232, 196, 126)       # #E8C47E
    brass_lo: RGB = (78, 53, 24)          # #4E3518

    gold_main: RGB = (202, 152, 68)
    gold_hi: RGB = (250, 218, 138)
    gold_lo: RGB = (104, 70, 28)

    rivet_hi: RGB = (255, 240, 184)
    rivet_mid: RGB = (224, 178, 92)
    rivet_lo: RGB = (88, 58, 24)

    specs = {
        "panel_frame": dict(
            w=64, h=64, bg_top=walnut_hi, bg_bot=walnut_lo, outer=ink,
            frame_main=brass_main, frame_hi=brass_hi, frame_lo=brass_lo,
            rivet_hi=rivet_hi, rivet_mid=rivet_mid, rivet_lo=rivet_lo,
            seed=11, bevel=3, double_trim=True, wood_strength=1.05, inner_glow=7.0,
        ),
        "panel_gold": dict(
            w=64, h=64, bg_top=(46, 30, 18, 250), bg_bot=(24, 15, 9, 254), outer=ink,
            frame_main=gold_main, frame_hi=gold_hi, frame_lo=gold_lo,
            rivet_hi=(255, 246, 204), rivet_mid=(242, 198, 108), rivet_lo=(116, 78, 28),
            seed=23, bevel=3, double_trim=True, wood_strength=0.95, inner_glow=12.0,
        ),
        "panel_raged": dict(
            w=64, h=64, bg_top=(52, 18, 14, 250), bg_bot=(24, 9, 8, 254), outer=ink,
            frame_main=(188, 76, 40), frame_hi=(246, 152, 86), frame_lo=(88, 28, 16),
            rivet_hi=(255, 224, 142), rivet_mid=(232, 128, 62), rivet_lo=(98, 30, 16),
            seed=37, bevel=3, double_trim=True, wood_strength=1.0, inner_glow=14.0,
        ),
        "card_frame": dict(
            w=64, h=64, bg_top=(44, 30, 20, 250), bg_bot=(26, 17, 12, 254), outer=ink,
            frame_main=(166, 124, 68), frame_hi=(236, 200, 130), frame_lo=(82, 56, 26),
            rivet_hi=rivet_hi, rivet_mid=rivet_mid, rivet_lo=rivet_lo,
            seed=41, bevel=3, double_trim=True, wood_strength=0.9, inner_glow=9.0, parchment_tint=True,
        ),
        "card_hover": dict(
            w=64, h=64, bg_top=(60, 41, 25, 254), bg_bot=(34, 22, 14, 255), outer=ink,
            frame_main=(218, 170, 80), frame_hi=(255, 228, 156), frame_lo=(114, 78, 30),
            rivet_hi=(255, 248, 212), rivet_mid=(248, 206, 114), rivet_lo=(122, 84, 32),
            seed=43, bevel=3, double_trim=True, wood_strength=0.9, inner_glow=16.0, parchment_tint=True,
        ),
        "btn_normal": dict(
            w=56, h=56, bg_top=(52, 34, 22, 250), bg_bot=(30, 19, 13, 254), outer=ink,
            frame_main=(160, 118, 62), frame_hi=(226, 188, 116), frame_lo=(74, 50, 22),
            rivet_hi=(250, 228, 168), rivet_mid=(208, 162, 82), rivet_lo=(78, 52, 22),
            seed=53, bevel=3, double_trim=False, wood_strength=0.9, inner_glow=8.0,
        ),
        "btn_hover": dict(
            w=56, h=56, bg_top=(74, 48, 29, 254), bg_bot=(42, 27, 17, 255), outer=ink,
            frame_main=(212, 164, 78), frame_hi=(252, 224, 146), frame_lo=(108, 72, 28),
            rivet_hi=(255, 246, 206), rivet_mid=(240, 194, 102), rivet_lo=(110, 74, 28),
            seed=59, bevel=3, double_trim=False, wood_strength=0.9, inner_glow=14.0,
        ),
        "btn_pressed": dict(
            w=56, h=56, bg_top=(26, 17, 11, 255), bg_bot=(38, 25, 16, 255), outer=ink,
            frame_main=(166, 126, 58), frame_hi=(214, 172, 92), frame_lo=(68, 46, 20),
            rivet_hi=(232, 192, 110), rivet_mid=(176, 134, 62), rivet_lo=(64, 42, 18),
            seed=61, bevel=3, double_trim=False, inverted=True, wood_strength=0.8, inner_glow=0.0,
        ),
        "btn_primary": dict(
            w=56, h=56, bg_top=(112, 64, 26, 254), bg_bot=(62, 34, 14, 255), outer=ink,
            frame_main=(216, 168, 78), frame_hi=(252, 224, 148), frame_lo=(114, 74, 26),
            rivet_hi=(255, 248, 210), rivet_mid=(246, 200, 108), rivet_lo=(118, 76, 26),
            seed=67, bevel=3, double_trim=True, wood_strength=0.85, inner_glow=14.0,
        ),
        "btn_primary_hover": dict(
            w=56, h=56, bg_top=(144, 86, 34, 255), bg_bot=(84, 46, 18, 255), outer=ink,
            frame_main=(242, 196, 104), frame_hi=(255, 242, 186), frame_lo=(140, 96, 36),
            rivet_hi=(255, 252, 226), rivet_mid=(255, 218, 128), rivet_lo=(142, 96, 36),
            seed=71, bevel=3, double_trim=True, wood_strength=0.85, inner_glow=18.0,
        ),
        "skill_slot": dict(
            w=64, h=64, bg_top=(28, 19, 13, 248), bg_bot=(15, 10, 7, 252), outer=ink,
            frame_main=(138, 102, 56), frame_hi=(196, 160, 98), frame_lo=(62, 42, 20),
            rivet_hi=(226, 192, 124), rivet_mid=(176, 136, 72), rivet_lo=(64, 44, 20),
            seed=79, bevel=3, double_trim=False, inverted=True, wood_strength=0.65, inner_glow=0.0,
        ),
        "skill_slot_ready": dict(
            w=64, h=64, bg_top=(46, 31, 19, 252), bg_bot=(24, 15, 10, 254), outer=ink,
            frame_main=(214, 166, 78), frame_hi=(254, 226, 152), frame_lo=(108, 74, 28),
            rivet_hi=(255, 248, 212), rivet_mid=(246, 202, 108), rivet_lo=(116, 78, 28),
            seed=83, bevel=3, double_trim=True, wood_strength=0.7, inner_glow=12.0,
        ),
    }

    for name, kw in specs.items():
        im = make_nine_slice(**kw)
        safe_save(im, UI_DIR / f"{name}.png")
    print(f"OK 9-slice frames: {len(specs)}")


# ---------------------------------------------------------------------------
# Ícones pixel-art 32x32 nítidos (supersampling 4x -> downsample -> contorno 1px)
# ---------------------------------------------------------------------------
SS = 4  # 128x128 -> 32x32
ICON_SZ = 32
CANVAS = ICON_SZ * SS


def new_ss() -> tuple[Image.Image, ImageDraw.ImageDraw]:
    im = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def spt(x: float, y: float) -> tuple[float, float]:
    return (x * SS, y * SS)


def spoly(pts: list[tuple[float, float]]) -> list[tuple[float, float]]:
    return [(x * SS, y * SS) for x, y in pts]


def sbox(x0: float, y0: float, x1: float, y1: float) -> tuple[float, float, float, float]:
    return (x0 * SS, y0 * SS, x1 * SS, y1 * SS)


def finalize_icon(im_ss: Image.Image, outline: RGBA = (18, 11, 8, 255), alpha_cutoff: int = 112, posterize_step: int = 1) -> Image.Image:
    """Downsample BOX para 32x32, aplica alfa binário nítido e contorno escuro 1px (4-vizinhos)."""
    small = im_ss.resize((ICON_SZ, ICON_SZ), Image.Resampling.BOX)
    spx = small.load()
    # Limpa semi-transparência e mantem pixel art crocante
    filled = [[False] * ICON_SZ for _ in range(ICON_SZ)]
    for y in range(ICON_SZ):
        for x in range(ICON_SZ):
            r, g, b, a = spx[x, y]
            if a >= alpha_cutoff:
                if posterize_step > 1:
                    r = min(255, ((r + posterize_step // 2) // posterize_step) * posterize_step)
                    g = min(255, ((g + posterize_step // 2) // posterize_step) * posterize_step)
                    b = min(255, ((b + posterize_step // 2) // posterize_step) * posterize_step)
                spx[x, y] = (r, g, b, 255)
                filled[y][x] = True
            else:
                spx[x, y] = (0, 0, 0, 0)

    # Contorno escuro limpo (1px) sem cortar as bordas úteis
    out = small.copy()
    opx = out.load()
    for y in range(ICON_SZ):
        for x in range(ICON_SZ):
            if filled[y][x]:
                continue
            has_n = (
                (x > 0 and filled[y][x - 1])
                or (x < ICON_SZ - 1 and filled[y][x + 1])
                or (y > 0 and filled[y - 1][x])
                or (y < ICON_SZ - 1 and filled[y + 1][x])
            )
            if has_n:
                opx[x, y] = outline
    return out


def draw_icon_gold() -> Image.Image:
    im, d = new_ss()
    # Borda traseira 3D da moeda
    d.ellipse(sbox(4.5, 5.5, 27.5, 28.5), fill=(122, 74, 22, 255))
    # Face principal dourada
    d.ellipse(sbox(4.5, 4.0, 27.5, 26.8), fill=(214, 158, 48, 255))
    # Arco de luz superior-esquerdo
    d.pieslice(sbox(4.8, 4.2, 27.2, 26.5), start=195, end=330, fill=(246, 206, 98, 255))
    # Disco rebaixado interno
    d.ellipse(sbox(7.5, 7.0, 24.5, 23.6), fill=(176, 120, 34, 255))
    d.ellipse(sbox(8.3, 7.8, 23.7, 22.8), fill=(230, 178, 62, 255))
    # Emblema de losango/estrela da Coroa do Leão
    d.polygon(spoly([(16, 9.2), (18.2, 13.4), (21.5, 15.2), (18.2, 17.0), (16, 21.2), (13.8, 17.0), (10.5, 15.2), (13.8, 13.4)]), fill=(255, 232, 140, 255))
    d.polygon(spoly([(16, 11.2), (17.5, 15.2), (16, 19.2), (14.5, 15.2)]), fill=(255, 248, 210, 255))
    # Brilho especular
    d.ellipse(sbox(8.5, 6.2, 11.2, 8.6), fill=(255, 250, 220, 255))
    return finalize_icon(im, (30, 18, 8, 255))


def draw_icon_skull() -> Image.Image:
    im, d = new_ss()
    # Crânio superior (marfim envelhecido com sombra lateral direita)
    d.ellipse(sbox(6.0, 3.5, 26.0, 21.8), fill=(198, 184, 158, 255))
    # Luz quente topo-esquerda
    d.ellipse(sbox(7.2, 4.4, 22.5, 16.5), fill=(238, 228, 204, 255))
    # Sombra na parte inferior/direita
    d.pieslice(sbox(6.0, 3.5, 26.0, 21.8), start=15, end=120, fill=(146, 132, 112, 255))
    # Maçãs do rosto e mandíbula
    d.polygon(spoly([(8.2, 17.0), (23.8, 17.0), (22.6, 23.0), (9.4, 23.0)]), fill=(186, 170, 144, 255))
    d.rectangle(sbox(10.5, 20.5, 21.5, 27.6), fill=(196, 182, 156, 255))
    # Dentes (divisões escuras)
    for tx in (13.0, 16.0, 19.0):
        d.line([spt(tx, 23.0), spt(tx, 27.6)], fill=(48, 32, 28, 255), width=SS)
    # Órbitas oculares profundas com brilho brasa
    d.ellipse(sbox(8.8, 11.4, 14.6, 17.4), fill=(32, 20, 22, 255))
    d.ellipse(sbox(17.4, 11.4, 23.2, 17.4), fill=(32, 20, 22, 255))
    d.ellipse(sbox(10.8, 13.4, 13.0, 15.6), fill=(232, 86, 62, 255))
    d.ellipse(sbox(19.0, 13.4, 21.2, 15.6), fill=(232, 86, 62, 255))
    # Cavidade nasal triangular invertida
    d.polygon(spoly([(16.0, 16.2), (14.2, 20.2), (17.8, 20.2)]), fill=(42, 26, 24, 255))
    # Sutil rachadura no topo direito
    d.line([spt(20.5, 5.5), spt(19.2, 8.6), spt(20.8, 10.2)], fill=(116, 100, 82, 255), width=max(1, SS // 2 + 1))
    # Brilho testa
    d.ellipse(sbox(10.5, 6.2, 14.2, 8.6), fill=(252, 246, 230, 255))
    return finalize_icon(im, (20, 13, 12, 255))


def draw_icon_star() -> Image.Image:
    im, d = new_ss()
    cx, cy = 16.0, 16.6
    outer_r, inner_r = 12.6, 5.4
    pts = []
    for i in range(10):
        ang = -math.pi / 2 + i * (math.pi / 5)
        r = outer_r if i % 2 == 0 else inner_r
        pts.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r))
    # Facetas sombreadas (bronze -> ouro -> champanhe)
    d.polygon(spoly(pts), fill=(214, 158, 52, 255))
    for i in range(0, 10, 2):
        p_out = pts[i]
        p_prev = pts[(i - 1) % 10]
        p_next = pts[(i + 1) % 10]
        light_col = (252, 224, 124, 255) if i in (0, 8) else (238, 192, 78, 255)
        dark_col = (158, 104, 28, 255) if i in (4, 6) else (188, 132, 38, 255)
        d.polygon(spoly([(cx, cy), p_prev, p_out]), fill=light_col)
        d.polygon(spoly([(cx, cy), p_out, p_next]), fill=dark_col)
    # Brilho central
    d.ellipse(sbox(13.6, 13.8, 18.4, 18.6), fill=(255, 248, 206, 255))
    return finalize_icon(im, (30, 18, 8, 255))


def draw_icon_trophy() -> Image.Image:
    im, d = new_ss()
    # Alças laterais
    d.arc(sbox(3.2, 6.8, 12.2, 17.8), start=95, end=270, fill=(208, 152, 50, 255), width=int(2.4 * SS))
    d.arc(sbox(19.8, 6.8, 28.8, 17.8), start=270, end=85, fill=(162, 110, 32, 255), width=int(2.4 * SS))
    # Taça principal
    d.polygon(spoly([(8.0, 5.2), (24.0, 5.2), (22.6, 15.2), (19.0, 19.8), (13.0, 19.8), (9.4, 15.2)]), fill=(224, 170, 56, 255))
    # Reflexo esquerdo dourado claro
    d.polygon(spoly([(9.2, 5.8), (14.4, 5.8), (13.8, 18.2), (10.6, 14.8)]), fill=(252, 224, 124, 255))
    # Sombra direita bronze
    d.polygon(spoly([(18.6, 5.8), (22.8, 5.8), (21.5, 14.8), (18.4, 18.4)]), fill=(164, 108, 30, 255))
    # Borda superior com brilho
    d.rectangle(sbox(7.0, 4.2, 25.0, 6.8), fill=(248, 212, 108, 255))
    d.rectangle(sbox(8.0, 4.6, 16.0, 5.8), fill=(255, 246, 198, 255))
    # Haste e pedestal
    d.rectangle(sbox(13.8, 19.2, 18.2, 23.6), fill=(192, 138, 42, 255))
    d.polygon(spoly([(10.0, 23.6), (22.0, 23.6), (23.4, 27.6), (8.6, 27.6)]), fill=(164, 110, 32, 255))
    d.rectangle(sbox(9.8, 23.6, 22.2, 25.4), fill=(238, 190, 78, 255))
    # Gema rubi destacada no centro da taça
    d.polygon(spoly([(16.0, 8.6), (19.0, 12.2), (16.0, 15.8), (13.0, 12.2)]), fill=(224, 48, 48, 255))
    d.polygon(spoly([(16.0, 9.8), (17.5, 12.0), (16.0, 13.6), (14.5, 12.0)]), fill=(255, 148, 136, 255))
    return finalize_icon(im, (30, 18, 8, 255))


def draw_icon_shield() -> Image.Image:
    im, d = new_ss()
    outer_pts = [(16, 3.6), (26.8, 6.8), (25.6, 17.2), (21.6, 24.0), (16, 28.4), (10.4, 24.0), (6.4, 17.2), (5.2, 6.8)]
    inner_pts = [(16, 6.2), (24.0, 8.6), (23.0, 16.6), (19.8, 22.0), (16, 25.6), (12.2, 22.0), (9.0, 16.6), (8.0, 8.6)]
    # Moldura de latão envelhecido
    d.polygon(spoly(outer_pts), fill=(202, 150, 62, 255))
    d.line(spoly([(5.2, 6.8), (16, 3.6), (26.8, 6.8)]), fill=(252, 226, 144, 255), width=int(1.8 * SS))
    # Placa de aço escovado com alto contraste esquerda/direita
    d.polygon(spoly(inner_pts), fill=(92, 110, 128, 255))
    left_pts = [(16, 6.2), (16, 25.6), (12.2, 22.0), (9.0, 16.6), (8.0, 8.6)]
    d.polygon(spoly(left_pts), fill=(178, 198, 214, 255))
    # Cruz dourada real e boss central
    d.rectangle(sbox(14.3, 6.8, 17.7, 24.6), fill=(224, 172, 68, 255))
    d.rectangle(sbox(9.2, 12.6, 22.8, 15.8), fill=(224, 172, 68, 255))
    d.ellipse(sbox(13.0, 11.2, 19.0, 17.2), fill=(252, 224, 134, 255))
    d.ellipse(sbox(14.2, 12.4, 16.4, 14.6), fill=(255, 250, 218, 255))
    return finalize_icon(im, (18, 14, 12, 255))


def draw_icon_dash() -> Image.Image:
    im, d = new_ss()
    # Trilhas de vento afiladas separadas dos chevrons
    d.polygon(spoly([(3.2, 9.6), (10.8, 9.2), (10.8, 11.4), (3.2, 10.6)]), fill=(116, 210, 238, 255))
    d.polygon(spoly([(2.4, 15.4), (12.6, 14.6), (12.6, 17.4), (2.4, 16.6)]), fill=(182, 240, 255, 255))
    d.polygon(spoly([(4.6, 21.4), (11.2, 20.6), (11.2, 22.8), (4.6, 22.4)]), fill=(96, 190, 224, 255))
    # Chevron traseiro
    c1 = [(12.0, 6.8), (16.8, 6.8), (22.6, 16.0), (16.8, 25.2), (12.0, 25.2), (17.6, 16.0)]
    d.polygon(spoly(c1), fill=(86, 192, 228, 255))
    # Chevron dianteiro brilhante
    c2 = [(18.4, 5.4), (23.6, 5.4), (29.4, 16.0), (23.6, 26.6), (18.4, 26.6), (24.0, 16.0)]
    d.polygon(spoly(c2), fill=(198, 246, 255, 255))
    d.polygon(spoly([(19.8, 7.0), (23.2, 7.0), (27.6, 16.0), (24.6, 16.0)]), fill=(246, 254, 255, 255))
    return finalize_icon(im, (14, 20, 26, 255))


def draw_icon_active() -> Image.Image:
    im, d = new_ss()
    # Lâmina diagonal de aço forjado (canto inferior esquerdo -> superior direito)
    blade = [(10.6, 18.6), (24.2, 4.8), (27.8, 4.4), (27.4, 8.2), (13.6, 21.6)]
    d.polygon(spoly(blade), fill=(176, 190, 204, 255))
    # Metade iluminada da lâmina
    blade_hi = [(10.6, 18.6), (24.2, 4.8), (27.8, 4.4), (12.1, 20.1)]
    d.polygon(spoly(blade_hi), fill=(238, 246, 255, 255))
    # Fio central escuro
    d.line(spoly([(13.2, 18.8), (25.2, 6.8)]), fill=(96, 110, 128, 255), width=max(1, SS // 2))
    # Guarda-mão dourada robusta
    guard = [(7.4, 15.0), (17.2, 24.8), (15.0, 27.0), (5.2, 17.2)]
    d.polygon(spoly(guard), fill=(214, 160, 58, 255))
    d.line(spoly([(7.4, 15.0), (17.2, 24.8)]), fill=(252, 224, 134, 255), width=SS)
    # Cabo de couro
    hilt = [(6.2, 22.8), (10.2, 18.8), (13.0, 21.6), (9.0, 25.6)]
    d.polygon(spoly(hilt), fill=(104, 58, 32, 255))
    # Pomo dourado
    d.ellipse(sbox(3.8, 22.4, 9.2, 27.8), fill=(228, 178, 72, 255))
    d.ellipse(sbox(4.8, 23.4, 6.8, 25.4), fill=(255, 242, 188, 255))
    return finalize_icon(im, (18, 12, 10, 255))


def draw_icon_ult() -> Image.Image:
    im, d = new_ss()
    # Emblema de coroa/juba de fogo (Forma Bestial / Surto Solar)
    crest = [
        (5.5, 22.5), (4.2, 12.0), (9.5, 16.0), (11.5, 6.2),
        (16.0, 12.2), (20.5, 6.2), (22.5, 16.0), (27.8, 12.0),
        (26.5, 22.5), (21.0, 26.8), (11.0, 26.8),
    ]
    d.polygon(spoly(crest), fill=(208, 56, 32, 255))
    # Borda dourada ardente
    inner = [
        (8.0, 21.4), (7.6, 15.0), (11.0, 17.8), (12.8, 10.6),
        (16.0, 15.2), (19.2, 10.6), (21.0, 17.8), (24.4, 15.0),
        (24.0, 21.4), (19.8, 24.4), (12.2, 24.4),
    ]
    d.polygon(spoly(inner), fill=(246, 148, 48, 255))
    # Núcleo solar branco-ouro
    d.polygon(spoly([(16.0, 12.8), (19.8, 19.6), (16.0, 23.4), (12.2, 19.6)]), fill=(255, 226, 118, 255))
    d.polygon(spoly([(16.0, 15.6), (17.8, 19.6), (16.0, 21.8), (14.2, 19.6)]), fill=(255, 250, 224, 255))
    # Base metálica de coroa
    d.rounded_rectangle(sbox(8.8, 24.0, 23.2, 27.6), radius=SS, fill=(214, 162, 58, 255))
    d.line(spoly([(9.6, 24.8), (22.4, 24.8)]), fill=(255, 234, 154, 255), width=SS)
    return finalize_icon(im, (28, 10, 8, 255))


def draw_icon_fire() -> Image.Image:
    im, d = new_ss()
    outer = [
        (16.0, 3.8), (19.4, 8.8), (22.8, 10.0), (24.6, 16.0),
        (24.2, 22.0), (20.2, 26.8), (16.0, 27.8), (11.2, 26.6),
        (7.4, 21.6), (7.6, 15.0), (11.0, 11.2), (13.4, 8.8),
    ]
    d.polygon(spoly(outer), fill=(212, 62, 30, 255))
    mid = [
        (16.2, 8.4), (20.0, 13.6), (22.2, 17.8), (20.4, 24.2),
        (16.0, 26.0), (11.4, 24.0), (10.0, 18.0), (13.0, 13.4),
    ]
    d.polygon(spoly(mid), fill=(248, 146, 44, 255))
    core = [(16.0, 14.0), (19.4, 19.8), (18.2, 24.2), (16.0, 25.0), (13.6, 24.0), (12.8, 19.6)]
    d.polygon(spoly(core), fill=(255, 224, 102, 255))
    d.ellipse(sbox(14.2, 19.0, 17.8, 23.6), fill=(255, 250, 216, 255))
    # Pequena faísca flutuando
    d.ellipse(sbox(22.2, 5.2, 24.8, 7.8), fill=(255, 196, 86, 255))
    return finalize_icon(im, (28, 10, 8, 255))


def draw_icon_ice() -> Image.Image:
    im, d = new_ss()
    cx, cy = 16.0, 16.0
    # 6 braços cristalinos simétricos
    for k in range(6):
        ang = k * math.pi / 3.0 - math.pi / 2.0
        dx, dy = math.cos(ang), math.sin(ang)
        px_v, py_v = -dy, dx
        tip = (cx + dx * 12.2, cy + dy * 12.2)
        d.line(spoly([(cx, cy), tip]), fill=(92, 194, 244, 255), width=int(2.2 * SS))
        # Ramificações em V
        mid_x, mid_y = cx + dx * 7.2, cy + dy * 7.2
        b1 = (mid_x + (dx * 0.55 + px_v * 0.85) * 4.2, mid_y + (dy * 0.55 + py_v * 0.85) * 4.2)
        b2 = (mid_x + (dx * 0.55 - px_v * 0.85) * 4.2, mid_y + (dy * 0.55 - py_v * 0.85) * 4.2)
        d.line(spoly([(mid_x, mid_y), b1]), fill=(146, 224, 255, 255), width=int(1.6 * SS))
        d.line(spoly([(mid_x, mid_y), b2]), fill=(146, 224, 255, 255), width=int(1.6 * SS))
    # Núcleo hexagonal brilhante
    hex_pts = [(cx + math.cos(k * math.pi / 3 - math.pi / 6) * 5.8, cy + math.sin(k * math.pi / 3 - math.pi / 6) * 5.8) for k in range(6)]
    d.polygon(spoly(hex_pts), fill=(182, 238, 255, 255))
    inner_hex = [(cx + math.cos(k * math.pi / 3 - math.pi / 6) * 3.0, cy + math.sin(k * math.pi / 3 - math.pi / 6) * 3.0) for k in range(6)]
    d.polygon(spoly(inner_hex), fill=(246, 253, 255, 255))
    return finalize_icon(im, (12, 24, 38, 255))


def draw_icon_lightning() -> Image.Image:
    im, d = new_ss()
    bolt = [
        (19.0, 3.6), (8.2, 17.2), (15.2, 17.2), (10.4, 28.4),
        (25.2, 13.0), (17.8, 13.0), (23.6, 3.6),
    ]
    # Borda elétrica ciano vibrante
    d.polygon(spoly(bolt), fill=(66, 192, 242, 255))
    inner = [
        (19.4, 5.4), (11.2, 15.8), (17.6, 15.8), (13.4, 24.8),
        (22.4, 14.4), (16.0, 14.4), (21.2, 5.4),
    ]
    d.polygon(spoly(inner), fill=(214, 248, 255, 255))
    # Núcleo branco-ouro quente
    d.polygon(spoly([(19.2, 5.6), (13.6, 14.0), (16.6, 14.0), (20.8, 5.6)]), fill=(255, 242, 182, 255))
    return finalize_icon(im, (12, 20, 30, 255))


def draw_icon_poison() -> Image.Image:
    im, d = new_ss()
    # Gargalo do frasco alquímico
    d.rectangle(sbox(13.0, 6.2, 19.0, 12.0), fill=(176, 192, 184, 255))
    d.rectangle(sbox(11.6, 6.2, 20.4, 8.2), fill=(212, 224, 214, 255))
    # Rolha de cortiça
    d.rectangle(sbox(13.2, 3.6, 18.8, 6.5), fill=(168, 118, 68, 255))
    # Corpo arredondado do vidro
    d.ellipse(sbox(6.4, 10.6, 25.6, 28.0), fill=(134, 156, 148, 255))
    # Líquido venenoso esmeralda
    d.pieslice(sbox(8.0, 12.2, 24.0, 26.4), start=5, end=175, fill=(68, 182, 58, 255))
    d.ellipse(sbox(8.2, 16.0, 23.8, 20.6), fill=(132, 236, 92, 255))
    # Bolhas brilhantes
    d.ellipse(sbox(11.6, 20.0, 14.8, 23.2), fill=(198, 255, 144, 255))
    d.ellipse(sbox(17.8, 19.2, 20.0, 21.4), fill=(182, 252, 128, 255))
    d.ellipse(sbox(14.8, 12.0, 17.2, 14.4), fill=(156, 246, 112, 255))
    # Brilho de vidro na curva esquerda
    d.arc(sbox(8.2, 12.4, 18.0, 22.8), start=150, end=230, fill=(238, 252, 242, 255), width=SS)
    return finalize_icon(im, (14, 22, 12, 255))


def draw_icon_plasma() -> Image.Image:
    im, d = new_ss()
    # Raios de energia externos
    for ang_deg in (20, 110, 195, 290):
        a = math.radians(ang_deg)
        p1 = (16 + math.cos(a) * 8.5, 16 + math.sin(a) * 8.5)
        p2 = (16 + math.cos(a + 0.16) * 11.4, 16 + math.sin(a + 0.16) * 11.4)
        p3 = (16 + math.cos(a - 0.08) * 13.4, 16 + math.sin(a - 0.08) * 13.4)
        d.line(spoly([p1, p2, p3]), fill=(255, 196, 120, 255) if ang_deg in (20, 195) else (196, 116, 255, 255), width=int(1.6 * SS))
    # Aura violeta-magenta
    d.ellipse(sbox(6.4, 6.4, 25.6, 25.6), fill=(148, 42, 206, 255))
    d.ellipse(sbox(8.2, 8.2, 23.8, 23.8), fill=(218, 92, 248, 255))
    # Núcleo incandescente
    d.ellipse(sbox(11.0, 11.0, 21.0, 21.0), fill=(255, 186, 244, 255))
    d.ellipse(sbox(13.2, 13.2, 18.8, 18.8), fill=(255, 248, 255, 255))
    return finalize_icon(im, (24, 10, 30, 255))


def draw_icon_crit() -> Image.Image:
    im, d = new_ss()
    cx, cy = 16.0, 16.0
    # 4 pontas de mira/centelha dourada (crítico garantido)
    pts = [
        (cx, 3.6), (cx + 3.2, cy - 3.2), (28.4, cy), (cx + 3.2, cy + 3.2),
        (cx, 28.4), (cx - 3.2, cy + 3.2), (3.6, cy), (cx - 3.2, cy - 3.2),
    ]
    d.polygon(spoly(pts), fill=(224, 154, 42, 255))
    inner = [
        (cx, 6.4), (cx + 2.2, cy - 2.2), (25.6, cy), (cx + 2.2, cy + 2.2),
        (cx, 25.6), (cx - 2.2, cy + 2.2), (6.4, cy), (cx - 2.2, cy - 2.2),
    ]
    d.polygon(spoly(inner), fill=(255, 214, 96, 255))
    d.ellipse(sbox(13.0, 13.0, 19.0, 19.0), fill=(255, 248, 212, 255))
    # Pequenos losangos nos 4 quadrantes
    for dx, dy in ((7.6, 7.6), (24.4, 7.6), (7.6, 24.4), (24.4, 24.4)):
        d.polygon(spoly([(dx, dy - 2.2), (dx + 2.2, dy), (dx, dy + 2.2), (dx - 2.2, dy)]), fill=(255, 196, 84, 255))
    return finalize_icon(im, (28, 16, 8, 255))


def draw_icon_curse() -> Image.Image:
    im, d = new_ss()
    # Hexágono/sigilo de maldição rubi-violeta
    hex_p = [(16, 4.2), (26.6, 10.6), (26.6, 21.4), (16, 27.8), (5.4, 21.4), (5.4, 10.6)]
    d.polygon(spoly(hex_p), fill=(116, 20, 42, 255))
    # Borda carmesim brilhante
    in_hex = [(16, 6.8), (24.0, 11.8), (24.0, 20.2), (16, 25.2), (8.0, 20.2), (8.0, 11.8)]
    d.polygon(spoly(in_hex), fill=(198, 42, 76, 255))
    # Olho amaldiçoado horizontal no interior
    eye = [(9.2, 16.0), (13.0, 11.6), (19.0, 11.6), (22.8, 16.0), (19.0, 20.4), (13.0, 20.4)]
    d.polygon(spoly(eye), fill=(255, 178, 192, 255))
    d.ellipse(sbox(13.2, 12.8, 18.8, 19.2), fill=(68, 10, 28, 255))
    # Pupila em fenda
    d.polygon(spoly([(16.0, 13.0), (17.2, 16.0), (16.0, 19.0), (14.8, 16.0)]), fill=(255, 86, 106, 255))
    d.point(spt(15.3, 14.8), fill=(255, 240, 244, 255))
    return finalize_icon(im, (24, 8, 14, 255))


def draw_icon_crystal() -> Image.Image:
    im, d = new_ss()
    # Cristal de fuga lapidado (facetas ciano / água / branco)
    outer = [(16.0, 3.6), (24.2, 11.6), (22.2, 23.2), (16.0, 28.4), (9.8, 23.2), (7.8, 11.6)]
    d.polygon(spoly(outer), fill=(48, 164, 202, 255))
    # Faceta superior esquerda clara
    d.polygon(spoly([(16.0, 3.6), (16.0, 15.2), (7.8, 11.6)]), fill=(182, 246, 255, 255))
    # Faceta superior direita média
    d.polygon(spoly([(16.0, 3.6), (24.2, 11.6), (16.0, 15.2)]), fill=(96, 218, 242, 255))
    # Faceta central brilhante
    d.polygon(spoly([(16.0, 15.2), (24.2, 11.6), (22.2, 23.2), (16.0, 28.4)]), fill=(62, 184, 220, 255))
    d.polygon(spoly([(16.0, 15.2), (7.8, 11.6), (9.8, 23.2), (16.0, 28.4)]), fill=(122, 230, 250, 255))
    # Estilha central de luz
    d.polygon(spoly([(16.0, 8.0), (19.0, 15.6), (16.0, 23.2), (13.0, 15.6)]), fill=(224, 254, 255, 255))
    d.polygon(spoly([(16.0, 10.2), (17.2, 15.2), (16.0, 19.8), (14.8, 15.2)]), fill=(255, 255, 255, 255))
    return finalize_icon(im, (10, 22, 30, 255))


def draw_icon_shrine() -> Image.Image:
    im, d = new_ss()
    # Base de pedra/bronze
    d.rectangle(sbox(7.0, 24.4, 25.0, 27.6), fill=(118, 112, 104, 255))
    d.rectangle(sbox(8.8, 21.6, 23.2, 24.8), fill=(158, 146, 132, 255))
    # Obelisco/lanterna do santuário
    pillar = [(11.2, 10.4), (16.0, 4.2), (20.8, 10.4), (21.6, 22.0), (10.4, 22.0)]
    d.polygon(spoly(pillar), fill=(142, 134, 122, 255))
    d.polygon(spoly([(11.2, 10.4), (16.0, 4.2), (16.0, 22.0), (10.4, 22.0)]), fill=(192, 182, 166, 255))
    # Faixa de latão
    d.rectangle(sbox(9.8, 19.6, 22.2, 21.8), fill=(204, 154, 62, 255))
    # Chama sagrada turquesa dentro do nicho
    d.polygon(spoly([(16.0, 9.2), (19.0, 14.2), (18.2, 18.4), (13.8, 18.4), (13.0, 14.2)]), fill=(46, 212, 178, 255))
    d.polygon(spoly([(16.0, 11.4), (17.6, 14.8), (16.0, 17.8), (14.4, 14.8)]), fill=(198, 255, 238, 255))
    return finalize_icon(im, (14, 22, 20, 255))


def draw_icon_backpedal() -> Image.Image:
    im, d = new_ss()
    # Chevrons âmbar-ouro centralizados apontando para a esquerda
    c1_rev = [(18.4, 6.4), (13.0, 6.4), (6.6, 16.0), (13.0, 25.6), (18.4, 25.6), (12.4, 16.0)]
    c2_rev = [(25.8, 5.6), (20.2, 5.6), (13.8, 16.0), (20.2, 26.4), (25.8, 26.4), (19.6, 16.0)]
    d.polygon(spoly(c2_rev), fill=(208, 112, 34, 255))
    d.polygon(spoly(c1_rev), fill=(246, 162, 62, 255))
    # Brilho superior quente
    d.polygon(spoly([(14.0, 7.6), (17.2, 7.6), (11.2, 16.0), (8.2, 16.0)]), fill=(255, 234, 172, 255))
    d.polygon(spoly([(21.4, 7.2), (24.4, 7.2), (18.6, 16.0), (15.6, 16.0)]), fill=(255, 214, 128, 255))
    return finalize_icon(im, (28, 14, 8, 255))


ICON_BUILDERS = {
    "gold": draw_icon_gold,
    "skull": draw_icon_skull,
    "star": draw_icon_star,
    "trophy": draw_icon_trophy,
    "shield": draw_icon_shield,
    "dash": draw_icon_dash,
    "active": draw_icon_active,
    "ult": draw_icon_ult,
    "fire": draw_icon_fire,
    "ice": draw_icon_ice,
    "lightning": draw_icon_lightning,
    "poison": draw_icon_poison,
    "plasma": draw_icon_plasma,
    "crit": draw_icon_crit,
    "curse": draw_icon_curse,
    "crystal": draw_icon_crystal,
    "shrine": draw_icon_shrine,
    "backpedal": draw_icon_backpedal,
}


def build_icons() -> None:
    ICONS_DIR.mkdir(parents=True, exist_ok=True)
    for name, fn in ICON_BUILDERS.items():
        im = fn()
        safe_save(im, ICONS_DIR / f"icon_{name}.png")
    print(f"OK icons (32x32): {len(ICON_BUILDERS)}")


def build_preview(preview_path: Path) -> None:
    # Fundo quente de pedra escura para validar contraste real das molduras e ícones
    sheet = Image.new("RGBA", (960, 600), (20, 14, 11, 255))
    draw = ImageDraw.Draw(sheet)

    draw.text((16, 10), "9-SLICE FRAMES (64x64 / 56x56)", fill=(232, 196, 126, 255))
    frame_names = [
        "panel_frame", "panel_gold", "panel_raged",
        "card_frame", "card_hover",
        "btn_normal", "btn_hover", "btn_pressed",
        "btn_primary", "btn_primary_hover",
        "skill_slot", "skill_slot_ready",
    ]
    x = 16
    y = 32
    for i, fn in enumerate(frame_names):
        with Image.open(UI_DIR / f"{fn}.png") as im:
            sheet.alpha_composite(im, (x, y))
        draw.text((x, y + 68), fn[:11], fill=(224, 210, 184, 255))
        x += 78
        if (i + 1) % 12 == 0:
            x = 16
            y += 96

    # Demonstração de stretch 9-slice real (painel 280x74 + panel_gold margin=10)
    draw.text((16, 134), "9-SLICE STRETCH TEST (margin=12 / panel_gold margin=10)", fill=(232, 196, 126, 255))
    for idx, (fn, tw, th, m) in enumerate([
        ("panel_frame", 280, 74, 12),
        ("panel_gold", 180, 74, 10),
        ("btn_primary", 200, 48, 12),
        ("card_hover", 180, 74, 12),
    ]):
        with Image.open(UI_DIR / f"{fn}.png") as im:
            stretched = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
            iw, ih = im.size
            sx = [0, m, iw - m, iw]
            sy = [0, m, ih - m, ih]
            dx = [0, m, tw - m, tw]
            dy = [0, m, th - m, th]
            for r in range(3):
                for c in range(3):
                    patch = im.crop((sx[c], sy[r], sx[c + 1], sy[r + 1]))
                    pw, ph = dx[c + 1] - dx[c], dy[r + 1] - dy[r]
                    if pw > 0 and ph > 0:
                        if patch.size != (pw, ph):
                            patch = patch.resize((pw, ph), Image.Resampling.NEAREST)
                        stretched.alpha_composite(patch, (dx[c], dy[r]))
            px_pos = 16 + [0, 300, 500, 720][idx]
            sheet.alpha_composite(stretched, (px_pos, 156))
            draw.text((px_pos + 12, 156 + th + 4), fn, fill=(210, 194, 166, 255))

    # Grade dos 18 ícones 32x32 em 2x (64x64) com moldura skill_slot e também em 1x real
    draw.text((16, 266), "18 ICONS (32x32 shown at 2x = 64x64 + 1x = 32x32)", fill=(232, 196, 126, 255))
    x = 16
    y = 290
    for idx, name in enumerate(ICON_BUILDERS.keys()):
        with Image.open(ICONS_DIR / f"icon_{name}.png") as im:
            # Fundo nogueira escuro
            draw.rectangle((x, y, x + 70, y + 70), fill=(35, 23, 16, 255), outline=(158, 118, 64, 255))
            disp2 = im.resize((64, 64), Image.Resampling.NEAREST)
            sheet.alpha_composite(disp2, (x + 3, y + 3))
            sheet.alpha_composite(im, (x + 73, y + 38))
        draw.text((x, y + 74), name, fill=(224, 210, 184, 255))
        x += 112
        if (idx + 1) % 8 == 0:
            x = 16
            y += 96

    preview_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(preview_path)
    print(f"Preview salvo: {preview_path}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Gera molduras 9-slice e 18 ícones UI HD-2D.")
    parser.add_argument("--preview", type=Path, default=DEFAULT_PREVIEW_PATH)
    args = parser.parse_args()
    build_frames()
    build_icons()
    build_preview(args.preview)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
