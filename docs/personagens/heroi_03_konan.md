# Guia Oficial de Design de Personagem — Herói #03: KONAN

> **Status (23/12/2026):** Concept art oficial (**3 pranchas**) e identidade visual canônica de **Konan** (*Elfa Assassina de Sombras* · slot `"rogue"` no GDD) **definidas junto ao autor**. Spritesheets HD-2D e kit **implementados** em `HeroRogue` (`RunData.PLAYABLE_HEROES = ["azlan", "mage", "rogue"]`), aguardando aprovação visual do autor — inclusive a coreografia proposta para a Ultimate **`X-Strike`**.  
> **Padrão Visual Base:** segue a estrutura, traço e acabamento de [`GUIA_DESIGN_PERSONAGENS.md`](../GUIA_DESIGN_PERSONAGENS.md), em total consistência com **Azlan** ([`../referencias/azlan/`](../referencias/azlan/)) e **Edwin** ([`heroi_02_edwin.md`](heroi_02_edwin.md)).  
> **Escopo:** Anatomia, proporções, estilo de renderização, paleta monocromática escura, postura furtiva (*Bomba de Fumaça*) e resumo do kit de *Rogue* **sem armas empunhadas** — o arsenal de combate e a coreografia/animação especial de *X-Strike* serão definidos em etapas posteriores.

---

## 1. Pilar de Estilo Artístico (*Dark Medieval Fantasy — Cel-Painterly → HD-2D*)

1. **Separação Estrita Personagem vs. Arsenal:** todas as pranchas de Konan são produzidas com **mãos 100% livres (desarmadas)**. As duas adagas permanecem guardadas nas bainhas da cintura como elemento fixo da indumentária da assassina.
2. **Linguagem de Traço (*Lineart*):**
   - **Contorno externo contínuo e firme** em tinta quase preta (`#07090C` em conceito; `#010101` nos futuros sprites HD-2D) sobre fundo ardósia-petróleo (`#162225`–`#10181B`).
   - **Linhas internas mais finas** (`40–60%` da espessura externa) para separar dobras pesadas do capuz e da capa, costuras e tiras do colete de couro, fivelas de ferro escurecido e traços do rosto élfico.
3. **Sombreamento em 3 Planos Tonais (*3-Step Cel-Painterly*):**
   - Luz canônica **zenital-frontal a 45°**, em **3 degraus nítidos** (**Sombra → Base → Luz**), evitando *airbrush* plástico ou reflexos cromados exagerados.
4. **Acabamento de Materiais:**
   - **Capa com Capuz (Carvão Fosco):** tecido opaco pesado, barra levemente gasta pelo uso e **capuz sempre vestido** na forma base, com fecho simples de ferro escurecido na clavícula.
   - **Armadura de Couro Leve & Tiras:** colete ajustado sem placas metálicas pesadas, alça diagonal peitoral, cinto duplo com fivelas foscas, **braçadeiras leves** e **luvas sem dedos** deixando os dedos acinzentados expostos.
   - **Roupas Internas Pretas:** túnica e calça ajustadas de tecido escuro fosco que permitem silhueta ágil e esguia.
   - **Cabelo Branco:** blocagem em mechas largas e repicadas, emoldurando claramente o rosto exposto por dentro da abertura do capuz (legível ao reduzir para `sprite_scale = 0.5`).

---

## 2. Engenharia de Paleta & Orçamento Cromático de Konan

### 2.1 Quantas Cores São Usadas
- **Fórmula da Forma Base (`7 × 3 + 1` = 22 cores estruturais):**
  - **7 famílias de material**, cada uma com exatamente **3 degraus tonais** (**Sombra**, **Base**, **Luz**) = **21 cores**.
  - **1 contorno universal** (`#07090C` / `#010101`) = **22 cores**.
  - **+ 2 micro-realces neutros compartilhados** (aresta de ferro fosco `#59616B` em fivelas/fechos/esferas de fumaça e brilho discreto da íris `#C95B66`) = **24 cores catalogadas**.
- **Sem Rampa de Transformação:** diferente de Azlan (*Forma Bestial*) e Edwin (*Polimorfia: Anão*), Konan **não possui forma alternativa**. Sua identidade de Ultimate (*X-Strike*) será baseada em coreografia/animação de ataque especial, a definir futuramente.

### 2.2 Adaptação Deliberada da Proporção Espacial (Monocromia Sombria)

Por decisão explícita do autor, Konan veste **apenas tons escuros sem nenhuma cor chamativa no traje**. A legibilidade em câmera 3/4 *top-down* é preservada separando **temperatura e valor** entre capa carvão fria, couro escuro quente e tecido interno preto:

| Camada Cromática | Aplicação em Konan | Papel Visual na Cena |
|---|---|---|
| **1. Neutros Sombrios em 3 Planos** (`~76%`) | Capa/capuz carvão (`~36%`) + Couro escuro leve (`~22%`) + Roupas internas pretas (`~18%`) | Criam profundidade sem virar mancha chapada contra o contorno `#07090C` e o piso `#10181B`. |
| **2. Secundários Frios / Funcionais** (`~12%`) | Pele élfica acinzentada (`~6%`) + Ferro fosco/tiras/contorno (`~6%`) | Destacam rosto, mãos livres, orelhas pontudas, fivelas, bainhas e esferas de fumaça. |
| **3. Assinatura Monocromática** (`~10%`) | **Cabelo Branco Lunar** (moldura frontal sob o capuz) | Substitui a cor heráldica saturada de Azlan/Edwin mantendo contraste imediato no rosto/cabeça. |
| **4. Único Ponto Focal Cromático** (`< 0,5%`) | **Olhos Carmesim Leve** (vermelho suave) | Único matiz vivo do personagem, guiando o olhar para a expressão sob o capuz. |

### 2.3 Paleta Canônica de Konan (22 Cores Estruturais + Realces)

| # | Rampa / Material | Sombra | Base | Luz | Função & Detalhes |
|---:|---|---|---|---|---|
| 1 | **Capa Carvão** *(Charcoal Cloak)* | `#121519` | `#1E232A` | `#2E353F` | `~36%` · Capuz vestido e capa longa até meia-panturrilha; matiz frio fosco, sem forro colorido. |
| 2 | **Couro Escuro** *(Dark Leather)* | `#181515` | `#272221` | `#3A3331` | `~22%` · Colete leve, braçadeiras, luvas sem dedos, bainhas, coldre de coxa e botas até o joelho. |
| 3 | **Roupas Pretas** *(Black Garments)* | `#0D0F12` | `#15181D` | `#22272F` | `~18%` · Túnica interna de manga longa e calças ajustadas ágeis. |
| 4 | **Cabelo Branco** *(White Hair)* | `#9BA3AF` | `#CDD4DE` | `#EEF3F8` | `~10%` · Mechas largas repicadas enquadrando as laterais do rosto dentro do capuz. |
| 5 | **Pele Élfica Acinzentada** *(Ashen Elf Skin)* | `#6E7278` | `#8F949C` | `#AEB3BC` | `~6%` · Tom pálido cinza-frio sutil (nem humano pêssego nem roxo saturado) no rosto, orelhas e dedos. |
| 6 | **Ferro & Tiras** *(Iron & Straps)* | `#231F1D` | `#3B3532` | `#59616B` | `~6%` · Fecho da capa, fivelas foscas, tiras de amarração e esferas de Bomba de Fumaça. |
| 7 | **Olhos Carmesim Leve** *(Soft Crimson Eyes)* | `#6B2229` | `#A33944` | `#C95B66` | `< 0,5%` · Íris vermelho-carmesim contido e elegante; único acento cromático do design. |
| — | **Contorno Universal** | `#07090C` | — | — | Contorno externo contínuo de leitura no piso escuro (futuro `#010101` em sprite HD-2D). |

---

## 3. Ficha Canônica — Herói #03: KONAN

### 3.1 Especificações Físicas, Biológicas e Visuais

| Atributo | Especificação Canônica |
|---|---|
| **Nome / Classe** | **Konan** · *Elfa Assassina de Sombras* (`Rogue` · slot `"rogue"`) |
| **Raça** | **Elfa** (orelhas pontudas visíveis emergindo entre as mechas brancas nas laterais do capuz) |
| **Altura** | **1,73 m** (`~84%` dos `2,05 m` de Azlan · `5 cm` mais baixa que os `1,78 m` de Edwin) |
| **Proporção de Cabeças** | **7,0 cabeças** (silhueta esguia, ágil e equilibrada) |
| **Peso Estimado** | **~58 kg** base · **~63 kg** equipada com couro leve, bainhas e bombas de fumaça |
| **Estrutura / Biotipo** | **Esguio-atlético de assassina:** ombros compactos, cintura estreita, pernas ágeis sem placas metálicas pesadas |
| **Pele** | **Levemente acinzentada** (`#6E7278`–`#AEB3BC`), fria e pálida |
| **Cabelos** | **Brancos** (`#9BA3AF`–`#EEF3F8`), em mechas largas e repicadas visíveis por dentro da abertura do capuz |
| **Rosto & Capuz** | **Capuz escuro vestido** em todas as vistas; **rosto 100% exposto** (sem máscara, bandana ou gola cobrindo boca/nariz) |
| **Olhos & Expressão** | **Carmesim leve / vermelho suave** (`#A33944`); expressão base fria, calma e observadora |
| **Traje & Acessórios Fixos** | Capa com capuz carvão fosco (fecho de ferro escuro na gola), colete leve de couro escuro sobre roupa preta, alça diagonal peitoral, cinto utilitário com **2 esferas foscas de Bomba de Fumaça**, **2 bainhas de adaga** nos quadris (adagas guardadas), pequeno coldre/bolsa de couro na coxa direita, **braçadeiras leves + luvas sem dedos** e **botas macias de couro escuro até o joelho** |
| **Postura Base (Sem Armas)** | **Alerta e contida:** corpo ereto e leve, braços soltos com mãos vazias prontas para saque rápido ou passo furtivo |
| **Estado Alternativo** | **Não possui transformação física.** Em *Bomba de Fumaça* (*Stealth*), adota postura baixa agachada envolta em fumaça carvão sutil. Sua Ultimate é o **`X-Strike`** (coreografia/animação especial a definir futuramente) |

### 3.2 Prancha 01 — Turnaround Completo (3 Vistas Sem Armas) & Sistema de Paleta

![Konan — Turnaround 3 Vistas e Paleta](../referencias/konan/01_konan_turnaround_paleta.png)

**Leitura obrigatória das 3 vistas:**
- **Frente (`FRONT VIEW`):** capuz escuro vestido com rosto élfico acinzentado totalmente exposto, mechas brancas enquadrando as bochechas, pontas das orelhas visíveis, olhos carmesim suave, fecho de ferro escuro na gola, colete leve de couro escuro sobre roupas pretas, braçadeiras e luvas sem dedos (mãos vazias), cinto com 2 esferas de fumaça e 2 bainhas de adaga nos quadris, bolsa presa na coxa direita e botas de couro escuro até o joelho.
- **Perfil 3/4 (`3/4 VIEW`):** confirma a profundidade do capuz vestido com o rosto exposto em ângulo, recorte lateral das orelhas élficas, silhueta esguia de `1,73 m`, caimento da capa atrás dos ombros deixando os braços livres e posição dos acessórios de cintura/coxa.
- **Costas (`BACK VIEW`):** capuz escuro vestido contínuo com a capa carvão cobrindo as costas até meia-panturrilha (barra levemente gasta), pontas das orelhas ainda discretamente visíveis nas laterais do capuz, botas escuras e mãos vazias ao lado do corpo.

### 3.3 Prancha 02 — Postura Base vs. Furtividade (*Bomba de Fumaça*), Expressões & Escala

![Konan — Postura Normal, Furtividade, Expressões e Escala](../referencias/konan/02_konan_furtividade_expressoes.png)

- **Postura Normal (`1,73 m`) vs. Postura Furtiva (*Bomba de Fumaça*):** exatamente a mesma Konan (zero forma alternativa, mãos vazias, adagas embainhadas), passando da guarda ereta para um agachamento baixo e dinâmico envolto em volutas discretas de fumaça cinza-carvão nos pés e barra da capa.
- **3 Expressões Faciais (`FACIAL EXPRESSIONS`):** `COLD & STOIC` (neutra/calculista), `OPPORTUNIST SMIRK` (meio-sorriso confiante para janelas de *Oportunista*) e `SHADOW FOCUS` (foco cerrado de combate).
- **Comparativo de Escala (`PARTY SCALE COMPARISON`):** **Azlan (`2,05 m`)** · **Edwin (`1,78 m`)** · **Konan (`1,73 m`)** lado a lado na mesma linha de base.

### 3.4 Prancha 03 — Estudo Anatômico, Proporções & Renderização de Materiais

![Konan — Anatomia, Proporções e Materiais](../referencias/konan/03_konan_anatomia_materiais.png)

- **Régua Anatômica (`7 cabeças · 1,73 m`):** confirma proporção ágil e esguia em linha direta com os estudos de Azlan e Edwin.
- **4 Close-ups de Materiais e Acessórios:**
  1. `HOOD, WHITE HAIR & ELVEN FACE` (frente e perfil 90° com rosto descoberto, cabelo branco, orelha pontuda e olhos carmesim suave);
  2. `DARK CLOAK & LIGHT LEATHER VEST` (fecho fosco de ferro, dobra pesada da capa carvão e textura do couro escuro leve);
  3. `UTILITY BELT & SMOKE BOMBS` (cinto com fivelas foscas e as 2 esferas escuras de *Bomba de Fumaça*);
  4. `FINGERLESS GLOVES & SHEATHED DAGGERS` (braçadeira leve + luva sem dedos deixando dedos acinzentados livres e bainha de couro com adaga guardada).

---

## 4. Kit de Gameplay no GDD v3.0 (Referência Vigente)

> **Implementação (23/12/2026):** Konan está jogável em `HeroRogue` (`scripts/heroes/hero_rogue.gd`, `konan_anim_data.gd`, `scripts/vfx/konan_vfx.gd`), com 66 folhas próprias e **Adagas Duplas**, **Facas de Arremesso** e **Besta Leve**. Aguarda aprovação visual do autor; a coreografia atual do *X-Strike* (3 cortes em X + golpe final) é proposta.

| Slot | Nome | Mecânica & Escalonamento (GDD v3.0 §4.2 / §5.3) |
|---|---|---|
| **Atributos** | **Primários: `DEX` / `FOR`** | `FOR ↑` · `DEX ↑↑↑` · `CON —` · `INT —` · `WIS ↑` · `CHA —` |
| **Arsenal (GDD §6.2)** | **6 Armas de `DEX` (3 slots em run)** | *Melee:* **Adagas Duplas**, **Espada Curta Dupla**, **Espada Curta/Escudo** · *Médio alcance:* **Facas de Arremesso**, **Besta Leve**, **Pistolas Duplas** *(no jogo: Adagas Duplas, Facas de Arremesso e Besta Leve; as demais ainda não existem).* |
| **Dash** | **Passo de Sombra** | Dash de longa distância com **2 cargas iniciais** (evolui até 3). Escala com `DEX` (distância e recarga). |
| **Passiva** | **Oportunista** | **Crítico garantido** ao atacar **pelas costas** ou alvos com **HP cheio** (no código legado, também ao sair de *Stealth*). Escala com `+FOR; -DEX`. |
| **Ativa** | **Bomba de Fumaça** | Dano em área + **invisibilidade (*Stealth*)** para Konan + lentidão/cegueira nos inimigos. Escala com `DEX`. |
| **Ultimate** | **X-Strike** | Múltiplos cortes em **X** com alto dano em área; Konan fica **inalvejável** durante a execução. **Carga:** críticos e ataques pelas costas/flancos. *(Sem forma alternativa; design e animação especial do `X-Strike` serão definidos posteriormente com o autor.)* |
