extends Node

const PORT := 24565
const DISC_PORT := 24566

var ui: CanvasLayer
var menu_root: Control
var main_box: VBoxContainer
var lobby_box: VBoxContainer
var lobby_label: Label
var start_btn: Button
var home_box: VBoxContainer
var mp_box: VBoxContainer
var settings_ui: Control = null
var ip_edit: LineEdit
var status: Label
var preview_holder: Node3D
var preview_model: Node3D
var char_id := 0
var game: Game = null
var peers := {}
var hosting := false
var in_lobby := false
var mode := "5v5"
var udp_send := PacketPeerUDP.new()
var udp_listen := PacketPeerUDP.new()
var bcast_t := 0.0


func _ready() -> void:
	randomize()
	GameSettings.load_cfg()
	Arena.pregen()
	ui = CanvasLayer.new()
	add_child(ui)
	_build_menu()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_conn_failed)
	multiplayer.server_disconnected.connect(_on_server_lost)
	udp_listen.bind(DISC_PORT)


# F11, Win+F11 va Win+Fn+F11 (hammasi F11 bo'lib keladi): to'liq ekranni yoqadi/o'chiradi
func _input(e: InputEvent) -> void:
	if not (OS.has_feature("windows") or OS.has_feature("linuxbsd")) or OS.has_feature("mobile"):
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F11:
		var m := DisplayServer.window_get_mode()
		if m == DisplayServer.WINDOW_MODE_FULLSCREEN or m == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- UI
func _btn(txt: String, col: Color, cb: Callable, h := 46) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_size_override("font_size", 19)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.border_width_bottom = 3
	sb.border_color = col.darkened(0.45)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 4
	var sp: StyleBoxFlat = sb.duplicate()
	sp.bg_color = col.lightened(0.25)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sp)
	b.add_theme_stylebox_override("pressed", sp)
	b.add_theme_stylebox_override("focus", sb)
	b.pressed.connect(cb)
	return b


func _lbl(t: String, size: int, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


func _menu_btn(txt: String, accent: Color, cb: Callable, h := 60) -> Button:
	var b := Button.new()
	b.text = txt
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.15, 0.21, 0.95)
	sb.set_corner_radius_all(10)
	sb.border_width_left = 6
	sb.border_color = accent
	sb.content_margin_left = 20
	sb.content_margin_right = 14
	var sh: StyleBoxFlat = sb.duplicate()
	sh.bg_color = Color(0.2, 0.25, 0.34, 1.0)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sh)
	b.add_theme_stylebox_override("focus", sb)
	b.pressed.connect(cb)
	return b


func _show_home() -> void:
	home_box.visible = true
	mp_box.visible = false


func _show_mp() -> void:
	home_box.visible = false
	mp_box.visible = true


func _build_menu() -> void:
	menu_root = Control.new()
	menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(menu_root)
	var bg := TextureRect.new()
	var bgr := Gradient.new()
	bgr.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	bgr.colors = PackedColorArray([Color(0.22, 0.11, 0.05), Color(0.05, 0.07, 0.11), Color(0.02, 0.03, 0.05)])
	var bgt := GradientTexture2D.new()
	bgt.gradient = bgr
	bgt.fill_from = Vector2(0, 0.2)
	bgt.fill_to = Vector2(1, 0.9)
	bg.texture = bgt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_root.add_child(bg)
	var logo := TextureRect.new()
	logo.texture = load("res://icon.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.custom_minimum_size = Vector2(420, 420)
	logo.modulate = Color(1, 1, 1, 0.07)
	logo.position = Vector2(-60, 330)
	logo.size = Vector2(420, 420)
	menu_root.add_child(logo)
	var mc := MarginContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + k, 40)
	for k in ["top", "bottom"]:
		mc.add_theme_constant_override("margin_" + k, 20)
	menu_root.add_child(mc)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 40)
	mc.add_child(hb)

	# ---- chap ustun: sarlavha + menyu
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(500, 0)
	left.add_theme_constant_override("separation", 6)
	hb.add_child(left)
	left.add_child(_lbl("ZARBA", 72, Color(1.0, 0.55, 0.15)))
	left.add_child(_lbl("5 ga 5 taktik otishma", 20, Color(0.8, 0.85, 0.9)))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	left.add_child(gap)
	var panel := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.06, 0.08, 0.12, 0.88)
	psb.set_corner_radius_all(20)
	psb.set_border_width_all(2)
	psb.border_color = Color(1.0, 0.55, 0.15, 0.55)
	psb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", psb)
	left.add_child(panel)
	var right := VBoxContainer.new()
	panel.add_child(right)
	main_box = VBoxContainer.new()
	right.add_child(main_box)

	# asosiy menyu
	home_box = VBoxContainer.new()
	home_box.add_theme_constant_override("separation", 10)
	main_box.add_child(home_box)
	home_box.add_child(_menu_btn("O'YNASH  (botlarga qarshi)", Color(0.2, 0.7, 0.3), _show_maps.bind(_start_offline), 64))
	home_box.add_child(_menu_btn("KO'P O'YINCHI  (Wi-Fi / hotspot)", Color(1.0, 0.55, 0.15), _show_mp, 64))
	home_box.add_child(_menu_btn("SOZLAMALAR", Color(0.35, 0.55, 0.95), _open_settings, 64))
	home_box.add_child(_menu_btn("CHIQISH", Color(0.8, 0.25, 0.25), func(): get_tree().quit(), 50))

	# ko'p o'yinchi bo'limi
	mp_box = VBoxContainer.new()
	mp_box.add_theme_constant_override("separation", 8)
	mp_box.visible = false
	main_box.add_child(mp_box)
	var mp_head := HBoxContainer.new()
	mp_head.add_theme_constant_override("separation", 12)
	mp_box.add_child(mp_head)
	var back := _btn("< ORQAGA", Color(0.3, 0.3, 0.38), _show_home, 42)
	back.custom_minimum_size = Vector2(140, 42)
	back.add_theme_font_size_override("font_size", 17)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mp_head.add_child(back)
	var mp_title := _lbl("KO'P O'YINCHI", 24, Color(1.0, 0.55, 0.15))
	mp_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	mp_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mp_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mp_head.add_child(mp_title)
	mp_box.add_child(_lbl("1. SERVER OCHISH", 16, Color(0.6, 0.7, 0.8)))
	var srv_row := HBoxContainer.new()
	srv_row.add_theme_constant_override("separation", 8)
	mp_box.add_child(srv_row)
	var b55 := _btn("SERVER 5v5", Color(0.8, 0.35, 0.1), func(): _host("5v5"), 50)
	b55.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srv_row.add_child(b55)
	var b11 := _btn("SERVER 1v1", Color(0.7, 0.2, 0.2), func(): _host("1v1"), 50)
	b11.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srv_row.add_child(b11)
	mp_box.add_child(_lbl("Bir telefon hotspot yoqib server ochadi. 5v5 da 10 tagacha o'yinchi, bo'sh joyga botlar qo'yiladi.", 14, Color(0.75, 0.78, 0.82)))
	mp_box.add_child(HSeparator.new())
	mp_box.add_child(_lbl("2. SERVERGA ULANISH", 16, Color(0.6, 0.7, 0.8)))
	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 8)
	mp_box.add_child(join_row)
	ip_edit = LineEdit.new()
	ip_edit.text = "192.168.43.1"
	ip_edit.placeholder_text = "Server IP"
	ip_edit.custom_minimum_size = Vector2(0, 46)
	ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip_edit.add_theme_font_size_override("font_size", 20)
	ip_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	join_row.add_child(ip_edit)
	var jb := _btn("ULANISH", Color(0.2, 0.4, 0.8), _join, 46)
	jb.custom_minimum_size = Vector2(150, 46)
	join_row.add_child(jb)
	status = _lbl("Server qidirilmoqda...", 15, Color(1, 0.85, 0.4))
	mp_box.add_child(status)

	# lobbi
	lobby_box = VBoxContainer.new()
	lobby_box.add_theme_constant_override("separation", 10)
	lobby_box.visible = false
	right.add_child(lobby_box)
	lobby_label = _lbl("", 19)
	lobby_box.add_child(lobby_label)
	start_btn = _btn("O'YINNI BOSHLASH", Color(0.15, 0.6, 0.25), _show_maps.bind(_on_start, false), 56)
	lobby_box.add_child(start_btn)
	lobby_box.add_child(_btn("BEKOR QILISH", Color(0.5, 0.2, 0.2), func(): back_to_menu(""), 44))

	# statistika
	var stats := _lbl(GameSettings.stats_text(), 16, Color(1, 0.9, 0.5))
	left.add_child(stats)
	menu_root.visibility_changed.connect(func() -> void: stats.text = GameSettings.stats_text())

	# ---- o'ng ustun: personaj
	var pv := VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_theme_constant_override("separation", 10)
	hb.add_child(pv)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svc.custom_minimum_size = Vector2(300, 300)
	pv.add_child(svc)
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	svc.add_child(sv)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.05, 3.4)
	cam.fov = 40.0
	sv.add_child(cam)
	cam.look_at(Vector3(0, 0.95, 0))
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30, 25, 0)
	sv.add_child(light)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.8)
	var we := WorldEnvironment.new()
	we.environment = env
	sv.add_child(we)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-2.0, 2.0, -2.0)
	rim.light_color = Color(1.0, 0.55, 0.2)
	rim.light_energy = 3.0
	rim.omni_range = 8.0
	sv.add_child(rim)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.9
	dm.bottom_radius = 0.95
	dm.height = 0.05
	disc.mesh = dm
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.12, 0.13, 0.16)
	dmat.metallic = 0.7
	dmat.roughness = 0.35
	disc.material_override = dmat
	disc.position.y = -0.03
	sv.add_child(disc)
	preview_holder = Node3D.new()
	sv.add_child(preview_holder)
	pv.add_child(_lbl("PERSONAJ TANLANG", 16, Color(0.6, 0.7, 0.8)))
	var chars := HBoxContainer.new()
	chars.add_theme_constant_override("separation", 10)
	pv.add_child(chars)
	var grp := ButtonGroup.new()
	var texts := ["SHER\nHP 130 - kuchli", "BURGUT\nHP 90 - tez"]
	for i in 2:
		var cb := Button.new()
		cb.toggle_mode = true
		cb.button_group = grp
		cb.button_pressed = (i == 0)
		cb.text = texts[i]
		cb.custom_minimum_size = Vector2(0, 56)
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.add_theme_font_size_override("font_size", 16)
		var idx := i
		cb.pressed.connect(func(): _set_char(idx))
		chars.add_child(cb)
	_set_char(0)


func _open_settings() -> void:
	if settings_ui != null:
		return
	settings_ui = GameSettings.build_panel(func() -> void:
		settings_ui.queue_free()
		settings_ui = null
	)
	ui.add_child(settings_ui)


func _set_char(i: int) -> void:
	char_id = i
	if preview_model:
		preview_model.queue_free()
	preview_model = Actor.build_model(i, 1 if i == 0 else 0)
	preview_holder.add_child(preview_model)
	var g := Actor.make_gun(1)
	var holder: Node3D = preview_model.get_meta("holder")
	holder.add_child(g)


func _set_status(t: String) -> void:
	status.text = t


func local_ips() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.contains(":") or a.begins_with("127.") or a.begins_with("169.254"):
			continue
		out.append(a)
	return out


func _process(delta: float) -> void:
	# klaviatura ochilganda IP maydoni tepaga chiqadi
	var up := 0.0
	if menu_root.visible and ip_edit.has_focus() and DisplayServer.virtual_keyboard_get_height() > 0:
		up = minf(0.0, 40.0 - (ip_edit.global_position.y - menu_root.position.y))
	menu_root.position.y = lerpf(menu_root.position.y, up, minf(1.0, delta * 12.0))
	if preview_holder and menu_root.visible:
		preview_holder.rotation.y += delta * 0.8
	if not hosting:
		while udp_listen.get_available_packet_count() > 0:
			var msg := udp_listen.get_packet().get_string_from_utf8()
			var ip := udp_listen.get_packet_ip()
			if msg.begins_with("ZARBA|") and game == null:
				if not ip_edit.has_focus():
					ip_edit.text = ip
				var parts := msg.split("|")
				_set_status("Server topildi: %s  (%s)" % [ip, parts[1] if parts.size() > 1 else ""])
	elif in_lobby:
		bcast_t -= delta
		if bcast_t <= 0.0:
			bcast_t = 1.0
			_broadcast()


func _broadcast() -> void:
	var msg := ("ZARBA|%s|%d" % [mode, peers.size()]).to_utf8_buffer()
	var dests := ["255.255.255.255"]
	for ip in local_ips():
		var p := String(ip).split(".")
		if p.size() == 4:
			dests.append("%s.%s.%s.255" % [p[0], p[1], p[2]])
	udp_send.set_broadcast_enabled(true)
	for d in dests:
		udp_send.set_dest_address(d, DISC_PORT)
		udp_send.put_packet(msg)


# ---------------------------------------------------------------- flow
func make_setup(pc: Dictionary, m: String) -> Array:
	swap_sides = randi() % 2
	var out := []
	var cnt := [0, 0]
	var order: Array = [1]
	for k in pc.keys():
		if k != 1:
			order.append(k)
	var i := 0
	for pid in order:
		var t := 0 if i == 0 else (1 if i % 2 == 1 else 0)
		if cnt[t] >= 5:
			t = 1 - t
		if cnt[t] >= 5:
			continue
		out.append(_entry(t, cnt[t], int(pc.get(pid, 0)), pid))
		cnt[t] += 1
		i += 1
	if m == "5v5":
		for t in 2:
			while cnt[t] < 5:
				out.append(_entry(t, cnt[t], randi() % 2, 0))
				cnt[t] += 1
	return out


var swap_sides := 0


func _entry(t: int, n: int, ch: int, pid: int) -> Dictionary:
	var aid := t * 5 + n
	t = t ^ swap_sides
	return {
		"aid": aid, "team": t, "char": ch, "peer": pid,
		"pos": Vector3(-12.0 + n * 6.0, 0.3, 30.0 if t == 0 else -30.0),
		"yaw": 0.0 if t == 0 else PI,
	}


func _start_offline() -> void:
	multiplayer.multiplayer_peer = null
	if Arena.map_id == 3:
		launch(make_br_setup(), "br")
		return
	var pc := {1: char_id}
	launch(make_setup(pc, "5v5"), "5v5")


# Battle royale: 10 ta jamoa x 5 kishi. Siz (aid 0) + 4 ta bot do'stingiz, qolgan 9 jamoa dushman.
# Hamma samolyotdan parashut bilan tushadi (samolyot Game ichida uchadi).
func make_br_setup() -> Array:
	var out := []
	for i in 50:
		var sq := floori(i / 5.0)
		out.append({
			"aid": i, "team": 0 if sq == 0 else 1, "squad": sq,
			"char": char_id if i == 0 else randi() % 2,
			"peer": 1 if i == 0 else 0,
			"pos": Vector3.ZERO, "yaw": 0.0,
		})
	return out


func _host(m: String) -> void:
	mode = m
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(PORT, 1 if m == "1v1" else 9)
	if err != OK:
		_set_status("Server ochilmadi (xato %d)" % err)
		return
	multiplayer.multiplayer_peer = p
	hosting = true
	in_lobby = true
	peers = {}
	_update_lobby()
	main_box.visible = false
	lobby_box.visible = true


func _update_lobby() -> void:
	var t := "SERVER TAYYOR (%s)\n" % ("1 ga 1" if mode == "1v1" else "5v5 + botlar")
	t += "IP: %s\n" % ", ".join(local_ips())
	t += "O'yinchilar: %d (siz bilan %d)" % [peers.size(), peers.size() + 1]
	if mode == "5v5":
		t += "\nBo'sh o'rinlarni botlar to'ldiradi."
	lobby_label.text = t
	start_btn.disabled = (mode == "1v1" and peers.size() < 1)
	start_btn.text = "O'YINNI BOSHLASH" if peers.size() > 0 else "YOLG'IZ BOSHLASH (botlar bilan)"


func _on_start() -> void:
	if not hosting or (mode == "1v1" and peers.is_empty()):
		return
	if not hosting:
		return
	if Arena.map_id == 3:
		Arena.map_id = 0
	var pc := {1: char_id}
	for k in peers.keys():
		pc[k] = peers[k]
	var setup := make_setup(pc, mode)
	multiplayer.multiplayer_peer.refuse_new_connections = true
	rpc("net_begin", setup, mode, Arena.map_id)
	launch(setup, mode)


func _join() -> void:
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(ip_edit.text.strip_edges(), PORT)
	if err != OK:
		_set_status("Ulanib bo'lmadi (xato %d)" % err)
		return
	multiplayer.multiplayer_peer = p
	_set_status("Ulanmoqda: %s ..." % ip_edit.text)


func _on_peer_connected(_id: int) -> void:
	pass


func _on_peer_disconnected(id: int) -> void:
	peers.erase(id)
	if game != null:
		game.on_peer_left(id)
	elif in_lobby:
		_update_lobby()


func _on_connected() -> void:
	rpc_id(1, "net_hello", char_id)
	_set_status("Ulandi! Host o'yinni boshlashini kuting...")


func _on_conn_failed() -> void:
	multiplayer.multiplayer_peer = null
	_set_status("Ulanish muvaffaqiyatsiz. IP va hotspotni tekshiring.")


func _on_server_lost() -> void:
	back_to_menu("Server uzildi")


@rpc("any_peer", "call_remote", "reliable")
func net_hello(ch: int) -> void:
	if not hosting:
		return
	peers[multiplayer.get_remote_sender_id()] = ch
	_update_lobby()
	if mode == "1v1":
		get_tree().create_timer(0.8).timeout.connect(_show_maps.bind(_on_start, false))


@rpc("any_peer", "call_remote", "reliable")
func net_begin(setup: Array, m: String, map: int) -> void:
	Arena.map_id = clampi(map, 0, Arena.MAP_NAMES.size() - 1)
	launch(setup, m)


func launch(setup: Array, m: String) -> void:
	_close_maps()
	in_lobby = false
	menu_root.visible = false
	if game != null:
		remove_child(game)
		game.queue_free()
		game = null
	var g := Game.new()
	g.name = "Game"
	g.setup = setup
	g.mode = m
	g.my_peer = multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	g.net_on = multiplayer.multiplayer_peer is ENetMultiplayerPeer
	g.exit_requested.connect(func(): back_to_menu(""))
	add_child(g)
	game = g


func back_to_menu(msg: String) -> void:
	_close_maps()
	if game != null:
		remove_child(game)
		game.queue_free()
		game = null
	multiplayer.multiplayer_peer = null
	hosting = false
	in_lobby = false
	peers = {}
	menu_root.visible = true
	main_box.visible = true
	_show_home()
	lobby_box.visible = false
	_set_status(msg if msg != "" else "Server qidirilmoqda...")


# ---------------------------------------------------------------- xarita tanlash
var map_picker: Control


func _close_maps() -> void:
	if map_picker != null:
		map_picker.queue_free()
		map_picker = null


func _show_maps(start: Callable, allow_br := true) -> void:
	_close_maps()
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.06, 0.09, 0.97)
	menu_root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_picker = dim
	var center := CenterContainer.new()
	dim.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	center.add_child(vb)
	var title := _lbl("XARITANI TANLANG", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	vb.add_child(row)
	var chosen := Arena.map_id
	for i in Arena.MAP_NAMES.size():
		if i == 3 and not allow_br:
			continue
		var card := VBoxContainer.new()
		row.add_child(card)
		var view := _map_preview(i)
		card.add_child(view)
		var pick := func() -> void:
			Arena.map_id = i
			_close_maps()
			start.call()
		card.add_child(_btn(Arena.MAP_NAMES[i], Color(0.15, 0.6, 0.25), pick, 60))
		view.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				pick.call())
	Arena.map_id = chosen
	vb.add_child(_btn("ORQAGA", Color(0.8, 0.25, 0.25), _close_maps, 50))


# xaritaning haqiqiy 3D ko'rinishi: bir marta chiziladi, keyin muzlatiladi
func _map_preview(id: int) -> TextureRect:
	var view := TextureRect.new()
	view.custom_minimum_size = Vector2(300, 200)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var sv := SubViewport.new()
	sv.size = Vector2i(480, 320)
	sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.add_child(sv)
	var world := Node3D.new()
	sv.add_child(world)
	Arena.map_id = id
	Arena.build(world)
	for c in world.get_children():
		if c is WorldEnvironment:
			c.environment.fog_enabled = false
		elif c is CPUParticles3D:
			c.visible = false
	var cam := Camera3D.new()
	cam.fov = 40.0
	sv.add_child(cam)
	if id == 3:
		cam.look_at_from_position(Vector3(0, 138, 112), Vector3(0, 0, 6))
	else:
		cam.look_at_from_position(Vector3(0, 75, 62), Vector3(0, 0, 3))
	cam.current = true
	view.texture = sv.get_texture()
	get_tree().create_timer(0.6).timeout.connect(func() -> void:
		if is_instance_valid(sv):
			sv.render_target_update_mode = SubViewport.UPDATE_DISABLED)
	return view
