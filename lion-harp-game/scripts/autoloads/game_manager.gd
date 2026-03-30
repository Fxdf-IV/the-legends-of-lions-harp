# scripts/autoloads/game_manager.gd
# Gerencia o estado geral da run (rodando, pausada, encerrada).
# É o único lugar que sabe SE o jogo está em andamento.
extends Node

# ─── Enum de Estado ──────────────────────────────────────────────────────────
enum GameState {
	MENU,
	PLAYING,
	PAUSED,
	GAME_OVER,
	VICTORY
}

# ─── Estado ──────────────────────────────────────────────────────────────────
var state: GameState = GameState.MENU

# ─── Godot ───────────────────────────────────────────────────────────────────
func _ready() -> void:
	pass

# ─── API Pública ─────────────────────────────────────────────────────────────
func start_run() -> void:
	state = GameState.PLAYING
	EventBus.emit_signal("run_started")

func pause_game() -> void:
	if state != GameState.PLAYING:
		return
	state = GameState.PAUSED
	get_tree().paused = true

func resume_game() -> void:
	if state != GameState.PAUSED:
		return
	state = GameState.PLAYING
	get_tree().paused = false

func end_run(victory: bool) -> void:
	state = GameState.VICTORY if victory else GameState.GAME_OVER
	EventBus.emit_signal("run_ended", victory)

func is_playing() -> bool:
	return state == GameState.PLAYING
