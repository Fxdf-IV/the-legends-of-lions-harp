# Lion's Harp — direção visual 3D isométrica

Versão 3.0 · 16/09/2026. Documento normativo para a produção futura. GDD v3.0 define o design; LIONS_HARP_AI_GUIDE.md define os contratos técnicos. O executável 0.1 é um experimento 2D legado, não uma demonstração desta direção.

## Mundo e câmera

Fantasia medieval sombria em **3D estilizado**, com silhuetas fortes e materiais de leitura simples. Personagens, armas, inimigos, dungeon, objetos interativos e taverna são malhas 3D. Ilustrações podem existir em retratos, ícones e telas editoriais. HUD e menus continuam em Control/CanvasLayer: a apresentação do mundo é isométrica, a interface é plana para leitura.

Câmera ortográfica fixa, azimute 45° e elevação 35,264° acima do chão como referência inicial. O ângulo é medido geometricamente, não copiado como Euler sem verificar o eixo. Sem rotação livre na primeira fatia. Seguir o herói com suavização limitada e manter distância de visão suficiente para antecipações do boss. Ajustar tamanho ortográfico, não FOV. Combate no plano XZ; Y é altura. Sem salto, plataformas sobrepostas ou combate aéreo no protótipo.

## Personagens e animação

Azlan mantém identidade leonina, juba, metal, couro e acento vermelho dos conceitos existentes. Produzir modelo com rig e animações esqueléticas: idle, locomoção, dash, dano, morte, ataques de espada/machado/lança, ativa e ultimate. Rotação contínua no mundo; não produzir oito conjuntos de sprites.

Armas são modelos intercambiáveis presos à mão por socket; a pose do corpo acompanha a empunhadura. Compartilhar clips apenas entre rigs compatíveis e verificar retargeting. A ultimate modifica materiais, pose e VFX do modelo, mantendo pés e colisão estáveis. Trail, sombra e impacto reforçam peso e alcance sem aumentar artificialmente o volume de dano.

## Ambientes e iluminação

Dungeon: pedra fria dessaturada, madeira, metal envelhecido, pontos âmbar. Taverna: madeira, cobre, fogo e luz quente. Ambas são cenas 3D com materiais e escala comuns. Na fatia inicial, a taverna é um cômodo pequeno navegável, com Forja, Altar e saída; menus das estações abrem ao interagir.

Pisos de baixo contraste; personagens, objetos e ataques têm prioridade. Paredes próximas da câmera usam recorte/fade ou geometria aberta; nunca esconder o herói ou o chão de perigo. Prop decorativo não deve sugerir passagem bloqueada nem ter colisão invisível. Melhorias da taverna alteram um objeto/material/luz identificável, além do texto de nível.

Iluminação estática/baked onde viável e luz dinâmica parcimoniosa; sombras apenas onde ajudam a ler posição. Bloom e partículas não podem apagar antecipações. Não usar depth of field nem motion blur durante combate. Tremor e flashes configuráveis.

## UI e linguagem visual

Tokens compartilhados em scripts/ui/game_theme.gd quando migrado: fundo #10181b, painel #1c292b, borda #596052, texto #f0e4c8, secundário #b5b7a4, ouro #d9ad60, dano #df7060, raio #83cbd4, fogo #ee9b55. São cores de referência de interface, não intensidades físicas de luz.

pt-BR; títulos serifados, corpo legível; base 1280×720 e validação 1920×1080. Alvos de clique de pelo menos 44 px; foco visível. HUD mostra HP/XP, tempo, recursos, armas/infusões e recargas. Indicadores acima de entidades projetam posição 3D para tela e somem quando ficam atrás da câmera. Cor sempre acompanhada de forma ou texto.

Menu apresenta um enquadramento da taverna 3D. Escolhas e pausa congelam gameplay; controles de UI não acionam golpes. Compras mostram custo, benefício, saldo e falha de salvamento. Nunca representar uma estação ausente com botão aparentemente funcional.

## Produção e aceitação

Fontes .blend, entrega .glb, materiais e texturas organizados por asset. Documentar autor, origem, licença, unidades, rig, sockets e orçamento medido. Um asset só é aprovado depois de visto na câmera real e na luz do jogo, em repouso e em movimento.

Antes de ampliar conteúdo, aprovar uma cena com Azlan, uma arma, um inimigo, piso, parede, luz e ataque antecipado. Capturar enquadramentos com oclusão e pico de Plasma em 720p/1080p. Medir CPU/GPU, draw calls, memória e transparência em hardware de referência a definir; a medição do protótipo 2D não vale como evidência para 3D.
