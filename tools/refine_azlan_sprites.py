#!/usr/bin/env python3
"""
Normaliza as proporções corporais dos spritesheets do Azlan mantendo 100% a arte
pixel-art intacta (somente normalização de escala corporal quadro a quadro, sem
recorte destrutivo de máscara nem alteração de armas):
1. Lê sempre a cópia limpa de backup (idempotente).
2. Normaliza frames que encolhem ou inflam em ataques (ex.: mini-Azlan em
   spear/attack_side.png ou gigante em spear/atk_lunge_*) preservando pés no solo.
3. Sheets sem divergência (>7%) são copiados diretamente bit-a-bit do backup.
"""

import math
import shutil
from pathlib import Path
from PIL import Image

BACKUP_ROOT = Path(r"C:\Users\Vi\.gemini\antigravity\brain\f6ffa56e-5b30-4ceb-93cc-7612afdaf7b4\scratch\azlan_sprites_backup")
TARGET_ROOT = Path(r"c:\Users\Vi\Projetos\the-legends-of-lions-harp\lion-harp-game\assets\sprites\game2d\azlan")


def measure_core_scale(crop: Image.Image) -> tuple[float, int]:
    """Mede sqrt(área do núcleo anatômico: juba, pelo, calça verde, tecido vermelho)."""
    w, h = crop.size
    px = crop.load()
    cnt = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 140:
                continue
            is_mane = (r < 42 and g < 42 and b < 46)
            is_fur = (r > 105 and 55 < g < 145 and b < 90 and (r - b) > 40)
            is_pants = (g > r + 6 and g > b + 6 and r < 145 and g < 165)
            is_cloth = (r > g + 30 and r > b + 28 and r > 75)
            if is_mane or is_fur or is_pants or is_cloth:
                cnt += 1
    return math.sqrt(max(1, cnt)), cnt


def find_feet_and_cx(crop: Image.Image) -> tuple[float, int]:
    w, h = crop.size
    px = crop.load()
    max_y = -1
    xs_bot = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] >= 60 and y > max_y:
                max_y = y
    if max_y < 0:
        return w * 0.5, h
    band0 = max(0, int(max_y * 0.30))
    for y in range(band0, max_y + 1):
        for x in range(w):
            if px[x, y][3] >= 100:
                xs_bot.append(x)
    cx = float(sorted(xs_bot)[len(xs_bot) // 2]) if xs_bot else w * 0.5
    return cx, max_y + 1


def resize_rgba_crisp(img: Image.Image, scale: float) -> Image.Image:
    nw = max(1, int(round(img.width * scale)))
    nh = max(1, int(round(img.height * scale)))
    scaled = img.resize((nw, nh), Image.Resampling.LANCZOS)
    px = scaled.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = px[x, y]
            if a < 100:
                px[x, y] = (0, 0, 0, 0)
            else:
                px[x, y] = (r, g, b, 255)
    return scaled


def compute_frame_ratio(crop: Image.Image, target_body_sqrt: float, rel: str) -> float:
    cur_sqrt, _ = measure_core_scale(crop)
    ratio = target_body_sqrt / max(1.0, cur_sqrt)
    if "atk_v_down" in rel and ratio > 1.12:
        ratio = 1.0
    if "walk" in rel:
        ratio = max(0.95, min(1.12, ratio))
    else:
        ratio = max(0.84, min(1.24, ratio))
    if abs(ratio - 1.0) <= 0.07:
        ratio = 1.0
    return ratio


def place_frame_padded(crop: Image.Image, ratio: float, pad_w: int, pad_h: int) -> Image.Image:
    canvas = Image.new("RGBA", (pad_w, pad_h), (0, 0, 0, 0))
    cx, feet_y = find_feet_and_cx(crop)
    if ratio != 1.0:
        sc = resize_rgba_crisp(crop, ratio)
        _, sc_feet_y = find_feet_and_cx(sc)
        dx = int(round(pad_w * 0.5 - cx * ratio))
        dy = int(round((pad_h - 14) - sc_feet_y))
        canvas.alpha_composite(sc, (max(0, min(pad_w - sc.width, dx)), max(0, min(pad_h - sc.height, dy))))
    else:
        dx = int(round(pad_w * 0.5 - cx))
        dy = int(round((pad_h - 14) - feet_y))
        canvas.alpha_composite(crop, (max(0, min(pad_w - crop.width, dx)), max(0, min(pad_h - crop.height, dy))))
    return canvas


def main() -> None:
    if not BACKUP_ROOT.exists():
        raise SystemExit(f"Backup não encontrado em {BACKUP_ROOT}")

    ref_im = Image.open(BACKUP_ROOT / "walk_side.png").convert("RGBA")
    ref_sqrt, _ = measure_core_scale(ref_im.crop((0, 0, 160, 208)))
    target_armed_sqrt = ref_sqrt * 1.03

    copied = 0
    normalized = 0
    for rel_dir in ["sword", "axe", "spear"]:
        src_dir = BACKUP_ROOT / rel_dir
        dst_dir = TARGET_ROOT / rel_dir
        for src_p in sorted(src_dir.glob("*.png")):
            rel = f"{rel_dir}/{src_p.name}"
            im = Image.open(src_p).convert("RGBA")
            w, h = im.size
            cols = 4 if w >= 512 and w % 4 == 0 else 1
            fw = w // cols
            crops = [im.crop((i * fw, 0, (i + 1) * fw, h)) for i in range(cols)]
            ratios = [compute_frame_ratio(c, target_armed_sqrt, rel) for c in crops]

            if all(r == 1.0 for r in ratios):
                shutil.copy2(src_p, dst_dir / src_p.name)
                copied += 1
                print(f"Pristine   {rel:26s}: {w}x{h} (sem perda)")
                continue

            pad_w = max(fw * 2, 512)
            pad_h = max(h * 2, 420)
            out_frames = [place_frame_padded(c, r, pad_w, pad_h) for c, r in zip(crops, ratios)]

            min_x, min_y = pad_w, pad_h
            max_x, max_y = 0, 0
            for fr in out_frames:
                bb = fr.getbbox()
                if bb:
                    min_x = min(min_x, bb[0])
                    min_y = min(min_y, bb[1])
                    max_x = max(max_x, bb[2])
                    max_y = max(max_y, bb[3])
            cw = max(fw, ((max_x - min_x + 16 + 3) // 4) * 4)
            ch = max(208, ((max_y - min_y + 10 + 3) // 4) * 4)
            sheet = Image.new("RGBA", (cw * cols, ch), (0, 0, 0, 0))
            for i, fr in enumerate(out_frames):
                bb = fr.getbbox()
                if not bb:
                    continue
                cropped = fr.crop((min_x, min_y, max_x, max_y))
                ox = (cw - cropped.width) // 2
                oy = ch - cropped.height - 2
                sheet.alpha_composite(cropped, (i * cw + max(0, ox), max(0, oy)))
            sheet.save(dst_dir / src_p.name)
            normalized += 1
            r_str = ", ".join(f"{r:.2f}" for r in ratios)
            print(f"Normalized {rel:26s}: {w}x{h} -> {sheet.width}x{sheet.height} ratios=[{r_str}]")

    print(f"Total: {normalized} normalizados, {copied} copiados do backup intacto.")


if __name__ == "__main__":
    main()
