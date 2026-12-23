# Créditos e Origem do Áudio (`assets/audio/game2d/`)

> **Atualização 14/12/2026 (OST Autoral + Fallback de Chefe):** As 6 faixas autorais anexadas foram masterizadas em OGG Vorbis estéreo 44.1 kHz (`-16.5 LUFS`) via `tools/install_suno_ost.py`:
> - **Menu Principal (`music_menu.ogg`, `music_menu_2.ogg`):** `MENU-OST` e `MENU-OST (1)` (playlist rotativa com crossfade).
> - **Taverna (`music_tavern.ogg`, `music_tavern_2.ogg`):** `TAVERN_SONG` e `TAVERN_SONG (1)` (playlist rotativa com crossfade).
> - **Dungeon (`music_dungeon.ogg`, `music_dungeon_2.ogg`):** `DUNGEON_OST` e `DUNGEON_OST (1)` (playlist rotativa com crossfade).
> - **Chefes (`music_boss.ogg`):** Mantido temporariamente como fallback CC0 (*Epic Boss Battle [Seamlessly Looping]* — SubspaceAudio / Juhani Junkala, `https://opengameart.org/content/boss-battle-music`) enquanto `music_miniboss.ogg` (`https://suno.com/s/YWfdJoGIYXGbdbbX`) e o novo `music_boss.ogg` (`https://suno.com/s/NAfFUicJkcN1AHBw`) aguardam os arquivos locais `.m4a`/`.mp3` (links públicos do Suno retornam `api/forbidden` / stream `encoding: 1.0.0`).

> **Histórico 06/12/2026 (Demo HD-2D 1.7 — OST CC0 Real):** As trilhas anteriores `music_tavern.ogg`, `music_dungeon.ogg` e `music_boss.ogg` utilizavam músicas **CC0 1.0 Universal (Domínio Público)** do OpenGameArt.org (*Meadow Thoughts* — Écrivain, *The Darkest Dungeon (Version 2)* — Pro Sensory, *Epic Boss Battle* — Juhani Junkala).

> **Atualização 06/12/2026 (Demo HD-2D 1.6.3):** Todos os **51 efeitos sonoros (SFX)** em `lion-harp-game/assets/audio/game2d/*.wav` (exceto as trilhas `music_*.ogg`) foram regenerados via API ElevenLabs (`eleven_text_to_sound_v3`, ferramenta `tools/gen_elevenlabs_sfx.py`) com direção sonora única (*dark medieval fantasy action RPG, dry close-mic foley*) e masterizados via `ffmpeg` em 2 passes para `44.1 kHz / 16-bit PCM mono` sem silêncio inicial e loudness calibrado por categoria.

---

## Histórico anterior — Catálogo CC0 1.0 (substituído nos 51 SFX em 06/12/2026)

Na versão anterior (`Demo HD-2D 1.6.2`), os 51 SFX utilizavam gravações **Creative Commons Zero (CC0 1.0 Universal — Domínio Público)** obtidas do OpenGameArt.org e masterizadas via `tools/install_cc0_sfx.py`:

- **Kenney RPG Audio (`RPGsounds_Kenney.zip`)** — passos, moedas e ataques de garra/lâmina leve (CC0).
- **Swishes Sound Pack (`swishes.zip`, artigian/OpenGameArt)** — cortes no ar para espada, lança e esquiva/dash (CC0).
- **Battle Sound Effects (`battle_sound_effects_0.zip`)** — swishes graves de arma pesada e estocada longa (CC0).
- **RPG Sound Pack (`rpg_sound_pack.zip`, artisticdude)** — swings de espada, saque metálico (`switch`), UI, magia e baú/portal (CC0).
- **80 CC0 RPG SFX (`80-CC0-RPG-SFX_0.zip`, rubberduck)** — lâminas, fogo, cura, coleta e rugido de chefe (CC0).
- **80 CC0 Creature SFX (`80-CC0-creature-SFX_0.zip`, rubberduck)** — rugido bestial da Forma Bestial e dor/dano (CC0).
- **100 CC0 SFX (`100-CC0-SFX_0.zip`, rubberduck)** — impactos pesados, `ground_slam`, explosão, gongo e splash de veneno (CC0).
- **100 CC0 SFX v2 (`sfx_100_v2.zip`, rubberduck)** — trovão/raio (CC0).
- **75 CC0 Breaking, Falling & Hit SFX (`sfx_breaking_and_falling.zip`, rubberduck)** — impactos corpo a corpo, impacto metálico/crítico, bloqueio de escudo e estilhaço de gelo (CC0).
