# The Legends of Lion’s Harp

Design do jogo 3D isométrico

Game Design Document v3.0 | 16 de setembro de 2026

Action Roguelite · Survivor-like · Gestão de Taverna · Godot 4.6.1 · 3D isométrico

Direção vigente: todo o mundo jogável, personagens, armas, dungeon e taverna passa a ser 3D isométrico. Câmera ortográfica fixa; gameplay no plano XZ; Y vertical; modelos com rig e animação esquelética. HUD, ícones e menus permanecem interface plana sobre o mundo. Esta revisão substitui a v2.3 para produção futura. O executável 0.1 continua um protótipo 2D legado; a migração do código ainda será executada. Kits, atributos e catálogos do jogo completo são preservados, com escopo do protótipo separado na seção 13 e contratos 3D na seção 14.

> **Atualização vigente do protótipo (03/12/2026 — 2D Top-Down):** Por decisão do autor (`AGENTS.md` e `docs/PROTOTIPO_2D.md`), o protótipo jogável atual é desenvolvido em **2D top-down** no Godot 4.6.1, com spritesheets 2.5D integrados por golpe e VFX em PixelFX, mira travada no cursor com mecânica de recuo ("andar de costas" a `-35%` de velocidade) e HUD/Taverna/Arena polidos. Kits, atributos, arsenal, infusões, economia e loop deste GDD seguem válidos; as exigências de malhas, rigs e câmera 3D da seção 14 permanecem suspensas enquanto durar o protótipo 2D.

## 1. Visão Geral do Jogo

| Campo | Detalhe |
| --- | --- |
| Título | The Legends of Lion's Harp |
| Gênero | Action Roguelite (Survivor-like) com Gestão de Taverna |
| Engine | Godot 4.6.1 · pipeline 3D |
| Plataformas | Protótipo: Windows x64. Linux/macOS e Mobile permanecem perspectivas futuras, sem validação nesta revisão. |
| Duração de Run | ~30 minutos por aventura na Dungeon |
| Público-alvo | Fãs de Vampire Survivors, Hades e Shop Titans |

### Loop Principal

O jogo opera em um ciclo contínuo de três fases que se reforçam mutuamente:

| Fase | Duração | Objetivo | Resultado |
| --- | --- | --- | --- |
| Aventura na Dungeon | ~30 min | Sobreviver, construir build e derrotar bosses | Recursos, XP e loot |
| Coleta & Extração | Pós-run | Retorno com loot ou derrota parcial | Sucata, Ouro, Relíquias |
| Taverna (Meta-Loop) | Livre | Crafting, upgrades permanentes e narrativa | Heróis mais fortes |

| VISÃO | Lion's Harp não é apenas um survivor — é um roguelite com identidade de mundo. A Taverna serve como âncora emocional entre as runs, transformando cada derrota em progresso narrativo e mecânico. |
| --- | --- |

## 2. Sistema de Atributos (Core RPG)

O sistema usa os 6 atributos clássicos de RPG, cada um com máximo de 20 pontos. Os atributos são divididos em dois grupos para facilitar a leitura de build pelo jogador.

### 2.1 Atributos Físicos

| Atrib. | Abrev. | Efeitos Primários | Efeito Secundário / Sinergia |
| --- | --- | --- | --- |
| Força | FOR | Dano físico, Knockback, Capacidade de Carga | Escala Maestria de Troca (Azlan); reduz penalidade de armadura |
| Destreza | DEX | Velocidade de ataque, Chance de Crítico, Evasão | Velocidade de movimento; reduz cooldown de Dash |
| Constituição | CON | HP Máximo, Regeneração de HP, Tenacidade | Tenacidade reduz duração de Stun/Slow; base para Escudo (Paladino) |

### 2.2 Atributos Arcanos

| Atrib. | Abrev. | Efeitos Primários | Efeito Secundário / Sinergia |
| --- | --- | --- | --- |
| Inteligência | INT | Dano Mágico (INT), Redução de Cooldown | Identifica itens automaticamente; escala Blink Arcano (Mago) |
| Sabedoria | WIS | Dano Mágico (WIS), Raio de Coleta (Ímã) | Percepção de armadilhas; escala Passo Etéreo (Clérigo) |
| Carisma | CHA | Dano Mágico (CHA), Sorte de Drop, Crítico de Skills | Melhora preços na Taverna; escala interações com NPCs de dungeon |

### 2.3 Regras de Progressão de Atributos

Limite máximo de 20 pontos por atributo por run.

Ao atingir 20, o atributo some das opções de level up — aumentando a chance de Proficiências aparecerem.

Cada herói possui atributos de escalonamento indicados nas habilidades como (+FOR) ou (-CON): o sinal + indica escalonamento principal (maior ganho por ponto), e o sinal - indica escalonamento secundário (ainda escala positivamente, mas com ganho menor por ponto). Uma habilidade com (+DEX e -FOR) melhora com ambos os atributos — só melhora mais rápido com DEX do que com FOR.

Atributos no limite máximo em múltiplos slots desbloqueiam Infusões de Atributo — bônus únicos por combinação.

| DESIGN | Separar visualmente Físico vs Arcano orienta o jogador a tomar decisões de build mais intuitivas, sem precisar memorizar 6 stats independentes. |
| --- | --- |

## 3. Estrutura da Dungeon

A dungeon é dividida em 5 fases de escalada, cada uma com um Boss ao final. A run completa dura ~30 minutos e culmina na Extração com loot máximo — ou na morte com perda parcial.

### 3.1 Linha do Tempo (Pacing)

| Fase | Período | Foco de Gameplay | Evento Especial |
| --- | --- | --- | --- |
| Exploração | 0–5 min | Fechar 3 slots de arma; explorar mapa; aprender inimigos básicos | 1º Boss (min 5) |
| Escalada | 5–10 min | Inimigos com novas habilidades (ranged, shields); 1ª Infusão | 2º Boss (min 10) + Evento Aleatório |
| Build Mastery | 10–15 min | Maximização de atributos; busca por Infusões de Elite | 3º Boss (min 15) |
| Alta Tensão | 15–20 min | Densidade crítica; decisões de Extração antecipada vs continuar | 4º Boss (min 20) + Evento Aleatório |
| Sobrevivência | 20–30 min | Máxima densidade; infusões Elite obrigatórias para sobreviver | 5º Boss Final (min 25) |

### 3.2 Pontos de Interesse no Mapa

| Ponto | Função | Risco / Custo |
| --- | --- | --- |
| Altar / Baú de Itens | Troca de armas e cantrips; principal fonte da 3ª arma | Nenhum — mas exige desvio de rota |
| Baú de Suprimentos | Ouro, Sucata e itens consumíveis raros | Guardados por inimigos elite |
| Fonte de Vitalidade | Cura percentual de HP (essencial para melee e tanks) | Posição fixa — force o jogador a se movimentar |
| Portal de Risco | Sala opcional com dificuldade multiplicada; recompensa lendária | Sem retorno se entrar — run within a run |
| NPC Errante | Mercador ou contratante com oferta única por run | Tempo limitado — desaparece após ~60s |
| Armadilha Oculta | Detectável com WIS suficiente; causa dano massivo se ignorada | Invisível sem stat de Sabedoria |

### 3.3 Sistema de Extração

O risco de continuar na dungeon versus sair com o loot atual é a principal decisão estratégica da run. A morte é definitiva para o loot — não há recuperação de itens perdidos.

| Resultado | Condição | Loot Recuperado | Penalidade |
| --- | --- | --- | --- |
| Vitória Total | Derrotar o 5º Boss | 100% do loot + Recompensas Lendárias | — |
| Extração Segura | Usar Cristal de Fuga (comprado do NPC Errante) + Portal de Saída | 100% do loot acumulado até o momento | Sem bônus de boss final; Cristal é consumido |
| Derrota | HP chegou a 0 | 30–50% de Sucata + XP parcial via NPC | Perde TODO o loot, itens e acessórios da run |

O Cristal de Fuga é vendido pelo NPC Errante dentro da dungeon por Ouro — mas o NPC aparece em momento e local aleatórios. Alternativamente, pode ser craftado na Taverna após certas melhorias e levado para a run.

Comprar o Cristal é uma decisão de investimento: gastar Ouro agora para garantir o loot, ou arriscar ir até o Boss Final?

A morte não tem rede de segurança — o peso da derrota é total. Cada item carregado aumenta o custo emocional de morrer.

| PESO DA MORTE | Não há 'limbo' nem recuperação especial. O que você perde, perde. Isso torna cada run valiosa e cada decisão de continuar genuinamente tensa. |
| --- | --- |

## 4. Mecânicas de Combate

### 4.1 Estrutura de Kit (Todos os Heróis)

Cada herói possui exatamente 4 habilidades. Todas escalam com atributos específicos e evoluem via bosses.

| Slot | Nome | Descrição | Nota de Design |
| --- | --- | --- | --- |
| Dash | Mobilidade | Com i-frames. Padrão do protótipo: Espaço; remapeável. | Primeira impressão de game feel — DEVE ser responsivo |
| Passiva | Identidade | Sempre ativa. Define o estilo de jogo do herói | Deve ser perceptível a cada 5–10s de combate |
| Ativa | Ferramenta | Cooldown explícito. Controle de espaço ou burst de dano | Deve ter uso defensivo E ofensivo para versatilidade |
| Ultimate | Virada | Carregada por condição única por herói (não só abates) | Som + visual IMPACTANTE — o jogador deve se sentir poderoso |

### 4.2 Carga de Ultimate por Herói

Cada herói carrega a Ultimate de forma diferente, reforçando sua identidade de jogo:

| Herói | Condição de Carga | Justificativa |
| --- | --- | --- |
| Azlan (Fighter) | Abates e alternâncias após dano válido; impedir carga ao alternar parado. | Reforça a mecânica de troca de armas |
| Edwin (Mago de Magia Selvagem) | Acúmulos de Mana gerados pela Passiva | Loop perfeito com o Fluxo Arcano |
| Konan (Elfa Rogue / Assassina) | Críticos e ataques pelas costas | Incentiva posicionamento ativo |
| Paladino (Tanque) | Dano recebido (não abates) | Recompensa ficar no front — identidade de tanque |
| Clérigo (Suporte) | Curas realizadas + dano ao alvo marcado | Equilibra as duas funções do herói |

### 4.3 Mira no Cursor, Alinhamento Corporal e Recuo ("Andar de Costas")

- **Olhar e ataque travados no mouse:** durante o combate na dungeon, o herói mantém postura, orientação visual (`down`/`up`/`side` espelhada ou rotação de combate) e golpes sempre voltados para o ponteiro do mouse, de forma independente da direção de deslocamento (`WASD`).
- **Andar de Costas (Recuo):** quando o jogador se desloca contra a direção da mira (`dot(direção_movimento, direção_mira) < -0.25`, ex.: andar para a esquerda com `A` enquanto mira para a direita), o herói caminha de costas mantendo o foco no alvo com **redução mínima de 30% na velocidade** (calibrada em **-35%**, multiplicador `0.65×` no protótipo), animação de passos em reverso, chevron âmbar sob os pés e aviso tático no HUD (`◀ RECUANDO (-35%)`).
- **Nota de design:** cria uma decisão tática real de posicionamento — recuar golpeando é seguro para kiting ao custo de mobilidade reduzida, exigindo alternância consciente com viradas ou o Dash (`Passo do Predador`) para reposicionamento rápido.

## 5. Heróis — Kits Detalhados

O jogo completo prevê os cinco heróis abaixo, com disponibilidade e desbloqueios a definir pela progressão da Taverna. A build jogável atual libera **Azlan** e **Edwin** (`RunData.PLAYABLE_HEROES`), mantendo **Konan** (*concept art* canônica definida em `docs/personagens/heroi_03_konan.md`, aguardando implementação visual e substituição do placeholder legado *Kael*), Aldric e Elara em espera até definição final com o autor. Todos os heróis previstos para pós-demo terão versão 3D com animação esquelética.

| 1. Azlan<br>Leonino Fighter  ·  Atributos Primários: FOR / DEX |  |
| --- | --- |
| Atributos | FOR ↑↑  DEX ↑↑  CON ↑  INT —  WIS —  CHA — |
| Dash | Passo do Predador — Dash físico padrão com i-frames. Escala com DEX (distância e duração). |
| Passiva | Maestria de Troca — Ao alternar armas, o próximo ataque recebe Crítico 100% e Knockback aumentado. Escala com FOR. |
| Ativa | Ponteiro de Ferro — Estocada perfurante em linha reta. Aplica Vulnerabilidade (+dano recebido). Escala com +DEX; -FOR. |
| Ultimate | Desafiando a Morte — Imortalidade por X segundos. Ataques curam HP fixo durante a duração. Carga: abates + alternâncias de arma. |
| Design | Herói de entrada ideal. A Maestria de Troca ensina a mecânica central de 3 armas organicamente. Nível de habilidade: Baixo. |

| 2. Edwin<br>Humano Mago de Magia Selvagem  ·  Atributos Primários: INT / WIS |  |
| --- | --- |
| Atributos | FOR —  DEX —  CON ↓  INT ↑↑↑  WIS ↑  CHA ↑ |
| Dash | Blink Arcano — Teleporte instantâneo que ignora colisões. Distância e recarga escalam com INT. |
| Passiva | Fluxo Arcano — Magias geram Acúmulos de Mana. A cada X acúmulos, a próxima Ativa tem poder dobrado. Escala com +CHA; -INT. |
| Ativa | Onda de Choque — Explosão circular. Dano em área + empurra inimigos baseado em WIS. Controle de espaço primário. Escala com INT. |
| Ultimate | Surto de Magia Selvagem — Sorteia 1 entre 5 efeitos (trava de 1× por run para Anão): Chuva de Meteoros (26,33%), Rajada Prismática (26,33%), Ignição Espontânea & Reflexos (25,00%), Engasgo de Graxa & Mísseis Erráticos (19,33%) ou Polimorfia Selvagem: Anão (3,00%, transforma Edwin em um anão estressado com hurtbox ~28% menor mantendo 100% seu kit normal de magias). Carga: acúmulos de Mana. |
| Design | Canhão de vidro caótico e versátil. Ensina posicionamento por ter pouca defesa, com surtos de alto impacto e improviso tático. Nível de habilidade: Baixo-Médio. |

| 3. Konan<br>Elfa Assassina de Sombras (Rogue)  ·  Atributos Primários: DEX / FOR |  |
| --- | --- |
| Atributos | FOR ↑  DEX ↑↑↑  CON —  INT —  WIS ↑  CHA — |
| Dash | Passo de Sombra — Dash de longa distância com 2 cargas iniciais. Escala com DEX (distância e recarga de carga). |
| Passiva | Oportunista — Crítico garantido ao atacar pelas costas ou inimigos com HP cheio. Escala com FOR; escala menor com DEX. |
| Ativa | Bomba de Fumaça — Causa dano em área, e gera invisibilidade para o Rogue + lentidão/cegueira em inimigos. Escala com DEX. |
| Ultimate | X-Strike — Múltiplos cortes em X. Alto dano em área. Rogue fica inalvejável durante execução. Carga: críticos e flancos. |
| Design | Herói de alto risco/recompensa. Posicionamento é tudo. Invisibilidade cria janelas de setup únicos. Nível de habilidade: Alto. |

| 4. Paladino<br>Bastião Sagrado  ·  Atributos Primários: CON / FOR |  |
| --- | --- |
| Atributos | FOR ↑  DEX —  CON ↑↑↑  INT —  WIS —  CHA ↑ |
| Dash | Investida de Escudo — Avança empurrando inimigos e negando dano. Colisão com parede causa dano adicional. Escala com +FOR; -CON. |
| Passiva | Aura de Retribuição — Reflete % do dano recebido. Dano sagrado contínuo em área ao redor. Escala com +CHA; -CON. |
| Ativa | Julgamento — Raio de luz cai em área selecionada. Dano + concede Escudo de Absorção baseado em CON. Escala com CHA. |
| Ultimate | Santuário Inviolável — Domo que torna aliados invulneráveis + dano radiante + lentidão. Carga: dano recebido e refletido, abate de morto-vivo e demônios. |
| Design | Tanque de retribuição que se fortalece ao ser cercado. Único herói que carrega Ultimate sendo atacado — muda fundamentalmente o posicionamento. Nível de habilidade: Médio. |

| 5. Clérigo<br>Oráculo de Luz  ·  Atributos Primários: WIS / CHA |  |
| --- | --- |
| Atributos | FOR —  DEX —  CON ↑  INT —  WIS ↑↑  CHA ↑↑ |
| Dash | Passo Etéreo — Torna-se intangível durante um curto período, atravessando inimigos. Escala com WIS. |
| Passiva | Conduíte Divino — Curar ou causar dano com a Ativa concede buff: próximo ataque causa dano radiante adicional. Escala com +WIS; -CHA. |
| Ativa | Chama Guia — Causa dano e marca inimigo; converte parte do dano ao alvo em cura para o atacante. Escala com +CHA; -WIS. |
| Ultimate | Intervenção Divina — Pilar de luz móvel que cura aliados e causa dano sagrado contínuo. Carga: curas realizadas + dano ao marcado. |
| Design | Suporte ofensivo único: dano e cura são o MESMO recurso. A Chama Guia cria um loop que recompensa agressividade. Nível de habilidade: Médio-Alto. |

## 6. Arsenal Dinâmico (Sistema de 3 Armas)

O jogador possui 3 slots de arma/cantrip, alternáveis com teclas 1/2/3 ou Scroll do mouse. Este é o coração do sistema de build.

No recorte inicial, cada nível apresenta três ofertas distintas e elegíveis: atributo FOR/DEX/CON, arma faltante ou proficiência, e infusão ou fallback útil. A ordem é embaralhada. Itens no máximo não reaparecem como melhoria sem efeito. As porcentagens da v2.3 (incluindo 155%/180%) não constituíam distribuição válida; não implementá-las nem normalizá-las silenciosamente. A tabela abaixo registra a política do protótipo; a distribuição ampliada da demo permanece a balancear.

### 6.1 Ofertas no Level Up

| Oferta | Elegibilidade | Benefício | Fallback |
| --- | --- | --- | --- |
| Atributo | FOR/DEX/CON abaixo de 20 | +2 no atributo; variante +1/+1 na demo a validar | Proficiência útil |
| Arma ou proficiência | Machado enquanto faltar; lança vem do baú | Preencher arsenal ou melhorar a build | Bônus ainda abaixo do teto |
| Infusão | Fogo/Raio em arma identificada; nível até 3 | Nova infusão ou melhoria; ambas III ativam Plasma | Proficiência distinta e útil |

No protótipo, a oferta de atributo concede +2 em FOR, DEX ou CON elegível, limitada a 20. Para a demo e o jogo completo, validar também a variante aleatória +1/+1 em dois atributos distintos. A seleção aleatória considera apenas benefícios que ainda podem ser aplicados.

Atributos no limite (20) desaparecem como opção de level up, aumentando a chance de Proficiências e Infusões.

Proficiências são buffs passivos vinculados a um estilo de jogo ou tipo de arma.

Novas armas surgem APENAS via mapa quando 3 slots estão preenchidos — força decisões de troca.

### 6.2 Arsenal Completo — Armas e Magias

Todos os itens do arsenal em uma tabela unificada. A coluna Usuários indica quais heróis têm proficiência em cada item. Azlan é o único com proficiência em todo o arsenal físico. Casters híbridos (Paladino e Clérigo) combinam arma física com 1–2 magias nos slots restantes. O Mago usa exclusivamente magias nos 3 slots.

| DESIGN | Magias foram adaptadas para combate em tempo real — não são iguais às do D&D. Cantrips (uso infinito) e magias com cooldown ocupam o mesmo tipo de slot do arsenal. |
| --- | --- |

Armas Físicas — Corpo-a-corpo

| Item | Atrib. | Alc. | Heróis | Descrição |
| --- | --- | --- | --- | --- |
| Espada Longa | FOR / DEX | Melee | Azlan, Paladino | Dano equilibrado, versátil. Arma padrão de entrada. |
| Machado Pesado | FOR | Melee | Azlan, Paladino | Alto dano por golpe, mais lento. Ideal para builds de FOR. |
| Martelo Pesado | FOR | Melee | Azlan, Paladino, Clérigo | Dano de concussão. Paladino e Clérigo têm proficiência por natureza da classe. |
| Lança | FOR / DEX | Melee | Azlan, Paladino | Alcance ligeiramente maior. Bom para manter distância em melee. |
| Espada Curta/Escudo | DEX | Melee | Azlan, Paladino, Rogue | Dano menor, mas escudo concede bônus de defesa passivo. |
| Espada Curta Dupla | DEX | Melee | Azlan, Rogue | Alta velocidade de ataque, dano por golpe menor. Build de DEX. |
| Adagas Duplas | DEX | Melee | Azlan, Rogue | Velocidade máxima, dano mínimo por golpe. Ideal para críticos do Rogue. |
| Maça | FOR | Melee | Azlan, Paladino, Clérigo | Dano de concussão sólido. Arma padrão do Clérigo. |
| Martelo de Mão | FOR | Melee | Azlan, Paladino, Clérigo | Versão leve do Martelo Pesado. Pode ser usado com escudo. |

Armas Físicas — À Distância

| Item | Atrib. | Alc. | Heróis | Descrição |
| --- | --- | --- | --- | --- |
| Arco | DEX | Longo | Azlan | Dano consistente à distância. Versatilidade de kite. |
| Besta Pesada | DEX | Longo | Azlan | Alto dano por disparo, recarga lenta. Burst à distância. |
| Rifle de Repetição | DEX | Longo | Azlan | Cadência alta, dano por disparo menor. Pressão constante. |
| Besta Leve | DEX | Médio | Azlan, Rogue | Equilíbrio entre cadência e dano. Rogue usa para flancos à distância. |
| Facas de Arremesso | DEX | Médio | Azlan, Rogue | Projéteis rápidos. Combo natural com Passo de Sombra do Rogue. |
| Pistolas Duplas | DEX | Médio | Azlan, Rogue | Cadência altíssima, recarga periódica. Estilo agressivo. |

Magias — Arcanas (Mago)

| Item | Atrib. | Alc. | Heróis | Descrição |
| --- | --- | --- | --- | --- |
| Dardo de Chamas | INT | Longo | Mago | Projétil de fogo com queimadura leve. Principal dano à distância do Mago. |
| Míssil Arcano | INT | Longo | Mago | Lança 3 projéteis que perseguem o alvo. Não erra. Exclusivo do Mago. |
| Toque Galvânico | INT | Melee | Mago | Descarga elétrica no contato. Imobiliza brevemente. Escapa de cercamento. |
| Raio Glacial | INT | Médio | Mago | Feixe de gelo que causa dano e reduz velocidade. Sinergia com Infusão de Gelo. |
| Orbe Cromático | INT | Longo | Mago | Projétil com elemento escolhido antes do lançamento. Sinergia com qualquer Infusão. |
| Cone de Brasas | INT | Melee/Cone | Mago | Chamas em cone curto à frente. Limpa grupos próximos. |
| Fogueira Arcana | INT | Área/Zona | Mago | Cria zona de fogo persistente no chão. Controle de espaço. |
| Toque Gelado | INT | Médio | Mago | Projétil necrótico que bloqueia regeneração de HP temporariamente. |

Magias — Sagradas (Paladino)

| Item | Atrib. | Alc. | Heróis | Descrição |
| --- | --- | --- | --- | --- |
| Golpe Divino | CHA | Melee | Paladino | Burst de dano radiante no próximo ataque físico. Funciona com qualquer arma. |
| Golpe Ardente | CHA | Melee | Paladino | Próximo ataque aplica chamas no alvo. Sinergia com Infusão de Fogo. |
| Golpe Trovejante | CHA | Melee | Paladino | Próximo ataque causa knockback poderoso. Combo com Investida de Escudo. |
| Punho Sagrado | CHA | Melee | Paladino | Soco radiante com dano em área. Alternativa melee sem arma física equipada. |
| Escudo da Fé | CON | Pessoal | Paladino, Clérigo | Campo de proteção que reduz dano recebido. Paladino carrega Ultimate mais rápido. |
| Bênção de Batalha | CHA | Curto | Paladino, Clérigo | Aura de buff ofensivo: aumenta acerto e crítico por alguns segundos. |

Magias — Divinas (Clérigo)

| Item | Atrib. | Alc. | Heróis | Descrição |
| --- | --- | --- | --- | --- |
| Chama Sagrada | WIS | Médio | Clérigo | Chama divina que cai sobre o inimigo. Ignora cobertura. Cantrip de uso constante. |
| Dobra da Morte | WIS | Longo | Clérigo | Dano necrótico maior em inimigos já feridos. Finalizador eficiente. |
| Raio Guiado | WIS | Longo | Clérigo | Projétil radiante que aplica marca — próximos ataques ao alvo têm crítico aumentado. Combo com Chama Guia. |
| Palavra Curativa | CHA | Pessoal | Clérigo | Cura rápida de HP. Ativa loop da Passiva e carrega a Ultimate. |
| Ferir | WIS | Melee | Clérigo | Toque de alto dano necrótico. Combina com Passo Etéreo para alcançar alvos. |
| Luz Pulsante | WIS | Área | Clérigo | Pulso de luz ao redor do Clérigo. Dano leve + revela inimigos invisíveis e armadilhas. |
| Escudo da Fé | CON | Pessoal | Paladino, Clérigo | Campo de proteção que reduz dano recebido. |
| Bênção de Batalha | CHA | Curto | Paladino, Clérigo | Aura de buff ofensivo: aumenta acerto e crítico por alguns segundos. |

| PROFICIÊNCIAS | Azlan usa todo o arsenal físico. Rogue: espada curta/escudo, espada curta dupla, adagas duplas, besta leve, facas de arremesso, pistolas duplas. Paladino: corpo-a-corpo pesado, espada+escudo, maça, martelo + magias sagradas. Clérigo: maça, martelo de mão + magias divinas. Mago: apenas magias arcanas. |
| --- | --- |

## 6.3 Arquitetura de Animação e Combate

Cada arma possui moveset próprio, com poses e ritmo adequados à empunhadura. Personagem e arma são assets 3D separados: o corpo usa rig e animação esquelética; a arma é presa ao osso da mão por um socket. ComboMove sincroniza pose, trilha, janela de dano e deslocamento. Não produzir combinações de sprites personagem-com-arma.

| PRINCÍPIO | Corpo e arma são assets separados, mas a ação deve ser coordenada. Skeleton3D e AnimationTree controlam a pose; BoneAttachment3D prende a arma à mão. Evitar animações concorrentes sobre o mesmo transform. Clips de empunhadura podem variar por arma sem duplicar o modelo do personagem. |
| --- | --- |
| PROTÓTIPO 2D VIGENTE (03/12/2026) | Enquanto o protótipo segue em 2D top-down, Azlan utiliza spritesheets 2.5D integrados por golpe (4 quadros em 3 direções base `down`/`up`/`side` com espelhamento) combinados a efeitos PixelFX calibrados por ataque (`assets/vfx/pixelfx/`), em vez de sockets 3D. |

### 6.3.1 Movesets por Arma

Cada arma define seu combo como lista de ComboMove Resources. Cada recurso informa clip de ação, duração, momento do dano, janela de cancelamento, multiplicador e avanço no plano XZ. Quando Resources legados expressarem timing em frames, usar a referência autoral fixa de 60 Hz para converter para segundos, independentemente do FPS de renderização. Recalibrar impulsos em metros; valores antigos em pixels não são unidades 3D.

| Arma | Nº de Moves | Moveset | Característica |
| --- | --- | --- | --- |
| Espada Longa | 3 | Swing H + Swing V + Estocada frontal | Ritmo equilibrado, versátil. Arma de entrada ideal. |
| Machado Pesado | 3 | Swing H pesado + Swing V pesado + Giro 360° | Golpes lentos e pesados. O giro 360° é o finalizador de área. |
| Lança | 5 | Estocada lenta + 3 rápidos + Estocada longa com avanço | Combo mais longo do jogo. Pressão constante + finalizador de alcance. |
| Forma Bestial [R] (Azlan) | 4 | Garra 1 + Garra 2 + Dilaceração em X + Salto 360° | Ativa durante Desafiando a Morte (6 s); oculta arma, troca para postura `raged` e cura a cada acerto. |

### 6.3.2 Clips de corpo e compatibilidade de rigs

| Animação | Uso | Armas que a utilizam |
| --- | --- | --- |
| body/idle | Estado parado | Todas |
| body/locomotion | Locomoção com blending e rotação contínua do modelo 3D | Todas |
| body/dash | Dash com i-frames | Todas |
| body/hurt | Receber dano | Todas |
| body/swing_horizontal | Swing lateral — corpo inclina | Espada, Machado |
| body/swing_vertical | Swing vertical — corpo inclina | Espada, Machado, Lança |
| body/thrust | Estocada — corpo avança com ombro | Espada, Lança |
| body/spin_360 | Giro completo — corpo rotaciona | Machado (finalizador) |
| body/combo_finisher | Movimento de finalização genérico | Todas (opcional) |

### 6.3.3 Direção contínua no mundo 3D

A direção de movimento e ataque é contínua no plano XZ. O modelo gira no eixo Y, mantendo a câmera ortográfica fixa. Locomoção e ações são combinadas no AnimationTree; não há flip horizontal nem produção de oito sprites direcionais. A arma acompanha o socket da mão e recebe apenas animação local complementar quando necessária. Testar pés, empunhadura e silhueta no enquadramento isométrico real.

### 6.3.4 Item de Exceção de Proficiência

No jogo completo, um item pode permitir arma fora da proficiência natural. A implementação verifica compatibilidade do rig, socket e clips antes de equipar; não presume que carregar uma AnimationLibrary torna toda animação compatível. A penalidade proposta de execução 30% mais lenta precisa afetar pose, janela de dano e recuperação coerentemente. Essa exceção fica fora do protótipo inicial.

## 7. Evolução de Habilidades via Bosses

Ao iniciar a run, o jogador recebe imediatamente seu primeiro upgrade de habilidade — escolhendo entre Dash, Passiva ou Ativa. Os demais upgrades são concedidos ao derrotar cada boss. Como existem 5 bosses e o upgrade inicial já conta como o primeiro nível, cada habilidade pode ser evoluída até nível 3 ao longo da run.

| Momento | Gatilho | Tipo de Upgrade Oferecido | Afinidade |
| --- | --- | --- | --- |
| Início da Run | Automático ao entrar na dungeon | Dash, Passiva ou Ativa (define a direção da build) | Ancora o estilo de jogo da run |
| 1º Boss | 5 min | Dash, Passiva ou Ativa | Reforça ou redireciona a escolha inicial |
| 2º Boss | 10 min | Passiva ou Ativa (sinergia com armas coletadas) | Confirma o estilo de jogo |
| 3º Boss | 15 min | Ativa ou Dash (aprofunda o kit) | Leva o estilo ao máximo |
| 4º Boss | 20 min | Qualquer habilidade (permite correção de rota) | Curva de recuperação |
| 5º Boss | 25 min | Upgrade especial de boss — transforma uma habilidade | Recompensa máxima da run |

Limite de nível 3 por habilidade — o upgrade inicial (nível 1) + 2 upgrades de boss = máximo atingível.

Evolução visual + mecânica a cada nível (ex: Dash nível 3 ganha trilha de fogo).

Afinidade: escolhas anteriores aumentam a chance de upgrades sinérgicos aparecerem nos próximos bosses.

Não é possível evoluir a mesma habilidade em todos os bosses — forçando diversidade de kit.

| DECISÃO | Começar a run já com um upgrade cria identidade imediata. O jogador não espera 5 minutos para sentir que sua build existe — ela começa a tomar forma no segundo 1. |
| --- | --- |

## 8. Sistema de Infusão

Infusões são poderes obtidos durante a run via level up. A aquisição pertence à progressão temporária do jogador, mas cada escolha é vinculada a uma arma identificada. Cada arma admite uma infusão; a mesma infusão evolui naquela arma. A representação 3D utiliza materiais, trails e efeitos legíveis, preservando o sistema de marca e detonação.

### 8.1 Regras Fundamentais

Infusões aparecem como opção de level up (como bênçãos no Hades) — não são encontradas no mapa.

Cada arma/cantrip aceita uma Infusão ativa, vinculada no momento da escolha de infusão. A oferta identifica a arma; não é possível mover a infusão depois. No protótipo não há substituição de armas já ocupadas; a política de troca do arsenal completo precisa preservar ou descartar a infusão de forma explícita antes de ser implementada.

Infusões têm níveis (1→2→3): ao pegar a mesma Infusão novamente no level up, ela evolui na arma correspondente.

A Fusão Elite exige 2 Infusões DIFERENTES no nível máximo (nível 3) em duas armas diferentes.

### 8.2 Fluxo de Progressão de Infusão

| Etapa | Requisito | O que muda |
| --- | --- | --- |
| Infusão Nível 1 | Escolher Infusão no level up + arma com slot livre | Arma ganha propriedade elemental/mágica + visual alterado |
| Infusão Nível 2 | Mesma Infusão aparecer novamente no level up | Efeito mais forte, visual mais intenso |
| Infusão Nível 3 | Mesma Infusão aparecer uma terceira vez no level up | Máximo da Infusão — elegível para Fusão Elite |
| Fusão Elite | 2 armas com Infusões DIFERENTES ambas no nível 3 | Ambas as armas evoluem: visual, ataque e sinergia ativada |

### 8.3 Fusão Elite — Como Funciona

No protótipo, Fogo e Raio em armas diferentes, ambos no nível 3, ativam Plasma automaticamente. As armas mantêm modelos e identidade, com materiais, efeitos e sinergia próprios da fusão. Para o jogo completo, cada par deve definir alterações visuais e de ataque sem tornar o volume de dano incoerente com a arma exibida.

As Infusões é que se fundem — não as armas. Por isso qualquer combinação de arma/cantrip funciona: Espada de Fogo + Arco de Raio têm a mesma Fusão que Machado de Fogo + Firebolt de Raio.

Uma das armas passa a aplicar um debuff/marca nos inimigos ao atacar.

A outra arma passa a detonar essa marca ao atingir inimigos marcados, causando efeito amplificado.

Isso incentiva alternância ativa entre armas — aplicar a marca e detonar é mais eficiente do que usar apenas uma arma.

### 8.4 Exemplos de Fusões Elite

| Nome da Fusão | Infusão A (Marcador) | Infusão B (Detonador) | Efeito da Fusão |
| --- | --- | --- | --- |
| Plasma | Infusão de Fogo — ataques aplicam Marca de Plasma nos inimigos | Infusão de Raio — ao atingir inimigo marcado, detona o Plasma em área | Explosão de dano em área ao redor do alvo; inimigos próximos também levam dano |
| Veneno Ácido | Infusão de Veneno — ataques corroem a armadura do inimigo | Infusão de Fogo — fogo em alvo corroído causa sangramento adicional | Sangramento + corrosão se acumulam; inimigo perde resistências progressivamente |
| Gelo-Trovão | Infusão de Gelo — ataques aplicam Marca de Gelo (lentidão leve) | Infusão de Raio — raio em alvo com Marca de Gelo causa Paralisação | Combo congela + paralisa por 2–3s; janela de dano crítico garantido |
| Sombra-Vento | Infusão de Sombra — ataques aplicam Marca de Vulnerabilidade oculta | Infusão de Vento — vento em alvo vulnerável causa knock e dano triplo | Inimigo não percebe a marca — ideal para Rogue; detonação causa efeito de lançamento |

| VARIEDADE | Como as Infusões são independentes das armas, cada run produz combos diferentes. Uma run pode ter Plasma com Espada+Raio; outra, Plasma com Machado+Cantrip Divino. O sistema de Infusão É a build da run. |
| --- | --- |

## 9. Eventos Aleatórios de Dungeon

Para criar runs memoráveis e histórias que o jogador conta para amigos, cada run tem 1–2 eventos especiais aleatórios nos minutos 7–12 e 17–22.

| Evento | Gatilho | Mecânica | Recompensa / Risco |
| --- | --- | --- | --- |
| NPC Mercador | Aleatório | Loja temporária (60s); desconto baseado em CHA | Itens raros — mas custam Ouro da run |
| Contrato de Caçador | Aleatório | Matar X inimigos específicos em Y segundos | Arma Elite imediata se completar |
| Portal de Desafio | Baú dourado no mapa | Sala com 3 ondas em 90s — sem saída até acabar | Relíquia lendária + Infusão completa |
| Invasão de Elite | Aleatório (raro) | Mini-boss sem aviso entra na arena atual | Carga de Ultimate + drop raro se derrotado |
| Fragmento de Lore | Exploração de mapa | Texto curto de lore + escolha moral | Buff permanente na Taverna OU buff imediato na run |
| Maldição da Dungeon | Certos altares | Debuff por X minutos, mas dobra drops no período | Alto risco — curto prazo vs longo prazo |

| EMERGÊNCIA | Eventos aleatórios são o que transforma 'mais uma run' em 'a run em que apareceu o mercador louco no minuto 18 e eu troquei minha espada por uma relíquia que mudou tudo'. |
| --- | --- |

## 10. Meta-Loop — A Taverna

A Taverna é um ambiente 3D isométrico navegável entre runs. Além de crafting e upgrades, ancora a narrativa: NPCs comentam aventuras e objetos, materiais e iluminação evoluem com o progresso. Na primeira fatia, um cômodo contém Forja, Altar e saída; interagir com uma estação abre sua interface plana. A mudança visual após compra deve ser percebida no ambiente, não apenas no contador.

### 10.1 Estruturas da Taverna

| Local | Função | Recurso Principal |
| --- | --- | --- |
| Forja do Ferreiro | Crafting de armas e upgrades de equipamento permanente | Sucata + Ouro |
| Altar de Progressão | Upgrades permanentes de atributos base e habilidades passivas | XP + Relíquias |
| Quarto do Herói | Seleção e personalização de heróis; desbloqueio de novos | Ouro + Fragmentos |
| Biblioteca de Lore | Coleção de fragmentos narrativos encontrados nas runs | Fragmentos de Lore |
| Mercado de Caravana | NPC rotativo com itens especiais; muda a cada 3 runs | Ouro + CHA do herói |
| Quadro de Missões | Missões de caça, exploração e crafting com recompensas únicas | Varia por missão |

### 10.2 Missões da Taverna

O Quadro de Missões oferece objetivos opcionais que enriquecem as runs e recompensam estilos de jogo diversos. Missões expiram após 3 runs se não completadas.

| Tipo | Exemplos | Recompensa |
| --- | --- | --- |
| Caça | Matar 50 Goblins; derrotar 3 Elites sem ser atingido; abater inimigos com Infusão de Fogo | Sucata rara, Plasma, Ouro |
| Exploração | Chegar ao minuto 20 sem usar Fonte de Vitalidade; ativar 3 Altares na mesma run; entrar num Portal de Desafio | Fragmentos de Lore, Relíquias |
| Crafting | Alcançar Fusão Elite em uma run; craftar X armas na Forja; atingir atributo 20 em uma run | XP bônus, desbloqueio de herói, upgrade permanente |

### 10.3 Recursos do Meta-Loop

| Recurso | Fonte | Uso |
| --- | --- | --- |
| Ouro | Drops de inimigos, baús, extração com sucesso | Compras na Taverna e Mercado |
| Sucata | Derrota parcial, reciclagem de itens | Crafting e reparo na Forja |
| XP | Abates, bosses, extração | Upgrades permanentes no Altar |
| Relíquias | Bosses finais, eventos raros | Desbloqueios únicos no Altar |
| Fragmentos | Exploração de lore na dungeon | Desbloqueio de heróis e lore |
| Plasma | Bosses de mid-game, Portais de Desafio | Infusões Básicas e Avançadas |

| NARRATIVA | A Taverna evolui visualmente conforme o progresso: começa abandonada, com o tempo ganha decoração, novos NPCs chegam, e a música muda. O jogador deve sentir que construiu algo real entre as runs — e as missões garantem que sempre há um objetivo além de 'sobreviver mais 30 minutos'. |
| --- | --- |

## 11. Curva de Experiência do Jogador

| Etapa | Horas de Jogo | O Jogador Aprende | Gancho de Retenção |
| --- | --- | --- | --- |
| Tutorial Orgânico | 0–1h | Dash, 3 armas, loop básico da Taverna | Primeira build que 'clica' — momento eureka |
| Descoberta | 1–5h | Infusões, eventos aleatórios, segundo herói | Primeiro Boss 5 derrotado + relíquia lendária |
| Domínio | 5–15h | Sinergias Elite, builds por herói, lore da Taverna | Run perfeita — todos os bosses, extração 100% |
| Otimização | 15h+ | Meta-builds, combinações de heróis (futuro: co-op) | Desafios de dungeon e conquistas de colecionável |

## 12. Próximos Passos e Questões em Aberto

### 12.1 Prioridades de Prototipação (Ordem Recomendada)

1. Arena 3D de referência: escala, câmera ortográfica, movimento relativo, mira no chão e oclusão.

2. Azlan com rig, arma em socket, dash e um ataque com colisão 3D coerente.

3. Três armas, Maestria de Troca, navegação da horda e ofertas elegíveis de level up.

4. Run curta com boss, Fogo/Raio/Plasma e taverna 3D com persistência.

5. Arte e áudio da fatia, benchmark 3D, pacote limpo e playtests; depois ampliar para a demo.

### 12.2 Questões de Design em Aberto

Duração e recarga do dash em segundos; os 8–12 frames sugeridos anteriormente são apenas referência a 60 Hz. Validar responsividade e i-frames na nova física.

Sistema de cooldown do Dash: fixo vs baseado em DEX escalável

Frequência de aparição do NPC Errante e preço do Cristal de Fuga — deve ser acessível mas não garantido

Quantas Infusões diferentes existirão no pool de level up? (sugestão: 10–15 para variedade sem diluição)

Balanceamento de dificuldade em solo vs possível modo co-op futuro

Monetização: cosmética apenas? DLC de heróis? Sem P2W

Acessibilidade: modos de dificuldade, remapeamento de controles, suporte a daltonismo

## 13. Escopo do protótipo e da demo (HD-2D)

> **Decisão oficial do autor (03/12/2026):** a **Demo de 15 minutos** seguirá oficialmente em **HD-2D top-down** (reaproveitando `CharacterRig2D`, iluminação normal-mapped, shaders e PixelFX descritos em `docs/PROTOTIPO_2D.md`), mantendo o **arsenal inicial de 3 armas físicas** (Espada Longa, Machado Pesado, Lança) por enquanto. A direção 3D isométrica (seção 14) fica preservada como referência para uma eventual migração pós-demo.

Primeiro entregar o protótipo HD-2D de 5–8 minutos polido (Fase 1); depois expandir para a demo de 15 minutos descrita nesta seção (Fase 2). A visão de 30 minutos e cinco bosses pertence ao jogo completo.

| META | Validar a fatia curta HD-2D, polir combate/UX e preparar a demo de 15 minutos. Publicação e wishlist dependem dos marcos de qualidade e de autorização do autor. |
| --- | --- |

### 13.0 Protótipo de 5–8 minutos

Azlan; três armas físicas; arena HD-2D; perseguidor, corredor, ranged e elite; Zumbi Elite aos 5:30; Fogo/Raio até III e Plasma; taverna com Forja, Altar e Boneco de Treino; kit inicial, pausa com ficha de build, controles remapeáveis + gamepad, resultado e save. Vitória entrega os recursos; derrota preserva 40% da sucata e 50% do XP persistente, sem ouro da run. Fonte e baú exigem interação. Sem salto, pisos sobrepostos ou outros heróis.

> **Estado validado em 2D (03/12/2026):** este recorte de 5–8 minutos encontra-se validado no protótipo **2D top-down** (`docs/PROTOTIPO_2D.md`), incluindo mira travada no cursor com recuo `-35%`, combos completos para Espada (3 hits), Machado (3 hits), Lança (5 hits) e Forma Bestial (4 hits), `CharacterRig2D`, VFX PixelFX com sweet spot, HUD tático com retrato dinâmico e minimapa `ARENA TÁTICA`, Taverna decorada (Forja em pedra, Altar azul, tapete e balcão) e landmarks na arena (Praça Central com 4 braseiros, Santuário da Fonte e Alcova do Baú).

### 13.1 O Que Entra na Demo

| Sistema | Escopo da Demo | Observação |
| --- | --- | --- |
| Heróis | Apenas Azlan | Herói de entrada ideal — ensina o core loop naturalmente |
| Dungeon | 1 dungeon com ~15 minutos de gameplay | Pacing ajustado: 3 bosses em vez de 5 |
| Bosses | 3 bosses com padrões distintos | Boss 1 (min 5), Boss 2 (min 10), Boss Final (min 15) |
| Arsenal | 3 armas físicas do Azlan (Espada Longa, Machado Pesado, Lança) neste ciclo; expansão para 4–6 após validação | Sem magias na demo — são exclusivas de outros heróis |
| Infusões | 4 a 6 infusões no pool, 2 Fusões Elite funcionando | Suficiente para mostrar a profundidade do sistema |
| Level Up | Sistema completo de atributo/arma/proficiência | Core do gameplay — precisa estar 100% funcional |
| Evolução de Kit | Sistema de upgrade de habilidade via boss funcionando | Upgrade inicial + 2 upgrades de boss (limite nível 3) |
| Taverna | Forja + Altar de Progressão + Boneco de Treino + expansões (Cozinha/Contratos) | Mostra o meta-loop completo da demo |
| Extração | Vitória total + Derrota + eventos de risco (Cristal de Fuga se validado) | Loop completo de decisão risco vs. recompensa |
| Eventos | 1 a 2 eventos aleatórios (NPC Errante + Emboscada/Invasão Elite) | Suficiente para criar histórias memoráveis |
| Visual | Arte HD-2D estilizada com `CharacterRig2D`, spritesheets 2.5D, normal maps, shaders e PixelFX. | O que aparece nos screenshots da página da Steam |
| Som | Efeitos sonoros essenciais + trilha base + tema de boss | Sem som o jogo não parece completo nem em demo |

### 13.2 O Que Fica Fora da Demo

| Sistema | Motivo |
| --- | --- |
| Heróis 2–5 (Mago, Rogue, Paladino, Clérigo) | Cada herói precisa de polish dedicado — entram no jogo completo |
| Magias (arsenal de casters) | Dependem dos heróis casters que estão fora da demo |
| Dungeon completa (30 min / 5 bosses) | Demo usa versão comprimida de 15 min para manter o ritmo |
| Cristal de Fuga / Extração Segura | Simplifica a demo — o peso da morte já comunica a tensão |
| Sistema de Missões da Taverna | Meta-loop completo entra após a demo |
| Taverna completa (Biblioteca, Mercado etc.) | Forja + Altar são suficientes para mostrar a progressão |
| Todos os eventos aleatórios (6 tipos) | 2 eventos bastam para a demo — restante entra no jogo completo |
| Pool completo de infusões (10–15) | 4–6 infusões são suficientes para validar o sistema |
| Lore e Biblioteca de Fragmentos | Narrativa aprofundada entra no jogo completo |

### 13.3 Roadmap por fases após a migração 3D

| Fase | Período | Entregas | Critério de Conclusão |
| --- | --- | --- | --- |
| Fundação | M0–M1 | Preservação de dados; arena 3D, câmera, movimento, mira, dash, uma arma e um inimigo. | Dois minutos jogáveis; mira e colisão coerentes. |
| Combate | M2 | Rig, animações, três armas, habilidades e navegação. | Ataques legíveis; volumes coerentes; inimigos contornam obstáculos. |
| Run | M3 | Progressão, Fogo/Raio/Plasma, baú/fonte e um boss. | Vitória e derrota fecham a run curta; fusão funciona. |
| Apresentação | M4–M5 | Taverna 3D, arte e áudio, perfil, exportação e playtests. | Protótipo de 5–8 minutos polido e executável, com save validado. |
| Demo | Após o protótipo | Expandir para 15 minutos, três bosses, duas fusões e eventos. | Percurso completo com arte 3D e novos playtests. |
| Distribuição | Após validação | Preparar página, trailer e pacote; publicar mediante autorização. | Demo testada e materiais coerentes com a build. |

### 13.4 Stack de Desenvolvimento

| Ferramenta | Uso | Quando Usar |
| --- | --- | --- |
| Godot 4.6.1 · pipeline 3D | Engine principal | Do dia 1 — tudo é construído aqui |
| GDScript | Linguagem principal | Protótipo completo e demo. Rápido de iterar com IA. |
| C# / GDExtension | Otimização de performance | Só se FPS cair durante picos de densidade (fase 3 em diante) |
| Blender | Modelagem 3D, UVs, rigging e animação; exportação GLB | Desde a arena de referência, antes de ampliar a produção de assets |
| Audacity | Edição de efeitos sonoros | Desde a primeira amostra de combate |
| Git + GitHub | Versionamento — obrigatório desde o dia 1 | Commit diário — nunca pule isso |
| Cursor / Windsurf / Antigravity | IA para geração e revisão de código | Do dia 1 — principal acelerador de desenvolvimento |
| itch.io | Testes com jogadores reais | Após o candidato 3D passar nos critérios técnicos e com autorização de distribuição |

| REGRA DE ESCOPO | Cada vez que surgir uma ideia nova durante o desenvolvimento, ela vai para uma lista 'Jogo Completo' — não entra na demo. O GDD já tem o jogo completo documentado. A demo é uma fatia deliberadamente menor. |
| --- | --- |

## 14 Direção 3D isométrica e contratos de produção

Esta seção é normativa para todos os heróis, armas, inimigos, mapas, objetos e sistemas futuros. Os documentos DESIGN.md, LIONS_HARP_AI_GUIDE.md, PLANO_PROTOTIPO.md e MIGRACAO_3D.md detalham a mesma direção. A mudança de representação não cancela os kits, atributos, infusões ou loop de taverna deste GDD.

### 14.1 Projeção câmera e escala

Camera3D ortográfica fixa, com azimute de referência 45° e elevação 35,264° acima do chão. Seguir o herói com suavização limitada, sem rotação livre. Medir esses ângulos geometricamente e verificar orientação no motor. Um metro equivale a uma unidade; XZ é o chão e Y a altura. Enquadramento ajustado pelo tamanho ortográfico. O valor final depende da amostra visual; a decisão isométrica já está definida.

### 14.2 Movimento mira e leitura espacial

WASD relativo à câmera e diagonais normalizadas. Mouse gera um raio até o chão navegável; o herói orienta o ataque no plano horizontal. Sem chão válido, conservar última direção. Impedir que props elevados capturem a mira. Sem salto, combate aéreo ou andares sobrepostos no primeiro protótipo. Recortar ou atenuar obstáculos visuais entre câmera e herói, mantendo a colisão de gameplay.

### 14.3 Física navegação e ataques

CharacterBody3D, Area3D e CollisionShape3D substituem os componentes de mundo bidimensionais. Navegação sobre navmesh com atualizações escalonadas e spawn em posições válidas. Melee usa volumes/varreduras coerentes com arco e ponta da arma; projéteis rápidos precisam de varredura. Deduplicar dano por alvo/execução e testar bloqueio por paredes. Dash mantém colisão com chão e arquitetura; i-frames são regra de dano explícita. Telegraph no piso corresponde à área real, inclusive durante a antecipação do boss.

### 14.4 Arte modelos e animações

Fantasia medieval sombria em 3D estilizado. Azlan preserva aparência leonina, juba, couro, metal e acento vermelho. Personagens e armas são malhas tridimensionais; sprites antigos servem como conceito. Rig/Skeleton3D, clips e AnimationTree articulam o corpo; arma intercambiável em socket por BoneAttachment3D. Mesma biblioteca só é compartilhada quando rigs forem compatíveis. Forma normal e ultimate usam materiais, pose e VFX, sem substituir o personagem por uma imagem.

### 14.5 Dungeon taverna e iluminação

Dungeon de pedra fria com luz âmbar e taverna de madeira/cobre com luz quente, ambas em 3D. Produzir módulos com escala, pivôs e colisão coerentes. A primeira taverna é um cômodo navegável com duas estações e saída. Upgrades alteram objeto, material ou luz visível. Usar iluminação estática/baked onde adequado, controlar luzes dinâmicas e sombras. Piso e decoração têm contraste subordinado a silhuetas e antecipações.

### 14.6 Interface efeitos e som

HUD e menus usam Control/CanvasLayer sobre a cena: texto e ícones continuam planos e legíveis. Projetar marcadores de entidades para tela e ocultá-los atrás da câmera. Fogo, Raio e Plasma têm forma/movimento distintos além da cor. Efeitos no mundo usam partículas, meshes e trails 3D; preservar leitura do chão. Música/UI permanecem não espaciais; fontes relevantes de combate/ambiente usam áudio 3D com atenuação calibrada. Tremor e flashes são configuráveis; evitar depth of field e motion blur em combate.

### 14.7 Pipeline e proveniência

Blender é ferramenta-base para modelagem, UV, rig e animação; GLB é formato de entrega ao Godot. Conferir metros, eixos, origem, normais, UVs, materiais, skin weights, sockets e nomes de clips. Manter fontes de arte separadas dos exports de runtime. Assets externos exigem autor, licença, origem e registro de alterações. UI pode usar ilustrações; billboards são aceitáveis para VFX e indicadores, não como substituição de personagens ou cenário 3D.

### 14.8 Migração testes e orçamento

Reaproveitar regras de atributos, três slots, progressão, economia, save e fluxo da versão 0.1. Migrar vetores espaciais, emissores/consumidores de eventos, queries e Resources juntos. Converter tempos autorais para segundos e recalibrar distâncias em metros; não converter pixels por regra arbitrária. Backup e versionamento protegem saves. Testar câmera, mira, colisão, oclusão, animação, navegação, pausa, marca/detonação e dez ciclos. Medir CPU/GPU, memória, draw calls, rigs, luzes/sombras e transparência na build 3D. Meta 60 FPS em hardware a definir; métricas 2D não comprovam essa meta.

### 14.9 Marcos e revisão da estimativa

Ordem: contratos e preservação; arena 3D de referência; animação e combate; run e progressão; taverna e apresentação; perfil, exportação e playtests. Primeiro aprovar uma amostra com Azlan, uma arma, inimigo, parede, chão e luz. Só depois ampliar conteúdo. A estimativa anterior de dias-pessoa e o calendário de 12 meses precisam ser refeitos a partir desse custo real. Cinco sessões externas devem avaliar entendimento, legibilidade espacial e sensação de combate antes do beta público.

### 14.10 Referências técnicas

Godot 4.6: Camera3D (https://docs.godotengine.org/en/4.6/classes/class_camera3d.html); ray casting (https://docs.godotengine.org/en/4.6/tutorials/physics/ray-casting.html); BoneAttachment3D (https://docs.godotengine.org/en/4.6/classes/class_boneattachment3d.html); importação 3D (https://docs.godotengine.org/en/4.6/tutorials/assets_pipeline/importing_3d_scenes/index.html). Consultadas em 16/09/2026. Os parâmetros de arte e gameplay acima são decisões deste projeto, não recomendações atribuídas à documentação do motor.
