# Guia Oficial de VFX 2D — Linguagem Visual Única

> **Status:** obrigatório desde 08/12/2026. Vale para **todo agente** (Claude, Antigravity) e para todo herói, inimigo, chefe e prop.
> **Por que existe:** uma auditoria de 08/12/2026 mostrou que os 16 efeitos do Edwin tinham sido feitos numa linguagem completamente diferente dos 24 da era Azlan — 6–17 cores e borda dura contra 2.545–54.582 cores e brilho que esmaece. O resultado era o que o autor descreveu como **"recorte / colagem de revista"**. Este guia existe para que isso não volte a acontecer.
> **Complementa:** [`GUIA_DESIGN_PERSONAGENS.md`](GUIA_DESIGN_PERSONAGENS.md), [`GUIA_ANIMACAO_2D.md`](GUIA_ANIMACAO_2D.md), [`DESIGN.md`](../DESIGN.md) e as fichas em `docs/personagens/`.

---

## 1. Os 3 Pilares (decisão do autor, 08/12/2026)

1. **Fidelidade à identidade visual.** O jogador precisa sentir que tudo pertence a **um único universo**. Nenhum asset entra no jogo numa linguagem própria.
2. **Fluidez orgânica.** Animações, sprites e VFX precisam ser fluidos e orgânicos. Contagem de quadros curta demais, movimento mecânico ou interpolação dura deixam o jogo "tosco".
3. **Consistência.** Os dois pilares acima valem **sempre, juntos e bem feitos** — não só na tarefa em que alguém lembrou deles. Por isso este guia é verificado automaticamente (seção 5).

---

## 2. A Linguagem Canônica de VFX

**O padrão é a era Azlan**, produzida com a biblioteca [`pixelfx`](https://github.com/patch-gg/pixelfx) (Hugo Duprez / patch-gg). Efeito **pintado com brilho que esmaece**, sobre sprites de personagem em **pixel art de paleta travada**. Essa combinação — sprite nítido + efeito moderno por cima — é o que define o HD-2D do projeto.

### 2.1 Como produzir um VFX novo

| Situação | Caminho obrigatório |
|---|---|
| Existe efeito equivalente na biblioteca | `node tools/list.mjs <palavras>` → renderizar candidatos → escolher **olhando** → exportar com `--sheet --no-actor` |
| Existe, mas a cor está errada | Mesmo caminho, passando a **rampa canônica do personagem** em `--opts '{"palette":[...]}'` |
| Não existe nada próximo | Criar seguindo `docs/AUTHORING.md` da biblioteca (rascunhar, renderizar, olhar, refinar — mínimo 3 rodadas) |
| Efeito contínuo preso ao corpo (aura, rastro) | GDShader + `CPUParticles2D`, ancorado no `body_pivot` do `CharacterRig2D` — ver `arcane_wild_aura.gdshader` e `beast_rage_aura.gdshader` |

**Nunca** desenhar um spritesheet de efeito à mão com paleta curta e borda dura. Foi exatamente isso que gerou a colagem.

- Use sempre `--no-actor`: a biblioteca desenha um personagem genérico de 24×38 junto do efeito, e o nosso personagem é outro.
- O pivô vem do JSON (`meta.pixelfx.pivot`). Não chute offset; `PixelFX.spawn` já respeita o pivô.
- Ferramenta de referência deste projeto: [`tools/build_edwin_pixelfx.py`](../tools/build_edwin_pixelfx.py) — mapeia alvo do jogo → efeito da biblioteca → rampa, e reinstala tudo de forma reprodutível.

### 2.2 Faixas obrigatórias (verificadas pelo smoke test)

| Métrica | Faixa | Por quê |
|---|---|---|
| **Pixels semitransparentes** | **≥ 50%** | É o que faz o brilho esmaecer na borda. Abaixo disso o efeito é chapado e destoa de todo o resto. |
| **Cores únicas** | **≥ 300** | Densidade cromática da era Azlan (mínimo real medido: 2.545). O teto de 300 pega o asset feito à mão. |
| **Quadros** | **≥ 16** | Piso de fluidez. Os efeitos da era Azlan vão de 16 a 97. |
| **VRAM por folha** | **≤ 12 MB** | `largura × altura × 4`. Acima disso, reduzir `fps` ou cortar a cauda da animação (`__trim`) — nunca deixar passar calado. |

> Efeitos **de personagem** (sprites de herói/inimigo) seguem a regra **oposta**: paleta travada e borda dura, conforme `heroi_02_edwin.md` §3.6. A borda suave é exclusiva dos VFX.

### 2.3 Rampas canônicas por fonte

Toda rampa sai da ficha do personagem, escura → clara, 8 degraus. As de Edwin (`heroi_02_edwin.md` §2.3) vivem em `tools/build_edwin_pixelfx.py`:

| Rampa | Uso | Âncora no guia |
|---|---|---|
| `ARCANE` | Magia selvagem, Blink, Onda de Choque, Surto | `#6E45B8` · `#9B6DFF` · `#C7A6FF` |
| `CHILL` | Raio Glacial, Toque Gelado, florada de gelo | `#83CBD4` |
| `FIRE` | Dardo de Chamas, Fogueira, Meteoro | `#EE9B55` |
| `GALVANIC` | Toque Galvânico | `#83CBD4` saturado |
| `GREASE` | Poça de Graxa Arcana (lê como chão, não como luz) | arcano rebaixado |
| `NEUTRAL` | Rajada Prismática — o jogo tinge os 7 feixes via `modulate` | — |

---

## 3. Fluidez Orgânica

### 3.1 No efeito
- **Entrada rápida, saída lenta** (`ease.outQuart` / `outExpo`), com 1–2 quadros de clarão branco no impacto.
- Nada de uma só velocidade: varie tamanho, atraso e vida de cada partícula.
- Um one-shot **não pode sumir de estalo** — encolhe, dithera ou cai antes de acabar.

### 3.2 No corpo que lança o efeito
Um efeito sozinho **parece adesivo**. Todo golpe precisa de corpo atrás:

- **Transformação de sprite não é animação.** Deslocar, girar e inclinar o PNG inteiro produz "asset parado balançando na tela" — rejeitado pelo autor em 09/12/2026. O corpo pode **acompanhar** o golpe de leve (inclinação ≤ `0,12`, deslocamento ≤ `6 px`, sem torção); fluidez de verdade vem de **quadro desenhado**. O smoke test impõe esse teto.
- **Preparação → liberação → congelamento → recuperação.** A biblioteca entrega esses tempos em `act` (`windup`, `hits[].t`, `hits[].freeze`, `recovery`). Toque a animação do personagem `windup` segundos antes do efeito e congele **tudo** por `freeze` no contato.
- Os parâmetros de reação do corpo vivem em `CharacterAnimProfile.move_profiles` (recuo, smear, shudder, ghosts, poeira, `cam_kick`, `zoom_punch`, `hitstop`). **Declarar não basta: o herói precisa consumir.** O `HeroMage` passou semanas com esses dados mortos — ver `_apply_cast_feedback()`.
- Mago recua **contra** o gesto; guerreiro acompanha o golpe. A direção do recuo conta a física da ação.

---

## 4. Coerência de Gameplay com o Visual

O visual precisa dizer a verdade sobre a mecânica. Toda arma/magia declara seu **arquétipo de entrega** em código (`HeroMage.SPELL_DELIVERY`), e o VFX tem que corresponder:

| Arquétipo | O que o jogador vê | Erro que isso evita |
|---|---|---|
| `contact` | Gesto curto, efeito nascendo na mão | "Toque" que atira a 410 px |
| `projectile` | Corpo viajando, com rastro no caminho real | Bola genérica igual para 8 magias |
| `beam` | Feixe instantâneo do comprimento exato do acerto | "Raio" que é um projétil lento |
| `zone` | Marca no chão, antecipação, permanência | Área sem telegrafia |

### 4.1 Um efeito herói por magia

Empilhar efeitos não soma, compete. Cada magia tem **um** efeito que conta a história, e no máximo **um** acento de impacto.

| Proibido | Por quê |
|---|---|
| Efeito `once` grudado em projétil movido pelo motor | O efeito já contém viajar e estourar — roda parado na mão enquanto o projétil de verdade voa. Foi o caso do Míssil Arcano. |
| Carga de energia no instante do disparo | Semanticamente invertida, e com cadência rápida empilha (chegaram a 5,3 orbes sobrepostos). Carga toca no **windup**. |
| Feixe/trail em magia de projétil | A imagem afirma hitscan e o projétil sai depois. |
| Estouro num ponto **previsto** | Explode antes de o projétil chegar, e depois ele explode de novo ao acertar. |
| Dois visuais do mesmo elemento sobrepostos | Toque Gelado tinha três camadas de gelo simultâneas. |

Magias de **projétil não desenham nada no disparo**: quem conta a história é o corpo que voa e o impacto no lugar onde realmente acertou.

> **Regra do 2.5D top-down:** toda conta de alcance/colisão sai de `global_position` (**o chão**). A mão é **origem visual apenas** — ela fica ~46 px acima do solo e, como a altura divide o eixo com a profundidade, medir a partir dela descarta alvos válidos.

---

## 5. Verificação Automática (o que mantém o pilar 3 de pé)

Documento que depende de boa vontade não sobrevive. As faixas da seção 2.2 são verificadas em `scenes/tests/smoke_2d.tscn`:

```powershell
& $godot --headless --path $proj --fixed-fps 60 res://scenes/tests/smoke_2d.tscn -- --qa-save
```

A asserção **`Todos os VFX seguem a linguagem visual única`** varre `assets/vfx/pixelfx/` inteiro e **reprova a build** se qualquer folha sair das faixas. Ela nomeia o arquivo e a métrica violada, então o conserto é direto.

Auditoria avulsa, sem rodar o jogo:

```powershell
python tools/audit_vfx_identity.py
```

**Se você adicionou um efeito e o smoke reprovou, o efeito está errado — não o teste.** Volte para a seção 2.1.
