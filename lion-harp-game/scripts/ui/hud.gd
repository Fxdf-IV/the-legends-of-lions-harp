# scripts/ui/hud.gd
# HUD da dungeon: vida, XP, relógio, arsenal com infusões, habilidades, chefe e dicas.
# Lê o estado a cada frame (RunData + herói); as teclas exibidas vêm do Input Map real.
class_name GameHUD
extends CanvasLayer

var hero: HeroAzlan = null
var dungeon: Node = null

var _hp_bar: ProgressBar
var _hp_label: Label
var _xp_bar: ProgressBar
var _level_label: Label
var _timer_label: Label
var _timer_sub: Label
var _gold_label: Label
var _kills_label: Label
var _slots: Array = []
var _dash_bar: ProgressBar
var _active_bar: ProgressBar
var _ult_bar: ProgressBar
var _ult_label: Label
var _plasma_label: Label
var _boss_box: VBoxContainer
var _boss_bar: ProgressBar
var _boss_name: Label
var _hint_label: Label
var _hint_time: float = 0.0
var _prompt_label: Label
var _vignette: ColorRect
var _vignette_mat: ShaderMaterial
var _boss: Node = null


func _ready() -> void:
	layer = 10
	_build()
	EventBus.hint_requested.connect(show_hint)
	EventBus.hero_damaged.connect(_on_hero_damaged)
	EventBus.boss_spawned.connect(_on_boss_spawned)


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Vinheta de dano (shader existente do projeto)
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader: Shader = load("res://assets/shaders/damage_vignette.gdshader")
	if shader != null:
		_vignette_mat = ShaderMaterial.new()
		_vignette_mat.shader = shader
		_vignette_mat.set_shader_parameter("intensity", 0.0)
		_vignette.material = _vignette_mat
	else:
		_vignette.color = Color(0, 0, 0, 0)
	root.add_child(_vignette)

	# XP no topo
	_xp_bar = UIKit.bar(Color(0.35, 0.75, 1.0), Vector2(0, 10))
	_xp_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_xp_bar.offset_bottom = 10
	root.add_child(_xp_bar)

	# Vida (canto superior esquerdo)
	var hp_panel := UIKit.panel(Color(0.08, 0.06, 0.06, 0.8))
	hp_panel.position = Vector2(16, 22)
	root.add_child(hp_panel)
	var hp_vb := VBoxContainer.new()
	hp_panel.add_child(hp_vb)
	var row := HBoxContainer.new()
	hp_vb.add_child(row)
	_level_label = UIKit.label("Nv 1", 20, UIKit.C_GOLD)
	row.add_child(_level_label)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(12, 0)
	row.add_child(spacer)
	_hp_label = UIKit.label("HP 100/100", 18)
	row.add_child(_hp_label)
	_hp_bar = UIKit.bar(Color(0.82, 0.18, 0.18), Vector2(280, 18))
	hp_vb.add_child(_hp_bar)

	# Relógio (centro superior)
	var tbox := VBoxContainer.new()
	_place(tbox, Control.PRESET_CENTER_TOP, Vector2(-160, 18))
	tbox.custom_minimum_size = Vector2(320, 0)
	root.add_child(tbox)
	_timer_label = UIKit.label("00:00", 34, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 6)
	tbox.add_child(_timer_label)
	_timer_sub = UIKit.label("", 15, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	tbox.add_child(_timer_sub)
	_boss_box = VBoxContainer.new()
	_boss_box.visible = false
	tbox.add_child(_boss_box)
	_boss_name = UIKit.label("ZUMBI ELITE", 16, Color(0.9, 0.6, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_boss_box.add_child(_boss_name)
	_boss_bar = UIKit.bar(Color(0.6, 0.2, 0.75), Vector2(320, 14))
	_boss_box.add_child(_boss_bar)

	# Recursos (canto superior direito)
	var res_panel := UIKit.panel(Color(0.08, 0.06, 0.06, 0.8))
	_place(res_panel, Control.PRESET_TOP_RIGHT, Vector2(-190, 22))
	res_panel.custom_minimum_size = Vector2(170, 0)
	root.add_child(res_panel)
	var res_vb := VBoxContainer.new()
	res_panel.add_child(res_vb)
	_gold_label = UIKit.label("Ouro 0", 18, UIKit.C_GOLD)
	res_vb.add_child(_gold_label)
	_kills_label = UIKit.label("Abates 0", 16, UIKit.C_MUTED)
	res_vb.add_child(_kills_label)

	# Arsenal (inferior central)
	var slots_box := HBoxContainer.new()
	slots_box.add_theme_constant_override("separation", 10)
	_place(slots_box, Control.PRESET_CENTER_BOTTOM, Vector2(-250, -92))
	root.add_child(slots_box)
	for i in range(RunData.MAX_WEAPON_SLOTS):
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(160, 70)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		p.add_child(vb)
		var key := UIKit.label("[%d]" % (i + 1), 13, UIKit.C_MUTED)
		var nm := UIKit.label("—", 17)
		var inf := UIKit.label("", 14)
		vb.add_child(key)
		vb.add_child(nm)
		vb.add_child(inf)
		slots_box.add_child(p)
		_slots.append({"panel": p, "name": nm, "inf": inf})
	_plasma_label = UIKit.label("◆ PLASMA ATIVO — Fogo marca · Raio detona", 16, RunData.ELEMENT_COLORS["plasma"], HORIZONTAL_ALIGNMENT_CENTER)
	_place(_plasma_label, Control.PRESET_CENTER_BOTTOM, Vector2(-250, -122))
	_plasma_label.custom_minimum_size = Vector2(500, 0)
	_plasma_label.visible = false
	root.add_child(_plasma_label)

	# Habilidades (inferior esquerdo)
	var ab_panel := UIKit.panel(Color(0.08, 0.06, 0.06, 0.8))
	_place(ab_panel, Control.PRESET_BOTTOM_LEFT, Vector2(16, -150))
	root.add_child(ab_panel)
	var ab_vb := VBoxContainer.new()
	ab_vb.add_theme_constant_override("separation", 4)
	ab_panel.add_child(ab_vb)
	_dash_bar = _ability_row(ab_vb, "Passo do Predador  [%s]" % GameManager.describe_action("dash"), Color(0.95, 0.8, 0.5))
	_active_bar = _ability_row(ab_vb, "Ponteiro de Ferro  [%s]" % GameManager.describe_action("active_skill"), Color(1.0, 0.5, 0.35))
	_ult_label = UIKit.label("Desafiando a Morte  [%s]" % GameManager.describe_action("ultimate"), 14, UIKit.C_TEXT)
	ab_vb.add_child(_ult_label)
	_ult_bar = UIKit.bar(Color(0.9, 0.3, 0.2), Vector2(230, 10))
	ab_vb.add_child(_ult_bar)

	# Dica e prompt de interação
	_hint_label = UIKit.label("", 20, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 6)
	_place(_hint_label, Control.PRESET_CENTER_BOTTOM, Vector2(-450, -200))
	_hint_label.custom_minimum_size = Vector2(900, 0)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_hint_label)
	_prompt_label = UIKit.label("", 20, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6)
	_place(_prompt_label, Control.PRESET_CENTER, Vector2(-250, 70))
	_prompt_label.custom_minimum_size = Vector2(500, 0)
	root.add_child(_prompt_label)


func _place(c: Control, preset: Control.LayoutPreset, offset: Vector2) -> void:
	# Ancora o controle e posiciona seu canto superior esquerdo em (âncora + offset)
	c.set_anchors_preset(preset)
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x
	c.offset_bottom = offset.y
	c.grow_horizontal = Control.GROW_DIRECTION_END
	c.grow_vertical = Control.GROW_DIRECTION_END


func _ability_row(parent: Control, text: String, color: Color) -> ProgressBar:
	parent.add_child(UIKit.label(text, 14, UIKit.C_TEXT))
	var b := UIKit.bar(color, Vector2(230, 8))
	parent.add_child(b)
	return b


func _process(delta: float) -> void:
	# HP / XP / nível
	_hp_bar.value = clampf(RunData.hp / maxf(1.0, RunData.max_hp), 0.0, 1.0)
	_hp_label.text = "HP %d/%d" % [int(ceil(maxf(RunData.hp, 0.0))), RunData.max_hp]
	_xp_bar.value = float(RunData.current_xp) / maxf(1.0, RunData.xp_to_next_level)
	_level_label.text = "Nv %d" % RunData.current_level
	_gold_label.text = "Ouro %d" % RunData.gold
	_kills_label.text = "Abates %d" % RunData.kills

	# Relógio
	_timer_label.text = UIKit.format_time(RunData.run_time)
	if dungeon != null:
		var boss_t: float = float(dungeon.get("boss_time"))
		if _boss != null and is_instance_valid(_boss) and not _boss.dead:
			_timer_sub.text = "Derrote o Zumbi Elite"
			_boss_box.visible = true
			_boss_bar.value = clampf(_boss.hp / _boss.max_hp, 0.0, 1.0)
			_boss_name.text = "ZUMBI ELITE" + ("  · FÚRIA" if _boss.enraged else "")
		else:
			_boss_box.visible = false
			if RunData.boss_defeated:
				_timer_sub.text = "Chefe derrotado!"
			else:
				_timer_sub.text = "Chefe em %s" % UIKit.format_time(maxf(0.0, boss_t - RunData.run_time))

	# Arsenal
	for i in range(_slots.size()):
		var s: Dictionary = _slots[i]
		var w: WeaponData = RunData.get_weapon(i)
		var active: bool = i == RunData.active_slot and w != null
		if s.get("active", -1) != int(active):
			s["active"] = int(active)
			var border: Color = UIKit.C_GOLD if active else Color(0.35, 0.28, 0.22)
			var bg: Color = Color(0.2, 0.14, 0.1, 0.92) if active else Color(0.08, 0.06, 0.06, 0.8)
			s["panel"].add_theme_stylebox_override("panel", UIKit.style_box(bg, border, 3 if active else 2, 6, 8))
		s["name"].text = w.weapon_name if w != null else "— vazio —"
		s["name"].add_theme_color_override("font_color", UIKit.C_TEXT if w != null else UIKit.C_MUTED)
		var inf: Dictionary = RunData.get_infusion(i)
		if inf.is_empty():
			s["inf"].text = ""
		else:
			var lv: int = int(inf["level"])
			s["inf"].text = "%s %s" % [RunData.ELEMENT_NAMES[inf["element"]], ["", "I", "II", "III"][lv]]
			s["inf"].add_theme_color_override("font_color", RunData.ELEMENT_COLORS[inf["element"]])
	_plasma_label.visible = RunData.plasma_active

	# Habilidades
	if hero != null and is_instance_valid(hero):
		_dash_bar.value = 1.0 - hero.dash_cd / maxf(0.01, hero.get_dash_cooldown_max())
		_active_bar.value = 1.0 - hero.active_cd / maxf(0.01, hero.get_active_cooldown_max())
		if hero.is_ultimate_active():
			_ult_bar.value = hero.get_ult_time_left() / HeroAzlan.ULT_DURATION
			UIKit.set_bar_color(_ult_bar, Color(1.0, 0.85, 0.3))
			_ult_label.text = "DESAFIANDO A MORTE  %.1fs" % hero.get_ult_time_left()
		else:
			_ult_bar.value = RunData.ultimate_charge / 100.0
			var is_ready: bool = RunData.ultimate_charge >= 100.0
			UIKit.set_bar_color(_ult_bar, Color(1.0, 0.55, 0.2) if is_ready else Color(0.9, 0.3, 0.2))
			_ult_label.text = "Desafiando a Morte  [%s]%s" % [GameManager.describe_action("ultimate"), "  PRONTA!" if is_ready else ""]
		if hero.current_interactable != null and is_instance_valid(hero.current_interactable):
			_prompt_label.text = "[%s] %s" % [GameManager.describe_action("interact"), hero.current_interactable.get_prompt()]
		else:
			_prompt_label.text = ""

	# Dica temporária
	if _hint_time > 0.0:
		_hint_time -= delta
		_hint_label.modulate.a = clampf(_hint_time / 0.6, 0.0, 1.0)
	else:
		_hint_label.text = ""


func _on_boss_spawned(b: Node) -> void:
	_boss = b


func show_hint(text: String, duration: float = 4.0) -> void:
	_hint_label.text = text
	_hint_label.modulate.a = 1.0
	_hint_time = duration


func _on_hero_damaged(_amount: int, _source: Node) -> void:
	if _vignette_mat == null:
		return
	_vignette_mat.set_shader_parameter("intensity", 1.0)
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float): _vignette_mat.set_shader_parameter("intensity", v), 1.0, 0.0, 0.5)
