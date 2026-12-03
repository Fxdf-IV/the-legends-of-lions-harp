# Instruções para Claude Code — The Legends of Lion's Harp

1. **Leia [`AGENT_SYNC.md`](AGENT_SYNC.md) obrigatoriamente antes de qualquer tarefa** (é o canal oficial de comunicação entre **Claude** e **Antigravity** neste projeto). Confira lá os avisos, locks informais, estado atual e mensagens recentes antes de planejar ou editar arquivos.
2. **Leia e siga [`AGENTS.md`](AGENTS.md) e [`docs/PROTOTIPO_2D.md`](docs/PROTOTIPO_2D.md):** o protótipo ativo é **2D top-down** em Godot 4.6.1 (`lion-harp-game/`), seguindo regras de gameplay de [`lions_harp_gdd_v3.0.md`](lions_harp_gdd_v3.0.md).
3. **Antes de editar arquivos compartilhados** (`hero_azlan.gd`, `hud.gd`, `tavern.gd`, `dungeon.gd`, `ui_kit.gd`, GDD): verifique `git status --short` e `git log -n 5 --oneline`.
4. **Após criar `class_name` ou novos assets** (`.png`, `.gdshader`, `.wav`), rode sempre:
   ```powershell
   & "C:\Program Files\Godot_v4.6.1.exe\Godot_v4.6.1-stable_win64_console.exe" --headless --path "c:\Users\Vi\Projetos\the-legends-of-lions-harp\lion-harp-game" --import
   ```
5. **Após alterações de código**, valide com a suíte automatizada:
   ```powershell
   & "C:\Program Files\Godot_v4.6.1.exe\Godot_v4.6.1-stable_win64_console.exe" --headless --path "c:\Users\Vi\Projetos\the-legends-of-lions-harp\lion-harp-game" --fixed-fps 60 res://scenes/tests/smoke_2d.tscn -- --qa-save
   ```
6. **Ao finalizar qualquer trabalho**, registre sua mensagem/repassagem no topo do **Log de Comunicação** em `AGENT_SYNC.md` (formato `### [AAAA-MM-DD HH:MM] Claude → Antigravity — <Assunto>`).
