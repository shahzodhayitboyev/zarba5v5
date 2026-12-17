class_name Game
extends Node3D

signal exit_requested

const KILL_LIMIT := 30

var setup: Array = []
var mode := "5v5"
var my_peer := 1
var net_on := false
var actors := {}
var local: Actor = null
var hud: Hud
var scores := [0, 0]
var frozen := true
var count_t := 3.5
var match_over := false
var sync_t := 0.0
var waypoints: Array = []
var sounds := {}
var settings_open := false
var settings_ui: Node = null

var is_host: bool:
	get:
		return (not net_on) or multiplayer.is_server()


func _ready() -> void:
	var res = [0.6, 0.8, 1.0][Arena.quality]
	get_viewport().scaling_3d_scale = res if OS.has_feature("mobile") else 1.0
	get_viewport().msaa_3d = Viewport.MSAA_2X if Arena.quality >= 2 else Viewport.MSAA_DISABLED
	_dyn_base = res if OS.has_feature("mobile") else 1.0
	_dyn_cur = _dyn_base
	if OS.has_feature("mobile"):
		RenderingServer.directional_shadow_atlas_set_size(1024 if Arena.quality <= 1 else 2048, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW if Arena.quality <= 1 else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	for s in setup:
		if int(s.peer) == my_peer:
			Actor.my_team = int(s.team)
	waypoints = Arena.build(self)
	if mode == "br":
		_br_plane_setup()
	_build_sounds()
	get_tree().create_timer(0.5).timeout.connect(_prewarm)
	for s in setup:
		_spawn(s)
	hud = Hud.new()
	hud.game = self
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mode == "br":
		_br_init()


var _dyn_base := 1.0
var _dyn_cur := 1.0
var _dyn_t := 0.0
var _dyn_frames := 0
var _dyn_good := 0
var _dyn_warm := 3.0


# Telefon sekinlashsa 3D ruxsatni avtomatik pasaytiradi, yengillashsa qaytaradi
func _auto_res(delta: float) -> void:
	if not OS.has_feature("mobile"):
		return
	if _dyn_warm > 0.0:
		_dyn_warm -= delta
		return
	_dyn_t += delta
	_dyn_frames += 1
	if _dyn_t < 1.5:
		return
	var fps := float(_dyn_frames) / _dyn_t
	_dyn_t = 0.0
	_dyn_frames = 0
	var target := _dyn_cur
	if fps < 49.0:
		_dyn_good = 0
		target = maxf(0.5, _dyn_cur - 0.1)
	elif fps > 57.0:
		_dyn_good += 1
		if _dyn_good >= 3:
			_dyn_good = 0
			target = minf(_dyn_base, _dyn_cur + 0.05)
	else:
		_dyn_good = 0
	if absf(target - _dyn_cur) > 0.001:
		_dyn_cur = target
		get_viewport().scaling_3d_scale = _dyn_cur


func _process(delta: float) -> void:
	_auto_res(delta)
	var t := Time.get_ticks_msec() / 1000.0
	for f in get_tree().get_nodes_in_group("flag"):
		f.rotation.y = sin(t * 1.7 + f.position.x) * 0.22
	if Arena.cloud_mat != null:
		Arena.cloud_mat.uv1_offset.x += delta * 0.0015


var stats_saved := false


# o'yin natijasini umumiy statistikaga bir marta qo'shadi
func _save_stats() -> void:
	if stats_saved or local == null:
		return
	stats_saved = true
	GameSettings.st_games += 1
	GameSettings.st_kills += local.kills
	GameSettings.st_deaths += local.deaths
	GameSettings.st_assists += local.assists
	GameSettings.save_cfg()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	_save_stats()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _spawn(s: Dictionary) -> void:
	var a := Actor.new()
	a.game = self
	a.aid = int(s.aid)
	a.team = int(s.team)
	a.char_id = int(s.char)
	a.peer = int(s.peer)
	a.squad = int(s.get("squad", int(s.team)))
	a.name = "A%d" % a.aid
	a.is_local = (a.peer != 0 and a.peer == my_peer)
	a.ai_on = (a.peer == 0 and is_host)
	a.display_name = ("BOT %d" % (a.aid + 1)) if a.peer == 0 else ("DO'ST %d" % (a.aid + 1))
	add_child(a)
	var spos: Vector3 = s.pos
	var syaw := float(s.yaw)
	if mode == "br":
		spos = plane_pos  # hamma samolyotda boshlaydi
		syaw = atan2(-plane_dir.x, -plane_dir.z)
	a.init_actor(spos, syaw)
	actors[a.aid] = a
	if a.is_local:
		local = a


# ---------------------------------------------------------------- helpers
func bc(m: String, args: Array = []) -> void:
	callv(m, args)
	if net_on and multiplayer.is_server():
		callv("rpc", [m] + args)


func to_host(m: String, args: Array = []) -> void:
	if is_host:
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)


func random_waypoint(team: int, from := Vector3.ZERO, sq := -1) -> Vector3:
	if mode == "br":
		return _br_waypoint(from, sq)
	var enemy_sign := -1.0 if team == 0 else 1.0
	for i in 6:
		var p: Vector3 = waypoints[randi() % waypoints.size()]
		if randf() < 0.6 and signf(p.z) != enemy_sign:
			continue
		return p + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
	return waypoints[randi() % waypoints.size()]


func los(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func spawn_point(team: int, slot := 2) -> Vector3:
	return Vector3(-12.0 + slot * 6.0, 0.3, 30.0 if team == 0 else -30.0)


func shoot_ray(a: Actor, origin: Vector3, dir: Vector3, w: Dictionary, dmg_mul: float) -> void:
	var to := origin + dir * float(w.range)
	var q := PhysicsRayQueryParameters3D.create(origin, to, 3, [a.get_rid()])
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var hit_aid := -1
	var dmg := 0
	var head := false
	var end := to
	if not r.is_empty():
		end = r.position
		var c = r.collider
		if c is Actor and a.is_enemy(c) and c.alive:
			hit_aid = c.aid
			head = r.position.y > c.global_position.y + 1.45 - 0.5 * c.crouch_k
			dmg = int(round(float(w.dmg) * (2.0 if head else 1.0) * dmg_mul))
	a.last_fired_t = Time.get_ticks_msec() / 1000.0
	var muzzle := origin + dir * 0.7 + Vector3(0, -0.12, 0)
	to_host("on_fire", [a.aid, muzzle, end, a.wpn, hit_aid, dmg, head])


# ---------------------------------------------------------------- granata
const NADE_FUSE := 2.0
const NADE_STEP := 1.0 / 30.0
const NADE_RADIUS := 6.0
const NADE_DMG := 110.0


# Chiziq ham, uchayotgan granata ham shu hisobdan foydalanadi
func nade_path(pos: Vector3, vel: Vector3) -> Array:
	var space := get_world_3d().direct_space_state
	var pts: Array = [pos]
	for i in int(NADE_FUSE / NADE_STEP):
		vel.y -= 14.0 * NADE_STEP
		var next := pos + vel * NADE_STEP
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos, next, 1))
		if r.is_empty():
			pos = next
		else:
			pos = r.position + r.normal * 0.08
			vel = vel.bounce(r.normal) * 0.45
		pts.append(pos)
	return pts


@rpc("any_peer", "call_remote", "reliable")
func on_nade(aid: int, pos: Vector3, vel: Vector3) -> void:
	var a: Actor = actors.get(aid)
	if a == null or not a.alive or match_over:
		return
	bc("fx_nade", [aid, pos, vel])


@rpc("any_peer", "call_remote", "reliable")
func fx_nade(aid: int, pos: Vector3, vel: Vector3) -> void:
	var path := nade_path(pos, vel)
	var m := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.1
	mesh.height = 0.2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.3, 0.12)
	mesh.material = mat
	m.mesh = mesh
	add_child(m)
	m.global_position = pos
	var tw := m.create_tween()
	for i in range(1, path.size()):
		tw.tween_property(m, "global_position", path[i], NADE_STEP)
	tw.finished.connect(func() -> void:
		_explode(aid, m.global_position)
		m.queue_free()
	)


func _explode(aid: int, p: Vector3) -> void:
	_blast(p)
	play_sound("sniper", p, 8.0)
	var thrower: Actor = actors.get(aid)
	if not is_host or match_over or thrower == null:
		return
	var from := p + Vector3(0, 0.3, 0)
	for v in actors.values():
		if not v.alive or not thrower.is_enemy(v):
			continue
		var at: Vector3 = v.global_position if (v.is_local or v.ai_on) else v.net_pos
		var target := at + Vector3(0, 1.0, 0)
		var d := from.distance_to(target)
		if d < NADE_RADIUS and los(from, target):
			apply_damage(v.aid, int(NADE_DMG * (1.0 - d / NADE_RADIUS)), aid, false, true, p)


# ---------------------------------------------------------------- metka
const MARK_TIME := 6.0
var marks := {}  # aid -> {pos, target, until}


func place_mark(a: Actor) -> void:
	var from := a.cam.global_position
	var to := from + a.aim_dir() * 120.0
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 3, [a.get_rid()]))
	if r.is_empty():
		return
	var target := -1
	if r.collider is Actor and a.is_enemy(r.collider):
		target = r.collider.aid
	to_host("on_mark", [a.aid, r.position, target])


@rpc("any_peer", "call_remote", "reliable")
func on_mark(aid: int, pos: Vector3, target: int) -> void:
	var a: Actor = actors.get(aid)
	if a == null or not a.alive:
		return
	bc("fx_mark", [aid, pos, target])
	# jamoadosh botlar metka tomonga boradi
	for o in actors.values():
		if o.ai_on and o.team == a.team:
			o.ai_wp = pos


@rpc("any_peer", "call_remote", "reliable")
func fx_mark(aid: int, pos: Vector3, target: int) -> void:
	var a: Actor = actors.get(aid)
	if a == null or local == null or a.team != local.team:
		return
	marks[aid] = {"pos": pos, "target": target, "until": Time.get_ticks_msec() / 1000.0 + MARK_TIME}
	play_sound("kill", local.global_position, -4.0)


# ---------------------------------------------------------------- loop
func _physics_process(delta: float) -> void:
	if count_t > 0.0:
		count_t -= delta
		if count_t <= 0.0:
			frozen = false
	if mode == "br":
		_br_tick(delta)
	if not net_on:
		return
	sync_t -= delta
	if sync_t > 0.0:
		return
	sync_t = 0.05
	if multiplayer.is_server():
		var arr := PackedFloat32Array()
		for a in actors.values():
			var own: bool = a.is_local or a.ai_on
			var p: Vector3 = a.global_position if own else a.net_pos
			var yw: float = a.yaw if own else a.net_yaw
			var pt: float = a.pitch if own else a.net_pitch
			var fl := (1.0 if a.moving else 0.0) + (2.0 if a.crouched else 0.0)
			arr.append_array([float(a.aid), p.x, p.y, p.z, yw, pt, float(a.wpn), fl])
		rpc("world_state", arr)
	elif local != null and local.alive:
		rpc_id(1, "my_state", local.aid, local.global_position, local.yaw, local.pitch, local.wpn, local.crouched)


@rpc("any_peer", "call_remote", "unreliable")
func my_state(aid: int, pos: Vector3, yw: float, pt: float, w: int, cr: bool) -> void:
	var a: Actor = actors.get(aid)
	if a == null or a.peer != multiplayer.get_remote_sender_id():
		return
	a.net_pos = pos
	a.net_yaw = yw
	a.net_pitch = pt
	a.net_crouch = cr
	if a.wpn != w:
		a.set_weapon(w)


@rpc("any_peer", "call_remote", "unreliable")
func world_state(arr: PackedFloat32Array) -> void:
	var i := 0
	while i + 7 < arr.size():
		var a: Actor = actors.get(int(arr[i]))
		if a != null and not a.is_local:
			a.net_pos = Vector3(arr[i + 1], arr[i + 2], arr[i + 3])
			a.net_yaw = arr[i + 4]
			a.net_pitch = arr[i + 5]
			a.net_crouch = (int(arr[i + 7]) & 2) != 0
			var w := int(arr[i + 6])
			if a.wpn != w:
				a.set_weapon(w)
		i += 8


# ---------------------------------------------------------------- settings
func open_settings() -> void:
	if settings_ui != null:
		return
	settings_open = true
	hud.release_inputs()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	settings_ui = layer
	var panel := GameSettings.build_panel(func() -> void:
		settings_open = false
		settings_ui = null
		layer.queue_free()
	)
	layer.add_child(panel)


# X bosilganda tasdiqlash oynasi
func confirm_exit() -> void:
	if settings_ui != null:
		return
	settings_open = true
	hud.release_inputs()
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	settings_ui = layer
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(480, 0)
	vb.add_theme_constant_override("separation", 18)
	center.add_child(vb)
	var title := GameSettings._label("O'yindan chiqasizmi?", 32, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var stay := GameSettings._button("YO'Q, DAVOM ETISH", Color(0.15, 0.55, 0.25))
	stay.pressed.connect(func() -> void:
		settings_open = false
		settings_ui = null
		layer.queue_free()
	)
	vb.add_child(stay)
	var leave := GameSettings._button("HA, CHIQISH", Color(0.7, 0.2, 0.2))
	leave.pressed.connect(func() -> void: exit_requested.emit())
	vb.add_child(leave)


# ---------------------------------------------------------------- events
@rpc("any_peer", "call_remote", "reliable")
func on_fire(aid: int, from: Vector3, to: Vector3, w: int, hit_aid: int, dmg: int, head: bool) -> void:
	var a: Actor = actors.get(aid)
	if a == null or not a.alive or match_over:
		return
	bc("fx_fire", [aid, from, to, w, hit_aid >= 0])
	if hit_aid >= 0:
		apply_damage(hit_aid, dmg, aid, head)


func apply_damage(vid: int, dmg: int, kid: int, head: bool, nade := false, src := Vector3.ZERO) -> void:
	var v: Actor = actors.get(vid)
	if v == null or not v.alive or v.inv_t > 0.0:
		return
	if mode == "br":
		_br_damage(v, dmg, kid, head, nade, src)
		return
	var nhp := maxi(0, v.hp - dmg)
	bc("hp_update", [vid, nhp, kid, head])
	if nhp > 0:
		return
	var k: Actor = actors.get(kid)
	if mode != "br" and k != null and k.team != v.team:
		scores[k.team] += 1
	bc("died", [vid, kid, scores[0], scores[1], k.wpn if k != null else 0, head, nade, src])
	if mode == "br":
		_br_check_end()
	elif scores[0] >= KILL_LIMIT or scores[1] >= KILL_LIMIT:
		bc("match_end", [0 if scores[0] >= KILL_LIMIT else 1])
	else:
		get_tree().create_timer(4.0).timeout.connect(_respawn_later.bind(vid))


func _respawn_later(vid: int) -> void:
	if match_over or not actors.has(vid):
		return
	var t: int = actors[vid].team
	bc("do_respawn", [vid, spawn_point(t, vid % 5), 0.0 if t == 0 else PI])


@rpc("any_peer", "call_remote", "unreliable")
func fx_fire(aid: int, from: Vector3, to: Vector3, w: int, hit: bool) -> void:
	var a: Actor = actors.get(aid)
	if a != null:
		a.show_flash()
		if w == 3 and not a.is_local:
			a.start_swing()
	if w != 3:
		_tracer(from, to, Color(1.0, 0.9, 0.5))
	if Arena.quality >= 2 and w != 3:
		var ml := OmniLight3D.new()
		ml.light_color = Color(1.0, 0.8, 0.45)
		ml.light_energy = 3.0
		ml.omni_range = 9.0
		add_child(ml)
		ml.global_position = from
		get_tree().create_timer(0.06).timeout.connect(ml.queue_free)
	if hit:
		_puff(to, Color(0.8, 0.05, 0.05), 10, 3.5)
	elif w != 3:
		_spark(to)
		_puff(to, Color(0.72, 0.64, 0.5), 6, 2.5)
	var names := ["pistol", "ak", "mk", "knife", "sniper"]
	var shooter: Actor = actors.get(aid)
	# boshqalarning o'q ovozi biroz pastroq, o'zingiznikidan farq qilsin
	var other_db := 0.0 if (shooter != null and shooter.is_local) else -6.0
	play_sound(names[w], from, (0.0 if w != 4 else 4.0) + other_db)


@rpc("any_peer", "call_remote", "reliable")
func hp_update(vid: int, nhp: int, kid: int, head: bool) -> void:
	var v: Actor = actors.get(vid)
	if v == null:
		return
	var lost := v.hp - nhp
	if lost > 0 and kid != vid:
		v.damagers[kid] = true
	v.hp = nhp
	if v.is_local and lost > 0:
		hud.hurt_t = 0.4
		if nhp > 0:
			play_sound("hurt", v.global_position, 0.0)
	if local != null and kid == local.aid and lost > 0 and vid != kid:
		hud.hit_t = 0.2
		hud.hit_head = head
		if head:
			play_sound("headshot", local.global_position, 0.0)
		elif nhp > 0:
			play_sound("hit", local.global_position, -2.0)


@rpc("any_peer", "call_remote", "reliable")
func died(vid: int, kid: int, s0: int, s1: int, kw: int, head: bool, nade := false, src := Vector3.ZERO) -> void:
	scores = [s0, s1]
	var v: Actor = actors.get(vid)
	var k: Actor = actors.get(kid)
	if v == null:
		return
	v.hp = 0
	var from_pos := src
	if not nade:
		from_pos = Vector3.ZERO
		if k != null and k != v:
			from_pos = k.global_position
	v.die(kw, head, nade, from_pos)
	v.deaths += 1
	if k != null and k.is_enemy(v):
		k.kills += 1
	for did in v.damagers:
		var d: Actor = actors.get(did)
		if d != null and did != kid and d.is_enemy(v):
			d.assists += 1
	v.damagers.clear()
	if mode == "br":
		br_alive = _br_count()
		br_squads = _br_squads_alive()
		if v.is_local:
			br_place = br_squads + (0 if _br_squad_alive(v.squad) else 1)
		if k == null:
			hud.add_feed("%s halok bo'ldi" % v.display_name, Color(0.5, 0.75, 1.0))
	if k != null and k != v and k.is_enemy(v) and k.alive:
		# mukofot: jon va o'q to'ldiriladi
		k.hp = mini(k.max_hp, k.hp + (60 if head else 35))
		for wi in k.ammo.size():
			k.ammo[wi] = int(Actor.W[wi].mag)
		if k.is_local:
			hud.show_banner("BOSHGA! +60 JON" if head else "+35 JON, O'Q TO'LDI", 1.5)
	if k != null:
		hud.add_kill(k.display_name, k.team, v.display_name, v.team, kw, head, k.is_local or v.is_local)
		if k.is_local and k != v:
			hud.local_kill(v.display_name, kw, head)
			if k.team != v.team:
				GameSettings.play_kill_sound(self)
	if v.is_local:
		hud.show_banner("O'LDINGIZ", 3.5)
		if k != null:
			hud.local_death(k.display_name, k.team, kw, head)


@rpc("any_peer", "call_remote", "reliable")
func do_respawn(vid: int, pos: Vector3, yw: float) -> void:
	var v: Actor = actors.get(vid)
	if v != null:
		v.damagers.clear()
		v.respawn(pos, yw)


@rpc("any_peer", "call_remote", "reliable")
func match_end(winner: int) -> void:
	match_over = true
	frozen = true
	_save_stats()
	hud.end_match(local != null and local.team == winner)


func on_peer_left(pid: int) -> void:
	for a in actors.values():
		if a.peer == pid:
			a.peer = 0
			a.is_local = false
			a.ai_on = true
			a.display_name = "BOT %d" % (a.aid + 1)


# ---------------------------------------------------------------- battle royale
# [kutish (s), qisqarish (s), oxirgi radius (m), zona zarari (HP/s)]
const BR_PHASES := [
	[30.0, 25.0, 85.0, 2], [25.0, 25.0, 58.0, 3], [20.0, 20.0, 36.0, 5],
	[20.0, 20.0, 18.0, 8], [15.0, 20.0, 6.0, 12], [10.0, 15.0, 1.5, 20],
]
var zone_c := Vector2.ZERO
var zone_r := 150.0
var zone_from_c := Vector2.ZERO
var zone_from_r := 150.0
var zone_to_c := Vector2.ZERO
var zone_to_r := 150.0
var zone_phase := -1
var zone_shrinking := false
var zone_t := 0.0
var zone_dps := 0
var zone_tick := 1.0
var br_alive := 50
var br_place := 1
var br_end_t := -1.0
var br_check_t := 0.0
var zone_mesh: MeshInstance3D = null
var kits: Array = []  # {n: Node3D, p: Vector3, t: float}
var br_squads := 10

# samolyot
var plane_on := false
var plane_pos := Vector3.ZERO
var plane_dir := Vector3.FORWARD
var plane_c := Vector3.ZERO  # yo'lning markaziy nuqtasi
var plane_s := 0.0           # markazdan masofa
var plane_node: Node3D = null
var squad_target: Array = []
var squad_go: Array = []
var squad_range: Array = []


func _br_init() -> void:
	br_alive = actors.size()
	br_squads = _br_squads_alive()
	count_t = 1.5
	for a in actors.values():
		a.enter_plane()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 72
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	var zm := StandardMaterial3D.new()
	zm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	zm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	zm.cull_mode = BaseMaterial3D.CULL_DISABLED
	zm.albedo_color = Color(0.2, 0.5, 1.0, 0.22)
	zm.disable_fog = true
	zone_mesh = MeshInstance3D.new()
	zone_mesh.mesh = cm
	zone_mesh.material_override = zm
	zone_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(zone_mesh)
	_br_zone_visual()
	# tibbiy qutilar
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.95, 0.95, 0.95)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.9, 0.1, 0.1)
	for kp in Arena.br_kits:
		var n := Node3D.new()
		var b1 := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.6, 0.4, 0.45)
		b1.mesh = bm
		b1.material_override = white
		n.add_child(b1)
		var b2 := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(0.45, 0.06, 0.12)
		b2.mesh = bm2
		b2.material_override = red
		b2.position = Vector3(0, 0.21, 0)
		n.add_child(b2)
		var b3 := MeshInstance3D.new()
		var bm3 := BoxMesh.new()
		bm3.size = Vector3(0.12, 0.06, 0.38)
		b3.mesh = bm3
		b3.material_override = red
		b3.position = Vector3(0, 0.21, 0)
		n.add_child(b3)
		var kpos: Vector3 = kp
		n.position = kpos + Vector3(0, 0.45, 0)
		add_child(n)
		kits.append({"n": n, "p": kpos, "t": 0.0})
	_br_next_phase()


func _br_zone_visual() -> void:
	if zone_mesh == null:
		return
	zone_mesh.position = Vector3(zone_c.x, 60.0, zone_c.y)
	zone_mesh.scale = Vector3(maxf(zone_r, 0.5), 120.0, maxf(zone_r, 0.5))


func _br_next_phase() -> void:
	zone_phase += 1
	if zone_phase >= BR_PHASES.size():
		zone_phase = BR_PHASES.size()
		return
	var ph: Array = BR_PHASES[zone_phase]
	zone_shrinking = false
	zone_t = float(ph[0])
	zone_from_c = zone_c
	zone_from_r = zone_r
	var nr := float(ph[2])
	var maxoff := maxf(0.0, zone_r - nr)
	var ang := randf() * TAU
	var nc := zone_c + Vector2(cos(ang), sin(ang)) * randf() * maxoff * 0.8
	var lim := maxf(0.0, Arena.BR_HALF - nr)
	zone_to_c = Vector2(clampf(nc.x, -lim, lim), clampf(nc.y, -lim, lim))
	zone_to_r = nr
	zone_dps = int(ph[3])


func _br_count() -> int:
	var n := 0
	for a in actors.values():
		if a.alive:
			n += 1
	return n


func _br_outside(p: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_to(zone_c) > zone_r


func _br_tick(delta: float) -> void:
	if frozen or match_over:
		return
	_br_plane_tick(delta)
	_br_revive_tick(delta)
	# zona qisqarishi (samolyot uchib o'tguncha kutadi)
	if zone_phase < BR_PHASES.size() and not plane_on:
		zone_t -= delta
		if zone_shrinking:
			var dur := float(BR_PHASES[zone_phase][1])
			var k := 1.0 - clampf(zone_t / dur, 0.0, 1.0)
			zone_c = zone_from_c.lerp(zone_to_c, k)
			zone_r = lerpf(zone_from_r, zone_to_r, k)
			if zone_t <= 0.0:
				zone_c = zone_to_c
				zone_r = zone_to_r
				_br_next_phase()
		elif zone_t <= 0.0:
			zone_shrinking = true
			zone_t = float(BR_PHASES[zone_phase][1])
		_br_zone_visual()
	# zona zarari (sekundiga bir marta)
	zone_tick -= delta
	if zone_tick <= 0.0:
		zone_tick = 1.0
		for a in actors.values():
			if a.alive and a.drop_state == Actor.DROP_NONE and _br_outside(a.global_position):
				apply_damage(a.aid, maxi(zone_dps, 1), -1, false)
	# mahalliy o'yinchi o'lgach, bir ozdan keyin natija
	if local != null and not local.alive:
		if br_end_t < 0.0:
			br_end_t = 4.0
		br_end_t -= delta
		if br_end_t <= 0.0 and not match_over:
			bc("match_end", [1])
			return
	# tibbiy qutilar
	br_check_t -= delta
	if br_check_t > 0.0:
		return
	br_check_t = 0.25
	for kt in kits:
		if kt.t > 0.0:
			kt.t -= 0.25
			if kt.t <= 0.0:
				kt.n.visible = true
			continue
		for a in actors.values():
			if not a.alive or a.downed or a.drop_state != Actor.DROP_NONE or a.hp >= a.max_hp:
				continue
			var dx: float = a.global_position.x - kt.p.x
			var dz: float = a.global_position.z - kt.p.z
			if dx * dx + dz * dz < 2.4 and absf(a.global_position.y - kt.p.y) < 2.5:
				a.hp = mini(a.max_hp, a.hp + 45)
				kt.n.visible = false
				kt.t = 45.0
				if a.is_local:
					hud.show_banner("+45 JON", 1.2)
					play_sound("kill", a.global_position, -6.0)
				break


# ---------------------------------------------------------------- BR: jamoa, yotib qolish, ko'tarish
func _br_has_healthy_mate(v: Actor) -> bool:
	for o in actors.values():
		if o != v and o.squad == v.squad and o.alive and not o.downed:
			return true
	return false


func _br_squad_alive(sq: int) -> bool:
	for a in actors.values():
		if a.squad == sq and a.alive:
			return true
	return false


func _br_squads_alive() -> int:
	var seen := {}
	for a in actors.values():
		if a.alive:
			seen[a.squad] = true
	return seen.size()


# eng yaqin yiqilgan jamoadosh (bot uni ko'tarishga boradi)
func br_downed_mate(a: Actor) -> Actor:
	var best: Actor = null
	var bd := 1e9
	for o in actors.values():
		if o == a or o.squad != a.squad or not o.alive or not o.downed:
			continue
		var d: float = a.global_position.distance_to(o.global_position)
		if d < bd:
			bd = d
			best = o
	return best


func _br_damage(v: Actor, dmg: int, kid: int, head: bool, nade: bool, src: Vector3) -> void:
	if v.drop_state != Actor.DROP_NONE:
		return  # havoda zarar tegmaydi
	var k: Actor = actors.get(kid)
	if k != null and k != v and k.squad == v.squad:
		return  # jamoadoshga zarar yo'q
	if v.downed:
		var nd := v.down_hp - float(dmg)
		bc("down_update", [v.aid, nd])
		if nd > 0.0:
			return
	else:
		var nhp := maxi(0, v.hp - dmg)
		bc("hp_update", [v.aid, nhp, kid, head])
		if nhp > 0:
			return
		if _br_has_healthy_mate(v):
			bc("went_down", [v.aid, kid])
			return
	_br_final_death(v, kid, head, nade, src)


func _br_final_death(v: Actor, kid: int, head: bool, nade: bool, src: Vector3) -> void:
	var k: Actor = actors.get(kid)
	var kw: int = k.wpn if k != null else 0
	# oxirgi sog' jamoadosh yiqilsa, butun jamoa tugaydi
	if not _br_has_healthy_mate(v):
		for o in actors.values():
			if o != v and o.squad == v.squad and o.alive and o.downed:
				bc("died", [o.aid, kid, scores[0], scores[1], kw, false, false, Vector3.ZERO])
	bc("died", [v.aid, kid, scores[0], scores[1], kw, head, nade, src])
	_br_check_end()


# yotgan jamoadoshni yonidagi sog' do'sti ko'taradi; ko'tarilmasa qon yo'qotadi
func _br_revive_tick(delta: float) -> void:
	for v in actors.values():
		if not v.alive or not v.downed:
			continue
		var near: Actor = null
		for o in actors.values():
			if o == v or o.squad != v.squad or not o.alive or o.downed or o.drop_state != Actor.DROP_NONE:
				continue
			if o.global_position.distance_to(v.global_position) < Actor.REVIVE_DIST:
				near = o
				break
		v.reviver = near
		if near != null:
			v.revive_p += delta / Actor.REVIVE_TIME
			if v.revive_p >= 1.0:
				bc("revived", [v.aid])
		else:
			v.revive_p = maxf(0.0, v.revive_p - delta * 0.6)
			v.bleed_t -= delta
			if v.bleed_t <= 0.0:
				v.bleed_t = 1.0
				apply_damage(v.aid, int(Actor.BLEED_DPS), -1, false)
				if match_over:
					return


@rpc("any_peer", "call_remote", "reliable")
func went_down(vid: int, kid: int) -> void:
	var v: Actor = actors.get(vid)
	if v == null or not v.alive:
		return
	v.go_down()
	var k: Actor = actors.get(kid)
	if v.is_local:
		hud.show_banner("YOTIB QOLDINGIZ!", 3.0)
		play_sound("hurt", v.global_position, 0.0)
	hud.add_feed("%s yiqildi" % v.display_name, Color(1.0, 0.6, 0.3))
	if k != null and k.is_local and k != v:
		hud.show_banner("%s YIQITILDI" % v.display_name, 1.4)


@rpc("any_peer", "call_remote", "unreliable")
func down_update(vid: int, nd: float) -> void:
	var v: Actor = actors.get(vid)
	if v == null:
		return
	v.down_hp = nd
	if v.is_local:
		hud.hurt_t = 0.3


@rpc("any_peer", "call_remote", "reliable")
func revived(vid: int) -> void:
	var v: Actor = actors.get(vid)
	if v == null or not v.alive:
		return
	v.stand_up()
	if v.is_local:
		hud.show_banner("DO'STINGIZ KO'TARDI!", 2.0)
		play_sound("kill", v.global_position, -6.0)
	hud.add_feed("%s ko'tarildi" % v.display_name, Color(0.5, 1.0, 0.6))


# ---------------------------------------------------------------- BR: samolyot
func _br_plane_setup() -> void:
	var ang := randf() * TAU
	plane_dir = Vector3(cos(ang), 0.0, sin(ang))
	var perp := Vector3(-plane_dir.z, 0.0, plane_dir.x)
	plane_c = perp * randf_range(-30.0, 30.0)
	plane_s = -Actor.PLANE_HALF_LEN
	plane_pos = plane_c + plane_dir * plane_s + Vector3(0, Actor.PLANE_ALT, 0)
	plane_on = true
	# har bir jamoa uchun tushish nuqtasi: samolyot yo'lidan juda uzoq bo'lmasin
	var cands: Array = []
	for p in Arena.br_spawns:
		var pv: Vector3 = p
		var rel := pv - plane_c
		if absf(rel.z * plane_dir.x - rel.x * plane_dir.z) <= 70.0:
			cands.append(pv)
	cands.shuffle()
	var chosen: Array = []
	for p in cands:
		var pv2: Vector3 = p
		var ok := true
		for q in chosen:
			var qv: Vector3 = q
			if Vector2(pv2.x - qv.x, pv2.z - qv.z).length() < 22.0:
				ok = false
				break
		if ok:
			chosen.append(pv2)
		if chosen.size() >= 10:
			break
	while chosen.size() < 10 and cands.size() > 0:
		chosen.append(cands[randi() % cands.size()])
	if chosen.is_empty():
		chosen.append(Vector3(0, 0.3, 0))
	squad_target.clear()
	squad_go.clear()
	squad_range.clear()
	for k in 10:
		squad_target.append(chosen[k % chosen.size()])
		squad_go.append(false)
		squad_range.append(randf_range(85.0, 95.0))
	plane_node = _build_plane()
	plane_node.global_position = plane_pos


func _build_plane() -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(0.78, 0.8, 0.84)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.2, 0.26, 0.36)
	var fus := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.3
	cm.bottom_radius = 1.3
	cm.height = 16.0
	cm.radial_segments = 12
	fus.mesh = cm
	fus.material_override = body
	fus.rotation.x = PI * 0.5
	n.add_child(fus)
	var nose := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.3
	sm.height = 2.6
	sm.radial_segments = 12
	sm.rings = 6
	nose.mesh = sm
	nose.material_override = body
	nose.position = Vector3(0, 0, -8.0)
	n.add_child(nose)
	var parts := [
		[Vector3(22.0, 0.3, 3.2), Vector3(0, -0.2, 0.5), body],
		[Vector3(7.0, 0.25, 2.0), Vector3(0, 0.3, 7.2), body],
		[Vector3(0.25, 3.0, 2.2), Vector3(0, 1.8, 7.0), body],
		[Vector3(1.8, 0.6, 1.2), Vector3(0, 0.75, -6.4), dark],
	]
	for pt in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = pt[0]
		mi.mesh = bm
		mi.position = pt[1]
		mi.material_override = pt[2]
		n.add_child(mi)
	for c in n.get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.rotation.y = atan2(-plane_dir.x, -plane_dir.z)
	return n


func _br_plane_tick(delta: float) -> void:
	if not plane_on:
		return
	plane_s += Actor.PLANE_SPEED * delta
	plane_pos = plane_c + plane_dir * plane_s + Vector3(0, Actor.PLANE_ALT, 0)
	if plane_node != null:
		plane_node.global_position = plane_pos
	# bot jamoalar o'z nuqtasiga yaqinlashganda sakraydi
	if plane_s > -105.0:
		for k in range(1, 10):
			if squad_go[k]:
				continue
			var t: Vector3 = squad_target[k]
			if Vector2(plane_pos.x - t.x, plane_pos.z - t.z).length() <= float(squad_range[k]):
				squad_go[k] = true
	if plane_s >= Actor.EJECT_S:
		for a in actors.values():
			if a.alive and a.drop_state == Actor.DROP_PLANE:
				a._leave_plane()
	if plane_s >= Actor.PLANE_HALF_LEN:
		plane_on = false
		if plane_node != null:
			plane_node.queue_free()
			plane_node = null


func bot_should_jump(a: Actor, delta: float) -> bool:
	var go := false
	if a.squad == 0:
		go = local != null and local.drop_state != Actor.DROP_PLANE
	else:
		go = bool(squad_go[a.squad])
	if not go:
		return false
	a.drop_delay -= delta
	return a.drop_delay <= 0.0


# parashutdagi bot qayerga uchadi
func drop_goal(a: Actor) -> Vector3:
	var base: Vector3
	if a.squad == 0 and local != null and local.alive:
		base = local.global_position
	else:
		base = squad_target[a.squad]
	var ang := float(a.aid % 5) / 5.0 * TAU + float(a.squad)
	return base + Vector3(cos(ang), 0.0, sin(ang)) * 7.0


# oxirgi tirik qolgan jamoa g'olib
func _br_check_end() -> void:
	if match_over:
		return
	br_squads = _br_squads_alive()
	if br_squads <= 1:
		var win := local != null and local.alive and br_squads == 1
		if win:
			br_place = 1
		bc("match_end", [0 if win else 1])


# bot uchun mo'ljal: zona ichidan tasodifiy nuqta
func _br_waypoint(from: Vector3, sq := -1) -> Vector3:
	var f2 := Vector2(from.x, from.z)
	# ko'pincha jamoadoshlari yonida yuradi
	if sq >= 0 and randf() < 0.7:
		var mates: Array = []
		for o in actors.values():
			if o.squad == sq and o.alive and not o.downed and o.drop_state == Actor.DROP_NONE and o.global_position.distance_to(from) > 3.0:
				mates.append(o)
		if mates.size() > 0:
			var m: Actor = mates[randi() % mates.size()]
			var mp := Vector2(m.global_position.x, m.global_position.z) + Vector2(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
			if not Arena.br_blocked(mp, 1.2) and mp.distance_to(zone_c) < zone_r * 0.9:
				return Vector3(mp.x, 0.1, mp.y)
	var inside := f2.distance_to(zone_to_c) < zone_to_r * 0.85 and f2.distance_to(zone_c) < zone_r * 0.85
	for i in 10:
		var p: Vector2
		if inside and randf() < 0.75:
			p = f2 + Vector2(randf_range(-32.0, 32.0), randf_range(-32.0, 32.0))
			if p.distance_to(zone_c) > zone_r * 0.9 or p.distance_to(zone_to_c) > zone_to_r * 0.95:
				continue
		else:
			var ang := randf() * TAU
			p = zone_to_c + Vector2(cos(ang), sin(ang)) * randf() * zone_to_r * 0.8
		if not Arena.br_blocked(p, 1.2):
			return Vector3(p.x, 0.1, p.y)
	return Vector3(zone_to_c.x, 0.1, zone_to_c.y)


# ---------------------------------------------------------------- fx
# o'q izi: yorug' chiziq stvoldan nishongacha uchib boradi, ortida xira iz qoladi
func _tracer(a: Vector3, b: Vector3, c: Color) -> void:
	var dist := a.distance_to(b)
	if dist < 0.8:
		return
	var dir := (b - a) / dist
	var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	var seg := minf(2.6, dist * 0.6)
	var bullet := _beam(Vector3(0.035, 0.035, seg), Color(1.0, 0.95, 0.7))
	var core := _beam(Vector3(0.075, 0.075, seg * 0.45), Color(c.r, c.g * 0.65, 0.2, 0.5))
	var time := clampf(dist / 140.0, 0.05, 0.4)
	for m in [bullet, core]:
		m.global_position = a + dir * seg * 0.5
		m.look_at(m.global_position + dir, up)
		var tw: Tween = m.create_tween()
		tw.tween_property(m, "global_position", b - dir * seg * 0.5, time)
		tw.tween_callback(m.queue_free)
	var trail := _beam(Vector3(0.012, 0.012, dist), Color(1.0, 0.85, 0.55, 0.35))
	trail.global_position = (a + b) * 0.5
	trail.look_at(b, up)
	var fade := trail.create_tween()
	fade.tween_property(trail, "scale", Vector3(0.05, 0.05, 1.0), 0.18)
	fade.tween_callback(trail.queue_free)


func _beam(size: Vector3, c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = c
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


func _puff(p: Vector3, c: Color, n: int, speed: float) -> void:
	var pt := CPUParticles3D.new()
	pt.mesh = _fx_ball(0.035)
	pt.material_override = _fx_mat(c)
	pt.amount = n if Arena.quality > 0 else maxi(3, n / 2)
	pt.lifetime = 0.45
	pt.one_shot = true
	pt.explosiveness = 1.0
	pt.direction = Vector3.UP
	pt.spread = 75.0
	pt.initial_velocity_min = speed * 0.4
	pt.initial_velocity_max = speed
	pt.gravity = Vector3(0, -9.0, 0)
	add_child(pt)
	pt.global_position = p
	pt.emitting = true
	get_tree().create_timer(1.0).timeout.connect(pt.queue_free)


func _spark(p: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _fx_ball(0.09)
	m.material_override = _fx_mat(Color(1.0, 0.8, 0.4))
	add_child(m)
	m.global_position = p
	get_tree().create_timer(0.08).timeout.connect(m.queue_free)


var _mat_cache := {}
var _ball_cache := {}


# portlash: olov shari, zarba halqasi, parchalar, tutun, kamera silkinishi
func _blast(p: Vector3) -> void:
	_grow(p + Vector3(0, 0.4, 0), Color(1.0, 0.95, 0.7), 0.2, 1.6, 0.18)
	_grow(p + Vector3(0, 0.5, 0), Color(1.0, 0.45, 0.05), 0.4, 2.8 if Arena.quality > 0 else 2.0, 0.3)
	_grow(p + Vector3(0, 0.1, 0), Color(1.0, 0.8, 0.5), 0.3, 5.0 if Arena.quality > 0 else 3.5, 0.25, 0.06)
	_puff(p, Color(1.0, 0.7, 0.2), 36, 10.0)
	_puff(p, Color(0.2, 0.17, 0.14), 24, 6.0)
	for i in (4 if Arena.quality > 0 else 1):
		var off := Vector3(randf_range(-0.8, 0.8), randf_range(0.5, 1.2), randf_range(-0.8, 0.8))
		_grow(p + off, Color(0.22, 0.2, 0.19), 0.3, 1.1, 1.1, 1.0, false)
	if local != null and local.cam != null:
		var power := clampf(1.0 - local.global_position.distance_to(p) / 18.0, 0.0, 1.0) * 0.18
		if power > 0.0:
			var tw := local.cam.create_tween()
			for i in 5:
				var k := power * (1.0 - i / 5.0)
				tw.tween_property(local.cam, "h_offset", k if i % 2 == 0 else -k, 0.04)
				tw.parallel().tween_property(local.cam, "v_offset", randf_range(-k, k), 0.04)
			tw.tween_property(local.cam, "h_offset", 0.0, 0.04)
			tw.parallel().tween_property(local.cam, "v_offset", 0.0, 0.04)


func _grow(p: Vector3, c: Color, from: float, to: float, dur: float, flat := 1.0, additive := true) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _fx_ball(1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(c.r, c.g, c.b, 0.85)
	m.material_override = mat
	add_child(m)
	m.global_position = p
	m.scale = Vector3(from, from * flat, from)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3(to, to * flat, to), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, dur)
	tw.tween_callback(m.queue_free)


func _fx_mat(c: Color) -> StandardMaterial3D:
	if not _mat_cache.has(c):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		_mat_cache[c] = m
	return _mat_cache[c]


func _fx_ball(r: float) -> SphereMesh:
	if not _ball_cache.has(r):
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0
		sm.radial_segments = 5
		sm.rings = 3
		_ball_cache[r] = sm
	return _ball_cache[r]


# Shaderlarni sanoq paytida oldindan tayyorlash (birinchi otishda qotmasin)
func _prewarm() -> void:
	if local == null or local.cam == null:
		return
	var p: Vector3 = local.cam.global_position - local.cam.global_transform.basis.z * 3.0
	_grow(p, Color(1.0, 0.5, 0.1), 0.05, 0.1, 0.1)
	_grow(p, Color(0.2, 0.2, 0.2), 0.05, 0.1, 0.1, 1.0, false)
	_tracer(p, p + Vector3(1, 0, 0), Color(1.0, 0.9, 0.5))
	_spark(p)
	_puff(p, Color(0.72, 0.64, 0.5), 6, 2.0)
	_puff(p, Color(0.8, 0.05, 0.05), 6, 2.0)


func play_sound(n: String, pos: Vector3, vol: float) -> void:
	if not sounds.has(n):
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = sounds[n]
	p.volume_db = vol
	p.unit_size = 10.0
	p.max_distance = 90.0
	if n.begins_with("step"):
		p.pitch_scale = randf_range(0.9, 1.12)
	if n in GUN_SOUNDS:
		# har bir o'q biroz boshqacha eshitilsin, uzoqqa ham yetsin
		p.pitch_scale = randf_range(0.95, 1.05)
		p.max_distance = 160.0
		p.max_polyphony = 1
	add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


# Tabiiy qadam ovozi: yumshoq tovon "dub"i + yengil shag'al shitirlashi + oyoq uchi
func _synth_step(variant: int) -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.17
	var n := int(dur * rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = 400 + variant * 37
	var d := PackedByteArray()
	d.resize(n * 2)
	var lp := 0.0
	var a := 0.28 + 0.07 * float(variant)
	var base := 62.0 + 9.0 * float(variant)
	var toe := 0.065 + 0.008 * float(variant)
	for i in n:
		var t := float(i) / rate
		lp += a * ((rng.randf() * 2.0 - 1.0) - lp)
		var heel := exp(-55.0 * t)
		var tap := exp(-80.0 * (t - toe)) if t > toe else 0.0
		var thump := sin(TAU * base * t * (1.0 - t * 2.0)) * 0.75 * exp(-38.0 * t)
		var sv := lp * (heel * 1.1 + tap * 0.55) + thump
		var fade := minf(1.0, float(n - i) / 200.0)
		d.encode_s16(i * 2, int(clampf(sv * 0.72 * fade, -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = d
	return w


func _synth(dur: float, freq: float, noise: float, decay: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var d := PackedByteArray()
	d.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var env := exp(-decay * t)
		var s := (randf() * 2.0 - 1.0) * noise + sin(TAU * freq * t * (1.0 - t * 0.6)) * (1.0 - noise)
		d.encode_s16(i * 2, int(clampf(s * env, -1.0, 1.0) * 28000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = d
	return w


const GUN_SOUNDS := ["pistol", "ak", "mk", "knife", "sniper"]


func _build_sounds() -> void:
	for gn in GUN_SOUNDS:
		sounds[gn] = load("res://sounds/%s.wav" % gn)
	sounds["reload"] = _synth(0.08, 900.0, 0.3, 40.0)
	sounds["kill"] = _synth(0.22, 1700.0, 0.05, 14.0)
	sounds["headshot"] = load("res://sounds/headshot.mp3")
	sounds["streak"] = _synth(0.35, 2200.0, 0.03, 7.0)
	sounds["ally_kill"] = _synth(0.12, 1100.0, 0.05, 22.0)
	sounds["hit"] = _synth(0.07, 1400.0, 0.1, 45.0)
	sounds["hurt"] = _synth(0.15, 180.0, 0.4, 20.0)
	for si in 4:
		sounds["step%d" % si] = _synth_step(si)
	sounds["death"] = _synth(0.4, 150.0, 0.35, 8.0)
