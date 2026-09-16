# Lion's Harp — plano do protótipo polido

Data: 15/09/2026. Base: GDD v2.3 (19 páginas), DOCX correspondente, README, guia de IA, scripts, Resources, cenas e amostra visual dos assets.

## 1. Objetivo e decisões

**Decisão confirmada pelo autor:** primeiro um protótipo polido de 5–8 minutos; depois a demo de 15 minutos.

Entregar uma fatia jogável com apresentação próxima da qualidade pretendida para o jogo: abrir o executável, entender os controles, combater com Azlan, construir uma sinergia, enfrentar um boss, retornar à taverna, comprar uma melhoria e iniciar outra partida. Tecnicamente, esta entrega é uma vertical slice / alpha para testes; a demo completa poderá avançar para beta após estabilização do conteúdo.

O diferencial a provar é **alternar armas para preparar e detonar efeitos, retornando a uma taverna que transforma a aventura em progresso**.

Hipóteses de planejamento, ainda ajustáveis: Windows x64 primeiro, teclado e mouse, interface em português, offline e single-player. Disponibilidade semanal, equipe, orçamento, hardware mínimo e necessidade de controle ainda precisam ser informados. Nenhum prazo de calendário está comprometido.

## 2. Diagnóstico do repositório

### Base que vale preservar

- Godot configurado para 4.6, GDScript, viewport de 1280×720, renderização Forward Plus com D3D12 no Windows.
- EventBus, GameManager e RunData existentes: estender suas responsabilidades atuais, sem recriar singletons equivalentes.
- Azlan com movimento, dash, invulnerabilidade durante dash e troca visual da forma normal/enfurecida.
- WeaponData e ComboMove, com dados de Espada Longa, Machado Pesado e Lança.
- ComboSystem com sequência e temporização inicial; corpo e arma já têm AnimationPlayers separados.
- Zumbi com perseguição, recepção de dano, morte e feedback visual; arena com câmera e vinheta de dano.
- Identidade inicial de Azlan, variantes de zumbis e pacote de texturas. A licença local do pacote Kenney declara CC0; registrar também a origem dos demais assets utilizados na distribuição.

### Problemas e lacunas observados por inspeção estática

| Evidência | Consequência | Ação planejada |
|---|---|---|
| `hero_azlan.tscn` referencia `scripts/ui/attack_range_debug.gd`, ausente | Recurso faltando ao carregar a cena | Resolver a referência e validar importação limpa |
| `test_scene.tscn` usa diretamente `.godot/imported/*.ctex` | Dependência de cache desta máquina | Referenciar os arquivos-fonte de textura e testar checkout limpo |
| RunData e input do herói trabalham com 8 slots de teste | Diverge do arsenal central de 3 slots | Limitar a experiência jogável a 3; revisar slots vazios e troca |
| AnimationPlayers vazios e armas sem textura nos `.tres` | Combos existem nos dados, mas faltam sua apresentação e sincronização visual | Produzir e integrar corpo, armas, animações e volumes de ataque |
| Todos os zumbis escutam `combo_hit` e testam distância de 80 unidades | Golpes sem geometria própria; potencial dano atrás do herói; custo cresce com a população | Resolver dano a partir dos alvos atingidos por cada golpe |
| Cada inimigo consome `guaranteed_crit` global | Em ataque em área, o primeiro listener elegível consome a passiva | Consumir flags uma vez por ataque e compartilhar o resultado entre os alvos |
| Troca de arma reseta o combo, mas não cancela os `await` pendentes | Ataque anterior pode emitir dano após a troca, usando a arma atual | Identidade por execução, cancelamento e captura dos dados da arma no início |
| Impulso soma em velocity, mas movimento normal a substitui; direção usa rotação do herói | Estocada não tem avanço direcional robusto | Integrar impulso e direção ao estado de ataque |
| `take_damage()` do herói apenas emite sinal | Não há ciclo funcional de HP, derrota e reinício | Implementar vida, cura, morte e transição de estados |
| Ultimate alterna textura via Shift direto | Não implementa carga, duração, imortalidade e cura do GDD | Implementar o kit e usar Input Map |
| `Ponteiro de Ferro` ausente | Kit de Azlan incompleto | Implementar estocada e Vulnerabilidade |
| Cada abate gera 2 inimigos, sem limite | População aumenta em 1 por abate; ritmo e carga sem controle | Diretor de encontros por tempo e orçamento de população |
| GameManager não é integrado ao início/fim da arena; XP possui dados sem progressão completa | Partida não fecha um ciclo | Integrar estados, progressão, interface e retorno à taverna |
| Sem cenas de bosses, taverna, menus, áudio ou configuração de exportação versionada | Não há produto distribuível completo | Incluir essas entregas no escopo e validar fora do editor |

Não executei o jogo: não localizei Godot no PATH nem um executável na busca inicial em Downloads. A análise identifica problemas de estrutura e lógica; responsividade, FPS e erros reais de execução ainda exigem validação no motor. Há uma alteração local prévia em `project.godot`; ela foi preservada.

## 3. Regras a consolidar antes de implementar os sistemas dependentes

O GDD v2.3 orienta o design; a seção 13 delimita a demo; este plano propõe um subconjunto para a primeira entrega. Conflitos não devem virar comportamento implícito no código.

| Questão | Proposta para decisão |
|---|---|
| Level up: tabela da seção 6.1 contém 155%/180%, soma 300% nas duas primeiras linhas e 100% na terceira; infusões não têm chance definida | Especificar geração de cada uma das 3 ofertas, elegibilidade, repetição e fallback. Tratar os números como intenção de distribuição, sem normalizar silenciosamente |
| Infusões descritas como pertencentes ao jogador, mas seção 8 exige aplicação fixa em armas | Proposta: aquisição na run e aplicação em uma arma escolhida, uma infusão por arma, níveis 1–3. Definir explicitamente o que ocorre ao substituir a arma |
| GDD pede 4–6 armas no pool; guia limita a 3 | Protótipo usa as 3 existentes; expansão para 4–6 fica para a demo, após escolher quais armas |
| GDD delimita 2 Fusões Elite, mas roadmap cita 4 | Protótipo: Plasma; demo: 2 fusões, conforme seção 13.1 |
| Demo diz upgrade inicial + 2 upgrades de boss; guia sugere upgrade por boss | Na demo, upgrades durante a run após bosses 1 e 2; boss final encerra. No protótipo, um upgrade inicial e boss final; evolução intermediária fica para a expansão |
| Dash: GDD sugere 8–12 frames de invulnerabilidade; código usa 15 a 60 FPS; teclas também divergem | Separar duração de movimento, invulnerabilidade e recarga; medir em testes. Proposta de input: WASD, mouse para direção/ataque, Espaço dash, Q ativa, R ultimate, 1/2/3 e scroll para armas |
| Proficiência significa tanto permissão de equipamento quanto benefício oferecido no level up | Separar os dois conceitos no modelo de dados e nos textos de interface |
| XP aparece como experiência da run e moeda persistente | Manter saldos distintos; definir conversão no resultado e evitar gastar o XP temporário da run no Altar |
| Derrota recupera 30–50% de sucata e XP parcial, sem valores fechados | Proposta inicial: 40% da sucata, fração de XP persistente configurável, ouro da run perdido; vitória entrega todos os recursos previstos. Validar economia antes de congelar |

Também definir: velocidades e escalonamento dos atributos usados, duração das marcas, limites de efeitos em cadeia, relação entre imunidade do dash e ultimate, e proteção contra carregar ultimate apenas alternando armas sem combater.

## 4. Escopo fechado proposto para a primeira entrega

| Área | Entrega |
|---|---|
| Herói | Azlan: movimento, dash, Maestria de Troca, Ponteiro de Ferro e Desafiando a Morte |
| Arsenal | Espada Longa, Machado Pesado e Lança; 3 slots; golpes com alcance, arco e ritmo distintos |
| Run | Uma área construída manualmente, com rotas curtas, obstáculos legíveis, baú de arma e Fonte de Vitalidade |
| Inimigos | 3 comportamentos: perseguidor, atacante à distância e elite resistente; reaproveitar variantes visuais quando adequado |
| Boss | 1 boss, identidade/nome a definir, com antecipação visual dos ataques, recuperação e mudança de padrão |
| Builds | XP, level up com 3 escolhas, atributos, pequeno conjunto de proficiências; números e ofertas definidos antes da implementação |
| Infusões | Fogo e Raio, níveis 1–3, uma Fusão Elite: Plasma |
| Taverna | Um ambiente pequeno, Forja e Altar com 1 melhoria persistente funcional cada; pelo menos uma mudança visual após compra |
| Fluxo | Menu → taverna → run → resultado → taverna; derrota, vitória e nova tentativa |
| Apresentação | HUD, telas de escolha, transições, arte coerente, animações, SFX essenciais e música de dungeon/taverna |
| Configurações | Volume geral/música/efeitos, janela/tela cheia, sensibilidade visual a tremor/flash, controles consultáveis e remapeáveis |
| Distribuição | Pacote Windows executável, versão identificada, créditos, instruções curtas e progresso salvo localmente |

Ficam para a demo: mais 2 bosses, 15 minutos, 4–6 infusões, segunda Fusão Elite, pool ampliado de armas, Mercador e Invasão Elite como eventos completos, maior variedade de upgrades da taverna. Heróis adicionais, multiplayer, mobile, extração segura e gestão completa continuam fora desta etapa.

### Ritmo da partida curta

- Antes de começar: taverna breve e escolha inicial de melhoria do kit.
- 0:00–1:00: movimento, ataque e dash ensinados por situações simples e instruções curtas.
- 1:00–2:30: segunda arma, Maestria de Troca e primeiras escolhas de build.
- 2:30–4:30: terceira arma no mapa, inimigo à distância, Fogo/Raio e progressão da sinergia.
- 4:30–5:30: possibilidade concreta de Plasma e espaço para experimentar marca/detonação.
- Aproximadamente 5:30: boss; combate e encerramento dentro da meta de 5–8 minutos.
- Depois: resultado mostra ganhos/perdas e permite converter progresso na taverna.

Para obter Plasma são necessárias pelo menos 6 escolhas de infusão, incluindo as aquisições iniciais. A curva de XP precisa comportar isso além de armas, atributos e proficiências. Planejar aproximadamente 10–12 oportunidades de progressão e proteção contra falta de ofertas elegíveis. A semente de teste deve demonstrar a fusão antes do boss; a frequência em partidas aleatórias será medida, sem transformar a fusão em obrigação para vencer. Pausas em menus não contam no relógio de combate.

## 5. Plano de execução por marcos

| Marco | Trabalho | Critério para avançar |
|---|---|---|
| M0 — Base reproduzível e regras | Corrigir referências, retirar dependência de cache, fixar versão do motor, exportar pacote mínimo; fechar as regras da seção 3 | Projeto importa em cópia limpa e o executável abre sem erro bloqueador |
| M1 — Combate convincente | Vida/morte, direção, 3 slots, geometria de ataques, cancelamento/buffer, passiva, dash, ativa e ultimate; uma arma com visual e áudio representativos | Arena de 2 minutos já é agradável; golpe visto coincide com golpe aplicado; troca/dash/morte não deixam ataques pendentes |
| M2 — Partida completa curta | Diretor de encontros, XP/escolhas, armas no mapa, upgrade inicial, boss, vitória/derrota/reinício | Uma run termina corretamente com build perceptível, sem depender do editor |
| M3 — Sinergia e progresso persistente | Fogo, Raio, Plasma, HUD das marcas, Forja/Altar, resultado e save | Jogador aplica marca, troca e detona; compra melhoria, fecha o jogo e mantém a compra ao reabrir |
| M4 — Arte, som e interface completos | Finalizar animações das 3 armas, Azlan e inimigos; cenário, taverna, VFX, música, menus, feedback e configurações | Nenhum placeholder visível no percurso distribuído; combate legível durante o pico de efeitos |
| M5 — Candidato a testes | Balanceamento, correções, perfil de desempenho, teste do pacote limpo e sessões externas | Cumpre os critérios de aceitação e tem lista explícita de limitações conhecidas |

Dependência principal: M0 → M1 → M2 → M3 → M5. M4 começa no M1 com uma cena representativa e acompanha a implementação: perspectiva, escala dos sprites e leitura da arma precisam ser aprovadas antes de produzir todas as animações.

### Esforço preliminar

Estimativa de planejamento, com alta incerteza e sem medição histórica de produtividade: M0 1–3 dias-pessoa; M1 8–15; M2 6–12; M3 6–12; M4 10–20; M5 5–10. Total: **36–72 dias-pessoa**, mais reserva de cerca de 25% para iteração: **45–90 dias-pessoa**. Um dia-pessoa representa aproximadamente 6 horas focadas; trabalho parcial, aprendizagem e produção de animações podem ampliar bastante o calendário.

Reestimar após M1 usando velocidade real e uma amostra de arte aprovada. O roadmap de 12 meses do GDD descreve a demo pública mais ampla, não uma previsão medida para este protótipo. Reduzir prazo cortando conteúdo antes de cortar clareza do combate, som, estabilidade ou conclusão da run.

## 6. Direção visual e sonora proposta

**Fantasia medieval sombria, com Azlan em destaque e a taverna como refúgio quente.** O sprite existente tem boa identidade de personagem, mas a câmera superior do jogo e a apresentação frontal da arte precisam de um teste de perspectiva. Apenas girar a arma não resolve por si só poses de costas e profundidade.

- Dungeon: pedra e madeira dessaturadas, sombras frias, iluminação localizada âmbar. Taverna: madeira, cobre e luz quente; ornamentação contida com leão/harpa.
- Azlan: silhueta claramente separada do piso; preservar os acentos de vermelho e metal; alinhar pivô dos pés nas duas formas, cujas larguras de imagem diferem.
- Piso com menos contraste que personagens; obstáculos com contorno e sombra; sombras de contato e ordenação por posição vertical.
- Definir grade, escala de pixel, filtragem e enquadramento numa cena modelo. O pacote de texturas existente precisa ser adaptado à perspectiva e densidade de detalhe dos personagens.
- Corpo e arma separados, com timing compartilhado. Lista mínima: idle, caminhada direcional, dash, dano, morte, ataques das 3 armas, ativa e ultimate.
- Espada comunica corte, machado comunica peso, lança comunica alcance. Animação de antecipação, impacto e recuperação deve concordar com a janela de dano.
- Fogo e Raio precisam de formas e movimento distintos além de cor. Marca de Plasma visível sobre o alvo e detonação curta, sem cobrir ataques inimigos.
- HUD enxuto: HP, XP, relógio, 3 armas/infusões, recargas e ultimate. Detalhes de atributos ficam nas telas de pausa e de escolha.
- Som desde M1: ataque, impacto, crítico, dash, dano, morte, troca, coleta, level up, marca, detonação e ultimate. Separar música e efeitos; limitar sobreposição de impactos para a horda não saturar o áudio.
- Antecipação de boss deve continuar legível sob qualquer efeito do jogador; tremor e flashes ajustáveis.

## 7. Arquitetura e implementação

Preservar a estrutura do guia e fazer alterações incrementais nos sistemas existentes. `test_scene` continua útil como bancada de combate; a experiência distribuída ganha cenas próprias de menu, dungeon, resultado e taverna.

- **GameManager:** transições, pausa e término da run; garantir limpeza e despausa ao reiniciar.
- **RunData:** apenas dados temporários, 3 armas, atributos e progressão; reset explícito no começo da aventura.
- **EventBus:** comunicação já estabelecida; eventos de dano precisam carregar contexto suficiente para não depender do equipamento que estiver ativo posteriormente.
- **ComboSystem:** captura arma/direção/flags no início, controla execução/cancelamento e sincroniza animação com contato. Ataque não deve sobreviver à morte ou à mudança de cena.
- **Resolução de dano:** centralizar cálculo por ataque; só processar alvos do volume atingido. Evitar cada inimigo escutar cada golpe da partida.
- **Resources:** dados configuráveis para inimigos, boss, infusões, proficiências, ofertas e encontros; evitar balanceamento espalhado pelos scripts.
- **SaveManager e AudioManager:** usar os nomes permitidos pelo guia quando forem necessários. Save versionado, gravação segura, fallback/backup e validação de saldo/compra.
- **Performance:** diretor com limite de inimigos, projéteis e efeitos; reutilização de efeitos frequentes; navegação recalculada em intervalos. Medir CPU/GPU antes de decidir trocar renderizador ou linguagem.

## 8. Critérios para chamar o protótipo de pronto

### Funcionalidade e robustez

- Abre em Windows sem Godot instalado, a partir do pacote distribuído e com assets importados de fontes limpas.
- Menu, taverna, combate, escolhas, boss, vitória, derrota e nova tentativa funcionam; 10 ciclos consecutivos sem bloqueio.
- HP, cura, morte e ultimate respeitam os mesmos eventos e não duplicam recompensas.
- Pausar durante ataque/dash/ultimate congela corretamente os sistemas; retomar, morrer e reiniciar não deixa timers ou sinais antigos produzirem efeitos.
- Cada golpe acerta somente sua geometria, aplica passiva consistentemente e não acerta o mesmo alvo repetidamente sem intenção.
- Level up nunca oferece item inelegível nem trava com atributo/infusão no máximo; XP excedente pode gerar múltiplos níveis corretamente.
- Plasma funciona com pares válidos das armas do protótipo e não gera recursão ilimitada de efeitos.
- Save conserva compras e recursos após fechar/reabrir; arquivo ausente ou inválido tem recuperação controlada.

### Experiência e acabamento

- Pelo menos 5 pessoas externas testam sem orientação contínua. Meta inicial: 4 de 5 entendem movimento, dash e troca em até 2 minutos.
- Os jogadores conseguem explicar o benefício de trocar armas; testar separadamente se compreendem marca/detonação e o progresso da taverna.
- Boss com ataques antecipados visualmente; derrota informa causa e recursos preservados.
- Menus e HUD legíveis em 720p e 1080p, sem cortes; instruções correspondem às teclas remapeadas.
- Cenário, personagens, armas, VFX e áudio coerentes; sem controles de debug ou referências visíveis a recursos ausentes.

### Desempenho e entrega

- Alvo inicial: 60 FPS no computador de referência ainda a definir, inclusive com a densidade máxima planejada e Plasma ativa. Registrar tempos de CPU/GPU e picos, além da média de FPS.
- Repetir runs para detectar crescimento de memória, inimigos órfãos e conexões duplicadas.
- Pacote identificado por versão, com changelog, créditos, controles e limitações conhecidas.
- Validar fórmulas e contratos de alto risco com testes pequenos: dano/flags, cancelamento, elegibilidade de ofertas, fusões, reset e save. Validar sensação de combate e arte por execução real e playtest.

## 9. Expansão para a demo de 15 minutos

Somente após a fatia curta passar nos critérios: adicionar bosses 2 e 3, ampliar diretor/pacing para marcos de 5/10/15 minutos, evoluir kit após bosses 1 e 2, ampliar pool para 4–6 infusões e 2 fusões, decidir armas adicionais e inserir Mercador/Invasão Elite. Rebalancear XP e economia para a duração maior; não apenas triplicar vida de inimigos ou alongar o relógio.

A próxima ação de implementação é M0, seguida de uma arena de combate M1. Escolhas de orçamento, equipe, plataforma e regras abertas podem ajustar este plano antes das respectivas entregas, sem exigir alterações no GDD original nesta análise.
