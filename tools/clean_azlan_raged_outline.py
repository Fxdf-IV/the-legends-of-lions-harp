#!/usr/bin/env python3
"""
Remove o contorno/halo vermelho-bordô embutido nos sprites da Forma Bestial de Azlan
(azlan_raged.png, azlan/raged_*.png e azlan/raged/*.png), deixando apenas contorno
neutro escuro como nos demais sprites (o brilho/contorno de fúria passa a ser
inteiramente responsabilidade do shader/VFX em tempo de execução).
"""

from __future__ import annotations

from collections import deque
from pathlib import Path
from PIL import Image


def _is_bright_red_or_magenta_halo(r: int, g: int, b: int, a: int) -> bool:
    if a < 80:
        return False
    # Anti-aliasing semitransparente avermelhado/rosado na borda externa
    if a < 215 and r > g + 10 and r > b + 6:
        return True
    # Vermelho vivo (#E81713 etc.)
    if r >= 125 and g <= 65 and b <= 65 and (r - g) >= 75 and (r - b) >= 75:
        return True
    # Magenta/rosa de chromakey residual (b próximo ou maior que g, muito abaixo de r)
    if r >= 115 and (r - g) >= 65 and b >= g - 18 and g <= 115 and b <= 165:
        return True
    return False


def _is_burgundy_outline(r: int, g: int, b: int, a: int) -> bool:
    if a < 80:
        return False
    # Contorno externo bordô/avermelhado escuro (mantém juba dourada intacta, onde g >= r*0.46)
    return (
        r <= 155
        and g <= 64
        and b <= 78
        and (r - g) >= 10
        and (r - b) >= 8
        and g <= r * 0.45
    )


def clean_raged_image(im: Image.Image) -> tuple[Image.Image, int, int]:
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()

    # 1. Flood-fill a partir de pixels transparentes atravessando halo vermelho/magenta externo
    visited = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] < 80:
                visited[y * w + x] = 1
                q.append((x, y))

    removed = 0
    while q:
        cx, cy = q.popleft()
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                idx = ny * w + nx
                if not visited[idx]:
                    r, g, b, a = px[nx, ny]
                    if _is_bright_red_or_magenta_halo(r, g, b, a):
                        visited[idx] = 1
                        px[nx, ny] = (0, 0, 0, 0)
                        removed += 1
                        q.append((nx, ny))

    # 1b. Remover pequenas bolsas/ilhas externas (<= 16 px) de vermelho vivo que ficaram em 8-vizinhos da transparência
    seen_red = bytearray(w * h)
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if seen_red[idx]:
                continue
            r, g, b, a = px[x, y]
            if not _is_bright_red_or_magenta_halo(r, g, b, a):
                continue
            comp: list[tuple[int, int]] = []
            touches_trans_8 = False
            cq: deque[tuple[int, int]] = deque([(x, y)])
            seen_red[idx] = 1
            while cq:
                ux, uy = cq.popleft()
                comp.append((ux, uy))
                for vx in range(max(0, ux - 1), min(w, ux + 2)):
                    for vy in range(max(0, uy - 1), min(h, uy + 2)):
                        if px[vx, vy][3] < 80:
                            touches_trans_8 = True
                        elif not seen_red[vy * w + vx] and _is_bright_red_or_magenta_halo(*px[vx, vy]):
                            seen_red[vy * w + vx] = 1
                            cq.append((vx, vy))
            if touches_trans_8 and len(comp) <= 24:
                for ux, uy in comp:
                    px[ux, uy] = (0, 0, 0, 0)
                    removed += 1

    # 2. Neutralizar anel externo de 1-2 px com contorno bordô/avermelhado escuro para preto/grafite neutro
    edge_ring: set[tuple[int, int]] = set()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] >= 80:
                if any(
                    not (0 <= x + dx < w and 0 <= y + dy < h) or px[x + dx, y + dy][3] < 80
                    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))
                ):
                    edge_ring.add((x, y))

    ring2 = set(edge_ring)
    for x, y in edge_ring:
        r0, g0, b0, a0 = px[x, y]
        if _is_burgundy_outline(r0, g0, b0, a0) or (r0 < 40 and g0 < 40 and b0 < 40):
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] >= 80:
                    if _is_burgundy_outline(*px[nx, ny]):
                        ring2.add((nx, ny))

    recolored = 0
    for x, y in ring2:
        r, g, b, a = px[x, y]
        if _is_burgundy_outline(r, g, b, a):
            v = max(0, min(22, (g + b) // 3))
            px[x, y] = (v, v, v, 255)
            recolored += 1

    return im, removed, recolored


def main() -> None:
    root = Path(r"c:\Users\Vi\Projetos\the-legends-of-lions-harp\lion-harp-game\assets\sprites\game2d")
    targets = [root / "azlan_raged.png"]
    targets.extend(sorted((root / "azlan").glob("raged*.png")))
    targets.extend(sorted((root / "azlan/raged").glob("*.png")))

    total_removed = 0
    total_recolored = 0
    for p in targets:
        im = Image.open(p)
        cleaned, rem, rec = clean_raged_image(im)
        cleaned.save(p, "PNG")
        total_removed += rem
        total_recolored += rec
        print(f"{p.parent.name}/{p.name:24s}: removed={rem:4d}, recolored={rec:4d}")

    print(f"Total: {len(targets)} arquivos | removed={total_removed}, recolored={total_recolored}")


if __name__ == "__main__":
    main()
