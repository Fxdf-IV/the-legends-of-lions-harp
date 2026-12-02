# scripts/test_scene.gd
# Bancada legada: a arena de teste foi substituída pela dungeon completa.
# Abrir esta cena (F6) leva direto a uma run.
extends Node


func _ready() -> void:
	GameManager.goto_dungeon()
