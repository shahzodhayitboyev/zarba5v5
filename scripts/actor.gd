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
	{"name": "PICHOQ", "dmg": 55, "rate": 0.45, "mag": 9999, "reload": 0.0, "spread": 0.0, "auto": false, "range": 2.4},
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
var ammo: Array = [12, 30, 5, 9999]
var reload_t := 0.0
var fire_cd := 0.0
var yaw := 0.0
var pitch := 0.0
var model: Node3D
var cam: Camera3D
var col: CollisionShape3D
var view_gun: Node3D
var view_holder: Node3D
var view_lhand: Node3D
var view_lrest := Vector3.ZERO
var knife_idle := 0.0
var lhand_hide := 0.0
var draw_t := 0.0
var idle_phase := 0.0
var view_flash: Node3D
var third_flash: Node3D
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
var step_t := 0.0
var tag: Label3D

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
static var _camo: ImageTexture
static var _ripstop: ImageTexture


static func _camo_tex() -> ImageTexture:
	if _camo != null:
		return _camo
	var n := FastNoiseLite.new()
	n.seed = 11
	n.frequency = 0.05
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var c1 := Color(0.3, 0.36, 0.22)
	var c2 := Color(0.19, 0.25, 0.15)
	var c3 := Color(0.44, 0.4, 0.26)
	var c4 := Color(0.1, 0.12, 0.09)
	for y in 128:
		for x in 128:
			var v := n.get_noise_2d(x, y)
			var v2 := n.get_noise_2d(x + 200, y + 200)
			var c := c1
			if v > 0.22:
				c = c2
			elif v < -0.22:
				c = c3
			if v2 > 0.42:
				c = c4
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	_camo = ImageTexture.create_from_image(img)
	return _camo


static func _ripstop_tex() -> ImageTexture:
	if _ripstop != null:
		return _ripstop
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var v := 0.9 + (0.1 if (x + y) % 2 == 0 else 0.0)
			if x % 8 == 0 or y % 8 == 0:
				v *= 0.82
			img.set_pixel(x, y, Color(0.22 * v, 0.25 * v, 0.31 * v))
	img.generate_mipmaps()
	_ripstop = ImageTexture.create_from_image(img)
	return _ripstop


static func _mat(c: Color, unshaded := false, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func _tmat(tex: Texture2D, tint := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 2.2
	m.roughness = 0.9
	return m


static func _pm(c) -> Material:
	if c is Material:
		return c
	return _mat(c)


static func _box(parent: Node, size: Vector3, pos: Vector3, c) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _pm(c)
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _ball(parent: Node, r: float, pos: Vector3, c, sy := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 14
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = _pm(c)
	mi.position = pos
	mi.scale = Vector3(1, sy, 1)
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node, r: float, h: float, pos: Vector3, c, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 10
	mi.mesh = cm
	mi.material_override = _pm(c)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _limb(parent: Node, a: Vector3, b: Vector3, r: float, c) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = a.distance_to(b) + 2.0 * r
	cm.radial_segments = 10
	cm.rings = 3
	mi.mesh = cm
	mi.material_override = _pm(c)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	mi.transform = Transform3D(Basis(x, y, z), (a + b) * 0.5)
	parent.add_child(mi)
	return mi


const KNIFE_POS := Vector3(0.0, 0.0, -0.1)
const KNIFE_ROT := Vector3(1.0, 0.3, -0.25)
const WPN_SRC := ["Glock_17", "AK-47", "Derya_MK12", "Kabar_1250"]
const WPN_LEN := [0.30, 0.95, 1.15, 0.42]
const WPN_REAR := [0.38, 0.28, 0.25, 0.3]
const WPN_FY := [0.03, 0.035, 0.04, 0.0]
static var _wscene: PackedScene
static var _wcache := {}


static func _mesh_aabb(n: Node, xf: Transform3D) -> Variant:
	var acc = null
	for c in n.get_children():
		if c is Node3D:
			var t: Transform3D = xf * c.transform
			if c is MeshInstance3D and c.mesh != null:
				var a: AABB = t * c.mesh.get_aabb()
				acc = a if acc == null else acc.merge(a)
			var sub = _mesh_aabb(c, t)
			if sub != null:
				acc = sub if acc == null else acc.merge(sub)
	return acc


# GLB paketidan qurol modeli. Qaytadi: {node, tip, fy} yoki null
static func _weapon_model(w: int) -> Variant:
	if _wcache.has(w):
		var c: Dictionary = _wcache[w]
		return {"node": (c.tpl as Node3D).duplicate(), "tip": c.tip, "fy": c.fy}
	if _wscene == null:
		_wscene = load("res://models/weapons.glb") as PackedScene
	if _wscene == null:
		_wcache[w] = null
		return null
	var inst: Node = _wscene.instantiate()
	var src: Node3D = inst.find_child(WPN_SRC[w], true, false)
	if src == null:
		inst.free()
		return null
	var wn: Node3D = src.duplicate()
	inst.free()
	wn.transform = Transform3D.IDENTITY
	var bb = _mesh_aabb(wn, Transform3D.IDENTITY)
	if bb == null:
		return null
	var box: AABB = bb
	# FBX (Z-up) -> Y-up: (x,y,z) -> (x,z,-y); keyin nayma-nay -Z ga buramiz
	var fix := Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -PI * 0.5)
	var k: float = float(WPN_LEN[w]) / box.size.x
	var ctr := box.get_center()
	var tpl := Node3D.new()
	var pivot := Node3D.new()
	tpl.add_child(pivot)
	pivot.add_child(wn)
	wn.position = -ctr
	pivot.basis = fix.scaled(Vector3.ONE * k)
	var ln: float = WPN_LEN[w]
	var sh: float = -(0.5 - float(WPN_REAR[w])) * ln
	pivot.position = Vector3(0, 0, sh)
	var tipz := -ln * 0.5 + sh
	var fyv: float = WPN_FY[w]
	if w == 3:
		tpl.position = KNIFE_POS
		tpl.rotation = KNIFE_ROT
	_wcache[w] = {"tpl": tpl, "tip": tipz - 0.03, "fy": fyv}
	return {"node": tpl.duplicate(), "tip": tipz - 0.03, "fy": fyv}


static func make_gun(w: int) -> Node3D:
	var g := Node3D.new()
	var dark := _mat(Color(0.1, 0.1, 0.12), false, 0.5, 0.4)
	var metal := _mat(Color(0.38, 0.4, 0.44), false, 0.35, 0.8)
	var wood := _mat(Color(0.4, 0.24, 0.12), false, 0.7)
	var tip := 0.0
	var fy := 0.0
	var wm = _weapon_model(w)
	if wm != null:
		g.add_child(wm.node)
		tip = wm.tip
		fy = wm.fy
	elif w == 0:
		_box(g, Vector3(0.05, 0.065, 0.24), Vector3(0, 0.03, -0.1), metal)
		_box(g, Vector3(0.048, 0.03, 0.24), Vector3(0, 0.07, -0.1), dark)
		_box(g, Vector3(0.045, 0.14, 0.06), Vector3(0, -0.07, 0.0), dark).rotation.x = 0.15
		_box(g, Vector3(0.012, 0.035, 0.02), Vector3(0, 0.1, 0.0), dark)
		_cyl(g, 0.012, 0.06, Vector3(0, 0.035, -0.23), dark, Vector3(PI / 2.0, 0, 0))
		tip = -0.27
	elif w == 1:
		_box(g, Vector3(0.07, 0.1, 0.5), Vector3(0, 0, -0.25), dark)
		_box(g, Vector3(0.05, 0.04, 0.34), Vector3(0, 0.07, -0.28), metal)
		_cyl(g, 0.014, 0.34, Vector3(0, 0.01, -0.66), metal, Vector3(PI / 2.0, 0, 0))
		_cyl(g, 0.022, 0.08, Vector3(0, 0.01, -0.84), dark, Vector3(PI / 2.0, 0, 0))
		_box(g, Vector3(0.05, 0.17, 0.085), Vector3(0, -0.13, -0.3), metal).rotation.x = -0.15
		_box(g, Vector3(0.05, 0.12, 0.06), Vector3(0, -0.09, -0.05), dark)
		_box(g, Vector3(0.06, 0.11, 0.22), Vector3(0, -0.01, 0.12), wood)
		_box(g, Vector3(0.012, 0.04, 0.02), Vector3(0, 0.115, -0.05), dark)
		_box(g, Vector3(0.012, 0.035, 0.02), Vector3(0, 0.115, -0.5), dark)
		tip = -0.9
	elif w == 2:
		_box(g, Vector3(0.06, 0.09, 0.7), Vector3(0, 0, -0.35), dark)
		_cyl(g, 0.014, 0.55, Vector3(0, 0.01, -0.95), metal, Vector3(PI / 2.0, 0, 0))
		_cyl(g, 0.024, 0.1, Vector3(0, 0.01, -1.22), dark, Vector3(PI / 2.0, 0, 0))
		var scope := _cyl(g, 0.035, 0.34, Vector3(0, 0.1, -0.35), dark, Vector3(PI / 2.0, 0, 0))
		_cyl(g, 0.045, 0.06, Vector3(0, 0.1, -0.54), dark, Vector3(PI / 2.0, 0, 0))
		_cyl(g, 0.045, 0.06, Vector3(0, 0.1, -0.16), dark, Vector3(PI / 2.0, 0, 0))
		_box(g, Vector3(0.025, 0.05, 0.03), Vector3(0, 0.06, -0.25), metal)
		_box(g, Vector3(0.025, 0.05, 0.03), Vector3(0, 0.06, -0.45), metal)
		_box(g, Vector3(0.06, 0.12, 0.3), Vector3(0, -0.01, 0.2), wood)
		_box(g, Vector3(0.04, 0.14, 0.07), Vector3(0, -0.11, -0.2), metal)
		scope.name = "scope"
		tip = -1.3
	var fl := Node3D.new()
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	sm.radial_segments = 8
	sm.rings = 4
	core.mesh = sm
	core.material_override = _mat(Color(1.0, 0.9, 0.5), true)
	fl.add_child(core)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.05
	cm.height = 0.3
	cm.radial_segments = 6
	cone.mesh = cm
	cone.rotation.x = -PI / 2.0
	cone.position = Vector3(0, 0, -0.16)
	cone.material_override = _mat(Color(1.0, 0.6, 0.2), true)
	fl.add_child(cone)
	fl.position = Vector3(0, fy, tip)
	fl.visible = false
	if w == 3:
		fl.free()
		fl = Node3D.new()
		fl.visible = false
	g.add_child(fl)
	g.set_meta("flash", fl)
	return g


static func build_model(cid: int, tm: int) -> Node3D:
	var root := Node3D.new()
	var sc: float = CHARS[cid].scale
	var tc: Color = TEAM_COL[tm]
	var skin := Color(0.87, 0.69, 0.56) if cid == 0 else Color(0.76, 0.58, 0.44)
	var wide := 1.15 if cid == 0 else 0.9
	var cloth: Material = _tmat(_camo_tex()) if cid == 0 else _tmat(_ripstop_tex())
	var dark := _mat(Color(0.09, 0.09, 0.11), false, 0.7)
	var vest := _mat(Color(0.17, 0.19, 0.15) if cid == 0 else Color(0.11, 0.12, 0.15), false, 0.6)
	var teamm := _mat(tc, false, 0.5)
	var skinm := _mat(skin, false, 0.8)
	var glove := _mat(Color(0.07, 0.07, 0.08), false, 0.9)
	var lens := _mat(Color(0.35, 0.85, 0.95), true)
	var legs: Array = []
	for sx in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.position = Vector3(sx * 0.14 * wide, 0.93, 0)
		root.add_child(piv)
		_limb(piv, Vector3(0, -0.06, 0), Vector3(0, -0.76, 0), 0.088 * wide, cloth)
		_box(piv, Vector3(0.13 * wide, 0.12, 0.07), Vector3(0, -0.44, -0.08), vest)
		_box(piv, Vector3(0.15 * wide, 0.14, 0.31), Vector3(0, -0.84, -0.05), dark)
		legs.append(piv)
	_box(root, Vector3(0.46 * wide, 0.12, 0.27), Vector3(0, 0.97, 0), dark)
	_box(root, Vector3(0.1, 0.13, 0.08), Vector3(0.27 * wide, 0.92, 0.02), vest)
	_box(root, Vector3(0.1, 0.13, 0.08), Vector3(-0.27 * wide, 0.92, 0.02), vest)
	var torso := _limb(root, Vector3(0, 1.12, 0), Vector3(0, 1.38, 0), 0.17, cloth)
	torso.scale = Vector3(1.35 * wide, 1.0, 0.95)
	_box(root, Vector3(0.5 * wide, 0.42, 0.32), Vector3(0, 1.28, 0), vest)
	_box(root, Vector3(0.3 * wide, 0.22, 0.03), Vector3(0, 1.31, -0.17), dark)
	_box(root, Vector3(0.13, 0.07, 0.02), Vector3(-0.15 * wide, 1.42, -0.17), teamm)
	for px in [-0.15, 0.0, 0.15]:
		_box(root, Vector3(0.1, 0.13, 0.06), Vector3(px * wide, 1.12, -0.19), dark)
	_box(root, Vector3(0.14, 0.1, 0.12), Vector3(0, 1.5, 0), skinm)
	if cid == 0:
		for sx2 in [-1.0, 1.0]:
			_ball(root, 0.13, Vector3(sx2 * 0.3 * wide, 1.47, 0), vest, 0.7)
			_ball(root, 0.1, Vector3(sx2 * 0.3 * wide, 1.5, 0), teamm, 0.4)
		_box(root, Vector3(0.42 * wide, 0.4, 0.08), Vector3(0, 1.3, 0.2), dark)
	else:
		_box(root, Vector3(0.34, 0.46, 0.2), Vector3(0, 1.3, 0.26), vest)
		_cyl(root, 0.07, 0.38, Vector3(0, 1.06, 0.28), teamm, Vector3(0, 0, PI / 2.0))
		_box(root, Vector3(0.24, 0.09, 0.22), Vector3(0, 1.5, 0.0), teamm)
	var head := Node3D.new()
	head.position = Vector3(0, 1.66, 0)
	root.add_child(head)
	_ball(head, 0.13, Vector3.ZERO, skinm, 1.1)
	if cid == 0:
		var helm := _ball(head, 0.18, Vector3(0, 0.04, 0.0), _tmat(_camo_tex()), 0.85)
		helm.name = "helm"
		_box(head, Vector3(0.36, 0.03, 0.38), Vector3(0, 0.0, 0.0), dark)
		_box(head, Vector3(0.25, 0.07, 0.06), Vector3(0, 0.0, -0.13), dark)
		_box(head, Vector3(0.2, 0.035, 0.01), Vector3(0, 0.0, -0.165), lens)
		_box(head, Vector3(0.2, 0.1, 0.09), Vector3(0, -0.08, -0.1), dark)
		_box(head, Vector3(0.06, 0.06, 0.08), Vector3(0, 0.13, -0.1), dark)
		_box(head, Vector3(0.04, 0.12, 0.04), Vector3(0.16, -0.04, 0.0), dark)
	else:
		_ball(head, 0.14, Vector3(0, -0.01, 0.0), dark, 1.1)
		_box(head, Vector3(0.18, 0.04, 0.02), Vector3(0, 0.02, -0.125), skinm)
		_box(head, Vector3(0.27, 0.07, 0.07), Vector3(0, 0.07, -0.11), dark)
		_box(head, Vector3(0.22, 0.04, 0.01), Vector3(0, 0.07, -0.148), lens)
		_ball(head, 0.15, Vector3(0, 0.09, 0.01), teamm, 0.5)
		_box(head, Vector3(0.04, 0.08, 0.08), Vector3(0.14, 0.0, 0.02), dark)
		_box(head, Vector3(0.04, 0.08, 0.08), Vector3(-0.14, 0.0, 0.02), dark)
	var gp := Node3D.new()
	gp.position = Vector3(0, 1.42, 0)
	root.add_child(gp)
	var holder := Node3D.new()
	holder.position = Vector3(0.14, -0.2, -0.4)
	gp.add_child(holder)
	var sh_r := Vector3(0.25 * wide, 0.0, 0.0)
	var el_r := Vector3(0.28 * wide, -0.28, -0.12)
	var ha_r := Vector3(0.14, -0.2, -0.4)
	_limb(gp, sh_r, el_r, 0.062 * wide, cloth)
	_limb(gp, el_r, ha_r, 0.052 * wide, cloth)
	_ball(gp, 0.055, ha_r, glove)
	var sh_l := Vector3(-0.25 * wide, 0.0, 0.0)
	var el_l := Vector3(-0.22 * wide, -0.3, -0.24)
	var ha_l := Vector3(0.09, -0.19, -0.66)
	_limb(gp, sh_l, el_l, 0.062 * wide, cloth)
	_limb(gp, el_l, ha_l, 0.052 * wide, cloth)
	_ball(gp, 0.055, ha_l, glove)
	root.scale = Vector3.ONE * sc
	root.set_meta("legs", legs)
	root.set_meta("head", head)
	root.set_meta("gp", gp)
	root.set_meta("holder", holder)
	return root


func _make_hands(w: int) -> Node3D:
	var h := Node3D.new()
	var cloth: Material = _tmat(_camo_tex()) if char_id == 0 else _tmat(_ripstop_tex())
	var glove := _mat(Color(0.07, 0.07, 0.08), false, 0.9)
	var rh := Vector3(0, -0.09, 0.065)
	var lh := Vector3(0, -0.03, -0.40)
	if w == 0:
		rh = Vector3(0.012, -0.06, 0.055)
		lh = Vector3(-0.012, -0.075, 0.035)
	elif w == 2:
		rh = Vector3(0, -0.09, -0.02)
		lh = Vector3(0, -0.04, -0.43)
	elif w == 3:
		rh = Transform3D(Basis.from_euler(KNIFE_ROT), KNIFE_POS) * Vector3(0, -0.01, 0.06)
		lh = Vector3(-0.3, 0.03, -0.14)
	_ball(h, 0.05, rh, glove)
	_limb(h, rh + Vector3(0.1, -0.1, 0.5), rh + Vector3(0, -0.01, 0.02), 0.045, cloth)
	if w == 3:
		var lg := Node3D.new()
		lg.position = lh
		_ball(lg, 0.05, Vector3.ZERO, glove)
		_limb(lg, Vector3(-0.08, -0.07, 0.25), Vector3(0, -0.01, 0.02), 0.045, cloth)
		h.add_child(lg)
		h.set_meta("lhand", lg)
		h.set_meta("lrest", lh)
		return h
	_ball(h, 0.05, lh, glove)
	_limb(h, lh + Vector3(-0.15, -0.14, 0.5), lh + Vector3(0, -0.01, 0.02), 0.045, cloth)
	return h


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
	ammo = [int(W[0].mag), int(W[1].mag), int(W[2].mag), int(W[3].mag)]
	wpn = 1
	if ai_on:
		var r := randf()
		wpn = 0 if r < 0.2 else (1 if r < 0.82 else 2)
	_set_model_weapon()
	if not is_local:
		tag = Label3D.new()
		tag.text = display_name
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.pixel_size = 0.005
		tag.font_size = 56
		tag.outline_size = 14
		tag.no_depth_test = true
		tag.shaded = false
		tag.modulate = TEAM_COL[team].lightened(0.35)
		tag.position = Vector3(0, 2.3, 0)
		tag.visible = false
		add_child(tag)
	if is_local:
		display_name = "SIZ"
		model.visible = false
		cam = Camera3D.new()
		cam.position = Vector3(0, 1.62, 0)
		cam.fov = 75.0
		cam.near = 0.05
		cam.far = 450.0
		add_child(cam)
		cam.current = true
		view_gun = Node3D.new()
		view_gun.position = Vector3(0.19, -0.19, -0.3)
		view_gun.scale = Vector3.ONE * 0.68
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
	var hands := _make_hands(wpn)
	view_holder.add_child(hands)
	view_lhand = hands.get_meta("lhand") if hands.has_meta("lhand") else null
	view_lrest = hands.get_meta("lrest") if hands.has_meta("lrest") else Vector3.ZERO
	knife_idle = -2.0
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
		draw_t = 1.0


func next_weapon() -> void:
	set_weapon((wpn + 1) % 4)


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
	knife_idle = -3.0
	lhand_hide = 1.2
	if wpn != 3:
		pitch = clampf(pitch + (0.03 if wpn == 2 else 0.01), -1.4, 1.4)
	if wpn != 3 and int(ammo[wpn]) == 0:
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
	if moving and (not is_local or is_on_floor()):
		step_t -= delta
		if step_t <= 0.0:
			step_t = 0.4 if not is_local else 0.45
			if game.local != null and (is_local or global_position.distance_to(game.local.global_position) < 28.0):
				game.play_sound("step", global_position, -14.0)
	if tag != null:
		tag.visible = alive and game.local != null and team == game.local.team
	if flash_t > 0.0:
		flash_t -= delta
	if third_flash:
		third_flash.visible = flash_t > 0.0 and not is_local
	if is_local and view_gun:
		if view_flash:
			view_flash.visible = flash_t > 0.0
		kick = maxf(0.0, kick - delta * 8.0)
		var bob := sin(walk_t * 1.0) * 0.012 if moving else 0.0
		if view_lhand != null and alive:
			lhand_hide = maxf(0.0, lhand_hide - delta)
			view_lhand.visible = lhand_hide <= 0.0
			knife_idle += delta
			var kt := Transform3D(Basis.from_euler(KNIFE_ROT), KNIFE_POS)
			var side := Vector3(-0.05, 0.0, 0.02)
			var pa: Vector3 = kt * Vector3(0, 0, 0.0) + side
			var pb: Vector3 = kt * Vector3(0, 0, -0.2) + side
			var cyc := fmod(knife_idle, 7.0)
			var lp := view_lrest
			if knife_idle >= 0.0:
				if cyc < 0.7:
					lp = view_lrest.lerp(pa, smoothstep(0.0, 1.0, cyc / 0.7))
				elif cyc < 1.9:
					lp = pa.lerp(pb, smoothstep(0.0, 1.0, (cyc - 0.7) / 1.2))
				elif cyc < 2.7:
					lp = pb.lerp(view_lrest, smoothstep(0.0, 1.0, (cyc - 1.9) / 0.8))
			view_lhand.position = lp
		idle_phase += delta
		draw_t = maxf(0.0, draw_t - delta * 3.2)
		var dr := draw_t * draw_t
		var br := sin(idle_phase * 1.6) * 0.003
		var isw := sin(idle_phase * 0.9) * 0.004
		var rl := 0.0
		if reload_t > 0.0 and wpn != 3:
			var rp := 1.0 - reload_t / maxf(0.01, float(W[wpn].reload))
			rl = sin(clampf(rp, 0.0, 1.0) * PI)
		var sway := Vector2.ZERO
		if moving:
			sway = Vector2(sin(walk_t * 0.5) * 0.006, 0.0)
		view_gun.position = Vector3(0.19 + bob + isw + sway.x + rl * 0.03, -0.19 + absf(bob) + br - dr * 0.3 - rl * 0.1, -0.3 + kick * 0.07 + dr * 0.05)
		view_gun.rotation = Vector3(kick * 0.08 + dr * -0.9 - rl * 0.45 + br * 2.0, dr * 0.3 + rl * 0.25, isw * 2.0 + rl * 0.35 - kick * 0.02)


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
	ammo = [int(W[0].mag), int(W[1].mag), int(W[2].mag), int(W[3].mag)]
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
