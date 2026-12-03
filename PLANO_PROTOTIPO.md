# Lion’s Harp — plano do protótipo 3D isométrico

Revisão 3.0 · 16/09/2026 · Base: GDD v3.0. Substitui o plano 2D de 15/09, arquivado em docs/archive/2d. Objetivo mantido: protótipo polido de 5–8 minutos, seguido da demo de 15 minutos.

## 1. Estado real e resultado pretendido

Existe uma build 0.1 em 2D na branch codex/prototype. Ela valida parte das regras e do fluxo, mas não valida câmera, física, animação, arte ou performance 3D. A raiz contém uma base de código anterior; iniciar a migração técnica a partir dos sistemas completos da worktree prototype, não reimplementar save e progressão a partir da base antiga.

A nova entrega deve abrir sem editor e percorrer menu ambientado em 3D → taverna 3D navegável → escolha de kit → dungeon 3D → resultado → taverna. Mundo ortográfico isométrico, UI plana legível, salvamento e reinício completos. A revisão documental inicial não executou marcos técnicos. Continuação em 16/09: M0/M1 implementados como arena de referência na branch codex/isometric-3d-m1, com 22 verificações 3D e 33 de duração/limpeza. M2–M5 permanecem abertos. Ver docs/implementation/M1-3D.md na worktree prototype.

## 2. Recorte

Azlan; Espada Longa/Machado Pesado/Lança em três slots; uma arena com rotas e obstáculos, baú de arma e Fonte de Vitalidade; perseguidor, atacante à distância, elite; um Zumbi Elite com três padrões; atributos/proficiências, Fogo/Raio/Plasma; Forja/Altar com melhorias persistentes; áudio, controles remapeáveis, pausa, opções visuais e pacote Windows.

Antes da run: escolher melhoria inicial de Dash/Passiva/Ativa. Primeiro minuto ensina movimento, mira e dash; depois entram armas e infusões. Aproximadamente 10–12 oportunidades de progressão, com seis escolhas de infusão possíveis para Plasma. Chefe aos 5:30 de combate; vitória ao derrotá-lo, inclusive após 8 min. Pausas não contam no relógio. Esta é meta de pacing a validar, não duração humana medida.

Fora do recorte: outros heróis, co-op, mobile, extração segura, rotação livre, salto, andares sobrepostos e gestão completa. HUD/ícones continuam UI convencional; isso não contradiz a direção 3D do mundo.

## 3. Sequência de implementação

| Marco | Entrega verificável | Critério para avançar |
|---|---|---|
| M0 — Contratos e preservação | Branch de migração baseada no protótipo completo; backup de saves; mapa de Resources, sinais e testes; import limpo | Dados/regras reutilizáveis separados da dependência de física/render 2D |
| M1 — Arena 3D de referência | CharacterBody3D, Camera3D ortográfica, input relativo, mira no chão, colisões, uma arma, um inimigo e uma parede | Dois minutos jogáveis; mira corresponde ao cursor; dash não atravessa arquitetura; nenhuma oclusão bloqueante |
| M2 — Animação e combate | Rig do Azlan, socket e três armas, volumes de ataque, hit windows, passiva, ativa/ultimate e navegação | Arma vista corresponde à área atingida; sem hit tardio após cancelamento; inimigos contornam obstáculos |
| M3 — Run e progressão | Diretor 3D, spawn válido, baú/fonte, XP/escolhas, infusões/Plasma e boss | Run fecha vitória/derrota; build alcança fusão; indicadores do boss legíveis |
| M4 — Taverna e apresentação | Cômodo 3D, estações, progresso visual, menus, modelos/materiais finais da fatia, luz/VFX/som | Compra persiste e muda ambiente; sem placeholders no percurso distribuído; UI consistente |
| M5 — Candidato a playtest | Perfil CPU/GPU, import/export limpo, dez ciclos, correções e sessões humanas | Critérios abaixo cumpridos, limites documentados e pacote versionado |

Cada marco começa com regressões aplicáveis, implementa o menor percurso e termina com revisão dos diffs, testes e captura real. M4 começa com a amostra visual de M1 e acompanha os demais marcos. Não produzir dezenas de modelos antes de aprovar escala, rig, câmera e pipeline.

## 4. Arquivos e responsabilidades

- scenes/heroes e scripts/heroes: controlador 3D, rig, input, dash, dano, habilidades.
- scenes/dungeon e scripts/dungeon: piso/obstáculos, navegação, câmera, spawns e interações.
- scripts/systems/combo_system.gd e resources/weapons: execução temporal, contratos 3D, alcance e geometria; preservar identidade dos combos.
- scripts/enemies e scenes/enemies: perseguição/navegação, ataques e telegraphs; boss com encerramento único.
- scripts/autoloads/event_bus.gd: migrar eventos espaciais Vector2 → Vector3 juntamente com todos os consumidores.
- scripts/autoloads/run_data.gd, save_manager.gd e level_up_system.gd: preservar regras, corrigir dependências de assets e testar serialização.
- scenes/tavern, scripts/tavern, scripts/ui: estações 3D abrem interface, resultado/persistência, rótulos projetados e bloqueio de input sob modal.
- assets/models, materials, textures, animations e art_source: produção/licenças de modelos, rigs, clips, materiais e versões exportadas.

Manter APIs não espaciais. Fazer migração de Resource com valores padrão explícitos; ícones Texture2D continuam válidos. Não misturar efeitos de mundo Vector2/Vector3 no mesmo evento sem um adaptador transitório nomeado e prazo de remoção.

## 5. Critérios de aceitação 3D

- Câmera ortográfica, ângulo fixo e deslocamento coerente com a tela; sem vantagem de velocidade diagonal.
- Mira acerta chão válido; nenhum salto de direção ao passar sobre parede/prop; alcance medido em metros.
- Colisão estável junto de paredes/cantos; dash mantém chão e obstáculos; volumes rápidos não atravessam alvos entre frames.
- Rig sem pés deslizando excessivamente, mãos soltas, escala errada ou arma penetrando o corpo durante combos; sombras ancoram personagens.
- Obstáculos próximos da câmera não escondem herói e telegraphs; partículas não tornam o chão de perigo ilegível.
- Vida, cura, morte, cancelamentos, Plasma, ofertas, pausa e save passam em testes adaptados; dez ciclos sem conexões/nós órfãos ou prêmio duplicado.
- Taverna em 3D com Forja/Altar acessíveis; compra muda ambiente e permanece após reiniciar.
- Capturas e teste real em 1280×720 e 1920×1080, UI sem cortes; controles exibidos refletem remapeamento.
- Perfil inclui CPU, GPU quando disponível, draw calls, memória, luzes/sombras e pior densidade. Meta 60 FPS em computador ainda a definir; limitar população/VFX sem prometer capacidade não medida.
- Executável Windows abre em pasta limpa sem Godot instalado. Pacote inclui controles, créditos, licenças e limitações.
- Cinco pessoas externas testam sem orientação contínua; meta de quatro entenderem mover/dash/troca em dois minutos. Registrar legibilidade espacial, compreensão de Plasma e motivo de derrota.

## 6. Estimativa e riscos

A estimativa de 45–90 dias-pessoa do plano 2D deixou de ser aplicável. O roadmap de 12 meses é referência histórica, não compromisso revalidado para 3D. Reestimar após M1 com tempo real de produzir/importar um personagem, uma arma e um módulo de cenário, além do custo de migrar um ataque.

Principais riscos: produção e compatibilidade de rigs, clareza de volumes em projeção ortográfica, oclusão, custo de sombras/partículas e navegação da horda. Reduzir variedade de assets antes de sacrificar feedback e estabilidade. Escolher hardware mínimo e orçamento de arte após o benchmark representativo.

## 7. Demo de 15 minutos

Após aceitar a fatia 3D: acrescentar bosses 2/3, upgrades após os dois primeiros, ampliar infusões para 4–6 e duas fusões, decidir armas adicionais e inserir Mercador/Invasão Elite. Todos os novos heróis, cenários e objetos já seguem o pipeline 3D. Não alongar a run apenas multiplicando HP ou tempo de espera.
