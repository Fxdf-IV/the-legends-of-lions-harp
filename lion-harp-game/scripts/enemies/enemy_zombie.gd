# scripts/enemies/enemy_zombie.gd
# Inimigo Zumbi — lógica básica de movimentação e detecção de dano.
# Persegue o jogador em linha reta. Ao tocar no Hurtbox do herói, emite signal de dano.
class_name EnemyZombie
extends CharacterBody2D

# ─── Configuração ────────────────────────────────────────────────────────────
@export var move_speed: float = 80.0

# ─── Estado ──────────────────────────────────────────────────────────────────
# Referência ao alvo cacheada no _ready — NUNCA buscar em _process
var _target: CharacterBody2D = null

# ─── Nós ─────────────────────────────────────────────────────────────────────
@onready var _hitbox: Area2D = $Hitbox

# ─── Godot ───────────────────────────────────────────────────────────────────
func _ready() -> void:
	# Registra no grupo para que a TestScene injete o alvo sem depender de get_node
	add_to_group("enemy")
	# Conecta o sinal da Hitbox para detectar quando encosta no Hurtbox do herói
	_hitbox.area_entered.connect(_on_hitbox_area_entered)

func _physics_process(_delta: float) -> void:
	if _target == null:
		return
	# Perseguição direta — sem pathfinding por enquanto (placeholder para NavigationAgent2D)
	var direction: Vector2 = (_target.global_position - global_position).normalized()
	velocity = direction * move_speed
	move_and_slide()

# ─── API Pública ─────────────────────────────────────────────────────────────
# Chamado pela TestScene para injetar o alvo — sem dependência direta de grupo/get_node
func set_target(target: CharacterBody2D) -> void:
	_target = target

# ─── Colisão com Hurtbox do Herói ────────────────────────────────────────────
# Só detona se a área que entrou for o Hurtbox (group "hurtbox")
func _on_hitbox_area_entered(area: Area2D) -> void:
	if area.is_in_group("hurtbox"):
		# Notifica o herói via método público — evita acesso direto a internals
		var hero = area.get_parent()
		if hero.has_method("take_damage"):
			hero.take_damage(1, self)
