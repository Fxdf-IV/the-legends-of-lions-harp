# Guia Oficial de Design de Personagem — Herói #02: EDWIN

> **Status (08/12/2026):** Design visual e gameplay oficial de **Edwin** (*Mago de Magia Selvagem* · slot `"mage"`) **implementados e desbloqueados na build jogável** (`HeroMage`, `EdwinAnimData`, `EdwinVFX`, 8 recursos `.tres` de magias arcanas e `RunData.PLAYABLE_HEROES = ["azlan", "mage"]`), com capa assimétrica revisada nas 14 pranchas (Humano e Anão), **paleta HD-2D travada nas 12 folhas (§3.6)** e **Aura de Magia Selvagem persistente (§3.7)**, validado em `smoke_2d.tscn` (**221/221 `SMOKE OK`**).  
> **Padrão Visual Base:** segue rigorosamente a estrutura e os critérios de [`GUIA_DESIGN_PERSONAGENS.md`](../GUIA_DESIGN_PERSONAGENS.md) (complementar a [`DESIGN.md`](../../DESIGN.md), [`GUIA_ANIMACAO_2D.md`](../GUIA_ANIMACAO_2D.md) e [`lions_harp_gdd_v3.0.md`](../../lions_harp_gdd_v3.0.md)).  
> **Escopo:** Anatomia, proporções, estilo de renderização, arquitetura de paleta, transformação *Polimorfia Selvagem: Anão* e kit de combate **sem armas empunhadas** — armas/focos de slot terão guia próprio dedicado.

---

## 1. Pilar de Estilo Artístico (*Dark Medieval Fantasy — Cel-Painterly → HD-2D*)

1. **Separação Estrita Personagem vs. Arsenal:** todas as pranchas de Edwin são produzidas com **mãos livres (sem cajado, varinha ou arma empunhada)**. A adaga utilitária na bainha e o tomo preso na cintura pertencem à indumentária permanente do viajante.
2. **Linguagem de Traço (*Lineart*):**
   - **Contorno externo contínuo e firme** em tinta quase preta (`#07090C` em conceito; `#010101` nos futuros sprites HD-2D) sobre fundo frio `#141E22`–`#10181B`.
   - **Linhas internas mais finas** (`40–60%` da espessura externa) para separar dobras da capa, costuras do gibão de couro, tiras da bandoleira, vidros e traços serenos do rosto.
3. **Sombreamento em 3 Planos Tonais (*3-Step Cel-Painterly*):**
   - Luz canônica **zenital-frontal a 45°**, em **3 degraus nítidos** (**Sombra → Base → Luz**), preservando leitura na câmera 3/4 *top-down* sem *airbrush* plástico.
4. **Acabamento de Materiais:**
   - **Lã Desbotada (Capa):** tecido fosco pesado com textura sutil de desgaste solar e pequenas marcas de chamuscado arcano na barra.
   - **Couro Leve & Tiras:** gibão maleável sem placas metálicas pesadas; tiras em couro sela com fivelas de latão envelhecido (`#9E7B42`); **braceletes curtos de couro marrom nos pulsos com mãos nuas (sem luvas)** para gestos somáticos precisos.
   - **Vidros & Tomo:** frascos com tampo de rolha e brilho líquido colorido; grimório robusto **fechado**, encadernado em couro com cintas e cantoneiras de latão (sem papéis ou fitas soltas saindo das páginas).
   - **Cabelo & Barba:** mechas largas e levemente onduladas com blocos claros de sombra/luz (para boa leitura quando reduzido a `sprite_scale = 0.5`).

---

## 2. Engenharia de Paleta & Orçamento Cromático de Edwin

### 2.1 Quantas Cores São Usadas
- **Fórmula da Forma Base (`7 × 3 + 1` = 22 cores estruturais):**
  - **7 famílias de material**, cada uma com exatamente **3 degraus tonais** (**Sombra**, **Base**, **Luz**) = **21 cores**.
  - **1 contorno universal** (`#07090C` / `#010101`) = **22 cores**.
  - **+ 3 micro-realces pontuais** (latão velho `#9E7B42` nas fivelas/cantoneiras, pergaminho `#E5D9C0` nas páginas e vidros âmbar/ciano `#EE9B55` / `#83CBD4` nas poções do peito) = **25 cores catalogadas**.
- **Forma Anão (Surto Raro):** reutiliza **100% da mesma paleta base** — a barba instantânea herda diretamente a Rampa 3 (`#4A3121` · `#6B4832` · `#8C6247`), mantendo coesão cromática total sem adicionar novas rampas.

### 2.2 Regra de Proporção Espacial `65 / 22 / 12 / <1`

| Camada Cromática | Regra-Alvo | Aplicação em Edwin | Papel Visual na Cena |
|---|---:|---|---|
| **1. Neutros Sombrios Dominantes** | **~65%** | Couro escuro (`~35%`) + Túnica/Calça ardósia (`~30%`) | Mantêm a silhueta ancorada na estética sombria medieval sem armadura metálica. |
| **2. Secundários Orgânicos / Terrosos** | **~22%** | Cabelo castanho (`~7%`) + Pele (`~6%`) + Couro sela/tomo (`~6%`) + Contorno/realces (`~3%`) | Separam rosto, cabelos, bandoleira, livro e bainha em leitura rápida. |
| **3. Cor Heráldica Única (Assinatura)** | **~12–14%** | **Capa vermelha desbotada** (terracota gasto `#823B35`) | Identifica Edwin de imediato — inclusive de costas — em tom **mais claro e alaranjado** que o carmesim real de Azlan (`#6D0C12`). |
| **4. Ponto Focal Luminoso** | **< 1%** | **Brilho arcano violeta** (`#9B6DFF`) nos olhos/mãos + poções | Atrai o olhar para o rosto/gesto de conjuração e sinaliza a Magia Selvagem. |

### 2.3 Paleta Canônica de Edwin (22 Cores Estruturais + Realces)

| # | Rampa / Material | Sombra | Base | Luz | Função & Detalhes |
|---:|---|---|---|---|---|
| 1 | **Couro Escuro** (Gibão / Botas) | `#1D1918` | `#2E2725` | `#453B37` | `~35%` · Colete leve, botas e bainha. |
| 2 | **Linho Ardósia** (Túnica / Calças) | `#232B30` | `#37434A` | `#516069` | `~30%` · Túnica de manga longa e calças de viagem; harmoniza com `#10181B`. |
| 3 | **Castanho-Médio** (Cabelo / Barba) | `#4A3121` | `#6B4832` | `#8C6247` | `~7%` · Cabelos na altura dos ombros (e barba espessa no surto Anão). |
| 4 | **Pele Humana** (Rosto / Mãos) | `#8F5D46` | `#BA8267` | `#DBA58A` | `~6%` · Tom quente natural no rosto e **mãos totalmente nuas sem luvas** (rubor sutil `#C97865` no estresse do Anão). |
| 5 | **Couro Sela** (Tiras / Braceletes / Tomo) | `#331E12` | `#52311E` | `#70452B` | `~6%` · Bandoleira peitoral, **braceletes curtos de pulso**, cinto duplo, capa do grimório e arreios. |
| 6 | **Vermelho Desbotado** *(Heráldica)* | `#5C2824` | `#823B35` | `#A3524B` | `~12–14%` · Capa de lã terracota gasta pelo sol/estrada; distinta do carmesim de Azlan. |
| 7 | **Arcano Selvagem** *(Ponto Focal)* | `#6E45B8` | `#9B6DFF` | `#C7A6FF` | `< 1%` · Brilho violeta nos olhos ao conjurar, centelhas nas mãos e poção violeta. |
| — | **Contorno & Micro-Realces** | `#07090C` (linha) | `#9E7B42` (latão) | `#E5D9C0` (papel) | `~3%` · Contorno universal, fecho/fivela de latão, páginas e frascos (`#EE9B55` / `#83CBD4`). |

### 2.4 Harmonia com Tokens de Mundo e UI ([`DESIGN.md`](../../DESIGN.md) / [`ui_kit.gd`](../../lion-harp-game/scripts/ui/ui_kit.gd))
- A túnica `#37434A` e o couro `#2E2725` mantêm contraste subordinado diante dos destaques de combate (`#EE9B55` Fogo, `#83CBD4` Raio), enquanto a capa `#823B35` se separa com clareza do piso frio da masmorra (`#10181B`–`#1C292B`) e da silhueta carmesim/aço azulado de Azlan.

---

## 3. Ficha Canônica — Herói #02: EDWIN

### 3.1 Especificações Físicas, Biológicas e Visuais

| Atributo | Forma Humana (Padrão) | Forma Anão (Surto Raro `3,00%`) |
|---|---|---|
| **Nome / Classe** | **Edwin** · *Mago de Magia Selvagem* | **Edwin** *(Polimorfia Selvagem: Anão)* |
| **Raça / Idade** | **Humano** · ~30 anos | **Anão (transmutado)** · aparência abruptamente troncuda |
| **Altura** | **1,78 m** (`~87%` dos `2,05 m` de Azlan) | **~1,30 m** (`~63%` de Azlan / `-27%` vs. humano) |
| **Proporção de Cabeças** | **7,0 cabeças** (silhueta ágil de viajante) | **~4,5 cabeças** (tronco compacto, roupas sobrando) |
| **Peso Estimado** | **74 kg** base · **~81 kg** com tomo, poções e couro | **~68 kg** (baixo e maciço) |
| **Estrutura / Biotipo** | **Esguio-atlético de viajante (ecto-mesomorfo leve):** ombros moderados, cintura estreita, sem armadura de placas | **Compacto e atarracado:** ombros largos para a altura, pescoço curto |
| **Pele** | Clara-morna / levemente bronzeada (`#8F5D46`–`#DBA58A`) | Mesma pele com rubor leve de estresse nas bochechas/nariz |
| **Cabelos & Barba** | **Castanho-médio** (`#4A3121`–`#8C6247`), na **altura dos ombros**, levemente ondulado com franja solta; rosto liso | Mesmos cabelos + **barba castanha espessa e volumosa instantânea** até o alto do peito |
| **Olhos & Fisionomia** | Castanho-avelã (brilho violeta `#9B6DFF` ao conjurar); **fisionomia pacífica, gentil e otimista** com meio-sorriso sereno | Olhos arregalados/semicerrados; **cara de estressado e indignado** (sobrancelhas franzidas em "V") |
| **Traje & Acessórios Fixos** | **Capa vermelha desbotada** assimétrica, gibão leve de couro escuro sobre túnica ardósia, **bandoleira com 3 poções**, **tomo na cintura esquerda** e **adaga embainhada à direita** | **Exatamente as mesmas roupas**, agora gigantes/sobrando: capa arrastando no chão, mangas emboladas, tomo parecendo enorme |
| **Postura Base / Surto** | **Relaxada e ágil:** leve inclinação para frente, mãos livres para gestos somáticos | **Atarracada e tensa:** joelhos dobrados para compensar a capa comprida, passinhos apressados |

### 3.2 Prancha 01 — Turnaround Completo (3 Vistas Sem Armas Empunhadas) & Sistema de Paleta

![Edwin — Turnaround 3 Vistas e Paleta](../referencias/edwin/01_edwin_turnaround_paleta.png)

**Leitura obrigatória das 3 vistas:**
- **Frente (`Front View`):** capa vermelha desbotada presa por fecho de latão no ombro esquerdo deixando o braço direito livre; colete de couro escuro sobre túnica ardósia; **braceletes curtos de couro marrom nos pulsos com mãos nuas (sem luvas)**; bandoleira diagonal com **3 frascos de poção** (ciano, âmbar e violeta); cinto duplo sustentando o **tomo encadernado** à esquerda e a **adaga embainhada** à direita; botas médias de couro escuro.
- **Perfil 3/4 (`3/4 View`):** confirma a silhueta leve sem placas, caimento da capa para trás, relevo da bandoleira no tórax e projeção lateral do grimório e bainha na cintura.
- **Costas (`Back View`):** a **capa vermelha desbotada cobre ~60% das costas** até a altura das panturrilhas com barra irregular gasta pelo uso, garantindo identificação imediata da classe visto de trás na dungeon, com o cabelo castanho ondulado repousando sobre a gola.

### 3.3 Prancha 02 — Transformação Visual: `Polimorfia Selvagem: Anão`

![Edwin — Forma Humana vs. Forma Anão Estressado](../referencias/edwin/02_edwin_transformacao_anao.png)

| Aspecto | Forma Humana (Padrão · `1,78 m`) | Forma Anão (`Surto Raro 3,00%` · `1,30 m`) |
|---|---|---|
| **Kit de Magias** | 3 slots arcanos + Blink + Fluxo + Onda de Choque | **100% mantido** (continua conjurando todas as magias normalmente) |
| **Hurtbox (Dano Recebido)** | `100%` (padrão humano ágil) | **`~-28%` menor** (acompanha a estatura reduzida para desviar melhor) |
| **Rosto & Barba** | Sem barba; expressão pacífica e otimista | **Barba castanha espessa instantânea** + cara de estressado |
| **Roupas** | Caimento ajustado de viajante | **Mesmas roupas sobrando e arrastando** no chão |
| **Duração & Trava** | Estado padrão | **Até o fim da run** (reverte na Taverna) · **máximo 1× por run** |

### 3.4 Prancha 03 — Estudo Anatômico, Proporções & Renderização de Materiais

![Edwin — Anatomia, Proporções e Materiais](../referencias/edwin/03_edwin_anatomia_materiais.png)

- **Escala relativa ao Azlan (`2,05 m`):** Edwin mede `1,78 m` (`~87%` da altura de Azlan) e apresenta tronco e ombros significativamente mais estreitos e leves (contraste imediato entre o *Fighter Leonino* e o *Mago Humano*).
- **Close-ups de referência:** rosto frente/perfil com expressão amigável, textura de lã desbotada + fecho de latão da capa, bandoleira com os 3 frascos de poção rolhados e montagem de cintura do grimório fechado com cintas e cantoneiras de latão + adaga na bainha.

### 3.5 Correspondência 1:1 com os Sprites HD-2D do Jogo

- **Forma Humana (`1,78 m` · ~87% de Azlan):** [`edwin.png`](../../lion-harp-game/assets/sprites/game2d/edwin.png) (`74×176`) · [`walk_down.png`](../../lion-harp-game/assets/sprites/game2d/edwin/walk_down.png) · [`walk_side.png`](../../lion-harp-game/assets/sprites/game2d/edwin/walk_side.png) · [`walk_up.png`](../../lion-harp-game/assets/sprites/game2d/edwin/walk_up.png) · [`attack_{down,side,up}.png`](../../lion-harp-game/assets/sprites/game2d/edwin/attack_down.png).
- **Forma Anão (`1,30 m` · ~63% de Azlan):** [`edwin_dwarf.png`](../../lion-harp-game/assets/sprites/game2d/edwin_dwarf.png) (`109×128`) · [`dwarf/walk_{down,side,up}.png`](../../lion-harp-game/assets/sprites/game2d/edwin/dwarf/walk_down.png) · [`dwarf/attack_{down,side,up}.png`](../../lion-harp-game/assets/sprites/game2d/edwin/dwarf/attack_down.png).
- **Retratos, Ícones & VFX:** [`edwin_portrait.png`](../../lion-harp-game/assets/ui/edwin_portrait.png) / [`edwin_portrait_dwarf.png`](../../lion-harp-game/assets/ui/edwin_portrait_dwarf.png) (`64×64`), 8 ícones `spell_*.png` (`48×48`), 4 ícones `icon_{blink,mana_flow,shockwave,wild_surge}.png` (`20×20`), [`edwin_anim_data.gd`](../../lion-harp-game/scripts/heroes/edwin_anim_data.gd) e [`edwin_vfx.gd`](../../lion-harp-game/scripts/vfx/edwin_vfx.gd) (com 14+ PixelFX em `assets/vfx/pixelfx/` e shaders `arcane_mirror.gdshader` / `arcane_grease.gdshader` / `arcane_wild_aura.gdshader`).

### 3.6 Trava de Paleta HD-2D nas 12 Folhas (08/12/2026)

- **Regra permanente:** toda folha de Edwin deve viver dentro da **paleta-mestre por forma** — derivada das folhas aprovadas pelo autor (`walk_down` + `attack_down` no Humano; `dwarf/walk_up` + `dwarf/attack_up` no Anão) mais as rampas canônicas de §2.3. Folhas geradas com anti-aliasing contínuo **não entram no jogo sem passar pela trava**.
- **Ferramentas:** [`tools/quantize_edwin_palette.py`](../../tools/quantize_edwin_palette.py) (remapeia por distância RGB ponderada por luma, preserva alfa binário e remove pixels soltos) e [`tools/audit_edwin_assets.py`](../../tools/audit_edwin_assets.py) (auditoria de baseline de pés, movimento entre quadros, conformidade de rampa e componentes soltos).
- **Resultado:** `8` folhas que haviam saído da geração com `3.659`–`21.615` cores únicas foram travadas em `64`–`126` cores, alinhando Humano e Anão ao mesmo vocabulário cromático e devolvendo flats limpos na leitura em `sprite_scale = 0.5` (silhueta, rosto, poções, grimório e capa preservados 1:1).

### 3.7 Aura de Magia Selvagem (Presença Persistente em Runtime)

O "Ponto Focal Luminoso" violeta de §2.2 (`#9B6DFF`, `<1%` da área) deixou de existir só nas pranchas e ganhou corpo em jogo via [`arcane_wild_aura.gdshader`](../../lion-harp-game/assets/shaders/arcane_wild_aura.gdshader) — a contraparte de Edwin para a aura bestial de Azlan, porém **orbital e instável** em vez de calor ascendente:

| Camada | Papel | Reage a |
|---|---|---|
| `ArcaneBackAura` / `ArcaneFrontWisps` | Filetes arcanos girando em torno da capa, do grimório e das mãos nuas | `intensity` = Acúmulos de Mana ÷ teto |
| `ArcaneGroundGlow` | Halo violeta rente ao chão (substitui o antigo anel plano `draw_arc`) | Fluxo Arcano carregado (pulsa em `#C7A6FF`) |
| `ArcaneManaMotes` | Centelhas orbitando o torso — a **quantidade conta os Acúmulos** | `4` → `26` partículas conforme a Passiva enche |
| Uniform `chaos` | Deriva cromática para fora do roxo canônico + bordas trêmulas | `1.0` no Surto de Magia Selvagem · `0.30` na Forma Anão |

Complementos de leitura tátil: brilho violeta nas mãos no quadro de conjuração (`spawn_hand_focus`), mote por Acúmulo ganho (`spawn_mana_mote`), estouro ao encher o Fluxo (`spawn_flow_ready`), rastro de corpo inteiro no Blink (`spawn_blink_trail`, `2`–`6` ghosts do quadro vivo), poeira pesada dos passinhos do Anão (`spawn_dwarf_step`) e os **Reflexos Ilusórios agora copiam o quadro vivo do rig** (andam e conjuram junto com Edwin em vez de ficarem estáticos).

---

## 4. Kit de Gameplay & Nova Ultimate (`Surto de Magia Selvagem`)

### 4.1 Atributos & Habilidades Base (Preservados do GDD v3.0 §5.2)

| Slot | Nome | Mecânica & Escalonamento |
|---|---|---|
| **Atributos** | **Primários: `INT` / `WIS`** | `FOR —` · `DEX —` · `CON ↓` · `INT ↑↑↑` · `WIS ↑` · `CHA ↑` |
| **Arsenal** | **3 Slots de Magias Arcanas** | Usa exclusivamente magias arcanas (*Dardo de Chamas*, *Míssil Arcano*, *Orbe Cromático*, *Raio Glacial*, *Cone de Brasas*, *Fogueira Arcana*, *Toque Galvânico*, *Toque Gelado* — GDD §6.2). |
| **Dash** | **Blink Arcano** | Teleporte instantâneo que ignora colisões. Distância e recarga escalam com `INT`. |
| **Passiva** | **Fluxo Arcano** | Magias geram Acúmulos de Mana; a cada `X` acúmulos, a próxima Ativa tem poder dobrado. Escala com `+CHA; -INT`. *(Carrega a Ultimate.)* |
| **Ativa** | **Onda de Choque** | Explosão circular em área + empurrão baseado em `WIS`. Escala com `INT`. |
| **Ultimate** | **Surto de Magia Selvagem** | Roleta aleatória de **5 resultados** abaixo. Carga: acúmulos de Mana gerados pela Passiva. |

### 4.1.1 Arquétipo de Entrega das 8 Magias (`HeroMage.SPELL_DELIVERY`)

Cada magia declara **explicitamente** como entrega dano. Sem essa tabela, magias chamadas *Toque* acabaram implementadas como tiro de longo alcance — o smoke test agora falha se a declaração divergir do comportamento.

| Magia | Entrega | Alcance | Comportamento |
|---|---|---:|---|
| **Dardo de Chamas** | `projectile` | `500` | Dardo rápido com queimadura |
| **Míssil Arcano** | `projectile` | `520` | 3 projéteis teleguiados |
| **Orbe Cromático** | `projectile` | `480` | Orbe lento com explosão em área |
| **Raio Glacial** | `beam` | `390` | **Hitscan**, perfura 4 alvos (`-12%` de dano por alvo) |
| **Cone de Brasas** | `contact` | `155` | Cone de `46°` |
| **Fogueira Arcana** | `zone` | `260` | Zona persistente no chão |
| **Toque Galvânico** | `contact` | `122` | Cone de `56°` + 3 ramos elétricos curtos a partir da mão |
| **Toque Gelado** | `contact` | `138` | Garra gélida em leque de `62°` (`chill` + `vulnerable`) |

> ⚠️ **Regra de acerto no 2.5D top-down:** toda conta de alcance/colisão sai de `global_position` (**o chão**). A mão (`get_weapon_tip_local`) é **origem visual apenas** — ela fica ~46 px acima do solo e, como no top-down a altura compartilha o eixo da profundidade, medir a partir dela joga os alvos para fora da largura do feixe/cone.

#### Silhueta de Projétil por Magia (`HeroProjectile.VISUAL_BY_SPELL`)

Nenhuma magia usa mais o desenho genérico de círculos concêntricos. Cada projétil tem corpo, rastro afilado que segue o caminho real percorrido, e impacto próprio: `dart` (dardo com cauda de chama), `missile` (losango violeta com faíscas em órbita), `orb` (anel prismático girando), `shard` (estilhaço facetado) e `wisp` (fiapo gélido).

### 4.2 Tabela Oficial de Probabilidades da Ultimate (`Surto de Magia Selvagem`)

| # | Resultado | Poder | Chance Inicial (`base 300`) | Chance Após Anão 1× (`base 291`) | Referência D&D 5e (*5etools*) |
|---:|---|---:|---:|---:|---|
| **1** | **Chuva de Meteoros** *(Forte #1)* | **4 / 4** | **`26,33%`** *(79)* | **`27,15%`** *(79)* | *Meteor Swarm* (9º círculo — Wizard) |
| **2** | **Rajada Prismática** *(Forte #2)* | **4 / 4** | **`26,33%`** *(79)* | **`27,15%`** *(79)* | *Prismatic Spray* (7º círculo — Wizard) |
| **3** | **Ignição Espontânea & Reflexos** *(Média)* | **3 / 4** | **`25,00%`** *(75)* | **`25,77%`** *(75)* | *Wild Surge `07–08` (Fireball em si)* + *`85–86` (Mirror Image)* |
| **4** | **Engasgo de Graxa & Mísseis Erráticos** *(Fraca-Útil)* | **2 / 4** | **`19,33%`** *(58)* | **`19,93%`** *(58)* | *Wild Surge `19–20` (Grease em si)* + *`09–10` (Magic Missile)* |
| **5** | **Polimorfia Selvagem: Anão** *(Rara / Caos)* | **1 / 4** | **`3,00%`** *(9)* | **`0,00%`** *(removida na run)* | *Wild Surge `77–78` (Polymorph)* + *`11–12` (mudança de altura)* |

#### Detalhamento dos 5 Efeitos
1. **Chuva de Meteoros *(Forte #1 · 26,33%)*:** bombardeio múltiplo em grande área com alto dano explosivo e zonas persistentes de fogo no chão.
2. **Rajada Prismática *(Forte #2 · 26,33%)*:** 7 feixes multicoloridos varrendo grande área da tela com dano arcano altíssimo e efeitos variados (queimadura, choque em cadeia, lentidão, corrosão e atordoamento).
3. **Ignição Espontânea & Reflexos *(Média · 25,00%)*:** explode uma Bola de Fogo centrada em Edwin (sem feri-lo, com dano médio-alto + *knockback* radial) e cria 3 Reflexos Ilusórios por `8 s` para atrair/absorver ataques inimigos.
4. **Engasgo de Graxa & Mísseis Erráticos *(Fraca-Útil · 19,33%)*:** cria uma poça de Graxa Arcana (`60%` de lentidão por `8 s`, inflamável com Fogo) enquanto dispara 8 pequenos Mísseis Mágicos teleguiados em inimigos próximos.
5. **Polimorfia Selvagem: Anão *(Rara · 3,00% · máx. 1× por run)*:** transforma Edwin visualmente em anão (`1,30 m`, barba espessa, cara estressada, roupas sobrando) até o fim da run, **mantendo 100% do kit de magias** e **reduzindo sua hurtbox em `~28%`** (com animações de passinhos apressados, falas/resmungos graves e remoção definitiva deste resultado da roleta pelo resto da run).
