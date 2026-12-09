# Instruções para Claude Code — The Legends of Lion's Harp

## 0. Os 3 Pilares Inegociáveis (decisão do autor, 08/12/2026)

Valem para **toda** tarefa de arte, animação, VFX, UI e gameplay — sempre, juntos, não só quando forem lembrados:

1. **Fidelidade à identidade visual.** Tudo no jogo precisa parecer parte de **um único universo**. Nada entra numa linguagem visual própria. O padrão de VFX é o da era Azlan, produzido com a biblioteca [`pixelfx`](https://github.com/patch-gg/pixelfx) — efeito **pintado, com brilho que esmaece na borda**; os sprites de personagem seguem **paleta travada e borda dura**. As regras, faixas e o método estão em **[`docs/GUIA_VFX_2D.md`](docs/GUIA_VFX_2D.md) — leitura obrigatória antes de criar ou alterar qualquer VFX/asset.**
2. **Fluidez orgânica.** Animação, sprite e VFX precisam ser fluidos e orgânicos. Piso de quadros, entrada rápida / saída lenta, e **corpo reagindo ao golpe** (preparação → liberação → congelamento → recuperação). Efeito sem corpo atrás parece adesivo.
3. **Consistência.** Antes de dizer que terminou, julgue com critério honesto se os dois pilares acima foram realmente cumpridos — e rode `python tools/audit_vfx_identity.py` mais o smoke test, que **reprovam** assets fora do padrão.

> Erro histórico que originou estes pilares: os 16 VFX de Edwin foram feitos à mão com 6–17 cores e borda dura, enquanto os 24 do Azlan tinham 2.545–54.582 cores e brilho suave — o jogo virou um "recorte / colagem de revista". Não repita isso.

---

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
