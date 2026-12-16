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

var is_host: bool:
	get:
		return (not net_on) or multiplayer.is_server()


func _ready() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_2X if Arena.quality >= 2 else Viewport.MSAA_DISABLED
	waypoints = Arena.build(self)
	_build_sounds()
	for s in setup:
		_spawn(s)
	hud = Hud.new()
	hud.game = self
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for f in get_tree().get_nodes_in_group("flag"):
		f.rotation.y = sin(t * 1.7 + f.position.x) * 0.22
	if Arena.cloud_mat != null:
		Arena.cloud_mat.uv1_offset.x += delta * 0.0015


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _spawn(s: Dictionary) -> void:
	var a := Actor.new()
	a.game = self
	a.aid = int(s.aid)
	a.team = int(s.team)
	a.char_id = int(s.char)
	a.peer = int(s.peer)
	a.name = "A%d" % a.aid
	a.is_local = (a.peer != 0 and a.peer == my_peer)
	a.ai_on = (a.peer == 0 and is_host)
	a.display_name = ("BOT %d" % (a.aid + 1)) if a.peer == 0 else ("DO'ST %d" % (a.aid + 1))
	add_child(a)
	a.init_actor(s.pos, float(s.yaw))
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


func random_waypoint(team: int) -> Vector3:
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


func spawn_point(team: int) -> Vector3:
	return Vector3(randf_range(-14.0, 14.0), 0.3, (30.0 if team == 0 else -30.0) + randf_range(-3.0, 1.0) * (1.0 if team == 0 else -1.0))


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
		if c is Actor and c.team != a.team and c.alive:
			hit_aid = c.aid
			head = r.position.y > c.global_position.y + 1.45
			dmg = int(round(float(w.dmg) * (2.0 if head else 1.0) * dmg_mul))
	a.last_fired_t = Time.get_ticks_msec() / 1000.0
	var muzzle := origin + dir * 0.7 + Vector3(0, -0.12, 0)
	to_host("on_fire", [a.aid, muzzle, end, a.wpn, hit_aid, dmg, head])


# ---------------------------------------------------------------- loop
func _physics_process(delta: float) -> void:
	if count_t > 0.0:
		count_t -= delta
		if count_t <= 0.0:
			frozen = false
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
			arr.append_array([float(a.aid), p.x, p.y, p.z, yw, pt, float(a.wpn), 1.0 if a.moving else 0.0])
		rpc("world_state", arr)
	elif local != null and local.alive:
		rpc_id(1, "my_state", local.aid, local.global_position, local.yaw, local.pitch, local.wpn)


@rpc("any_peer", "call_remote", "unreliable")
func my_state(aid: int, pos: Vector3, yw: float, pt: float, w: int) -> void:
	var a: Actor = actors.get(aid)
	if a == null or a.peer != multiplayer.get_remote_sender_id():
		return
	a.net_pos = pos
	a.net_yaw = yw
	a.net_pitch = pt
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
			var w := int(arr[i + 6])
			if a.wpn != w:
				a.set_weapon(w)
		i += 8


# ---------------------------------------------------------------- events
@rpc("any_peer", "call_remote", "reliable")
func on_fire(aid: int, from: Vector3, to: Vector3, w: int, hit_aid: int, dmg: int, head: bool) -> void:
	var a: Actor = actors.get(aid)
	if a == null or not a.alive or match_over:
		return
	bc("fx_fire", [aid, from, to, w, hit_aid >= 0])
	if hit_aid >= 0:
		apply_damage(hit_aid, dmg, aid, head)


func apply_damage(vid: int, dmg: int, kid: int, head: bool) -> void:
	var v: Actor = actors.get(vid)
	if v == null or not v.alive or v.inv_t > 0.0:
		return
	var nhp := maxi(0, v.hp - dmg)
	bc("hp_update", [vid, nhp, kid, head])
	if nhp > 0:
		return
	var k: Actor = actors.get(kid)
	if k != null and k.team != v.team:
		scores[k.team] += 1
	bc("died", [vid, kid, scores[0], scores[1]])
	if scores[0] >= KILL_LIMIT or scores[1] >= KILL_LIMIT:
		bc("match_end", [0 if scores[0] >= KILL_LIMIT else 1])
	else:
		get_tree().create_timer(4.0).timeout.connect(_respawn_later.bind(vid))


func _respawn_later(vid: int) -> void:
	if match_over or not actors.has(vid):
		return
	var t: int = actors[vid].team
	bc("do_respawn", [vid, spawn_point(t), 0.0 if t == 0 else PI])


@rpc("any_peer", "call_remote", "unreliable")
func fx_fire(aid: int, from: Vector3, to: Vector3, w: int, hit: bool) -> void:
	var a: Actor = actors.get(aid)
	if a != null:
		a.show_flash()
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
	var names := ["pistol", "rifle", "sniper", "knife"]
	play_sound(names[w], from, 0.0 if w != 2 else 4.0)


@rpc("any_peer", "call_remote", "reliable")
func hp_update(vid: int, nhp: int, kid: int, head: bool) -> void:
	var v: Actor = actors.get(vid)
	if v == null:
		return
	var lost := v.hp - nhp
	v.hp = nhp
	if v.is_local and lost > 0:
		hud.hurt_t = 0.4
		play_sound("hurt", v.global_position, 0.0)
	if local != null and kid == local.aid and lost > 0 and vid != kid:
		hud.hit_t = 0.2
		hud.hit_head = head
		play_sound("hit", local.global_position, -2.0)


@rpc("any_peer", "call_remote", "reliable")
func died(vid: int, kid: int, s0: int, s1: int) -> void:
	scores = [s0, s1]
	var v: Actor = actors.get(vid)
	var k: Actor = actors.get(kid)
	if v == null:
		return
	v.hp = 0
	v.die()
	if k != null:
		hud.add_feed("%s  >  %s" % [k.display_name, v.display_name], Actor.TEAM_COL[k.team])
	if v.is_local:
		hud.show_banner("O'LDINGIZ", 3.5)


@rpc("any_peer", "call_remote", "reliable")
func do_respawn(vid: int, pos: Vector3, yw: float) -> void:
	var v: Actor = actors.get(vid)
	if v != null:
		v.respawn(pos, yw)


@rpc("any_peer", "call_remote", "reliable")
func match_end(winner: int) -> void:
	match_over = true
	frozen = true
	hud.end_match(local != null and local.team == winner)


func on_peer_left(pid: int) -> void:
	for a in actors.values():
		if a.peer == pid:
			a.peer = 0
			a.is_local = false
			a.ai_on = true
			a.display_name = "BOT %d" % (a.aid + 1)


# ---------------------------------------------------------------- fx
func _tracer(a: Vector3, b: Vector3, c: Color) -> void:
	var len := a.distance_to(b)
	if len < 0.8:
		return
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.03, 0.03, len)
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = 5.0
	m.material_override = mat
	add_child(m)
	m.global_position = (a + b) * 0.5
	var up := Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT
	m.look_at(b, up)
	get_tree().create_timer(0.07).timeout.connect(m.queue_free)


func _puff(p: Vector3, c: Color, n: int, speed: float) -> void:
	var pt := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.035
	sm.height = 0.07
	sm.radial_segments = 4
	sm.rings = 2
	pt.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	pt.material_override = mat
	pt.amount = n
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
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	sm.radial_segments = 6
	sm.rings = 3
	m.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.8, 0.4)
	m.material_override = mat
	add_child(m)
	m.global_position = p
	get_tree().create_timer(0.08).timeout.connect(m.queue_free)


func play_sound(n: String, pos: Vector3, vol: float) -> void:
	if not sounds.has(n):
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = sounds[n]
	p.volume_db = vol
	p.unit_size = 10.0
	p.max_distance = 90.0
	add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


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


func _build_sounds() -> void:
	sounds["pistol"] = _synth(0.14, 220.0, 0.7, 28.0)
	sounds["rifle"] = _synth(0.12, 140.0, 0.8, 32.0)
	sounds["sniper"] = _synth(0.45, 70.0, 0.85, 8.0)
	sounds["knife"] = _synth(0.12, 520.0, 0.65, 26.0)
	sounds["reload"] = _synth(0.08, 900.0, 0.3, 40.0)
	sounds["hit"] = _synth(0.07, 1400.0, 0.1, 45.0)
	sounds["hurt"] = _synth(0.15, 180.0, 0.4, 20.0)
	sounds["step"] = _synth(0.07, 110.0, 0.7, 55.0)
	sounds["death"] = _synth(0.35, 160.0, 0.3, 9.0)
