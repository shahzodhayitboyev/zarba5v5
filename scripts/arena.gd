class_name Arena
extends RefCounted

static var _tex: ImageTexture
static var _mats := {}


static func _get_tex() -> ImageTexture:
	if _tex != null:
		return _tex
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y in 64:
		for x in 64:
			var v := 0.86 + rng.randf() * 0.14
			if x % 32 == 0 or y % 32 == 0:
				v *= 0.7
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	_tex = ImageTexture.create_from_image(img)
	return _tex


static func _mat(c: Color, scale := 0.5) -> StandardMaterial3D:
	var key := str(c) + str(scale)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = _get_tex()
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = 0.95
	_mats[key] = m
	return m


static func _b(root: Node3D, pos: Vector3, size: Vector3, c: Color, rot := Vector3.ZERO, scale := 0.5) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(c, scale)
	body.add_child(mi)
	body.position = pos
	body.rotation = rot
	root.add_child(body)


# nuqtaviy simmetriya: (x,z) -> (-x,-z)
static func _s(root: Node3D, pos: Vector3, size: Vector3, c: Color, rot := Vector3.ZERO) -> void:
	_b(root, pos, size, c, rot)
	_b(root, Vector3(-pos.x, pos.y, -pos.z), size, c, Vector3(rot.x, rot.y + PI, rot.z))


static func _cyl(root: Node3D, pos: Vector3, r: float, h: float, c: Color) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = _mat(c, 0.6)
	body.add_child(mi)
	body.position = pos + Vector3(0, h * 0.5, 0)
	root.add_child(body)


static func build(root: Node3D) -> Array:
	var sand := Color(0.78, 0.68, 0.5)
	var concrete := Color(0.62, 0.64, 0.66)
	var brick := Color(0.66, 0.38, 0.3)
	var crate := Color(0.55, 0.4, 0.22)
	var metal := Color(0.35, 0.42, 0.48)
	var green := Color(0.3, 0.42, 0.3)

	# muhit
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.28, 0.5, 0.85)
	psm.sky_horizon_color = Color(0.75, 0.82, 0.9)
	psm.ground_horizon_color = Color(0.75, 0.82, 0.9)
	psm.ground_bottom_color = Color(0.5, 0.45, 0.38)
	sky.sky_material = psm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.84, 0.92)
	env.fog_density = 0.006
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	root.add_child(sun)

	# yer va devorlar
	_b(root, Vector3(0, -0.5, 0), Vector3(80, 1, 80), sand, Vector3.ZERO, 0.3)
	_b(root, Vector3(38, 4, 0), Vector3(2, 8, 80), concrete)
	_b(root, Vector3(-38, 4, 0), Vector3(2, 8, 80), concrete)
	_b(root, Vector3(0, 4, 38), Vector3(80, 8, 2), concrete)
	_b(root, Vector3(0, 4, -38), Vector3(80, 8, 2), concrete)

	# markaziy bino (x: -7..7, z: -5..5)
	for sz in [-5.0, 5.0]:
		_b(root, Vector3(-4.5, 1.85, sz), Vector3(5, 3.7, 0.6), brick)
		_b(root, Vector3(4.5, 1.85, sz), Vector3(5, 3.7, 0.6), brick)
	for sx in [-7.0, 7.0]:
		_b(root, Vector3(sx, 1.85, -3.25), Vector3(0.6, 3.7, 3.5), brick)
		_b(root, Vector3(sx, 1.85, 3.25), Vector3(0.6, 3.7, 3.5), brick)
	_b(root, Vector3(0, 3.85, 0), Vector3(14.6, 0.3, 10.6), concrete)
	_b(root, Vector3(0, 1.85, 0), Vector3(1.2, 3.7, 1.2), concrete)
	_s(root, Vector3(-3.5, 0.5, -2.2), Vector3(1.5, 1.0, 1.5), crate)
	# tom parapet
	_b(root, Vector3(0, 4.3, 5.0), Vector3(14.6, 0.6, 0.3), concrete)
	_b(root, Vector3(0, 4.3, -5.0), Vector3(14.6, 0.6, 0.3), concrete)
	# tomga chiqish panduslari
	var ang := atan(4.0 / 12.0)
	_s(root, Vector3(12.94, 1.81, 3.5), Vector3(13.2, 0.4, 3.0), metal, Vector3(0, 0, -ang))

	# bazalar (spawn) - z=+-33
	_s(root, Vector3(0, 1.5, 35.5), Vector3(24, 3, 0.6), concrete)
	_s(root, Vector3(-12, 1.5, 33), Vector3(0.6, 3, 5.5), concrete)
	_s(root, Vector3(12, 1.5, 33), Vector3(0.6, 3, 5.5), concrete)
	_s(root, Vector3(-8, 0.6, 26), Vector3(2.4, 1.2, 1.2), crate)
	_s(root, Vector3(8, 0.6, 26), Vector3(2.4, 1.2, 1.2), crate)
	_s(root, Vector3(0, 0.75, 24), Vector3(1.6, 1.5, 1.6), green)

	# yon yo'lak devorlari
	_s(root, Vector3(24, 1.5, 0), Vector3(0.6, 3, 16), concrete)

	# panohlar
	_s(root, Vector3(12, 0.6, 14), Vector3(2.4, 1.2, 2.4), crate)
	_s(root, Vector3(-9, 0.5, 18), Vector3(3, 1.0, 1.2), crate)
	_s(root, Vector3(22, 1.0, 20), Vector3(2, 2.0, 2), green)
	_s(root, Vector3(-18, 0.6, 10), Vector3(1.6, 1.2, 4), crate)
	_s(root, Vector3(0, 0.6, 18), Vector3(4, 1.2, 1.2), brick)
	_s(root, Vector3(28, 0.75, 8), Vector3(2.5, 1.5, 2.5), crate)
	_s(root, Vector3(-26, 1.2, 24), Vector3(3, 2.4, 3), concrete)
	_s(root, Vector3(15, 0.6, -8), Vector3(2, 1.2, 2), crate)
	_s(root, Vector3(-6, 0.6, -10), Vector3(3, 1.2, 1.2), brick)
	_s(root, Vector3(-10, 0.65, 8), Vector3(6, 1.3, 0.5), concrete)

	# ustunlar va bochkalar
	for p in [Vector3(8, 0, -16), Vector3(-16, 0, -20), Vector3(30, 0, -22)]:
		_cyl(root, p, 0.6, 3.5, concrete)
		_cyl(root, Vector3(-p.x, 0, -p.z), 0.6, 3.5, concrete)
	for p in [Vector3(14, 0, -18), Vector3(-30, 0, 14), Vector3(4, 0, 12)]:
		_cyl(root, p, 0.4, 1.1, Color(0.7, 0.2, 0.15))
		_cyl(root, p + Vector3(0.95, 0, 0.4), 0.4, 1.1, Color(0.2, 0.35, 0.6))
		_cyl(root, Vector3(-p.x, 0, -p.z), 0.4, 1.1, Color(0.7, 0.2, 0.15))
		_cyl(root, Vector3(-p.x - 0.95, 0, -p.z - 0.4), 0.4, 1.1, Color(0.2, 0.35, 0.6))

	var wps: Array = [
		Vector3(0, 0.1, 14), Vector3(0, 0.1, -14), Vector3(14, 0.1, 0), Vector3(-14, 0.1, 0),
		Vector3(0, 0.1, 3), Vector3(0, 0.1, -3), Vector3(10, 0.1, 22), Vector3(-10, 0.1, 22),
		Vector3(10, 0.1, -22), Vector3(-10, 0.1, -22), Vector3(20, 0.1, 12), Vector3(-20, 0.1, -12),
		Vector3(18, 0.1, -14), Vector3(-18, 0.1, 14), Vector3(30, 0.1, -2), Vector3(-30, 0.1, 2),
		Vector3(26, 0.1, 14), Vector3(-26, 0.1, -14), Vector3(0, 0.1, 28), Vector3(0, 0.1, -28),
		Vector3(6, 0.1, 6.5), Vector3(-6, 0.1, -6.5),
	]
	return wps
