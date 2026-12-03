# Guia Oficial de Animação 2D / 2.5D — *The Legends of Lion's Harp*

Este documento define o padrão técnico e artístico usado como base para todos os **heróis jogáveis**, **inimigos** e **chefes** no protótipo 2D em Godot 4.6.1.

---

## 1. Arquitetura do Sistema

| Camada | Arquivo | Papel |
|---|---|---|
| Dados & Perfil | `lion-harp-game/scripts/animation/character_anim_profile.gd` (`CharacterAnimProfile`) | Recurso configurável com escala, sombra, curvas de locomoção, histerese de direção, constantes da mola amortecida, `impact_frames` e `move_profiles`. |
| Rig Unificado | `lion-harp-game/scripts/animation/character_rig_2d.gd` (`CharacterRig2D`) | Nó reutilizável que cria `shadow`, `body_pivot`, `AnimatedSprite2D` e `ShaderMaterial`. Gerencia âncoras por frame, direção 2.5D, molas, `shudder`, `smear`, `ghosts`, `sway` e morte. |
| Shader de Entidade | `lion-harp-game/assets/shaders/entity_fx.gdshader` | Contorno 8-direções com clamp de UV (`frame_uv_bounds`), motion smear direcional (`smear_vec`), micro-sway orgânico acima da cintura (`sway_amount`), rim light, flash e dissolve. |
| Manifesto de Âncoras | `anim_anchors.json` (por personagem) | Posição exata do centro do corpo (`ax`), sola dos pés (`ay`) e ponta da arma/garra (`tip`) por quadro, gerada por `tools/normalize_spritesheets.py` para evitar "saltos" e ancorar VFX na ponta da lâmina. |
| Combate Temporal | `lion-harp-game/scripts/systems/combo_system.gd` (`ComboSystem`) | Execução determinística por frame com janela de cancelamento (`can_cancel_after_frame`), buffer de input e sincronia exata `get_move_progress()`. |

---

## 2. Padrão de Pastas e Spritesheets

Para um novo personagem jogável (`assets/sprites/game2d/<personagem>/`) ou inimigo multi-frame:

```text
assets/sprites/game2d/<personagem>/
├── anim_anchors.json
├── walk_{down,up,side}.png
├── attack_{down,up,side}.png
└── <kit_ou_arma>/
    ├── walk_{down,up,side}.png
    ├── attack_{down,up,side}.png
    └── atk_<golpe>_{down,up,side}.png
```

### Convenções de Folhas
- **Colunas:** 4 quadros horizontais por padrão (`default_cols = 4`; ou 6/8+ frames ajustando `cols` no `CharacterAnimProfile` ou em `add_single_anim`). Folhas de pose estática (`*idle*` estreito) usam `1` coluna.
- **Direções (`direction_mode`):**
  - `"3dir_25d"`: `down`, `up`, `side` (com `flip_h` automático para esquerda e opção de espelhamento vertical durante mira livre).
  - `"1dir_flip"`: sprite frontal/lateral único espelhado horizontalmente (padrão atual de inimigos simples até ganharem spritesheets completos).
- **Fundo e limpeza:** fundo 100% transparente (RGBA), sem halos de chromakey.

---

## 3. Pipeline de Normalização e Âncoras

Sempre que adicionar ou editar spritesheets de um personagem, execute:

```powershell
python tools/normalize_spritesheets.py lion-harp-game/assets/sprites/game2d/<personagem>
```

O script executa automaticamente:
1. Remoção/neutralização de halos magenta residuais próximos à transparência.
2. Cálculo da sola dos pés (`ay`), do centro horizontal do tronco (`ax`) usando ponderação quadrática por densidade vertical (**imune a espadas, lanças ou machados estendidos**) e da ponta real da arma (`tip: [tx, ty]`) nas folhas de ataque.
3. **Sweet Spot de VFX por Geometria de Hitbox (`SlashFX` + `HeroAzlan._sweet_spot_fx_pos`):**
   - **Cortes em Arco (`enemies_in_arc`):** efeito nasce no centro de rotação/zona frontal da hitbox (ex.: `sword-slash` com pivô no centro do arco `Vector2(36, 54)` no ombro, ou `uppercut`/`heavy-cleave`/`claw-swipe` à frente do corpo), varrendo exatamente o `weapon.reach`.
   - **Estocadas Lineares (`enemies_in_line`):** efeito nasce na guarda/mão na altura real `tip.y` da lâmina e termina na borda da hitbox (`length`), envolvendo a lâmina inteira.
   - **Slams no Chão & Giro 360°:** Slams ancoram direto no `get_weapon_tip_local()` onde a arma/garra bate no chão (`ground-slam` + `heavy-cleave`/`hammer-smash`); giros 360° ancoram no centro do tronco (`Vector2(0, -56)`).

Após gerar ou editar assets ou novos `class_name`, reimporte no Godot:
```powershell
& "C:\Program Files\Godot_v4.6.1.exe\Godot_v4.6.1-stable_win64_console.exe" --headless --path lion-harp-game --import
```

---

## 4. Calibração de Game Feel (Padrão Híbrido)

Use `move_profiles` em `CharacterAnimProfile` e os campos de `ComboMove` (`.tres`) seguindo a tabela de referência de Azlan:

| Arquétipo | `windup_pow` | `hold_ratio` | `can_cancel_after_frame` | `smear_px` / `smear_dur` | `shudder` | `hitstop` | `cam_kick` |
|---|---|---|---|---|---|---|---|
| **Ágil** (Espada, Lança leve, Garras) | `1.35 – 1.70` | `0.28 – 0.40` | Logo após `damage_frame` (+4 a +8 f) | `15 – 22 px` / `0.065 – 0.095s` | `0 – 2.1` | `0 – 0.030s` | `2.0 – 3.4` |
| **Avanço / Finalizador Ágil** | `1.70 – 1.90` | `0.40 – 0.46` | Médio (+11 a +14 f) | `22 – 28 px` / `0.095 – 0.11s` | `2.0 – 3.8` | `0.028 – 0.048s` | `3.4 – 5.0` |
| **Pesado & Cadenciado** (Machado, Martelo) | `2.10 – 2.45` | `0.42 – 0.52` | Tardio (+12 a +20 f) | `24 – 30 px` / `0.11 – 0.125s` | `2.8 – 3.6` | `0.032 – 0.045s` | `3.8 – 4.8` |

### Dicas de Fluidez
- **`IMPACT_FRAME`:** sempre conferir visualmente qual índice (`0..N-1`) da folha é o quadro de extensão máxima/contato. O `CharacterRig2D` segura os quadros anteriores por `pow(q, windup_pow)` e crava o quadro de impacto no instante exato de `ComboSystem.move_hit`.
- **Inimigos:** diferenciar arquétipos via `CharacterAnimProfile` (ex.: `runner` com `walk_bob_amp = 4.2` e mola rígida `300.0`; `ranged` com antecipação visível antes do disparo; `elite`/`boss` com mola mais pesada `210.0` e contorno 8-dir).

---

## 5. Snippet de Integração para Novos Personagens / Inimigos

```gdscript
var profile := CharacterAnimProfile.new()
profile.sprite_scale = 0.5
profile.anchors_path = "res://assets/sprites/game2d/novo_heroi/anim_anchors.json"
profile.impact_frames = {"atk_h": 1, "atk_heavy": 2}

var rig := CharacterRig2D.new()
add_child(rig)
rig.setup(profile)
rig.add_sheet_set("", "res://assets/sprites/game2d/novo_heroi/", 10.5, 10.0, fallback_tex)
rig.step_triggered.connect(func(_step):
	EnvUtil.make_dust_burst(get_parent(), global_position, -velocity, profile.step_dust_color, 3)
)

# No _process(delta):
rig.update_direction(aim_vec, true, is_attacking)
rig.set_locomotion("walk_" + rig.facing_dir, 1.0, moving, false, velocity, move_speed)
rig.tick(delta, moving, is_attacking, Vector2.ONE, Color.WHITE, 0.0, Color.WHITE, Color(1, 1, 1, 0))
```
