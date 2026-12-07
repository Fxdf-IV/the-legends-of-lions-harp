#!/usr/bin/env python3
"""
Gera os assets de UI dark-fantasy HD-2D em lion-harp-game/assets/ui/:
  - Molduras 9-slice nítidas (48x48 e slots 58x58) com chanfros, bisel e rebites
  - Retratos busto close-up 64x64 de Azlan (normal e raged)
  - 18 ícones pixel-art 20x20 para HUD, cartas e menus (sem emojis Unicode)
  - Folha de auditoria em scratch/ui_assets_preview.png
"""

from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SPRITES_DIR = ROOT / "lion-harp-game" / "assets" / "sprites" / "game2d"
UI_DIR = ROOT / "lion-harp-game" / "assets" / "ui"
ICONS_DIR = UI_DIR / "icons"
PREVIEW_PATH = Path(
    r"C:\Users\Vi\.gemini\antigravity\brain\95ab0e2a-ea9b-43e8-ac4f-88e3d4e923c5\scratch\ui_assets_preview.png"
)

RGBA = tuple[int, int, int, int]


def make_nine_slice(
    w: int,
    h: int,
    bg_top: RGBA,
    bg_bot: RGBA,
    outer: RGBA,
    frame_main: RGBA,
    frame_hi: RGBA,
    frame_lo: RGBA,
    rivet: RGBA,
    bevel: int = 3,
    double_trim: bool = False,
) -> Image.Image:
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()

    for y in range(h):
        t = y / max(1, h - 1)
        bg = (
            int(bg_top[0] * (1 - t) + bg_bot[0] * t),
            int(bg_top[1] * (1 - t) + bg_bot[1] * t),
            int(bg_top[2] * (1 - t) + bg_bot[2] * t),
            bg_top[3],
        )
        for x in range(w):
            # Cantos chanfrados (corte diagonal de 3px)
            d_corner = min(x + y, (w - 1 - x) + y, x + (h - 1 - y), (w - 1 - x) + (h - 1 - y))
            if d_corner < bevel:
                continue
            if d_corner == bevel or x == 0 or y == 0 or x == w - 1 or y == h - 1:
                px[x, y] = outer
                continue
            # Anel da moldura (espessura 3px dentro do contorno)
            edge = min(x, y, w - 1 - x, h - 1 - y)
            if edge <= 3 or d_corner <= bevel + 2:
                if y <= 3 or x <= 3:
                    px[x, y] = frame_hi if (edge == 2 or d_corner == bevel + 1) else frame_main
                elif y >= h - 4 or x >= w - 4:
                    px[x, y] = frame_lo if (edge == 2 or d_corner == bevel + 1) else frame_main
                else:
                    px[x, y] = frame_main
                continue
            if edge == 4:
                px[x, y] = outer
                continue
            if double_trim and edge == 6:
                px[x, y] = (frame_lo[0], frame_lo[1], frame_lo[2], 190)
                continue
            # Interior com micro-textura sutil de ardósia
            noise = ((x * 13 + y * 29) % 7) - 3
            px[x, y] = (
                max(0, min(255, bg[0] + noise)),
                max(0, min(255, bg[1] + noise)),
                max(0, min(255, bg[2] + noise)),
                bg[3],
            )

    # Rebites metálicos sutis nos 4 cantos
    for rx, ry in ((5, 5), (w - 7, 5), (5, h - 7), (w - 7, h - 7)):
        px[rx, ry] = rivet
        px[rx + 1, ry] = frame_main
        px[rx, ry + 1] = frame_main
        px[rx + 1, ry + 1] = frame_lo

    return im


def build_frames() -> None:
    UI_DIR.mkdir(parents=True, exist_ok=True)
    dark: RGBA = (10, 14, 16, 255)
    slate_hi: RGBA = (24, 35, 38, 246)
    slate_lo: RGBA = (14, 21, 24, 250)

    specs = {
        "panel_frame": dict(
            w=48, h=48, bg_top=slate_hi, bg_bot=slate_lo, outer=dark,
            frame_main=(84, 92, 78, 255), frame_hi=(132, 140, 118, 255),
            frame_lo=(46, 52, 46, 255), rivet=(184, 146, 76, 255), double_trim=True,
        ),
        "panel_gold": dict(
            w=48, h=48, bg_top=(32, 36, 32, 248), bg_bot=(16, 22, 24, 252), outer=dark,
            frame_main=(196, 152, 74, 255), frame_hi=(242, 206, 124, 255),
            frame_lo=(116, 82, 36, 255), rivet=(248, 220, 146, 255), double_trim=True,
        ),
        "panel_raged": dict(
            w=48, h=48, bg_top=(46, 18, 16, 248), bg_bot=(22, 10, 12, 252), outer=dark,
            frame_main=(214, 72, 42, 255), frame_hi=(255, 134, 82, 255),
            frame_lo=(120, 32, 20, 255), rivet=(255, 192, 110, 255), double_trim=True,
        ),
        "btn_normal": dict(
            w=48, h=48, bg_top=(34, 48, 50, 248), bg_bot=(22, 32, 35, 252), outer=dark,
            frame_main=(96, 106, 92, 255), frame_hi=(142, 154, 132, 255),
            frame_lo=(50, 58, 52, 255), rivet=(198, 160, 88, 255), double_trim=False,
        ),
        "btn_hover": dict(
            w=48, h=48, bg_top=(48, 66, 68, 252), bg_bot=(30, 44, 46, 255), outer=dark,
            frame_main=(206, 162, 82, 255), frame_hi=(246, 214, 136, 255),
            frame_lo=(124, 90, 40, 255), rivet=(250, 225, 150, 255), double_trim=False,
        ),
        "btn_pressed": dict(
            w=48, h=48, bg_top=(22, 32, 34, 255), bg_bot=(32, 46, 48, 255), outer=dark,
            frame_main=(172, 132, 64, 255), frame_hi=(112, 84, 38, 255),
            frame_lo=(228, 188, 106, 255), rivet=(228, 188, 106, 255), double_trim=False,
        ),
        "btn_primary": dict(
            w=48, h=48, bg_top=(96, 62, 28, 252), bg_bot=(58, 36, 16, 255), outer=dark,
            frame_main=(214, 168, 82, 255), frame_hi=(248, 216, 136, 255),
            frame_lo=(126, 86, 36, 255), rivet=(255, 232, 164, 255), double_trim=True,
        ),
        "btn_primary_hover": dict(
            w=48, h=48, bg_top=(126, 82, 36, 255), bg_bot=(76, 48, 22, 255), outer=dark,
            frame_main=(240, 196, 108, 255), frame_hi=(255, 236, 172, 255),
            frame_lo=(152, 108, 46, 255), rivet=(255, 245, 198, 255), double_trim=True,
        ),
        "card_frame": dict(
            w=48, h=48, bg_top=(24, 34, 37, 250), bg_bot=(13, 19, 22, 252), outer=dark,
            frame_main=(96, 104, 88, 255), frame_hi=(144, 152, 128, 255),
            frame_lo=(52, 58, 52, 255), rivet=(204, 164, 88, 255), double_trim=True,
        ),
        "card_hover": dict(
            w=48, h=48, bg_top=(36, 50, 54, 254), bg_bot=(18, 28, 32, 255), outer=dark,
            frame_main=(216, 174, 92, 255), frame_hi=(252, 222, 148, 255),
            frame_lo=(128, 94, 42, 255), rivet=(255, 230, 160, 255), double_trim=True,
        ),
        "skill_slot": dict(
            w=58, h=58, bg_top=(18, 26, 29, 245), bg_bot=(10, 15, 18, 250), outer=dark,
            frame_main=(88, 96, 84, 255), frame_hi=(132, 140, 120, 255),
            frame_lo=(46, 52, 46, 255), rivet=(178, 142, 76, 255), double_trim=False,
        ),
        "skill_slot_ready": dict(
            w=58, h=58, bg_top=(32, 40, 34, 248), bg_bot=(16, 24, 22, 252), outer=dark,
            frame_main=(214, 172, 86, 255), frame_hi=(252, 222, 144, 255),
            frame_lo=(126, 92, 38, 255), rivet=(255, 230, 160, 255), double_trim=False,
        ),
    }

    for name, kw in specs.items():
        im = make_nine_slice(**kw)
        im.save(UI_DIR / f"{name}.png")
    print(f"OK 9-slice frames: {len(specs)}")


def build_portraits() -> None:
    jobs = [
        ("azlan.png", "azlan_portrait.png", (42, 34, 28), (18, 22, 24), (0.04, 0.04, 0.72, 0.44)),
        ("azlan_raged.png", "azlan_portrait_raged.png", (76, 26, 18), (24, 10, 12), (0.04, 0.02, 0.72, 0.44)),
    ]
    for src_name, dst_name, c_in, c_out, (x0r, y0r, x1r, y1r) in jobs:
        with Image.open(SPRITES_DIR / src_name) as raw:
            im = raw.convert("RGBA")
        bbox = im.getbbox()
        if bbox:
            im = im.crop(bbox)
        w, h = im.size
        # Foca na cabeça, juba e parte superior das ombreiras
        cx = w // 2
        crop_h = int(h * 0.40)
        crop_w = crop_h
        left = max(0, cx - crop_w // 2)
        right = min(w, left + crop_w)
        top = max(0, int(h * 0.01))
        bottom = min(h, top + crop_h)
        bust = im.crop((left, top, right, bottom))

        size = 64
        bg = Image.new("RGBA", (size, size), (0, 0, 0, 255))
        bpx = bg.load()
        for y in range(size):
            for x in range(size):
                dx = (x - size * 0.5) / (size * 0.5)
                dy = (y - size * 0.42) / (size * 0.55)
                d = min(1.0, (dx * dx + dy * dy) ** 0.5)
                bpx[x, y] = (
                    int(c_in[0] * (1 - d) + c_out[0] * d),
                    int(c_in[1] * (1 - d) + c_out[1] * d),
                    int(c_in[2] * (1 - d) + c_out[2] * d),
                    255,
                )
        bust_res = bust.resize((60, 60), Image.Resampling.NEAREST)
        bg.alpha_composite(bust_res, (2, 4))
        bg.save(UI_DIR / dst_name)
    print("OK portraits: azlan_portrait.png, azlan_portrait_raged.png")


# Matrizes 10x10 escaladas 2x para 20x20 (pixel art crisp com contorno escuro '.')
ICON_GRIDS: dict[str, tuple[dict[str, RGBA], list[str]]] = {
    "fire": (
        {"o": (18, 10, 10, 255), "r": (222, 82, 42, 255), "y": (250, 178, 72, 255), "w": (255, 240, 180, 255)},
        [
            ".....o....",
            "....oyo...",
            "...oryo...",
            "..orwyo...",
            "..oryrro..",
            ".orrwryo..",
            ".orwwrro..",
            ".orryrro..",
            "..orrro...",
            "...ooo....",
        ],
    ),
    "lightning": (
        {"o": (12, 18, 24, 255), "c": (92, 198, 224, 255), "w": (220, 250, 255, 255)},
        [
            ".....oooo.",
            "....owco..",
            "...owco...",
            "..owcwo...",
            ".owwwco...",
            ".ooowco...",
            "...owco...",
            "..owco....",
            "..oco.....",
            "..oo......",
        ],
    ),
    "ice": (
        {"o": (12, 22, 32, 255), "b": (108, 196, 244, 255), "w": (226, 248, 255, 255)},
        [
            "....oo....",
            ".o.obbo.o.",
            "..obwbo...",
            ".o.bwb.o..",
            "oobwwwboo.",
            "oobwwwboo.",
            ".o.bwb.o..",
            "..obwbo...",
            ".o.obbo.o.",
            "....oo....",
        ],
    ),
    "poison": (
        {"o": (14, 20, 12, 255), "g": (96, 206, 78, 255), "l": (188, 250, 134, 255)},
        [
            "....oo....",
            "...oglo...",
            "...oggo...",
            "..ogllgo..",
            ".oggllggo.",
            ".oggggggo.",
            ".ogglgggo.",
            "..oggggo..",
            "...oooo...",
            "..........",
        ],
    ),
    "plasma": (
        {"o": (22, 10, 26, 255), "p": (212, 92, 246, 255), "w": (255, 220, 255, 255)},
        [
            "....oo....",
            "...oppo...",
            "..opwwpo..",
            ".opwwwwpo.",
            "opwwwwwpo.",
            "opwwwwwpo.",
            ".opwwwwpo.",
            "..opwwpo..",
            "...oppo...",
            "....oo....",
        ],
    ),
    "crit": (
        {"o": (22, 14, 8, 255), "g": (218, 174, 78, 255), "w": (255, 242, 182, 255)},
        [
            "....oo....",
            "....gw....",
            "..o.gw.o..",
            "...ogwo...",
            ".oowwwwoo.",
            ".oogwwgoo.",
            "...oggo...",
            "..o.gg.o..",
            "....go....",
            "....oo....",
        ],
    ),
    "gold": (
        {"o": (24, 16, 6, 255), "d": (176, 126, 42, 255), "g": (226, 180, 76, 255), "w": (255, 238, 164, 255)},
        [
            "...oooo...",
            "..owggdo..",
            ".owwggddo.",
            ".owgwwgdo.",
            ".oggwwgdo.",
            ".oggwwgdo.",
            ".ogggggdo.",
            "..oddddo..",
            "...oooo...",
            "..........",
        ],
    ),
    "skull": (
        {"o": (14, 12, 14, 255), "b": (208, 200, 182, 255), "s": (132, 126, 118, 255), "e": (216, 86, 72, 255)},
        [
            "..oooooo..",
            ".obbbbbbo.",
            ".obbbbbbo.",
            ".obeooebo.",
            ".obbssbbo.",
            "..obbbbo..",
            "..obobbo..",
            "..obobbo..",
            "...oooo...",
            "..........",
        ],
    ),
    "dash": (
        {"o": (12, 18, 24, 255), "c": (132, 212, 232, 255), "w": (235, 250, 255, 255)},
        [
            ".....oo...",
            "....owco..",
            "..ooowwco.",
            ".owwwwwco.",
            "oowwwwwcco",
            "..oowwwco.",
            "...owwco..",
            "..oowco...",
            "....oo....",
            "..........",
        ],
    ),
    "active": (
        {"o": (18, 12, 10, 255), "s": (196, 208, 222, 255), "w": (245, 250, 255, 255), "g": (214, 168, 78, 255)},
        [
            ".......ooo",
            "......owwo",
            ".....owso.",
            "....owso..",
            "..oowso...",
            ".ogggo....",
            ".oggo.....",
            "ogoo......",
            "oo........",
            "..........",
        ],
    ),
    "ult": (
        {"o": (26, 10, 8, 255), "r": (228, 78, 48, 255), "g": (250, 194, 84, 255), "w": (255, 242, 198, 255)},
        [
            ".o......o.",
            ".oro..oro.",
            ".orgwwgro.",
            "..orwwro..",
            "..orggro..",
            ".oorrrroo.",
            ".orwggwro.",
            "..orrrro..",
            "...oooo...",
            "..........",
        ],
    ),
    "shield": (
        {"o": (12, 16, 20, 255), "s": (152, 174, 196, 255), "g": (218, 176, 84, 255), "w": (232, 240, 248, 255)},
        [
            ".oooooooo.",
            ".oggggggo.",
            ".ogwsswgo.",
            ".ogwsswgo.",
            ".ogssssgo.",
            "..ogssgo..",
            "..ogssgo..",
            "...oggo...",
            "....oo....",
            "..........",
        ],
    ),
    "star": (
        {"o": (22, 16, 8, 255), "g": (228, 182, 82, 255), "w": (255, 240, 184, 255)},
        [
            "....oo....",
            "....gw....",
            "...ogwo...",
            ".oowwwwoo.",
            ".ogwwwwgo.",
            "..oggwgo..",
            "..oggggo..",
            ".ogoooggo.",
            ".oo....oo.",
            "..........",
        ],
    ),
    "backpedal": (
        {"o": (24, 12, 8, 255), "a": (242, 152, 66, 255), "w": (255, 224, 162, 255)},
        [
            "....oo....",
            "...oaao...",
            "..owao....",
            ".owaaooooo",
            "owwwwwwwao",
            ".owaaooooo",
            "..owao....",
            "...oaao...",
            "....oo....",
            "..........",
        ],
    ),
    "curse": (
        {"o": (24, 8, 12, 255), "r": (228, 62, 92, 255), "w": (255, 178, 192, 255)},
        [
            "..oooooo..",
            ".orrrrrro.",
            ".orooorro.",
            ".orrwwrro.",
            "..orwwro..",
            "..orrrro..",
            "..oorroo..",
            "...oooo...",
            "..........",
            "..........",
        ],
    ),
    "shrine": (
        {"o": (10, 20, 18, 255), "t": (98, 228, 196, 255), "w": (212, 255, 242, 255)},
        [
            "....oo....",
            "...otto...",
            "...owto...",
            "..oowwto..",
            "..otttto..",
            "..otttto..",
            ".oottttoo.",
            ".oooooooo.",
            "..........",
            "..........",
        ],
    ),
    "crystal": (
        {"o": (10, 22, 28, 255), "c": (88, 224, 246, 255), "w": (224, 252, 255, 255)},
        [
            "....oo....",
            "...ocwo...",
            "..occwco..",
            "..occwco..",
            "..occcco..",
            "..occcco..",
            "...occo...",
            "...occo...",
            "....oo....",
            "..........",
        ],
    ),
    "trophy": (
        {"o": (22, 14, 6, 255), "g": (226, 178, 76, 255), "w": (255, 236, 166, 255)},
        [
            ".oooooooo.",
            "oogwwwwgoo",
            "o.oggggo.o",
            "oooggggooo",
            "..oggggo..",
            "...oggo...",
            "...oggo...",
            "..oggggo..",
            ".oooooooo.",
            "..........",
        ],
    ),
}


def build_icons() -> None:
    ICONS_DIR.mkdir(parents=True, exist_ok=True)
    for name, (pal, rows) in ICON_GRIDS.items():
        base = Image.new("RGBA", (10, 10), (0, 0, 0, 0))
        bpx = base.load()
        for y, row in enumerate(rows[:10]):
            for x, ch in enumerate(row[:10]):
                if ch in pal:
                    bpx[x, y] = pal[ch]
        scaled = base.resize((20, 20), Image.Resampling.NEAREST)
        scaled.save(ICONS_DIR / f"icon_{name}.png")
    print(f"OK icons: {len(ICON_GRIDS)}")


def build_preview() -> None:
    sheet = Image.new("RGBA", (860, 420), (16, 24, 27, 255))
    draw = ImageDraw.Draw(sheet)
    x = 16
    y = 16
    for fn in ("panel_frame", "panel_gold", "panel_raged", "btn_normal", "btn_hover", "btn_primary", "card_frame", "card_hover", "skill_slot", "skill_slot_ready"):
        with Image.open(UI_DIR / f"{fn}.png") as im:
            sheet.alpha_composite(im, (x, y))
        draw.text((x, y + 62), fn[:9], fill=(240, 228, 200, 255))
        x += 82
    y = 110
    x = 16
    for fn in ("azlan_portrait", "azlan_portrait_raged"):
        with Image.open(UI_DIR / f"{fn}.png") as im:
            sheet.alpha_composite(im, (x, y))
        draw.text((x, y + 68), fn, fill=(217, 173, 96, 255))
        x += 160
    y = 220
    x = 16
    for idx, name in enumerate(ICON_GRIDS.keys()):
        with Image.open(ICONS_DIR / f"icon_{name}.png") as im:
            disp = im.resize((40, 40), Image.Resampling.NEAREST)
            sheet.alpha_composite(disp, (x, y))
        draw.text((x, y + 44), name[:6], fill=(181, 183, 164, 255))
        x += 72
        if (idx + 1) % 11 == 0:
            x = 16
            y += 74
    PREVIEW_PATH.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(PREVIEW_PATH)
    print(f"Preview salvo: {PREVIEW_PATH}")


def main() -> int:
    build_frames()
    build_portraits()
    build_icons()
    build_preview()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
