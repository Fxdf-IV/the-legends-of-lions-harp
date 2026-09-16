"""Build the v3.0 DOCX and Markdown from archived v2.3 without losing game tables.

Run with the bundled document Python runtime. Render the DOCX to the final PDF
with LibreOffice/render_docx.py and inspect every page before distribution.
"""
from pathlib import Path
import re
from docx import Document
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Pt, RGBColor, Inches
from docx.text.paragraph import Paragraph
from docx.table import Table

ROOT = Path(__file__).resolve().parents[1]
doc = Document(ROOT / 'docs/archive/2d/lions_harp_gdd_v2.3.docx')
paragraphs = doc.paragraphs
revisions = {
    0: 'The Legends of Lion’s Harp',
    1: 'Design do jogo 3D isométrico',
    2: 'Game Design Document v3.0 | 16 de setembro de 2026',
    3: 'Action Roguelite · Survivor-like · Gestão de Taverna · Godot 4.6.1 · 3D isométrico',
    58: 'O jogo completo prevê os cinco heróis abaixo, com disponibilidade e desbloqueios a definir pela progressão da Taverna. O protótipo e a demo utilizam somente Azlan. Todos os heróis previstos serão personagens 3D com animação esquelética.',
    69: '6.1 Ofertas no Level Up',
    71: 'No protótipo, a oferta de atributo concede +2 em FOR, DEX ou CON elegível, limitada a 20. Para a demo e o jogo completo, validar também a variante aleatória +1/+1 em dois atributos distintos. A seleção aleatória considera apenas benefícios que ainda podem ser aplicados.',
    93: 'Cada arma possui moveset próprio, com poses e ritmo adequados à empunhadura. Personagem e arma são assets 3D separados: o corpo usa rig e animação esquelética; a arma é presa ao osso da mão por um socket. ComboMove sincroniza pose, trilha, janela de dano e deslocamento. Não produzir combinações de sprites personagem-com-arma.',
    97: 'Cada arma define seu combo como lista de ComboMove Resources. Cada recurso informa clip de ação, duração, momento do dano, janela de cancelamento, multiplicador e avanço no plano XZ. Quando Resources legados expressarem timing em frames, usar a referência autoral fixa de 60 Hz para converter para segundos, independentemente do FPS de renderização. Recalibrar impulsos em metros; valores antigos em pixels não são unidades 3D.',
    100: '6.3.2 Clips de corpo e compatibilidade de rigs',
    102: '6.3.3 Direção contínua no mundo 3D',
    103: 'A direção de movimento e ataque é contínua no plano XZ. O modelo gira no eixo Y, mantendo a câmera ortográfica fixa. Locomoção e ações são combinadas no AnimationTree; não há flip horizontal nem produção de oito sprites direcionais. A arma acompanha o socket da mão e recebe apenas animação local complementar quando necessária. Testar pés, empunhadura e silhueta no enquadramento isométrico real.',
    106: 'No jogo completo, um item pode permitir arma fora da proficiência natural. A implementação verifica compatibilidade do rig, socket e clips antes de equipar; não presume que carregar uma AnimationLibrary torna toda animação compatível. A penalidade proposta de execução 30% mais lenta precisa afetar pose, janela de dano e recuperação coerentemente. Essa exceção fica fora do protótipo inicial.',
    121: 'Infusões são poderes obtidos durante a run via level up. A aquisição pertence à progressão temporária do jogador, mas cada escolha é vinculada a uma arma identificada. Cada arma admite uma infusão; a mesma infusão evolui naquela arma. A representação 3D utiliza materiais, trails e efeitos legíveis, preservando o sistema de marca e detonação.',
    125: 'Cada arma/cantrip aceita uma Infusão ativa, vinculada no momento da escolha de infusão. A oferta identifica a arma; não é possível mover a infusão depois. No protótipo não há substituição de armas já ocupadas; a política de troca do arsenal completo precisa preservar ou descartar a infusão de forma explícita antes de ser implementada.',
    132: 'No protótipo, Fogo e Raio em armas diferentes, ambos no nível 3, ativam Plasma automaticamente. As armas mantêm modelos e identidade, com materiais, efeitos e sinergia próprios da fusão. Para o jogo completo, cada par deve definir alterações visuais e de ataque sem tornar o volume de dano incoerente com a arma exibida.',
    150: 'A Taverna é um ambiente 3D isométrico navegável entre runs. Além de crafting e upgrades, ancora a narrativa: NPCs comentam aventuras e objetos, materiais e iluminação evoluem com o progresso. Na primeira fatia, um cômodo contém Forja, Altar e saída; interagir com uma estação abre sua interface plana. A mudança visual após compra deve ser percebida no ambiente, não apenas no contador.',
    158: '10.3 Recursos do Meta-Loop',
    169: '1. Arena 3D de referência: escala, câmera ortográfica, movimento relativo, mira no chão e oclusão.',
    170: '2. Azlan com rig, arma em socket, dash e um ataque com colisão 3D coerente.',
    171: '3. Três armas, Maestria de Troca, navegação da horda e ofertas elegíveis de level up.',
    172: '4. Run curta com boss, Fogo/Raio/Plasma e taverna 3D com persistência.',
    173: '5. Arte e áudio da fatia, benchmark 3D, pacote limpo e playtests; depois ampliar para a demo.',
    176: 'Duração e recarga do dash em segundos; os 8–12 frames sugeridos anteriormente são apenas referência a 60 Hz. Validar responsividade e i-frames na nova física.',
    185: '13. Escopo do protótipo e da demo 3D',
    186: 'Primeiro entregar um protótipo 3D isométrico de 5–8 minutos; depois a demo de 15 minutos descrita nesta seção. A visão de 30 minutos e cinco bosses pertence ao jogo completo. O roadmap anterior de 12 meses é referência de fases, não prazo revalidado após a migração. Reestimar ao concluir a arena e o pipeline de assets 3D.',
    193: '13.3 Roadmap por fases após a migração 3D',
    199: '',
    200: '',
}
for index, text in revisions.items():
    paragraphs[index].text = text

# Add a governing introduction before gameplay sections, not only an appendix.
intro = paragraphs[5].insert_paragraph_before(
    'Direção vigente: todo o mundo jogável, personagens, armas, dungeon e taverna passa a ser 3D isométrico. '
    'Câmera ortográfica fixa; gameplay no plano XZ; Y vertical; modelos com rig e animação esquelética. '
    'HUD, ícones e menus permanecem interface plana sobre o mundo. '
    'Esta revisão substitui a v2.3 para produção futura. O executável 0.1 continua um protótipo 2D legado; '
    'a migração do código ainda será executada. Kits, atributos e catálogos do jogo completo são preservados, '
    'com escopo do protótipo separado na seção 13 e contratos 3D na seção 14.'
)
paragraphs[69].insert_paragraph_before('No recorte inicial, cada nível apresenta três ofertas distintas e elegíveis: atributo FOR/DEX/CON, arma faltante ou proficiência, e infusão ou fallback útil. A ordem é embaralhada. Itens no máximo não reaparecem como melhoria sem efeito. As porcentagens da v2.3 (incluindo 155%/180%) não constituíam distribuição válida; não implementá-las nem normalizá-las silenciosamente. A tabela abaixo registra a política do protótipo; a distribuição ampliada da demo permanece a balancear.')

def all_paragraphs(container):
    yield from container.paragraphs
    for table in container.tables:
        for row in table.rows:
            for cell in row.cells:
                yield from all_paragraphs(cell)

for p in all_paragraphs(doc):
    text = p.text
    if text.startswith('Corpo e arma NUNCA são animados juntos.'):
        text = 'Corpo e arma são assets separados, mas a ação deve ser coordenada. Skeleton3D e AnimationTree controlam a pose; BoneAttachment3D prende a arma à mão. Evitar animações concorrentes sobre o mesmo transform. Clips de empunhadura podem variar por arma sem duplicar o modelo do personagem.'
    replacements = {
        'Game Design Document  —  v2.3': 'Game Design Document v3.0',
        'GDD v2.3': 'GDD v3.0',
        'Movimento em 8 direções (BlendSpace2D)': 'Locomoção com blending e rotação contínua do modelo 3D',
        'body/walk_8dir': 'body/locomotion',
        'Com i-frames. Input: Shift ou duplo-toque direcional': 'Com i-frames. Padrão do protótipo: Espaço; remapeável.',
        'Abates E alternâncias de arma (conta dobrada)': 'Abates e alternâncias após dano válido; impedir carga ao alternar parado.',
        'Lançar a demo em até 12 meses. Acumular wishlist na Steam. Usar o feedback dos jogadores para refinar o jogo completo.': 'Validar a fatia curta 3D, reestimar a produção e preparar a demo de 15 minutos. Publicação e wishlist dependem dos marcos de qualidade e de autorização do autor.',
        'Sistema de infusão com 4 fusões, proficiências do Azlan, 2º boss, upgrades de habilidade via boss.': 'Sistema de infusão 3D com 2 fusões na demo, proficiências do Azlan, 2º boss e upgrades via boss.',
        'Movimento, dash com i-frames, inimigos básicos, colisão. Tudo placeholder (formas geométricas).': 'Arena 3D com câmera ortográfica, movimento, mira, dash, navegação e colisão. Blockout com primitivas 3D.',
        'Arte definitiva, animações, efeitos sonoros, música, juice (partículas, câmera, feedbacks de dano).': 'Modelos e materiais 3D da fatia, rigs e animações, iluminação, VFX, áudio e oclusão; medir performance na câmera isométrica.',
        'Arte definitiva — identidade visual clara e consistente': 'Arte 3D estilizada com identidade consistente: modelos, rigs, materiais e iluminação.',
        'Aseprite': 'Blender',
        'Pixel art e animações': 'Modelagem 3D, UVs, rigging e animação; exportação GLB',
        'A partir do mês 9 (fase de polish)': 'Desde a arena de referência, antes de ampliar a produção de assets',
        'A partir do mês 9': 'Desde a primeira amostra de combate',
        'A partir do mês 7 — antes da Steam': 'Após o candidato 3D passar nos critérios técnicos e com autorização de distribuição',
        'Meses 1–2': 'M0–M1', 'Meses 3–4': 'M2', 'Meses 5–6': 'M3',
        'Meses 7–8': 'Expansão da demo', 'Meses 9–10': 'M4–M5', 'Meses 11–12': 'Após playtests',
        'PC (Windows / Linux / macOS) — Mobile (roadmap futuro)': 'Protótipo: Windows x64. Linux/macOS e Mobile permanecem perspectivas futuras, sem validação nesta revisão.',
    }
    for old, new in replacements.items():
        text = text.replace(old, new)
    if text == 'Godot 4': text = 'Godot 4.6.1 · pipeline 3D'
    if text != p.text: p.text = text

# Replace ambiguous probability table only, preserve all catalog tables.
for table in doc.tables:
    if table.cell(0, 0).text == 'Fase' and 'Critério' in table.rows[0].cells[-1].text:
        roadmap = [
            ['Fase', 'Período', 'Entregas', 'Critério de Conclusão'],
            ['Fundação', 'M0–M1', 'Preservação de dados; arena 3D, câmera, movimento, mira, dash, uma arma e um inimigo.', 'Dois minutos jogáveis; mira e colisão coerentes.'],
            ['Combate', 'M2', 'Rig, animações, três armas, habilidades e navegação.', 'Ataques legíveis; volumes coerentes; inimigos contornam obstáculos.'],
            ['Run', 'M3', 'Progressão, Fogo/Raio/Plasma, baú/fonte e um boss.', 'Vitória e derrota fecham a run curta; fusão funciona.'],
            ['Apresentação', 'M4–M5', 'Taverna 3D, arte e áudio, perfil, exportação e playtests.', 'Protótipo de 5–8 minutos polido e executável, com save validado.'],
            ['Demo', 'Após o protótipo', 'Expandir para 15 minutos, três bosses, duas fusões e eventos.', 'Percurso completo com arte 3D e novos playtests.'],
            ['Distribuição', 'Após validação', 'Preparar página, trailer e pacote; publicar mediante autorização.', 'Demo testada e materiais coerentes com a build.'],
        ]
        for row, values in zip(table.rows, roadmap):
            for cell, value in zip(row.cells, values): cell.text = value
    for cell in table.rows[0].cells:
        labels = {'Atributo': 'Atrib.', 'Alcance': 'Alc.', 'Usuários': 'Heróis'}
        if cell.text in labels: cell.text = labels[cell.text]
    previous = table._tbl.getprevious()
    if previous is not None and previous.tag == qn('w:p'):
        caption = Paragraph(previous, doc)
        if caption.text.strip(): caption.paragraph_format.keep_with_next = True
    if 'Chance Atributo' in ' '.join(c.text for c in table.rows[0].cells):
        values = [
            ['Oferta', 'Elegibilidade', 'Benefício', 'Fallback'],
            ['Atributo', 'FOR/DEX/CON abaixo de 20', '+2 no atributo; variante +1/+1 na demo a validar', 'Proficiência útil'],
            ['Arma ou proficiência', 'Machado enquanto faltar; lança vem do baú', 'Preencher arsenal ou melhorar a build', 'Bônus ainda abaixo do teto'],
            ['Infusão', 'Fogo/Raio em arma identificada; nível até 3', 'Nova infusão ou melhoria; ambas III ativam Plasma', 'Proficiência distinta e útil'],
        ]
        for row, data in zip(table.rows, values):
            for cell, text in zip(row.cells, data): cell.text = text

anchor = next(p for p in doc.paragraphs if p.text.startswith('13.1 O Que Entra'))
anchor.insert_paragraph_before('13.0 Protótipo 3D de 5–8 minutos', style='Heading 2')
anchor.insert_paragraph_before('Azlan; três armas físicas; uma arena 3D; perseguidor, ranged e elite; Zumbi Elite aos 5:30; Fogo/Raio até III e Plasma; taverna 3D pequena com Forja e Altar; kit inicial, pausa, controles remapeáveis, resultado e save. Vitória entrega os recursos; derrota preserva 40% da sucata e 50% do XP persistente, sem ouro da run. Fonte e baú exigem interação. Sem salto, câmera livre, pisos sobrepostos ou outros heróis. Curva de XP, alcance e ritmo são hipóteses de balanceamento, a testar na versão 3D.')

sections = [
    ('14 Direção 3D isométrica e contratos de produção', 'Esta seção é normativa para todos os heróis, armas, inimigos, mapas, objetos e sistemas futuros. Os documentos DESIGN.md, LIONS_HARP_AI_GUIDE.md, PLANO_PROTOTIPO.md e MIGRACAO_3D.md detalham a mesma direção. A mudança de representação não cancela os kits, atributos, infusões ou loop de taverna deste GDD.'),
    ('14.1 Projeção câmera e escala', 'Camera3D ortográfica fixa, com azimute de referência 45° e elevação 35,264° acima do chão. Seguir o herói com suavização limitada, sem rotação livre. Medir esses ângulos geometricamente e verificar orientação no motor. Um metro equivale a uma unidade; XZ é o chão e Y a altura. Enquadramento ajustado pelo tamanho ortográfico. O valor final depende da amostra visual; a decisão isométrica já está definida.'),
    ('14.2 Movimento mira e leitura espacial', 'WASD relativo à câmera e diagonais normalizadas. Mouse gera um raio até o chão navegável; o herói orienta o ataque no plano horizontal. Sem chão válido, conservar última direção. Impedir que props elevados capturem a mira. Sem salto, combate aéreo ou andares sobrepostos no primeiro protótipo. Recortar ou atenuar obstáculos visuais entre câmera e herói, mantendo a colisão de gameplay.'),
    ('14.3 Física navegação e ataques', 'CharacterBody3D, Area3D e CollisionShape3D substituem os componentes de mundo bidimensionais. Navegação sobre navmesh com atualizações escalonadas e spawn em posições válidas. Melee usa volumes/varreduras coerentes com arco e ponta da arma; projéteis rápidos precisam de varredura. Deduplicar dano por alvo/execução e testar bloqueio por paredes. Dash mantém colisão com chão e arquitetura; i-frames são regra de dano explícita. Telegraph no piso corresponde à área real, inclusive durante a antecipação do boss.'),
    ('14.4 Arte modelos e animações', 'Fantasia medieval sombria em 3D estilizado. Azlan preserva aparência leonina, juba, couro, metal e acento vermelho. Personagens e armas são malhas tridimensionais; sprites antigos servem como conceito. Rig/Skeleton3D, clips e AnimationTree articulam o corpo; arma intercambiável em socket por BoneAttachment3D. Mesma biblioteca só é compartilhada quando rigs forem compatíveis. Forma normal e ultimate usam materiais, pose e VFX, sem substituir o personagem por uma imagem.'),
    ('14.5 Dungeon taverna e iluminação', 'Dungeon de pedra fria com luz âmbar e taverna de madeira/cobre com luz quente, ambas em 3D. Produzir módulos com escala, pivôs e colisão coerentes. A primeira taverna é um cômodo navegável com duas estações e saída. Upgrades alteram objeto, material ou luz visível. Usar iluminação estática/baked onde adequado, controlar luzes dinâmicas e sombras. Piso e decoração têm contraste subordinado a silhuetas e antecipações.'),
    ('14.6 Interface efeitos e som', 'HUD e menus usam Control/CanvasLayer sobre a cena: texto e ícones continuam planos e legíveis. Projetar marcadores de entidades para tela e ocultá-los atrás da câmera. Fogo, Raio e Plasma têm forma/movimento distintos além da cor. Efeitos no mundo usam partículas, meshes e trails 3D; preservar leitura do chão. Música/UI permanecem não espaciais; fontes relevantes de combate/ambiente usam áudio 3D com atenuação calibrada. Tremor e flashes são configuráveis; evitar depth of field e motion blur em combate.'),
    ('14.7 Pipeline e proveniência', 'Blender é ferramenta-base para modelagem, UV, rig e animação; GLB é formato de entrega ao Godot. Conferir metros, eixos, origem, normais, UVs, materiais, skin weights, sockets e nomes de clips. Manter fontes de arte separadas dos exports de runtime. Assets externos exigem autor, licença, origem e registro de alterações. UI pode usar ilustrações; billboards são aceitáveis para VFX e indicadores, não como substituição de personagens ou cenário 3D.'),
    ('14.8 Migração testes e orçamento', 'Reaproveitar regras de atributos, três slots, progressão, economia, save e fluxo da versão 0.1. Migrar vetores espaciais, emissores/consumidores de eventos, queries e Resources juntos. Converter tempos autorais para segundos e recalibrar distâncias em metros; não converter pixels por regra arbitrária. Backup e versionamento protegem saves. Testar câmera, mira, colisão, oclusão, animação, navegação, pausa, marca/detonação e dez ciclos. Medir CPU/GPU, memória, draw calls, rigs, luzes/sombras e transparência na build 3D. Meta 60 FPS em hardware a definir; métricas 2D não comprovam essa meta.'),
    ('14.9 Marcos e revisão da estimativa', 'Ordem: contratos e preservação; arena 3D de referência; animação e combate; run e progressão; taverna e apresentação; perfil, exportação e playtests. Primeiro aprovar uma amostra com Azlan, uma arma, inimigo, parede, chão e luz. Só depois ampliar conteúdo. A estimativa anterior de dias-pessoa e o calendário de 12 meses precisam ser refeitos a partir desse custo real. Cinco sessões externas devem avaliar entendimento, legibilidade espacial e sensação de combate antes do beta público.'),
    ('14.10 Referências técnicas', 'Godot 4.6: Camera3D (https://docs.godotengine.org/en/4.6/classes/class_camera3d.html); ray casting (https://docs.godotengine.org/en/4.6/tutorials/physics/ray-casting.html); BoneAttachment3D (https://docs.godotengine.org/en/4.6/classes/class_boneattachment3d.html); importação 3D (https://docs.godotengine.org/en/4.6/tutorials/assets_pipeline/importing_3d_scenes/index.html). Consultadas em 16/09/2026. Os parâmetros de arte e gameplay acima são decisões deste projeto, não recomendações atribuídas à documentação do motor.'),
]
for i, (heading, body) in enumerate(sections):
    heading_paragraph = doc.add_heading(heading, level=1 if i == 0 else 2)
    if i == 0: heading_paragraph.paragraph_format.page_break_before = True
    doc.add_paragraph(body)

# Preserve the existing design language while avoiding unsupported emoji glyphs.
def clean(text):
    text = re.sub('[\U0001f300-\U0001faff\u2600-\u27bf\ufe0f]', '', text)
    return text.replace('\u200b', '').strip()

for p in all_paragraphs(doc):
    cleaned = clean(p.text)
    if cleaned != p.text: p.text = cleaned
    for r in p.runs:
        r.font.name = 'Arial'
    if p.style.name.startswith('Heading'):
        p.paragraph_format.keep_with_next = True
        for r in p.runs: r.font.color.rgb = RGBColor(0, 0, 0)

doc.paragraphs[0].style = doc.styles['Title']
for index, p in enumerate(doc.paragraphs):
    if p.style.name.startswith('Heading') or index < 4:
        props = p._p.get_or_add_pPr()
        for tag in ['shd', 'pBdr']:
            for item in list(props.findall(qn('w:' + tag))): props.remove(item)
        for r in p.runs: r.font.color.rgb = RGBColor(0, 0, 0)
for style in doc.styles:
    if (style.name or '').startswith('Heading') or style.name == 'Title':
        props = style.element.find(qn('w:pPr'))
        if props is not None:
            for tag in ['shd', 'pBdr']:
                for item in list(props.findall(qn('w:' + tag))): props.remove(item)
for r in doc.paragraphs[0].runs:
    r.font.color.rgb = RGBColor(0, 0, 0)
    r.font.size = Pt(26)
    r.underline = False

for section in doc.sections:
    for p in section.header.paragraphs:
        for r in p.runs:
            r.text = r.text.replace('v2.3', 'v3.0')
            r.font.color.rgb = RGBColor(0, 0, 0)
    for p in section.footer.paragraphs:
        for r in p.runs:
            if 'v2.3' in r.text: r.text = r.text.replace('v2.3', 'v3.0')

for table in doc.tables:
    if len(table.rows) == 1 and len(table.columns) == 2:
        table.autofit = False
        table.columns[0].width = Inches(1.15)
        table.columns[1].width = Inches(5.35)
        table.cell(0, 0).width = Inches(1.15)
        table.cell(0, 1).width = Inches(5.35)
        for p in table.cell(0, 0).paragraphs:
            for r in p.runs: r.font.size = Pt(8)
    header_props = table.rows[0]._tr.get_or_add_trPr()
    repeat = OxmlElement('w:tblHeader')
    header_props.append(repeat)
    if len(table.rows) > 1:
        for cell in table.rows[0].cells:
            for p in cell.paragraphs:
                for r in p.runs: r.font.size = Pt(9)
    for row in table.rows:
        props = row._tr.get_or_add_trPr()
        no_split = OxmlElement('w:cantSplit')
        props.append(no_split)
        for cell in row.cells:
            for p in cell.paragraphs:
                for r in p.runs:
                    r.font.name = 'Arial'

doc.core_properties.title = 'The Legends of Lion’s Harp GDD v3.0 3D isométrico'
doc.core_properties.subject = 'Direção 3D, gameplay, protótipo e demo'
doc.core_properties.comments = 'Revisão documental em 16/09/2026; não certifica migração do executável.'
doc.save(ROOT / 'lions_harp_gdd_v3.0.docx')

lines = []
for child in doc.element.body:
    if child.tag == qn('w:p'):
        p = Paragraph(child, doc)
        if not p.text.strip(): continue
        prefix = ''
        if p.style.name == 'Title': prefix = '# '
        elif p.style.name.startswith('Heading'):
            prefix = '#' * min(6, int(p.style.name[-1]) + 1) + ' '
        lines.extend([prefix + p.text, ''])
    elif child.tag == qn('w:tbl'):
        table = Table(child, doc)
        for i, row in enumerate(table.rows):
            seen_cells = set()
            cells = []
            for cell in row.cells:
                value = cell.text.replace('|', '/').replace('\n', '<br>')
                cells.append('' if cell._tc in seen_cells else value)
                seen_cells.add(cell._tc)
            lines.append('| ' + ' | '.join(cells) + ' |')
            if i == 0: lines.append('| ' + ' | '.join(['---'] * len(cells)) + ' |')
        lines.append('')
(ROOT / 'lions_harp_gdd_v3.0.md').write_text('\n'.join(lines), encoding='utf-8')
print('GDD v3.0 DOCX and Markdown generated; original gameplay tables preserved.')
