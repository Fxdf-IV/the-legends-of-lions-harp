# scripts/heroes/hero_azlan.gd
# Herói Azlan — único herói jogável da demo.
# Especialidade: Armas físicas corporais (Melee) e combates ágeis.
# Movimentação top-down em 8 direções + Dash com invulnerabilidade (i-frames) + Ultimate.
class_name HeroAzlan
extends CharacterBody2D

# ─── Configuração Principal do Herói ──────────────────────────────────────────
# Variáveis com @export aparecem no Inspecionador do Godot, permitindo testes
# rápidos de balanceamento sem precisar alterar o código.
@export var move_speed: float = 200.0
@export var dash_speed_multiplier: float = 5.0 # Multiplicador da velocidade base durante o dash

# Constantes de tempo para o sistema de Dash
const DASH_IFRAME_DURATION: float = 0.25 # Duração em segundos do dash e do tempo intocável
const DASH_COOLDOWN: float = 1.0         # Tempo em segundos até poder usar o dash novamente

# Cores usadas para o efeito visual de "fantasma" durante o dash
# DASH_MODULATE: Deixa o sprite super branco (1.6) e um pouco transparente (0.85)
const DASH_MODULATE: Color = Color(1.6, 1.6, 1.6, 0.850)
const NORMAL_MODULATE: Color = Color(1.0, 1.0, 1.0, 1.0) # Cor original

# ─── Maquina de Estados (State Machine) ──────────────────────────────────────
# Controla o que o herói está fazendo no momento para evitar que ele
# corra e faça o dash ao mesmo tempo, por exemplo.
enum HeroState {IDLE, MOVING, DASHING, ATTACKING, DEAD}

var state: HeroState = HeroState.IDLE # Começa parado
var _is_invulnerable: bool = false    # Se true, o herói não toma dano
var _is_ultimate_active: bool = false # Se a ultimate (Shift) está ligada
var _dash_on_cooldown: bool = false   # Controle de recarga do dash

# ─── Referências de Nós (Nodes) da Cena ──────────────────────────────────────
# @onready carrega o nó assim que o jogo inicia, salvando desempenho.
@onready var _sprite: Sprite2D = $body_pivot/Sprite2D
@onready var _hurtbox: Area2D = $Hurtbox # Área que recebe os golpes dos inimigos
# Novos nós do sistema de arsenal
@onready var _body_anim: AnimationPlayer = $BodyAnimPlayer
@onready var _weapon_anim: AnimationPlayer = $WeaponAnimPlayer
@onready var _weapon_sprite: Sprite2D = $body_pivot/weapon_anchor/weapon_sprite
@onready var _combo_system: ComboSystem = $ComboSystem

# ─── Texturas (Imagens) do Herói ──────────────────────────────────────────────
# Permite arrastar imagens diferentes pelo Inspecionador para trocar a arte.
@export var sprite_default: Texture2D  # Imagem normal do Azlan
@export var sprite_ultimate: Texture2D # Imagem do Azlan enfurecido (Raged)

# ─── Funções Principais do Godot (Ciclo de Vida) ─────────────────────────────
func _ready() -> void:
	# _ready é executado 1 vez quando o herói nasce na tela.

	# Escuta sinais globais do jogo
	EventBus.ultimate_activated.connect(_on_ultimate_activated)
	EventBus.ultimate_deactivated.connect(_on_ultimate_deactivated)
	EventBus.weapon_switched.connect(_on_weapon_switched)
	EventBus.apply_movement_impulse.connect(_on_apply_movement_impulse)
	EventBus.weapon_equipped.connect(_on_weapon_equipped)

	# Aplica a imagem inicial se ela foi configurada
	if sprite_default:
		_sprite.texture = sprite_default

	# Registra no grupo para que inimigos possam encontrar o herói
	add_to_group("hero")

	# Coloca o Hurtbox no grupo para que os ataques inimigos saibam o que acertar
	_hurtbox.add_to_group("hurtbox")

	# Inicializa o ComboSystem com referências aos AnimationPlayers
	_combo_system.setup(self, _body_anim, _weapon_anim)

func _unhandled_input(event: InputEvent) -> void:
	# Ataque — botão esquerdo do mouse ou tecla Z
	if event.is_action_pressed("attack"):
		EventBus.emit_signal("attack_requested")
	# Troca de arma por slots 1/2/3
	if event.is_action_pressed("weapon_slot_1"):
		RunData.switch_weapon(0)
	if event.is_action_pressed("weapon_slot_2"):
		RunData.switch_weapon(1)
	if event.is_action_pressed("weapon_slot_3"):
		RunData.switch_weapon(2)

func _input(event: InputEvent) -> void:
	# Detecta o Shift DIRETAMENTE pelo código físico da tecla, sem depender do Input Map.
	# Isso é mais confiável que is_action_just_pressed() para teclas modificadoras como Shift.
	if event is InputEventKey and event.physical_keycode == KEY_SHIFT and event.pressed and not event.echo:
		_is_ultimate_active = not _is_ultimate_active
		print("[Ultimate] detectado via _input | ativo=", _is_ultimate_active)
		if _is_ultimate_active:
			_sprite.texture = sprite_ultimate
			print("[Ultimate] sprite trocado para: ", sprite_ultimate)
		else:
			_sprite.texture = sprite_default
			print("[Ultimate] sprite restaurado para: ", sprite_default)

func _physics_process(delta: float) -> void:
	# Função que roda 60 vezes por segundo, lidando com a física e movimento.
	
	# Dependendo do estado atual, o herói faz coisas diferentes:
	match state:
		HeroState.IDLE, HeroState.MOVING:
			_handle_movement(delta)   # Anda normal
			_handle_dash_input()      # Escuta se apertou Espaço
		HeroState.DASHING:
			move_and_slide()          # No dash, ele só desliza rápido, não obedece direção nova
		HeroState.DEAD:
			pass                      # Se morrer, não faz nada

# ─── Sistemas de Movimento e Dash ────────────────────────────────────────────

func _handle_movement(_delta: float) -> void:
	# Coleta pra onde o jogador quer ir baseando-se no WASD
	var direction: Vector2 = _get_input_direction()
	velocity = direction * move_speed # Applica a velocidade
	
	# Muda o estado dependendo se está andando ou parado
	state = HeroState.MOVING if direction != Vector2.ZERO else HeroState.IDLE
	if direction == Vector2.ZERO:
		velocity = Vector2.ZERO
		
	# Comando fundamental do Godot para CharacterBody2D mover sem atravessar paredes
	move_and_slide()

func _handle_dash_input() -> void:
	# Se apertou a tecla da ação "dash" (atualmente ESPAÇO no Input Map) e recarregou...
	if Input.is_action_just_pressed("dash") and not _dash_on_cooldown:
		_start_dash()

func _start_dash() -> void:
	if state == HeroState.DASHING:
		return
		
	state = HeroState.DASHING
	_dash_on_cooldown = true
	_set_invulnerable(true) # Liga a defesa total (i-frames)
	modulate = DASH_MODULATE # Fica mais brilhante e transparente

	# Layer "fantasma": Joga o herói para a camada invisível 8 da física.
	# Isso faz os inimigos fingirem que ele parou de existir fisicamente,
	# permitindo atravessar multidões.
	collision_layer = 8
	collision_mask = 1 # hero só vê layer 1 (paredes futuras do cenário)

	# Bônus mecânico do GDD: Atributo DEX (Destreza) aumenta a velocidade do dash
	var dex_bonus: float = RunData.get_attribute("DEX") * 0.02
	var dash_dir: Vector2 = _get_input_direction()
	
	# Se apertar dash parado, ele dá o dash pra direita por padrão
	if dash_dir == Vector2.ZERO:
		dash_dir = Vector2.RIGHT

	# Calcula o disparo da velocidade
	velocity = dash_dir * move_speed * dash_speed_multiplier * (1.0 + dex_bonus)

	# Pausa ESTA função por X segundos (a duração do dash), o jogo continua vivo
	await get_tree().create_timer(DASH_IFRAME_DURATION).timeout
	
	# O Tempo do dash acabou: desliga invulnerabilidade e volta cor/física
	_set_invulnerable(false)
	modulate = NORMAL_MODULATE
	collision_layer = 1 # Volta para a layer física normal do herói
	collision_mask = 3  # Volta a bater no cenário (1) e nos inimigos (2)
	state = HeroState.IDLE

	# Pausa de novo para esperar o Cooldown terminar
	await get_tree().create_timer(DASH_COOLDOWN - DASH_IFRAME_DURATION).timeout
	_dash_on_cooldown = false # Dash pronto para uso novamente

# ─── Sistema de Ultimate ─────────────────────────────────────────────────────

func _on_ultimate_activated() -> void:
	# Chamado quando Shift é pressionado e a ult ativa
	_is_ultimate_active = true
	if sprite_ultimate:
		_sprite.texture = sprite_ultimate # Troca o desenho para o "Raged"

func _on_ultimate_deactivated() -> void:
	# Chamado quando a ult é desligada
	_is_ultimate_active = false
	if sprite_default:
		_sprite.texture = sprite_default # Volta ao desenho normal

# ─── Sistemas Extras (Passivas e Combate) ────────────────────────────────────

func _on_weapon_switched(_from_slot: int, _to_slot: int) -> void:
	# Passiva "Maestria de Troca": quando ele troca de arma, o próximo golpe ganha força
	RunData.set_next_attack_flag("guaranteed_crit", true)
	var knockback_bonus: float = RunData.get_attribute("FOR") * 0.05
	RunData.set_next_attack_flag("knockback_multiplier", 1.0 + knockback_bonus)
	# Atualiza visual da arma para o slot recém ativado
	_update_weapon_visual(RunData.get_active_weapon())

func _on_apply_movement_impulse(impulse: Vector2) -> void:
	# Aplica impulso na direção que o herói está olhando (usada pelo thrust da lança, etc.)
	velocity += impulse.rotated(rotation)

func _on_weapon_equipped(slot: int, weapon: WeaponData) -> void:
	# Atualiza o sprite da arma se o slot equipado for o ativo
	if slot == RunData.active_slot:
		_update_weapon_visual(weapon)

func _update_weapon_visual(weapon: WeaponData) -> void:
	# Atualiza o sprite da arma renderizado na mão do herói
	if weapon == null:
		_weapon_sprite.texture = null
		_weapon_sprite.visible = false
		return
	_weapon_sprite.texture = weapon.sprite
	_weapon_sprite.position = weapon.hand_offset
	_weapon_sprite.visible = weapon.sprite != null
	print("[HeroAzlan] Arma visual atualizada: '%s'" % weapon.weapon_name)

func take_damage(amount: int, source: Node = null) -> void:
	# Inimigos chamam essa função quando tocam o herói
	if _is_invulnerable:
		return # Se estiver no meio do dash, ignora o dano completamente
		
	# Se não estiver no dash, grita pro sistema global: "Fui atingido!"
	EventBus.emit_signal("hero_damaged", amount, source)

# ─── Utilitários Auxiliares ──────────────────────────────────────────────────

func _set_invulnerable(value: bool) -> void:
	# Liga e desliga a invulnerabilidade e avisa a caixa de colisão do corpo
	_is_invulnerable = value
	# set_deferred evita bugs críticos do motor físico ao desligar áreas no meio da tela
	_hurtbox.set_deferred("monitorable", not value)

func _get_input_direction() -> Vector2:
	# Retorna um vetor limpo (ex: [1, 0] para direita) baseado nas setas/WASD
	return Input.get_vector("move_left", "move_right", "move_up", "move_down").normalized()
