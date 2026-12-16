extends Node

const PORT := 24565
const DISC_PORT := 24566

var ui: CanvasLayer
var menu_root: Control
var main_box: VBoxContainer
var lobby_box: VBoxContainer
var lobby_label: Label
var start_btn: Button
var gfx_btn: Button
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
	ui = CanvasLayer.new()
	add_child(ui)
	_build_menu()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_conn_failed)
	multiplayer.server_disconnected.connect(_on_server_lost)
	udp_listen.bind(DISC_PORT)


# ---------------------------------------------------------------- UI
func _btn(txt: String, col: Color, cb: Callable, h := 60) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_size_override("font_size", 22)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.border_width_bottom = 4
	sb.border_color = col.darkened(0.45)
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

	# chap ustun
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(430, 0)
	left.add_theme_constant_override("separation", 6)
	hb.add_child(left)
	left.add_child(_lbl("ZARBA", 84, Color(1.0, 0.55, 0.15)))
	left.add_child(_lbl("5 ga 5 taktik otishma", 22, Color(0.8, 0.85, 0.9)))
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(430, 270)
	left.add_child(svc)
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.size = Vector2i(430, 270)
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
	var chars := HBoxContainer.new()
	chars.add_theme_constant_override("separation", 10)
	left.add_child(chars)
	var grp := ButtonGroup.new()
	var texts := ["SHER\nHP 130 - kuchli, sekin", "BURGUT\nHP 90 - tez, chaqqon"]
	for i in 2:
		var cb := Button.new()
		cb.toggle_mode = true
		cb.button_group = grp
		cb.button_pressed = (i == 0)
		cb.text = texts[i]
		cb.custom_minimum_size = Vector2(205, 74)
		cb.add_theme_font_size_override("font_size", 17)
		var idx := i
		cb.pressed.connect(func(): _set_char(idx))
		chars.add_child(cb)
	_set_char(0)

	# o'ng ustun
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.06, 0.08, 0.12, 0.88)
	psb.set_corner_radius_all(22)
	psb.set_border_width_all(2)
	psb.border_color = Color(1, 1, 1, 0.1)
	psb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", psb)
	hb.add_child(panel)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(right)
	main_box = VBoxContainer.new()
	main_box.add_theme_constant_override("separation", 10)
	right.add_child(main_box)
	main_box.add_child(_lbl("O'YIN TURI", 20, Color(0.6, 0.7, 0.8)))
	main_box.add_child(_btn("BOTLARGA QARSHI  (5v5, oflayn)", Color(0.15, 0.55, 0.25), _start_offline))
	main_box.add_child(_btn("HOTSPOT SERVER  5v5  (10 tagacha odam + botlar)", Color(0.8, 0.35, 0.1), func(): _host("5v5")))
	main_box.add_child(_btn("HOTSPOT SERVER  1 ga 1", Color(0.7, 0.2, 0.2), func(): _host("1v1")))
	gfx_btn = _btn("", Color(0.3, 0.3, 0.38), _cycle_gfx, 46)
	main_box.add_child(gfx_btn)
	_update_gfx()
	main_box.add_child(HSeparator.new())
	main_box.add_child(_lbl("HOTSPOT / WI-FI ORQALI ULANISH", 20, Color(0.6, 0.7, 0.8)))
	main_box.add_child(_lbl("Bir telefon hotspot yoqib SERVER ochadi. Ikkinchisi shu hotspotga ulanadi va server avtomatik topiladi (yoki IP kiriting).", 16, Color(0.75, 0.78, 0.82)))
	ip_edit = LineEdit.new()
	ip_edit.text = "192.168.43.1"
	ip_edit.placeholder_text = "Server IP"
	ip_edit.custom_minimum_size = Vector2(0, 54)
	ip_edit.add_theme_font_size_override("font_size", 24)
	main_box.add_child(ip_edit)
	main_box.add_child(_btn("ULANISH", Color(0.2, 0.4, 0.8), _join))
	status = _lbl("Server qidirilmoqda...", 18, Color(1, 0.85, 0.4))
	main_box.add_child(status)

	lobby_box = VBoxContainer.new()
	lobby_box.add_theme_constant_override("separation", 12)
	lobby_box.visible = false
	right.add_child(lobby_box)
	lobby_label = _lbl("", 24)
	lobby_box.add_child(lobby_label)
	start_btn = _btn("O'YINNI BOSHLASH", Color(0.15, 0.6, 0.25), _on_start, 70)
	lobby_box.add_child(start_btn)
	lobby_box.add_child(_btn("BEKOR QILISH", Color(0.5, 0.2, 0.2), func(): back_to_menu("")))


func _cycle_gfx() -> void:
	Arena.quality = (Arena.quality + 2) % 3
	_update_gfx()


func _update_gfx() -> void:
	gfx_btn.text = "GRAFIKA: " + ["PAST (tez)", "O'RTA (soyalar)", "YUQORI (soya + silliqlash + yorug'lik)"][Arena.quality]


func _set_char(i: int) -> void:
	char_id = i
	if preview_model:
		preview_model.queue_free()
	preview_model = Actor.build_model(i, 0)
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
	if preview_holder and menu_root.visible:
		preview_holder.rotation.y += delta * 0.8
	if not hosting:
		while udp_listen.get_available_packet_count() > 0:
			var msg := udp_listen.get_packet().get_string_from_utf8()
			var ip := udp_listen.get_packet_ip()
			if msg.begins_with("ZARBA|") and game == null:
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


func _entry(t: int, n: int, ch: int, pid: int) -> Dictionary:
	return {
		"aid": t * 5 + n, "team": t, "char": ch, "peer": pid,
		"pos": Vector3(-12.0 + n * 6.0, 0.3, 30.0 if t == 0 else -30.0),
		"yaw": 0.0 if t == 0 else PI,
	}


func _start_offline() -> void:
	multiplayer.multiplayer_peer = null
	var pc := {1: char_id}
	launch(make_setup(pc, "5v5"), "5v5")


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
	var t := "SERVER TAYYOR  (%s)\n\n" % ("1 ga 1" if mode == "1v1" else "5v5 + botlar")
	t += "Do'stingiz hotspotga ulanib, 'ULANISH' bossin.\nIP manzil: %s\n\n" % ", ".join(local_ips())
	t += "Ulangan o'yinchilar: %d  (siz bilan %d)\n" % [peers.size(), peers.size() + 1]
	if mode == "5v5":
		t += "Jamoalar avtomatik bo'linadi (5 ga 5). Bo'sh o'rinlarni botlar to'ldiradi."
	lobby_label.text = t
	start_btn.disabled = (mode == "1v1" and peers.size() < 1)
	start_btn.text = "O'YINNI BOSHLASH" if peers.size() > 0 else "YOLG'IZ BOSHLASH (botlar bilan)"


func _on_start() -> void:
	if not hosting:
		return
	var pc := {1: char_id}
	for k in peers.keys():
		pc[k] = peers[k]
	var setup := make_setup(pc, mode)
	multiplayer.multiplayer_peer.refuse_new_connections = true
	rpc("net_begin", setup, mode)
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
		get_tree().create_timer(0.8).timeout.connect(_on_start)


@rpc("any_peer", "call_remote", "reliable")
func net_begin(setup: Array, m: String) -> void:
	launch(setup, m)


func launch(setup: Array, m: String) -> void:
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
	lobby_box.visible = false
	_set_status(msg if msg != "" else "Server qidirilmoqda...")
