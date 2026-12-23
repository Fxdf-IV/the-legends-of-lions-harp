# Guia Oficial de Design de Personagens — *The Legends of Lion's Harp*

> **Status:** Documento normativo para concepção visual de heróis e NPCs principais (complementar a [`DESIGN.md`](../DESIGN.md), [`GUIA_ANIMACAO_2D.md`](GUIA_ANIMACAO_2D.md) e [`lions_harp_gdd_v3.0.md`](../lions_harp_gdd_v3.0.md)).  
> **Escopo:** Anatomia, proporções, estilo de renderização, arquitetura de paleta e especificações físicas **sem armas** — armas e equipamentos ofensivos terão guia dedicado próprio.

---

## 1. Pilar de Estilo Artístico (*Dark Medieval Fantasy — Cel-Painterly → HD-2D*)

1. **Separação Estrita Personagem vs. Arsenal:** todas as pranchas de conceito e turnaround de personagens devem ser produzidas **100% desarmadas** (mãos vazias ou em postura neutra/marcial), garantindo leitura limpa da silhueta, ombreiras, braçadeiras, mãos e centro de massa para o sistema multi-armas.
2. **Linguagem de Traço (*Lineart*):**
   - **Contorno externo contínuo e firme** em tinta quase preta (`#07090C` em conceito; `#010101` nos sprites HD-2D), espessura constante nas bordas externas para destacar o personagem contra pisos escuros de masmorra (`#10181B`–`#1C292B`).
   - **Linhas internas mais finas** (40–60% da espessura externa) apenas para separar planos anatômicos, placas de armadura, dobras pesadas de tecido e cicatrizes.
3. **Sombreamento em 3 Planos Tonais (*3-Step Cel-Painterly*):**
   - Direção de luz canônica **zenital-frontal a 45°** (vindo de cima e ligeiramente da frente/esquerda), preservando leitura tridimensional consistente na câmera 3/4 *top-down* da engine.
   - Evitar gradientes suaves tipo *airbrush* plástico ou reflexos cromados espelhados; cada material trabalha em **3 degraus nítidos** (**Sombra → Base → Luz**) com pincelada visível e chanfros marcados nas bordas do metal.
4. **Acabamento de Materiais:**
   - **Metais:** aço escuro escovado/fosco, com desgaste sutil por micro-riscos e brilho apenas nas arestas e rebites/medalhões.
   - **Couro & Tecidos:** dobras largas e pesadas, barras gastas/rasgadas quando apropriado à classe e costuras/tiras funcionais (fivelas, amarrações de panturrilha e antebraço).
   - **Pelagem & Cabelo:** blocagem em mechas largas e pontudas com separação clara entre sombra e luz, nunca fios soltos finos demais que desaparecem ao reduzir para `sprite_scale = 0.5`.

---

## 2. Engenharia de Paleta & Orçamento Cromático

Todo herói deve seguir o mesmo **orçamento controlado de cores** medido diretamente na arquitetura visual de **Azlan**:

### 2.1 Quantas Cores São Usadas
- **Fórmula da Forma Base (`7 × 3 + 1` = 22 cores estruturais):**
  - **7 famílias de material**, cada uma com exatamente **3 degraus tonais** (**Sombra**, **Base**, **Luz**) = **21 cores**.
  - **1 contorno universal** (`#07090C` / `#010101`) = **22 cores**.
  - **+ 2 micro-realces neutros compartilhados** (especular de aço `#6C8296` para quinas/fivelas e marfim `#D8D2C5` para bigodes/presas/garras) = **24 cores na forma padrão**.
- **Orçamento de Transformação / Estado Alternativo (quando houver):**
  - Substituição de **2 rampas focais** (+6 cores: 3 tons de cabelo/juba transformada + 3 tons de brilho ocular/aura), reutilizando o marfim para presas/garras expostas → **30 cores no catálogo completo**.

### 2.2 Regra de Proporção Espacial `65 / 22 / 12 / <1`
Baseada na medição pixel a pixel dos `13.383 px` opacos do sprite frontal oficial de Azlan ([`azlan.png`](../lion-harp-game/assets/sprites/game2d/azlan.png)):

| Camada Cromática | Regra-Alvo | Medido em Azlan | Papel Visual na Cena |
|---|---:|---:|---|
| **1. Neutros Sombrios Dominantes** | **~65%** | **65,4%** (`34,1%` aço + `31,3%` juba) | Ancoram o peso visual e garantem silhueta séria de fantasia sombria. |
| **2. Secundários Orgânicos / Terrosos** | **~22%** | **21,8%** (`6,5%` pelo + `4,2%` oliva + `3,0%` couro + `8,1%` contorno/realces) | Separam pele/pelagem, tecido de base e amarrações sem competir com o herói. |
| **3. Cor Heráldica Única (Assinatura)** | **~12%** | **12,7%** (tabardo carmesim) | Identidade imediata de equipe/classe no campo de batalha. **Máximo 1 cor saturada dominante.** |
| **4. Ponto Focal Luminoso** | **< 1%** | **< 0,1%** (olhos ciano) | Atrai o olhar diretamente para o rosto e comunica estado (normal vs. ultimate). |

### 2.3 Paleta Canônica de Azlan (24 Cores Base + 6 Cores de Transformação)

| # | Rampa / Material | Sombra | Base | Luz | Proporção & Função |
|---:|---|---|---|---|---|
| 1 | **Juba Ônix** (Cabelo / Tufo) | `#010101` | `#040405` | `#162738` | `31,3%` · Juba frontal/traseira e tufo final da cauda; reflexo frio azulado. |
| 2 | **Pelagem Âmbar** (Pele / Cauda) | `#753711` | `#8F4F27` | `#9C5A30` | `6,5%` · Rosto, bíceps expostos, patas, cauda e orelhas (focinho claro `#C48858`). |
| 3 | **Olhos Ciano** (Ponto Focal) | `#3A8F91` | `#4DC7CB` | `#5DD1BB` | `< 0,1%` · Brilho frio intenso que contrasta com a juba negra. |
| 4 | **Aço Azulado Frio** (Armadura) | `#0B1A29` | `#1B2C3D` / `#253442` | `#324353` | `34,1%` · Ombreiras, peitoral, costas, braçadeiras, escarcelas, joelheiras e grevas. |
| 5 | **Tabardo Carmesim** (Heráldica) | `#4D0106` | `#5D080C` | `#6D0C12` | `12,7%` · Única cor quente saturada da forma base; faixa frontal e traseira rasgada. |
| 6 | **Pano Verde-Oliva** (Calças) | `#283A28` | `#475840` | `#607154` | `4,2%` · Calça dessaturada subordinada ao aço e ao carmesim. |
| 7 | **Couro Curtido** (Amarrações) | `#2D1B12` | `#4D240E` | `#692D0B` | `3,0%` · Cinto largo, ataduras de antebraço, luvas sem dedos e tiras de panturrilha. |
| — | **Contorno & Micro-Realces** | `#07090C` (linha) | `#6C8296` (aço) | `#D8D2C5` (marfim) | `8,1%` · Linha universal, especular pontual de metal, bigodes e presas. |
| **T1** | **Forma Bestial — Juba Solar** | `#BB763D` | `#CA8645` | `#D49351` | Substitui a Rampa 1 (juba + tufo da cauda) durante *Desafiando a Morte*. |
| **T2** | **Forma Bestial — Olhos/Aura Rubi** | `#732228` | `#B81414` | `#E81713` | Substitui a Rampa 3 nos olhos e adiciona aura periférica; garras marfim `#EDE6D6`. |

### 2.4 Harmonia com Tokens de Mundo e UI ([`DESIGN.md`](../DESIGN.md) / [`ui_kit.gd`](../lion-harp-game/scripts/ui/ui_kit.gd))
- **Ambiente de Fundo:** `#10181B` (fundo profundo) e `#1C292B` (painel) têm matiz azul-petróleo frio que harmoniza com o aço `#1B2C3D` dos personagens, enquanto `#D9AD60` (ouro) e `#F0E4C8` (pergaminho) funcionam como acento de interface sem invadir a paleta do sprite base.

---

## 3. Ficha Canônica — Herói #01: AZLAN

### 3.1 Especificações Físicas, Biológicas e Visuais

| Atributo | Especificação Canônica |
|---|---|
| **Nome / Classe** | **Azlan** · *Leonino Fighter* (Guerreiro Versátil de Linha de Frente) |
| **Raça** | **Leonino** — felino antropomórfico bípede digitígrado-plantígrado adaptado |
| **Altura** | **2,05 m** em postura ereta normal · **~2,12 m** com juba eriçada na Forma Bestial |
| **Proporção de Cabeças** | **6,5 a 7 cabeças** (cabeça robusta integrada à juba ampla; pernas sólidas com centro de gravidade baixo) |
| **Peso Estimado** | **128 kg** (físico natural) · **~152 kg** equipado com placas de meio-arnês |
| **Estrutura / Biotipo** | **Mesomorfo pesado / Forte:** ombros muito largos (`~2,3×` largura da cintura), peitoral profundo, trapézio coberto pela juba, **bíceps totalmente expostos e musculosos**, cintura firme e coxas fortes. |
| **Pelagem Corporal** | Curta e densa em **âmbar queimado / castanho-ferrugem** (`#8F4F27`–`#9C5A30`), ligeiramente mais clara no focinho (`#C48858`), com bigodes brancos/marfim curtos (`#D8D2C5`). |
| **Juba & Cauda** | Juba volumosa em mechas grossas **preto-ônix** (`#040405`) cobrindo crânio, pescoço, clavícula e descendo em ponta até o alto das escápulas; orelhas arredondadas aparentes no topo. Cauda longa marrom emergindo acima do tabardo traseiro com tufo **preto** na ponta. |
| **Olhos & Marcas** | Olhos **ciano-turquesa luminosos** (`#5DD1BB`) com esclera escura; **cicatriz vertical marcante cruzando o olho direito** (lado esquerdo para quem olha de frente); caninos inferiores discretamente visíveis. |
| **Postura Base** | **Marcial contida:** tronco levemente inclinado à frente (`~5°`), joelhos semiflexionados prontos para avanço ou recuo tático, punhos cerrados junto ao corpo, olhar travado na direção da mira. |
| **Postura Transformada** | **Predatória bestial:** coluna arqueada para o bote, ombros projetados, boca aberta em rugido exibindo presas, mãos semiabertas exibindo garras marfim alongadas. |

### 3.2 Prancha 01 — Turnaround Completo (3 Vistas Sem Armas) & Sistema de Paleta

![Azlan — Turnaround 3 Vistas e Paleta](./referencias/azlan/01_azlan_turnaround_paleta.png)

**Leitura obrigatória das 3 vistas:**
- **Frente (`Front View`):** peitoral de aço azulado com recorte central em ponta, dois medalhões circulares fixando as ombreiras de 3 placas ao peitoral, cinto de couro com fivela retangular de ferro passando *sobre* o tabardo carmesim rasgado, escarcelas nos quadris, joelheiras e grevas com vinco em "V" e placa superior deixando os **4 dedos com garras curtas das patas expostos**.
- **Perfil 3/4 (`3/4 Side View`):** confirma o volume traseiro da juba sem achatar a cabeça, proteção lateral das escarcelas sobre a coxa oliva, curvatura natural da perna até a pata apoiada no solo e articulação limpa do braço com bíceps nu + braçadeira chanfrada.
- **Costas (`Back View`):** essencial para coerência 360° — a juba termina em ponta entre as escápulas sobre um **backplate de aço azulado com 2 medalhões circulares traseiros**; o tabardo carmesim continua na parte traseira abaixo da cintura; a **cauda sai imediatamente abaixo do cinto por cima do tabardo**; as grevas não fecham a panturrilha inteira em metal, sendo presas atrás por **tiras horizontais de couro escuro** sobre a calça verde-oliva.

### 3.3 Prancha 02 — Transformação Visual: Forma Bestial (*Ultimate: "Desafiando a Morte"*)

![Azlan — Comparativo Forma Padrão vs. Forma Bestial](./referencias/azlan/02_azlan_transformacao_bestial.png)

| Aspecto Visual | Forma Padrão | Forma Bestial (*Desafiando a Morte*) |
|---|---|---|
| **Armas** | Empunha Espada, Machado ou Lança em gameplay | **Ocultadas** — combate corpo a corpo puro com garras (`4 golpes`) |
| **Juba & Tufo da Cauda** | Preto-ônix (`#040405`), contorno controlado | **Expansão +25%** eriçada em **dourado-âmbar solar** (`#CA8645`–`#D49351`) |
| **Olhos** | Ciano-turquesa (`#5DD1BB`) | **Vermelho-rubi incandescente** (`#E81713`) |
| **Mãos & Patas** | Punhos fechados com garras curtas recolhidas | **Garras longas marfim** (`#EDE6D6`) projetadas nas mãos e pés |
| **Expressão & Aura** | Estoica / foco tático | Mandíbula aberta em rugido com presas expostas + **contorno/aura via VFX em runtime** *(sprite-base sem contorno vermelho pintado)* |
| **Armadura & Roupa** | Aço azulado, tabardo carmesim, calça oliva | **100% preservados** (garante leitura imediata de que ainda é Azlan) |

### 3.4 Prancha 03 — Estudo Anatômico, Proporções & Renderização de Materiais

![Azlan — Anatomia, Proporções e Materiais](./referencias/azlan/03_azlan_anatomia_materiais.png)

**Correspondência com os Sprites HD-2D em Jogo:**
- Frente: [`azlan.png`](../lion-harp-game/assets/sprites/game2d/azlan.png) · Perfil: [`walk_side.png`](../lion-harp-game/assets/sprites/game2d/azlan/walk_side.png) · Costas: [`walk_up.png`](../lion-harp-game/assets/sprites/game2d/azlan/walk_up.png) · Forma Bestial: [`azlan_raged.png`](../lion-harp-game/assets/sprites/game2d/azlan_raged.png).

---

## 4. Padrão & Template para os Próximos Personagens

Os demais heróis previstos no GDD (*Paladino* e *Clérigo*) tiveram suas antigas artes suspensas para serem **redesenhados do zero sob este guia junto com o autor**. Até o momento, **Azlan** (âncora de escala e acabamento), **Edwin** e **Konan** (*concept art* concluída; sprites HD-2D futuros) estão definidos:

### 4.1 Elenco Definido até o Momento (Régua de Escala Relativa)

| Herói | Classe / Papel | Altura (vs. Azlan) | Biotipo | Silhueta-Chave (Sem Armas Empunhadas) | Cor Heráldica / Ponto Focal |
|---|---|---|---|---|---|
| **Azlan** *(Base)* | Leonino Fighter | **2,05 m** (`100%`) | Mesomorfo pesado | Juba ampla + ombreiras 3 placas + tabardo | Carmesim `#6D0C12` / Olhos Ciano `#5DD1BB` |
| **Edwin** | Humano Mago de Magia Selvagem ([ficha](personagens/heroi_02_edwin.md)) | **1,78 m** (`~1,30 m` Anão) | Esguio-atlético (~30 anos) | Capa vermelha desbotada + couro leve + tomo + poções | Terracota Desbotado `#823B35` / Arcano `#9B6DFF` |
| **Konan** *(Concept)* | Elfa Assassina de Sombras ([ficha](personagens/heroi_03_konan.md)) | **1,73 m** (`~84%` de Azlan) | Esguio-atlético ágil | Capuz escuro vestido + rosto exposto + cabelo branco + couro leve | Cabelo Branco `#CDD4DE` (monocromática) / Olhos Carmesim Leve `#A33944` |

*(Novos personagens futuros devem ser adicionados nesta tabela apenas após aprovação do autor.)*

### 4.2 Ficha-Modelo Obrigatória para Aprovação de Novo Personagem

Antes de gerar spritesheets em `assets/sprites/game2d/<personagem>/`, preencher e aprovar com o autor:

```markdown
## Herói #0X — [NOME] ([Classe / Título])
- **Raça:** [Ex.: Humano / Meio-Elfo / Leonino / etc.]
- **Altura / Proporção:** [X,XX m · X,X cabeças (comparado aos 2,05 m de Azlan)]
- **Peso / Estrutura:** [XX kg · Esguio / Atlético / Robusto / Mesomorfo pesado]
- **Pele / Pelagem:** [Tom base e subtom — 3 HEX]
- **Cabelo / Barba / Pelos:** [Corte, volume e cor — 3 HEX]
- **Olhos & Marcas Distintivas:** [Cor focal + cicatriz/tatuagem/acessório facial]
- **Postura Base (Sem Armas):** [Descrição da postura idle e de combate]
- **Transformação / Estado de Ultimate (se houver):** [O que muda na silhueta, cor e VFX]
- **Paleta (Regra 7×3 + 1 · proporção 65 / 22 / 12 / <1):**
  1. Dominante Escuro 1 (Armadura/Manto): Sombra #______ | Base #______ | Luz #______ (~35%)
  2. Dominante Escuro 2 (Cabelo/Couro Base): Sombra #______ | Base #______ | Luz #______ (~30%)
  3. Pele / Pelagem: Sombra #______ | Base #______ | Luz #______
  4. Tecido Secundário: Sombra #______ | Base #______ | Luz #______
  5. Couro / Detalhes: Sombra #______ | Base #______ | Luz #______
  6. Cor Heráldica Única (Acento): Sombra #______ | Base #______ | Luz #______ (~12%)
  7. Ponto Focal (Olhos / Energia): Sombra #______ | Base #______ | Luz #______ (< 1%)
- **Entregas Visuais Obrigatórias (Sem Armas):**
  - Prancha 01: Turnaround Frente / Perfil 3/4 / Costas + 7 Rampas de Paleta
  - Prancha 02: Estado Base vs. Transformação / Ultimate (ou Ação de Kit) + 3 Expressões
  - Prancha 03: Estudo de Proporções vs. Azlan + 4 Close-ups de Materiais
```

### 4.3 Checklist Rápido de Validação antes do Sprite 2D
- [ ] A silhueta é reconhecível à primeira vista **sem nenhuma arma equipada**?
- [ ] Os neutros sombrios ocupam `~60–65%` e existe apenas **1 cor heráldica dominante** (`~12%`)?
- [ ] A vista de **Costas** explica todas as amarrações, cauda/capa e encaixes de armadura?
- [ ] As mechas de cabelo, placas e dobras são largas o suficiente para ler bem a `50%` da escala (`sprite_scale = 0.5`)?
- [ ] Se houver estado de Ultimate/Skill que altera o visual, a armadura/base permanece reconhecível?
