# Lion's Harp — protótipo 2D jogável (0.2)

Atualização de 02/12/2026. A pedido do autor, o protótipo volta a ser **2D top-down** em Godot 4.6, usando os sprites existentes de Azlan e dos zumbis como arte do jogo. Kits, atributos, armas, infusões, regras de derrota e o loop taverna → dungeon → resultado seguem o GDD v3.0; só a representação espacial (seção 14) deixa de ser 3D.

## Como rodar

1. Faça um commit do estado atual. Copie o conteúdo do pacote (`the-legends-of-lions-harp/`) por cima da raiz do repositório. Arquivos novos são adicionados; os listados em "Arquivos substituídos" são sobrescritos, assim como `README.md` e `AGENTS.md`, que ganharam a nota da decisão 2D.
2. Abra o projeto no Godot 4.6 e espere a importação dos novos PNG/WAV.
3. F5 abre o menu principal. "Jogar" leva à taverna; "Run rápida" vai direto à dungeon. A cena `test_scene.tscn` (F6) também inicia uma run.

O save fica em `user://lions_harp_save.json` (no Windows: `%APPDATA%\Godot\app_userdata\The Legends of Lion's Harp\`), com backup `.bak` e gravação por arquivo temporário.

## O que está implementado

| Área | Conteúdo |
|---|---|
| Fluxo | Menu → Taverna → Dungeon → Resultado → Taverna/Nova run; pausa (Esc) com opções e controles; F11 tela cheia |
| Azlan | Movimento 8 direções, mira no mouse, combo segurando o clique; Dash com i-frames (Espaço); Ponteiro de Ferro (Q / botão direito) com Vulnerabilidade +30%; Maestria de Troca (trocar arma = próximo golpe crítico + empurrão); Desafiando a Morte (R): 6 s imortal, golpes curam, carga por abates e trocas após dano válido |
| Arsenal | Espada Longa (inicial), Machado Pesado (level up), Lança (baú). Golpes usam a mesma geometria para o rastro visual e o acerto (arco, estocada, giro 360°). Troca/dash/morte cancelam golpes pendentes |
| Melhoria inicial | Escolha Dash II, Passiva II ou Ativa II antes da run |
| Level up | 3 ofertas elegíveis: atributo FOR/DEX/CON (+2), arma faltante ou proficiência, infusão Fogo/Raio (I–III) em arma identificada; fallbacks úteis; XP excedente gera vários níveis |
| Infusões | Fogo: queimadura. Raio: salta para 1–3 inimigos. Fogo III + Raio III em armas diferentes: **Plasma** (Fogo marca, Raio detona em área) |
| Inimigos | Zumbi (perseguidor), Esqueleto Ágil (rápido), Arauto Sombrio (atira e mantém distância), Zumbi Couraçado (elite, resiste a empurrão) |
| Chefe | Zumbi Elite aos 5:30: Investida, Anel de Almas, Túmulos Abertos; antecipação no chão = área real; recuperação com dano extra; fúria abaixo de 50% invoca zumbis |
| Arena | Paredes, blocos e pilares com colisão, iluminação 2D, Fonte de Vitalidade (cura 40%, recarrega em 90 s), baú de arma |
| Taverna | Cômodo navegável: Forja (+10% dano/nível, sucata+ouro) e Altar (+15 HP/nível, XP); compra persiste e muda o fogo da forja e o brilho do altar |
| Economia | Vitória entrega tudo; derrota mantém 40% da sucata e 50% do XP, sem ouro (GDD 13.0). Resultado aplicado uma única vez por run |
| Áudio | 26 efeitos e 2 trilhas em loop, sintetizados proceduralmente (sem licenças de terceiros) |

## Controles padrão

WASD/setas mover · Mouse mirar · Clique esquerdo/Z atacar · Espaço dash · Q/botão direito Ponteiro de Ferro · R Ultimate · 1/2/3 ou roda trocar arma · E interagir · Esc pausar · F11 tela cheia.

As ações são garantidas em código (`GameManager._ensure_input_actions`), então funcionam mesmo sem o bloco `[input]` no `project.godot`. O mapa antigo com Shift para ultimate e teclas 4–8 de teste foi retirado (o arsenal tem 3 slots).

## Arquitetura

- `scripts/autoloads/`: `EventBus` (sinais), `SaveManager` (novo, persistência), `RunData` (run: 3 slots, infusões, proficiências, XP, recursos), `GameManager` (cenas, input, fim de run idempotente), `AudioManager` (novo, pool de SFX e música).
- `scripts/heroes/hero_azlan.gd`: herói montado em código; resolve acertos via `scripts/combat/combat.gd` (consulta de alvos uma vez por golpe, flags da passiva consumidas uma vez por golpe).
- `scripts/systems/combo_system.gd`: execução temporal com id por execução; `level_up_system.gd`: ofertas.
- `scripts/enemies/enemy.gd` (horda) e `boss_zombie_elite.gd` (herda de `Enemy`).
- `scripts/dungeon/`: arena, diretor de encontros, coletáveis, interações, `map_builder.gd`.
- `scripts/ui/`: HUD, cartas de escolha, pausa, resultado, menu, `ui_kit.gd` (estilo).
- `scripts/vfx/`: rastro de golpe, números, explosões, raios, antecipações, luz.
- Novos assets em `assets/sprites/game2d/` e `assets/audio/game2d/`. O fundo xadrez "falso" do EliteCaster foi removido para virar o sprite do chefe.

## Arquivos substituídos

`project.godot` (cena principal = menu, autoloads novos, filtro nearest), `scripts/autoloads/{event_bus,game_manager,run_data}.gd`, `scripts/heroes/hero_azlan.gd`, `scripts/systems/combo_system.gd`, `resources/weapons/weapon_data.gd` e os três `.tres` (campos novos de alcance/empurrão/cor), `scenes/heroes/Azlan/hero_azlan.tscn` (não referencia mais o `attack_range_debug.gd` ausente), `scenes/test_scene.tscn` e `scripts/test_scene.gd` (agora redirecionam para a dungeon). `scripts/enemies/enemy_zombie.gd` e `scenes/enemies/enemy_zombie.tscn` ficam intactos e sem uso.

## Limitações conhecidas

- O código foi escrito e revisado estaticamente fora do editor (Godot não estava disponível no ambiente de desenvolvimento). Primeira abertura no editor pode apontar ajustes pontuais de sintaxe/API; o fluxo inteiro ainda precisa de um playtest real.
- Personagens não têm animação quadro a quadro: andar, ataques e dano são procedurais (balanço, rotação da arma, flashes). Os sprites são frontais; a direção é dada pelo espelhamento.
- Balanceamento (HP, dano, curva de XP 4+3·nível, ritmo de spawn) é hipótese a validar.
- Sem remapeamento de teclas em jogo e sem suporte a controle.
- A base 0.1 da branch `codex/prototype` (save/level up anteriores) não estava acessível nesta sessão; este pacote parte da base da raiz.

## Ferramentas pedidas (MCP/skills)

Instalar MCPs e plugins acontece no seu computador, não nesta sessão em nuvem (sem rede para instalar pacotes):

- **pixelfx** (efeitos em pixel art, MIT): no Claude Code, `/plugin marketplace add patch-gg/pixelfx` e `/plugin install pixelfx@pixelfx`. Exporta spritesheets PNG + JSON para Godot — bom próximo passo para trocar os efeitos desenhados em código (`scripts/vfx/`) por animações de fogo/raio/explosão.
- **google-flow-mcp** (imagens/vídeo via Google Flow): `npm install`, copiar `config/flow.config.example.json` para `config/flow.config.json`, preencher conta e perfil do Chrome, registrar no Claude Code com `claude mcp add`. Usa sua conta Google (AI Pro recomendado).
- **blender-mcp** e **blender-skills**: voltados a 3D. Com o jogo em 2D, não são necessários; só valem para renderizar sprites a partir de modelos 3D, se essa técnica for desejada.
