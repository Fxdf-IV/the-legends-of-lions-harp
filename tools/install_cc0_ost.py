#!/usr/bin/env python3
"""
Baixa, verifica licença CC0 1.0 no OpenGameArt.org e masteriza as 3 faixas da OST
(music_tavern, music_dungeon, music_boss) em OGG Vorbis estéreo 44.1 kHz
loopável para lion-harp-game/assets/audio/game2d/.
"""

from __future__ import annotations

import json
import re
import subprocess
import urllib.request
import wave
from pathlib import Path

RAW_DIR = Path(
    r"C:\Users\Vi\.gemini\antigravity\brain\95ab0e2a-ea9b-43e8-ac4f-88e3d4e923c5\scratch\cc0_ost_raw"
)
OUT_DIR = Path(
    r"c:\Users\Vi\Projetos\the-legends-of-lions-harp\lion-harp-game\assets\audio\game2d"
)

TRACKS = [
    {
        "name": "music_tavern",
        "page": "https://opengameart.org/content/meadow-thoughts",
        "file_url": "https://opengameart.org/sites/default/files/Meadow%20Thoughts.ogg",
        "fallback_page": "https://opengameart.org/content/medieval-minstrel-dance",
        "fallback_url": "https://opengameart.org/sites/default/files/Loop_Minstrel_Dance_0.wav",
        "already_seamless": False,
        "title": "Meadow Thoughts",
        "author": "Écrivain (OpenGameArt)",
    },
    {
        "name": "music_dungeon",
        "page": "https://opengameart.org/content/the-darkest-dungeon",
        "file_url": "https://opengameart.org/sites/default/files/Darkest%20Dungeon%20%28Version%202%29_0.mp3",
        "fallback_page": "https://opengameart.org/content/a-legend-will-rise-orchestral",
        "fallback_url": "https://opengameart.org/sites/default/files/A%20Legend%20Will%20Rise.mp3",
        "already_seamless": False,
        "title": "The Darkest Dungeon (Version 2)",
        "author": "OpenGameArt CC0",
    },
    {
        "name": "music_boss",
        "page": "https://opengameart.org/content/boss-battle-music",
        "file_url": "https://opengameart.org/sites/default/files/Juhani%20Junkala%20-%20Epic%20Boss%20Battle%20%5BSeamlessly%20Looping%5D.wav",
        "fallback_page": "https://opengameart.org/content/a-legend-will-rise-orchestral",
        "fallback_url": "https://opengameart.org/sites/default/files/A%20Legend%20Will%20Rise.mp3",
        "already_seamless": True,
        "title": "Epic Boss Battle [Seamlessly Looping]",
        "author": "Juhani Junkala / SubspaceAudio (OpenGameArt)",
    },
]


def fetch_text(url: str) -> str:
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=25) as r:
        return r.read().decode("utf-8", errors="replace")


def verify_cc0_page(page_url: str) -> str:
    html = fetch_text(page_url)
    if "publicdomain/zero/1.0" not in html and "CC0" not in html:
        raise RuntimeError(f"Página não confirmou licença CC0 1.0: {page_url}")
    author_m = re.search(r"Author:.*?<a[^>]*>([^<]+)</a>", html, re.S)
    if not author_m:
        author_m = re.search(r'Submitted by.*?<span[^>]*>([^<]+)</span>', html, re.S)
    return author_m.group(1).strip() if author_m else ""


def download_file(url: str, dst: Path) -> None:
    if dst.is_file() and dst.stat().st_size > 40_000:
        return
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=60) as r:
        data = r.read()
    if len(data) < 20_000:
        raise RuntimeError(f"Download suspeito/curto ({len(data)} bytes): {url}")
    dst.write_bytes(data)


def probe_audio(path: Path) -> tuple[float, int, int]:
    res = subprocess.run(
        [
            "ffprobe", "-v", "error", "-show_entries",
            "stream=channels,sample_rate:format=duration",
            "-of", "json", str(path),
        ],
        capture_output=True, text=True, check=True,
    )
    info = json.loads(res.stdout)
    st = (info.get("streams") or [{}])[0]
    fmt = info.get("format") or {}
    return float(fmt.get("duration", 0.0)), int(st.get("channels", 0)), int(st.get("sample_rate", 0))


def master_ogg(raw_path: Path, out_name: str, already_seamless: bool) -> tuple[float, int]:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    tmp_wav = OUT_DIR / f"_tmp_{out_name}.wav"
    dst_ogg = OUT_DIR / f"{out_name}.ogg"

    if already_seamless:
        subprocess.run(
            [
                "ffmpeg", "-y", "-v", "error", "-i", str(raw_path),
                "-ac", "2", "-ar", "44100",
                "-af", "loudnorm=I=-16.5:TP=-1.5:LRA=9",
                "-c:a", "libvorbis", "-q:a", "6", str(dst_ogg),
            ],
            check=True,
        )
    else:
        subprocess.run(
            [
                "ffmpeg", "-y", "-v", "error", "-i", str(raw_path),
                "-ac", "2", "-ar", "44100",
                "-af", "silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.01",
                "-c:a", "pcm_s16le", str(tmp_wav),
            ],
            check=True,
        )
        with wave.open(str(tmp_wav), "rb") as wf:
            dur = wf.getnframes() / float(wf.getframerate())
        if dur < 15.0:
            tmp_wav.unlink(missing_ok=True)
            raise RuntimeError(f"Faixa curta demais ({dur:.2f}s): {raw_path}")
        fade_d = min(2.0, dur * 0.10)
        flt = (
            f"[0:a]asplit=2[a][b];"
            f"[a]atrim=start={fade_d:.3f},asetpts=PTS-STARTPTS[tail];"
            f"[b]atrim=0:{fade_d:.3f},asetpts=PTS-STARTPTS[head];"
            f"[tail][head]acrossfade=d={fade_d:.3f}:c1=tri:c2=tri,"
            f"loudnorm=I=-16.5:TP=-1.5:LRA=9,aresample=44100[out]"
        )
        subprocess.run(
            [
                "ffmpeg", "-y", "-v", "error", "-i", str(tmp_wav),
                "-filter_complex", flt, "-map", "[out]",
                "-ac", "2", "-ar", "44100",
                "-c:a", "libvorbis", "-q:a", "6", str(dst_ogg),
            ],
            check=True,
        )
        tmp_wav.unlink(missing_ok=True)

    out_dur, ch, sr = probe_audio(dst_ogg)
    sz = dst_ogg.stat().st_size
    if ch != 2 or sr != 44100 or out_dur < 35.0 or sz < 100_000:
        raise RuntimeError(
            f"Auditoria OGG falhou ({out_name}): ch={ch} sr={sr} dur={out_dur:.1f}s sz={sz}"
        )
    return out_dur, sz


def main() -> int:
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    for t in TRACKS:
        name = str(t["name"])
        page = str(t["page"])
        furl = str(t["file_url"])
        seamless = bool(t["already_seamless"])

        author_found = verify_cc0_page(page)
        ext = Path(furl.split("?")[0]).suffix or ".ogg"
        raw_p = RAW_DIR / f"{name}_primary{ext}"
        download_file(furl, raw_p)
        dur_raw, _, _ = probe_audio(raw_p)

        if dur_raw < 38.0:
            print(f"[INFO] {name} primária curta ({dur_raw:.1f}s), usando fallback...")
            page = str(t["fallback_page"])
            furl = str(t["fallback_url"])
            author_found = verify_cc0_page(page)
            ext = Path(furl.split("?")[0]).suffix or ".ogg"
            raw_p = RAW_DIR / f"{name}_fallback{ext}"
            download_file(furl, raw_p)
            dur_raw, _, _ = probe_audio(raw_p)

        out_dur, sz = master_ogg(raw_p, name, seamless)
        print(
            f"OK {name:15s} | raw={dur_raw:.1f}s -> ogg={out_dur:.1f}s ({sz // 1024} KB) | "
            f"CC0 1.0 | page={page} | author={author_found or t['author']}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
