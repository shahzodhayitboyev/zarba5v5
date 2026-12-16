class_name Actor
extends CharacterBody3D

const GRAV := 18.0
const CHARS := [
	{"name": "SHER", "hp": 130, "speed": 4.9, "jump": 6.4, "scale": 1.1},
	{"name": "BURGUT", "hp": 90, "speed": 6.3, "jump": 7.0, "scale": 0.97},
]
const TEAM_COL := [Color(0.92, 0.26, 0.2), Color(0.2, 0.52, 0.98)]
const W := [
	{"name": "TAPANCHA", "dmg": 24, "rate": 0.26, "mag": 12, "reload": 1.3, "spread": 0.012, "auto": false, "range": 90.0},
	{"name": "AVTOMAT", "dmg": 17, "rate": 0.095, "mag": 30, "reload": 1.9, "spread": 0.02, "auto": true, "range": 120.0},
	{"name": "SNAYPER", "dmg": 95, "rate": 1.1, "mag": 5, "reload": 2.5, "spread": 0.05, "auto": false, "range": 300.0},
]

var game
var aid := 0
var team := 0
var char_id := 0
var peer := 0
var is_local := false
var ai_on := false
var hp := 100
var max_hp := 100
var alive := true
var wpn := 1
var ammo: Array = [12, 30, 5]
var reload_t := 0.0
var fire_cd := 0.0
var yaw := 0.0
var pitch := 0.0
var model: Node3D
var cam: Camera3D
var col: CollisionShape3D
var view_gun: Node3D
var view_holder: Node3D
var view_flash: MeshInstance3D
var third_flash: MeshInstance3D
var net_pos := Vector3.ZERO
var net_yaw := 0.0
var net_pitch := 0.0
var prev_pos := Vector3.ZERO
var walk_t := 0.0
var moving := false
var zoomed := false
var flash_t := 0.0
var kick := 0.0
var inv_t := 0.0
var last_fired_t := -10.0
var display_name := ""

# AI
var ai_target: Actor = null
var ai_vis := false
var ai_wp := Vector3.ZERO
var ai_think_t := 0.0
var ai_react := 0.0
var ai_strafe := 1.0
var ai_strafe_t := 0.0
var ai_stuck_t := 0.0
var ai_last_pos := Vector3.ZERO
var ai_lost_t := 0.0
var ai_turn := 0.0
var ai_turn_t := 0.0


# ---------------------------------------------------------------- build
static func _mat(c: Color, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func _box(parent: Node, size: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(c)
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _ball(parent: Node, r: float, pos: Vector3, c: Color, sy := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = _mat(c)
	mi.position = pos
	mi.scale = Vector3(1, sy, 1)
	parent.add_child(mi)
	return mi


static func make_gun(w: int) -> Node3D:
	var g := Node3D.new()
	var dark := Color(0.12, 0.12, 0.14)
	var metal := Color(0.32, 0.32, 0.36)
	var wood := Color(0.38, 0.23, 0.12)
	var tip := 0.0
	match w:
		0:
			_box(g, Vector3(0.05, 0.07, 0.22), Vector3(0, 0.02, -0.1), metal)
			_box(g, Vector3(0.045, 0.13, 0.06), Vector3(0, -0.07, 0.0), dark)
			tip = -0.23
		1:
			_box(g, Vector3(0.07, 0.1, 0.5), Vector3(0, 0, -0.25), dark)
			_box(g, Vector3(0.03, 0.03, 0.3), Vector3(0, 0.01, -0.62), metal)
			_box(g, Vector3(0.05, 0.17, 0.09), Vector3(0, -0.12, -0.3), metal)
			_box(g, Vector3(0.06, 0.11, 0.22), Vector3(0, -0.01, 0.12), wood)
			_box(g, Vector3(0.03, 0.04, 0.08), Vector3(0, 0.07, -0.2), dark)
			tip = -0.78
		2:
			_box(g, Vector3(0.06, 0.09, 0.7), Vector3(0, 0, -0.35), dark)
			_box(g, Vector3(0.025, 0.025, 0.5), Vector3(0, 0.01, -0.95), metal)
			var scope := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.035
			cm.bottom_radius = 0.035
			cm.height = 0.32
			scope.mesh = cm
			scope.rotation.x = PI / 2.0
			scope.position = Vector3(0, 0.095, -0.35)
			scope.material_override = _mat(Color(0.05, 0.05, 0.06))
			g.add_child(scope)
			_box(g, Vector3(0.06, 0.12, 0.3), Vector3(0, -0.01, 0.2), wood)
			_box(g, Vector3(0.04, 0.14, 0.07), Vector3(0, -0.11, -0.2), metal)
			tip = -1.22
	var fl := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	fl.mesh = sm
	fl.material_override = _mat(Color(1.0, 0.85, 0.3), true)
	fl.position = Vector3(0, 0, tip)
	fl.visible = false
	g.add_child(fl)
	g.set_meta("flash", fl)
	return g


static func build_model(cid: int, tm: int) -> Node3D:
	var root := Node3D.new()
	var sc: float = CHARS[cid].scale
	var skin := Color(0.86, 0.68, 0.55)
	var cloth := Color(0.25, 0.32, 0.22) if cid == 0 else Color(0.3, 0.3, 0.36)
	var tc: Color = TEAM_COL[tm]
	var wide := 1.2 if cid == 0 else 0.88
	var legs: Array = []
	for sx in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.position = Vector3(sx * 0.15 * wide, 0.9, 0)
		root.add_child(piv)
		_box(piv, Vector3(0.2 * wide, 0.86, 0.22), Vector3(0, -0.43, 0), cloth.darkened(0.25))
		_box(piv, Vector3(0.22 * wide, 0.12, 0.3), Vector3(0, -0.84, -0.03), Color(0.08, 0.08, 0.08))
		legs.append(piv)
	_box(root, Vector3(0.52 * wide, 0.62, 0.3), Vector3(0, 1.2, 0), cloth)
	_box(root, Vector3(0.56 * wide, 0.28, 0.34), Vector3(0, 1.3, 0), tc)
	var head := Node3D.new()
	head.position = Vector3(0, 1.62, 0)
	root.add_child(head)
	_ball(head, 0.15, Vector3.ZERO, skin)
	if cid == 0:
		_ball(head, 0.185, Vector3(0, 0.05, 0), Color(0.2, 0.27, 0.18), 0.75)
		_box(head, Vector3(0.1, 0.05, 0.1), Vector3(0, 0.16, 0), Color(0.15, 0.2, 0.13))
	else:
		_box(head, Vector3(0.3, 0.07, 0.3), Vector3(0, 0.12, 0), tc)
		_box(head, Vector3(0.28, 0.03, 0.14), Vector3(0, 0.1, -0.2), tc.darkened(0.3))
		_box(head, Vector3(0.22, 0.08, 0.18), Vector3(0, -0.12, -0.02), Color(0.15, 0.15, 0.17))
	var gp := Node3D.new()
	gp.position = Vector3(0, 1.4, 0)
	root.add_child(gp)
	_box(gp, Vector3(0.12 * wide, 0.12, 0.5), Vector3(0.2, -0.06, -0.22), cloth)
	_box(gp, Vector3(0.12 * wide, 0.12, 0.4), Vector3(-0.12, -0.08, -0.3), cloth)
	_box(gp, Vector3(0.14 * wide, 0.14, 0.12), Vector3(-0.32 * wide, -0.1, 0.0), tc)
	var holder := Node3D.new()
	holder.position = Vector3(0.18, -0.08, -0.38)
	gp.add_child(holder)
	root.scale = Vector3.ONE * sc
	root.set_meta("legs", legs)
	root.set_meta("head", head)
	root.set_meta("gp", gp)
	root.set_meta("holder", holder)
	return root


func init_actor(pos: Vector3, yw: float) -> void:
	var cd: Dictionary = CHARS[char_id]
	max_hp = int(cd.hp)
	hp = max_hp
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(42.0)
	floor_snap_length = 0.4
	col = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)
	model = build_model(char_id, team)
	add_child(model)
	global_position = pos
	yaw = yw
	rotation.y = yw
	net_pos = pos
	net_yaw = yw
	prev_pos = pos
	ai_last_pos = pos
	ammo = [int(W[0].mag), int(W[1].mag), int(W[2].mag)]
	wpn = 1
	if ai_on:
		var r := randf()
		wpn = 0 if r < 0.2 else (1 if r < 0.82 else 2)
	_set_model_weapon()
	if is_local:
		display_name = "SIZ"
		model.visible = false
		cam = Camera3D.new()
		cam.position = Vector3(0, 1.62, 0)
		cam.fov = 75.0
		cam.near = 0.05
		cam.far = 250.0
		add_child(cam)
		cam.current = true
		view_gun = Node3D.new()
		view_gun.position = Vector3(0.2, -0.2, -0.32)
		view_gun.scale = Vector3.ONE * 0.85
		cam.add_child(view_gun)
		view_holder = Node3D.new()
		view_gun.add_child(view_holder)
		_set_view_weapon()


func _set_model_weapon() -> void:
	var holder: Node3D = model.get_meta("holder")
	for c in holder.get_children():
		c.queue_free()
	var g := make_gun(wpn)
	holder.add_child(g)
	third_flash = g.get_meta("flash")


func _set_view_weapon() -> void:
	for c in view_holder.get_children():
		c.queue_free()
	var g := make_gun(wpn)
	view_holder.add_child(g)
	view_flash = g.get_meta("flash")


func set_weapon(i: int) -> void:
	if i == wpn:
		return
	wpn = i
	reload_t = 0.0
	if zoomed:
		set_zoom(false)
	_set_model_weapon()
	if is_local:
		_set_view_weapon()


func next_weapon() -> void:
	set_weapon((wpn + 1) % 3)


func set_zoom(z: bool) -> void:
	if not is_local:
		return
	zoomed = z and wpn == 2 and alive
	cam.fov = 26.0 if zoomed else 75.0
	view_gun.visible = (not zoomed) and alive


func toggle_zoom() -> void:
	if wpn == 2:
		set_zoom(not zoomed)


# ---------------------------------------------------------------- loop
func _physics_process(delta: float) -> void:
	fire_cd = maxf(0.0, fire_cd - delta)
	inv_t = maxf(0.0, inv_t - delta)
	if reload_t > 0.0:
		reload_t -= delta
		if reload_t <= 0.0:
			ammo[wpn] = int(W[wpn].mag)
	if is_local:
		_local(delta)
	elif ai_on and game.is_host:
		_ai(delta)
	else:
		_puppet(delta)
	_animate(delta)


func _local(delta: float) -> void:
	var hud = game.hud
	velocity.y -= GRAV * delta
	if not alive or game.frozen:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		hud.consume_look()
		hud.fire_edge = false
		return
	var look: Vector2 = hud.consume_look()
	var sens := 0.0042 * (0.4 if zoomed else 1.0)
	yaw -= look.x * sens
	pitch = clampf(pitch - look.y * sens, -1.4, 1.4)
	rotation.y = yaw
	cam.rotation.x = pitch
	var mv: Vector2 = hud.move_vec
	if Input.is_key_pressed(KEY_W): mv.y += 1.0
	if Input.is_key_pressed(KEY_S): mv.y -= 1.0
	if Input.is_key_pressed(KEY_D): mv.x += 1.0
	if Input.is_key_pressed(KEY_A): mv.x -= 1.0
	mv = mv.limit_length(1.0)
	var dir := global_transform.basis.x * mv.x - global_transform.basis.z * mv.y
	var cd: Dictionary = CHARS[char_id]
	var spd: float = float(cd.speed) * (0.55 if zoomed else 1.0)
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	if is_on_floor() and (hud.jump_held or Input.is_key_pressed(KEY_SPACE)):
		velocity.y = float(cd.jump)
	move_and_slide()
	var w: Dictionary = W[wpn]
	var want := false
	if bool(w.auto):
		want = hud.fire_held
	else:
		want = hud.fire_edge
	hud.fire_edge = false
	if want:
		try_fire()


func try_fire() -> void:
	var w: Dictionary = W[wpn]
	if fire_cd > 0.0 or reload_t > 0.0 or not alive:
		return
	if int(ammo[wpn]) <= 0:
		start_reload()
		return
	ammo[wpn] = int(ammo[wpn]) - 1
	fire_cd = float(w.rate)
	var sp := float(w.spread)
	var hv := Vector2(velocity.x, velocity.z).length()
	if wpn == 2:
		sp = 0.0 if (zoomed and hv < 0.5) else 0.06
	else:
		sp *= 1.0 + hv * 0.1 + (0.0 if is_on_floor() else 1.5)
	var b := cam.global_transform.basis
	var d := (-b.z + b.x * randf_range(-sp, sp) + b.y * randf_range(-sp, sp)).normalized()
	game.shoot_ray(self, cam.global_position, d, w, 1.0)
	kick = 1.0
	flash_t = 0.05
	pitch = clampf(pitch + (0.03 if wpn == 2 else 0.01), -1.4, 1.4)
	if int(ammo[wpn]) == 0:
		start_reload()


func start_reload() -> void:
	var w: Dictionary = W[wpn]
	if reload_t > 0.0 or int(ammo[wpn]) >= int(w.mag) or not alive:
		return
	reload_t = float(w.reload)
	if zoomed:
		set_zoom(false)
	game.play_sound("reload", global_position, -2.0)


func _puppet(delta: float) -> void:
	var k := minf(1.0, delta * 14.0)
	global_position = global_position.lerp(net_pos, k)
	yaw = lerp_angle(yaw, net_yaw, k)
	rotation.y = yaw
	pitch = lerpf(pitch, net_pitch, k)


func _animate(delta: float) -> void:
	var sp := 0.0
	if is_local or (ai_on and game.is_host):
		sp = Vector2(velocity.x, velocity.z).length()
	else:
		sp = global_position.distance_to(prev_pos) / maxf(delta, 0.001)
		prev_pos = global_position
	moving = sp > 0.6 and alive
	var legs: Array = model.get_meta("legs")
	var sw := 0.0
	if moving:
		walk_t += delta * clampf(sp, 2.0, 7.0) * 1.8
		sw = sin(walk_t) * 0.8
	legs[0].rotation.x = sw
	legs[1].rotation.x = -sw
	var head: Node3D = model.get_meta("head")
	var gp: Node3D = model.get_meta("gp")
	head.rotation.x = pitch * 0.8
	gp.rotation.x = pitch
	if flash_t > 0.0:
		flash_t -= delta
	if third_flash:
		third_flash.visible = flash_t > 0.0 and not is_local
	if is_local and view_gun:
		if view_flash:
			view_flash.visible = flash_t > 0.0
		kick = maxf(0.0, kick - delta * 8.0)
		var bob := sin(walk_t * 1.0) * 0.012 if moving else 0.0
		view_gun.position = Vector3(0.2 + bob, -0.2 + absf(bob), -0.32 + kick * 0.07)
		view_gun.rotation.x = kick * 0.08


func show_flash() -> void:
	flash_t = 0.05


# ---------------------------------------------------------------- life
func die() -> void:
	alive = false
	col.set_deferred("disabled", true)
	if is_local:
		set_zoom(false)
		cam.fov = 75.0
		view_gun.visible = false
		var tw := create_tween()
		tw.tween_property(cam, "position:y", 0.35, 0.5)
		tw.parallel().tween_property(cam, "rotation:z", 0.6, 0.5)
	else:
		create_tween().tween_property(model, "rotation:x", -PI / 2.0, 0.35)


func respawn(pos: Vector3, yw: float) -> void:
	alive = true
	hp = max_hp
	inv_t = 2.0
	reload_t = 0.0
	ammo = [int(W[0].mag), int(W[1].mag), int(W[2].mag)]
	global_position = pos
	velocity = Vector3.ZERO
	net_pos = pos
	prev_pos = pos
	yaw = yw
	net_yaw = yw
	pitch = 0.0
	rotation.y = yw
	col.set_deferred("disabled", false)
	model.rotation = Vector3.ZERO
	if is_local:
		cam.position = Vector3(0, 1.62, 0)
		cam.rotation = Vector3.ZERO
		view_gun.visible = true
	if ai_on:
		ai_target = null
		ai_vis = false


# ---------------------------------------------------------------- AI
static func _adiff(a: float, b: float) -> float:
	return wrapf(b - a + PI, 0.0, TAU) - PI


func _ai(delta: float) -> void:
	velocity.y -= GRAV * delta
	if not alive or game.frozen:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	ai_think_t -= delta
	if ai_think_t <= 0.0:
		ai_think_t = 0.2
		_ai_pick_target()
	ai_strafe_t -= delta
	if ai_strafe_t <= 0.0:
		ai_strafe_t = randf_range(0.8, 2.0)
		if randf() < 0.6:
			ai_strafe = -ai_strafe
	var move_dir := Vector3.ZERO
	var cd: Dictionary = CHARS[char_id]
	var spd: float = float(cd.speed) * 0.85
	var want_yaw := yaw
	var turn_speed := 3.5
	if ai_target != null and is_instance_valid(ai_target) and ai_target.alive:
		turn_speed = 6.0
		var tp := ai_target.global_position + Vector3(0, 1.3, 0)
		var ep := global_position + Vector3(0, 1.55, 0)
		var to := tp - ep
		var flat := Vector3(to.x, 0, to.z)
		var dist := flat.length()
		want_yaw = atan2(-flat.x, -flat.z)
		var fwd := flat.normalized()
		var right := fwd.cross(Vector3.UP)
		var pref := 12.0
		if wpn == 2:
			pref = 22.0
		elif wpn == 0:
			pref = 8.0
		if dist > pref + 3.0:
			move_dir = fwd
		elif dist < pref - 4.0:
			move_dir = -fwd * 0.7
		move_dir += right * ai_strafe * 0.8
		pitch = lerpf(pitch, atan2(to.y, maxf(dist, 0.1)), minf(1.0, delta * 8.0))
		ai_react -= delta
		var err := absf(_adiff(yaw, want_yaw))
		if ai_vis and ai_react <= 0.0 and err < 0.12:
			_ai_shoot(ep, tp, dist)
	else:
		var to2 := ai_wp - global_position
		to2.y = 0.0
		if ai_wp == Vector3.ZERO or to2.length() < 2.5:
			ai_wp = game.random_waypoint(team)
		else:
			move_dir = to2.normalized()
			want_yaw = atan2(-to2.x, -to2.z)
		pitch = lerpf(pitch, 0.0, minf(1.0, delta * 4.0))
	yaw += clampf(_adiff(yaw, want_yaw), -turn_speed * delta, turn_speed * delta)
	rotation.y = yaw
	if move_dir.length() > 0.01:
		move_dir = move_dir.normalized()
		if ai_turn_t > 0.0:
			ai_turn_t -= delta
			move_dir = move_dir.rotated(Vector3.UP, ai_turn)
		var pr := _ai_probe(move_dir)
		if pr == 1:
			if is_on_floor():
				velocity.y = float(cd.jump)
		elif pr == 2:
			ai_turn = randf_range(0.9, 1.5) * (1.0 if randf() < 0.5 else -1.0)
			ai_turn_t = 0.6
		ai_stuck_t += delta
		if ai_stuck_t >= 1.0:
			ai_stuck_t = 0.0
			if global_position.distance_to(ai_last_pos) < 0.5:
				ai_wp = game.random_waypoint(team)
				ai_turn = randf_range(1.0, 2.2) * (1.0 if randf() < 0.5 else -1.0)
				ai_turn_t = 0.8
			ai_last_pos = global_position
	velocity.x = move_dir.x * spd
	velocity.z = move_dir.z * spd
	move_and_slide()


func _ai_probe(dir: Vector3) -> int:
	var space := get_world_3d().direct_space_state
	var low_from := global_position + Vector3(0, 0.35, 0)
	var high_from := global_position + Vector3(0, 1.5, 0)
	var q1 := PhysicsRayQueryParameters3D.create(low_from, low_from + dir * 1.4, 1)
	var q2 := PhysicsRayQueryParameters3D.create(high_from, high_from + dir * 1.4, 1)
	var low := not space.intersect_ray(q1).is_empty()
	var high := not space.intersect_ray(q2).is_empty()
	if high:
		return 2
	if low:
		return 1
	return 0


func _ai_pick_target() -> void:
	var best: Actor = null
	var bd := 1e9
	var eye := global_position + Vector3(0, 1.55, 0)
	for a in game.actors.values():
		if a.team == team or not a.alive:
			continue
		var d := eye.distance_to(a.global_position)
		if d < bd and d < 60.0 and game.los(eye, a.global_position + Vector3(0, 1.2, 0)):
			bd = d
			best = a
	ai_vis = best != null
	if best != null:
		if best != ai_target:
			ai_react = randf_range(0.35, 0.7)
		ai_target = best
		ai_lost_t = 0.0
	elif ai_target != null:
		ai_lost_t += 0.2
		if ai_lost_t > 2.5:
			ai_target = null


func _ai_shoot(ep: Vector3, tp: Vector3, dist: float) -> void:
	if fire_cd > 0.0:
		return
	var w: Dictionary = W[wpn]
	var mult := 2.2 if wpn == 1 else 1.6
	fire_cd = float(w.rate) * mult + randf() * 0.15
	var err := 0.015 + dist * 0.0012
	var d := (tp - ep).normalized()
	var right := d.cross(Vector3.UP).normalized()
	var up := right.cross(d).normalized()
	d = (d + right * randf_range(-1.0, 1.0) * err + up * randf_range(-1.0, 1.0) * err).normalized()
	flash_t = 0.05
	game.shoot_ray(self, ep, d, w, 0.6)
