extends Control

# Tugmalarni surish va kattalashtirish/kichraytirish oynasi
var sel := "fire"
var dragging := false
var grab := Vector2.ZERO

# Windows va Linux (x86_64 ham) uchun klaviatura yozuvlari
const KEYS := {
	"fire": "CHAP TUGMA", "jump": "SPACE", "reload": "R", "nade": "G",
	"mark": "T", "swap": "Q / 1-5", "scope": "O'NG TUGMA",
	"crouch": "C / CTRL", "view": "V", "settings": "ESC",
}
const HELP := [
	["W A S D", "yurish"],
	["SICHQONCHA", "qarash / nishonga olish"],
	["CHAP TUGMA", "otish"],
	["O'NG TUGMA", "durbin (zoom)"],
	["SPACE", "sakrash"],
	["R", "qayta o'qlash"],
	["G", "granata (keyin chap tugma bilan tashlang)"],
	["T", "belgi qo'yish"],
	["Q yoki 1-5", "qurol almashtirish"],
	["C yoki CTRL", "cho'kkalash"],
	["V", "1-shaxs / 3-shaxs ko'rinish"],
	["TAB", "natijalar jadvali"],
	["ESC", "sozlamalar"],
]


static func is_pc() -> bool:
	return (OS.has_feature("windows") or OS.has_feature("linuxbsd")) and not OS.has_feature("mobile")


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
	draw_string(font, Vector2(0, 70), ("Tugmani sichqoncha bilan suring. Kattaligi: KICHIK / KATTA" if is_pc() else "Tugmani barmoq bilan suring. Kattaligi: KICHIK / KATTA"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 22)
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
		if is_pc() and KEYS.has(k):
			_key_label(font, c + Vector2(0, r + 20.0), KEYS[k])
	if is_pc():
		_draw_help(font)


func _key_label(font: Font, pos: Vector2, t: String) -> void:
	var fs := 16
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var box := Rect2(pos.x - w * 0.5 - 8.0, pos.y - 16.0, w + 16.0, 24.0)
	draw_rect(box, Color(0, 0, 0, 0.75))
	draw_rect(box, Color(1, 0.8, 0.3), false, 1.5)
	draw_string(font, Vector2(box.position.x + 8.0, pos.y + 1.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.9, 0.5))


func _draw_help(font: Font) -> void:
	var x := 40.0
	var y := 200.0
	var fs := 18
	draw_string(font, Vector2(x, y), "KLAVIATURA VA SICHQONCHA", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.6, 0.1))
	y += 14.0
	for row in HELP:
		y += 30.0
		var kw := 150.0
		var box := Rect2(x, y - 20.0, kw, 26.0)
		draw_rect(box, Color(1, 1, 1, 0.1))
		draw_rect(box, Color(1, 0.8, 0.3, 0.8), false, 1.5)
		draw_string(font, Vector2(x, y), row[0], HORIZONTAL_ALIGNMENT_CENTER, kw, fs, Color(1, 0.9, 0.5))
		draw_string(font, Vector2(x + kw + 14.0, y), row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9))
