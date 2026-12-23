# scripts/ui/stamina_bar.gd
# Barra de estamina junto aos pés do herói: aparece ao correr e some quando recarrega.
# Serve na dungeon e na taverna (que não tem HUD de combate).
class_name StaminaBar
extends Node2D

const COL_READY := Color(0.62, 0.80, 0.36)
const COL_EMPTY := Color(0.86, 0.32, 0.22)
const COL_BRASS := Color(0.72, 0.55, 0.28)
const COL_BACK := Color(0.07, 0.05, 0.05, 0.88)
const SIZE := Vector2(46.0, 5.0)

var hero: HeroBase = null
var _t: float = 0.0


func _ready() -> void:
	position = Vector2(0.0, 13.0)
	z_index = 20
	material = EnvUtil.unshaded_material()
	modulate.a = 0.0


func _process(delta: float) -> void:
	if hero == null:
		return
	_t += delta
	var show_it: bool = hero.get_stamina_frac() < 0.999 and not hero.is_dead()
	modulate.a = move_toward(modulate.a, 1.0 if show_it else 0.0, delta * (8.0 if show_it else 3.0))
	if modulate.a > 0.0:
		queue_redraw()


func _draw() -> void:
	if hero == null:
		return
	var r := Rect2(-SIZE * 0.5, SIZE)
	draw_rect(r.grow(1.0), COL_BRASS)
	draw_rect(r, COL_BACK)
	var frac: float = hero.get_stamina_frac()
	var col: Color = COL_READY
	if hero.stamina_exhausted:
		col = COL_EMPTY.lightened(0.18 + 0.18 * sin(_t * 12.0))
	elif frac < 0.3:
		col = COL_READY.lerp(COL_EMPTY, 0.6)
	draw_rect(Rect2(r.position, Vector2(roundf(SIZE.x * frac), SIZE.y)), col)
	draw_rect(Rect2(r.position, Vector2(roundf(SIZE.x * frac), 1.0)), col.lightened(0.35))
