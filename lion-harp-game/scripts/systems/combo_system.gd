# scripts/systems/combo_system.gd
# Executa os combos da arma ativa com identidade por execução:
# trocar de arma, dar dash ou morrer cancela golpes pendentes (nenhum hit tardio).
# A arma e o índice são capturados no início do golpe; o herói resolve a geometria do acerto.
class_name ComboSystem
extends Node

signal move_started(move: ComboMove, weapon: WeaponData, index: int, duration: float)
signal move_hit(move: ComboMove, weapon: WeaponData, index: int)
signal move_finished()

const COMBO_WINDOW: float = 0.8   # segundos para continuar o combo após um golpe
const FRAME_RATE: float = 60.0     # referência autoral dos ComboMove (frames → segundos)

var _combo_index: int = 0
var _is_attacking: bool = false
var _combo_reset_timer: float = 0.0
var _exec_id: int = 0
var _buffered: bool = false
var _buffer_weapon: WeaponData = null
var _buffer_speed: float = 1.0


func _process(delta: float) -> void:
	if not _is_attacking and _combo_reset_timer > 0.0:
		_combo_reset_timer -= delta
		if _combo_reset_timer <= 0.0:
			_combo_index = 0


func is_attacking() -> bool:
	return _is_attacking


func request_attack(weapon: WeaponData, speed_mult: float = 1.0) -> bool:
	if weapon == null or weapon.combo_moves.is_empty():
		return false
	if _is_attacking:
		# Buffer de entrada: o próximo golpe sai assim que o atual termina
		_buffered = true
		_buffer_weapon = weapon
		_buffer_speed = speed_mult
		return false
	if _combo_index >= weapon.combo_moves.size():
		_combo_index = 0
	var move: ComboMove = weapon.combo_moves[_combo_index]
	var index: int = _combo_index
	_combo_index += 1
	_execute_move(move, weapon, index, maxf(0.2, speed_mult))
	return true


func cancel(reset_combo: bool = true) -> void:
	_exec_id += 1
	_is_attacking = false
	_buffered = false
	if reset_combo:
		_combo_index = 0
		_combo_reset_timer = 0.0


func _execute_move(move: ComboMove, weapon: WeaponData, index: int, speed_mult: float) -> void:
	_exec_id += 1
	var my_id: int = _exec_id
	_is_attacking = true
	_combo_reset_timer = COMBO_WINDOW
	var duration: float = move.duration / speed_mult
	var hit_time: float = minf((move.damage_frame / FRAME_RATE) / speed_mult, duration)
	move_started.emit(move, weapon, index, duration)

	# Timers respeitam a pausa (process_always = false)
	await get_tree().create_timer(hit_time, false).timeout
	if my_id != _exec_id:
		return
	move_hit.emit(move, weapon, index)
	EventBus.emit_signal("combo_hit", move, index)

	var remaining: float = duration - hit_time
	if remaining > 0.0:
		await get_tree().create_timer(remaining, false).timeout
		if my_id != _exec_id:
			return
	_is_attacking = false
	move_finished.emit()
	EventBus.emit_signal("combo_finished")
	if _buffered:
		_buffered = false
		request_attack(_buffer_weapon, _buffer_speed)
