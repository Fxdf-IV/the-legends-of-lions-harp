"""Refina retrato, paleta e limpeza de aura vermelha residual do Azlan em Forma Bestial.

Baseado em docs/GUIA_DESIGN_PERSONAGENS.md e docs/referencias/azlan/02_azlan_transformacao_bestial.png:
- Remove contornos/rabiscos vermelhos pintados em azlan_portrait_raged.png.
- Remove apenas pixels externos magenta/vermelho-vivo nas bordas de azlan/raged/*.png (sem abrir buracos internos).
- Normaliza a Juba Solar (#BB763D, #CA8645, #D49351) em atk_cross_up.png e atk_pounce_up.png.
- Recolore apenas o tufo da cauda em raged/walk_up.png para Juba Solar (padrao Forma Bestial).
- Limpa o risco branco no antebraco e olhos cianos do fallback raged_walk_side.png.
"""
from __future__ import annotations

import colorsys
import math
import os
import sys
from collections import deque
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from clean_azlan_raged_outline import clean_raged_image

ASSETS_ROOT = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "lion-harp-game", "assets")
)
PORTRAIT_RAGED = os.path.join(ASSETS_ROOT, "ui", "azlan_portrait_raged.png")
AZLAN_DIR = os.path.join(ASSETS_ROOT, "sprites", "game2d", "azlan")
RAGED_DIR = os.path.join(AZLAN_DIR, "raged")


def _clean_portrait_raged() -> None:
    im = Image.open(PORTRAIT_RAGED).convert("RGBA")
    w, h = im.size
    px = im.load()

    def in_protected(x: int, y: int) -> bool:
        if 33 <= x <= 55 and 21 <= y <= 32:
            return True
        if 34 <= x <= 53 and 33 <= y <= 47:
            return True
        if y >= 55 and 16 <= x <= 58:
            return True
        return False

    def backdrop_color(x: int, y: int) -> tuple[int, int, int, int]:
        dx = (x - 36.0) / 34.0
        dy = (y - 26.0) / 30.0
        d = min(1.0, math.hypot(dx, dy))
        glow = max(0.0, 1.0 - d)
        return (
            int(round(22 + 12 * glow)),
            int(round(20 + 4 * glow)),
            int(round(22 + 3 * glow)),
            255,
        )

    bg_mask = [[False] * w for _ in range(h)]
    q: deque[tuple[int, int]] = deque()

    def is_bg_or_red_aura(x: int, y: int) -> bool:
        if in_protected(x, y):
            return False
        r, g, b, _ = px[x, y]
        if r < 48 and g < 30 and b < 30:
            return True
        if r > 65 and g < 52 and b < 48 and (r - g) > 25:
            return True
        return False

    for sx, sy in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        if is_bg_or_red_aura(sx, sy):
            bg_mask[sy][sx] = True
            q.append((sx, sy))

    while q:
        cx, cy = q.popleft()
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h and not bg_mask[ny][nx]:
                if is_bg_or_red_aura(nx, ny):
                    bg_mask[ny][nx] = True
                    q.append((nx, ny))

    for y in range(h):
        for x in range(w):
            if in_protected(x, y):
                continue
            r, g, b, _ = px[x, y]
            if r > 110 and g < 55 and b < 50 and (r - max(g, b)) > 65:
                bg_mask[y][x] = True

    extra = []
    for y in range(h):
        for x in range(w):
            if bg_mask[y][x] or in_protected(x, y):
                continue
            r, g, b, _ = px[x, y]
            if r > 55 and g < 35 and b < 32 and (r - g) > 30:
                if any(
                    0 <= x + dx < w and 0 <= y + dy < h and bg_mask[y + dy][x + dx]
                    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))
                ):
                    extra.append((x, y))
    for x, y in extra:
        bg_mask[y][x] = True

    for y in range(h):
        for x in range(w):
            if bg_mask[y][x]:
                px[x, y] = backdrop_color(x, y)

    im.save(PORTRAIT_RAGED)
    print(f"[OK] {os.path.relpath(PORTRAIT_RAGED, ASSETS_ROOT)}: cleaned red outline squiggles")


def _clean_exterior_aura_only(im: Image.Image) -> int:
    """Remove somente manchas magenta/rosa e halos vermelhos ligados ao fundo transparente.
    Não abre buracos em pixels cercados pelo corpo do sprite.
    """
    w, h = im.size
    px = im.load()
    removed = 0

    def is_magenta_blob(r: int, g: int, b: int, a: int) -> bool:
        return a > 30 and r > 145 and g < 75 and b > 65 and (b - g) >= 18

    def is_bright_red_halo(r: int, g: int, b: int, a: int) -> bool:
        return a > 30 and r > 155 and g < 62 and b < 62 and (r - max(g, b)) > 95

    # Remove apenas pixels na borda externa (com >= 2 vizinhos 8-direções transparentes ou conectados a um componente externo pequeno)
    for _pass in range(3):
        to_clear = []
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                if a <= 30:
                    continue
                if not (is_magenta_blob(r, g, b, a) or is_bright_red_halo(r, g, b, a)):
                    continue
                trans_4 = sum(
                    1 for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))
                    if not (0 <= x + dx < w and 0 <= y + dy < h) or px[x + dx, y + dy][3] == 0
                )
                # Só remove se realmente estiver exposto para fora do sprite (>= 2 lados livres, ou magenta puro na borda)
                if trans_4 >= 2 or (trans_4 >= 1 and is_magenta_blob(r, g, b, a)):
                    to_clear.append((x, y))
        if not to_clear:
            break
        for x, y in to_clear:
            px[x, y] = (0, 0, 0, 0)
            removed += 1

    # Remove manchas magenta externas maiores (ex: atk_pounce_up frame 4 atrás da cauda)
    visited = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if visited[y][x]:
                continue
            r, g, b, a = px[x, y]
            if not is_magenta_blob(r, g, b, a):
                continue
            comp = []
            touches_trans = False
            q = deque([(x, y)])
            visited[y][x] = True
            while q:
                cx, cy = q.popleft()
                comp.append((cx, cy))
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = cx + dx, cy + dy
                    if not (0 <= nx < w and 0 <= ny < h) or px[nx, ny][3] == 0:
                        touches_trans = True
                    elif not visited[ny][nx] and is_magenta_blob(*px[nx, ny]):
                        visited[ny][nx] = True
                        q.append((nx, ny))
            if touches_trans and len(comp) <= 40:
                for cx, cy in comp:
                    px[cx, cy] = (0, 0, 0, 0)
                    removed += 1

    return removed


def _harmonize_solar_mane(im: Image.Image) -> int:
    """Normaliza jubas excessivamente laranjas em atk_cross_up / atk_pounce_up para Juba Solar."""
    w, h = im.size
    px = im.load()
    changed = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 80:
                continue
            hh, ss, vv = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            deg = hh * 360.0
            if 13.0 <= deg <= 44.0 and ss >= 0.72 and vv >= 0.34:
                new_h = min(34.0, deg + 3.0) / 360.0
                new_s = max(0.45, min(0.76, ss * 0.835))
                new_v = min(0.92, vv * 0.915)
                nr, ng, nb = colorsys.hsv_to_rgb(new_h, new_s, new_v)
                px[x, y] = (int(round(nr * 255)), int(round(ng * 255)), int(round(nb * 255)), a)
                changed += 1
    return changed


def _gold_tail_tuft_walk_up() -> int:
    path = os.path.join(RAGED_DIR, "walk_up.png")
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    fw = w // 4
    px = im.load()
    changed = 0

    for c in range(4):
        ox = c * fw
        for y in range(148, 198):
            for x in range(ox, ox + fw):
                lx = x - ox
                # Frame 0 cauda vai para direita (lx >= 153); Frames 1..3 cauda vai para esquerda (lx <= 112)
                if c == 0 and lx < 153:
                    continue
                if c > 0 and lx > 112:
                    continue
                r, g, b, a = px[x, y]
                if a < 180:
                    continue
                # Não altera contorno externo puro preto adjacente ao fundo transparente
                if any(
                    not (0 <= x + dx < w and 0 <= y + dy < h) or px[x + dx, y + dy][3] == 0
                    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))
                ):
                    continue
                # Tufo da cauda escuro/azulado (exclui pelo marrom-alaranjado da haste r > g * 1.3)
                if r < 68 and g < 72 and b < 90:
                    lum = 0.299 * r + 0.587 * g + 0.114 * b
                    if lum >= 5.0:
                        t = min(1.0, max(0.0, (lum - 5.0) / 48.0))
                        nr = int(round(145 + t * (212 - 145)))
                        ng = int(round(90 + t * (147 - 90)))
                        nb = int(round(44 + t * (81 - 44)))
                        px[x, y] = (nr, ng, nb, a)
                        changed += 1
    if changed:
        im.save(path)
    return changed


def _clean_legacy_raged_walk_side() -> None:
    rws_path = os.path.join(AZLAN_DIR, "raged_walk_side.png")
    if not os.path.exists(rws_path):
        return
    im = Image.open(rws_path).convert("RGBA")
    w, h = im.size
    fw = w // 4
    px = im.load()
    white_removed = 0
    eyes_fixed = 0
    for c in range(4):
        ox = c * fw
        for y in range(96, 122):
            for x in range(ox + 106, ox + 124):
                if x >= w:
                    continue
                r, g, b, a = px[x, y]
                if a > 120 and r > 205 and g > 195 and b > 180:
                    has_bg = any(
                        0 <= x + dx < w and 0 <= y + dy < h and px[x + dx, y + dy][3] == 0
                        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))
                    )
                    px[x, y] = (0, 0, 0, 0) if has_bg else (62, 34, 18, 255)
                    white_removed += 1
        for y in range(30, 62):
            for x in range(ox + 60, ox + 110):
                r, g, b, a = px[x, y]
                if a > 120 and g > r + 20 and b > r + 20:
                    lum = (g + b) * 0.5
                    px[x, y] = (232, 23, 19, a) if lum > 170 else (184, 20, 20, a)
                    eyes_fixed += 1
    dots = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a > 120 and r > 150 and g < 60 and b < 60:
                steel_n = sum(
                    1 for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))
                    if px[x + dx, y + dy][2] >= px[x + dx, y + dy][0] and px[x + dx, y + dy][3] > 120
                )
                if steel_n >= 2:
                    dots.append((x, y))
    for x, y in dots:
        px[x, y] = (52, 68, 84, 255)
    im.save(rws_path)
    print(f"[OK] raged_walk_side.png: white={white_removed}, eyes={eyes_fixed}, armor_dots={len(dots)}")


def main() -> None:
    _clean_portrait_raged()

    for fname in sorted(os.listdir(RAGED_DIR)):
        if not fname.endswith(".png"):
            continue
        p = os.path.join(RAGED_DIR, fname)
        im = Image.open(p)
        im, rem0, rec0 = clean_raged_image(im)
        removed = _clean_exterior_aura_only(im)
        mane_fixed = 0
        if fname in ("atk_cross_up.png", "atk_pounce_up.png"):
            mane_fixed = _harmonize_solar_mane(im)
        im.save(p, "PNG")
        print(f"[OK] raged/{fname}: outline_rem={rem0}, outline_rec={rec0}, halo_rem={removed}, mane_remap={mane_fixed}")

    tuft = _gold_tail_tuft_walk_up()
    print(f"[OK] raged/walk_up.png: tail_tuft_gold_pixels={tuft}")

    _clean_legacy_raged_walk_side()


if __name__ == "__main__":
    main()
