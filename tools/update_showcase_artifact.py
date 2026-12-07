#!/usr/bin/env python3
"""
Gera o HTML atualizado v28 (Demo HD-2D 1.8) para o showcase localhost
a partir do HTML v27 salvo em steps/538/output.txt, embutindo:
- As folhas corrigidas de caminhada da Espada Longa (sword/walk_side/down/up)
- anim_anchors.json recalculado
- Os novos sprites HD-2D (inimigos, interativos, taverna, pilares de bioma e pickups)
- Ledger de entregas atualizado (1.6.4, 1.7 e 1.8) + vitrine visual na Aba 2
"""

from __future__ import annotations

import base64
import io
import json
from pathlib import Path
from PIL import Image

ROOT = Path(r"c:\Users\Vi\Projetos\the-legends-of-lions-harp")
SPRITES_DIR = ROOT / "lion-harp-game/assets/sprites/game2d"
AZLAN_DIR = SPRITES_DIR / "azlan"
V27_JSON = Path(r"C:\Users\Vi\.gemini\antigravity\brain\95ab0e2a-ea9b-43e8-ac4f-88e3d4e923c5\.system_generated\steps\538\output.txt")
OUT_HTML = Path(r"C:\Users\Vi\.gemini\antigravity\brain\95ab0e2a-ea9b-43e8-ac4f-88e3d4e923c5\scratch\showcase_v29.html")


def encode_webp(path: Path, scale: float = 0.5) -> dict:
    im = Image.open(path).convert("RGBA")
    ow, oh = im.size
    nw = max(1, int(round(ow * scale)))
    nh = max(1, int(round(oh * scale)))
    resized = im.resize((nw, nh), Image.Resampling.LANCZOS) if scale != 1.0 else im
    buf = io.BytesIO()
    resized.save(buf, format="WEBP", quality=90, method=6)
    b64 = base64.b64encode(buf.getvalue()).decode("ascii")
    return {
        "src": f"data:image/webp;base64,{b64}",
        "w": nw,
        "h": nh,
        "orig_w": ow,
        "orig_h": oh,
    }


def main() -> None:
    raw = json.loads(V27_JSON.read_text(encoding="utf-8"))
    html = raw["content"]

    marker = "const DATA = "
    idx = html.find(marker)
    assert idx != -1, "const DATA = not found"
    end_idx = html.find(";\n", idx)
    assert end_idx != -1, "DATA end not found"

    data = json.loads(html[idx + len(marker) : end_idx])

    # 1. Atualizar folhas de walk da espada longa em DATA.sheets
    for rel in ("sword/walk_side.png", "sword/walk_down.png", "sword/walk_up.png"):
        p = AZLAN_DIR / rel
        if p.is_file():
            data["sheets"][rel] = encode_webp(p, scale=0.5)
            print(f"Updated DATA.sheets[{rel}] -> {data['sheets'][rel]['orig_w']}x{data['sheets'][rel]['orig_h']}")

    # 2. Atualizar anim_anchors.json
    anchors_path = AZLAN_DIR / "anim_anchors.json"
    if anchors_path.is_file():
        data["anchors"] = json.loads(anchors_path.read_text(encoding="utf-8"))
        print(f"Updated DATA.anchors ({len(data['anchors'])} entries)")

    # 3. Atualizar DATA.props com todos os sprites HD-2D novos
    prop_scales = {
        "forge_3": 0.75,
        "altar_3": 0.75,
        "harp_sign": 0.75,
        "table": 0.75,
        "anvil": 0.75,
        "barrel": 0.85,
        "brazier": 0.85,
        "torch": 1.0,
        "chest_closed": 0.75,
        "chest_open": 0.75,
        "fountain_active": 0.75,
        "fountain_empty": 0.75,
        "altar_lore": 0.75,
        "altar_curse": 0.75,
        "portal_challenge": 0.75,
        "shrine_flame": 0.75,
        "shrine_frost": 0.75,
        "shrine_plague": 0.75,
        "pillar": 0.65,
        "pillar_frost": 0.65,
        "pillar_plague": 0.65,
        "zombie_summoner": 0.65,
        "zombie_ranged": 0.65,
        "zombie_bomber": 0.65,
        "gold": 1.0,
        "xp_gem": 1.0,
        "boss_orb": 1.0,
    }
    for name, sc in prop_scales.items():
        p = SPRITES_DIR / f"{name}.png"
        if p.is_file():
            data["props"][name] = encode_webp(p, scale=sc)
    print(f"Updated DATA.props ({len(data['props'])} items)")

    new_data_json = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    html = html[: idx + len(marker)] + new_data_json + html[end_idx:]

    # 4. Atualizar título, topbar, vitrine HD-2D e Ledger
    html = html.replace(
        "<title>Lion's Harp — v27 · Demo HD-2D 1.6.2 Showcase (Azlan · SFX CC0 Reais + Armas Ampliadas)</title>",
        "<title>Lion's Harp — v29 · Demo HD-2D 1.8.1 Showcase (Walk Nativo Espada Longa · OST CC0 · UI ARPG · Props HD-2D)</title>",
    )
    html = html.replace(
        "<h1>The Legends of Lion's Harp — Demo HD-2D 1.6.2</h1>",
        "<h1>The Legends of Lion's Harp — Demo HD-2D 1.8.1</h1>",
    )
    html = html.replace(
        "<p><strong>Azlan (Leonino Fighter)</strong> · <strong>Ritmo cadenciado → escala até Hades com DES</strong> · <strong>JSON + Painel [F8]</strong> · <strong>SFX CC0 Reais</strong> · <strong>Armas Ampliadas</strong>.</p>",
        "<p><strong>Azlan (Leonino Fighter)</strong> · <strong>Walk Nativo 4-Quadros Espada Longa</strong> · <strong>OST CC0 Estéreo</strong> · <strong>UI/UX ARPG</strong> · <strong>51 SFX ElevenLabs v3</strong> · <strong>Props HD-2D</strong>.</p>",
    )
    html = html.replace(
        '<span class="pill gold">Demo HD-2D 1.6.2 · Azlan Refinado</span>',
        '<span class="pill gold">Demo HD-2D 1.8.1 · Walk Nativo HD-2D</span>',
    )
    html = html.replace(
        '<span class="pill cyan">51 SFX CC0 Reais · Anti-Stacking Mix · BladeTrailFX</span>',
        '<span class="pill cyan">51 SFX ElevenLabs v3 · OST CC0 Estéreo · UI ARPG · Slot Único</span>',
    )

    # Adicionar grid de sprites HD-2D novos na Aba 2 logo abaixo de bossGrid
    arena_hook = '<div class="boss-grid" id="bossGrid"></div>'
    hd2d_section = (
        '<div class="boss-grid" id="bossGrid"></div>\n'
        '      <h3 style="margin:22px 0 8px;font-family:Georgia,serif;color:var(--gold)">Elenco de Sprites HD-2D Novos (1.6.4 – 1.8.1)</h3>\n'
        '      <div class="boss-grid" id="hd2dShowcaseGrid"></div>'
    )
    if 'id="hd2dShowcaseGrid"' not in html:
        html = html.replace(arena_hook, hd2d_section, 1)

    # Ledger entries no topo
    ledger_anchor = '<div class="log-list">\n        <div class="log-item"><strong>Demo 1.6.2'
    new_ledger = (
        '<div class="log-list">\n'
        '        <div class="log-item"><strong>Demo 1.8.1 (v29) — Walk Nativo 4-Quadros da Espada Longa de Azlan + Props HD-2D &amp; Pilares de Bioma</strong><span>Substituídas por completo as folhas anteriores de <code>azlan/sword/walk_side/down/up.png</code> por ciclos nativos de 4 quadros gerados via Google Flow com referências reais do Azlan, segmentados por componentes conectados 2D sem emendas nem partes soltas e normalizados em <code>anim_anchors.json</code>; além dos 21 props/coletáveis HD-2D (<code>forge_0..3</code>, <code>anvil</code>, <code>altar_0..3</code>, <code>table</code>, <code>barrel</code>, <code>harp_sign</code>, <code>brazier</code>, <code>torch</code>, <code>gold</code>, <code>xp_gem</code>, <code>projectile</code>, <code>boss_orb</code>) e pilares <code>pillar_frost</code>/<code>pillar_plague</code> por bioma.</span></div>\n'
        '        <div class="log-item"><strong>Demo 1.7 — OST CC0 Estéreo, Redesign UI/UX ARPG &amp; Upgrade de Mapa</strong><span>3 faixas reais <strong>CC0 1.0</strong> em OGG estéreo 44.1 kHz com loop contínuo (<code>music_tavern.ogg</code>, <code>music_dungeon.ogg</code>, <code>music_boss.ogg</code>); fontes <code>Cinzel-Bold</code> + <code>Inter</code>; 12 molduras 9-slice, bustos do Azlan, 18 ícones pixel art 20x20, barra de vida com trail de dano e slots ARPG no HUD; cards clicáveis por inteiro; cripta no menu; shader <code>floor_breakup.gdshader</code> e caminhos de laje na arena.</span></div>\n'
        '        <div class="log-item"><strong>Demo 1.6.4 — Slot Único, Remaster 51 SFX ElevenLabs v3 &amp; 14 Sprites HD-2D Inimigos/Interativos</strong><span><code>SaveManager.MAX_SLOTS = 1</code>, 51 efeitos sonoros remasterizados via ElevenLabs v3 + <code>ffmpeg</code>, eliminação de fenda horizontal nos joelhos e 14 novos sprites HD-2D (Necromante, Arauto Sombrio, Esporo Explosivo, Baús, Fontes, Altares, Portal, Santuários e Pilar).</span></div>\n'
        '        <div class="log-item"><strong>Demo 1.6.2'
    )
    html = html.replace(ledger_anchor, new_ledger, 1)

    # Script para popular hd2dShowcaseGrid no fim do JS
    end_script_hook = "const hrg = document.getElementById(\"heroRosterGrid\");"
    inject_js = """
const HD2D_GALLERY = [
  { id: "zombie_summoner", name: "Necromante", info: "Inimigo invocador HD-2D alinhado ao Esqueleto Elite" },
  { id: "zombie_ranged", name: "Arauto Sombrio", info: "Sprite dedicado substituindo o antigo placeholder roxo" },
  { id: "zombie_bomber", name: "Esporo Explosivo", info: "Bomba fúngica bioluminescente HD-2D" },
  { id: "chest_closed", name: "Baú de Relíquias", info: "Baú gótico com ferragens douradas (fechado/aberto)" },
  { id: "fountain_active", name: "Fonte de Vitalidade", info: "Bacia octogonal com leão de pedra e água brilhante" },
  { id: "altar_lore", name: "Pedra de Lore", info: "Monólito rúnico sul com gravura de harpa" },
  { id: "altar_curse", name: "Altar de Maldição", info: "Altar sombrio de risco/recompensa" },
  { id: "portal_challenge", name: "Portal de Desafio", info: "Arco portal para ondas cronometradas (+Relíquia)" },
  { id: "shrine_flame", name: "Santuário da Chama", info: "Bioma 0: +20% Dano de Arma (30s)" },
  { id: "shrine_frost", name: "Obelisco Glacial", info: "Bioma 1: +25% Vel. Ataque (30s)" },
  { id: "shrine_plague", name: "Relíquia da Peste", info: "Bioma 2: +30% Ouro & XP (30s)" },
  { id: "pillar", name: "Pilar da Cripta", info: "Coluna gótica padrão (Bioma 0)" },
  { id: "pillar_frost", name: "Pilar Glacial", info: "Coluna com estalactites e gelo (Bioma 1)" },
  { id: "pillar_plague", name: "Pilar da Peste", info: "Coluna com musgo, fungos e fissura tóxica (Bioma 2)" },
  { id: "forge_3", name: "Forja Mestra Nv 3", info: "Forja de pedra da Taverna + fole e tenazes" },
  { id: "anvil", name: "Bigorna do Ferreiro", info: "Bigorna forjada sobre cepo de carvalho" },
  { id: "altar_3", name: "Altar Celestial Nv 3", info: "Altar de progressão permanente na Taverna" },
  { id: "table", name: "Mesa da Taverna", info: "Carvalho com lanterna, pergaminho e caneca" },
  { id: "barrel", name: "Barril de Carvalho", info: "Barril rústico com aros de ferro" },
  { id: "harp_sign", name: "Brasão Lion's Harp", info: "Placa esculpida do Leão & Harpa Celta" },
  { id: "brazier", name: "Braseiro da Arena", info: "Ferro forjado com brasas vivas" },
  { id: "gold", name: "Ouro & Coletáveis", info: "Moedas, Gemas XP e Orbes HD-2D" }
];
const hdGrid = document.getElementById("hd2dShowcaseGrid");
if (hdGrid) {
  HD2D_GALLERY.forEach(item => {
    const p = DATA.props && DATA.props[item.id];
    if (!p) return;
    const c = document.createElement("div");
    c.className = "boss-card";
    c.innerHTML = `<div class="boss-sprite"><img src="${p.src}" alt="${item.name}" /></div><div><h4>${item.name}</h4><p>${item.info}</p></div>`;
    hdGrid.appendChild(c);
  });
}
const hrg = document.getElementById("heroRosterGrid");"""
    if 'const HD2D_GALLERY' not in html:
        html = html.replace(end_script_hook, inject_js, 1)

    OUT_HTML.parent.mkdir(parents=True, exist_ok=True)
    OUT_HTML.write_text(html, encoding="utf-8")
    print(f"Wrote {OUT_HTML} ({len(html) / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
