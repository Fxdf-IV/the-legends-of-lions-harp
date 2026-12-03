# scripts/ui/pause_menu.gd
# Pausa com opções (volume, tremor, tela cheia), controles atuais e abandono da run.
class_name PauseMenu
extends CanvasLayer

signal resumed()
signal abandon_requested()

var _root: Control
var _controls_label: Label


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.add_child(UIKit.dim_rect(0.6))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 24)
	center.add_child(hb)

	var left := UIKit.panel()
	hb.add_child(left)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	left.add_child(vb)
	vb.add_child(UIKit.label("PAUSADO", 36, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var b_resume := UIKit.button("Continuar")
	b_resume.pressed.connect(close)
	vb.add_child(b_resume)
	OptionsBuilder.add_options(vb)
	var b_abandon := UIKit.button("Abandonar run (conta como derrota)")
	b_abandon.pressed.connect(_on_abandon)
	vb.add_child(b_abandon)

	var right := UIKit.panel()
	hb.add_child(right)
	var vb2 := VBoxContainer.new()
	right.add_child(vb2)
	vb2.add_child(UIKit.label("Controles", 24, UIKit.C_GOLD))
	_controls_label = UIKit.label("", 16, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 0)
	vb2.add_child(_controls_label)
	visible = false


func open() -> void:
	_controls_label.text = OptionsBuilder.controls_text()
	visible = true
	UIKit.pop_in(_root)


func close() -> void:
	if not visible:
		return
	visible = false
	resumed.emit()


func _on_abandon() -> void:
	visible = false
	abandon_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()
