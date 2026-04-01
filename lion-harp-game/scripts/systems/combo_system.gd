# scripts/systems/combo_system.gd
# Gerencia a execução dos combos da arma ativa.
# É um Node filho do herói, configurado via setup() após o _ready.
# Escuta EventBus.attack_requested e EventBus.weapon_switched.
class_name ComboSystem
extends Node

# ─── Configuração ────────────────────────────────────────────────────────────
# Janela em segundos para o jogador continuar o combo após um movimento
const COMBO_WINDOW: float = 0.8

# ─── Estado interno ───────────────────────────────────────────────────────────
var _combo_index: int = 0          # Qual movimento do combo será executado a seguir
var _is_attacking: bool = false    # Bloqueia novos ataques enquanto true
var _combo_reset_timer: float = 0.0 # Conta o tempo desde o último ataque para resetar

# ─── Referências (injetadas via setup()) ─────────────────────────────────────
var _body_anim: AnimationPlayer = null
var _weapon_anim: AnimationPlayer = null
var _hero: CharacterBody2D = null

# ─── Inicialização ───────────────────────────────────────────────────────────

func setup(hero: CharacterBody2D, body_anim: AnimationPlayer, weapon_anim: AnimationPlayer) -> void:
	# Chamado pelo herói após o _ready, quando todos os nós já existem
	_hero = hero
	_body_anim = body_anim
	_weapon_anim = weapon_anim
	print("[ComboSystem] Setup concluído")

func _ready() -> void:
	# Conecta os signals do EventBus ao receber o sinal de ataque e de troca
	EventBus.attack_requested.connect(request_attack)
	EventBus.weapon_switched.connect(_on_weapon_switched)

# ─── Loop principal ───────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	# Se não está atacando, conta o tempo para resetar o combo
	if not _is_attacking and _combo_reset_timer > 0.0:
		_combo_reset_timer -= delta
		if _combo_reset_timer <= 0.0:
			_combo_index = 0
			print("[ComboSystem] Combo resetado (timeout)")

# ─── API Pública ─────────────────────────────────────────────────────────────

func request_attack() -> void:
	# Busca a arma ativa do RunData
	var weapon: WeaponData = RunData.get_active_weapon()
	if weapon == null:
		print("[ComboSystem] Sem arma equipada no slot ativo")
		return
	if weapon.combo_moves.is_empty():
		print("[ComboSystem] Arma '%s' não tem combo_moves" % weapon.weapon_name)
		return
	if _is_attacking:
		# TODO: implementar cancel window (can_cancel_after_frame) no futuro
		return

	# Cicla de volta ao início se chegou ao fim do combo
	if _combo_index >= weapon.combo_moves.size():
		_combo_index = 0

	var move: ComboMove = weapon.combo_moves[_combo_index]
	print("[ComboSystem] Executando move %d da arma '%s'" % [_combo_index, weapon.weapon_name])
	_combo_index += 1
	_execute_move(move)

# ─── Execução de movimento ───────────────────────────────────────────────────

func _execute_move(move: ComboMove) -> void:
	_is_attacking = true
	_combo_reset_timer = COMBO_WINDOW

	# TODO: _apply_direction_to_animations() — flip/rotação baseado na direção do herói

	# Toca as animações de corpo e arma nos seus AnimationPlayers separados
	if _body_anim != null and _body_anim.has_animation(move.body_animation):
		_body_anim.play(move.body_animation)
	else:
		print("[ComboSystem] Animação de corpo '%s' não encontrada (pulando)" % move.body_animation)

	if _weapon_anim != null and _weapon_anim.has_animation(move.weapon_animation):
		_weapon_anim.play(move.weapon_animation)
	else:
		print("[ComboSystem] Animação de arma '%s' não encontrada (pulando)" % move.weapon_animation)

	# Aplica impulso de movimento ao herói (ex: avanço no thrust)
	if move.movement_impulse != Vector2.ZERO:
		EventBus.emit_signal("apply_movement_impulse", move.movement_impulse)

	# Aguarda o frame exato do dano (damage_frame / 60fps)
	var frame_time: float = move.damage_frame / 60.0
	await get_tree().create_timer(frame_time).timeout

	# Emite o sinal de dano — os inimigos escutam isso
	EventBus.emit_signal("combo_hit", move, _combo_index - 1)
	print("[ComboSystem] combo_hit emitido | move_index=%d | damage_multiplier=%.2f" % [_combo_index - 1, move.damage_multiplier])

	# Aguarda o restante da duração do movimento
	var remaining: float = move.duration - frame_time
	if remaining > 0.0:
		await get_tree().create_timer(remaining).timeout

	_is_attacking = false
	EventBus.emit_signal("combo_finished")
	print("[ComboSystem] combo_finished")

# ─── Listeners de EventBus ───────────────────────────────────────────────────

func _on_weapon_switched(_from: int, _to: int) -> void:
	# Troca de arma sempre reseta o combo para o início
	_combo_index = 0
	_is_attacking = false
	_combo_reset_timer = 0.0
	print("[ComboSystem] Arma trocada — combo resetado para índice 0")
