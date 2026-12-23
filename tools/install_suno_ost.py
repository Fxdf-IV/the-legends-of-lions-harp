#!/usr/bin/env python3
"""
Masteriza as 6 faixas anexadas da OST (Menu 1/2, Taverna 1/2, Dungeon 1/2) e,
quando informados via CLI (--miniboss / --finalboss), também os temas de chefe,
em OGG Vorbis estéreo 44.1 kHz (loudnorm -16.5 LUFS) para lion-harp-game/assets/audio/game2d/.
"""

from __future__ import annotations

import argparse
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "lion-harp-game" / "assets" / "audio" / "game2d"
ATTACH_DIR = Path(r"C:\Users\Vi\.t3\userdata\attachments")

AF_MASTER = (
    "silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.02,"
    "areverse,"
    "silenceremove=start_periods=1:start_threshold=-52dB:start_silence=0.08,"
    "areverse,"
    "afade=t=in:st=0:d=0.06,"
    "loudnorm=I=-16.5:TP=-1.5:LRA=11"
)

LOCAL_TRACKS = [
    (
        "music_menu",
        ATTACH_DIR / "f33ec145-1cfd-4da1-b716-21a85619b448-c9e062a0-48ee-4065-b4d5-0b260728280c-m4a.m4a",
        "MENU-OST.m4a",
    ),
    (
        "music_menu_2",
        ATTACH_DIR / "f33ec145-1cfd-4da1-b716-21a85619b448-715978d2-20df-485c-af6e-6b93dc02e746-m4a.m4a",
        "MENU-OST (1).m4a",
    ),
    (
        "music_tavern",
        ATTACH_DIR / "f33ec145-1cfd-4da1-b716-21a85619b448-9cb19a85-8eb0-4c9f-bd05-13800e80ae4c-m4a.m4a",
        "TAVERN_SONG.m4a",
    ),
    (
        "music_tavern_2",
        ATTACH_DIR / "f33ec145-1cfd-4da1-b716-21a85619b448-1bef64d0-a322-4415-88c3-760ce81d782e-m4a.m4a",
        "TAVERN_SONG (1).m4a",
    ),
    (
        "music_dungeon",
        ATTACH_DIR / "f33ec145-1cfd-4da1-b716-21a85619b448-edcd9c09-8f37-4815-bf2c-5edc1d578184-m4a.m4a",
        "DUNGEON_OST.m4a",
    ),
    (
        "music_dungeon_2",
        ATTACH_DIR / "f33ec145-1cfd-4da1-b716-21a85619b448-7f30f1dd-9007-41f6-9c23-41bad6ab444f-m4a.m4a",
        "DUNGEON_OST (1).m4a",
    ),
]


def probe_audio(path: Path) -> tuple[float, int, int]:
    res = subprocess.run(
        [
            "ffprobe",
            "-v",
            "error",
            "-show_entries",
            "stream=channels,sample_rate:format=duration",
            "-of",
            "json",
            str(path),
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    info = json.loads(res.stdout)
    st = (info.get("streams") or [{}])[0]
    fmt = info.get("format") or {}
    return (
        float(fmt.get("duration", 0.0)),
        int(st.get("channels", 0)),
        int(st.get("sample_rate", 0)),
    )


def validate_ogg(path: Path, out_name: str) -> tuple[float, int]:
    dur, ch, sr = probe_audio(path)
    sz = path.stat().st_size
    if ch != 2 or sr != 44100 or dur < 60.0 or sz < 500_000:
        raise RuntimeError(
            f"Auditoria OGG falhou ({out_name}): ch={ch} sr={sr} dur={dur:.2f}s sz={sz}"
        )
    return dur, sz


def master_to_ogg(src_path: Path, out_name: str, force: bool = False) -> tuple[float, int, bool]:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    dst_ogg = OUT_DIR / f"{out_name}.ogg"
    if not force and dst_ogg.is_file():
        try:
            dur, sz = validate_ogg(dst_ogg, out_name)
            return dur, sz, False
        except Exception:
            pass
    if not src_path.is_file():
        raise FileNotFoundError(f"Arquivo de entrada não encontrado ({out_name}): {src_path}")
    subprocess.run(
        [
            "ffmpeg",
            "-y",
            "-v",
            "error",
            "-i",
            str(src_path),
            "-af",
            AF_MASTER,
            "-ac",
            "2",
            "-ar",
            "44100",
            "-c:a",
            "libvorbis",
            "-q:a",
            "6",
            str(dst_ogg),
        ],
        check=True,
    )
    dur, sz = validate_ogg(dst_ogg, out_name)
    return dur, sz, True


def main() -> int:
    parser = argparse.ArgumentParser(description="Instala e masteriza trilhas OST para o jogo.")
    parser.add_argument("--miniboss", type=Path, default=None, help="Arquivo .m4a/.mp3/.wav para music_miniboss.ogg")
    parser.add_argument("--finalboss", type=Path, default=None, help="Arquivo .m4a/.mp3/.wav para music_boss.ogg")
    parser.add_argument("--force", action="store_true", help="Reprocessa mesmo que o .ogg já esteja masterizado")
    args = parser.parse_args()

    for out_name, src_path, label in LOCAL_TRACKS:
        dur, sz, encoded = master_to_ogg(src_path, out_name, force=args.force)
        tag = "masterizado" if encoded else "já masterizado"
        print(f"OK {out_name:16s} | src={label:18s} | ogg={dur:.2f}s ({sz // 1024} KB) | {tag}")

    optional_bosses = [
        ("music_miniboss", args.miniboss),
        ("music_boss", args.finalboss),
    ]
    for out_name, src_path in optional_bosses:
        if src_path is not None:
            dur, sz, _ = master_to_ogg(src_path, out_name, force=True)
            print(f"OK {out_name:16s} | src={src_path.name:18s} | ogg={dur:.2f}s ({sz // 1024} KB) | masterizado")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
