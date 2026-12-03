# Migração para 3D isométrico

Decisão do autor em 16/09/2026. Este registro torna a direção 3D obrigatória para novos trabalhos. A revisão inicial alterou somente documentos. A continuação M0/M1 criou uma arena 3D de referência na branch codex/isometric-3d-m1; o pacote 0.1 permanece histórico 2D. M2–M5 ainda não estão concluídos.

## Documentos vigentes

1. `lions_harp_gdd_v3.0.md`, `.docx` e `.pdf`: mesma revisão do design. DOCX editável; PDF para leitura; Markdown para busca e revisão no Git. Atualizar as três representações juntas.
2. `LIONS_HARP_AI_GUIDE.md`: arquitetura e regras para implementação.
3. `DESIGN.md`: arte, câmera, animação e UI.
4. `PLANO_PROTOTIPO.md`: sequência de migração e critérios de entrega.

GDD v2.3 e guias anteriores ficam em `docs/archive/2d/`. Briefs, relatórios e pacote 0.1 da worktree `prototype` são históricos. Os guias vigentes estão espelhados nessa worktree, pois ela contém os sistemas mais completos para reaproveitar. A cópia da raiz é a referência editorial; não editar os espelhos separadamente.

## Contratos definidos

| Área | Direção a partir de agora |
|---|---|
| Representação | Mundo, personagens, armas e objetos em malhas 3D |
| Câmera | Ortográfica fixa; referência inicial 45° de azimute / 35,264° de elevação |
| Movimento | XZ em metros, Y vertical; direções relativas à câmera |
| Mira | Raio da câmera para chão navegável; direção horizontal do herói ao ponto |
| Física | CharacterBody3D, Area3D, CollisionShape3D e consultas 3D |
| Animação | Rig/Skeleton3D, AnimationTree e armas em BoneAttachment3D |
| Taverna | Cômodo 3D com estações interativas e melhoria visual |
| Interface | Control/CanvasLayer sobre a cena 3D; não transformar texto em geometria |
| Assets | Blender como ferramenta-base; GLB como entrega ao Godot; licença registrada |
| Escopo | Primeiro 5–8 minutos, Azlan, 3 armas, 1 chefe e Plasma; demo 15 min depois |

Ângulo, escala de enquadramento, número de luzes, polígonos e densidade de partículas são parâmetros de produção a validar em uma amostra. A decisão 3D isométrica já está tomada; não depende dessas calibrações.

## Reaproveitamento e reimplementação

Preservar identidade, kits, atributos, arsenal, nomes, progressão, economia, idempotência do resultado, esquema de save e UX. Adaptar Resources e eventos de posição/direção; migrar emissores e consumidores na mesma etapa. Reimplementar geometria de combate, personagem, inimigos, navegação, câmera, ambiente e VFX de mundo em 3D. Sprites antigos permanecem como referência de conceito e evidência histórica; não são personagens finais da versão 3D.

Não converter pixels automaticamente em metros, nem escalar tempos pela taxa de quadros. Valores de dano/XP podem partir do recorte 0.1, mas alcance, velocidade, colisão e dificuldade precisam de novo ajuste. Preserve o save antigo com backup; se for necessário alterar schema, versionar e testar a migração.

## Mudanças editoriais adicionais

O GDD conserva os kits e o catálogo do jogo completo, distinguindo-os do protótipo e da demo. As porcentagens ambíguas do level up são registradas como histórico não implementável; o recorte usa três ofertas elegíveis. O roadmap de 12 meses torna-se uma referência anterior que precisa de nova estimativa após o teste de produção 3D. A divergência de quatro versus duas fusões na demo é corrigida para duas. Essas correções evitam transportar inconsistências para a migração.

## Conclusão desta revisão

Documentação pode estar concluída antes de existir uma build 3D. Nenhuma captura, resultado de teste ou métrica da versão 0.1 comprova implementação ou desempenho 3D. A primeira evidência válida é a arena tridimensional M1, com relatório e capturas próprios na worktree prototype. Ela não comprova os marcos posteriores.
