class_name Arena
extends RefCounted

# 0 = past, 1 = o'rta (soyalar), 2 = yuqori (soya + MSAA + glow)
static var quality := 2
static var _tex := {}
static var _mats := {}


static func _get_tex(kind: String) -> ImageTexture:
	if _tex.has(kind):
		return _tex[kind]
	var base := 128 if kind == "sand" else 64
	var sz := base * 2
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + kind.length()
	var nz := FastNoiseLite.new()
	nz.seed = 17 + kind.length()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.fractal_type = FastNoiseLite.FRACTAL_FBM
	nz.fractal_octaves = 4
	nz.frequency = 0.02 if kind == "sand" else 0.035
	for y in sz:
		for x in sz:
			var u := x / 2
			var w := y / 2
			var v := 0.9 + rng.randf() * 0.1
			var col := Color(1, 1, 1)
			var big := nz.get_noise_2d(float(x), float(y))
			match kind:
				"concrete":
					v *= 1.0 + big * 0.28
					if u % 32 == 0 or w % 32 == 0:
						v *= 0.68
					if (u * 7 + w * 13) % 97 == 0:
						v *= 0.8
					if big > 0.35:
						v *= 0.86
				"brick":
					var row := w / 8
					var off := 8 if row % 2 == 1 else 0
					if w % 8 == 0 or (u + off) % 16 == 0:
						v = 0.6 + rng.randf() * 0.06
					else:
						var bid := ((u + off) / 16 + row * 5) % 7
						v *= 0.8 + float(bid) * 0.04
						v *= 1.0 + big * 0.22
				"crate":
					v = 0.85 + 0.15 * sin(float(w) * 1.7 + float(u % 16) * 0.3) + rng.randf() * 0.05
					v *= 1.0 + big * 0.18
					if u % 16 == 0:
						v *= 0.55
					if u < 3 or w < 3 or u > base - 4 or w > base - 4:
						v *= 0.6
					if absi(u - w) < 2 or absi(u + w - base) < 2:
						v *= 0.7
				"metal":
					v = 0.78 + 0.22 * (0.5 + 0.5 * sin(float(u) * 0.8))
					v *= 1.0 + big * 0.2
					if w % 32 == 0:
						v *= 0.6
				"sand":
					v = 0.8 + rng.randf() * 0.14
					v *= 1.0 + big * 0.35
					if (u * 31 + w * 17) % 53 == 0:
						v *= 0.75
					col = Color(1.0, 0.98 - 0.05 * clampf(big + 0.5, 0.0, 1.0), 0.94 - 0.1 * clampf(big, 0.0, 1.0))
			img.set_pixel(x, y, Color(clampf(v * col.r, 0, 1), clampf(v * col.g, 0, 1), clampf(v * col.b, 0, 1)))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex[kind] = t
	return t


static func _get_normal(kind: String) -> ImageTexture:
	var key := "n_" + kind
	if _tex.has(key):
		return _tex[key]
	var src: Image = _get_tex(kind).get_image()
	var img: Image = src.duplicate()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	var st := {"brick": 5.0, "crate": 3.0, "concrete": 2.5, "metal": 2.0, "sand": 2.0}
	img.bump_map_to_normal_map(float(st.get(kind, 2.0)))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t


static func _mat(c: Color, kind := "concrete", scale := 0.5) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [str(c), kind, str(scale)]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = _get_tex(kind)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = 0.5 if kind == "metal" else 0.95
	m.metallic = 0.45 if kind == "metal" else 0.0
	m.normal_enabled = true
	m.normal_texture = _get_normal(kind)
	m.normal_scale = 1.0
	_mats[key] = m
	return m


static func _b(root: Node3D, pos: Vector3, size: Vector3, c: Color, rot := Vector3.ZERO, kind := "concrete", scale := 0.5) -> void:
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
	mi.material_override = _mat(c, kind, scale)
	body.add_child(mi)
	if kind == "crate" and quality >= 1:
		_trim(body, size)
	body.position = pos
	body.rotation = rot
	root.add_child(body)


static func _trim(body: Node3D, size: Vector3) -> void:
	var tm := _mat(Color(0.28, 0.2, 0.12), "metal", 1.0)
	var e := 0.05
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.09, size.y + 0.02, 0.09)
			mi.mesh = bm
			mi.material_override = tm
			mi.position = Vector3(sx * (size.x * 0.5 - e * 0.2), 0, sz * (size.z * 0.5 - e * 0.2))
			body.add_child(mi)
	for sy in [-1.0, 1.0]:
		var mi2 := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(size.x + 0.02, 0.07, size.z + 0.02)
		mi2.mesh = bm2
		mi2.material_override = tm
		mi2.position = Vector3(0, sy * (size.y * 0.5 - 0.03), 0)
		body.add_child(mi2)


# nuqtaviy simmetriya: (x,z) -> (-x,-z)
static func _s(root: Node3D, pos: Vector3, size: Vector3, c: Color, kind := "concrete", rot := Vector3.ZERO) -> void:
	_b(root, pos, size, c, rot, kind)
	_b(root, Vector3(-pos.x, pos.y, -pos.z), size, c, Vector3(rot.x, rot.y + PI, rot.z), kind)


static func _deco(root: Node3D, pos: Vector3, size: Vector3, c: Color, kind := "concrete", scale := 0.5) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(c, kind, scale)
	mi.position = pos
	root.add_child(mi)


static func _cyl(root: Node3D, pos: Vector3, r: float, h: float, c: Color, kind := "metal") -> void:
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
	cm.radial_segments = 16
	mi.mesh = cm
	mi.material_override = _mat(c, kind, 0.6)
	body.add_child(mi)
	body.position = pos + Vector3(0, h * 0.5, 0)
	root.add_child(body)


static func _lamp(root: Node3D, pos: Vector3) -> void:
	_cyl(root, pos, 0.12, 5.0, Color(0.25, 0.27, 0.3))
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.56
	sm.radial_segments = 10
	sm.rings = 5
	head.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.93, 0.7)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	head.material_override = m
	head.position = pos + Vector3(0, 5.2, 0)
	root.add_child(head)
	if quality >= 2:
		var ol := OmniLight3D.new()
		ol.light_color = Color(1.0, 0.9, 0.7)
		ol.light_energy = 1.1
		ol.omni_range = 13.0
		ol.position = pos + Vector3(0, 5.0, 0)
		root.add_child(ol)


static func _sandbags(root: Node3D, pos: Vector3, n: int, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(n * 0.8, 0.95, 0.6)
	cs.shape = sh
	cs.position.y = 0.475
	body.add_child(cs)
	var mat := _mat(Color(0.74, 0.66, 0.46), "sand", 1.2)
	for layer in 2:
		for i in n:
			var mi := MeshInstance3D.new()
			var cm := CapsuleMesh.new()
			cm.radius = 0.23
			cm.height = 0.85
			cm.radial_segments = 8
			cm.rings = 3
			mi.mesh = cm
			mi.material_override = mat
			mi.rotation.z = PI / 2.0
			mi.position = Vector3((i - (n - 1) * 0.5) * 0.8 + (0.4 if layer == 1 else 0.0) - (0.2 if layer == 1 else 0.0), 0.23 + layer * 0.4, 0)
			body.add_child(mi)
	body.position = pos
	body.rotation.y = yaw
	root.add_child(body)


static func _container(root: Node3D, pos: Vector3, c: Color, yaw: float) -> void:
	_b(root, pos, Vector3(6.0, 2.6, 2.4), c, Vector3(0, yaw, 0), "metal", 0.7)
	# eshik chiziqlari
	var d := Vector3(cos(yaw), 0, -sin(yaw))
	_deco(root, pos + d * 3.02, Vector3(0.05, 2.4, 2.2), c.darkened(0.45), "metal")
	_deco(root, pos - d * 3.02, Vector3(0.05, 2.4, 2.2), c.darkened(0.45), "metal")


static var cloud_mat: StandardMaterial3D


static func _window(root: Node3D, pos: Vector3, yaw: float) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	root.add_child(holder)
	_deco(holder, Vector3.ZERO, Vector3(1.9, 1.4, 0.1), Color(0.85, 0.85, 0.82))
	var glass := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.6, 1.1, 0.12)
	glass.mesh = bm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.08, 0.16, 0.26)
	gm.metallic = 0.9
	gm.roughness = 0.12
	gm.emission_enabled = true
	gm.emission = Color(0.25, 0.5, 0.8)
	gm.emission_energy_multiplier = 0.35
	glass.material_override = gm
	holder.add_child(glass)
	_deco(holder, Vector3.ZERO, Vector3(0.06, 1.1, 0.14), Color(0.85, 0.85, 0.82))


static func _flag(root: Node3D, pos: Vector3, c: Color) -> void:
	_cyl(root, pos, 0.07, 7.0, Color(0.7, 0.7, 0.72))
	var piv := Node3D.new()
	piv.position = pos + Vector3(0, 6.4, 0)
	piv.add_to_group("flag")
	root.add_child(piv)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.0, 1.2, 0.04)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	mi.material_override = m
	mi.position = Vector3(1.0, 0, 0)
	piv.add_child(mi)


static func _pine(root: Node3D, pos: Vector3, h: float) -> void:
	_cyl(root, pos, 0.25, h * 0.35, Color(0.45, 0.32, 0.2), "crate")
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.14, 0.34, 0.2)
	m.roughness = 1.0
	for i in 3:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 1.8 - float(i) * 0.5
		cm.height = h * 0.42
		cm.radial_segments = 9
		mi.mesh = cm
		mi.material_override = m
		mi.position = pos + Vector3(0, h * 0.3 + float(i) * h * 0.22 + h * 0.21, 0)
		root.add_child(mi)


static func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 7:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x) * 0.035
		var base := d * rng.randf_range(0.0, 0.12)
		var h := rng.randf_range(0.25, 0.5)
		var tip := base + d * rng.randf_range(0.05, 0.18) + Vector3(0, h, 0)
		for v in [base - side, base + side, tip]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()


static func _scatter(root: Node3D, mesh: Mesh, count: int, seed_v: int, smin: float, smax: float, palette: Array, flat: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		var p := Vector3(rng.randf_range(-36.0, 36.0), 0, rng.randf_range(-36.0, 36.0))
		var tries := 0
		while tries < 8 and ((absf(p.x) < 8.5 and absf(p.z) < 6.5) or absf(p.x) < 3.3 or absf(p.z) < 2.8 or (absf(p.z) > 24.0 and absf(p.x) < 16.5)):
			p = Vector3(rng.randf_range(-36.0, 36.0), 0, rng.randf_range(-36.0, 36.0))
			tries += 1
		var s := rng.randf_range(smin, smax)
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		b = b.scaled(Vector3(s, s * (0.55 if flat else 1.0) * rng.randf_range(0.7, 1.3), s))
		var lift := Vector3(0, s * 0.2, 0) if flat else Vector3.ZERO
		mm.set_instance_transform(i, Transform3D(b, p + lift))
		mm.set_instance_color(i, palette[rng.randi() % palette.size()])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	mi.material_override = m
	root.add_child(mi)


static func _dust(root: Node3D) -> void:
	var pt := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.07, 0.07)
	pt.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.92, 0.75, 0.35)
	pt.material_override = mat
	pt.amount = 220 if quality >= 2 else 110
	pt.lifetime = 9.0
	pt.preprocess = 9.0
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pt.emission_box_extents = Vector3(36, 4, 36)
	pt.direction = Vector3(1, 0.1, 0.3)
	pt.spread = 40.0
	pt.initial_velocity_min = 0.2
	pt.initial_velocity_max = 0.7
	pt.gravity = Vector3.ZERO
	pt.position = Vector3(0, 4, 0)
	pt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pt)
	pt.emitting = true


static func _clouds(root: Node3D) -> void:
	var n := FastNoiseLite.new()
	n.seed = 3
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.frequency = 0.012
	var src := n.get_seamless_image(256, 256)
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		for x in 256:
			var v := src.get_pixel(x, y).r
			img.set_pixel(x, y, Color(1, 1, 1, smoothstep(0.52, 0.8, v) * 0.9))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = Color(1.0, 0.98, 0.95, 1.0)
	m.uv1_scale = Vector3(4, 4, 1)
	cloud_mat = m
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 700)
	mi.mesh = pm
	mi.material_override = m
	mi.position = Vector3(0, 150, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static func build(root: Node3D) -> Array:
	var sand := Color(0.68, 0.56, 0.4)
	var concrete := Color(0.66, 0.68, 0.7)
	var dconc := Color(0.5, 0.52, 0.55)
	var brick := Color(0.8, 0.5, 0.4)
	var crate := Color(0.75, 0.55, 0.32)
	var metal := Color(0.45, 0.52, 0.58)
	var green := Color(0.32, 0.5, 0.36)

	# muhit
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.12, 0.3, 0.68)
	psm.sky_horizon_color = Color(0.95, 0.76, 0.58)
	psm.sky_curve = 0.2
	psm.ground_horizon_color = Color(0.88, 0.72, 0.58)
	psm.ground_bottom_color = Color(0.35, 0.3, 0.26)
	psm.ground_curve = 0.05
	psm.sun_angle_max = 32.0
	psm.sun_curve = 0.12
	sky.sky_material = psm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.9, 0.78, 0.66)
	env.fog_density = 0.006
	env.fog_sky_affect = 0.35
	env.fog_sun_scatter = 0.25
	if quality >= 1:
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.05
		env.tonemap_white = 6.0
		env.adjustment_enabled = true
		env.adjustment_saturation = 1.22
		env.adjustment_contrast = 1.1
		env.adjustment_brightness = 1.02
	if quality >= 2:
		env.glow_enabled = true
		env.glow_intensity = 0.6
		env.glow_bloom = 0.08
		env.glow_hdr_threshold = 0.95
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, -38, 0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.88, 0.72)
	if quality >= 1:
		sun.shadow_enabled = true
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 70.0
		sun.shadow_bias = 0.05
		sun.shadow_normal_bias = 1.0
		sun.shadow_blur = 1.6
	root.add_child(sun)
	# to'ldiruvchi sovuq yorug'lik (soyalarga ko'k tus)
	if quality >= 1:
		var fill := DirectionalLight3D.new()
		fill.rotation_degrees = Vector3(-30, 142, 0)
		fill.light_energy = 0.25
		fill.light_color = Color(0.6, 0.72, 1.0)
		fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		root.add_child(fill)

	# yer va devorlar
	_b(root, Vector3(0, -0.5, 0), Vector3(80, 1, 80), sand, Vector3.ZERO, "sand", 0.18)
	_b(root, Vector3(38, 3, 0), Vector3(2, 6, 80), dconc)
	_b(root, Vector3(-38, 3, 0), Vector3(2, 6, 80), dconc)
	_b(root, Vector3(0, 3, 38), Vector3(80, 6, 2), dconc)
	_b(root, Vector3(0, 3, -38), Vector3(80, 6, 2), dconc)
	# devor yuqorisidagi chiziq
	_deco(root, Vector3(0, 6.1, 38), Vector3(80.4, 0.3, 2.4), concrete)
	_deco(root, Vector3(0, 6.1, -38), Vector3(80.4, 0.3, 2.4), concrete)
	_deco(root, Vector3(38, 6.1, 0), Vector3(2.4, 0.3, 80.4), concrete)
	_deco(root, Vector3(-38, 6.1, 0), Vector3(2.4, 0.3, 80.4), concrete)

	# yo'llar va jamoa maydonlari (faqat bezak)
	_deco(root, Vector3(0, 0.02, 0), Vector3(6, 0.02, 76), Color(0.55, 0.52, 0.47), "concrete", 0.3)
	_deco(root, Vector3(0, 0.02, 0), Vector3(76, 0.02, 5), Color(0.55, 0.52, 0.47), "concrete", 0.3)
	_deco(root, Vector3(0, 0.03, 30), Vector3(32, 0.02, 11), Color(0.85, 0.35, 0.3), "concrete", 0.3)
	_deco(root, Vector3(0, 0.03, -30), Vector3(32, 0.02, 11), Color(0.3, 0.5, 0.9), "concrete", 0.3)

	# yo'l chiziqlari (uzuq oq)
	for i in 18:
		var zz2 := -34.0 + float(i) * 4.0
		if absf(zz2) < 8.0:
			continue
		_deco(root, Vector3(0, 0.04, zz2), Vector3(0.18, 0.02, 1.8), Color(0.95, 0.93, 0.85), "concrete", 0.3)
	for i in 18:
		var xx2 := -34.0 + float(i) * 4.0
		if absf(xx2) < 9.0:
			continue
		_deco(root, Vector3(xx2, 0.04, 0), Vector3(1.8, 0.02, 0.18), Color(0.95, 0.93, 0.85), "concrete", 0.3)
	# bazalar atrofida ogohlantiruvchi chiziq
	for t in [30.0, -30.0]:
		var hc := Color(0.95, 0.75, 0.1)
		for i in 8:
			_deco(root, Vector3(-14.0 + float(i) * 4.0, 0.045, t - 6.2 * signf(t)), Vector3(1.6, 0.02, 0.35), hc if i % 2 == 0 else Color(0.1, 0.1, 0.1), "concrete", 0.3)

	# uzoqdagi tog'lar
	var mrng := RandomNumberGenerator.new()
	mrng.seed = 42
	for i in 16:
		var ang := TAU * float(i) / 16.0 + mrng.randf() * 0.2
		var rad := 95.0 + mrng.randf() * 15.0
		var h := 22.0 + mrng.randf() * 22.0
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 26.0 + mrng.randf() * 12.0
		cm.height = h
		cm.radial_segments = 7
		mi.mesh = cm
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color(0.42, 0.46, 0.52).lerp(Color(0.6, 0.55, 0.48), mrng.randf())
		mm.roughness = 1.0
		mi.material_override = mm
		mi.position = Vector3(cos(ang) * rad, h * 0.5 - 2.0, sin(ang) * rad)
		root.add_child(mi)
		if h > 30.0:
			var cap := MeshInstance3D.new()
			var cc := CylinderMesh.new()
			cc.top_radius = 0.0
			cc.bottom_radius = cm.bottom_radius * 0.3
			cc.height = h * 0.3
			cc.radial_segments = 7
			cap.mesh = cc
			var capm := StandardMaterial3D.new()
			capm.albedo_color = Color(0.95, 0.96, 1.0)
			capm.roughness = 0.9
			cap.material_override = capm
			cap.position = mi.position + Vector3(0, h * 0.35, 0)
			root.add_child(cap)

	# markaziy bino (x: -7..7, z: -5..5)
	for sz in [-5.0, 5.0]:
		_b(root, Vector3(-4.5, 1.85, sz), Vector3(5, 3.7, 0.6), brick, Vector3.ZERO, "brick", 0.5)
		_b(root, Vector3(4.5, 1.85, sz), Vector3(5, 3.7, 0.6), brick, Vector3.ZERO, "brick", 0.5)
		_deco(root, Vector3(0, 3.6, sz), Vector3(4, 0.2, 0.7), concrete)
	for sx in [-7.0, 7.0]:
		_b(root, Vector3(sx, 1.85, -3.25), Vector3(0.6, 3.7, 3.5), brick, Vector3.ZERO, "brick", 0.5)
		_b(root, Vector3(sx, 1.85, 3.25), Vector3(0.6, 3.7, 3.5), brick, Vector3.ZERO, "brick", 0.5)
	_b(root, Vector3(0, 3.85, 0), Vector3(14.6, 0.3, 10.6), concrete)
	_b(root, Vector3(0, 1.85, 0), Vector3(1.2, 3.7, 1.2), concrete)
	_s(root, Vector3(-3.5, 0.5, -2.2), Vector3(1.5, 1.0, 1.5), crate, "crate", Vector3.ZERO)
	_deco(root, Vector3(0, 0.03, 0), Vector3(13.6, 0.02, 9.6), Color(0.45, 0.45, 0.48))
	# tom parapet va qurilmalar
	_b(root, Vector3(0, 4.3, 5.0), Vector3(14.6, 0.6, 0.3), concrete)
	_b(root, Vector3(0, 4.3, -5.0), Vector3(14.6, 0.6, 0.3), concrete)
	_b(root, Vector3(-3.0, 4.6, 0.5), Vector3(2.0, 1.0, 1.5), metal, Vector3.ZERO, "metal", 0.8)
	_b(root, Vector3(3.5, 4.5, -1.0), Vector3(1.4, 0.8, 1.4), metal, Vector3.ZERO, "metal", 0.8)
	_cyl(root, Vector3(5.5, 4.0, 1.5), 0.15, 3.0, Color(0.4, 0.4, 0.45))
	# tomga chiqish panduslari
	var ang2 := atan(4.0 / 12.0)
	_s(root, Vector3(12.94, 1.81, 3.5), Vector3(13.2, 0.4, 3.0), metal, "metal", Vector3(0, 0, -ang2))

	# bazalar (spawn) - z=+-33
	_s(root, Vector3(0, 1.5, 35.5), Vector3(24, 3, 0.6), concrete)
	_s(root, Vector3(-12, 1.5, 33), Vector3(0.6, 3, 5.5), concrete)
	_s(root, Vector3(12, 1.5, 33), Vector3(0.6, 3, 5.5), concrete)
	_s(root, Vector3(-8, 0.6, 26), Vector3(2.4, 1.2, 1.2), crate, "crate")
	_s(root, Vector3(8, 0.6, 26), Vector3(2.4, 1.2, 1.2), crate, "crate")
	_s(root, Vector3(0, 0.75, 24), Vector3(1.6, 1.5, 1.6), green, "crate")
	_sandbags(root, Vector3(-4, 0, 21), 4, 0.0)
	_sandbags(root, Vector3(4, 0, 21), 4, 0.0)
	_sandbags(root, Vector3(-4, 0, -21), 4, PI)
	_sandbags(root, Vector3(4, 0, -21), 4, PI)

	# yon yo'lak devorlari
	_s(root, Vector3(24, 1.5, 0), Vector3(0.6, 3, 16), concrete)

	# panohlar
	_s(root, Vector3(12, 0.6, 14), Vector3(2.4, 1.2, 2.4), crate, "crate")
	_s(root, Vector3(-9, 0.5, 18), Vector3(3, 1.0, 1.2), crate, "crate")
	_s(root, Vector3(22, 1.0, 20), Vector3(2, 2.0, 2), green, "crate")
	_s(root, Vector3(-18, 0.6, 10), Vector3(1.6, 1.2, 4), crate, "crate")
	_s(root, Vector3(0, 0.6, 18), Vector3(4, 1.2, 1.2), brick, "brick")
	_s(root, Vector3(28, 0.75, 8), Vector3(2.5, 1.5, 2.5), crate, "crate")
	_s(root, Vector3(-26, 1.2, 24), Vector3(3, 2.4, 3), concrete)
	_s(root, Vector3(15, 0.6, -8), Vector3(2, 1.2, 2), crate, "crate")
	_s(root, Vector3(-6, 0.6, -10), Vector3(3, 1.2, 1.2), brick, "brick")
	_s(root, Vector3(-10, 0.65, 8), Vector3(6, 1.3, 0.5), concrete)

	# konteynerlar
	_container(root, Vector3(20, 1.3, -26), Color(0.7, 0.25, 0.2), 0.0)
	_container(root, Vector3(-20, 1.3, 26), Color(0.2, 0.4, 0.7), 0.0)
	_container(root, Vector3(-31, 1.3, -14), Color(0.25, 0.5, 0.3), PI / 2.0)
	_container(root, Vector3(31, 1.3, 14), Color(0.8, 0.6, 0.2), PI / 2.0)

	# ustunlar, bochkalar, chiroqlar
	for p in [Vector3(8, 0, -16), Vector3(-16, 0, -20), Vector3(30, 0, -22)]:
		_cyl(root, p, 0.6, 3.5, concrete, "concrete")
		_cyl(root, Vector3(-p.x, 0, -p.z), 0.6, 3.5, concrete, "concrete")
	for p in [Vector3(14, 0, -18), Vector3(-30, 0, 14), Vector3(4, 0, 12)]:
		_cyl(root, p, 0.4, 1.1, Color(0.85, 0.25, 0.18))
		_cyl(root, p + Vector3(0.95, 0, 0.4), 0.4, 1.1, Color(0.25, 0.45, 0.8))
		_cyl(root, Vector3(-p.x, 0, -p.z), 0.4, 1.1, Color(0.85, 0.25, 0.18))
		_cyl(root, Vector3(-p.x - 0.95, 0, -p.z - 0.4), 0.4, 1.1, Color(0.25, 0.45, 0.8))
	for p in [Vector3(16, 0, 27), Vector3(-16, 0, 27), Vector3(16, 0, -27), Vector3(-16, 0, -27), Vector3(26, 0, 0), Vector3(-26, 0, 0)]:
		_lamp(root, p)

	# bezaklar
	for sx in [-4.5, 4.5]:
		_window(root, Vector3(sx, 2.2, -5.32), 0.0)
		_window(root, Vector3(sx, 2.2, 5.32), 0.0)
	for sz2 in [-3.25, 3.25]:
		_window(root, Vector3(-7.32, 2.2, sz2), PI / 2.0)
		_window(root, Vector3(7.32, 2.2, sz2), PI / 2.0)
	_flag(root, Vector3(16, 0, 31), Color(0.9, 0.2, 0.15))
	_flag(root, Vector3(-16, 0, -31), Color(0.2, 0.45, 0.95))
	for sgn in [-1.0, 1.0]:
		for zz in [-30.0, -22.0, -8.0, 3.0, 17.0, 28.0]:
			_pine(root, Vector3(35.0 * sgn, 0, zz + 2.0 * sgn), 6.0 + absf(zz) * 0.05)
	if quality >= 1:
		_clouds(root)
		var greens := [Color(0.45, 0.55, 0.2), Color(0.62, 0.6, 0.26), Color(0.34, 0.5, 0.22), Color(0.72, 0.64, 0.32)]
		_scatter(root, _tuft_mesh(), 1700 if quality >= 2 else 650, 21, 0.7, 1.5, greens, false)
		var rocks := [Color(0.5, 0.48, 0.45), Color(0.4, 0.4, 0.42), Color(0.58, 0.52, 0.44)]
		var rm := SphereMesh.new()
		rm.radius = 0.5
		rm.height = 1.0
		rm.radial_segments = 7
		rm.rings = 4
		_scatter(root, rm, 110, 33, 0.12, 0.45, rocks, true)
		for lx in [-3.5, 3.5]:
			var il := OmniLight3D.new()
			il.light_color = Color(1.0, 0.92, 0.78)
			il.light_energy = 1.4
			il.omni_range = 9.0
			il.position = Vector3(lx, 3.0, 0)
			root.add_child(il)

	if quality >= 1:
		_dust(root)
	if quality >= 2:
		var fl := [Color(1.0, 0.9, 0.3), Color(0.95, 0.95, 0.95), Color(0.9, 0.45, 0.6), Color(0.55, 0.6, 1.0)]
		var fm := SphereMesh.new()
		fm.radius = 0.5
		fm.height = 1.0
		fm.radial_segments = 5
		fm.rings = 3
		_scatter(root, fm, 260, 77, 0.05, 0.1, fl, false)

	var wps: Array = [
		Vector3(0, 0.1, 14), Vector3(0, 0.1, -14), Vector3(14, 0.1, 0), Vector3(-14, 0.1, 0),
		Vector3(0, 0.1, 3), Vector3(0, 0.1, -3), Vector3(10, 0.1, 22), Vector3(-10, 0.1, 22),
		Vector3(10, 0.1, -22), Vector3(-10, 0.1, -22), Vector3(20, 0.1, 12), Vector3(-20, 0.1, -12),
		Vector3(18, 0.1, -14), Vector3(-18, 0.1, 14), Vector3(34, 0.1, -2), Vector3(-34, 0.1, 2),
		Vector3(26, 0.1, 14), Vector3(-26, 0.1, -14), Vector3(0, 0.1, 28), Vector3(0, 0.1, -28),
		Vector3(6, 0.1, 6.5), Vector3(-6, 0.1, -6.5),
	]
	return wps
