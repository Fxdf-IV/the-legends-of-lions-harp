# scripts/systems/combo_system.gd
# Executa os combos da arma ativa de forma determinística em _process(delta):
# trocar de arma, dar dash ou morrer cancela golpes pendentes (nenhum hit tardio).
# Suporta buffer de entrada e cancelamento antecipado via ComboMove.can_cancel_after_frame.
class_name ComboSystem
extends Node

signal move_started(move: ComboMove, weapon: WeaponData, index: int, duration: float)
signal move_hit(move: ComboMove, weapon: WeaponData, index: int)
signal move_finished()

const COMBO_WINDOW: float = 0.8   # segundos para continuar o combo após um golpe
const FRAME_RATE: float = 60.0    # referência autoral dos ComboMove (frames → segundos)

var _combo_index: int = 0
var _is_attacking: bool = false
var _combo_reset_timer: float = 0.0
var _exec_id: int = 0
var _buffered: bool = false
var _buffer_weapon: WeaponData = null
var _buffer_speed: float = 1.0

var _current_move: ComboMove = null
var _current_weapon: WeaponData = null
var _current_index: int = 0
var _elapsed: float = 0.0
var _duration: float = 0.0
var _hit_time: float = 0.0
var _cancel_time: float = 0.0
var _hit_emitted: bool = false


func _process(delta: float) -> void:
	if _is_attacking:
		var my_id: int = _exec_id
		_elapsed += delta
		if not _hit_emitted and _elapsed >= _hit_time:
			_hit_emitted = true
			move_hit.emit(_current_move, _current_weapon, _current_index)
			EventBus.emit_signal("combo_hit", _current_move, _current_index)
			if my_id != _exec_id:
				return
		if _hit_emitted and _buffered and _elapsed >= _cancel_time:
			_finish_and_chain()
			return
		if _elapsed >= _duration:
			_is_attacking = false
			_current_move = null
			_current_weapon = null
			move_finished.emit()
			EventBus.emit_signal("combo_finished")
			if my_id == _exec_id and _buffered:
				var bw: WeaponData = _buffer_weapon
				var bs: float = _buffer_speed
				_buffered = false
				request_attack(bw, bs)
		return

	if _combo_reset_timer > 0.0:
		_combo_reset_timer -= delta
		if _combo_reset_timer <= 0.0:
			_combo_index = 0


func is_attacking() -> bool:
	return _is_attacking


func can_cancel() -> bool:
	return _is_attacking and _hit_emitted and _elapsed >= _cancel_time


func get_move_progress() -> float:
	if not _is_attacking or _duration <= 0.0:
		return 0.0
	return clampf(_elapsed / _duration, 0.0, 1.0)


func get_hit_frac() -> float:
	if _duration <= 0.0:
		return 0.5
	return clampf(_hit_time / _duration, 0.08, 0.92)


func get_current_move() -> ComboMove:
	return _current_move


func request_attack(weapon: WeaponData, speed_mult: float = 1.0) -> bool:
	if weapon == null or weapon.combo_moves.is_empty():
		return false
	if _is_attacking:
		_buffered = true
		_buffer_weapon = weapon
		_buffer_speed = speed_mult
		if can_cancel():
			_finish_and_chain()
			return true
		return false
	if _combo_index >= weapon.combo_moves.size():
		_combo_index = 0
	var move: ComboMove = weapon.combo_moves[_combo_index]
	var index: int = _combo_index
	_combo_index += 1
	_start_move(move, weapon, index, maxf(0.2, speed_mult))
	return true


func cancel(reset_combo: bool = true) -> void:
	_exec_id += 1
	_is_attacking = false
	_buffered = false
	_buffer_weapon = null
	_current_move = null
	_current_weapon = null
	_elapsed = 0.0
	_hit_emitted = false
	if reset_combo:
		_combo_index = 0
		_combo_reset_timer = 0.0


func _start_move(move: ComboMove, weapon: WeaponData, index: int, speed_mult: float) -> void:
	_exec_id += 1
	_is_attacking = true
	_current_move = move
	_current_weapon = weapon
	_current_index = index
	_elapsed = 0.0
	_hit_emitted = false
	_combo_reset_timer = COMBO_WINDOW
	_duration = maxf(0.06, move.duration / speed_mult)
	_hit_time = clampf((move.damage_frame / FRAME_RATE) / speed_mult, 0.02, _duration)
	var raw_cancel: float = (move.can_cancel_after_frame / FRAME_RATE) / speed_mult if move.can_cancel_after_frame > 0 else _duration
	_cancel_time = clampf(raw_cancel, _hit_time + 0.02, _duration)
	move_started.emit(move, weapon, index, _duration)


func _finish_and_chain() -> void:
	var my_id: int = _exec_id
	var bw: WeaponData = _buffer_weapon
	var bs: float = _buffer_speed
	_buffered = false
	_buffer_weapon = null
	_is_attacking = false
	_current_move = null
	_current_weapon = null
	move_finished.emit()
	EventBus.emit_signal("combo_finished")
	if my_id == _exec_id and bw != null:
		request_attack(bw, bs)
