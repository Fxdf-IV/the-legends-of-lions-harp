#!/usr/bin/env python3
"""
Normaliza spritesheets 2.5D de personagens para o motor CharacterRig2D:
1. Remove halos residuais de chromakey magenta/rosa nas bordas externas.
2. Executa reparos cirúrgicos conhecidos (ex.: pé traseiro cortado em sword/atk_h_side.png).
3. Calcula âncoras de corpo e sola do pé por frame (imune a armas estendidas) e,
   para folhas de ataque, registra o ponto de contato da arma/garra ("tip": [tx, ty])
   relativo à âncora dos pés (em pixels 1x de textura), salvando em anim_anchors.json.

Uso:
    python tools/normalize_spritesheets.py lion-harp-game/assets/sprites/game2d/azlan
"""

import json
import os
import sys
from PIL import Image

# Pontas de arma/garra auditadas visualmente nas poses de impacto de Azlan (relativas à âncora (ax, ay))
AZLAN_WEAPON_TIPS = {
    "sword/atk_h_side.png": {1: [162, -190]},
    "sword/atk_h_down.png": {1: [104, -130]},
    "sword/atk_h_up.png": {1: [-74, -116]},
    "sword/atk_v_side.png": {2: [-84, -264]},
    "sword/atk_v_down.png": {2: [2, -296]},
    "sword/atk_v_up.png": {2: [-80, -270]},
    "sword/atk_thrust_side.png": {2: [204, -124]},
    "sword/atk_thrust_down.png": {2: [180, -133]},
    "sword/atk_thrust_up.png": {2: [168, -137]},
    "axe/atk_h_side.png": {2: [146, -126]},
    "axe/atk_h_down.png": {2: [138, -126]},
    "axe/atk_h_up.png": {2: [-106, -112]},
    "axe/atk_v_side.png": {2: [68, -22]},
    "axe/atk_v_down.png": {2: [44, -26]},
    "axe/atk_v_up.png": {2: [68, -32]},
    "axe/atk_spin.png": {2: [0, -132]},
    "spear/attack_side.png": {2: [204, -120]},
    "spear/attack_down.png": {2: [138, -101]},
    "spear/attack_up.png": {2: [132, -200]},
    "spear/atk_rapid_side.png": {2: [118, -142]},
    "spear/atk_rapid_down.png": {2: [100, -100]},
    "spear/atk_rapid_up.png": {2: [108, -148]},
    "spear/atk_lunge_side.png": {2: [206, -145]},
    "spear/atk_lunge_down.png": {2: [146, -125]},
    "spear/atk_lunge_up.png": {2: [206, -150]},
    "raged/atk_claw_side.png": {2: [112, -150]},
    "raged/atk_claw_down.png": {2: [102, -146]},
    "raged/atk_claw_up.png": {2: [94, -172]},
    "raged/atk_cross_side.png": {2: [86, -158]},
    "raged/atk_cross_down.png": {2: [16, -146]},
    "raged/atk_cross_up.png": {2: [10, -144]},
    "raged/atk_pounce_side.png": {2: [54, -14]},
    "raged/atk_pounce_down.png": {2: [32, -14]},
    "raged/atk_pounce_up.png": {2: [32, -32]},
}


# Pontas de conjuração (mãos/centelhas) auditadas nas poses de impacto de Edwin
EDWIN_CAST_TIPS = {
    "attack_down.png": {2: [0, -96]},
    "attack_up.png": {2: [0, -138]},
    "attack_side.png": {2: [64, -112]},
    "cast_jab_down.png": {2: [32, -88]},
    "cast_jab_up.png": {2: [-24, -134]},
    "cast_jab_side.png": {2: [70, -118]},
    "cast_sweep_down.png": {3: [-48, -110]},
    "cast_sweep_up.png": {3: [-42, -132]},
    "cast_sweep_side.png": {3: [62, -114]},
    "cast_slam_down.png": {3: [0, -54]},
    "cast_slam_up.png": {3: [0, -76]},
    "cast_slam_side.png": {3: [46, -42]},
    # Em down/up o x fica limitado a 40: a mira é vertical e o tiro não pode nascer longe do eixo.
    "cast_palm_down.png": {3: [40, -128]},
    "cast_palm_side.png": {3: [98, -133]},
    "cast_palm_up.png": {3: [40, -140]},
    "cast_claw_down.png": {3: [21, -82]},
    "cast_claw_side.png": {3: [74, -133]},
    "cast_claw_up.png": {3: [-40, -108]},
    "cast_throw_down.png": {3: [-32, -143]},
    "cast_throw_side.png": {3: [81, -139]},
    "cast_throw_up.png": {3: [40, -141]},
    "cast_channel_down.png": {3: [-29, -145]},
    "cast_channel_side.png": {3: [86, -141]},
    "cast_channel_up.png": {3: [40, -146]},
    "dwarf/attack_down.png": {3: [0, -78]},
    "dwarf/attack_up.png": {2: [0, -88]},
    "dwarf/attack_side.png": {3: [72, -84]},
}


def is_magenta_halo(r: int, g: int, b: int, a: int) -> bool:
    if a == 0:
        return False
    return r > 130 and b > 85 and g < 90 and (r - g) > 65 and (b - g) > 30


def clean_magenta_halos(img: Image.Image) -> int:
    """Remove ou neutraliza pixels magenta próximos à borda transparente (<= 2 px)."""
    w, h = img.size
    px = img.load()
    trans = [[px[x, y][3] < 20 for x in range(w)] for y in range(h)]

    def near_transparency(cx: int, cy: int, radius: int) -> bool:
        y0 = max(0, cy - radius)
        y1 = min(h - 1, cy + radius)
        x0 = max(0, cx - radius)
        x1 = min(w - 1, cx + radius)
        for yy in range(y0, y1 + 1):
            row = trans[yy]
            for xx in range(x0, x1 + 1):
                if row[xx]:
                    return True
        return False

    fixed = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if not is_magenta_halo(r, g, b, a):
                continue
            if not near_transparency(x, y, 2):
                continue
            if a < 185 or near_transparency(x, y, 1):
                px[x, y] = (0, 0, 0, 0)
            else:
                px[x, y] = (28, 22, 26, a)
            fixed += 1
    return fixed


def repair_azlan_sword_atk_h_side(img: Image.Image) -> bool:
    """Repara o pé traseiro cortado no quadro 3 de azlan/sword/atk_h_side.png (idempotente)."""
    w, h = img.size
    if w != 1088 or h != 240:
        return False
    fw = w // 4
    px = img.load()
    ox3 = 3 * fw

    existing = 0
    for y in range(227, min(h, 238)):
        for x in range(70, 99):
            if px[ox3 + x, y][3] > 20:
                existing += 1
    if existing > 25:
        return False

    dx = -1
    copied = 0
    for y in range(218, h):
        for x in range(68, 102):
            tx = x + dx
            if tx < 0 or tx >= fw:
                continue
            src = px[x, y]
            if src[3] <= 20:
                continue
            dst = px[ox3 + tx, y]
            if dst[3] < 40 or y >= 221:
                if y <= 220 and dst[3] >= 120:
                    continue
                px[ox3 + tx, y] = src
                copied += 1
    return copied > 0


# Caminhadas ancoradas pela CABEÇA: os pés vão e voltam a cada passo, então centrar neles
# joga o tronco para frente e para trás (o andar "cambaleante").
HEAD_ANCHORED_SHEETS = {"edwin/walk_down.png", "edwin/walk_side.png"}
RUN_FOOT = 20  # folhas run_*: linha do chão a 20px da base (o salto fica acima dela)
HEAD_LEAD = 3.0  # a cabeça do idle fica 3px à frente do centro da célula


def head_center_x(img: Image.Image, fx0: int, fw: int, h: int) -> float:
    """Centro horizontal dos 30px do topo da silhueta, relativo ao início do quadro."""
    alpha = img.getchannel("A").crop((fx0, 0, fx0 + fw, h))
    top = alpha.getbbox()[1]
    box = alpha.crop((0, top, fw, top + 30)).point(lambda v: 255 if v > 128 else 0).getbbox()
    return (box[0] + box[2]) * 0.5


def compute_frame_anchor(img: Image.Image, fx0: int, fw: int, h: int) -> dict:
    """Calcula âncora (ax, ay) centrada no corpo/tronco, imune a armas estendidas."""
    px = img.load()
    min_y = h
    max_y = -1
    for y in range(h):
        for x in range(fx0, fx0 + fw):
            if px[x, y][3] > 20:
                if y < min_y:
                    min_y = y
                if y > max_y:
                    max_y = y

    if max_y < min_y:
        return {"ax": 0.0, "ay": float(h)}

    body_h = max(1, max_y - min_y)
    band_y0 = min_y + int(body_h * 0.16)
    band_y1 = min_y + int(body_h * 0.94)

    col_heights = [0] * fw
    for lx in range(fw):
        gx = fx0 + lx
        cnt = 0
        for y in range(band_y0, band_y1 + 1):
            if px[gx, y][3] > 25:
                cnt += 1
        col_heights[lx] = cnt

    max_ch = max(col_heights) if col_heights else 0
    if max_ch <= 0:
        return {"ax": 0.0, "ay": float(max_y + 1)}

    threshold = max_ch * 0.44
    w_sum = 0.0
    wx_sum = 0.0
    for lx, ch in enumerate(col_heights):
        if ch > threshold:
            wt = (ch - threshold) ** 2
            w_sum += wt
            wx_sum += wt * (lx + 0.5)

    if w_sum <= 0.0:
        body_cx = fw * 0.5
    else:
        body_cx = wx_sum / w_sum

    ax = round(body_cx - fw * 0.5, 1)
    ay = float(max_y + 1)
    return {"ax": ax, "ay": ay}


def estimate_weapon_tip(img: Image.Image, fx0: int, fw: int, h: int, ax: float, ay: float) -> list:
    """Heurística para estimar ponta da arma nos frames sem override manual:
    busca o pixel opaco mais distante do centro do torso (fw*0.5 + ax, ay - 95).
    """
    px = img.load()
    ox = fw * 0.5 + ax
    torso_y = ay - 95.0
    best_d2 = -1.0
    best_pt = [0, -100]
    for y in range(h):
        for lx in range(fw):
            r, g, b, a = px[fx0 + lx, y]
            if a <= 30:
                continue
            dx = lx - ox
            dy = y - torso_y
            # Ignora extremidade traseira da cauda (abaixo da cintura e atrás do corpo)
            if dx < -35 and y > ay - 70:
                continue
            d2 = dx * dx + dy * dy
            if d2 > best_d2:
                best_d2 = d2
                best_pt = [int(round(lx - ox)), int(round(y - ay))]
    return best_pt


def is_attack_sheet(rel_path: str) -> bool:
    name = os.path.basename(rel_path).lower()
    return name.startswith("atk_") or name.startswith("attack_") or name.startswith("cast_")


def infer_cols(rel_path: str, w: int, h: int) -> int:
    name = os.path.basename(rel_path).lower()
    if "idle" in name and w <= 300:
        return 1
    if h > 0 and w >= h * 2 and w % h == 0 and (w // h) in (4, 5, 6, 8):
        return w // h
    if w >= 512 and w % 4 == 0:
        return 4
    if w <= 300:
        return 1
    return 4


def process_directory(root_dir: str, skip_halo_clean: bool = False) -> None:
    root_dir = os.path.abspath(root_dir)
    if not os.path.isdir(root_dir):
        raise SystemExit(f"Diretório não encontrado: {root_dir}")

    anchors_manifest = {}
    total_halo_px = 0
    repaired_files = []
    outliers = []

    png_files = []
    for dirpath, _, filenames in os.walk(root_dir):
        for fn in sorted(filenames):
            if fn.lower().endswith(".png"):
                png_files.append(os.path.join(dirpath, fn))
    png_files.sort()

    for full_path in png_files:
        rel = os.path.relpath(full_path, root_dir).replace("\\", "/")
        im = Image.open(full_path).convert("RGBA")
        w, h = im.size
        cols = infer_cols(rel, w, h)
        fw = w // cols

        changed = False
        if not skip_halo_clean:
            halo_cnt = clean_magenta_halos(im)
            if halo_cnt > 0:
                total_halo_px += halo_cnt
                changed = True

        if rel.endswith("sword/atk_h_side.png"):
            if repair_azlan_sword_atk_h_side(im):
                repaired_files.append(rel)
                changed = True

        if changed:
            im.save(full_path)

        overrides = AZLAN_WEAPON_TIPS.get(rel, EDWIN_CAST_TIPS.get(rel, {}))
        atk_sheet = is_attack_sheet(rel) or bool(overrides)
        frames_data = []
        for i in range(cols):
            anc = compute_frame_anchor(im, i * fw, fw, h)
            if atk_sheet:
                if i in overrides:
                    anc["tip"] = overrides[i]
                else:
                    anc["tip"] = estimate_weapon_tip(im, i * fw, fw, h, anc["ax"], anc["ay"])
            frames_data.append(anc)
            if os.path.basename(rel).startswith("run_"):
                # A folha já vem alinhada; o salto não pode ser "achatado" pela sola de cada quadro
                anc["ax"], anc["ay"] = 0.0, float(h - RUN_FOOT)
            if f"{os.path.basename(root_dir)}/{rel}" in HEAD_ANCHORED_SHEETS:
                anc["ax"] = round(head_center_x(im, i * fw, fw, h) - HEAD_LEAD - fw * 0.5, 1)
            if abs(anc["ax"]) > fw * 0.35:
                outliers.append((rel, i, anc["ax"], fw))

        anchors_manifest[rel] = {
            "cols": cols,
            "fw": fw,
            "fh": h,
            "frames": frames_data,
        }

    out_json = os.path.join(root_dir, "anim_anchors.json")
    with open(out_json, "w", encoding="utf-8") as f:
        json.dump(anchors_manifest, f, indent=2, ensure_ascii=False)

    print(f"Sheets processados: {len(png_files)}")
    print(f"Pixels de halo magenta limpos: {total_halo_px}")
    print(f"Reparos aplicados: {repaired_files}")
    print(f"Manifesto salvo em: {out_json}")

    tip_count = sum(
        1 for entry in anchors_manifest.values() for fr in entry["frames"] if "tip" in fr
    )
    print(f"Frames com ponta de arma ('tip') gravada: {tip_count}")

    if outliers:
        print("AVISO - Outliers > 35% de fw:", outliers)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Uso: python tools/normalize_spritesheets.py <diretorio_personagem> [--no-halo-clean]")
        sys.exit(1)
    skip_halo = "--no-halo-clean" in sys.argv[2:]
    process_directory(sys.argv[1], skip_halo_clean=skip_halo)
