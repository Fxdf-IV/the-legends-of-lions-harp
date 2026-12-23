#!/usr/bin/env python3
"""
Fatia, limpa e empacota os sprites HD-2D da Taverna Lion's Harp a partir das duas
folhas pixel-art aprovadas (fundo branco #FFFFFF):
  - NPCs (grade 2x3):  Borin, Garrett, Orfeo, Erudito, Mercenário, Patrulheiro
  - Props (grade 3x4): Balcão, Lareira, Estante, Suporte de Armas, Mural,
                       Escrivaninha, Vaso/Barril, Banco+Caixotes, 3 Troféus

Saídas em lion-harp-game/assets/sprites/game2d/tavern/*.png
"""

from __future__ import annotations

from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "lion-harp-game" / "assets" / "sprites" / "game2d" / "tavern"
SHEET_SCRATCH = Path(
    r"C:\Users\Vi\.t3\userdata\providers\antigravity"
    r"\ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32"
    r"\antigravity-acp\brain\b317db57-bd2c-4a5f-9937-60a8abffc58e\scratch"
)

NPC_SHEET = Path(
    r"C:\Users\Vi\.t3\userdata\providers\antigravity"
    r"\ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32"
    r"\antigravity-acp\brain\373bf52a-e3bc-4a7f-baf3-af0f20943c97"
    r"\tavern_npcs_sheet_v2_1798047373673.jpg"
)
PROPS_SHEET = Path(
    r"C:\Users\Vi\.t3\userdata\providers\antigravity"
    r"\ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32"
    r"\antigravity-acp\brain\373bf52a-e3bc-4a7f-baf3-af0f20943c97"
    r"\tavern_props_sheet_1798047352807.jpg"
)

NPC_SPECS = [
    # (row, col, out_name, target_h, max_w)
    (0, 0, "npc_borin.png", 88, 92),
    (0, 1, "npc_garrett.png", 98, 90),
    (0, 2, "npc_orfeo.png", 100, 92),
    (1, 0, "npc_patron_0.png", 96, 90),
    (1, 1, "npc_patron_1.png", 98, 90),
    (1, 2, "npc_patron_2.png", 96, 90),
]

PROP_SPECS = [
    # (row, col, out_name, canvas_w, canvas_h, bottom_pad)
    (0, 0, "prop_bar_counter.png", 168, 96, 2),
    (0, 1, "prop_hearth.png", 148, 148, 2),
    (0, 2, "prop_bookshelf.png", 104, 132, 2),
    (0, 3, "prop_weapon_rack.png", 112, 112, 2),
    (1, 0, "prop_contract_board.png", 112, 96, 2),
    (1, 1, "prop_renovation_desk.png", 96, 84, 2),
    (1, 2, "prop_planter.png", 76, 88, 2),
    (1, 3, "prop_clutter.png", 96, 84, 2),
    (2, 0, "prop_trophy_boss.png", 56, 64, 2),
    (2, 1, "prop_trophy_knight.png", 56, 64, 2),
    (2, 2, "prop_trophy_plague.png", 56, 64, 2),
]


def _lum_sat(r: int, g: int, b: int) -> tuple[float, int]:
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    sat = max(r, g, b) - min(r, g, b)
    return lum, sat


def find_bands(is_empty: list[bool]) -> list[tuple[int, int]]:
    out: list[tuple[int, int]] = []
    start: int | None = None
    for i, empty in enumerate(is_empty):
        if not empty and start is None:
            start = i
        elif empty and start is not None:
            if i - start >= 24:
                out.append((start, i - 1))
            start = None
    if start is not None and len(is_empty) - start >= 24:
        out.append((start, len(is_empty) - 1))
    return out


def detect_grid_boxes(img: Image.Image, expected_rows: int, expected_cols: int, pad: int = 8) -> list[list[tuple[int, int, int, int]]]:
    rgb = img.convert("RGB")
    w, h = rgb.size
    px = rgb.load()
    row_empty = [
        all(px[x, y][0] > 235 and px[x, y][1] > 235 and px[x, y][2] > 235 for x in range(0, w, 3))
        for y in range(h)
    ]
    col_empty = [
        all(px[x, y][0] > 235 and px[x, y][1] > 235 and px[x, y][2] > 235 for y in range(0, h, 3))
        for x in range(w)
    ]
    rows = find_bands(row_empty)
    cols = find_bands(col_empty)
    if len(rows) != expected_rows or len(cols) != expected_cols:
        raise RuntimeError(f"Grade inesperada: rows={rows}, cols={cols}")
    grid: list[list[tuple[int, int, int, int]]] = []
    for y0, y1 in rows:
        rboxes: list[tuple[int, int, int, int]] = []
        for x0, x1 in cols:
            rboxes.append((max(0, x0 - pad), max(0, y0 - pad), min(w, x1 + pad + 1), min(h, y1 + pad + 1)))
        grid.append(rboxes)
    return grid


def remove_white_bg(cell: Image.Image, remove_pockets: bool = True, pocket_min_px: int = 20) -> Image.Image:
    """Flood-fill a partir das bordas + limpeza de bolsões brancos fechados e halo JPEG."""
    rgba = cell.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    def is_bg_candidate(x: int, y: int) -> bool:
        r, g, b, a = px[x, y]
        if a == 0:
            return False
        lum, sat = _lum_sat(r, g, b)
        return lum > 224.0 and sat < 28

    visited = [[False] * w for _ in range(h)]
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if not visited[y][x] and is_bg_candidate(x, y):
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y][x] and is_bg_candidate(x, y):
                visited[y][x] = True
                q.append((x, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                if is_bg_candidate(nx, ny):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # Remove bolsões internos brancos puros fechados (entre pernas, braços, cabos, suporte de armas)
    if remove_pockets:
        pvis = [[False] * w for _ in range(h)]
        for y in range(h):
            for x in range(w):
                if pvis[y][x]:
                    continue
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                _, sat = _lum_sat(r, g, b)
                if r > 236 and g > 236 and b > 236 and sat < 16:
                    comp: list[tuple[int, int]] = []
                    pq: deque[tuple[int, int]] = deque([(x, y)])
                    pvis[y][x] = True
                    while pq:
                        cx, cy = pq.popleft()
                        comp.append((cx, cy))
                        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                            if 0 <= nx < w and 0 <= ny < h and not pvis[ny][nx]:
                                nr, ng, nb, na = px[nx, ny]
                                if na > 0:
                                    _, nsat = _lum_sat(nr, ng, nb)
                                    if nr > 236 and ng > 236 and nb > 236 and nsat < 16:
                                        pvis[ny][nx] = True
                                        pq.append((nx, ny))
                    if len(comp) >= pocket_min_px:
                        for cx, cy in comp:
                            px[cx, cy] = (0, 0, 0, 0)

    # Remove franja clara JPEG imediatamente adjacente à transparência (2 passes suaves)
    for _pass in range(2):
        to_drop: list[tuple[int, int]] = []
        thresh = 188.0 if _pass == 0 else 208.0
        sat_max = 34 if _pass == 0 else 24
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                touches_empty = False
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if nx < 0 or ny < 0 or nx >= w or ny >= h or px[nx, ny][3] == 0:
                        touches_empty = True
                        break
                if touches_empty:
                    lum, sat = _lum_sat(r, g, b)
                    if lum > thresh and sat < sat_max:
                        to_drop.append((x, y))
        for x, y in to_drop:
            px[x, y] = (0, 0, 0, 0)

    # Remove ilhas minúsculas soltas (artefatos de compressão)
    cvis = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if cvis[y][x] or px[x, y][3] == 0:
                continue
            comp = []
            cq: deque[tuple[int, int]] = deque([(x, y)])
            cvis[y][x] = True
            while cq:
                cx, cy = cq.popleft()
                comp.append((cx, cy))
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h and not cvis[ny][nx] and px[nx, ny][3] > 0:
                        cvis[ny][nx] = True
                        cq.append((nx, ny))
            if len(comp) < 20:
                for cx, cy in comp:
                    px[cx, cy] = (0, 0, 0, 0)

    # Descontaminação leve de halo na borda externa opaca
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            touches_empty = False
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if nx < 0 or ny < 0 or nx >= w or ny >= h or px[nx, ny][3] == 0:
                    touches_empty = True
                    break
            if touches_empty:
                lum, sat = _lum_sat(r, g, b)
                if lum > 155.0 and sat < 30:
                    # Puxa pixels neutros residuais de halo em direção ao contorno escuro quente
                    f = max(0.32, 1.0 - (lum - 140.0) / 140.0)
                    px[x, y] = (int(r * f), int(g * f * 0.92), int(b * f * 0.88), a)

    return rgba


def trim_alpha(img: Image.Image) -> Image.Image:
    bbox = img.getbbox()
    if bbox is None:
        return img
    return img.crop(bbox)


def resize_clean(img: Image.Image, target_w: int, target_h: int, alpha_thresh: int = 110) -> Image.Image:
    """Resize preservando RGB em áreas transparentes (evita halo branco) + alpha nítido."""
    # Premultiplica antes do LANCZOS para que o fundo (0,0,0,0) não clareie as bordas
    w, h = img.size
    pre = img.copy()
    ppx = pre.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = ppx[x, y]
            if a == 0:
                ppx[x, y] = (0, 0, 0, 0)
            else:
                fa = a / 255.0
                ppx[x, y] = (int(r * fa), int(g * fa), int(b * fa), a)

    resized = pre.resize((target_w, target_h), Image.Resampling.LANCZOS)
    rpx = resized.load()
    for y in range(target_h):
        for x in range(target_w):
            r, g, b, a = rpx[x, y]
            if a < alpha_thresh:
                rpx[x, y] = (0, 0, 0, 0)
            else:
                fa = a / 255.0
                nr = min(255, int(round(r / fa)))
                ng = min(255, int(round(g / fa)))
                nb = min(255, int(round(b / fa)))
                # Fecha qualquer resíduo branco fino na borda pós-LANCZOS
                rpx[x, y] = (nr, ng, nb, 255)
    # Limpeza final de 1px em halo acinzentado muito claro pós-resize
    for y in range(target_h):
        for x in range(target_w):
            r, g, b, a = rpx[x, y]
            if a == 0:
                continue
            touches_empty = any(
                nx < 0 or ny < 0 or nx >= target_w or ny >= target_h or rpx[nx, ny][3] == 0
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))
            )
            if touches_empty:
                lum, sat = _lum_sat(r, g, b)
                if lum > 175.0 and sat < 26:
                    rpx[x, y] = (int(r * 0.42), int(g * 0.36), int(b * 0.34), 255)
    return resized


def _smoothstep(edge0: float, edge1: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - edge0) / max(edge1 - edge0, 1e-6)))
    return t * t * (3.0 - 2.0 * t)


def make_npc_idle_strip(cutout: Image.Image, target_h: int, max_w: int, frame_w: int = 96, frame_h: int = 112, foot_y: int = 104) -> Image.Image:
    """Empacota 4 frames idle com respiração sutil no tronco/cabeça e pés travados em y=104."""
    trimmed = trim_alpha(cutout)
    tw, th = trimmed.size
    scale = min(target_h / max(th, 1), max_w / max(tw, 1))
    rw = max(1, int(round(tw * scale)))
    rh = max(1, int(round(th * scale)))

    # Aplica warp orgânico no recorte em alta resolução antes de reduzir (zero costuras!)
    base_strip = Image.new("RGBA", (frame_w * 4, frame_h), (0, 0, 0, 0))
    # Cria margem superior em alta resolução para o respiro (+8px antes do scale)
    pad_top = max(8, int(round(3.5 / max(scale, 0.01))))
    pad_side = max(4, int(round(2.0 / max(scale, 0.01))))
    sw, sh = tw + pad_side * 2, th + pad_top
    padded = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    padded.alpha_composite(trimmed, (pad_side, pad_top))
    spx = padded.load()

    # Curvas sutis de respiração orgânica (0 = repouso, 1 = inspira, 2 = pico, 3 = expira)
    bobs = [0.0, 1.0, 1.8, 0.9]          # elevação em pixels finais no topo da cabeça/ombros
    breath_xs = [0.0, 0.012, 0.022, 0.010]  # expansão lateral sutil no tórax

    dst_rw = max(1, int(round(sw * scale)))
    dst_rh = max(1, int(round(sh * scale)))

    for fi in range(4):
        bob_src = bobs[fi] / max(scale, 0.01)
        bx = breath_xs[fi]
        warped = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
        wpx = warped.load()
        cx = sw * 0.5

        for y in range(sh):
            # t = 0 nos pés (base), 1 no topo da cabeça
            t = max(0.0, min(1.0, (sh - 1 - y) / max(th, 1)))
            dy = bob_src * _smoothstep(0.18, 0.78, t)
            # Envelope gaussiano suave focado no peito/ombros
            chest_env = max(0.0, 1.0 - ((t - 0.56) / 0.28) ** 2)
            x_scale = 1.0 + bx * chest_env
            sy = y + dy
            if sy < 0 or sy >= sh - 1:
                continue
            iy0 = int(sy)
            fy = sy - iy0
            iy1 = iy0 + 1
            for x in range(sw):
                sx = cx + (x - cx) / x_scale
                if sx < 0 or sx >= sw - 1:
                    continue
                ix0 = int(sx)
                fx = sx - ix0
                ix1 = ix0 + 1
                # Amostragem bilinear com alpha pré-multiplicado
                c00 = spx[ix0, iy0]
                c10 = spx[ix1, iy0]
                c01 = spx[ix0, iy1]
                c11 = spx[ix1, iy1]
                w00 = (1.0 - fx) * (1.0 - fy)
                w10 = fx * (1.0 - fy)
                w01 = (1.0 - fx) * fy
                w11 = fx * fy
                a_f = c00[3] * w00 + c10[3] * w10 + c01[3] * w01 + c11[3] * w11
                if a_f < 1.0:
                    continue
                pr = (c00[0] * c00[3] * w00 + c10[0] * c10[3] * w10 + c01[0] * c01[3] * w01 + c11[0] * c11[3] * w11) / a_f
                pg = (c00[1] * c00[3] * w00 + c10[1] * c10[3] * w10 + c01[1] * c01[3] * w01 + c11[1] * c11[3] * w11) / a_f
                pb = (c00[2] * c00[3] * w00 + c10[2] * c10[3] * w10 + c01[2] * c01[3] * w01 + c11[2] * c11[3] * w11) / a_f
                wpx[x, y] = (min(255, int(pr)), min(255, int(pg)), min(255, int(pb)), min(255, int(a_f)))

        frame_small = resize_clean(warped, dst_rw, dst_rh, alpha_thresh=115)
        fbbox = frame_small.getbbox()
        if fbbox is not None:
            # Ancora rigorosamente a base dos pés em y = foot_y
            cur_bottom = fbbox[3]
            dx = (frame_w - dst_rw) // 2
            dy_place = foot_y - cur_bottom
            canvas = Image.new("RGBA", (frame_w, frame_h), (0, 0, 0, 0))
            canvas.alpha_composite(frame_small, (dx, dy_place))
            base_strip.alpha_composite(canvas, (fi * frame_w, 0))

    return base_strip


def pack_prop(cutout: Image.Image, canvas_w: int, canvas_h: int, bottom_pad: int = 2) -> Image.Image:
    trimmed = trim_alpha(cutout)
    tw, th = trimmed.size
    avail_w = canvas_w - 4
    avail_h = canvas_h - bottom_pad - 2
    scale = min(avail_w / max(tw, 1), avail_h / max(th, 1))
    rw = max(1, int(round(tw * scale)))
    rh = max(1, int(round(th * scale)))
    small = resize_clean(trimmed, rw, rh, alpha_thresh=115)
    out = Image.new("RGBA", (canvas_w, canvas_h), (0, 0, 0, 0))
    px = (canvas_w - rw) // 2
    py = canvas_h - bottom_pad - rh
    out.alpha_composite(small, (px, py))
    return out


def derive_trophy_locked(boss_img: Image.Image) -> Image.Image:
    """Deriva placa bloqueada a partir do troféu do Zumbi Elite: madeira/pedra empoeirada + '?' discreto."""
    out = boss_img.copy()
    w, h = out.size
    px = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            lum = 0.299 * r + 0.587 * g + 0.114 * b
            # Mantém moldura escura e achatada em pedra/madeira empoeirada
            if lum < 45:
                px[x, y] = (24, 20, 24, 255)
            else:
                # Silhueta escura no miolo do escudo; madeira empoeirada na borda externa
                dist_cx = abs(x - w * 0.5) / (w * 0.34)
                dist_cy = (y - h * 0.48) / (h * 0.34)
                in_center = (dist_cx * dist_cx + dist_cy * dist_cy) < 0.72 and y > 14 and y < 50
                if in_center:
                    val = int(42 + lum * 0.16)
                    px[x, y] = (val, val - 2, val + 2, 255)
                else:
                    val = int(lum * 0.46)
                    px[x, y] = (min(255, val + 8), min(255, val + 3), val, 255)

    draw = ImageDraw.Draw(out)
    # '?' discreto em relevo de pedra/bronze fosco no centro do escudo
    q_shadow = (22, 18, 22, 255)
    q_col = (146, 134, 118, 255)
    pts = [
        (24, 22), (25, 21), (26, 20), (27, 20), (28, 20), (29, 20), (30, 21), (31, 22),
        (31, 23), (31, 24), (31, 25), (30, 26), (29, 27), (28, 28), (27, 29), (27, 30), (27, 31),
        (27, 32), (27, 33),
    ]
    for x, y in pts:
        draw.rectangle([x + 1, y + 1, x + 2, y + 2], fill=q_shadow)
    draw.rectangle([27, 36, 29, 38], fill=q_shadow)
    for x, y in pts:
        draw.rectangle([x, y, x + 1, y + 1], fill=q_col)
    draw.rectangle([26, 35, 28, 37], fill=q_col)
    # Pequena rachadura diagonal na placa
    draw.line([(16, 17), (22, 26), (20, 32), (26, 39)], fill=(20, 16, 20, 255), width=1)
    return out


def build_contact_sheet(assets: dict[str, Image.Image]) -> Path:
    SHEET_SCRATCH.mkdir(parents=True, exist_ok=True)
    # Fundo escuro quente da taverna para denunciar qualquer halo branco residual
    W, H = 1280, 1100
    sheet = Image.new("RGBA", (W, H), (44, 34, 28, 255))
    draw = ImageDraw.Draw(sheet)
    for y in range(0, H, 32):
        col = (50, 38, 30, 255) if (y // 32) % 2 == 0 else (40, 31, 25, 255)
        draw.rectangle([0, y, W, y + 32], fill=col)

    # NPCs: strip 4 frames (scale 1x) + frame 0 em 2x ao lado para inspecionar rosto/borda
    draw.text((20, 10), "NPCs (4-frame idle strips, feet locked y=104)", fill=(240, 210, 150, 255))
    y_cur = 34
    for idx, (_, _, name, _, _) in enumerate(NPC_SPECS):
        im = assets[name]
        x_base = 20 if idx < 3 else 650
        row_i = idx % 3
        yy = y_cur + row_i * 150
        # Linha de referência dos pés (y = 104)
        draw.rectangle([x_base - 2, yy - 2, x_base + im.width + 2, yy + im.height + 2], outline=(90, 74, 58, 255))
        draw.line([(x_base, yy + 104), (x_base + im.width, yy + 104)], fill=(210, 168, 72, 180), width=1)
        sheet.alpha_composite(im, (x_base, yy))
        # Zoom 1.5x do frame 0 para checar halo/olhos/espuma
        f0 = im.crop((0, 0, 96, 112)).resize((144, 168), Image.Resampling.NEAREST)
        sheet.alpha_composite(f0, (x_base + 400, yy - 12))
        draw.text((x_base + 4, yy + im.height + 4), name, fill=(220, 200, 170, 255))

    # Props: 2x sobre fundo escuro + rótulos
    draw.text((20, 495), "Props (1x native + 1.5x inspect)", fill=(240, 210, 150, 255))
    px_cur = 20
    py_cur = 522
    row_max_h = 0
    prop_names = [s[2] for s in PROP_SPECS] + ["prop_trophy_locked.png"]
    for name in prop_names:
        im = assets[name]
        sc = 1.5 if im.width <= 120 else 1.25
        big = im.resize((int(round(im.width * sc)), int(round(im.height * sc))), Image.Resampling.NEAREST)
        if px_cur + big.width + 30 > W:
            px_cur = 20
            py_cur += row_max_h + 38
            row_max_h = 0
        draw.rectangle([px_cur - 3, py_cur - 3, px_cur + big.width + 3, py_cur + big.height + 3], outline=(105, 86, 66, 255))
        sheet.alpha_composite(big, (px_cur, py_cur))
        draw.text((px_cur, py_cur + big.height + 6), f"{name.replace('.png','')} ({im.width}x{im.height})", fill=(220, 200, 170, 255))
        px_cur += big.width + 26
        row_max_h = max(row_max_h, big.height)

    out_path = SHEET_SCRATCH / "tavern_contact_sheet.png"
    sheet.save(out_path)
    return out_path


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    npc_raw = Image.open(NPC_SHEET)
    props_raw = Image.open(PROPS_SHEET)

    npc_grid = detect_grid_boxes(npc_raw, expected_rows=2, expected_cols=3, pad=10)
    props_grid = detect_grid_boxes(props_raw, expected_rows=3, expected_cols=4, pad=10)

    assets: dict[str, Image.Image] = {}

    print("Slicing NPCs:")
    for r, c, out_name, target_h, max_w in NPC_SPECS:
        box = npc_grid[r][c]
        cell = npc_raw.crop(box)
        cut = remove_white_bg(cell, remove_pockets=True, pocket_min_px=20)
        strip = make_npc_idle_strip(cut, target_h=target_h, max_w=max_w, frame_w=96, frame_h=112, foot_y=104)
        strip.save(OUT_DIR / out_name)
        assets[out_name] = strip
        print(f"  {out_name}: {strip.size} (bbox_raw={trim_alpha(cut).size})")

    print("Slicing Props:")
    for r, c, out_name, cw, ch, bpad in PROP_SPECS:
        box = props_grid[r][c]
        cell = props_raw.crop(box)
        cut = remove_white_bg(cell, remove_pockets=True, pocket_min_px=20)
        prop_im = pack_prop(cut, cw, ch, bpad)
        prop_im.save(OUT_DIR / out_name)
        assets[out_name] = prop_im
        print(f"  {out_name}: {prop_im.size} (bbox_raw={trim_alpha(cut).size})")

    locked = derive_trophy_locked(assets["prop_trophy_boss.png"])
    locked.save(OUT_DIR / "prop_trophy_locked.png")
    assets["prop_trophy_locked.png"] = locked
    print(f"  prop_trophy_locked.png: {locked.size} (derived from prop_trophy_boss.png)")

    sheet = build_contact_sheet(assets)
    print(f"Contact sheet: {sheet}")


if __name__ == "__main__":
    main()
