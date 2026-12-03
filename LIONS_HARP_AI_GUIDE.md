# Lion’s Harp — guia de implementação 3D isométrica

Versão 3.0 · 16/09/2026. Leia este documento antes de modificar código. Referências vigentes: GDD v3.0, DESIGN.md, PLANO_PROTOTIPO.md e MIGRACAO_3D.md. A base 0.1 é legado 2D. A arena M1 isolada já valida câmera/física/navegação 3D na worktree prototype, branch codex/isometric-3d-m1. As estruturas completas abaixo continuam sendo o alvo da migração; rig, três armas e run ainda não foram migrados.

## 1. Escopo e precedência

Godot 4.6.1, GDScript, Windows x64 primeiro. Mundo 3D estilizado com câmera isométrica ortográfica. Protótipo de 5–8 minutos antes da demo de 15 minutos. Manter Azlan, Espada Longa, Machado Pesado, Lança, Fogo, Raio, Plasma, Forja e Altar. Demo posterior: três bosses, 4–6 infusões e duas fusões; armas adicionais dependem de definição explícita.

A instrução atual do autor prevalece sobre documentos históricos. Não continuar arquitetura Sprite2D/CharacterBody2D porque ela já existe. Preservar contratos de gameplay independentes da dimensão, não a representação espacial antiga. Sem salto, combate aéreo, câmera livre ou pisos de combate sobrepostos no recorte inicial.

## 2. Regras de trabalho

- Ler as implementações existentes e adaptar incrementalmente; evitar recriar sistemas equivalentes.
- Manter EventBus, GameManager, RunData, AudioManager e SaveManager. Não adicionar autoloads sem necessidade justificada.
- Preservar dados do jogador, backups e resultado idempotente. Não usar save real em testes.
- Nunca trocar cenas/resources de dimensão por simples renomeação de classes. Migrar coordenadas, consultas, animação e testes juntos.
- Não fazer buscas de nós/grupos por string a cada frame. Cachear referências; limitar navegação, efeitos e população.
- Ataques usam estado e tempo de simulação; sem await/timer solto que sobreviva a dash, troca, pausa ou morte.
- Separar lógica de gameplay, representação 3D e UI. Signals locais internos são possíveis; eventos entre sistemas usam EventBus.
- Comentar decisões não triviais, tipar APIs públicas, manter nomes do GDD. Debug só em cenários de QA ou com comentário DEBUG.

## 3. Organização de arquivos

Preservar caminhos de scripts/resources já usados, salvo migração explícita de referências. Autoloads reais vivem em `scripts/autoloads/`.

```text
res://
  scenes/{heroes,enemies,bosses,weapons,infusions,dungeon,tavern,ui,tests}/
  scripts/{autoloads,heroes,enemies,systems,dungeon,tavern,ui,tests}/
  resources/{heroes,weapons,infusions,enemies,bosses}/
  animations/{body,sword,axe,spear}/
  assets/models/{heroes,enemies,weapons,environment,props}/
  assets/materials/
  assets/textures/
  assets/shaders/
  assets/audio/{sfx,music}/
  assets/ui/{icons,portraits}/
  assets/fonts/
```

Fontes de arte em `art_source/` na raiz do repositório; entregas GLB em assets/models. Registrar proveniência junto dos assets. Sprites legados são referência e não pipeline principal. Não editar cenas importadas diretamente: usar cenas wrapper/herdadas para configuração de gameplay.

## 4. Coordenadas e câmera

- 1 unidade de mundo = 1 metro. Plano de locomoção XZ, Y para cima. Frente lógica local = -Z; corrigir orientação importada em um pivô visual.
- Camera3D com PROJECTION_ORTHOGONAL; azimute 45° e elevação 35,264° como referência. Posicionar câmera a partir desse vetor e olhar para o alvo evita confundir sinais de Euler. Sem rotação livre no protótipo.
- Movimento relativo aos vetores right/forward da câmera projetados em XZ; normalizar diagonais. Input permanece Vector2; posição, direção e impulso no mundo são Vector3.
- Mira: project_ray_origin/project_ray_normal a partir do cursor no viewport correto; consultar o chão navegável. Achatar a direção para XZ. Se não houver interseção válida, manter a última direção. Não mirar no topo de props nem dividir diretamente pixels pela escala.
- Tamanho ortográfico controla enquadramento. Limites de câmera são definidos pelo mapa e testados em 16:9; UI tem área segura.
- Oclusão: câmera não deve esconder herói, fonte, baú ou antecipações. Recortar/fazer fade em obstáculos visuais sem remover a colisão de gameplay.

## 5. Personagem e animação

Estrutura-alvo conceitual, adaptada ao rig importado:

```text
CharacterBody3D (hero_azlan)
  CollisionShape3D (capsule)
  VisualRoot (Node3D)
    ModelRoot (Node3D / instância GLB)
      Skeleton3D
        MeshInstance3D (skin referenciada ao rig)
        BoneAttachment3D (mão)
          weapon_anchor (Node3D)
            WeaponModel (instância 3D intercambiável)
    AnimationPlayer
    AnimationTree
  Hurtbox (Area3D + CollisionShape3D)
  HitboxManager (Node3D)
  ComboSystem (Node)
```

A hierarquia real depende do importador; apontar Skeleton/AnimationPlayer e osso da mão explicitamente. Câmera fica em um rig separado, sem herdar a rotação de mira do personagem.

Rig e clips corporais combinam locomoção e ação por AnimationTree. BlendSpace2D pode representar parâmetros de locomoção dentro do AnimationTree; seu nome não torna o personagem bidimensional. Rotacionar o modelo continuamente no eixo Y em vez de flip horizontal ou oito sprites.

Arma separada como asset e socket, mas o corpo precisa de poses apropriadas à empunhadura. O osso dirige a transformação principal; animação local da arma só acrescenta recuo, trilha ou partes articuladas. Evitar dois AnimationPlayers escrevendo o mesmo transform. Compartilhar bibliotecas apenas entre rigs compatíveis; retargeting precisa de teste de mãos, pés e postura.

Clips mínimos: idle, walk/run, dash, hurt, death, swing_horizontal, swing_vertical, thrust, spin_360, combo_finisher, active_skill e ultimate. Ultimate usa materiais/efeitos e animação no modelo; não troca Sprite2D.

## 6. Combate e física 3D

CharacterBody3D para agentes; Area3D/Shape3D e consultas físicas 3D para ataques. Movimento autoritativo por física; animação in-place inicialmente. Root motion só entra com integração explícita à colisão e teste de deslocamento.

Snapshot do ataque: arma, slot, atributos, direção Vector3, crítico, impulso, infusão, fusão e identificador de execução. Janela de dano em segundos. Recursos legados damage_frame/can_cancel_after_frame podem ser convertidos com a referência fixa 60 Hz (`frame / 60.0`), nunca com FPS de renderização; versionar o formato novo.

Volumes de varredura ao longo do arco da espada/machado e da ponta da lança. Evitar tunneling de lâminas e projéteis entre passos; deduplicar por alvo e execução. Confirmar linha de visão/bloqueio por paredes. Telegraph desenhado no chão precisa corresponder ao volume aplicado e permanecer visível sob partículas. Pausa congela físicos, animações e janelas de ataque.

### Camadas de física

Não confundir número da camada com valor da máscara. Preservar a semântica do protótipo durante a migração:

| Número no editor | Bitmask | Uso |
|---|---:|---|
| 1 | 1 | Herói |
| 2 | 2 | Inimigos |
| 3 | 4 | Hitboxes/hurtboxes |
| 4 | 8 | Herói em dash |
| 5 | 16 | Paredes e obstáculos |
| 6 | 32 | Chão navegável para mira e suporte |
| 7 | 64 | Interações |

O corpo mantém colisão com chão/obstáculos durante dash, dispensando colisão com inimigos conforme regra do kit. Invulnerabilidade é regra de dano, não apenas mudança de layer. A query de mira consulta chão; a query de obstrução consulta arquitetura. Separar meshes decorativas de colisores simples.

NavigationRegion3D com navmesh para o piso e NavigationAgent3D quando necessário. Atualizar destinos em intervalos escalonados; evitar agentes recalculando caminhos todos no mesmo frame. Testar gargalos, cantos, separação e retorno ao herói. Usar o chão/navegação para validar spawn e evitar geração dentro de pilares.

## 7. Dados, eventos e persistência

WeaponData conserva weapon_name, weapon_type, atributos, dano e combo_moves; acrescentar model_scene: PackedScene, icon: Texture2D e grip_transform: Transform3D. A textura é ícone, não representação da arma no mundo. Escala e offsets revisados em metros.

ComboMove define clips, duração, damage_time/cancel_time, multiplicador e avanço local explícito. Definir impulso local em metros/segundo e converter para a direção capturada antes de aplicar ao corpo. Não reutilizar valores Vector2 de pixels.

| Evento | Contrato 3D |
|---|---|
| weapon_switched(from_slot, to_slot) | Índices, sem alteração espacial |
| weapon_equipped(slot, weapon) | Resource, atualizar modelo no socket |
| attack_requested() / combo_finished() | Preservar fluxo |
| apply_movement_impulse(impulse) | Vector3 em coordenadas globais |
| attack_landed(position, amount, crit) | position: Vector3 |
| effect_requested(kind, position, direction) | Posição/direção Vector3 |
| projectile_requested(position, direction, damage, speed) | Vetores 3D; speed em m/s |
| enemy_killed(enemy) | Emissão única; diretor contabiliza ouro/sucata, progressão contabiliza XP |
| hero_died() / run_ended(victory) | Fechamento único, sem distribuição duplicada |

Atualizar emissores/consumidores e tipos no mesmo marco. RunData mantém três slots, atributos até 20, infusões por arma e flags. SaveManager mantém moedas, compras, configurações e runs liquidadas; não salvar Node3D ou caminho transitório de cena. Posição só entra no save se houver requisito futuro de retomar partida.

## 8. Assets, som e efeitos

Blender → GLB → Godot. Conferir escala aplicada, eixos, origem nos pés/base, normais, UVs, materiais, skin weights, nomes de ossos/clips e sockets. Malhas esqueléticas reais para personagens; billboards apenas para efeitos/ícones adequados. Texturas PBR estilizadas e poucas variantes de material; não multiplicar materiais por inimigo sem medir.

GPUParticles3D, meshes de trilha e indicadores no chão para VFX. Pool de projéteis/efeitos e limites explícitos. AudioStreamPlayer3D em fontes de mundo relevantes; música e UI usam AudioStreamPlayer e buses existentes. Calibrar atenuação e não deixar ataques próximos inaudíveis por causa da câmera alta.

Orçamentos iniciais são hipóteses: 50 inimigos, 80 projéteis e 96 efeitos ativos como cenário de estresse herdado, não capacidade 3D comprovada. Medir custos de rigs, sombras, transparência, luzes, draw calls, CPU/GPU e memória; ajustar qualidade antes de reduzir clareza.

## 9. Azlan e regras do recorte

Passo do Predador: dash físico com i-frames. Maestria de Troca: próximo ataque crítico e empurrão. Ponteiro de Ferro: estocada e Vulnerabilidade. Desafiando a Morte: carga, duração, imortalidade e cura; trocas só carregam após dano válido.

Três ofertas elegíveis por nível: atributo FOR/DEX/CON, arma faltante ou proficiência, infusão elegível ou fallback. Infusões vinculadas a armas diferentes, máximo 3; Fogo III + Raio III ativa Plasma. Fonte e baú exigem interação. Kit inicial antes da run; chefe final encerra. Vitória preserva recursos; derrota 0% ouro, 40% sucata e 50% XP persistente. Curva/economia do 0.1 são ponto de partida a rebalancear em 3D.

## 10. Verificação obrigatória

Testes de dados/save independentes de render preservados. Migrar testes de geometria, mira, dash, paredes, alcance, navegação e transições para física 3D. Não validar combatentes 3D executando apenas a cena antiga 2D.

Executar dez ciclos; testar pausa durante ataque/dash/ultimate; validar Plasma em golpe letal e ausência de recursão. Capturar mundo/UI em 720p e 1080p, com paredes entre câmera e herói e com efeitos máximos. Exportar de cópia limpa, testar executável sem editor. Meta 60 FPS em hardware de referência ainda a definir; nunca apresentar benchmark 2D como resultado 3D.

## 11. Nomes canônicos e referências

Preservar weapon_slots, switch_weapon, combo_moves, ComboMove, infusion, elite_fusion, level_up, proficiency, ultimate, passive_skill, active_skill, tavern, scrap, gold, xp, relics, plasma, body_library e weapon_anchor. Proficiência de equipamento é distinta do bônus passivo de level up.

Referências oficiais consultadas em 16/09/2026:
- [Camera3D](https://docs.godotengine.org/en/4.6/classes/class_camera3d.html)
- [Ray casting](https://docs.godotengine.org/en/4.6/tutorials/physics/ray-casting.html)
- [BoneAttachment3D](https://docs.godotengine.org/en/4.6/classes/class_boneattachment3d.html)
- [Importação 3D](https://docs.godotengine.org/en/4.6/tutorials/assets_pipeline/importing_3d_scenes/index.html)
