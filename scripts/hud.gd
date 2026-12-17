class_name Hud
extends Control

var game

var move_vec := Vector2.ZERO
var fire_held := false
var fire_edge := false
# granata
const NADE_CANCEL := 70.0
var nade_mode := false
var nade_aiming := false
var nade_cancel := false
var nade_start := Vector2.ZERO
var jump_held := false
var look_accum := Vector2.ZERO

# qurol g'ildiragi (almashtirish tugmasini bosib turib tanlanadi)
const WHEEL := [0, 1, 2, 4, 3]
var wheel_open := false
var wheel_sel := -1
var swap_idx := -1
var swap_t := 0.0
var swap_start := Vector2.ZERO

var roles := {}
var joy_center := Vector2.ZERO
var joy_pos := Vector2.ZERO

var hit_t := 0.0
var hit_head := false
var hurt_t := 0.0
var feed: Array = []
var sb_feed := StyleBoxFlat.new()
var kill_t := 0.0
var kill_name := ""
var kill_w := 1
var kill_head := false
var kill_streak := 0
var total_kills := 0
var board_open := false
var streak_t := 0.0
var streak_text := ""
var death_by := ""
var death_col := Color.WHITE
var death_w := 1
var death_head := false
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
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var g = Gradient.new()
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
	sb_feed.set_corner_radius_all(9)
	sb_feed.set_border_width_all(2)
	sb_bg.border_color = Color(1, 1, 1, 0.25)
	sb_bg.set_border_width_all(2)


func _release_nade() -> void:
	if not nade_aiming:
		return
	nade_aiming = false
	if not nade_cancel and not game.frozen:
		game.local.throw_nade()
		nade_mode = false


func release_inputs() -> void:
	nade_aiming = false
	roles.clear()
	fire_held = false
	fire_edge = false
	jump_held = false
	move_vec = Vector2.ZERO
	look_accum = Vector2.ZERO
	swap_idx = -1
	wheel_open = false
	wheel_sel = -1


func consume_look() -> Vector2:
	var l = look_accum
	look_accum = Vector2.ZERO
	return l


func add_feed(t: String, c: Color) -> void:
	feed.append([t, 4.0, c])
	if feed.size() > 6:
		feed.pop_front()


# o'ldirish xabari: [qotil, vaqt, qotil rangi, qurbon, qurbon rangi, qurol, boshga, o'zimga tegishli]
func add_kill(kname: String, kteam: int, vname: String, vteam: int, w: int, head: bool, mine: bool) -> void:
	feed.append([kname, 5.0, Actor.tcol(kteam).lightened(0.3), vname, Actor.tcol(vteam).lightened(0.3), w, head, mine])
	if feed.size() > 6:
		feed.pop_front()


func local_kill(vname: String, w: int, head: bool) -> void:
	total_kills += 1
	if streak_t > 0.0:
		kill_streak += 1
	else:
		kill_streak = 1
	streak_t = 4.5
	kill_name = vname
	kill_w = w
	kill_head = head
	kill_t = 2.2
	match kill_streak:
		1: streak_text = ""
		2: streak_text = "IKKITA O'LDIRISH!"
		3: streak_text = "UCHTA O'LDIRISH!"
		4: streak_text = "TO'RTTA O'LDIRISH!"
		5: streak_text = "BESHTA O'LDIRISH!"
		_: streak_text = "QIRG'IN!  x%d" % kill_streak


func local_death(kname: String, kteam: int, w: int, head: bool) -> void:
	death_by = kname
	death_col = Actor.tcol(kteam).lightened(0.3)
	death_w = w
	death_head = head
	kill_streak = 0
	streak_t = 0.0
	kill_t = 0.0


func show_banner(t: String, d: float) -> void:
	banner = t
	banner_t = d


func end_match(win: bool) -> void:
	over = true
	over_win = win
	over_t = 0.0
	board_open = false
	wheel_open = false
	Engine.time_scale = SLOWMO


const SLOWMO := 0.4
const RESULT_DELAY := 3.0


var _redraw_t := 0.0


func _process(delta: float) -> void:
	if swap_idx >= 0 and not wheel_open:
		swap_t += delta
		if swap_t > 0.22:
			_open_wheel()
	hit_t = maxf(0.0, hit_t - delta)
	hurt_t = maxf(0.0, hurt_t - delta)
	banner_t = maxf(0.0, banner_t - delta)
	kill_t = maxf(0.0, kill_t - delta)
	streak_t = maxf(0.0, streak_t - delta)
	if over:
		over_t += delta / Engine.time_scale  # haqiqiy soniya
		if over_t >= RESULT_DELAY:
			Engine.time_scale = 1.0
	for f in feed:
		f[1] -= delta
	while feed.size() > 0 and feed[0][1] <= 0.0:
		feed.pop_front()
	# past sifatda HUD sekundiga ~30 marta chiziladi (protsessor tejaladi)
	_redraw_t += delta
	if over or Arena.quality > 0 or _redraw_t >= 0.03:
		_redraw_t = 0.0
		queue_redraw()


# ---------------------------------------------------------------- layout
func _vp() -> Vector2:
	return get_viewport_rect().size


func _buttons() -> Dictionary:
	return GameSettings.buttons(_vp())


# ---------------------------------------------------------------- input
func _input(e: InputEvent) -> void:
	if game == null or game.local == null:
		return
	# o'yin tugagach: Enter / Space / sichqoncha bosilsa menyuga qaytadi (Windows, Linux)
	if over:
		var go := false
		if e is InputEventKey and e.pressed and not e.echo:
			go = e.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
		elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			go = true
		if go and over_t > RESULT_DELAY + 1.5:
			game.exit_requested.emit()
		if e is InputEventKey or e is InputEventMouseButton:
			return
	if game.settings_open:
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
				if nade_mode:
					if e.pressed:
						nade_aiming = game.local.nades > 0 and game.local.alive
						nade_cancel = false
					else:
						_release_nade()
				else:
					fire_held = e.pressed
					if e.pressed:
						fire_edge = true
			elif e.pressed:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			if nade_aiming:
				nade_cancel = true
			else:
				game.local.toggle_zoom()
		elif e is InputEventKey and e.pressed and not e.echo:
			match e.keycode:
				KEY_R: game.local.start_reload()
				KEY_V: GameSettings.third_person = not GameSettings.third_person
				KEY_TAB: board_open = not board_open
				KEY_T:
					if game.local.alive:
						game.place_mark(game.local)
				KEY_G:
					nade_aiming = false
					nade_mode = not nade_mode and game.local.nades > 0
				KEY_Q: game.local.next_weapon()
				KEY_1: game.local.set_weapon(0)
				KEY_2: game.local.set_weapon(1)
				KEY_3: game.local.set_weapon(2)
				KEY_4: game.local.set_weapon(3)
				KEY_5: game.local.set_weapon(4)
				KEY_C, KEY_CTRL: game.local.toggle_crouch()
				KEY_ESCAPE: game.open_settings()


func _down(idx: int, p: Vector2) -> void:
	if over:
		if over_t > RESULT_DELAY + 1.5:
			game.exit_requested.emit()
		return
	var s = _vp()
	# hisob ustiga bosilsa jadval ochiladi, yana bosilsa yopiladi
	if board_open:
		# oyna X bilan yoki tashqarisini bosib yopiladi
		var win := _board_rect(s)
		if _close_rect(win).grow(16.0).has_point(p) or not win.has_point(p):
			board_open = false
		roles[idx] = "board"
		return
	if Rect2(s.x * 0.5 - 115.0, 0, 230, 105).has_point(p):
		release_inputs()
		board_open = true
		roles[idx] = "board"
		return
	var b = _buttons()
	for k in b.keys():
		if Icons.PANEL_R.has(k):
			continue
		if k == "scope" and game.local.wpn == 3:
			continue
		var c: Vector2 = b[k][0]
		var r: float = b[k][1]
		if p.distance_to(c) <= r + 12.0:
			roles[idx] = k
			match k:
				"fire":
					if nade_mode:
						nade_aiming = game.local.nades > 0 and game.local.alive
						nade_cancel = false
						nade_start = p
					else:
						fire_held = true
						fire_edge = true
				"mark":
					if game.local.alive:
						game.place_mark(game.local)
				"nade":
					nade_aiming = false
					nade_mode = not nade_mode and game.local.nades > 0
				"jump":
					jump_held = true
				"reload":
					game.local.start_reload()
				"swap":
					swap_idx = idx
					swap_t = 0.0
					swap_start = p
					wheel_open = false
					wheel_sel = -1
				"scope":
					game.local.toggle_zoom()
				"view":
					GameSettings.third_person = not GameSettings.third_person
				"crouch":
					game.local.toggle_crouch()
				"settings":
					game.open_settings()
				"menu":
					game.confirm_exit()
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
	elif r == "swap":
		var v = p - swap_start
		if v.length() > 28.0:
			if not wheel_open:
				_open_wheel()
			var ang = atan2(v.x, -v.y)
			var n: int = WHEEL.size()
			wheel_sel = posmod(int(round(ang / (TAU / n))), n)
	elif r == "fire":
		if nade_aiming:
			# pastga surish = bekor qilish, kamera pastga burilmaydi
			nade_cancel = p.y - nade_start.y > NADE_CANCEL
			look_accum += Vector2(rel.x, minf(rel.y, 0.0))
		else:
			look_accum += rel
	elif r == "move":
		joy_pos = p
		var off = p - joy_center
		move_vec = Vector2(off.x, -off.y) / 90.0
		move_vec = move_vec.limit_length(1.0)


func _up(idx: int) -> void:
	var r = roles.get(idx, "")
	roles.erase(idx)
	if r == "swap":
		if wheel_open:
			if wheel_sel >= 0:
				game.local.set_weapon(WHEEL[wheel_sel])
		else:
			game.local.next_weapon()
		swap_idx = -1
		wheel_open = false
		wheel_sel = -1
	elif r == "fire":
		fire_held = false
		_release_nade()
	elif r == "jump":
		jump_held = false
	elif r == "move":
		move_vec = Vector2.ZERO


# ---------------------------------------------------------------- draw
func _txt(t: String, pos: Vector2, size: int, c: Color, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f = ThemeDB.fallback_font
	draw_string(f, pos + Vector2(2, 2), t, al, w, size, Color(0, 0, 0, 0.6))
	draw_string(f, pos, t, al, w, size, c)


func _draw() -> void:
	if game == null or game.local == null:
		return
	var a: Actor = game.local
	var s = _vp()
	if over:
		nade_mode = false
		nade_aiming = false
		a.update_nade_view(false)
		if over_t < RESULT_DELAY:
			_draw_victory(s)
		else:
			_draw_board(a, s)
		return
	if Arena.quality > 0:
		draw_texture_rect(vig, Rect2(Vector2.ZERO, s), false)
	if hurt_t > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0, 0, hurt_t * 0.5))
	if game.mode == "br" and a.alive and game._br_outside(a.global_position):
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.1, 0.3, 1.0, 0.18))
		_txt("ZONADAN CHIQDINGIZ!  -%d HP/s" % game.zone_dps, Vector2(0, s.y * 0.2), 28, Color(0.6, 0.8, 1.0), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	if game.mode == "br" and a.alive:
		if a.downed:
			draw_rect(Rect2(Vector2.ZERO, s), Color(0.5, 0.0, 0.0, 0.28))
			_draw_downed(a, s)
		elif a.drop_state != Actor.DROP_NONE:
			_draw_drop(a, s)
		else:
			_draw_revive_hint(a, s)
	if not a.alive and not over:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.35))
	if not a.alive or over:
		nade_mode = false
		nade_aiming = false
	a.update_nade_view(nade_mode and a.alive)
	if nade_aiming:
		_draw_nade_path(a, s)
	_draw_marks(a, s)
	# nishon
	var cc = s * 0.5
	if a.wpn == 4 and a.zoom_k > 0.8 and a.alive:
		_draw_sniper_scope(s)
	elif (a.wpn == 1 or a.wpn == 2) and a.zoom_k > 0.85 and a.alive:
		# AK: golografik halqa; M4: yashil shevron
		if a.wall_k < 0.3:
			if a.wpn == 1:
				_draw_holo(cc)
			else:
				_draw_chevron(cc)
		if hit_t > 0.0:
			for d1 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				draw_line(cc + d1 * 14.0, cc + d1 * 24.0, Color(1, 0.8, 0.2) if hit_head else Color.WHITE, 3.0)
	elif a.alive:
		var ccol = Color(1, 0.2, 0.2) if hit_t > 0.0 else Color(1, 1, 1, 0.85)
		var gap = 4.0 + (6.0 if hit_t > 0.0 else 0.0)
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_line(cc + d * gap, cc + d * (gap + 6.0), ccol, 1.0, true)
		if hit_t > 0.0:
			var hc = Color(1, 0.8, 0.2) if hit_head else Color(1, 1, 1)
			for d2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				draw_line(cc + d2 * 14.0, cc + d2 * 24.0, hc, 2.0, true)
	# HP
	var hpf = clampf(float(a.hp) / float(a.max_hp), 0.0, 1.0)
	sb_bg.bg_color = Color(0, 0, 0, 0.55)
	draw_style_box(sb_bg, Rect2(20, 20, 270, 26))
	if hpf > 0.02:
		sb_fill.bg_color = Color(0.95, 0.25, 0.2).lerp(Color(0.3, 0.9, 0.35), hpf)
		draw_style_box(sb_fill, Rect2(23, 23, 264.0 * hpf, 20))
	_txt("HP %d" % a.hp, Vector2(30, 39), 18, Color.WHITE)
	_draw_minimap(a)
	if game.mode == "br":
		_draw_squad(a)
	# hisob
	var sc: Array = game.scores
	if game.mode == "br":
		_draw_br_top(a, cc)
	else:
		sb_t0.bg_color = Color(Actor.tcol(0), 0.82)
		sb_t1.bg_color = Color(Actor.tcol(1), 0.82)
		draw_style_box(sb_t0, Rect2(cc.x - 110, 12, 100, 40))
		draw_style_box(sb_t1, Rect2(cc.x + 10, 12, 100, 40))
		_txt(str(sc[0]), Vector2(cc.x - 110, 44), 32, Color.WHITE, 100, HORIZONTAL_ALIGNMENT_CENTER)
		_txt(str(sc[1]), Vector2(cc.x + 10, 44), 32, Color.WHITE, 100, HORIZONTAL_ALIGNMENT_CENTER)
		_txt("%d gacha" % Game.KILL_LIMIT, Vector2(cc.x - 60, 70), 15, Color(1, 1, 1, 0.8), 120, HORIZONTAL_ALIGNMENT_CENTER)
	_txt("K %d  D %d  A %d  ▼" % [a.kills, a.deaths, a.assists], Vector2(cc.x - 110, 94), 16, Color(1, 0.9, 0.5), 220, HORIZONTAL_ALIGNMENT_CENTER)
	# feed
	_draw_feed(s)
	_draw_kill_popup(s)
	# banner
	if game.count_t > 0.0:
		var n = ceili(game.count_t - 0.5)
		_txt("BOSHLANADI" if n <= 0 else str(n), Vector2(0, s.y * 0.32), 72, Color(1, 0.9, 0.4), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	elif banner_t > 0.0:
		_txt(banner, Vector2(0, s.y * 0.3), 52, Color(1, 0.4, 0.3), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	if not a.alive and not over:
		_txt("Qayta tug'ilmoqda..." if game.mode != "br" else "SIZ #%d O'RINNI EGALLADINGIZ" % game.br_place, Vector2(0, s.y * 0.42), 28, Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER)
		if death_by != "":
			var ft = ThemeDB.fallback_font
			var tw = ft.get_string_size(death_by, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
			var dx = s.x * 0.5 - (tw + 70.0) * 0.5
			var dy = s.y * 0.52
			_txt("SIZNI O'LDIRDI", Vector2(0, dy - 34.0), 18, Color(1, 1, 1, 0.7), s.x, HORIZONTAL_ALIGNMENT_CENTER)
			_txt(death_by, Vector2(dx, dy + 6.0), 30, death_col)
			_draw_wicon(death_w, Vector2(dx + tw + 40.0, dy - 4.0), 17.0, Color.WHITE)
			if death_head:
				_txt("BOSHGA OTISH", Vector2(0, dy + 44.0), 20, Color(1, 0.8, 0.2), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	# boshqaruv
	_draw_controls(a)
	if wheel_open:
		_draw_wheel(a)
	# alohida natijalar oynasi: hamma narsaning ustida
	if board_open or over:
		_draw_board(a, s)


# battle royale: tirik o'yinchilar, o'ldirishlar va zona vaqti
func _draw_br_top(a: Actor, cc: Vector2) -> void:
	sb_t0.bg_color = Color(0.9, 0.45, 0.1, 0.85)
	sb_t1.bg_color = Color(0.2, 0.3, 0.5, 0.85)
	draw_style_box(sb_t0, Rect2(cc.x - 110, 12, 100, 40))
	draw_style_box(sb_t1, Rect2(cc.x + 10, 12, 100, 40))
	_txt(str(game.br_alive), Vector2(cc.x - 110, 44), 32, Color.WHITE, 100, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(str(a.kills), Vector2(cc.x + 10, 44), 32, Color.WHITE, 100, HORIZONTAL_ALIGNMENT_CENTER)
	_txt("TIRIK", Vector2(cc.x - 110, 70), 15, Color(1, 1, 1, 0.8), 100, HORIZONTAL_ALIGNMENT_CENTER)
	_txt("KILL", Vector2(cc.x + 10, 70), 15, Color(1, 1, 1, 0.8), 100, HORIZONTAL_ALIGNMENT_CENTER)
	var zt := ""
	if game.zone_phase >= Game.BR_PHASES.size():
		zt = "OXIRGI ZONA"
	elif game.zone_shrinking:
		zt = "ZONA QISQARMOQDA: %d s" % ceili(game.zone_t)
	else:
		zt = "ZONA QISQARADI: %d s" % ceili(game.zone_t)
	_txt(zt, Vector2(cc.x - 170, 116), 18, Color(0.55, 0.78, 1.0), 340, HORIZONTAL_ALIGNMENT_CENTER)
	_txt("JAMOALAR: %d" % game.br_squads, Vector2(cc.x - 170, 138), 16, Color(1, 0.9, 0.5), 340, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------- BR: tushish, yotib qolish, jamoa
func _draw_drop(a: Actor, s: Vector2) -> void:
	var yy := s.y * 0.2
	if a.drop_state == Actor.DROP_PLANE:
		var left := maxf(0.0, (Actor.EJECT_S - game.plane_s) / Actor.PLANE_SPEED)
		_txt("SAMOLYOTDA", Vector2(0, yy), 34, Color(1, 0.9, 0.4), s.x, HORIZONTAL_ALIGNMENT_CENTER)
		_txt("SAKRASH tugmasini bosing (SPACE)  -  %d s" % ceili(left), Vector2(0, yy + 34.0), 20, Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER)
		_txt("Do'stlaringiz ham siz bilan sakraydi. Xaritadagi sariq nuqta - samolyot", Vector2(0, yy + 60.0), 15, Color(1, 1, 1, 0.75), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	elif a.drop_state == Actor.DROP_FALL:
		_txt("ERKIN TUSHISH", Vector2(0, yy), 30, Color(1, 0.9, 0.4), s.x, HORIZONTAL_ALIGNMENT_CENTER)
		_txt("Parashut: SAKRASH tugmasi yoki %d m da o'zi ochiladi" % int(Actor.CHUTE_Y), Vector2(0, yy + 30.0), 18, Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER)
		_txt("BALANDLIK: %d m" % int(a.global_position.y), Vector2(0, yy + 56.0), 20, Color(0.6, 0.9, 1.0), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_txt("PARASHUT OCHIQ", Vector2(0, yy), 28, Color(0.6, 1.0, 0.7), s.x, HORIZONTAL_ALIGNMENT_CENTER)
		_txt("BALANDLIK: %d m" % int(a.global_position.y), Vector2(0, yy + 30.0), 20, Color(0.6, 0.9, 1.0), s.x, HORIZONTAL_ALIGNMENT_CENTER)


# yotib qolganda: qon chizig'i va ko'tarilish jarayoni
func _draw_downed(a: Actor, s: Vector2) -> void:
	var cx := s.x * 0.5
	_txt("YOTIB QOLDINGIZ", Vector2(0, s.y * 0.2), 36, Color(1, 0.35, 0.3), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	var bw := 340.0
	var by := s.y * 0.2 + 22.0
	draw_rect(Rect2(cx - bw * 0.5, by, bw, 16.0), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(cx - bw * 0.5 + 2.0, by + 2.0, (bw - 4.0) * clampf(a.down_hp / Actor.DOWN_HP, 0.0, 1.0), 12.0), Color(0.9, 0.15, 0.1))
	if a.reviver != null and a.revive_p > 0.0:
		_txt("DO'STINGIZ KO'TARMOQDA...  %d%%" % int(a.revive_p * 100.0), Vector2(0, by + 48.0), 22, Color(0.6, 1.0, 0.7), s.x, HORIZONTAL_ALIGNMENT_CENTER)
		draw_rect(Rect2(cx - bw * 0.5, by + 58.0, bw, 12.0), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(cx - bw * 0.5 + 2.0, by + 60.0, (bw - 4.0) * clampf(a.revive_p, 0.0, 1.0), 8.0), Color(0.4, 0.95, 0.5))
	else:
		_txt("Do'stingiz kelib ko'tarishini kuting. Sekin sudralib yurishingiz mumkin", Vector2(0, by + 48.0), 17, Color(1, 1, 1, 0.85), s.x, HORIZONTAL_ALIGNMENT_CENTER)


# yiqilgan do'stga yaqinlashganda ko'tarish jarayoni (avtomatik)
func _draw_revive_hint(a: Actor, s: Vector2) -> void:
	var best: Actor = null
	var bd := 1e9
	for o in game.actors.values():
		if o == a or o.squad != a.squad or not o.alive or not o.downed:
			continue
		var d: float = a.global_position.distance_to(o.global_position)
		if d < bd:
			bd = d
			best = o
	if best == null:
		return
	var c := Vector2(s.x * 0.5, s.y * 0.66)
	if bd < Actor.REVIVE_DIST:
		draw_arc(c, 34.0, 0, TAU, 40, Color(0, 0, 0, 0.55), 8.0)
		draw_arc(c, 34.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(best.revive_p, 0.0, 1.0), 40, Color(0.4, 0.95, 0.5), 6.0)
		_txt("%s KO'TARILMOQDA" % best.display_name, Vector2(0, c.y + 62.0), 20, Color(0.6, 1.0, 0.7), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_txt("%s YIQILDI  -  %d m, yaqinlashib ko'taring" % [best.display_name, int(bd)], Vector2(0, c.y), 20, Color(1, 0.6, 0.4), s.x, HORIZONTAL_ALIGNMENT_CENTER)


# jamoadoshlar holati (HP chizig'i / YIQILDI / OLDI)
func _draw_squad(a: Actor) -> void:
	var x := 20.0
	var y := 56.0
	for o in game.actors.values():
		if o == a or o.squad != a.squad:
			continue
		var r := Rect2(x, y, 64.0, 36.0)
		draw_rect(r, Color(0, 0, 0, 0.55))
		_txt(o.display_name.replace("BOT ", "B"), Vector2(x + 5.0, y + 14.0), 13, Color.WHITE)
		if not o.alive:
			draw_rect(r, Color(0.35, 0.35, 0.35, 0.6))
			_txt("OLDI", Vector2(x + 5.0, y + 30.0), 13, Color(0.85, 0.85, 0.85))
		elif o.downed:
			draw_rect(r, Color(0.85, 0.1, 0.1, 0.45))
			_txt("YIQILDI", Vector2(x + 5.0, y + 30.0), 13, Color(1, 0.8, 0.8))
		else:
			var hpf := clampf(float(o.hp) / float(o.max_hp), 0.0, 1.0)
			draw_rect(Rect2(x + 5.0, y + 22.0, 54.0, 7.0), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(x + 5.0, y + 22.0, 54.0 * hpf, 7.0), Color(0.95, 0.25, 0.2).lerp(Color(0.3, 0.9, 0.35), hpf))
		x += 68.0


func _board_rect(s: Vector2) -> Rect2:
	var rows: int = mini(game.actors.size(), 10) if game.mode == "br" else game.actors.size()
	var sz := Vector2(860.0, 150.0 + rows * 44.0 + 50.0)
	return Rect2((s - sz) * 0.5, sz)


func _close_rect(win: Rect2) -> Rect2:
	return Rect2(win.end.x - 62.0, win.position.y + 12.0, 48, 48)


# 10 ta o'yinchining hammasi bitta ro'yxatda, eng ko'p o'ldirgan tepada
func _draw_board(a: Actor, s: Vector2) -> void:
	var win := Rect2(Vector2.ZERO, s) if over else _board_rect(s)
	var fx := win.size.x / 860.0
	var x := win.position.x
	var y := win.position.y
	var gold := Color(1, 0.9, 0.5)
	draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.8))
	draw_rect(win, Color(0.06, 0.08, 0.12))
	draw_rect(win, Color(1.0, 0.55, 0.15, 0.8), false, 3.0)
	var title := "NATIJALAR"
	var tcolor := gold
	if over:
		title = "G'ALABA!" if over_win else "MAG'LUBIYAT"
		if game.mode == "br":
			title = "G'ALABA! SIZ #1 SIZ!" if over_win else "MAG'LUBIYAT  -  #%d O'RIN" % game.br_place
		tcolor = Color(0.4, 1, 0.5) if over_win else Color(1, 0.4, 0.35)
	_txt(title, Vector2(x, y + 46.0), 36, tcolor, win.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if game.mode == "br":
		_txt("TIRIK QOLGANLAR: %d / %d" % [game.br_alive, game.actors.size()], Vector2(x, y + 94.0), 30, Color.WHITE, win.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_txt(str(game.scores[a.team]), Vector2(x + win.size.x * 0.5 - 130.0, y + 94.0), 38, Actor.tcol(a.team), 100, HORIZONTAL_ALIGNMENT_RIGHT)
		_txt(":", Vector2(x, y + 92.0), 38, Color.WHITE, win.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		_txt(str(game.scores[1 - a.team]), Vector2(x + win.size.x * 0.5 + 30.0, y + 94.0), 38, Actor.tcol(1 - a.team))
	if not over:
		var cr := _close_rect(win)
		draw_rect(cr, Color(1, 1, 1, 0.15))
		draw_line(cr.position + Vector2(14, 14), cr.end - Vector2(14, 14), Color.WHITE, 4.0)
		draw_line(Vector2(cr.end.x - 14, cr.position.y + 14), Vector2(cr.position.x + 14, cr.end.y - 14), Color.WHITE, 4.0)
	var cols := [["KILL", 480.0], ["O'LIM", 570.0], ["ASSIST", 660.0], ["KD", 755.0]]
	_txt("#", Vector2(x + 28.0 * fx, y + 134.0), 17, gold)
	_txt("O'YINCHI", Vector2(x + 80.0 * fx, y + 134.0), 17, gold)
	for col in cols:
		_txt(col[0], Vector2(x + col[1] * fx, y + 134.0), 17, gold, 80, HORIZONTAL_ALIGNMENT_CENTER)
	var list: Array = game.actors.values()
	list.sort_custom(func(p: Actor, q: Actor) -> bool: return p.kills > q.kills if p.kills != q.kills else p.deaths < q.deaths)
	if game.mode == "br":
		# eng yaxshi 10 ta o'yinchi; o'zingiz ro'yxatda bo'lmasangiz, oxirgi qatorda ko'rsatiladi
		list.sort_custom(func(p: Actor, q: Actor) -> bool: return p.kills > q.kills if p.kills != q.kills else (p.alive and not q.alive))
		var top: Array = list.slice(0, 10)
		if not top.has(a):
			top[top.size() - 1] = a
		list = top
	var ry := y + 146.0
	var rh := 44.0
	var fs := 20
	if over:
		rh = minf(64.0, (win.size.y - 196.0) / maxf(1.0, list.size()))
		fs = int(rh * 0.55)
	for n in list.size():
		var o: Actor = list[n]
		var row := Rect2(x + 12.0, ry, win.size.x - 24.0, rh - 4.0)
		draw_rect(row, Color(Actor.tcol(o.team), 0.32))
		draw_rect(Rect2(row.position, Vector2(6, rh - 4.0)), Actor.tcol(o.team))
		if o == a:
			draw_rect(row, Color(1, 0.8, 0.25), false, 3.0)
		_txt(str(n + 1), Vector2(x + 28.0 * fx, ry + rh * 0.64), fs, Color.WHITE)
		_txt(o.display_name, Vector2(x + 80.0 * fx, ry + rh * 0.64), fs, Color.WHITE)
		var vals := [str(o.kills), str(o.deaths), str(o.assists), "%.1f" % (float(o.kills) / maxf(1.0, o.deaths))]
		for m in 4:
			_txt(vals[m], Vector2(x + cols[m][1] * fx, ry + rh * 0.64), fs, Color.WHITE, 80, HORIZONTAL_ALIGNMENT_CENTER)
		ry += rh
	if over and over_t > RESULT_DELAY + 1.5:
		_txt("Menyuga qaytish uchun ekranni bosing yoki Enter bosing", Vector2(x, win.end.y - 16.0), 20, Color(1, 1, 1, 0.8), win.size.x, HORIZONTAL_ALIGNMENT_CENTER)


# o'yin tugagach 3 soniya: sekin harakat va katta yozuv
func _draw_victory(s: Vector2) -> void:
	var k := clampf(over_t / 0.5, 0.0, 1.0)
	var col := Color(1.0, 0.82, 0.25) if over_win else Color(1.0, 0.32, 0.28)
	draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.35 * k))
	var band := 190.0 * k
	draw_rect(Rect2(0, s.y * 0.5 - band * 0.5, s.x, band), Color(0, 0, 0, 0.55))
	for y in [-0.5, 0.5]:
		draw_line(Vector2(0, s.y * 0.5 + band * y), Vector2(s.x, s.y * 0.5 + band * y), col, 3.0)
	var fs := int(lerpf(180.0, 110.0, ease(k, 0.3)))
	_txt("G'ALABA!" if over_win else "MAG'LUBIYAT", Vector2(0, s.y * 0.5 + fs * 0.35), fs, Color(col, k), s.x, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_holo(cc: Vector2) -> void:
	var red := Color(1, 0.16, 0.1)
	draw_arc(cc, 11.0, 0, TAU, 48, red, 1.0, true)
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
		draw_line(cc + d * 11.0, cc + d * 15.0, red, 1.0, true)
	draw_circle(cc, 1.3, red)


func _draw_chevron(cc: Vector2) -> void:
	var col := Color(0.25, 1.0, 0.35)
	var pts := PackedVector2Array([cc + Vector2(-5, 6), cc, cc + Vector2(5, 6)])
	draw_polyline(pts, col, 1.2, true)
	draw_line(cc + Vector2(0, 10), cc + Vector2(0, 28), col, 1.0, true)
	for n in range(1, 3):
		var w := 7.0 - 2.0 * n
		var y := 10.0 + 8.0 * n
		draw_line(cc + Vector2(-w, y), cc + Vector2(w, y), col, 1.0, true)


func _draw_sniper_scope(s: Vector2) -> void:
	var cc := s * 0.5
	var rr := s.y * 0.46
	var thick := s.length()
	draw_circle(cc, rr, Color(0.35, 0.6, 0.75, 0.07))
	draw_arc(cc, rr + thick * 0.5, 0, TAU, 96, Color.BLACK, thick)
	for k in 6:
		draw_arc(cc, rr - 5.0 - 9.0 * k, 0, TAU, 96, Color(0, 0, 0, 0.55 - 0.09 * k), 10.0, true)
	draw_arc(cc, rr, 0, TAU, 96, Color(0.2, 0.22, 0.25), 5.0, true)
	draw_arc(cc, rr + 6.0, 0, TAU, 96, Color(0.06, 0.06, 0.07), 7.0, true)
	var ink := Color(0, 0, 0, 0.95)
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var side := Vector2(-d.y, d.x)
		draw_line(cc + d * 5.0, cc + d * 150.0, ink, 1.5, true)
		if d != Vector2.UP:
			draw_line(cc + d * 150.0, cc + d * rr, ink, 7.0)
		else:
			draw_line(cc + d * 150.0, cc + d * rr, ink, 1.5, true)
		for n in range(1, 6):
			draw_circle(cc + d * (25.0 * n), 2.6, ink)
			draw_line(cc + d * (25.0 * n - 12.5) - side * 4.0, cc + d * (25.0 * n - 12.5) + side * 4.0, ink, 1.0, true)
	draw_circle(cc, 4.5, Color(1, 0.1, 0.1, 0.3))
	draw_circle(cc, 2.0, Color(1, 0.1, 0.1))
	if hit_t > 0.0:
		for d2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(cc + d2 * 14.0, cc + d2 * 26.0, Color(1, 0.8, 0.2) if hit_head else Color(1, 0.2, 0.2), 3.0)


func _draw_marks(a: Actor, s: Vector2) -> void:
	var now = Time.get_ticks_msec() / 1000.0
	for k in game.marks.keys():
		var m: Dictionary = game.marks[k]
		if now > m.until:
			game.marks.erase(k)
			continue
		var t: Actor = game.actors.get(m.target)
		if t != null and t.alive:
			m.pos = t.global_position + Vector3(0, 2.2, 0)
		var col = Color(1, 0.2, 0.15) if m.target >= 0 else Color(1, 0.85, 0.1)
		var p = s * 0.5
		if a.view_cam().is_position_behind(m.pos):
			p = Vector2(s.x * 0.5, s.y - 40.0)
		else:
			p = a.view_cam().unproject_position(m.pos).clamp(Vector2(30, 30), s - Vector2(30, 60))
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -16), p + Vector2(12, 0), p + Vector2(0, 16), p + Vector2(-12, 0)]), col)
		var label = "DUSHMAN" if m.target >= 0 else "METKA"
		_txt("%s %dm" % [label, int(a.global_position.distance_to(m.pos))], p + Vector2(-70, 36), 16, col, 140.0, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_nade_path(a: Actor, s: Vector2) -> void:
	if nade_cancel:
		_txt("BEKOR QILINDI - qo'yib yuboring", Vector2(0, s.y * 0.62), 24, Color(1, 1, 1), s.x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var path: Array = game.nade_path(a.nade_origin(), a.nade_velocity())
	var cam: Camera3D = a.view_cam()
	for i in range(1, path.size()):
		if cam.is_position_behind(path[i - 1]) or cam.is_position_behind(path[i]):
			continue
		draw_line(cam.unproject_position(path[i - 1]), cam.unproject_position(path[i]), Color(1, 0.1, 0.1, 0.9), 5.0, true)
	var last: Vector3 = path[path.size() - 1]
	if not cam.is_position_behind(last):
		draw_arc(cam.unproject_position(last), 18.0, 0, TAU, 24, Color(1, 0.1, 0.1), 4.0)
	_txt("Bekor qilish: pastga suring", Vector2(0, s.y * 0.72), 18, Color(1, 1, 1, 0.8), s.x, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_controls(a: Actor) -> void:
	if GameSettings.show_fps:
		_txt("FPS: %d" % Engine.get_frames_per_second(), Vector2(_vp().x * 0.5 - 60.0, _vp().y - 8.0), 18, Color(0.6, 1.0, 0.6), 120.0, HORIZONTAL_ALIGNMENT_CENTER)
	if not OS.has_feature("mobile") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		pass
	var b = _buttons()
	var active = roles.values()
	for k in b.keys():
		if k == "scope" and a.wpn == 3:
			continue
		var c: Vector2 = b[k][0]
		var r: float = b[k][1]
		if Icons.PANEL_R.has(k):
			var ammo := "%d / %d" % [a.ammo[a.wpn], Actor.W[a.wpn].mag] if a.wpn != 3 else "--"
			Icons.draw_panel(self, k, c, r, a.wpn, ammo, total_kills, "QAYTA YUKLANMOQDA..." if a.reload_t > 0.0 else "")
			continue
		var on = active.has(k) or (k == "crouch" and a.crouched) or (k == "view" and GameSettings.third_person)
		var fill = Color(1, 0.3, 0.2, 0.45) if k == "fire" else Color(1, 1, 1, 0.18)
		if on:
			fill = Color(1, 1, 1, 0.45)
		draw_circle(c, r, fill)
		draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.7), 3.0)
		if k == "nade":
			if nade_mode:
				fill = Color(1, 0.6, 0.1, 0.6)
				draw_circle(c, r, fill)
			_txt(str(a.nades), Vector2(c.x - r, c.y + r * 0.72), 16, Color(1, 0.9, 0.5), r * 2.0, HORIZONTAL_ALIGNMENT_CENTER)
		_draw_bicon(k, c, r, a.wpn)
	# joystick
	if roles.values().has("move"):
		draw_circle(joy_center, 90.0, Color(1, 1, 1, 0.12))
		draw_arc(joy_center, 90.0, 0, TAU, 40, Color(1, 1, 1, 0.5), 3.0)
		var kp = joy_center + (joy_pos - joy_center).limit_length(90.0)
		draw_circle(kp, 38.0, Color(1, 1, 1, 0.4))
	else:
		var s = _vp()
		var hc = Vector2(130, s.y - 130)
		draw_arc(hc, 70.0, 0, TAU, 40, Color(1, 1, 1, 0.25), 3.0)
		draw_circle(hc, 28.0, Color(1, 1, 1, 0.15))


func _draw_minimap(a: Actor) -> void:
	var sz = 230.0
	var org = Vector2(20, 130)
	draw_rect(Rect2(org, Vector2(sz, sz)), Color(0.12, 0.1, 0.07, 0.75))
	draw_rect(Rect2(org, Vector2(sz, sz)), Color(1, 1, 1, 0.35), false, 2.0)
	var br: bool = game.mode == "br"
	var flip = 1.0 if br else (-1.0 if a.team == 1 else 1.0)
	var span := 200.0 if br else 80.0
	var f = func(p: Vector3) -> Vector2:
		return org + Vector2(p.x * flip / span + 0.5, p.z * flip / span + 0.5) * sz
	var area = func(r: Rect2, col: Color) -> void:
		var p0: Vector2 = f.call(Vector3(r.position.x, 0, r.position.y))
		var p1: Vector2 = f.call(Vector3(r.end.x, 0, r.end.y))
		draw_rect(Rect2(p0, p1 - p0).abs(), col)
	if not br:
		area.call(Rect2(-16, 24.5, 32, 11), Color(Actor.tcol(0), 0.45))
		area.call(Rect2(-16, -35.5, 32, 11), Color(Actor.tcol(1), 0.45))
	if Arena.map_id == 0:
		area.call(Rect2(-3, -37, 6, 74), Color(1, 1, 1, 0.12))
		area.call(Rect2(-37, -2.5, 74, 5), Color(1, 1, 1, 0.12))
		area.call(Rect2(-7, -5, 14, 10), Color(1.0, 0.85, 0.3, 0.3))
	for it in Arena.map_items:
		area.call(it[0], (it[1] as Color).lightened(0.2))
	if br:
		# zona doiralari: oq = hozirgi, ko'k = keyingi
		if game.zone_r < 100.0:
			var zc: Vector2 = f.call(Vector3(game.zone_c.x, 0, game.zone_c.y))
			draw_arc(zc, game.zone_r / span * sz, 0, TAU, 48, Color(1, 1, 1, 0.9), 2.0)
		if game.zone_phase < Game.BR_PHASES.size():
			var nc: Vector2 = f.call(Vector3(game.zone_to_c.x, 0, game.zone_to_c.y))
			draw_arc(nc, game.zone_to_r / span * sz, 0, TAU, 48, Color(0.3, 0.6, 1.0), 2.0)
		if game.plane_on:
			# samolyot yo'li (xarita ichidagi qismi) va samolyot
			var pc: Vector3 = game.plane_c
			var pd: Vector3 = game.plane_dir
			var t0 := -400.0
			var t1 := 400.0
			for ax in 2:
				var cv: float = pc.x if ax == 0 else pc.z
				var dv: float = pd.x if ax == 0 else pd.z
				if absf(dv) < 0.0001:
					continue
				var ta := (-100.0 - cv) / dv
				var tb := (100.0 - cv) / dv
				t0 = maxf(t0, minf(ta, tb))
				t1 = minf(t1, maxf(ta, tb))
			if t0 < t1:
				draw_line(f.call(pc + pd * t0), f.call(pc + pd * t1), Color(1, 1, 1, 0.55), 2.0)
			var pp: Vector3 = game.plane_pos
			if absf(pp.x) <= 100.0 and absf(pp.z) <= 100.0:
				draw_circle(f.call(pp), 6.0, Color(1.0, 0.85, 0.2))
	for lb in ([] if br else [["BIZ" if a.team == 0 else "DUSHMAN", Vector3(0, 0, 31)], ["BIZ" if a.team == 1 else "DUSHMAN", Vector3(0, 0, -30)], ["BINO" if Arena.map_id == 0 else ("PORT" if Arena.map_id == 1 else "QISHLOQ"), Vector3(0, 0, 0)]]):
		var lp: Vector2 = f.call(lb[1])
		_txt(lb[0], lp + Vector2(-40, 5), 14, Color.WHITE, 80.0, HORIZONTAL_ALIGNMENT_CENTER)
	if br:
		_txt(Arena.zone_name(a.global_position), org + Vector2(0, sz + 20.0), 18, Color(1, 0.9, 0.5))
		_txt("oq doira = zona, ko'k doira = keyingi zona", org + Vector2(0, sz + 40.0), 13, Color(1, 1, 1, 0.8))
	else:
		_txt(("KO'K" if a.team == 1 else "QIZIL") + " jamoa: " + Arena.zone_name(a.global_position), org + Vector2(0, sz + 20.0), 18, Color(1, 0.9, 0.5))
		_txt("oq = siz, %s = do'st, %s = dushman" % (["qizil", "ko'k"] if a.team == 0 else ["ko'k", "qizil"]), org + Vector2(0, sz + 40.0), 13, Color(1, 1, 1, 0.8))
	var now = Time.get_ticks_msec() / 1000.0
	for o in game.actors.values():
		if not o.alive or o == a:
			continue
		var p: Vector2 = f.call(o.global_position)
		if o.team == a.team:
			if o.downed:
				draw_circle(p, 6.0 + sin(now * 8.0) * 1.5, Color(1.0, 0.15, 0.1))
			else:
				draw_circle(p, 4.0, Actor.tcol(o.team))
		elif now - o.last_fired_t < 1.3:
			draw_circle(p, 4.0, Actor.tcol(o.team))
	for m in game.marks.values():
		var mp: Vector2 = f.call(m.pos)
		draw_arc(mp, 7.0, 0, TAU, 16, Color(1, 0.85, 0.1), 3.0)
	var me: Vector2 = f.call(a.global_position)
	var dirv = Vector2(-sin(a.yaw), -cos(a.yaw)) * flip
	draw_circle(me, 4.5, Color.WHITE)
	draw_line(me, me + dirv * 14.0, Color.WHITE, 2.0)


# ---------------------------------------------------------------- qurol g'ildiragi
func _open_wheel() -> void:
	wheel_open = true
	wheel_sel = WHEEL.find(game.local.wpn)


func _wheel_pos(i: int, c: Vector2, rad: float) -> Vector2:
	var ang = TAU / float(WHEEL.size()) * float(i)
	return c + Vector2(sin(ang), -cos(ang)) * rad


func _draw_wheel(a: Actor) -> void:
	var s = _vp()
	var c = s * 0.5
	draw_circle(c, 235.0, Color(0, 0, 0, 0.55))
	draw_arc(c, 235.0, 0, TAU, 64, Color(1, 1, 1, 0.25), 3.0)
	for i in WHEEL.size():
		var w: int = WHEEL[i]
		var pos = _wheel_pos(i, c, 150.0)
		var sel = (i == wheel_sel)
		var cur = (w == a.wpn)
		draw_circle(pos, 62.0, Color(1.0, 0.55, 0.15, 0.85) if sel else Color(1, 1, 1, 0.14))
		draw_arc(pos, 62.0, 0, TAU, 40, Color(1, 1, 1, 0.95) if cur else Color(1, 1, 1, 0.35), 4.0 if cur else 2.0)
		_draw_wicon(w, pos + Vector2(0, -8), 43.0, Color.WHITE if sel else Color(0.92, 0.94, 1.0))
		_txt(str(Actor.W[w].name), pos + Vector2(-62, 34), 13, Color.WHITE, 124, HORIZONTAL_ALIGNMENT_CENTER)
		_txt(str(i + 1), pos + Vector2(-50, -42), 14, Color(1, 1, 1, 0.6))
	if wheel_sel >= 0:
		var ww: Dictionary = Actor.W[WHEEL[wheel_sel]]
		_txt(str(ww.name), Vector2(c.x - 100, c.y + 8), 30, Color(1, 0.9, 0.5), 200, HORIZONTAL_ALIGNMENT_CENTER)
		if WHEEL[wheel_sel] != 3:
			_txt("%d / %d" % [a.ammo[WHEEL[wheel_sel]], ww.mag], Vector2(c.x - 100, c.y + 40), 20, Color(1, 1, 1, 0.8), 200, HORIZONTAL_ALIGNMENT_CENTER)


# tugma ikonkalari
func _draw_bicon(k: String, c: Vector2, r: float, wpn: int) -> void:
	if k == "swap":
		_draw_wicon(wpn, c, r * 0.62, Color(1, 1, 1, 0.95))
		return
	var d := r * 1.15
	if k == "nade":
		d = r
		c.y -= r * 0.16
	var t := Icons.button(k)
	if t != null:
		draw_texture_rect(t, Rect2(c - Vector2(d, d) * 0.5, Vector2(d, d)), false, Color(1, 1, 1, 0.95))


func _draw_wicon(w: int, c: Vector2, sc: float, col: Color) -> void:
	var t := Icons.weapon(w)
	var sz := Vector2(2.4, 1.0) * sc
	if t != null:
		draw_texture_rect(t, Rect2(c - sz * 0.5, sz), false, col)


# ---------------------------------------------------------------- o'ldirish xabarlari
func _draw_feed(s: Vector2) -> void:
	var ft = ThemeDB.fallback_font
	var y = 88.0
	var right = s.x - 24.0
	for e in feed:
		var al = clampf(float(e[1]) / 0.5, 0.0, 1.0)
		if e.size() < 8:
			_txt(e[0], Vector2(right - 380.0, y + 22.0), 18, Color(e[2], al), 380, HORIZONTAL_ALIGNMENT_RIGHT)
			y += 34.0
			continue
		var head: bool = e[6]
		var wk = ft.get_string_size(e[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var wv = ft.get_string_size(e[3], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var total = 12.0 + wk + 10.0 + 44.0 + (30.0 if head else 0.0) + 10.0 + wv + 12.0
		var x0 = right - total
		sb_feed.bg_color = Color(0.05, 0.07, 0.1, 0.62 * al)
		sb_feed.border_color = Color(1, 0.8, 0.25, al) if bool(e[7]) else Color(1, 1, 1, 0.0)
		draw_style_box(sb_feed, Rect2(x0, y, total, 32.0))
		var x = x0 + 12.0
		_txt(e[0], Vector2(x, y + 23.0), 18, Color(e[2], al))
		x += wk + 10.0
		_draw_wicon(int(e[5]), Vector2(x + 22.0, y + 16.0), 12.0, Color(1, 1, 1, al))
		x += 44.0
		if head:
			_txt("HS", Vector2(x, y + 22.0), 15, Color(1, 0.8, 0.2, al))
			x += 30.0
		x += 10.0
		_txt(e[3], Vector2(x, y + 23.0), 18, Color(e[4], al))
		y += 38.0


func _draw_kill_popup(s: Vector2) -> void:
	if kill_t <= 0.0:
		return
	var al = clampf(kill_t / 0.4, 0.0, 1.0)
	var age = 2.2 - kill_t
	var pop = 1.0 + 0.35 * clampf(1.0 - age / 0.18, 0.0, 1.0)
	var ft = ThemeDB.fallback_font
	var y = s.y * 0.76
	if streak_text != "":
		_txt(streak_text, Vector2(0, y - 34.0), int(26.0 * pop), Color(1.0, 0.6, 0.15, al), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	_txt("O'LDIRDINGIZ", Vector2(0, y), 16, Color(1, 0.35, 0.3, al), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	var fs = int(24.0 * pop)
	var tw = ft.get_string_size(kill_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x = s.x * 0.5 - (tw + 70.0) * 0.5
	_txt(kill_name, Vector2(x, y + 30.0), fs, Color(1, 1, 1, al))
	_draw_wicon(kill_w, Vector2(x + tw + 40.0, y + 20.0), 14.0, Color(1, 1, 1, al))
	if kill_head:
		_txt("BOSHGA OTISH!", Vector2(0, y + 56.0), 18, Color(1, 0.8, 0.2, al), s.x, HORIZONTAL_ALIGNMENT_CENTER)
