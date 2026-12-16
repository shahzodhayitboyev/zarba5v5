class_name Hud
extends Control

var game

var move_vec := Vector2.ZERO
var fire_held := false
var fire_edge := false
var jump_held := false
var look_accum := Vector2.ZERO

var roles := {}
var joy_center := Vector2.ZERO
var joy_pos := Vector2.ZERO

var hit_t := 0.0
var hit_head := false
var hurt_t := 0.0
var feed: Array = []
var banner := ""
var banner_t := 0.0
var over := false
var over_win := false
var over_t := 0.0


var vig: GradientTexture2D
var sb_bg := StyleBoxFlat.new()
var sb_fill := StyleBoxFlat.new()
var sb_t0 := StyleBoxFlat.new()
var sb_t1 := StyleBoxFlat.new()


func _ready() -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.5, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.6)])
	vig = GradientTexture2D.new()
	vig.gradient = g
	vig.width = 256
	vig.height = 256
	vig.fill = GradientTexture2D.FILL_RADIAL
	vig.fill_from = Vector2(0.5, 0.5)
	vig.fill_to = Vector2(1.0, 0.5)
	for sb in [sb_bg, sb_fill, sb_t0, sb_t1]:
		sb.set_corner_radius_all(10)
	sb_bg.border_color = Color(1, 1, 1, 0.25)
	sb_bg.set_border_width_all(2)


func consume_look() -> Vector2:
	var l := look_accum
	look_accum = Vector2.ZERO
	return l


func add_feed(t: String, c: Color) -> void:
	feed.append([t, 4.0, c])
	if feed.size() > 5:
		feed.pop_front()


func show_banner(t: String, d: float) -> void:
	banner = t
	banner_t = d


func end_match(win: bool) -> void:
	over = true
	over_win = win
	over_t = 0.0


func _process(delta: float) -> void:
	hit_t = maxf(0.0, hit_t - delta)
	hurt_t = maxf(0.0, hurt_t - delta)
	banner_t = maxf(0.0, banner_t - delta)
	if over:
		over_t += delta
	for f in feed:
		f[1] -= delta
	while feed.size() > 0 and feed[0][1] <= 0.0:
		feed.pop_front()
	queue_redraw()


# ---------------------------------------------------------------- layout
func _vp() -> Vector2:
	return get_viewport_rect().size


func _buttons() -> Dictionary:
	var s := _vp()
	return {
		"fire": [Vector2(s.x - 120, s.y - 130), 80.0],
		"jump": [Vector2(s.x - 285, s.y - 75), 50.0],
		"reload": [Vector2(s.x - 235, s.y - 215), 44.0],
		"swap": [Vector2(s.x - 100, s.y - 300), 44.0],
		"scope": [Vector2(s.x - 345, s.y - 170), 40.0],
		"menu": [Vector2(s.x - 45, 45), 28.0],
	}


# ---------------------------------------------------------------- input
func _input(e: InputEvent) -> void:
	if game == null or game.local == null:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_down(e.index, e.position)
		else:
			_up(e.index)
	elif e is InputEventScreenDrag:
		_drag(e.index, e.position, e.relative)
	elif not OS.has_feature("mobile"):
		if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			look_accum += e.relative
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				fire_held = e.pressed
				if e.pressed:
					fire_edge = true
			elif e.pressed:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			game.local.toggle_zoom()
		elif e is InputEventKey and e.pressed and not e.echo:
			match e.keycode:
				KEY_R: game.local.start_reload()
				KEY_Q: game.local.next_weapon()
				KEY_1: game.local.set_weapon(0)
				KEY_2: game.local.set_weapon(1)
				KEY_3: game.local.set_weapon(2)
				KEY_4: game.local.set_weapon(3)
				KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _down(idx: int, p: Vector2) -> void:
	if over:
		if over_t > 1.5:
			game.exit_requested.emit()
		return
	var s := _vp()
	var b := _buttons()
	for k in b.keys():
		if k == "scope" and game.local.wpn != 2:
			continue
		var c: Vector2 = b[k][0]
		var r: float = b[k][1]
		if p.distance_to(c) <= r + 12.0:
			roles[idx] = k
			match k:
				"fire":
					fire_held = true
					fire_edge = true
				"jump":
					jump_held = true
				"reload":
					game.local.start_reload()
				"swap":
					game.local.next_weapon()
				"scope":
					game.local.toggle_zoom()
				"menu":
					game.exit_requested.emit()
			return
	if p.x < s.x * 0.42 and p.y > s.y * 0.25:
		roles[idx] = "move"
		joy_center = p
		joy_pos = p
		move_vec = Vector2.ZERO
	else:
		roles[idx] = "look"


func _drag(idx: int, p: Vector2, rel: Vector2) -> void:
	var r = roles.get(idx, "")
	if r == "look":
		look_accum += rel
	elif r == "fire":
		look_accum += rel * 0.8
	elif r == "move":
		joy_pos = p
		var off := p - joy_center
		move_vec = Vector2(off.x, -off.y) / 90.0
		move_vec = move_vec.limit_length(1.0)


func _up(idx: int) -> void:
	var r = roles.get(idx, "")
	roles.erase(idx)
	if r == "fire":
		fire_held = false
	elif r == "jump":
		jump_held = false
	elif r == "move":
		move_vec = Vector2.ZERO


# ---------------------------------------------------------------- draw
func _txt(t: String, pos: Vector2, size: int, c: Color, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := ThemeDB.fallback_font
	draw_string(f, pos + Vector2(2, 2), t, al, w, size, Color(0, 0, 0, 0.6))
	draw_string(f, pos, t, al, w, size, c)


func _draw() -> void:
	if game == null or game.local == null:
		return
	var a: Actor = game.local
	var s := _vp()
	draw_texture_rect(vig, Rect2(Vector2.ZERO, s), false)
	if hurt_t > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0, 0, hurt_t * 0.5))
	if not a.alive and not over:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.35))
	# nishon
	var cc := s * 0.5
	if a.zoomed and a.alive:
		var rr := s.y * 0.48
		draw_rect(Rect2(0, 0, cc.x - rr, s.y), Color.BLACK)
		draw_rect(Rect2(cc.x + rr, 0, s.x - cc.x - rr, s.y), Color.BLACK)
		draw_arc(cc, rr, 0, TAU, 64, Color.BLACK, 6.0)
		draw_line(Vector2(cc.x - rr, cc.y), Vector2(cc.x + rr, cc.y), Color(0, 0, 0, 0.8), 1.5)
		draw_line(Vector2(cc.x, cc.y - rr), Vector2(cc.x, cc.y + rr), Color(0, 0, 0, 0.8), 1.5)
	elif a.alive:
		var ccol := Color(1, 0.2, 0.2) if hit_t > 0.0 else Color(1, 1, 1, 0.85)
		var gap := 7.0 + (6.0 if hit_t > 0.0 else 0.0)
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_line(cc + d * gap, cc + d * (gap + 11.0), ccol, 2.5)
		if hit_t > 0.0:
			var hc := Color(1, 0.8, 0.2) if hit_head else Color(1, 1, 1)
			for d2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				draw_line(cc + d2 * 14.0, cc + d2 * 24.0, hc, 3.0)
	# HP
	var hpf := clampf(float(a.hp) / float(a.max_hp), 0.0, 1.0)
	sb_bg.bg_color = Color(0, 0, 0, 0.55)
	draw_style_box(sb_bg, Rect2(20, 20, 270, 26))
	if hpf > 0.02:
		sb_fill.bg_color = Color(0.95, 0.25, 0.2).lerp(Color(0.3, 0.9, 0.35), hpf)
		draw_style_box(sb_fill, Rect2(23, 23, 264.0 * hpf, 20))
	_txt("HP %d" % a.hp, Vector2(30, 39), 18, Color.WHITE)
	var w: Dictionary = Actor.W[a.wpn]
	var ammo_txt := "%s  %d / %d" % [w.name, a.ammo[a.wpn], w.mag] if a.wpn != 3 else str(w.name)
	_txt(ammo_txt, Vector2(22, 72), 22, Color(1, 0.9, 0.5))
	if a.reload_t > 0.0:
		_txt("QAYTA YUKLANMOQDA...", Vector2(22, 98), 18, Color(1, 0.5, 0.3))
	_draw_minimap(a)
	# hisob
	var sc: Array = game.scores
	sb_t0.bg_color = Color(Actor.TEAM_COL[0], 0.82)
	sb_t1.bg_color = Color(Actor.TEAM_COL[1], 0.82)
	draw_style_box(sb_t0, Rect2(cc.x - 110, 12, 100, 40))
	draw_style_box(sb_t1, Rect2(cc.x + 10, 12, 100, 40))
	_txt(str(sc[0]), Vector2(cc.x - 110, 44), 32, Color.WHITE, 100, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(str(sc[1]), Vector2(cc.x + 10, 44), 32, Color.WHITE, 100, HORIZONTAL_ALIGNMENT_CENTER)
	_txt("%d gacha" % Game.KILL_LIMIT, Vector2(cc.x - 60, 70), 15, Color(1, 1, 1, 0.8), 120, HORIZONTAL_ALIGNMENT_CENTER)
	# feed
	var fy := 90.0
	for f in feed:
		_txt(f[0], Vector2(s.x - 440, fy), 18, f[2], 380, HORIZONTAL_ALIGNMENT_RIGHT)
		fy += 24.0
	# banner
	if game.count_t > 0.0:
		var n := ceili(game.count_t - 0.5)
		_txt("BOSHLANADI" if n <= 0 else str(n), Vector2(0, s.y * 0.32), 72, Color(1, 0.9, 0.4), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	elif banner_t > 0.0:
		_txt(banner, Vector2(0, s.y * 0.3), 52, Color(1, 0.4, 0.3), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	if not a.alive and not over:
		_txt("Qayta tug'ilmoqda...", Vector2(0, s.y * 0.42), 28, Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER)
	# boshqaruv
	_draw_controls(a)
	# tugash
	if over:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.65))
		_txt("G'ALABA!" if over_win else "MAG'LUBIYAT", Vector2(0, s.y * 0.42), 80, Color(0.4, 1, 0.5) if over_win else Color(1, 0.4, 0.35), s.x, HORIZONTAL_ALIGNMENT_CENTER)
		_txt("%d : %d" % [sc[0], sc[1]], Vector2(0, s.y * 0.54), 40, Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER)
		if over_t > 1.5:
			_txt("Menyuga qaytish uchun ekranni bosing", Vector2(0, s.y * 0.68), 24, Color(1, 1, 1, 0.8), s.x, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_controls(a: Actor) -> void:
	if not OS.has_feature("mobile") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		pass
	var b := _buttons()
	var labels := {"fire": "OT", "jump": "SAKRA", "reload": "YUKLA", "swap": "QUROL", "scope": "ZOOM", "menu": "X"}
	var active := roles.values()
	for k in b.keys():
		if k == "scope" and a.wpn != 2:
			continue
		var c: Vector2 = b[k][0]
		var r: float = b[k][1]
		var on := active.has(k)
		var fill := Color(1, 0.3, 0.2, 0.45) if k == "fire" else Color(1, 1, 1, 0.18)
		if on:
			fill = Color(1, 1, 1, 0.45)
		draw_circle(c, r, fill)
		draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.7), 3.0)
		var fs := 26 if k == "fire" else (16 if k != "menu" else 20)
		_txt(labels[k], Vector2(c.x - r, c.y + fs * 0.35), fs, Color.WHITE, r * 2.0, HORIZONTAL_ALIGNMENT_CENTER)
	# joystick
	if roles.values().has("move"):
		draw_circle(joy_center, 90.0, Color(1, 1, 1, 0.12))
		draw_arc(joy_center, 90.0, 0, TAU, 40, Color(1, 1, 1, 0.5), 3.0)
		var kp := joy_center + (joy_pos - joy_center).limit_length(90.0)
		draw_circle(kp, 38.0, Color(1, 1, 1, 0.4))
	else:
		var s := _vp()
		var hc := Vector2(130, s.y - 130)
		draw_arc(hc, 70.0, 0, TAU, 40, Color(1, 1, 1, 0.25), 3.0)
		draw_circle(hc, 28.0, Color(1, 1, 1, 0.15))


func _draw_minimap(a: Actor) -> void:
	var sz := 150.0
	var org := Vector2(20, 130)
	draw_rect(Rect2(org, Vector2(sz, sz)), Color(0, 0, 0, 0.4))
	draw_rect(Rect2(org, Vector2(sz, sz)), Color(1, 1, 1, 0.35), false, 2.0)
	var flip := -1.0 if a.team == 1 else 1.0
	var f := func(p: Vector3) -> Vector2:
		return org + Vector2(p.x * flip / 80.0 + 0.5, p.z * flip / 80.0 + 0.5) * sz
	# bino
	var tl: Vector2 = f.call(Vector3(-7, 0, -5))
	var br: Vector2 = f.call(Vector3(7, 0, 5))
	var rect := Rect2(Vector2(minf(tl.x, br.x), minf(tl.y, br.y)), (br - tl).abs())
	draw_rect(rect, Color(0.7, 0.4, 0.3, 0.7))
	var now := Time.get_ticks_msec() / 1000.0
	for o in game.actors.values():
		if not o.alive or o == a:
			continue
		var p: Vector2 = f.call(o.global_position)
		if o.team == a.team:
			draw_circle(p, 4.0, Color(0.3, 1, 0.4))
		elif now - o.last_fired_t < 1.3:
			draw_circle(p, 4.0, Color(1, 0.25, 0.2))
	var me: Vector2 = f.call(a.global_position)
	var dirv := Vector2(-sin(a.yaw), -cos(a.yaw)) * flip
	draw_circle(me, 4.5, Color.WHITE)
	draw_line(me, me + dirv * 14.0, Color.WHITE, 2.0)
