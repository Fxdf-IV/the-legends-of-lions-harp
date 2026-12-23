"""Generate cohesive HD-2D dark-fantasy icons for Edwin's 8 spells (48x48)
and 4 kit abilities (32x32).

Fully procedural and idempotent (8x supersampled vector/shader rasterization
with dark ink outlines, recessed obsidian-and-bronze medallions, inner glows,
and specular bevels matching DESIGN.md).

Outputs:
  lion-harp-game/assets/sprites/game2d/spell_*.png (8 files, 48x48 RGBA)
  lion-harp-game/assets/ui/icons/icon_{blink,mana_flow,shockwave,wild_surge}.png (4 files, 32x32 RGBA)
"""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance

ROOT = Path(__file__).resolve().parent.parent
SPELL_DIR = ROOT / "lion-harp-game" / "assets" / "sprites" / "game2d"
ICON_DIR = ROOT / "lion-harp-game" / "assets" / "ui" / "icons"

# DESIGN.md dark-fantasy UI tokens
OBS_DARK = (16, 20, 27)
OBS_MID = (26, 33, 43)
BRONZE_SHADOW = (64, 46, 28)
BRONZE_MID = (138, 102, 54)
BRONZE_LIGHT = (217, 173, 96)
BRONZE_SPEC = (250, 226, 166)
INK = (9, 10, 15, 255)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def lerp_col(c1: tuple[int, int, int], c2: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(lerp(c1[0], c2[0], t)),
        int(lerp(c1[1], c2[1], t)),
        int(lerp(c1[2], c2[2], t)),
    )


def octagon_points(cx: float, cy: float, r: float, chamfer: float = 0.24) -> list[tuple[float, float]]:
    d = r
    k = r * (1.0 - chamfer)
    return [
        (cx - k, cy - d),
        (cx + k, cy - d),
        (cx + d, cy - k),
        (cx + d, cy + k),
        (cx + k, cy + d),
        (cx - k, cy + d),
        (cx - d, cy + k),
        (cx - d, cy - k),
    ]


def build_medallion_base(size: int, glow_rgb: tuple[int, int, int], accent_rgb: tuple[int, int, int]) -> tuple[Image.Image, Image.Image]:
    """Return (base_medallion_rgba, inner_clip_mask_L)."""
    cx = cy = size / 2.0
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    outer_r = size * 0.482
    bevel_r = size * 0.456
    rim_in_r = size * 0.402
    inner_r = size * 0.382

    # 1. Outer crisp dark ink outline
    draw.polygon(octagon_points(cx, cy, outer_r, 0.27), fill=INK)

    # 2. Bronze frame gradient (lit top-left, shadowed bottom-right)
    frame_mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(frame_mask).polygon(octagon_points(cx, cy, bevel_r, 0.27), fill=255)
    frame_img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    fpx = frame_img.load()
    for y in range(size):
        ny = (y - cy) / bevel_r
        for x in range(size):
            nx = (x - cx) / bevel_r
            lit = max(0.0, min(1.0, 0.52 - 0.38 * nx - 0.42 * ny))
            if lit > 0.72:
                c = lerp_col(BRONZE_LIGHT, BRONZE_SPEC, (lit - 0.72) / 0.28)
            elif lit > 0.38:
                c = lerp_col(BRONZE_MID, BRONZE_LIGHT, (lit - 0.38) / 0.34)
            else:
                c = lerp_col(BRONZE_SHADOW, BRONZE_MID, lit / 0.38)
            fpx[x, y] = (c[0], c[1], c[2], 255)
    img.paste(frame_img, (0, 0), frame_mask)

    # Inner dark groove around plate
    draw.polygon(octagon_points(cx, cy, rim_in_r, 0.26), fill=(18, 15, 22, 255))

    # 3. Recessed obsidian plate with elemental radial glow
    inner_mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(inner_mask).polygon(octagon_points(cx, cy, inner_r, 0.26), fill=255)
    plate = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ppx = plate.load()
    for y in range(size):
        dy = (y - cy * 1.04) / inner_r
        for x in range(size):
            dx = (x - cx) / inner_r
            dist = math.hypot(dx, dy)
            glow = max(0.0, 1.0 - dist * 0.92) ** 1.7
            vign = max(0.0, min(1.0, dist * 0.75))
            base = lerp_col(OBS_MID, OBS_DARK, vign)
            c = lerp_col(base, glow_rgb, glow * 0.58)
            if dist < 0.35:
                c = lerp_col(c, accent_rgb, (0.35 - dist) / 0.35 * 0.22)
            ppx[x, y] = (c[0], c[1], c[2], 255)
    img.paste(plate, (0, 0), inner_mask)

    # Inner subtle metallic rim highlight line
    pts_in = octagon_points(cx, cy, inner_r, 0.26)
    draw.line(pts_in + [pts_in[0]], fill=(accent_rgb[0], accent_rgb[1], accent_rgb[2], 125), width=max(2, size // 128))

    # Corner studs seated cleanly on the flat top/bottom/left/right bronze bezels (zero plate overlap)
    stud_r = size * 0.014
    for sx, sy in [(cx, cy - size * 0.430), (cx, cy + size * 0.430), (cx - size * 0.430, cy), (cx + size * 0.430, cy)]:
        draw.ellipse((sx - stud_r - 2, sy - stud_r - 2, sx + stud_r + 2, sy + stud_r + 2), fill=(26, 18, 12, 235))
        draw.ellipse((sx - stud_r, sy - stud_r, sx + stud_r, sy + stud_r), fill=(*BRONZE_LIGHT, 255))
        draw.ellipse((sx - stud_r * 0.55, sy - stud_r * 0.55, sx + stud_r * 0.2, sy + stud_r * 0.2), fill=(*BRONZE_SPEC, 255))

    return img, inner_mask


def add_frame_rim_overlay(img: Image.Image, size: int) -> None:
    """Re-apply subtle outer bevel highlight so spell glow never bleeds over the bronze bezel."""
    cx = cy = size / 2.0
    draw = ImageDraw.Draw(img)
    pts_top = octagon_points(cx, cy, size * 0.448, 0.27)
    draw.line([pts_top[6], pts_top[7], pts_top[0], pts_top[1]], fill=(255, 238, 188, 120), width=max(2, size // 128))


def add_outline(layer: Image.Image, radius: int, color: tuple[int, int, int, int] = INK) -> Image.Image:
    """Draw a crisp dark ink silhouette outline under an RGBA sprite layer."""
    alpha = layer.getchannel("A")
    # Dilate alpha with MaxFilter (odd kernel size)
    k = radius * 2 + 1
    expanded = alpha.filter(ImageFilter.MaxFilter(k))
    outline = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    solid = Image.new("RGBA", layer.size, color)
    outline.paste(solid, (0, 0), expanded)
    outline.alpha_composite(layer)
    return outline


def add_glow(layer: Image.Image, radius: float, strength: float = 0.7, tint: tuple[int, int, int] | None = None) -> Image.Image:
    blur = layer.filter(ImageFilter.GaussianBlur(radius))
    if tint is not None:
        a = blur.getchannel("A")
        colored = Image.new("RGBA", layer.size, (*tint, 255))
        colored.putalpha(a)
        blur = colored
    if strength < 1.0:
        a = blur.getchannel("A").point(lambda p: int(p * strength))
        blur.putalpha(a)
    out = blur.copy()
    out.alpha_composite(layer)
    return out


def draw_sparkle(draw: ImageDraw.ImageDraw, x: float, y: float, r: float, fill: tuple[int, int, int, int], core: tuple[int, int, int, int] = (255, 255, 255, 255)) -> None:
    w = r * 0.28
    pts = [
        (x, y - r), (x + w, y - w),
        (x + r, y), (x + w, y + w),
        (x, y + r), (x - w, y + w),
        (x - r, y), (x - w, y - w),
    ]
    draw.polygon(pts, fill=fill)
    cr = r * 0.34
    draw.ellipse((x - cr, y - cr, x + cr, y + cr), fill=core)


def compose_spell(size: int, glow_rgb: tuple[int, int, int], accent_rgb: tuple[int, int, int], art: Image.Image, final_size: int = 48) -> Image.Image:
    base, mask = build_medallion_base(size, glow_rgb, accent_rgb)
    clipped = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    clipped.paste(art, (0, 0), mask)
    base.alpha_composite(clipped)
    add_frame_rim_overlay(base, size)
    # Sharpen gently after downsampling for crisp HD-2D readability
    small = base.resize((final_size, final_size), Image.Resampling.LANCZOS)
    # Clean crisp outer alpha on medallion edge without killing internal AA
    a = small.getchannel("A").point(lambda p: 0 if p < 24 else (255 if p > 228 else p))
    small.putalpha(a)
    small = ImageEnhance.Sharpness(small).enhance(1.18)
    return small


def cubic_bezier(p0, p1, p2, p3, steps=36):
    pts = []
    for i in range(steps + 1):
        t = i / steps
        mt = 1.0 - t
        x = mt**3 * p0[0] + 3 * mt**2 * t * p1[0] + 3 * mt * t**2 * p2[0] + t**3 * p3[0]
        y = mt**3 * p0[1] + 3 * mt**2 * t * p1[1] + 3 * mt * t**2 * p2[1] + t**3 * p3[1]
        pts.append((x, y))
    return pts


def draw_tapered_ribbon(draw: ImageDraw.ImageDraw, pts: list[tuple[float, float]], w_start: float, w_end: float, color: tuple[int, int, int, int]) -> None:
    left, right = [], []
    n = len(pts)
    for i, (x, y) in enumerate(pts):
        if i == 0:
            tx, ty = pts[1][0] - x, pts[1][1] - y
        elif i == n - 1:
            tx, ty = x - pts[-2][0], y - pts[-2][1]
        else:
            tx, ty = pts[i + 1][0] - pts[i - 1][0], pts[i + 1][1] - pts[i - 1][1]
        mag = math.hypot(tx, ty) or 1.0
        nx, ny = -ty / mag, tx / mag
        w = lerp(w_start, w_end, i / max(1, n - 1))
        left.append((x + nx * w, y + ny * w))
        right.append((x - nx * w, y - ny * w))
    draw.polygon(left + list(reversed(right)), fill=color)


# ─── 8 Edwin Spell Emblems (384x384 -> 48x48) ─────────────────────────────────

def spell_flame_dart(S: int) -> Image.Image:
    art = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)
    # Diagonal fiery dart soaring bottom-left -> top-right
    # Outer crimson flame tongues
    outer_pts = [
        (0.79 * S, 0.21 * S),  # tip
        (0.74 * S, 0.38 * S),
        (0.67 * S, 0.44 * S),
        (0.68 * S, 0.54 * S),
        (0.56 * S, 0.58 * S),
        (0.55 * S, 0.68 * S),
        (0.41 * S, 0.67 * S),
        (0.32 * S, 0.77 * S),
        (0.18 * S, 0.82 * S),  # tail tip
        (0.26 * S, 0.66 * S),
        (0.30 * S, 0.54 * S),
        (0.38 * S, 0.54 * S),
        (0.40 * S, 0.40 * S),
        (0.51 * S, 0.40 * S),
        (0.53 * S, 0.29 * S),
        (0.63 * S, 0.27 * S),
    ]
    d.polygon(outer_pts, fill=(195, 36, 16, 255))
    mid_pts = [
        (0.77 * S, 0.23 * S),
        (0.70 * S, 0.38 * S),
        (0.60 * S, 0.46 * S),
        (0.58 * S, 0.55 * S),
        (0.47 * S, 0.59 * S),
        (0.34 * S, 0.68 * S),
        (0.24 * S, 0.75 * S),
        (0.32 * S, 0.60 * S),
        (0.41 * S, 0.49 * S),
        (0.46 * S, 0.39 * S),
        (0.57 * S, 0.34 * S),
    ]
    d.polygon(mid_pts, fill=(248, 118, 24, 255))
    core_pts = [
        (0.75 * S, 0.25 * S),
        (0.66 * S, 0.38 * S),
        (0.56 * S, 0.46 * S),
        (0.45 * S, 0.56 * S),
        (0.39 * S, 0.59 * S),
        (0.44 * S, 0.47 * S),
        (0.55 * S, 0.36 * S),
    ]
    d.polygon(core_pts, fill=(255, 224, 92, 255))
    tip_pts = [
        (0.73 * S, 0.27 * S),
        (0.65 * S, 0.35 * S),
        (0.57 * S, 0.41 * S),
        (0.62 * S, 0.31 * S),
    ]
    d.polygon(tip_pts, fill=(255, 252, 225, 255))
    # Detached floating embers
    embers = [
        (0.25, 0.44, 0.028, (255, 168, 52, 255)),
        (0.36, 0.32, 0.022, (255, 120, 32, 255)),
        (0.46, 0.22, 0.018, (255, 210, 96, 255)),
        (0.55, 0.72, 0.024, (255, 130, 36, 255)),
        (0.68, 0.62, 0.020, (255, 198, 72, 255)),
        (0.74, 0.49, 0.016, (255, 108, 28, 255)),
    ]
    for ex, ey, er, col in embers:
        d.polygon([
            (ex * S + er * S, ey * S - er * S),
            (ex * S + er * 0.45 * S, ey * S + er * 0.45 * S),
            (ex * S - er * S, ey * S + er * S),
            (ex * S - er * 0.45 * S, ey * S - er * 0.45 * S),
        ], fill=col)

    outlined = add_outline(art, max(4, S // 76))
    glowed = add_glow(outlined, S * 0.028, 0.62, (255, 110, 28))
    return compose_spell(S, (148, 42, 16), (255, 168, 62), glowed)


def spell_arcane_missile(S: int) -> Image.Image:
    art = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)
    # 3 sweeping homing ribbons converging upper-right
    ribbons = [
        ((0.20 * S, 0.50 * S), (0.17 * S, 0.19 * S), (0.42 * S, 0.19 * S), (0.56 * S, 0.30 * S), (0.008 * S, 0.042 * S)),
        ((0.26 * S, 0.68 * S), (0.40 * S, 0.38 * S), (0.58 * S, 0.42 * S), (0.76 * S, 0.47 * S), (0.009 * S, 0.046 * S)),
        ((0.24 * S, 0.80 * S), (0.44 * S, 0.84 * S), (0.60 * S, 0.72 * S), (0.66 * S, 0.62 * S), (0.008 * S, 0.040 * S)),
    ]
    for p0, p1, p2, p3, (ws, we) in ribbons:
        pts = cubic_bezier(p0, p1, p2, p3, 36)
        draw_tapered_ribbon(d, pts, ws * 1.1, we * 1.25, (112, 34, 212, 255))
        draw_tapered_ribbon(d, pts, ws * 0.65, we * 0.82, (192, 92, 255, 255))
        draw_tapered_ribbon(d, pts, ws * 0.30, we * 0.40, (250, 232, 255, 255))
        # Arrowhead chevron flare at tip
        hx, hy = p3
        tx, ty = p3[0] - pts[-4][0], p3[1] - pts[-4][1]
        m = math.hypot(tx, ty) or 1.0
        tx, ty = tx / m, ty / m
        nx, ny = -ty, tx
        r = we * 1.65
        head = [
            (hx + tx * r * 1.05, hy + ty * r * 1.05),
            (hx - tx * r * 0.4 + nx * r * 0.92, hy - ty * r * 0.4 + ny * r * 0.92),
            (hx - tx * r * 0.1, hy - ty * r * 0.1),
            (hx - tx * r * 0.4 - nx * r * 0.92, hy - ty * r * 0.4 - ny * r * 0.92),
        ]
        d.polygon(head, fill=(148, 56, 245, 255))
        d.ellipse((hx - we * 0.88, hy - we * 0.88, hx + we * 0.88, hy + we * 0.88), fill=(252, 238, 255, 255))

    # Sparkling motes
    for sx, sy, sr in [(0.34, 0.39, 0.042), (0.68, 0.25, 0.036), (0.45, 0.64, 0.034), (0.76, 0.72, 0.028)]:
        draw_sparkle(d, sx * S, sy * S, sr * S, (226, 156, 255, 255))

    outlined = add_outline(art, max(4, S // 78), (22, 8, 42, 255))
    glowed = add_glow(outlined, S * 0.028, 0.66, (172, 86, 255))
    return compose_spell(S, (86, 34, 152), (196, 128, 255), glowed)


def spell_chromatic_orb(S: int) -> Image.Image:
    cx = cy = S / 2.0
    r = S * 0.285
    orb = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    px = orb.load()
    # Rich swirling prismatic yin-yang vortex sphere
    palette = [
        (255, 64, 118),   # coral/magenta
        (255, 166, 48),   # amber
        (255, 240, 96),   # gold
        (72, 232, 134),   # emerald
        (56, 214, 255),   # cyan
        (116, 92, 255),   # indigo-violet
        (218, 72, 255),   # magenta
    ]
    for y in range(S):
        dy = (y - cy) / r
        for x in range(S):
            dx = (x - cx) / r
            dist = math.hypot(dx, dy)
            if dist > 1.0:
                continue
            ang = math.atan2(dy, dx)
            swirl = ang + dist * 3.1 + 0.55 * math.sin(dist * 4.5 - ang)
            t = (swirl / (2.0 * math.pi)) % 1.0
            idx_f = t * len(palette)
            i0 = int(idx_f) % len(palette)
            i1 = (i0 + 1) % len(palette)
            c = lerp_col(palette[i0], palette[i1], idx_f - int(idx_f))
            # Spherical shading + Fresnel rim + crisp specular highlight
            z = math.sqrt(max(0.0, 1.0 - dist * dist))
            l_dot = max(0.0, -0.45 * dx - 0.55 * dy + 0.70 * z)
            shade = 0.55 + 0.58 * l_dot
            c = (
                int(min(255, c[0] * shade)),
                int(min(255, c[1] * shade)),
                int(min(255, c[2] * shade)),
            )
            # Soft glowing core near center
            if dist < 0.34:
                c = lerp_col(c, (255, 252, 248), (0.34 - dist) / 0.34 * 0.55)
            # Bright curved highlight upper-left
            spec_d = math.hypot(dx + 0.36, dy + 0.38)
            if spec_d < 0.28:
                c = lerp_col(c, (255, 255, 255), ((0.28 - spec_d) / 0.28) ** 1.6 * 0.92)
            # Rim glow near edge
            if dist > 0.80:
                rim = (dist - 0.80) / 0.20
                c = lerp_col(c, (255, 232, 255), rim * 0.36)
            px[x, y] = (c[0], c[1], c[2], 255)

    d = ImageDraw.Draw(orb)
    # Outer glass ring
    d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=(28, 12, 42, 255), width=max(5, S // 58))
    d.arc((cx - r * 0.86, cy - r * 0.86, cx + r * 0.86, cy + r * 0.86), 205, 278, fill=(255, 255, 255, 225), width=max(4, S // 54))
    # 4 prismatic twinkling stars outside orb
    draw_sparkle(d, 0.21 * S, 0.24 * S, 0.068 * S, (255, 118, 222, 255))
    draw_sparkle(d, 0.78 * S, 0.25 * S, 0.060 * S, (98, 245, 212, 255))
    draw_sparkle(d, 0.76 * S, 0.77 * S, 0.066 * S, (255, 196, 86, 255))
    draw_sparkle(d, 0.23 * S, 0.74 * S, 0.048 * S, (120, 206, 255, 255))

    outlined = add_outline(orb, max(3, S // 96))
    glowed = add_glow(outlined, S * 0.032, 0.65, (215, 125, 255))
    return compose_spell(S, (108, 48, 148), (226, 178, 255), glowed)


def spell_glacial_ray(S: int) -> Image.Image:
    art = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)
    # Sharp diagonal faceted glacial lance bottom-left -> top-right
    # Side crystal icicle spurs
    spurs = [
        [(0.43 * S, 0.49 * S), (0.31 * S, 0.34 * S), (0.39 * S, 0.33 * S), (0.50 * S, 0.44 * S)],
        [(0.52 * S, 0.56 * S), (0.68 * S, 0.56 * S), (0.66 * S, 0.49 * S), (0.56 * S, 0.48 * S)],
        [(0.34 * S, 0.60 * S), (0.27 * S, 0.51 * S), (0.35 * S, 0.52 * S)],
        [(0.44 * S, 0.68 * S), (0.56 * S, 0.70 * S), (0.52 * S, 0.62 * S)],
    ]
    for sp in spurs:
        d.polygon(sp, fill=(38, 148, 206, 255))
        d.polygon([sp[0], sp[1], sp[2]], fill=(142, 236, 255, 255))

    # Main lance dark-side lower facet
    d.polygon([
        (0.19 * S, 0.81 * S),
        (0.82 * S, 0.18 * S),
        (0.56 * S, 0.59 * S),
        (0.37 * S, 0.74 * S),
    ], fill=(28, 134, 198, 255))
    # Main lance bright-side upper facet
    d.polygon([
        (0.19 * S, 0.81 * S),
        (0.82 * S, 0.18 * S),
        (0.41 * S, 0.43 * S),
        (0.26 * S, 0.63 * S),
    ], fill=(122, 228, 255, 255))
    # Central razor spine highlight
    d.polygon([
        (0.23 * S, 0.77 * S),
        (0.80 * S, 0.20 * S),
        (0.53 * S, 0.50 * S),
        (0.45 * S, 0.51 * S),
    ], fill=(235, 252, 255, 255))
    # Thin diagonal beam streak behind tail
    d.line([(0.16 * S, 0.84 * S), (0.76 * S, 0.24 * S)], fill=(255, 255, 255, 235), width=max(4, S // 72))
    # Diamond frost shards
    for fx, fy, fr in [(0.24, 0.30, 0.032), (0.64, 0.76, 0.028), (0.72, 0.40, 0.024), (0.48, 0.24, 0.022), (0.31, 0.78, 0.020)]:
        d.polygon([
            (fx * S, fy * S - fr * S),
            (fx * S + fr * 0.72 * S, fy * S),
            (fx * S, fy * S + fr * S),
            (fx * S - fr * 0.72 * S, fy * S),
        ], fill=(176, 246, 255, 255))
    draw_sparkle(d, 0.79 * S, 0.21 * S, 0.056 * S, (165, 242, 255, 255))

    outlined = add_outline(art, max(4, S // 78), (10, 26, 48, 255))
    glowed = add_glow(outlined, S * 0.026, 0.62, (92, 218, 255))
    return compose_spell(S, (24, 96, 148), (135, 232, 255), glowed)


def spell_ember_cone(S: int) -> Image.Image:
    """Bold sweeping roaring cone of fire erupting from a glowing rune origin — zero spaghetti, zero cropped corners."""
    art = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)
    ox, oy = 0.20 * S, 0.72 * S

    # Layer 1: Solid continuous crimson flame cone silhouette with scalloped roaring outer tips
    outer_poly = [
        (0.16 * S, 0.67 * S),
        (0.28 * S, 0.45 * S),
        (0.41 * S, 0.27 * S),
        (0.51 * S, 0.19 * S),  # upper flame tip 1
        (0.51 * S, 0.29 * S),
        (0.64 * S, 0.20 * S),  # flame tip 2
        (0.63 * S, 0.34 * S),
        (0.76 * S, 0.27 * S),  # flame tip 3
        (0.73 * S, 0.42 * S),
        (0.84 * S, 0.41 * S),  # flame tip 4
        (0.74 * S, 0.53 * S),
        (0.84 * S, 0.57 * S),  # flame tip 5
        (0.71 * S, 0.65 * S),
        (0.77 * S, 0.74 * S),  # lower flame tip 6
        (0.57 * S, 0.76 * S),
        (0.38 * S, 0.79 * S),
        (0.22 * S, 0.78 * S),
    ]
    d.polygon(outer_poly, fill=(184, 30, 12, 255))

    # Layer 2: Blazing continuous orange body following cone curvature
    orange_poly = [
        (0.18 * S, 0.69 * S),
        (0.33 * S, 0.47 * S),
        (0.49 * S, 0.30 * S),
        (0.51 * S, 0.37 * S),
        (0.65 * S, 0.29 * S),
        (0.61 * S, 0.42 * S),
        (0.75 * S, 0.42 * S),
        (0.66 * S, 0.53 * S),
        (0.74 * S, 0.58 * S),
        (0.60 * S, 0.65 * S),
        (0.64 * S, 0.71 * S),
        (0.41 * S, 0.75 * S),
        (0.23 * S, 0.76 * S),
    ]
    d.polygon(orange_poly, fill=(248, 110, 18, 255))

    # Layer 3: Swirling inner yellow-gold flame streaks radiating inside the cone volume
    gold_poly = [
        (0.20 * S, 0.71 * S),
        (0.36 * S, 0.52 * S),
        (0.52 * S, 0.38 * S),
        (0.50 * S, 0.46 * S),
        (0.64 * S, 0.43 * S),
        (0.56 * S, 0.54 * S),
        (0.63 * S, 0.60 * S),
        (0.44 * S, 0.66 * S),
        (0.24 * S, 0.74 * S),
    ]
    d.polygon(gold_poly, fill=(255, 212, 72, 255))

    # Layer 4: Incandescent white-hot blast core at origin
    core_poly = [
        (0.21 * S, 0.71 * S),
        (0.37 * S, 0.57 * S),
        (0.48 * S, 0.51 * S),
        (0.43 * S, 0.61 * S),
        (0.25 * S, 0.73 * S),
    ]
    d.polygon(core_poly, fill=(255, 250, 210, 255))
    d.ellipse((ox - 0.068 * S, oy - 0.068 * S, ox + 0.068 * S, oy + 0.068 * S), fill=(255, 240, 150, 255))
    d.ellipse((ox - 0.042 * S, oy - 0.042 * S, ox + 0.042 * S, oy + 0.042 * S), fill=(255, 255, 245, 255))

    # Sharp flying ember sparks beyond the scalloped tips
    for ex, ey, er in [(0.42, 0.19, 0.020), (0.76, 0.21, 0.022), (0.82, 0.35, 0.017), (0.82, 0.68, 0.018), (0.29, 0.32, 0.016)]:
        d.polygon([(ex * S + er * S, ey * S - er * S), (ex * S + er * 0.4 * S, ey * S + er * 0.4 * S), (ex * S - er * S, ey * S + er * S), (ex * S - er * 0.4 * S, ey * S - er * 0.4 * S)], fill=(255, 206, 86, 255))

    outlined = add_outline(art, max(4, S // 78), (22, 7, 5, 255))
    glowed = add_glow(outlined, S * 0.026, 0.62, (255, 108, 22))
    return compose_spell(S, (152, 46, 14), (255, 152, 54), glowed)


def spell_arcane_bonfire(S: int) -> Image.Image:
    art = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)
    cx = 0.50 * S
    ry = 0.74 * S
    # Ritual perspective rune ring at base
    d.ellipse((0.20 * S, ry - 0.072 * S, 0.80 * S, ry + 0.072 * S), fill=(102, 36, 156, 220), outline=(252, 186, 86, 255), width=max(5, S // 56))
    d.ellipse((0.26 * S, ry - 0.046 * S, 0.74 * S, ry + 0.046 * S), fill=(178, 82, 232, 210), outline=(255, 226, 140, 210), width=max(2, S // 128))
    for i in range(6):
        a = i * math.pi / 3.0 + 0.25
        tx = cx + math.cos(a) * 0.26 * S
        ty = ry + math.sin(a) * 0.056 * S
        d.ellipse((tx - 0.012 * S, ty - 0.010 * S, tx + 0.012 * S, ty + 0.010 * S), fill=(255, 240, 178, 255))

    # Smooth billowing S-curved flame tongues via tapered Bezier ribbons
    def flame_tongue(p0, p1, p2, p3, w0, col):
        pts = cubic_bezier((p0[0] * S, p0[1] * S), (p1[0] * S, p1[1] * S), (p2[0] * S, p2[1] * S), (p3[0] * S, p3[1] * S), 30)
        draw_tapered_ribbon(d, pts, w0 * S, 2.0, col)

    # Outer violet tongues (left, center tall S-curve, right)
    flame_tongue((0.40, 0.74), (0.20, 0.62), (0.25, 0.44), (0.36, 0.30), 0.105, (132, 38, 208, 255))
    flame_tongue((0.50, 0.76), (0.32, 0.56), (0.66, 0.40), (0.48, 0.16), 0.150, (148, 44, 222, 255))
    flame_tongue((0.60, 0.74), (0.78, 0.60), (0.74, 0.42), (0.65, 0.28), 0.100, (132, 38, 208, 255))
    # Mid magenta-violet tongues
    flame_tongue((0.43, 0.74), (0.28, 0.61), (0.34, 0.46), (0.39, 0.37), 0.068, (214, 96, 248, 255))
    flame_tongue((0.50, 0.75), (0.37, 0.58), (0.62, 0.43), (0.49, 0.23), 0.106, (218, 102, 252, 255))
    flame_tongue((0.58, 0.74), (0.70, 0.60), (0.68, 0.47), (0.62, 0.36), 0.066, (214, 96, 248, 255))
    # Golden core flame
    flame_tongue((0.50, 0.74), (0.40, 0.60), (0.58, 0.49), (0.50, 0.34), 0.078, (255, 202, 74, 255))
    flame_tongue((0.50, 0.74), (0.45, 0.64), (0.54, 0.56), (0.50, 0.47), 0.048, (255, 252, 222, 255))

    # Rising violet-gold wisps
    for wx, wy, wr in [(0.31, 0.24, 0.022), (0.64, 0.20, 0.020), (0.75, 0.42, 0.017)]:
        d.polygon([(wx * S, wy * S - wr * 1.4 * S), (wx * S + wr * S, wy * S), (wx * S, wy * S + wr * S), (wx * S - wr * S, wy * S)], fill=(255, 208, 98, 255))

    outlined = add_outline(art, max(4, S // 78), (22, 8, 36, 255))
    glowed = add_glow(outlined, S * 0.026, 0.62, (192, 92, 255))
    return compose_spell(S, (106, 36, 134), (252, 186, 86), glowed)


def spell_galvanic_touch(S: int) -> Image.Image:
    art = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)

    def draw_sharp_bolt(pts_norm):
        pts = [(x * S, y * S) for x, y in pts_norm]
        draw_tapered_ribbon(d, pts, 0.026 * S, 0.004 * S, (98, 68, 255, 255))
        draw_tapered_ribbon(d, pts, 0.015 * S, 0.003 * S, (118, 232, 255, 255))
        draw_tapered_ribbon(d, pts, 0.007 * S, 0.0015 * S, (250, 255, 255, 255))

    # Tapered razor-sharp lightning bolts shooting outward from all five fingertips + wrist side arcs
    bolts = [
        [(0.32, 0.45), (0.24, 0.36), (0.28, 0.31), (0.18, 0.19)],
        [(0.41, 0.39), (0.37, 0.28), (0.43, 0.24), (0.41, 0.15)],
        [(0.50, 0.36), (0.56, 0.26), (0.52, 0.22), (0.60, 0.14)],
        [(0.59, 0.42), (0.69, 0.33), (0.66, 0.27), (0.80, 0.20)],
        [(0.70, 0.59), (0.78, 0.51), (0.75, 0.46), (0.84, 0.41)],
        [(0.34, 0.65), (0.22, 0.60), (0.26, 0.54), (0.16, 0.49)],
        [(0.64, 0.72), (0.75, 0.71), (0.72, 0.66), (0.82, 0.66)],
    ]
    for bolt in bolts:
        draw_sharp_bolt(bolt)

    # Sculpted open arcane hand with dark armored cuff fade
    d.polygon([
        (0.41 * S, 0.83 * S), (0.39 * S, 0.71 * S), (0.57 * S, 0.71 * S), (0.55 * S, 0.83 * S)
    ], fill=(64, 52, 168, 255))
    d.polygon([
        (0.36 * S, 0.64 * S), (0.35 * S, 0.53 * S), (0.48 * S, 0.50 * S), (0.60 * S, 0.56 * S), (0.59 * S, 0.72 * S), (0.39 * S, 0.72 * S)
    ], fill=(96, 86, 224, 255))
    # 5 spread fingers with natural taper toward illuminated tips
    fingers = [
        ((0.37, 0.58), (0.31, 0.44), 0.028, 0.017),
        ((0.42, 0.54), (0.40, 0.38), 0.030, 0.018),
        ((0.48, 0.53), (0.50, 0.35), 0.032, 0.019),
        ((0.54, 0.55), (0.60, 0.40), 0.030, 0.018),
        ((0.58, 0.66), (0.71, 0.58), 0.033, 0.020),
    ]
    for (x0, y0), (x1, y1), ws, we in fingers:
        pts = [(x0 * S, y0 * S), (x1 * S, y1 * S)]
        draw_tapered_ribbon(d, pts, ws * S, we * S, (112, 102, 240, 255))
        r = we * S * 1.15
        d.ellipse((x1 * S - r, y1 * S - r, x1 * S + r, y1 * S + r), fill=(168, 238, 255, 255))
    # Glowing cyan electric core in palm
    d.ellipse((0.41 * S, 0.57 * S, 0.56 * S, 0.72 * S), fill=(104, 228, 255, 255))
    draw_sparkle(d, 0.485 * S, 0.645 * S, 0.092 * S, (255, 255, 255, 255))

    outlined = add_outline(art, max(4, S // 78), (12, 10, 38, 255))
    glowed = add_glow(outlined, S * 0.025, 0.64, (92, 212, 255))
    return compose_spell(S, (42, 74, 158), (126, 224, 255), glowed)


def spell_chill_touch(S: int) -> Image.Image:
    art = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)

    # Wispy rising spectral emerald-cyan soul flames (soft curved tongues, NOT a diamond shield!)
    def wisp(p0, p1, p2, p3, w0, col):
        pts = cubic_bezier((p0[0] * S, p0[1] * S), (p1[0] * S, p1[1] * S), (p2[0] * S, p2[1] * S), (p3[0] * S, p3[1] * S), 28)
        draw_tapered_ribbon(d, pts, w0 * S, 2.0, col)

    wisp((0.36, 0.72), (0.18, 0.56), (0.24, 0.36), (0.31, 0.22), 0.068, (36, 204, 178, 210))
    wisp((0.46, 0.76), (0.34, 0.52), (0.44, 0.32), (0.42, 0.14), 0.082, (48, 224, 194, 215))
    wisp((0.55, 0.75), (0.58, 0.50), (0.52, 0.30), (0.58, 0.15), 0.078, (36, 204, 178, 210))
    wisp((0.63, 0.70), (0.78, 0.52), (0.72, 0.34), (0.76, 0.22), 0.062, (56, 232, 204, 200))
    wisp((0.50, 0.80), (0.48, 0.66), (0.52, 0.56), (0.50, 0.44), 0.095, (32, 168, 152, 225))

    # Skeletal teal-bone claw (anatomical metacarpal fan + crisp bone joints + sharp curved nails)
    bone_fill = (182, 248, 232, 255)
    bone_shade = (58, 134, 128, 255)
    joint_col = (18, 44, 48, 255)

    def draw_bone(p0, p1, w):
        d.line([(p0[0] * S, p0[1] * S), (p1[0] * S, p1[1] * S)], fill=joint_col, width=int((w + 0.022) * S))
        d.line([(p0[0] * S, p0[1] * S), (p1[0] * S, p1[1] * S)], fill=bone_shade, width=int(w * S))
        # Knuckle caps
        for px0, py0 in (p0, p1):
            kr = (w * 0.58) * S
            d.ellipse((px0 * S - kr, py0 * S - kr, px0 * S + kr, py0 * S + kr), fill=bone_shade, outline=joint_col, width=max(2, S // 128))
        mx0, my0 = lerp(p0[0], p1[0], 0.14), lerp(p0[1], p1[1], 0.14)
        mx1, my1 = lerp(p0[0], p1[0], 0.86), lerp(p0[1], p1[1], 0.86)
        d.line([(mx0 * S - 0.004 * S, my0 * S), (mx1 * S - 0.004 * S, my1 * S)], fill=bone_fill, width=max(3, int(w * 0.44 * S)))

    # Forearm radius + ulna
    draw_bone((0.46, 0.84), (0.45, 0.69), 0.036)
    draw_bone((0.55, 0.84), (0.54, 0.69), 0.032)
    # Tapered carpal/palm bone cluster (polygon instead of rectangle)
    d.polygon([
        (0.41 * S, 0.70 * S), (0.37 * S, 0.58 * S), (0.50 * S, 0.54 * S), (0.62 * S, 0.58 * S), (0.58 * S, 0.70 * S)
    ], fill=bone_shade, outline=joint_col, width=max(4, S // 80))
    # Subtle dark hollow sockets between metacarpals
    for sx, sy in [(0.44, 0.62), (0.50, 0.61), (0.56, 0.62)]:
        d.ellipse((sx * S - 0.015 * S, sy * S - 0.025 * S, sx * S + 0.015 * S, sy * S + 0.025 * S), fill=(20, 56, 58, 235))

    claw_chains = [
        [(0.38, 0.60), (0.28, 0.51), (0.27, 0.40), (0.34, 0.34)],
        [(0.41, 0.57), (0.37, 0.43), (0.36, 0.31), (0.41, 0.23)],
        [(0.49, 0.55), (0.49, 0.40), (0.49, 0.27), (0.53, 0.19)],
        [(0.55, 0.56), (0.60, 0.42), (0.61, 0.30), (0.58, 0.22)],
        [(0.60, 0.60), (0.69, 0.49), (0.71, 0.38), (0.66, 0.33)],
    ]
    for chain in claw_chains:
        for i in range(len(chain) - 1):
            w = 0.036 - i * 0.008
            draw_bone(chain[i], chain[i + 1], w)
        # Hooked claw tip
        tx, ty = chain[-1]
        d.polygon([(tx * S - 0.012 * S, ty * S), (tx * S + 0.012 * S, ty * S), (tx * S + 0.004 * S, ty * S - 0.028 * S)], fill=(226, 255, 248, 255))

    # Drifting cold soul embers
    for mx, my, mr in [(0.22, 0.32, 0.020), (0.78, 0.30, 0.020), (0.34, 0.17, 0.016)]:
        d.ellipse((mx * S - mr * S, my * S - mr * S, mx * S + mr * S, my * S + mr * S), fill=(182, 255, 240, 255))

    outlined = add_outline(art, max(4, S // 78), (8, 22, 24, 255))
    glowed = add_glow(outlined, S * 0.024, 0.58, (62, 242, 206))
    return compose_spell(S, (22, 108, 96), (96, 242, 208), glowed)


# ─── 4 Edwin Kit Ability Icons (256x256 -> 32x32) ─────────────────────────────

def finalize_kit_icon(art: Image.Image, size: int = 32) -> Image.Image:
    small = art.resize((size, size), Image.Resampling.LANCZOS)
    a = small.getchannel("A").point(lambda p: 0 if p < 28 else (255 if p > 218 else p))
    small.putalpha(a)
    small = ImageEnhance.Sharpness(small).enhance(1.30)
    return small


def icon_blink(S: int) -> Image.Image:
    """Hooded mage dash-afterimage splitting through a glowing violet spatial rift."""
    art = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)
    # Tapered cyan motion streaks trailing behind the ghost mage
    for y_frac, x0, x1, w in [(0.34, 0.10, 0.31, 0.024), (0.52, 0.07, 0.34, 0.028), (0.69, 0.12, 0.32, 0.022)]:
        draw_tapered_ribbon(d, [(x0 * S, y_frac * S), (x1 * S, y_frac * S)], 2.0, w * S, (124, 236, 255, 235))

    # Left ghost afterimage (sculpted hooded wizard cape leaning right)
    d.polygon([
        (0.21 * S, 0.27 * S), (0.31 * S, 0.17 * S), (0.42 * S, 0.28 * S), (0.39 * S, 0.41 * S), (0.24 * S, 0.40 * S)
    ], fill=(122, 68, 224, 220))
    d.polygon([
        (0.25 * S, 0.39 * S), (0.41 * S, 0.42 * S), (0.44 * S, 0.61 * S), (0.37 * S, 0.80 * S),
        (0.25 * S, 0.77 * S), (0.16 * S, 0.81 * S), (0.21 * S, 0.56 * S),
    ], fill=(82, 42, 168, 215))

    # Glowing tilted vertical spatial rift tear down the center
    rift_outer = [
        (0.56 * S, 0.09 * S), (0.66 * S, 0.34 * S), (0.60 * S, 0.52 * S),
        (0.65 * S, 0.72 * S), (0.48 * S, 0.91 * S), (0.40 * S, 0.67 * S),
        (0.46 * S, 0.49 * S), (0.42 * S, 0.30 * S),
    ]
    d.polygon(rift_outer, fill=(152, 56, 255, 255))
    rift_mid = [
        (0.55 * S, 0.15 * S), (0.61 * S, 0.36 * S), (0.56 * S, 0.51 * S),
        (0.60 * S, 0.70 * S), (0.49 * S, 0.85 * S), (0.45 * S, 0.66 * S),
        (0.50 * S, 0.49 * S), (0.47 * S, 0.33 * S),
    ]
    d.polygon(rift_mid, fill=(108, 236, 255, 255))
    d.polygon([
        (0.55 * S, 0.23 * S), (0.57 * S, 0.50 * S), (0.50 * S, 0.77 * S), (0.49 * S, 0.50 * S)
    ], fill=(255, 255, 255, 255))

    # Right emerging hooded mage silhouette (dynamic forward lunge!)
    d.polygon([
        (0.61 * S, 0.28 * S), (0.71 * S, 0.17 * S), (0.85 * S, 0.29 * S), (0.81 * S, 0.43 * S), (0.65 * S, 0.41 * S)
    ], fill=(224, 152, 255, 255))
    # Shadow face opening under hood with glowing arcane eye
    d.polygon([
        (0.71 * S, 0.29 * S), (0.81 * S, 0.32 * S), (0.79 * S, 0.41 * S), (0.69 * S, 0.39 * S)
    ], fill=(32, 14, 52, 255))
    d.ellipse((0.73 * S, 0.33 * S, 0.79 * S, 0.38 * S), fill=(255, 252, 198, 255))
    # Flowing cloak lunging forward with flared cape hem
    d.polygon([
        (0.64 * S, 0.41 * S), (0.82 * S, 0.43 * S), (0.89 * S, 0.63 * S),
        (0.84 * S, 0.81 * S), (0.71 * S, 0.75 * S), (0.59 * S, 0.82 * S), (0.61 * S, 0.56 * S),
    ], fill=(172, 92, 248, 255))
    # Gold collar trim
    d.line([(0.64 * S, 0.42 * S), (0.81 * S, 0.44 * S)], fill=(255, 214, 108, 255), width=max(5, S // 44))
    draw_sparkle(d, 0.86 * S, 0.18 * S, 0.08 * S, (168, 248, 255, 255))

    outlined = add_outline(art, max(5, S // 40), (10, 8, 22, 255))
    glowed = add_glow(outlined, S * 0.016, 0.42, (148, 92, 255))
    return finalize_kit_icon(glowed, 32)


def icon_mana_flow(S: int) -> Image.Image:
    """Swirling arcane vortex ring with 4 bright orbiting mana crystals."""
    art = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)
    cx = cy = S / 2.0

    # Swirling vortex ring arcs (3 layered sweeping bands)
    for start_deg, col, width_f in [
        (0, (142, 62, 255, 255), 0.115),
        (120, (72, 212, 255, 255), 0.115),
        (240, (208, 108, 255, 255), 0.115),
    ]:
        pts = []
        for i in range(28):
            t = i / 27.0
            a = math.radians(start_deg + t * 145.0)
            rad = S * (0.34 - t * 0.085)
            pts.append((cx + math.cos(a) * rad, cy + math.sin(a) * rad))
        draw_tapered_ribbon(d, pts, S * width_f * 0.22, S * width_f * 0.72, col)
        draw_tapered_ribbon(d, pts, S * width_f * 0.08, S * width_f * 0.30, (242, 248, 255, 235))

    # Central glowing mana well
    d.ellipse((cx - 0.16 * S, cy - 0.16 * S, cx + 0.16 * S, cy + 0.16 * S), fill=(116, 48, 230, 255))
    d.ellipse((cx - 0.105 * S, cy - 0.105 * S, cx + 0.105 * S, cy + 0.105 * S), fill=(132, 238, 255, 255))
    d.ellipse((cx - 0.055 * S, cy - 0.055 * S, cx + 0.055 * S, cy + 0.055 * S), fill=(255, 255, 255, 255))

    # 4 crisp faceted orbiting mana crystals (NW, NE, SE, SW)
    for ang_deg, c_hi, c_lo in [
        (45, (148, 248, 255), (42, 146, 224)),
        (135, (238, 168, 255), (128, 52, 212)),
        (225, (148, 248, 255), (42, 146, 224)),
        (315, (255, 226, 128), (198, 118, 36)),
    ]:
        a = math.radians(ang_deg)
        mx = cx + math.cos(a) * 0.36 * S
        my = cy + math.sin(a) * 0.36 * S
        cr = 0.095 * S
        d.polygon([(mx, my - cr * 1.15), (mx + cr * 0.78, my), (mx, my + cr * 1.15), (mx - cr * 0.78, my)], fill=(*c_lo, 255), outline=(14, 10, 28, 255), width=max(4, S // 58))
        d.polygon([(mx, my - cr * 1.05), (mx + cr * 0.65, my), (mx, my), (mx - cr * 0.65, my)], fill=(*c_hi, 255))
        d.ellipse((mx - cr * 0.25, my - cr * 0.45, mx + cr * 0.12, my - cr * 0.08), fill=(255, 255, 255, 255))

    outlined = add_outline(art, max(5, S // 40), (10, 8, 22, 255))
    glowed = add_glow(outlined, S * 0.020, 0.50, (124, 188, 255))
    return finalize_kit_icon(glowed, 32)


def icon_shockwave(S: int) -> Image.Image:
    """Expanding concentric cyan/violet runic shockwave burst from a bright core."""
    art = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)
    cx = cy = S / 2.0

    # Jagged outer violet-cyan shockwave burst polygon
    outer_pts = []
    for i in range(16):
        a = i * math.pi / 8.0
        r = S * (0.43 if i % 2 == 0 else 0.33)
        outer_pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    d.polygon(outer_pts, fill=(116, 48, 232, 255))

    # Outer crisp cyan expanding ring
    ring_r = 0.32 * S
    d.ellipse((cx - ring_r, cy - ring_r, cx + ring_r, cy + ring_r), fill=(36, 18, 72, 255), outline=(92, 232, 255, 255), width=max(10, S // 18))

    # Middle violet-white wave ring
    ring2 = 0.21 * S
    d.ellipse((cx - ring2, cy - ring2, cx + ring2, cy + ring2), outline=(222, 138, 255, 255), width=max(7, S // 26))

    # Cardinal directional burst chevrons
    for ang_deg in (0, 90, 180, 270):
        a = math.radians(ang_deg)
        tx, ty = math.cos(a), math.sin(a)
        nx, ny = -ty, tx
        tip = (cx + tx * 0.45 * S, cy + ty * 0.45 * S)
        bl = (cx + tx * 0.28 * S + nx * 0.08 * S, cy + ty * 0.28 * S + ny * 0.08 * S)
        br = (cx + tx * 0.28 * S - nx * 0.08 * S, cy + ty * 0.28 * S - ny * 0.08 * S)
        d.polygon([tip, bl, br], fill=(168, 248, 255, 255))

    # Blazing white-gold core star
    draw_sparkle(d, cx, cy, 0.19 * S, (255, 224, 118, 255), (255, 255, 255, 255))

    outlined = add_outline(art, max(6, S // 34), (10, 8, 22, 255))
    glowed = add_glow(outlined, S * 0.022, 0.55, (108, 212, 255))
    return finalize_kit_icon(glowed, 32)


def icon_wild_surge(S: int) -> Image.Image:
    """Chaotic multi-colored prismatic star / fully faceted d20 wild surge glyph."""
    art = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)
    cx = cy = S / 2.0

    # Radiating prismatic chaos rays (kept inside safe margin so tips stay razor-sharp at 32x32)
    ray_colors = [
        (255, 198, 72, 255),
        (108, 238, 255, 255),
        (255, 98, 128, 255),
        (192, 98, 255, 255),
    ]
    for i in range(8):
        a = i * math.pi / 4.0 - math.pi / 2.0
        tx, ty = math.cos(a), math.sin(a)
        nx, ny = -ty, tx
        length = 0.425 if i % 2 == 0 else 0.375
        w = 0.068 if i % 2 == 0 else 0.052
        d.polygon([
            (cx + tx * length * S, cy + ty * length * S),
            (cx + nx * w * S, cy + ny * w * S),
            (cx - nx * w * S, cy - ny * w * S),
        ], fill=ray_colors[i % 4])

    # Hexagonal faceted d20 crystal — zero dark gaps! Full 9-facet jewel mesh
    R = 0.295 * S
    hex_pts = [(cx + math.cos(math.radians(-90 + i * 60)) * R, cy + math.sin(math.radians(-90 + i * 60)) * R) for i in range(6)]
    ri = 0.165 * S
    tri = [(cx + math.cos(math.radians(-90 + i * 120)) * ri, cy + math.sin(math.radians(-90 + i * 120)) * ri) for i in range(3)]
    edge_col = (28, 14, 42, 255)
    ew = max(4, S // 58)

    # 3 corner-pointing facets connecting hex[2k] -> tri[k] and neighbors (100% tiling!)
    # Facets filling the ring between hex_pts[0..5] and tri[0..2]:
    ring_facets = [
        ([hex_pts[0], hex_pts[1], tri[0]], (255, 206, 74, 255)),   # gold
        ([hex_pts[1], tri[1], tri[0]],     (255, 118, 128, 255)),  # coral
        ([hex_pts[1], hex_pts[2], tri[1]], (232, 82, 168, 255)),   # rose-magenta
        ([hex_pts[2], hex_pts[3], tri[1]], (168, 78, 255, 255)),   # violet
        ([hex_pts[3], tri[2], tri[1]],     (92, 122, 255, 255)),   # indigo
        ([hex_pts[3], hex_pts[4], tri[2]], (58, 188, 255, 255)),   # azure
        ([hex_pts[4], hex_pts[5], tri[2]], (68, 244, 224, 255)),   # cyan
        ([hex_pts[5], tri[0], tri[2]],     (142, 242, 168, 255)),  # mint
        ([hex_pts[5], hex_pts[0], tri[0]], (218, 126, 255, 255)),  # lavender
    ]
    for pts, col in ring_facets:
        d.polygon(pts, fill=col, outline=edge_col, width=ew)

    # Luminous center triangle face + wild star core
    d.polygon(tri, fill=(255, 250, 224, 255), outline=edge_col, width=ew)
    draw_sparkle(d, cx, cy - 0.005 * S, 0.115 * S, (255, 162, 68, 255), (255, 255, 255, 255))

    outlined = add_outline(art, max(5, S // 42), (10, 8, 22, 255))
    glowed = add_glow(outlined, S * 0.015, 0.40, (255, 198, 128))
    return finalize_kit_icon(glowed, 32)


def main() -> None:
    SPELL_DIR.mkdir(parents=True, exist_ok=True)
    ICON_DIR.mkdir(parents=True, exist_ok=True)

    S_SPELL = 384  # 8x supersampling -> 48x48
    spells = {
        "spell_flame_dart.png": spell_flame_dart,
        "spell_arcane_missile.png": spell_arcane_missile,
        "spell_chromatic_orb.png": spell_chromatic_orb,
        "spell_glacial_ray.png": spell_glacial_ray,
        "spell_ember_cone.png": spell_ember_cone,
        "spell_arcane_bonfire.png": spell_arcane_bonfire,
        "spell_galvanic_touch.png": spell_galvanic_touch,
        "spell_chill_touch.png": spell_chill_touch,
    }
    for filename, fn in spells.items():
        img = fn(S_SPELL)
        out = SPELL_DIR / filename
        img.save(out, format="PNG")
        print(f"OK {out.relative_to(ROOT)} {img.size} {img.mode}")

    S_ICON = 256  # 8x supersampling -> 32x32
    icons = {
        "icon_blink.png": icon_blink,
        "icon_mana_flow.png": icon_mana_flow,
        "icon_shockwave.png": icon_shockwave,
        "icon_wild_surge.png": icon_wild_surge,
    }
    for filename, fn in icons.items():
        img = fn(S_ICON)
        out = ICON_DIR / filename
        img.save(out, format="PNG")
        print(f"OK {out.relative_to(ROOT)} {img.size} {img.mode}")


if __name__ == "__main__":
    main()
