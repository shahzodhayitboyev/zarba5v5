extends Control

# Tugmalarni surish va kattalashtirish/kichraytirish oynasi
var sel := "fire"
var dragging := false
var grab := Vector2.ZERO


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	row.position = Vector2(220, 100)
	for item in [["KICHIK -", -0.1], ["KATTA +", 0.1], ["STANDART", 0.0], ["TAYYOR", 9.0]]:
		var b := GameSettings._button(item[0], Color(0.2, 0.45, 0.6))
		b.custom_minimum_size = Vector2(170, 60)
		b.pressed.connect(_act.bind(float(item[1])))
		row.add_child(b)


func _act(v: float) -> void:
	if v > 1.0:
		GameSettings.save_cfg()
		queue_free()
		return
	if v == 0.0:
		GameSettings.layout.clear()
	else:
		var o: Vector3 = GameSettings.layout.get(sel, Vector3(0, 0, 1))
		o.z = clampf(o.z + v, 0.6, 1.8)
		GameSettings.layout[sel] = o
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		dragging = false
		if e.pressed:
			var b := GameSettings.buttons(size)
			for k in b:
				if e.position.distance_to(b[k][0]) <= b[k][1] + 10.0:
					sel = k
					dragging = true
					grab = b[k][0] - e.position
			queue_redraw()
	elif e is InputEventMouseMotion and dragging:
		var o: Vector3 = GameSettings.layout.get(sel, Vector3(0, 0, 1))
		var now: Vector2 = GameSettings.buttons(size)[sel][0]
		var to: Vector2 = (e.position + grab).clamp(Vector2.ONE * 20.0, size - Vector2.ONE * 20.0)
		o.x += to.x - now.x
		o.y += to.y - now.y
		GameSettings.layout[sel] = o
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.07, 0.1, 0.97))
	var font := get_theme_default_font()
	draw_string(font, Vector2(0, 70), "Tugmani barmoq bilan suring. Kattaligi: KICHIK / KATTA", HORIZONTAL_ALIGNMENT_CENTER, size.x, 22)
	var b := GameSettings.buttons(size)
	for k in b:
		var c: Vector2 = b[k][0]
		var r: float = b[k][1]
		if Icons.PANEL_R.has(k):
			Icons.draw_panel(self, k, c, r, 0, "12 / 12", 0)
			if k == sel:
				draw_arc(c, r, 0, TAU, 40, Color(1, 0.6, 0.1), 3.0)
			continue
		draw_circle(c, r, Color(1, 0.6, 0.1, 0.55) if k == sel else Color(1, 1, 1, 0.18))
		draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.8), 3.0)
		var t := Icons.weapon(0) if k == "swap" else Icons.button(k)
		if t != null:
			var sz := Vector2(r * 1.5, r * 0.625) if k == "swap" else Vector2(r, r) * 1.15
			draw_texture_rect(t, Rect2(c - sz * 0.5, sz), false)
