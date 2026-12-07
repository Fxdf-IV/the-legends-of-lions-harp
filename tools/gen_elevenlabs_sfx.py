#!/usr/bin/env python3
"""
Gera e masteriza SFX do The Legends of Lion's Harp via servidor MCP oficial
da ElevenLabs (https://api.elevenlabs.io/v1/mcp) usando bridge stdio mcp-remote.

Fluxo:
  1. Conecta via stdio em: npx.cmd -y mcp-remote https://api.elevenlabs.io/v1/mcp
  2. Faz handshake MCP (initialize -> notifications/initialized -> tools/list)
  3. Cacheia o áudio bruto gerado em scratch/elevenlabs_sfx_raw/
  4. Masteriza para 44.1 kHz / 16-bit PCM mono via ffmpeg (2 passes: corte de
     silêncio inicial + alinhamento combinado de RMS/pico por categoria + limiter)
  5. Salva em lion-harp-game/assets/audio/game2d/<name>.wav (nunca toca music_*.wav)
"""

from __future__ import annotations

import argparse
import array
import base64
import json
import math
import os
import queue
import re
import shutil
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.request
import wave
from dataclasses import dataclass
from pathlib import Path
from typing import Any

MCP_URL = "https://api.elevenlabs.io/v1/mcp"
REST_SFX_URL = "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128"
RAW_DIR = Path(
    r"C:\Users\Vi\.gemini\antigravity\brain\95ab0e2a-ea9b-43e8-ac4f-88e3d4e923c5\scratch\elevenlabs_sfx_raw"
)
OUT_DIR = Path(
    r"c:\Users\Vi\Projetos\the-legends-of-lions-harp\lion-harp-game\assets\audio\game2d"
)
SCRATCH_OUT_DIR = RAW_DIR / "_mcp_tool_out"

BASE_SFX_DIR = (
    "single isolated game sound effect, dark medieval fantasy action RPG, "
    "crisp close-mic studio foley, punchy transient, dry recording, "
    "no music, no voice, no background ambience"
)
BASE_CREATURE_DIR = (
    "single isolated game sound effect, dark medieval fantasy action RPG, "
    "crisp close-mic studio creature foley, punchy transient, dry recording, "
    "no music, no background ambience"
)
BASE_TONAL_DIR = (
    "single isolated game sound effect, dark medieval fantasy action RPG, "
    "clean studio recording, punchy transient, no background ambience, no speech"
)


@dataclass(frozen=True)
class SfxSpec:
    name: str
    batch: str  # "combat" | "world" | "ui"
    prompt: str
    dur_req: float
    max_dur: float
    peak_db: float
    rms_db: float
    prompt_influence: float = 0.55
    fade_out: float = 0.055


# Catálogo completo dos 51 SFX usados em lion-harp-game/assets/audio/game2d/
CATALOG: list[SfxSpec] = [
    # =========================================================================
    # COMBAT (30 SFX — foco em Azlan: armas, impactos, habilidades e passos)
    # =========================================================================
    SfxSpec(
        "sword_swing_1", "combat",
        f"sharp steel longsword horizontal slash whoosh cutting air fast, {BASE_SFX_DIR}",
        0.5, 0.27, -4.0, -16.5, 0.60,
    ),
    SfxSpec(
        "sword_swing_2", "combat",
        f"quick diagonal steel sword blade swipe whoosh upward angle, {BASE_SFX_DIR}",
        0.5, 0.25, -4.0, -16.5, 0.60,
    ),
    SfxSpec(
        "sword_swing_3", "combat",
        f"fast piercing sword forward lunge thrust whoosh, sharp steel edge, {BASE_SFX_DIR}",
        0.5, 0.26, -4.0, -16.5, 0.60,
    ),
    SfxSpec(
        "swing", "combat",
        f"balanced medium steel blade swing whoosh through air, {BASE_SFX_DIR}",
        0.5, 0.25, -4.0, -16.5, 0.55,
    ),
    SfxSpec(
        "axe_swing_1", "combat",
        f"heavy iron battleaxe wide horizontal cleave whoosh, deep low-end wind weight, {BASE_SFX_DIR}",
        0.6, 0.40, -3.2, -15.5, 0.60,
    ),
    SfxSpec(
        "axe_swing_2", "combat",
        f"massive heavy two-handed battleaxe overhead downward swing whoosh, weighty air rush, {BASE_SFX_DIR}",
        0.7, 0.42, -3.2, -15.5, 0.60,
    ),
    SfxSpec(
        "axe_swing_3", "combat",
        f"powerful 360 degree spinning battleaxe whirlwind sweep whoosh, deep iron air rush, {BASE_SFX_DIR}",
        0.7, 0.48, -3.0, -15.0, 0.60,
    ),
    SfxSpec(
        "swing_heavy", "combat",
        f"heavy slow weapon broad air swing whoosh, deep bass tail, {BASE_SFX_DIR}",
        0.6, 0.36, -3.5, -15.5, 0.55,
    ),
    SfxSpec(
        "spear_thrust_1", "combat",
        f"fast tight steel spear stab thrust piercing air, short sharp zip, {BASE_SFX_DIR}",
        0.5, 0.22, -3.8, -16.5, 0.65,
    ),
    SfxSpec(
        "spear_thrust_2", "combat",
        f"rapid snappy spear jab darting through air, higher crisp transient, {BASE_SFX_DIR}",
        0.5, 0.20, -3.8, -16.5, 0.65,
    ),
    SfxSpec(
        "spear_thrust_3", "combat",
        f"long forceful spear forward lunge thrust whoosh, sharp metallic air cut, {BASE_SFX_DIR}",
        0.5, 0.28, -3.2, -15.5, 0.65,
    ),
    SfxSpec(
        "thrust", "combat",
        f"swift forward polearm thrust air pierce whoosh, {BASE_SFX_DIR}",
        0.5, 0.24, -3.8, -16.5, 0.55,
    ),
    SfxSpec(
        "claw_swipe_1", "combat",
        f"ferocious beast lion claw triple air slash with subtle predatory snarl, {BASE_CREATURE_DIR}",
        0.6, 0.32, -3.0, -15.0, 0.60,
    ),
    SfxSpec(
        "claw_swipe_2", "combat",
        f"savage heavy beast claw cross tear slash through air with fierce feral rasp, {BASE_CREATURE_DIR}",
        0.6, 0.34, -3.0, -15.0, 0.60,
    ),
    SfxSpec(
        "hit", "combat",
        f"visceral melee sword blade strike impact on leather armor and flesh, tight punchy thud, {BASE_SFX_DIR}",
        0.5, 0.26, -2.2, -13.5, 0.60,
    ),
    SfxSpec(
        "hit_1", "combat",
        f"crisp sharp melee weapon hit impact on flesh and bone, tight dry punch, {BASE_SFX_DIR}",
        0.5, 0.24, -2.2, -13.5, 0.60,
    ),
    SfxSpec(
        "hit_2", "combat",
        f"solid blade slash impact against padded armor and flesh, short meaty thud, {BASE_SFX_DIR}",
        0.5, 0.26, -2.2, -13.5, 0.60,
    ),
    SfxSpec(
        "hit_3", "combat",
        f"snappy forceful melee strike impact with light bone crunch, {BASE_SFX_DIR}",
        0.5, 0.26, -2.2, -13.5, 0.60,
    ),
    SfxSpec(
        "hit_heavy_1", "combat",
        f"crushing heavy melee impact, deep sub-bass body thump and armor crunch, {BASE_SFX_DIR}",
        0.6, 0.40, -1.4, -12.5, 0.60,
    ),
    SfxSpec(
        "hit_heavy_2", "combat",
        f"brutal heavy battleaxe impact smashing bone and iron plate, punchy low-end, {BASE_SFX_DIR}",
        0.6, 0.42, -1.4, -12.5, 0.60,
    ),
    SfxSpec(
        "crit", "combat",
        f"decisive critical melee strike, sharp ringing steel bite plus heavy visceral crunch, {BASE_SFX_DIR}",
        0.6, 0.34, -1.2, -12.5, 0.65,
    ),
    SfxSpec(
        "ground_slam", "combat",
        f"heavy iron battleaxe slamming dungeon stone floor, deep seismic impact and cracking stone debris, {BASE_SFX_DIR}",
        0.8, 0.60, -1.2, -12.5, 0.65,
    ),
    SfxSpec(
        "dash", "combat",
        f"fast agile warrior dash burst, sudden cloth and air whoosh, {BASE_SFX_DIR}",
        0.5, 0.22, -4.5, -17.0, 0.60,
    ),
    SfxSpec(
        "dodge", "combat",
        f"nimble evasive sidestep slip whoosh, light airy snap, {BASE_SFX_DIR}",
        0.5, 0.20, -5.0, -17.5, 0.60,
    ),
    SfxSpec(
        "active", "combat",
        f"piercing steel guard-breaker spear lunge strike with crisp metallic ring, {BASE_SFX_DIR}",
        0.6, 0.34, -2.8, -14.5, 0.65,
    ),
    SfxSpec(
        "switch", "combat",
        f"fast metallic sword unsheathe draw shing, crisp steel slide, {BASE_SFX_DIR}",
        0.5, 0.32, -3.5, -16.0, 0.65,
    ),
    SfxSpec(
        "ultimate", "combat",
        f"ferocious heroic lion warrior beast transformation roar with deep power surge shockwave, {BASE_CREATURE_DIR}",
        1.2, 0.95, -1.2, -12.0, 0.60, 0.080,
    ),
    SfxSpec(
        "step_1", "combat",
        f"single subtle soft leather boot footstep on stone dungeon floor, {BASE_SFX_DIR}",
        0.5, 0.18, -11.5, -24.0, 0.60, 0.040,
    ),
    SfxSpec(
        "step_2", "combat",
        f"single soft leather boot step on rough flagstone floor, slightly deeper heel tap, {BASE_SFX_DIR}",
        0.5, 0.18, -11.5, -24.0, 0.60, 0.040,
    ),
    SfxSpec(
        "step_3", "combat",
        f"single light quick leather boot footstep scuff on stone tile, {BASE_SFX_DIR}",
        0.5, 0.18, -11.5, -24.0, 0.60, 0.040,
    ),

    # =========================================================================
    # WORLD (12 SFX — inimigos, chefe e impactos elementais)
    # =========================================================================
    SfxSpec(
        "shield_block", "world",
        f"heavy weapon glancing off thick iron shield, solid metallic clang and dull thud, {BASE_SFX_DIR}",
        0.5, 0.36, -2.2, -14.0, 0.60,
    ),
    SfxSpec(
        "hero_hurt", "world",
        f"warrior taking hit, short gritty leather armor thump and sharp grunt impact, {BASE_CREATURE_DIR}",
        0.5, 0.34, -2.8, -14.5, 0.55,
    ),
    SfxSpec(
        "enemy_die", "world",
        f"undead ghoul monster collapse and ghostly death exhale rasp, {BASE_CREATURE_DIR}",
        0.7, 0.52, -3.8, -15.5, 0.55,
    ),
    SfxSpec(
        "enemy_shot", "world",
        f"dark necrotic magic bolt firing, quick eerie arcane hiss and pop, {BASE_SFX_DIR}",
        0.5, 0.32, -4.8, -17.0, 0.55,
    ),
    SfxSpec(
        "boss_roar", "world",
        f"colossal undead dungeon boss monstrous deep guttural roar, terrifying heavy chest resonance, {BASE_CREATURE_DIR}",
        1.3, 1.15, -1.2, -12.0, 0.60, 0.090,
    ),
    SfxSpec(
        "telegraph", "world",
        f"ominous dark metallic chime warning ping before enemy attack, short tense resonance, {BASE_TONAL_DIR}",
        0.6, 0.38, -5.0, -17.0, 0.55,
    ),
    SfxSpec(
        "explosion", "world",
        f"compact fiery arcane blast detonation, deep punchy boom and brief crackle, {BASE_SFX_DIR}",
        0.8, 0.62, -1.8, -13.0, 0.60, 0.070,
    ),
    SfxSpec(
        "fire", "world",
        f"sudden fierce flame burst ignition whoosh, crisp fire crackle, {BASE_SFX_DIR}",
        0.6, 0.46, -4.2, -16.5, 0.60,
    ),
    SfxSpec(
        "zap", "world",
        f"sharp crackling high-voltage lightning arc zap strike, electric snap, {BASE_SFX_DIR}",
        0.6, 0.42, -3.4, -15.5, 0.60,
    ),
    SfxSpec(
        "ice_hit", "world",
        f"frozen frost crystal shatter impact, crisp icy crack and chill chime, {BASE_SFX_DIR}",
        0.5, 0.32, -3.4, -15.5, 0.60,
    ),
    SfxSpec(
        "poison_hit", "world",
        f"toxic acid venom splash sizzle impact, wet corrosive hiss, {BASE_SFX_DIR}",
        0.5, 0.36, -4.2, -16.5, 0.60,
    ),
    SfxSpec(
        "portal_open", "world",
        f"mystical dungeon stone portal awakening, deep resonant shimmer whoosh, {BASE_TONAL_DIR}",
        1.1, 0.90, -3.2, -15.0, 0.55, 0.080,
    ),

    # =========================================================================
    # UI (9 SFX — taverna, economia, interface e fim de run)
    # =========================================================================
    SfxSpec(
        "chest", "ui",
        f"wooden dungeon treasure chest iron latch unlocking and creak open with golden shimmer, {BASE_SFX_DIR}",
        0.6, 0.44, -4.2, -16.5, 0.55,
    ),
    SfxSpec(
        "heal", "ui",
        f"warm golden sanctuary healing chime wash, gentle restorative sparkle, {BASE_TONAL_DIR}",
        0.8, 0.58, -4.2, -16.5, 0.55,
    ),
    SfxSpec(
        "pickup", "ui",
        f"crisp small crystal gem and gold coin clink pickup chime, short bright glint, {BASE_TONAL_DIR}",
        0.5, 0.22, -5.8, -18.5, 0.60,
    ),
    SfxSpec(
        "purchase", "ui",
        f"heavy pouch of gold coins clinking in medieval tavern trade, crisp coin rattle, {BASE_SFX_DIR}",
        0.5, 0.36, -4.5, -16.5, 0.60,
    ),
    SfxSpec(
        "level_up", "ui",
        f"heroic ascending golden Celtic harp arpeggio chord stinger, warm bright triumph, {BASE_TONAL_DIR}",
        0.9, 0.65, -3.2, -15.0, 0.60, 0.070,
    ),
    SfxSpec(
        "ui_click", "ui",
        f"clean subtle wooden and brass medieval UI button click, ultra short tactile tick, {BASE_SFX_DIR}",
        0.5, 0.14, -6.5, -19.5, 0.65, 0.035,
    ),
    SfxSpec(
        "ui_confirm", "ui",
        f"warm resonant brass and harp UI confirmation chime, crisp medieval menu accept, {BASE_TONAL_DIR}",
        0.5, 0.32, -5.0, -17.5, 0.60,
    ),
    SfxSpec(
        "victory", "ui",
        f"triumphant short medieval victory stinger, bright golden harp chord and warm bronze gong, {BASE_TONAL_DIR}",
        1.5, 1.25, -2.2, -14.0, 0.60, 0.090,
    ),
    SfxSpec(
        "defeat", "ui",
        f"somber tragic medieval defeat stinger, deep dark low gong and mournful descending resonance, {BASE_TONAL_DIR}",
        1.5, 1.25, -2.2, -14.0, 0.60, 0.090,
    ),
]


class McpRpcError(RuntimeError):
    """Erro retornado pelo servidor MCP ou camada de transporte."""


class QuotaOrRateLimitError(RuntimeError):
    """Erro indicando falta de créditos/cota ou rate limit na ElevenLabs."""


def is_quota_error(msg: str) -> bool:
    low = msg.lower()
    keywords = (
        "quota",
        "credit",
        "insufficient",
        "limit exceeded",
        "rate limit",
        "429",
        "402",
        "payment required",
        "subscription",
        "character limit",
    )
    return any(k in low for k in keywords)


class McpStdioClient:
    """Cliente JSON-RPC 2.0 MCP sobre stdio usando mcp-remote."""

    def __init__(self, url: str = MCP_URL, init_timeout: float = 240.0) -> None:
        self.url = url
        self.init_timeout = init_timeout
        self.proc: subprocess.Popen[str] | None = None
        self._rx_queue: queue.Queue[dict[str, Any] | None] = queue.Queue()
        self._req_id = 0
        self._stderr_lines: list[str] = []

    def __enter__(self) -> "McpStdioClient":
        self.start()
        return self

    def __exit__(self, exc_type: Any, exc: Any, tb: Any) -> None:
        self.close()

    def start(self) -> None:
        npx_cmd = shutil.which("npx.cmd") or shutil.which("npx")
        if not npx_cmd:
            raise McpRpcError("npx.cmd / npx não encontrado no PATH.")
        cmd = [npx_cmd, "-y", "mcp-remote", self.url]
        self.proc = subprocess.Popen(
            cmd,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            errors="replace",
            bufsize=1,
        )
        threading.Thread(target=self._read_stdout, daemon=True).start()
        threading.Thread(target=self._read_stderr, daemon=True).start()

        init_res = self._request(
            "initialize",
            {
                "protocolVersion": "2025-03-26",
                "capabilities": {},
                "clientInfo": {"name": "lions-harp-sfx", "version": "1.0"},
            },
            timeout=self.init_timeout,
        )
        server_info = init_res.get("serverInfo", {})
        proto = init_res.get("protocolVersion", "?")
        print(
            f"[MCP] Conectado: {server_info.get('name', 'unknown')} "
            f"(protocol {proto})",
            flush=True,
        )
        self._notify("notifications/initialized", {})

    def _read_stdout(self) -> None:
        assert self.proc is not None and self.proc.stdout is not None
        try:
            for line in self.proc.stdout:
                s = line.strip()
                if not s:
                    continue
                try:
                    msg = json.loads(s)
                    self._rx_queue.put(msg)
                except json.JSONDecodeError:
                    print(f"[MCP stdout raw] {s[:160]}", flush=True)
        finally:
            self._rx_queue.put(None)

    def _read_stderr(self) -> None:
        assert self.proc is not None and self.proc.stderr is not None
        for line in self.proc.stderr:
            s = line.rstrip("\r\n")
            if not s:
                continue
            self._stderr_lines.append(s)
            print(f"[mcp-remote] {s}", flush=True)

    def _send(self, payload: dict[str, Any]) -> None:
        if self.proc is None or self.proc.stdin is None or self.proc.poll() is not None:
            raise McpRpcError("Processo mcp-remote encerrado inesperadamente.")
        raw = json.dumps(payload, ensure_ascii=False)
        self.proc.stdin.write(raw + "\n")
        self.proc.stdin.flush()

    def _notify(self, method: str, params: dict[str, Any] | None = None) -> None:
        msg: dict[str, Any] = {"jsonrpc": "2.0", "method": method}
        if params is not None:
            msg["params"] = params
        self._send(msg)

    def _request(
        self, method: str, params: dict[str, Any] | None = None, timeout: float = 90.0
    ) -> dict[str, Any]:
        self._req_id += 1
        req_id = self._req_id
        msg: dict[str, Any] = {"jsonrpc": "2.0", "id": req_id, "method": method}
        if params is not None:
            msg["params"] = params
        self._send(msg)

        deadline = time.monotonic() + timeout
        while True:
            rem = deadline - time.monotonic()
            if rem <= 0:
                raise McpRpcError(
                    f"Timeout ({timeout:.0f}s) aguardando resposta de '{method}'."
                )
            try:
                rx = self._rx_queue.get(timeout=min(1.0, rem))
            except queue.Empty:
                if self.proc is not None and self.proc.poll() is not None:
                    raise McpRpcError(
                        f"mcp-remote encerrou com código {self.proc.returncode} "
                        f"durante '{method}'."
                    )
                continue
            if rx is None:
                raise McpRpcError(f"EOF em stdout durante '{method}'.")
            if rx.get("id") != req_id:
                continue
            if "error" in rx:
                err = rx["error"]
                raise McpRpcError(
                    f"Erro JSON-RPC em '{method}': {json.dumps(err, ensure_ascii=False)}"
                )
            return rx.get("result", {})

    def list_tools(self) -> list[dict[str, Any]]:
        tools: list[dict[str, Any]] = []
        cursor: str | None = None
        while True:
            params: dict[str, Any] = {}
            if cursor:
                params["cursor"] = cursor
            res = self._request("tools/list", params, timeout=45.0)
            tools.extend(res.get("tools", []))
            cursor = res.get("nextCursor")
            if not cursor:
                break
        return tools

    def call_tool(
        self, name: str, arguments: dict[str, Any], timeout: float = 120.0
    ) -> dict[str, Any]:
        return self._request(
            "tools/call",
            {"name": name, "arguments": arguments},
            timeout=timeout,
        )

    def close(self) -> None:
        if self.proc is None:
            return
        try:
            if self.proc.stdin:
                self.proc.stdin.close()
        except OSError:
            pass
        try:
            self.proc.wait(timeout=3.0)
        except subprocess.TimeoutExpired:
            self.proc.terminate()
            try:
                self.proc.wait(timeout=2.0)
            except subprocess.TimeoutExpired:
                self.proc.kill()
        self.proc = None


def pick_sfx_tool(
    tools: list[dict[str, Any]], override: str | None = None
) -> dict[str, Any]:
    if override:
        for t in tools:
            if t.get("name") == override:
                return t
        raise McpRpcError(f"Ferramenta '{override}' não encontrada em tools/list.")

    ranked: list[tuple[int, dict[str, Any]]] = []
    for t in tools:
        name = str(t.get("name", "")).lower()
        desc = str(t.get("description", "")).lower()
        score = 0
        if "sound_effect" in name or "sound_effects" in name:
            score += 100
        if "sfx" in name:
            score += 80
        if "text_to_sound" in name or "sound" in name:
            score += 50
        if "sound effect" in desc:
            score += 30
        if "music" in name or "speech" in name or "voice" in name:
            score -= 40
        if score > 0:
            ranked.append((score, t))

    if not ranked:
        names = ", ".join(str(t.get("name")) for t in tools)
        raise McpRpcError(
            f"Nenhuma ferramenta de sound effects encontrada em tools/list ({names})."
        )
    ranked.sort(key=lambda item: item[0], reverse=True)
    return ranked[0][1]


def build_tool_arguments(
    tool_schema: dict[str, Any], spec: SfxSpec, raw_hint_dir: Path
) -> dict[str, Any]:
    """Constrói argumentos compatíveis com o inputSchema real do servidor MCP."""
    props: dict[str, Any] = tool_schema.get("properties", {}) or {}
    args: dict[str, Any] = {}

    if "text" in props:
        args["text"] = spec.prompt
    elif "prompt" in props:
        args["prompt"] = spec.prompt
    else:
        required = tool_schema.get("required", []) or []
        if required:
            args[required[0]] = spec.prompt

    if "duration_seconds" in props:
        dur_schema = props["duration_seconds"]
        val = spec.dur_req
        if isinstance(dur_schema, dict):
            lo = dur_schema.get("minimum")
            hi = dur_schema.get("maximum")
            if isinstance(lo, (int, float)):
                val = max(float(lo), val)
            if isinstance(hi, (int, float)):
                val = min(float(hi), val)
        args["duration_seconds"] = round(val, 2)

    if "prompt_influence" in props:
        args["prompt_influence"] = spec.prompt_influence

    if "loop" in props:
        args["loop"] = False

    if "output_format" in props:
        fmt_schema = props["output_format"]
        enum_vals = fmt_schema.get("enum") if isinstance(fmt_schema, dict) else None
        if isinstance(enum_vals, list):
            for preferred in ("pcm_44100", "mp3_44100_192", "mp3_44100_128", "wav"):
                if preferred in enum_vals:
                    args["output_format"] = preferred
                    break
        else:
            args["output_format"] = "mp3_44100_128"

    if "output_directory" in props:
        raw_hint_dir.mkdir(parents=True, exist_ok=True)
        args["output_directory"] = str(raw_hint_dir)

    return args


def _ext_from_mime(mime: str | None, default: str = ".mp3") -> str:
    if not mime:
        return default
    m = mime.lower()
    if "wav" in m or "pcm" in m:
        return ".wav"
    if "ogg" in m or "opus" in m:
        return ".ogg"
    if "flac" in m:
        return ".flac"
    if "mpeg" in m or "mp3" in m:
        return ".mp3"
    return default


def _looks_like_audio_bytes(data: bytes) -> str | None:
    if len(data) < 16:
        return None
    if data[:4] == b"RIFF" and data[8:12] == b"WAVE":
        return ".wav"
    if data[:4] == b"OggS":
        return ".ogg"
    if data[:4] == b"fLaC":
        return ".flac"
    if data[:3] == b"ID3" or (data[0] == 0xFF and (data[1] & 0xE0) == 0xE0):
        return ".mp3"
    return None


def summarize_mcp_result(result: dict[str, Any]) -> str:
    parts: list[str] = [f"isError={bool(result.get('isError', False))}"]
    for idx, item in enumerate(result.get("content", []) or []):
        if not isinstance(item, dict):
            parts.append(f"[{idx}]={type(item).__name__}")
            continue
        itype = item.get("type", "?")
        if itype == "audio":
            data_str = str(item.get("data", ""))
            parts.append(
                f"[{idx}] audio mime={item.get('mimeType')} b64_len={len(data_str)}"
            )
        elif itype == "resource":
            res = item.get("resource", {}) or {}
            blob = str(res.get("blob", ""))
            parts.append(
                f"[{idx}] resource uri={res.get('uri')} mime={res.get('mimeType')} blob_len={len(blob)}"
            )
        elif itype == "text":
            txt = str(item.get("text", ""))
            preview = txt[:180].replace("\n", " ")
            parts.append(f"[{idx}] text(len={len(txt)}): {preview!r}")
        else:
            parts.append(f"[{idx}] {itype}: keys={list(item.keys())}")
    if "structuredContent" in result:
        sc = result["structuredContent"]
        if isinstance(sc, dict):
            parts.append(f"structuredContent keys={list(sc.keys())}")
    return " | ".join(parts)


def _download_url(url: str) -> tuple[bytes, str]:
    req = urllib.request.Request(url, headers={"User-Agent": "lions-harp-sfx/1.0"})
    with urllib.request.urlopen(req, timeout=60.0) as resp:
        ctype = resp.headers.get("Content-Type", "")
        data = resp.read()
    ext = _looks_like_audio_bytes(data) or _ext_from_mime(ctype, ".mp3")
    return data, ext


def _try_extract_from_obj(obj: Any) -> tuple[bytes, str] | None:
    if isinstance(obj, dict):
        for key in ("audio_base64", "audio", "data", "blob"):
            val = obj.get(key)
            if isinstance(val, str) and len(val) > 128:
                try:
                    raw = base64.b64decode(val, validate=False)
                    ext = _looks_like_audio_bytes(raw) or _ext_from_mime(
                        obj.get("mimeType"), ".mp3"
                    )
                    if len(raw) > 256:
                        return raw, ext
                except Exception:
                    pass
        for key in ("url", "audio_url", "download_url", "signed_url"):
            val = obj.get(key)
            if isinstance(val, str) and val.startswith(("http://", "https://")):
                return _download_url(val)
        for key in ("file_path", "path", "output_path", "filename"):
            val = obj.get(key)
            if isinstance(val, str):
                p = Path(val)
                if p.is_file():
                    return p.read_bytes(), p.suffix or ".mp3"
    return None


def extract_audio_from_result(result: dict[str, Any]) -> tuple[bytes, str]:
    """Extrai bytes de áudio + extensão a partir de um resultado tools/call MCP."""
    if result.get("isError"):
        texts = [
            str(item.get("text", ""))
            for item in result.get("content", []) or []
            if isinstance(item, dict) and item.get("type") == "text"
        ]
        msg = " ".join(texts).strip() or summarize_mcp_result(result)
        if is_quota_error(msg):
            raise QuotaOrRateLimitError(msg)
        raise McpRpcError(f"Tool retornou erro: {msg}")

    sc = result.get("structuredContent")
    if sc is not None:
        got = _try_extract_from_obj(sc)
        if got:
            return got

    text_chunks: list[str] = []
    for item in result.get("content", []) or []:
        if not isinstance(item, dict):
            continue
        itype = item.get("type")
        if itype == "audio" and item.get("data"):
            raw = base64.b64decode(item["data"])
            ext = _looks_like_audio_bytes(raw) or _ext_from_mime(
                item.get("mimeType"), ".mp3"
            )
            return raw, ext
        if itype == "resource":
            res = item.get("resource", {}) or {}
            if res.get("blob"):
                raw = base64.b64decode(res["blob"])
                ext = _looks_like_audio_bytes(raw) or _ext_from_mime(
                    res.get("mimeType"), ".mp3"
                )
                return raw, ext
            uri = str(res.get("uri", ""))
            if uri.startswith(("http://", "https://")):
                return _download_url(uri)
            if uri.startswith("file://"):
                p = Path(uri.removeprefix("file://").lstrip("/"))
                if p.is_file():
                    return p.read_bytes(), p.suffix or ".mp3"
        if itype == "text":
            txt = str(item.get("text", "")).strip()
            text_chunks.append(txt)
            if txt.startswith("{") or txt.startswith("["):
                try:
                    parsed = json.loads(txt)
                    got = _try_extract_from_obj(parsed)
                    if got:
                        return got
                except json.JSONDecodeError:
                    pass
            m_url = re.search(r"https?://[^\s\"'<>]+", txt)
            if m_url:
                return _download_url(m_url.group(0))
            m_path = re.search(
                r"([A-Za-z]:\\[^\s\"'<>]+\.(?:mp3|wav|ogg|flac|opus)|/[^\s\"'<>]+\.(?:mp3|wav|ogg|flac|opus))",
                txt,
                flags=re.IGNORECASE,
            )
            if m_path:
                p = Path(m_path.group(1))
                if p.is_file():
                    return p.read_bytes(), p.suffix.lower()

    joined = " ".join(text_chunks).strip()
    if is_quota_error(joined):
        raise QuotaOrRateLimitError(joined)
    raise McpRpcError(
        "Não foi possível extrair áudio da resposta MCP: "
        + summarize_mcp_result(result)
    )


def find_cached_raw(name: str) -> Path | None:
    if not RAW_DIR.exists():
        return None
    for ext in (".wav", ".mp3", ".ogg", ".flac", ".opus"):
        p = RAW_DIR / f"{name}{ext}"
        if p.is_file() and p.stat().st_size > 256:
            return p
    return None


def measure_wav_stats(wav_path: Path) -> tuple[float, float, float]:
    """Retorna (duration_s, peak_dbfs, rms_dbfs)."""
    with wave.open(str(wav_path), "rb") as wf:
        rate = wf.getframerate()
        nframes = wf.getnframes()
        raw = wf.readframes(nframes)
    dur = nframes / float(rate) if rate > 0 else 0.0
    if not raw:
        return dur, -96.0, -96.0
    samples = array.array("h", raw)
    n = len(samples)
    if n == 0:
        return dur, -96.0, -96.0
    peak = max(abs(s) for s in samples)
    sq_sum = 0.0
    for s in samples:
        sq_sum += float(s) * float(s)
    rms = math.sqrt(sq_sum / n)
    peak_db = 20.0 * math.log10(max(1, peak) / 32768.0)
    rms_db = 20.0 * math.log10(max(1.0, rms) / 32768.0)
    return dur, peak_db, rms_db


def master_to_wav(raw_path: Path, spec: SfxSpec) -> tuple[float, float, float]:
    """Masteriza um áudio bruto para 44.1 kHz / 16-bit PCM mono com loudness uniforme."""
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    dst = OUT_DIR / f"{spec.name}.wav"
    tmp = OUT_DIR / f"_tmp_{spec.name}.wav"

    fade_start = max(0.03, spec.max_dur - spec.fade_out)
    filters = [
        "highpass=f=35",
        "silenceremove=start_periods=1:start_threshold=-40dB:start_silence=0.003",
        "aresample=44100",
        f"atrim=0:{spec.max_dur:.3f}",
        f"afade=t=out:st={fade_start:.3f}:d={spec.fade_out:.3f}",
    ]
    cmd1 = [
        "ffmpeg", "-y", "-v", "error", "-i", str(raw_path),
        "-ac", "1", "-af", ",".join(filters),
        "-c:a", "pcm_s16le", "-ar", "44100", str(tmp),
    ]
    subprocess.run(cmd1, check=True)

    dur1, cur_peak_db, cur_rms_db = measure_wav_stats(tmp)
    # Se silenceremove deixou o clipe curto demais (raro), refaz sem silenceremove agressivo.
    if dur1 < 0.06:
        tmp.unlink(missing_ok=True)
        filters_fallback = [
            "highpass=f=35",
            "aresample=44100",
            f"atrim=0:{spec.max_dur:.3f}",
            f"afade=t=out:st={fade_start:.3f}:d={spec.fade_out:.3f}",
        ]
        subprocess.run(
            [
                "ffmpeg", "-y", "-v", "error", "-i", str(raw_path),
                "-ac", "1", "-af", ",".join(filters_fallback),
                "-c:a", "pcm_s16le", "-ar", "44100", str(tmp),
            ],
            check=True,
        )
        dur1, cur_peak_db, cur_rms_db = measure_wav_stats(tmp)

    # Compressão dinâmica suave em sons com crest-factor alto (> 15 dB) para corpo consistente.
    if cur_peak_db - cur_rms_db > 15.0:
        tmp_comp = OUT_DIR / f"_tmp_comp_{spec.name}.wav"
        pre_gain_lin = math.pow(10.0, (-3.0 - cur_peak_db) / 20.0)
        subprocess.run(
            [
                "ffmpeg", "-y", "-v", "error", "-i", str(tmp),
                "-af", f"volume={pre_gain_lin:.5f},acompressor=threshold=-20dB:ratio=4.0:attack=2:release=45:makeup=1",
                "-c:a", "pcm_s16le", "-ar", "44100", str(tmp_comp),
            ],
            check=True,
        )
        tmp_comp.replace(tmp)
        dur1, cur_peak_db, cur_rms_db = measure_wav_stats(tmp)

    # Ganho combinado: busca alinhar o RMS percebido da categoria sem ultrapassar o teto de pico.
    gain_for_rms_db = spec.rms_db - cur_rms_db
    max_gain_for_peak_db = spec.peak_db - cur_peak_db
    applied_gain_db = min(gain_for_rms_db, max_gain_for_peak_db)
    # Evita ganho absurdo caso um arquivo seja quase silêncio.
    applied_gain_db = max(-24.0, min(24.0, applied_gain_db))
    gain_lin = math.pow(10.0, applied_gain_db / 20.0)

    tmp_out = OUT_DIR / f"_tmp_out_{spec.name}.wav"
    cmd2 = [
        "ffmpeg", "-y", "-v", "error", "-i", str(tmp),
        "-af", f"volume={gain_lin:.5f},alimiter=limit=0.95",
        "-c:a", "pcm_s16le", "-ar", "44100", str(tmp_out),
    ]
    subprocess.run(cmd2, check=True)
    tmp.unlink(missing_ok=True)
    for _try in range(4):
        try:
            tmp_out.replace(dst)
            break
        except PermissionError:
            time.sleep(0.15)
    else:
        tmp_out.replace(dst)

    dur, peak_db, rms_db = measure_wav_stats(dst)
    if dur <= 0.06:
        raise RuntimeError(f"Auditoria falhou ({spec.name}): duração muito curta ({dur:.3f}s)")
    if peak_db < -35.0:
        raise RuntimeError(f"Auditoria falhou ({spec.name}): som quase mudo ({peak_db:.1f} dBFS)")
    if peak_db > -0.1:
        raise RuntimeError(f"Auditoria falhou ({spec.name}): risco de clipping ({peak_db:.2f} dBFS)")
    return dur, peak_db, rms_db


def generate_via_rest(spec: SfxSpec, api_key: str) -> tuple[bytes, str, int]:
    """Gera SFX via API REST oficial ElevenLabs (xi-api-key) usando v3 com fallback v2."""
    models = ("eleven_text_to_sound_v3", "eleven_text_to_sound_v2")
    last_err: Exception | None = None

    for m_idx, model_id in enumerate(models):
        payload = json.dumps(
            {
                "text": spec.prompt,
                "model_id": model_id,
                "duration_seconds": round(spec.dur_req, 2),
                "prompt_influence": spec.prompt_influence,
            },
            ensure_ascii=False,
        ).encode("utf-8")

        for attempt in range(2):
            req = urllib.request.Request(
                REST_SFX_URL,
                data=payload,
                method="POST",
                headers={
                    "xi-api-key": api_key,
                    "Content-Type": "application/json",
                    "Accept": "audio/mpeg",
                },
            )
            try:
                with urllib.request.urlopen(req, timeout=120.0) as resp:
                    data = resp.read()
                    ctype = resp.headers.get("Content-Type", "")
                    raw_cost = resp.headers.get("character-cost") or resp.headers.get("Character-Cost") or "0"
                    try:
                        cost = int(raw_cost)
                    except ValueError:
                        cost = 0
                ext = _looks_like_audio_bytes(data) or _ext_from_mime(ctype, ".mp3")
                return data, ext, cost
            except urllib.error.HTTPError as he:
                body = he.read().decode("utf-8", errors="replace")[:350]
                low_body = body.lower()
                if he.code in (400, 422) and m_idx == 0 and ("model" in low_body or "model_id" in low_body):
                    print(f"  [REST] model_id={model_id} não aceito; tentando fallback v2...", flush=True)
                    last_err = he
                    break
                if he.code == 429 and attempt == 0 and not any(
                    k in low_body for k in ("quota", "insufficient", "credit", "limit exceeded")
                ):
                    print("  [REST] HTTP 429 transitório; aguardando 3.0s...", flush=True)
                    time.sleep(3.0)
                    continue
                if he.code in (402, 429) or is_quota_error(body):
                    raise QuotaOrRateLimitError(f"HTTP {he.code}: {body}") from he
                if he.code in (401, 403):
                    raise McpRpcError(
                        f"Autenticação REST recusada (HTTP {he.code}): verifique ELEVENLABS_API_KEY e permissão Sound Effects. {body}"
                    ) from he
                raise McpRpcError(f"Erro HTTP {he.code} na ElevenLabs REST: {body}") from he

    raise McpRpcError(f"Falha ao gerar SFX na ElevenLabs REST: {last_err}")


def select_specs(args: argparse.Namespace) -> list[SfxSpec]:
    by_name = {s.name: s for s in CATALOG}
    if args.test_one:
        if args.test_one not in by_name:
            raise SystemExit(f"SFX desconhecido: {args.test_one}")
        return [by_name[args.test_one]]
    if args.only:
        names = [n.strip() for n in args.only.split(",") if n.strip()]
        missing = [n for n in names if n not in by_name]
        if missing:
            raise SystemExit(f"SFX desconhecidos em --only: {', '.join(missing)}")
        return [by_name[n] for n in names]
    if args.batch == "all":
        return list(CATALOG)
    return [s for s in CATALOG if s.batch == args.batch]


def main() -> int:
    # Verificação de integridade do catálogo contra os 51 arquivos do jogo.
    assert len(CATALOG) == 51, f"Esperado 51 SFX, encontrado {len(CATALOG)}"
    assert len({s.name for s in CATALOG}) == 51, "Nomes duplicados no catálogo"

    parser = argparse.ArgumentParser(
        description="Gera e masteriza SFX do Lion's Harp via ElevenLabs MCP."
    )
    parser.add_argument("--list-tools", action="store_true", help="Conecta no MCP e lista tools/schemas.")
    parser.add_argument("--test-one", type=str, help="Gera e masteriza apenas 1 SFX pelo nome.")
    parser.add_argument(
        "--batch", choices=("combat", "world", "ui", "all"), default="combat",
        help="Lote a gerar/masterizar.",
    )
    parser.add_argument("--only", type=str, help="Lista separada por vírgula de SFX específicos.")
    parser.add_argument("--force", action="store_true", help="Regenera mesmo se existir no cache raw.")
    parser.add_argument("--remaster-only", action="store_true", help="Apenas remasteriza brutos já cacheados.")
    parser.add_argument("--tool", type=str, help="Nome explícito da ferramenta MCP a chamar.")
    parser.add_argument("--rest", action="store_true", help="Usa API REST oficial (/v1/sound-generation) com ELEVENLABS_API_KEY.")
    parser.add_argument("--init-timeout", type=float, default=240.0, help="Timeout do handshake/OAuth em segundos.")
    args = parser.parse_args()

    if args.remaster_only:
        specs = select_specs(args)
        remastered = 0
        for spec in specs:
            raw_p = find_cached_raw(spec.name)
            if not raw_p:
                print(f"SKIP {spec.name:16s} (sem bruto em {RAW_DIR})")
                continue
            dur, pk, rms = master_to_wav(raw_p, spec)
            print(f"MASTER {spec.name:16s} | {dur:.2f}s | peak {pk:+5.1f} dBFS | rms {rms:+5.1f} dBFS")
            remastered += 1
        print(f"Remasterizados: {remastered}/{len(specs)}")
        return 0

    RAW_DIR.mkdir(parents=True, exist_ok=True)
    specs = select_specs(args) if not args.list_tools else []

    api_key = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    use_rest = (args.rest or bool(api_key)) and not args.list_tools
    if use_rest:
        if not api_key:
            raise SystemExit("ELEVENLABS_API_KEY não definida no ambiente para modo --rest.")
        print("[REST] Gerando SFX via https://api.elevenlabs.io/v1/sound-generation (v3 -> fallback v2)", flush=True)
        generated = 0
        cached_hits = 0
        total_cost = 0
        mastered: list[tuple[str, float, float, float]] = []
        stopped_quota = False
        for idx, spec in enumerate(specs, start=1):
            raw_p = None if args.force else find_cached_raw(spec.name)
            if raw_p is not None:
                cached_hits += 1
                print(f"[{idx}/{len(specs)}] CACHE {spec.name} -> {raw_p.name}", flush=True)
            else:
                print(f"[{idx}/{len(specs)}] GEN {spec.name} (dur={spec.dur_req:.2f}s)...", flush=True)
                try:
                    raw_bytes, ext, cost = generate_via_rest(spec, api_key)
                except QuotaOrRateLimitError as qe:
                    print(f"[AVISO COTA/RATE] Parando geração de forma limpa: {qe}", flush=True)
                    stopped_quota = True
                    break
                total_cost += cost
                raw_p = RAW_DIR / f"{spec.name}{ext}"
                raw_p.write_bytes(raw_bytes)
                generated += 1
                cost_tag = f", cost={cost} cr" if cost else ""
                print(f"  -> salvo bruto {raw_p.name} ({len(raw_bytes)} bytes{cost_tag})", flush=True)
                if idx < len(specs):
                    time.sleep(0.25)

            dur, pk, rms = master_to_wav(raw_p, spec)
            mastered.append((spec.name, dur, pk, rms))
            print(
                f"  -> WAV {spec.name:16s} | {dur:.2f}s | peak {pk:+5.1f} dBFS | rms {rms:+5.1f} dBFS",
                flush=True,
            )

        print("\n=== RESUMO ===", flush=True)
        print(
            f"Gerados agora: {generated} | Do cache: {cached_hits} | Masterizados: {len(mastered)}/{len(specs)} | Créditos: {total_cost}",
            flush=True,
        )
        if stopped_quota:
            print("Encerrado antecipadamente por limite de créditos/cota; arquivos anteriores preservados.", flush=True)
            return 2 if generated == 0 and cached_hits == 0 else 0
        return 0

    with McpStdioClient(MCP_URL, init_timeout=args.init_timeout) as client:
        tools = client.list_tools()
        print(f"[MCP] {len(tools)} ferramenta(s) disponível(is):", flush=True)
        for t in tools:
            tname = str(t.get("name", ""))
            tdesc = str(t.get("description", "")).strip().replace("\n", " ")
            if args.list_tools or any(k in tname.lower() or k in tdesc.lower() for k in ("sound", "sfx", "audio")):
                print(f"  - {tname}: {tdesc[:180]}", flush=True)
                if args.list_tools:
                    print(
                        "    inputSchema="
                        + json.dumps(t.get("inputSchema", {}), ensure_ascii=False, indent=2),
                        flush=True,
                    )

        if args.list_tools:
            return 0

        sfx_tool = pick_sfx_tool(tools, args.tool)
        tool_name = str(sfx_tool["name"])
        schema = sfx_tool.get("inputSchema", {}) or {}
        print(f"[MCP] Ferramenta selecionada: {tool_name}", flush=True)

        generated = 0
        cached_hits = 0
        mastered: list[tuple[str, float, float, float]] = []
        stopped_quota = False

        for idx, spec in enumerate(specs, start=1):
            raw_p = None if args.force else find_cached_raw(spec.name)
            if raw_p is not None:
                cached_hits += 1
                print(f"[{idx}/{len(specs)}] CACHE {spec.name} -> {raw_p.name}", flush=True)
            else:
                call_args = build_tool_arguments(schema, spec, SCRATCH_OUT_DIR)
                print(
                    f"[{idx}/{len(specs)}] GEN {spec.name} (dur={call_args.get('duration_seconds')}s)...",
                    flush=True,
                )
                try:
                    res = client.call_tool(tool_name, call_args, timeout=120.0)
                    if args.test_one:
                        print(f"[TEST-ONE RESUMO] {summarize_mcp_result(res)}", flush=True)
                    raw_bytes, ext = extract_audio_from_result(res)
                except QuotaOrRateLimitError as qe:
                    print(f"[AVISO COTA/RATE] Parando geração de forma limpa: {qe}", flush=True)
                    stopped_quota = True
                    break
                except McpRpcError as me:
                    if is_quota_error(str(me)):
                        print(f"[AVISO COTA] Parando geração de forma limpa: {me}", flush=True)
                        stopped_quota = True
                        break
                    raise

                raw_p = RAW_DIR / f"{spec.name}{ext}"
                raw_p.write_bytes(raw_bytes)
                generated += 1
                print(f"  -> salvo bruto {raw_p.name} ({len(raw_bytes)} bytes)", flush=True)

            dur, pk, rms = master_to_wav(raw_p, spec)
            mastered.append((spec.name, dur, pk, rms))
            print(
                f"  -> WAV {spec.name:16s} | {dur:.2f}s | peak {pk:+5.1f} dBFS | rms {rms:+5.1f} dBFS",
                flush=True,
            )

        print("\n=== RESUMO ===", flush=True)
        print(
            f"Gerados agora: {generated} | Do cache: {cached_hits} | Masterizados: {len(mastered)}/{len(specs)}",
            flush=True,
        )
        if stopped_quota:
            print("Encerrado antecipadamente por limite de créditos/cota; arquivos anteriores preservados.", flush=True)
            return 2 if generated == 0 and cached_hits == 0 else 0
    return 0


if __name__ == "__main__":
    sys.exit(main())
