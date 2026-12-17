class_name Arena
extends RefCounted

# 0 = past, 1 = o'rta (soyalar), 2 = yuqori (soya + MSAA + glow)
static var quality := 0
static var _tex := {}
static var _mats := {}


const TEX_VER := 3
const KINDS := ["concrete", "brick", "crate", "metal", "sand"]

static var _src := {}
static var _thread: Thread = null
static var _pre := {}
static var _pre_mutex := Mutex.new()


# past/o'rta: 256px, yuqori: 512px
static func _tex_size() -> int:
	return 512 if quality >= 2 else 256


static func _tkey(kind: String, sz: int) -> String:
	return "%s_%d" % [kind, sz]


static func _hash(x: int, y: int, s: int) -> float:
	var h: int = (x * 374761393 + y * 668265263 + s * 1442695041) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 255) / 255.0


static func _noise_bytes(seed_v: int, freq: float, octaves: int, sz: int) -> PackedByteArray:
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.fractal_type = FastNoiseLite.FRACTAL_FBM
	nz.fractal_octaves = octaves
	nz.frequency = freq
	var im: Image = nz.get_seamless_image(sz, sz)
	im.convert(Image.FORMAT_L8)
	return im.get_data()


# Fon oqimida ham ishlaydi (faqat Image bilan ishlaydi). Natija diskda keshlanadi.
static func _make_image(kind: String, sz: int) -> Image:
	var dir_abs := ProjectSettings.globalize_path("user://tex_cache")
	var path := "user://tex_cache/%s_v%d.png" % [_tkey(kind, sz), TEX_VER]
	if FileAccess.file_exists(path):
		var cached := Image.load_from_file(path)
		if cached != null and not cached.is_empty() and cached.get_width() == sz and cached.get_height() == sz:
			cached.convert(Image.FORMAT_RGB8)
			return cached
	var ki := KINDS.find(kind)
	var sd := ki + 1
	var k := float(sz) / 128.0
	var fk := 128.0 / float(sz)
	var bfreq := (0.02 if kind == "sand" else 0.035) * fk
	var big := _noise_bytes(17 + sd, bfreq, 4, sz)
	var fine := _noise_bytes(91 + sd, 0.2 * fk, 2, sz)
	var crack := _noise_bytes(53 + sd, 0.028 * fk, 3, sz)
	var out := PackedByteArray()
	out.resize(sz * sz * 3)
	var i := 0
	for y in sz:
		for x in sz:
			var b := float(big[y * sz + x]) / 127.5 - 1.0
			var f := float(fine[y * sz + x]) / 127.5 - 1.0
			var g := _hash(x, y, sd)
			var v := 0.8
			var cr := 1.0
			var cg := 1.0
			var cb := 1.0
			if ki == 0:
				# beton: plitalar, choklar, g'ovaklar, dog'lar
				v = 0.80 + 0.10 * b + 0.04 * f + (g - 0.5) * 0.05
				var p := sz / 4
				var px := x % p
				var py := y % p
				var j := maxi(1, int(1.2 * k))
				if px < j or py < j:
					v *= 0.62
				elif px == j or py == j:
					v *= 1.08
				if f < -0.6:
					v *= 0.8
				var sr := ((x / 8) * 37) % sz
				var st := float(big[sr * sz + x]) / 255.0
				v *= 1.0 - 0.14 * st * (0.5 + 0.5 * float(y) / float(sz))
				var m := 1.0 - smoothstep(-0.7, -0.35, b)
				cr = 1.0 - 0.04 * m
				cg = 1.0 - 0.02 * m
				cb = 1.0 - 0.07 * m
				v += 0.08
				# ingichka yoriqlar (faqat ayrim joylarda)
				if b > 0.05 and absi(int(crack[y * sz + x]) - 128) < 3:
					v *= 0.66
			elif ki == 1:
				# g'isht: har bir g'isht o'z tusida, cheti yoritilgan/soyali
				var rh := sz / 8
				var bl := sz / 4
				var mt := maxi(2, int(1.5 * k))
				var row := y / rh
				var off := (bl / 2) if row % 2 == 1 else 0
				var yy := y % rh
				var xx := (x + off) % bl
				if yy < mt or xx < mt:
					v = 0.86 + 0.06 * f + (g - 0.5) * 0.06
					cr = 0.88
				else:
					var bid := _hash(((x + off) / bl) % 4, row, 9)
					v = 0.74 + bid * 0.2 + 0.09 * b + 0.05 * f + (g - 0.5) * 0.05
					if yy == mt:
						v *= 1.14
					elif yy == rh - 1:
						v *= 0.84
					if xx == mt:
						v *= 1.08
					elif xx == bl - 1:
						v *= 0.88
					if f > 0.6:
						v *= 0.82
					# yedirilgan qirralar va och/to'q g'ishtlar
					if (yy < mt * 3 or xx < mt * 3) and f > 0.25:
						v *= 0.86
					if bid > 0.82:
						v *= 1.08
					elif bid < 0.15:
						v *= 0.82
					cg = 0.97 + 0.03 * bid
					cb = 0.92 + 0.06 * bid
			elif ki == 2:
				# yog'och quti: taxtalar, ramka, mixlar
				var ph := sz / 4
				var pidx := y / ph
				var py2 := y % ph
				var ring := sin((float(py2) * 1.3 + b * float(ph) * 0.25 + float(pidx) * 13.0) * 0.9 / k)
				v = 0.82 + 0.07 * ring + 0.06 * b + 0.02 * f + (g - 0.5) * 0.03
				# mayda tolalar va yog'och ko'zlari
				v += 0.045 * sin(float(y) * 2.1 / k + b * 14.0) * (0.5 + 0.5 * f)
				if int(crack[y * sz + x]) > 200:
					v *= 0.82
				var gw := maxi(1, int(1.5 * k))
				if py2 < gw:
					v *= 0.45
				elif py2 == gw:
					v *= 1.12
				var fw := sz / 16
				if x < fw or x >= sz - fw:
					v *= 0.78
				if x == fw or x == sz - fw - 1:
					v *= 0.6
				if absi(x - y) < gw or absi(x + y - sz) < gw:
					v *= 0.82
				var nx := x if x < sz / 2 else sz - 1 - x
				var dx := float(nx - fw / 2)
				var dy := float(py2 - ph / 2)
				if dx * dx + dy * dy <= (1.3 * k) * (1.3 * k):
					v = 0.3
				cg = 0.93 + f * 0.05
				cb = 0.82
			elif ki == 3:
				# gofrirlangan metall: qirralar, choklar, parchinlar, zang
				var rp := sz / 8
				var rx := x % rp
				var prof := 0.5 + 0.5 * cos(TAU * float(rx) / float(rp))
				v = 0.60 + 0.30 * prof + 0.07 * b + 0.03 * f + (g - 0.5) * 0.04
				var sp := sz / 4
				var sy := y % sp
				if sy < maxi(1, int(1.5 * k)):
					v *= 0.55
				if absf(float(sy) - 6.0 * k) < 1.4 * k and rx == 0:
					v *= 1.35
				var rm := smoothstep(0.35, 0.75, b + 0.3 * f) * 0.8
				cg = 1.0 - 0.3 * rm
				cb = 1.0 - 0.5 * rm
				v *= 1.0 - 0.2 * rm
				v += 0.04
				if absi(int(crack[y * sz + x]) - 150) < 2:
					v *= 1.22
				var drip := float(fine[x]) / 255.0
				if drip > 0.62:
					var d := (drip - 0.62) * (1.0 - float(sy) / float(sp))
					cg *= 1.0 - d * 0.7
					cb *= 1.0 - d * 1.2
			else:
				# qum: donalar, mayda to'lqinlar, qora nuqtalar
				v = 0.84 + 0.09 * b + 0.05 * f + (g - 0.5) * 0.07
				v += 0.03 * sin((float(x) * 0.45 + float(y) * 0.18 + b * 20.0) / k)
				if g > 0.992:
					v *= 0.7
				# mayda toshlar: yorug' tomoni va soyasi bilan
				var cell := maxi(4, int(8.0 * k))
				var h := _hash(x / cell, y / cell, 31)
				if h > 0.86:
					var dx := float(x % cell) - cell * 0.5
					var dy := float(y % cell) - cell * 0.5
					var rad := cell * (0.18 + (h - 0.86) * 1.5)
					if dx * dx + dy * dy < rad * rad:
						v *= 1.12 if dx + dy < 0.0 else 0.78
				cg = 0.97 - 0.03 * clampf(b + 0.5, 0.0, 1.0)
				cb = 0.9 - 0.06 * clampf(b, 0.0, 1.0)
			# umumiy kontrast: detallar uzoqdan ham ko'rinadi
			v = 0.8 + (v - 0.8) * 1.15
			out[i] = int(clampf(v * cr, 0.0, 1.0) * 255.0)
			out[i + 1] = int(clampf(v * cg, 0.0, 1.0) * 255.0)
			out[i + 2] = int(clampf(v * cb, 0.0, 1.0) * 255.0)
			i += 3
	var img := Image.create_from_data(sz, sz, false, Image.FORMAT_RGB8, out)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	img.save_png(path)
	return img


# Menyu ochilganda fonda teksturalarni tayyorlaydi (o'yin boshlanganda qotmaydi)
static func pregen() -> void:
	if _thread != null:
		if _thread.is_alive():
			return
		_thread.wait_to_finish()
		_thread = null
	var sz := _tex_size()
	var todo: Array = []
	for kd in KINDS:
		if not _tex.has(_tkey(kd, sz)):
			todo.append(kd)
	if todo.is_empty():
		return
	_thread = Thread.new()
	_thread.start(func() -> void:
		for kd in todo:
			var key := _tkey(kd, sz)
			var im := _make_image(kd, sz)
			_pre_mutex.lock()
			_pre[key] = im
			_pre_mutex.unlock()
	)


static func _join_pregen() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


static func _get_tex(kind: String) -> ImageTexture:
	var sz := _tex_size()
	var key := _tkey(kind, sz)
	if _tex.has(key):
		return _tex[key]
	_join_pregen()
	var img: Image = null
	_pre_mutex.lock()
	if _pre.has(key):
		img = _pre[key]
		_pre.erase(key)
	_pre_mutex.unlock()
	if img == null:
		img = _make_image(kind, sz)
	if quality >= 2:
		_src[key] = img.duplicate()
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t


static func _get_normal(kind: String) -> ImageTexture:
	var sz := _tex_size()
	var tk := _tkey(kind, sz)
	var key := "n_" + tk
	if _tex.has(key):
		return _tex[key]
	_get_tex(kind)
	var img: Image = (_src[tk] as Image).duplicate()
	img.convert(Image.FORMAT_L8)
	img.convert(Image.FORMAT_RGBA8)
	var st := {"brick": 5.0, "crate": 3.0, "concrete": 2.5, "metal": 2.0, "sand": 2.0}
	img.bump_map_to_normal_map(float(st.get(kind, 2.0)))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t


static func _mat(c: Color, kind := "concrete", scale := 0.5) -> StandardMaterial3D:
	var key := "%s|%s|%s|%d" % [str(c), kind, str(scale), quality]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = _get_tex(kind)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = 0.5 if kind == "metal" else 0.95
	m.metallic = 0.45 if kind == "metal" else 0.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if quality >= 1 else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if quality >= 2:
		m.normal_enabled = true
		m.normal_texture = _get_normal(kind)
		m.normal_scale = 1.0
	else:
		# oddiy telefon: arzon yoritish, relyef albedoga pishirilgan
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
		if quality == 0:
			m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			m.metallic = 0.0
	_mats[key] = m
	return m


static func _b(root: Node3D, pos: Vector3, size: Vector3, c: Color, rot := Vector3.ZERO, kind := "concrete", scale := 0.5) -> void:
	var h := size
	if absf(sin(rot.y)) > 0.7:
		h = Vector3(size.z, size.y, size.x)
	if pos.y + h.y * 0.5 > 0.4 and pos.y - h.y * 0.5 < 2.5 and h.x < 70.0 and h.z < 70.0:
		map_items.append([Rect2(pos.x - h.x * 0.5, pos.z - h.z * 0.5, h.x, h.z), c])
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
	pt.amount = 220 if quality >= 2 else (80 if quality == 1 else 24)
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


# xaritadagi to'siqlar: [Rect2(x, z), rang]
static var map_items: Array = []
static var map_id := 0
const MAP_NAMES := ["CHORRAHA", "PORT OMBORI", "QUM QISHLOQ", "BATTLE ROYALE"]


static func zone_name(p: Vector3) -> String:
	if map_id == 3:
		if absf(p.x) < 48.0 and absf(p.z) < 40.0:
			return "MARKAZIY SHAHAR"
		if p.x < -40.0 and p.z < -30.0:
			return "ZAVOD"
		if p.x < -40.0 and p.z > 40.0:
			return "KONTEYNER PORTI"
		if p.x > 40.0 and p.z > 40.0:
			return "HARBIY BAZA"
		if p.x > 40.0 and p.z < -30.0:
			return "QISHLOQ"
		return "OCHIQ MAYDON"
	if map_id == 2 and absf(p.z) <= 23.0 and absf(p.x) <= 24.0:
		return "QISHLOQ"
	if map_id == 1 and absf(p.z) <= 23.0 and absf(p.x) <= 24.0:
		return "KONTEYNERLAR"
	if p.z > 23.0 and absf(p.x) < 17.0:
		return "BIZNING BAZA" if Actor.my_team == 0 else "DUSHMAN BAZASI"
	if p.z < -23.0 and absf(p.x) < 17.0:
		return "BIZNING BAZA" if Actor.my_team == 1 else "DUSHMAN BAZASI"
	if absf(p.x) < 7.3 and absf(p.z) < 5.3:
		return "BINO TOMI" if p.y > 3.5 else "BINO ICHI"
	if p.x > 24.0:
		return "SHARQIY YO'LAK"
	if p.x < -24.0:
		return "G'ARBIY YO'LAK"
	return "O'RTA MAYDON"


static func _sign(root: Node3D, pos: Vector3, text: String, c: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.outline_size = 24
	l.pixel_size = 0.012
	l.modulate = c
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.position = pos
	root.add_child(l)


static func build(root: Node3D) -> Array:
	map_items.clear()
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
	if quality == 0:
		sky.radiance_size = Sky.RADIANCE_SIZE_32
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

	if map_id == 3:
		return _build_br(root)
	# yer va devorlar
	_b(root, Vector3(0, -0.5, 0), Vector3(80, 1, 80), sand, Vector3.ZERO, "sand", 0.18)
	_b(root, Vector3(38, 3, 0), Vector3(2, 6, 80), dconc)
	_b(root, Vector3(-38, 3, 0), Vector3(2, 6, 80), dconc)
	_b(root, Vector3(0, 3, 38), Vector3(80, 6, 2), dconc)
	_b(root, Vector3(0, 3, -38), Vector3(80, 6, 2), dconc)
	if map_id == 1:
		return _build_port(root)
	if map_id == 2:
		return _build_village(root)
	# devor yuqorisidagi chiziq
	_deco(root, Vector3(0, 6.1, 38), Vector3(80.4, 0.3, 2.4), concrete)
	_deco(root, Vector3(0, 6.1, -38), Vector3(80.4, 0.3, 2.4), concrete)
	_deco(root, Vector3(38, 6.1, 0), Vector3(2.4, 0.3, 80.4), concrete)
	_deco(root, Vector3(-38, 6.1, 0), Vector3(2.4, 0.3, 80.4), concrete)

	# yo'llar va jamoa maydonlari (faqat bezak)
	_deco(root, Vector3(0, 0.02, 0), Vector3(6, 0.02, 76), Color(0.55, 0.52, 0.47), "concrete", 0.3)
	_deco(root, Vector3(0, 0.02, 0), Vector3(76, 0.02, 5), Color(0.55, 0.52, 0.47), "concrete", 0.3)
	_deco(root, Vector3(0, 0.03, 30), Vector3(32, 0.02, 11), Actor.tcol(0).darkened(0.2), "concrete", 0.3)
	_deco(root, Vector3(0, 0.03, -30), Vector3(32, 0.02, 11), Actor.tcol(1).darkened(0.2), "concrete", 0.3)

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
	var ang2 := atan(4.07 / 13.2)
	_s(root, Vector3(13.84, 1.794, 3.5), Vector3(13.81, 0.4, 4.2), metal, "metal", Vector3(0, 0, -ang2))
	_s(root, Vector3(-13.84, 1.794, -3.5), Vector3(13.81, 0.4, 4.2), metal, "metal", Vector3(0, 0, ang2))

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

	for pz in [-7.5, 7.5]:
		_deco(root, Vector3(0, 0.08, pz), Vector3(2.2, 0.12, 2.2), Color(0.1, 0.9, 0.5), "metal")
	_s(root, Vector3(-17, 1.0, -10), Vector3(1.0, 2.0, 5.0), brick, "brick")
	_s(root, Vector3(19, 0.6, 24), Vector3(3.0, 1.2, 1.2), crate, "crate")
	_s(root, Vector3(-31, 0.75, 6), Vector3(2.5, 1.5, 2.5), crate, "crate")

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

	# yozuvlar va bayroq ranglari
	var red := Actor.tcol(0)
	var blue := Actor.tcol(1)
	_deco(root, Vector3(0, 2.3, 35.15), Vector3(23, 1.0, 0.08), red)
	_deco(root, Vector3(0, 2.3, -35.15), Vector3(23, 1.0, 0.08), blue)

	# bezaklar
	for sx in [-4.5, 4.5]:
		_window(root, Vector3(sx, 2.2, -5.32), 0.0)
		_window(root, Vector3(sx, 2.2, 5.32), 0.0)
	for sz2 in [-3.25, 3.25]:
		_window(root, Vector3(-7.32, 2.2, sz2), PI / 2.0)
		_window(root, Vector3(7.32, 2.2, sz2), PI / 2.0)
	_flag(root, Vector3(16, 0, 31), Actor.tcol(0))
	_flag(root, Vector3(-16, 0, -31), Actor.tcol(1))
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
	if quality <= 1:
		_merge_static(root)
	return wps


# Bir xil materialli qo'zg'almas bloklarni bitta meshga birlashtiradi (draw call kamayadi)
static func _merge_static(root: Node3D) -> void:
	var cached := {}
	for m in _mats.values():
		cached[m] = true
	var tools := {}
	var old: Array = []
	for child in root.get_children():
		var list: Array = []
		if child is MeshInstance3D:
			list.append([child, child.transform])
		elif child is StaticBody3D:
			for sub in child.get_children():
				if sub is MeshInstance3D:
					list.append([sub, child.transform * sub.transform])
		for item in list:
			var mi: MeshInstance3D = item[0]
			var mat: Material = mi.material_override
			if mat == null or not cached.has(mat):
				continue
			if not tools.has(mat):
				tools[mat] = SurfaceTool.new()
			tools[mat].append_from(mi.mesh, 0, item[1])
			old.append(mi)
	for mi in old:
		mi.get_parent().remove_child(mi)
		mi.free()
	for mat in tools:
		var out := MeshInstance3D.new()
		out.mesh = tools[mat].commit()
		out.material_override = mat
		if quality == 0:
			_flat_uv(out, mat)
		root.add_child(out)


# Past sifat: triplanar (pikselga 3 ta tekstura o'qish) o'rniga tayyor UV (1 ta)
static func _flat_uv(mi: MeshInstance3D, mat: StandardMaterial3D) -> void:
	var arr: Array = mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv := PackedVector2Array()
	uv.resize(v.size())
	var s := mat.uv1_scale.x
	for i in v.size():
		var a := n[i].abs()
		if a.y >= a.x and a.y >= a.z:
			uv[i] = Vector2(v[i].x, v[i].z) * s
		elif a.x >= a.z:
			uv[i] = Vector2(v[i].z, -v[i].y) * s
		else:
			uv[i] = Vector2(v[i].x, -v[i].y) * s
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TANGENT] = null
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = am
	var m2 := mat.duplicate() as StandardMaterial3D
	m2.uv1_triplanar = false
	m2.uv1_scale = Vector3.ONE
	mi.material_override = m2


# 2-xarita: konteynerlar porti (nuqtaviy simmetrik, ikki jamoaga teng)
static func _build_port(root: Node3D) -> Array:
	var red := Color(0.75, 0.27, 0.2)
	var blue := Color(0.22, 0.42, 0.68)
	var green := Color(0.25, 0.55, 0.38)
	var yellow := Color(0.88, 0.66, 0.18)
	var wood := Color(0.72, 0.52, 0.3)
	_b(root, Vector3(0, 1.3, 0), Vector3(2.6, 2.6, 9), yellow, Vector3.ZERO, "metal")
	_s(root, Vector3(-12, 1.3, 8), Vector3(7, 2.6, 2.6), red, "metal")
	_s(root, Vector3(-12, 3.9, 8), Vector3(4, 2.6, 2.6), blue, "metal")
	_s(root, Vector3(12, 1.3, 6), Vector3(2.6, 2.6, 7), blue, "metal")
	_s(root, Vector3(-24, 1.3, 16), Vector3(2.6, 2.6, 8), green, "metal")
	_s(root, Vector3(22, 1.3, 18), Vector3(8, 2.6, 2.6), yellow, "metal")
	_s(root, Vector3(-4, 1.3, 17), Vector3(6, 2.6, 2.6), blue, "metal")
	_s(root, Vector3(27, 1.3, 0), Vector3(2.6, 2.6, 7), red, "metal")
	for p in [Vector3(5, 0.6, 10), Vector3(-17, 0.6, 2), Vector3(17, 0.6, 12), Vector3(-6, 0.6, 4)]:
		_s(root, p, Vector3(1.2, 1.2, 1.2), wood, "crate")
	for t in [30.0, -30.0]:
		var team := 0 if t > 0.0 else 1
		_deco(root, Vector3(0, 0.03, t), Vector3(32, 0.02, 11), Actor.tcol(team).darkened(0.2), "concrete", 0.3)
		_flag(root, Vector3(16.0 * signf(t), 0, t + signf(t)), Actor.tcol(team))
	if quality >= 1:
		_clouds(root)
		_dust(root)
	var half: Array = [
		Vector3(0, 0.1, 8), Vector3(7, 0.1, 0), Vector3(18, 0.1, 0), Vector3(33, 0.1, 0),
		Vector3(8, 0.1, 18), Vector3(12, 0.1, 14), Vector3(-14, 0.1, 22), Vector3(18, 0.1, 9),
		Vector3(0, 0.1, 28), Vector3(30, 0.1, 16),
	]
	var wps: Array = []
	for p in half:
		wps.append(p)
		wps.append(Vector3(-p.x, p.y, -p.z))
	if quality <= 1:
		_merge_static(root)
	return wps


# 3-xarita: qum qishloq (ichiga kiriladigan uylar, maydon, past devorlar)
static func _build_village(root: Node3D) -> Array:
	var wall := Color(0.86, 0.68, 0.48)
	var brick := Color(0.8, 0.45, 0.33)
	var stone := Color(0.7, 0.68, 0.64)
	var wood := Color(0.72, 0.52, 0.3)
	for h in [[Vector3(-16, 0, 10), wall], [Vector3(15, 0, 12), brick]]:
		var p: Vector3 = h[0]
		var c: Color = h[1]
		var kind := "brick" if c == brick else "concrete"
		# yon devorlar
		for x in [-4.75, 4.75]:
			_s(root, p + Vector3(x, 1.6, 0), Vector3(0.5, 3.2, 8), c, kind)
		# old va orqa devor: o'rtasida 3 m eshik
		for x in [-3.0, 3.0]:
			for z in [-3.75, 3.75]:
				_s(root, p + Vector3(x, 1.6, z), Vector3(3, 3.2, 0.5), c, kind)
		_s(root, p + Vector3(3, 0.6, 0), Vector3(1.2, 1.2, 1.2), wood, "crate")
	for x in [-4.0, 4.0]:
		_s(root, Vector3(x, 1.5, 4), Vector3(1.4, 3, 1.4), stone)
	_s(root, Vector3(0, 0.6, 8), Vector3(8, 1.2, 0.6), stone)
	_s(root, Vector3(27, 0.6, 4), Vector3(6, 1.2, 0.6), stone)
	_s(root, Vector3(24, 1.6, 15), Vector3(0.6, 3.2, 7), wall)
	_s(root, Vector3(-4, 0.6, 18), Vector3(1.2, 1.2, 1.2), wood, "crate")
	for t in [30.0, -30.0]:
		var team := 0 if t > 0.0 else 1
		_deco(root, Vector3(0, 0.03, t), Vector3(32, 0.02, 11), Actor.tcol(team).darkened(0.2), "concrete", 0.3)
		_flag(root, Vector3(16.0 * signf(t), 0, t + signf(t)), Actor.tcol(team))
	for p in [Vector3(33, 0, 20), Vector3(33, 0, -8), Vector3(29, 0, -24)]:
		_pine(root, p, 6.5)
		_pine(root, -p, 6.5)
	if quality >= 1:
		_clouds(root)
		_dust(root)
	var half: Array = [
		Vector3(-16, 0.1, 10), Vector3(-16, 0.1, 17), Vector3(-16, 0.1, 3), Vector3(15, 0.1, 12),
		Vector3(15, 0.1, 19), Vector3(15, 0.1, 5), Vector3(0, 0.1, 0), Vector3(0, 0.1, 13),
		Vector3(7, 0.1, 0), Vector3(30, 0.1, 0), Vector3(0, 0.1, 28), Vector3(-29, 0.1, 14),
	]
	var wps: Array = []
	for p in half:
		wps.append(p)
		wps.append(Vector3(-p.x, p.y, -p.z))
	if quality <= 1:
		_merge_static(root)
	return wps

# ---------------------------------------------------------------- 4-xarita: BATTLE ROYALE (200 x 200 m, 50 o'yinchi)
static var br_blocks: Array = []   # qattiq to'siqlar (yashiklar, daraxtlar...), Rect2 (x, z)
static var br_houses: Array = []   # uylar (ichiga kirsa bo'ladi), Rect2 (x, z)
static var br_spawns: Array = []   # 50 ta tushish nuqtasi
static var br_kits: Array = []     # tibbiy qutilar joyi
const BR_HALF := 100.0


static func br_blocked(p: Vector2, margin := 1.5, with_houses := false) -> bool:
	if absf(p.x) > BR_HALF - 3.0 or absf(p.y) > BR_HALF - 3.0:
		return true
	for r in br_blocks:
		if (r as Rect2).grow(margin).has_point(p):
			return true
	if with_houses:
		for r in br_houses:
			if (r as Rect2).grow(margin).has_point(p):
				return true
	return false


static func _blk(pos: Vector3, w: float, d: float) -> void:
	br_blocks.append(Rect2(pos.x - w * 0.5, pos.z - d * 0.5, w, d))


# Uy: devor balandligi 3.2 m, qarama-qarshi ikki tomonida 3 m li eshik (door 0: +-z, 1: +-x)
static func _house(root: Node3D, p: Vector3, w: float, d: float, c: Color, kind: String, door: int) -> void:
	var h := 3.2
	var t := 0.5
	var gap := 3.0
	br_houses.append(Rect2(p.x - w * 0.5, p.z - d * 0.5, w, d))
	for sz in [-1.0, 1.0]:
		var zp: float = p.z + sz * (d * 0.5 - t * 0.5)
		if door == 0:
			var seg := (w - gap) * 0.5
			for sx in [-1.0, 1.0]:
				_b(root, Vector3(p.x + sx * (gap * 0.5 + seg * 0.5), h * 0.5, zp), Vector3(seg, h, t), c, Vector3.ZERO, kind)
		else:
			_b(root, Vector3(p.x, h * 0.5, zp), Vector3(w, h, t), c, Vector3.ZERO, kind)
	var inner := d - 2.0 * t
	for sx in [-1.0, 1.0]:
		var xp: float = p.x + sx * (w * 0.5 - t * 0.5)
		if door == 1:
			var seg2 := (inner - gap) * 0.5
			for sz in [-1.0, 1.0]:
				_b(root, Vector3(xp, h * 0.5, p.z + sz * (gap * 0.5 + seg2 * 0.5)), Vector3(t, h, seg2), c, Vector3.ZERO, kind)
		else:
			_b(root, Vector3(xp, h * 0.5, p.z), Vector3(t, h, inner), c, Vector3.ZERO, kind)
	# ichkarida yashik (panoh)
	_b(root, Vector3(p.x + w * 0.5 - 1.6, 0.6, p.z - d * 0.5 + 1.6), Vector3(1.2, 1.2, 1.2), Color(0.72, 0.52, 0.3), Vector3.ZERO, "crate")


static func _build_br(root: Node3D) -> Array:
	br_blocks.clear()
	br_houses.clear()
	br_spawns.clear()
	br_kits.clear()
	var grass := Color(0.58, 0.62, 0.42)
	var dconc := Color(0.5, 0.52, 0.55)
	var wall := Color(0.86, 0.68, 0.48)
	var brick := Color(0.8, 0.45, 0.33)
	var stone := Color(0.7, 0.68, 0.64)
	var concrete := Color(0.66, 0.68, 0.7)
	var wood := Color(0.72, 0.52, 0.3)
	_b(root, Vector3(0, -0.5, 0), Vector3(206, 1, 206), grass, Vector3.ZERO, "sand", 0.12)
	_b(root, Vector3(101, 3, 0), Vector3(2, 6, 206), dconc)
	_b(root, Vector3(-101, 3, 0), Vector3(2, 6, 206), dconc)
	_b(root, Vector3(0, 3, 101), Vector3(206, 6, 2), dconc)
	_b(root, Vector3(0, 3, -101), Vector3(206, 6, 2), dconc)

	# markaziy shahar
	_b(root, Vector3(0, 1.5, 0), Vector3(4, 3, 4), stone)
	_blk(Vector3(0, 0, 0), 4, 4)
	# [x, z, eni, bo'yi, rang, tekstura, eshik]
	var houses: Array = [
		[-20, -16, 10, 8, wall, "concrete", 0], [20, -16, 10, 8, brick, "brick", 0],
		[-22, 16, 8, 10, brick, "brick", 1], [22, 16, 9, 9, wall, "concrete", 0],
		[0, -27, 12, 8, concrete, "concrete", 0], [0, 27, 12, 8, brick, "brick", 0],
		[-36, 0, 8, 12, wall, "concrete", 1], [36, 0, 8, 12, brick, "brick", 1],
		# shimoli-sharqiy qishloq
		[50, -70, 9, 8, wall, "concrete", 0], [64, -72, 8, 8, brick, "brick", 0],
		[76, -58, 8, 9, wall, "concrete", 1], [56, -54, 9, 8, brick, "brick", 0],
		[70, -42, 8, 8, wall, "concrete", 0],
		# janubi-sharqiy harbiy baza
		[62, 62, 12, 10, concrete, "concrete", 1],
		# chekka uylari
		[-84, 0, 8, 10, brick, "brick", 1], [84, 6, 8, 10, wall, "concrete", 1],
		[8, -84, 10, 8, wall, "concrete", 0], [-8, 84, 10, 8, brick, "brick", 0],
		# zavod omborlari
		[-60, -82, 18, 10, Color(0.5, 0.56, 0.62), "metal", 0], [-84, -50, 10, 16, Color(0.5, 0.56, 0.62), "metal", 1],
	]
	var hi := 0
	for hd in houses:
		_house(root, Vector3(float(hd[0]), 0, float(hd[1])), float(hd[2]), float(hd[3]), hd[4], str(hd[5]), int(hd[6]))
		if hi % 2 == 0:
			br_kits.append(Vector3(float(hd[0]), 0, float(hd[1])))
		hi += 1

	# konteyner hovlilari (shimoli-g'arb va janubi-g'arb)
	var ccols := [Color(0.75, 0.27, 0.2), Color(0.22, 0.42, 0.68), Color(0.25, 0.55, 0.38), Color(0.88, 0.66, 0.18)]
	var ci := 0
	for yard in [Vector3(-62, 0, -40), Vector3(-62, 0, 62)]:
		for row in 3:
			for col in 3:
				if row == 1 and col == 1:
					continue
				var cp: Vector3 = yard + Vector3((col - 1) * 11.0, 1.3, (row - 1) * 9.0)
				_container(root, cp, ccols[ci % 4], 0.0)
				_blk(cp, 6.0, 2.4)
				if (row * 3 + col) % 3 == 0:
					_container(root, cp + Vector3(0, 2.6, 0), ccols[(ci + 1) % 4], 0.0)
				ci += 1
		br_kits.append(yard)

	# harbiy baza: past devorlar va qop-qumlar
	var bp := Vector3(62, 0, 62)
	for sgn in [-1.0, 1.0]:
		for off in [-8.0, 8.0]:
			_b(root, Vector3(bp.x + off, 0.6, bp.z + sgn * 14.0), Vector3(10, 1.2, 0.8), stone)
			_blk(Vector3(bp.x + off, 0, bp.z + sgn * 14.0), 10, 0.8)
			_b(root, Vector3(bp.x + sgn * 14.0, 0.6, bp.z + off), Vector3(0.8, 1.2, 10), stone)
			_blk(Vector3(bp.x + sgn * 14.0, 0, bp.z + off), 0.8, 10)
	for sp in [Vector3(54, 0, 52), Vector3(70, 0, 52), Vector3(54, 0, 72), Vector3(70, 0, 72)]:
		_sandbags(root, sp, 5, 0.0)
		_blk(sp, 4.0, 0.6)
	br_kits.append(bp + Vector3(0, 0, 8))

	# qolgan joylar: daraxtlar, yashiklar, toshlar, qop-qumlar (har safar bir xil)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var trees: Array = []
	var want := 44 if quality == 0 else 70
	var tries := 0
	while trees.size() < want and tries < 800:
		tries += 1
		var tp := Vector2(rng.randf_range(-94.0, 94.0), rng.randf_range(-94.0, 94.0))
		if tp.length() < 16.0 or br_blocked(tp, 5.0, true):
			continue
		trees.append([tp, rng.randf_range(5.5, 8.0)])
		_blk(Vector3(tp.x, 0, tp.y), 1.2, 1.2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.0
	cone.height = 1.0
	cone.radial_segments = 8
	cone.rings = 1
	mm.mesh = cone
	mm.instance_count = trees.size() * 3
	var mi_idx := 0
	for tree in trees:
		var tpos: Vector2 = tree[0]
		var th: float = tree[1]
		_cyl(root, Vector3(tpos.x, 0, tpos.y), 0.28, th * 0.4, Color(0.45, 0.32, 0.2), "crate")
		for i in 3:
			var rad := 2.0 - float(i) * 0.55
			var ch := th * 0.4
			var cy := th * 0.3 + float(i) * th * 0.2 + ch * 0.5
			mm.set_instance_transform(mi_idx, Transform3D(Basis.from_scale(Vector3(rad, ch, rad)), Vector3(tpos.x, cy, tpos.y)))
			mi_idx += 1
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.14, 0.34, 0.2)
	tmat.roughness = 1.0
	mmi.material_override = tmat
	root.add_child(mmi)

	tries = 0
	var made := 0
	while made < 60 and tries < 1500:
		tries += 1
		var p := Vector2(rng.randf_range(-94.0, 94.0), rng.randf_range(-94.0, 94.0))
		if br_blocked(p, 3.0, true):
			continue
		var kind_r := made % 3
		var p3 := Vector3(p.x, 0, p.y)
		if kind_r == 0:
			_b(root, Vector3(p.x, 0.6, p.y), Vector3(1.2, 1.2, 1.2), wood, Vector3(0, rng.randf() * PI, 0), "crate")
			_blk(p3, 1.8, 1.8)
		elif kind_r == 1:
			var sz := Vector3(rng.randf_range(1.8, 3.2), rng.randf_range(1.0, 1.8), rng.randf_range(1.8, 3.0))
			_b(root, Vector3(p.x, sz.y * 0.5 - 0.1, p.y), sz, Color(0.55, 0.54, 0.5), Vector3(0, rng.randf() * PI, 0), "concrete", 0.4)
			_blk(p3, 3.4, 3.4)
		else:
			var yaw := rng.randf() * PI
			_sandbags(root, p3, 4, yaw)
			_blk(p3, 3.6, 3.6)
		made += 1

	# tibbiy qutilar: ochiq joylarga ham
	tries = 0
	var extra := 0
	while extra < 22 and tries < 800:
		tries += 1
		var kp := Vector2(rng.randf_range(-92.0, 92.0), rng.randf_range(-92.0, 92.0))
		if br_blocked(kp, 2.5, true):
			continue
		br_kits.append(Vector3(kp.x, 0, kp.y))
		extra += 1

	# tushish nuqtalari: xarita 8x8 katakka bo'linadi, 50 ta katakka bittadan
	var cells: Array = []
	for gx in 8:
		for gz in 8:
			cells.append(Vector2i(gx, gz))
	cells.shuffle()
	for cell in cells:
		if br_spawns.size() >= 50:
			break
		var base := Vector2(-92.0 + float(cell.x) * 26.3, -92.0 + float(cell.y) * 26.3)
		for k in 12:
			var sp2 := base + Vector2(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
			if not br_blocked(sp2, 2.0, true):
				br_spawns.append(Vector3(sp2.x, 0.3, sp2.y))
				break
	tries = 0
	while br_spawns.size() < 50 and tries < 1000:
		tries += 1
		var sp3 := Vector2(randf_range(-92.0, 92.0), randf_range(-92.0, 92.0))
		if not br_blocked(sp3, 2.0, true):
			br_spawns.append(Vector3(sp3.x, 0.3, sp3.y))

	if quality >= 1:
		_clouds(root)
	if quality <= 1:
		_merge_static(root)
	return [Vector3(0, 0.1, 0)]
