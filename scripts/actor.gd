class_name Actor
extends CharacterBody3D

const GRAV := 18.0
const CHARS := [
	{"name": "SHER", "hp": 130, "speed": 4.9, "jump": 6.4, "scale": 1.0},
	{"name": "BURGUT", "hp": 90, "speed": 6.3, "jump": 7.0, "scale": 1.0},
]
const TEAM_COL := [Color(0.92, 0.26, 0.2), Color(0.2, 0.52, 0.98)]
const W := [
	{"name": "GLOCK-17", "dmg": 24, "rate": 0.26, "mag": 12, "reload": 1.3, "spread": 0.012, "auto": false, "range": 90.0},
	{"name": "AK-47", "dmg": 17, "rate": 0.095, "mag": 30, "reload": 1.9, "spread": 0.02, "auto": true, "range": 120.0},
	{"name": "M4", "dmg": 19, "rate": 0.08, "mag": 30, "reload": 1.8, "spread": 0.014, "auto": true, "range": 160.0},
	{"name": "KA-BAR", "dmg": 55, "rate": 0.45, "mag": 9999, "reload": 0.0, "spread": 0.0, "auto": false, "range": 2.4},
	{"name": "ORION SNAYPER", "dmg": 95, "rate": 1.1, "mag": 5, "reload": 2.5, "spread": 0.05, "auto": false, "range": 300.0},
]

var game
var aid := 0
static var my_team := 0


static func tcol(t: int) -> Color:
	return Color(0.16, 0.45, 1.0) if t == 1 else Color(0.95, 0.18, 0.14)


var team := 0
var char_id := 0
var peer := 0
var is_local := false
var ai_on := false
var hp := 100
var max_hp := 100
var alive := true
var wpn := 1
const NADES_PER_LIFE := 2
var nades := NADES_PER_LIFE
var ammo: Array = [12, 30, 30, 9999, 5]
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
var zoom_k := 0.0  # nishonga olish holati (0..1)
const ZOOM_FOV := [55.0, 52.0, 50.0, 75.0, 20.0]
const SIGHT_K := 0.45  # AK/M4 kollimator o'lchami (kichikroq = kichik)
# kollimator oynasining aniq markazi (qurol koordinatasida): y - 0.056 + 0.0595*k
const SIGHT_Y := [0.1, 0.165 - 0.056 + 0.0595 * SIGHT_K, 0.155 - 0.056 + 0.0595 * SIGHT_K, 0.0, 0.137]
var flash_t := 0.0
var walk_amp := 0.0
var air_k := 0.0  # sakrash holati (0..1)
var air_hold := 0.0
var move_side := 0.0  # yonga yurish (-1..1)
var move_fwd := 1.0  # oldinga/orqaga (-1..1)
var kick := 0.0
var kick_s := 0.0  # silliqlangan tepki
var look_lag := Vector2.ZERO  # qurol qarashdan biroz orqada qoladi
var last_look := Vector2.ZERO
var still_t := 0.0  # tinch turgan vaqt (qurolni ko'zdan kechirish uchun)
var view_lgun: Node3D  # qurolni ushlagan chap qo'l
var view_mag: Node3D
var inv_t := 0.0
var last_fired_t := -10.0
var display_name := ""
var kills := 0
var deaths := 0
var assists := 0
var damagers := {}  # kim zarar yetkazdi (assist uchun)

# ---- battle royale: jamoa, samolyotdan tushish, yotib qolish (downed)
const DROP_NONE := 0
const DROP_PLANE := 1
const DROP_FALL := 2
const DROP_CHUTE := 3
const PLANE_SPEED := 17.0      # samolyot tezligi (m/s)
const PLANE_ALT := 150.0       # samolyot balandligi
const PLANE_HALF_LEN := 130.0  # yo'lning yarmi (markazdan)
const EJECT_S := 112.0         # shu joyga yetganda hamma majburan sakraydi
const FALL_V := 38.0           # erkin tushish tezligi
const FALL_H := 18.0           # erkin tushishda gorizontal tezlik
const CHUTE_V := 7.0           # parashutda tushish tezligi
const CHUTE_H := 10.0          # parashutda gorizontal tezlik
const CHUTE_Y := 40.0          # shu balandlikda parashut o'zi ochiladi
const DOWN_HP := 100.0         # yotib qolganda "qon" miqdori
const BLEED_DPS := 4.0         # yotganda sekundiga yo'qotadigan qon
const REVIVE_TIME := 4.0       # do'st ko'tarish vaqti (s)
const REVIVE_DIST := 2.8
const CRAWL_SPEED := 1.3
var squad := 0
var drop_state := 0
var drop_delay := 0.0
var chute: Node3D = null
var downed := false
var down_hp := 0.0
var revive_p := 0.0
var bleed_t := 1.0
var reviver: Actor = null
var ai_mate: Actor = null
var _jump_prev := false
var _pose_on := false
var step_t := 0.0
var tag: Label3D
var swing_t := 0.0
var swing_u := 0.0
var crouched := false
var crouch_k := 0.0
var net_crouch := false
var _cap_h := 1.8

# o'lish animatsiyasi
var death_t := -1.0  # < 0: tirik yoki animatsiya boshlanmagan
var death_dur := 0.7
var death_strong := false
var death_p0 := Vector3.ZERO
var death_L := Vector3.BACK  # yiqilish (yotish) yo'nalishi
var death_axis := Vector3.RIGHT
var death_slide := 0.0
var death_hop := 0.0
var death_gy0 := 0.0
var death_gy1 := 0.0
var death_basis0 := Basis.IDENTITY
var death_scale := Vector3.ONE
var death_leg_x := [0.0, 0.0]
var death_leg_z := [0.0, 0.0]
var death_knee := [0.0, 0.0]
var death_upper_y := 0.0
var death_upper_z := 0.0
var death_head_t := Vector3.ZERO
var death_gp_t := Vector3.ZERO
var death_nade := false
var death_nade_pose := false
var death_arms: Node3D = null
var dropped_gun: Node3D = null
var death_gun_rot := Vector3.ZERO
var death_air := 0.0  # havoda o'lgan bo'lsa yergacha balandlik
var death_slope := 0.0  # yotgan joyning qiyaligi
var death_df := 0.0  # yiqilish yo'nalishi: +1 oldinga, -1 orqaga
var death_init: Array = []
var death_upper_z0 := 0.0
var death_upper_py0 := 0.0

# AI
var ai_target: Actor = null
var ai_vis := false
var ai_wp := Vector3.ZERO
var ai_think_t := 0.0
var ai_react := 0.0
var ai_strafe := 0.0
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
	sm.radial_segments = 14 if Arena.quality >= 2 else 8
	sm.rings = 8 if Arena.quality >= 2 else 4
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
	cm.radial_segments = 10 if Arena.quality >= 2 else 7
	cm.rings = 3 if Arena.quality >= 2 else 1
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
# 2-qurol: GLB ichidagi "Derya_MK12" modeli aslida M4 sifatida ishlatiladi
const WPN_SRC := ["Glock_17", "AK-47", "Derya_MK12", "Kabar_1250", "Weatherby_Orion"]
const WPN_LEN := [0.30, 0.95, 1.0, 0.42, 1.15]
const WPN_REAR := [0.38, 0.28, 0.25, 0.3, 0.25]
const WPN_FY := [0.03, 0.035, 0.04, 0.0, 0.04]
# modelning markaz chizig'i pritselga to'g'ri kelishi uchun yon tomonga siljitish (AK: dastasi bbox ni buzgan edi)
const WPN_FX := [0.0, 0.0127, 0.0, 0.0, 0.0]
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
	pivot.position = Vector3(float(WPN_FX[w]), 0, sh)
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
	_add_sight(g, w)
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
	var glow := _mat(Color(1.0, 0.75, 0.25), true)
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for k in 3:
		_box(fl, Vector3(0.3, 0.025, 0.004), Vector3.ZERO, glow).rotation.z = PI / 3.0 * k
	fl.position = Vector3(0, fy, tip)
	fl.visible = false
	if w == 3:
		fl.free()
		fl = Node3D.new()
		fl.visible = false
	g.add_child(fl)
	g.set_meta("flash", fl)
	return g


# qurol ichidagi ushlash nuqtalari: [o'ng qo'l (dasta), chap qo'l (tayanch)]
const GRIP_R := [Vector3(0, -0.035, 0.05), Vector3(0, -0.03, -0.022), Vector3(0, -0.03, -0.032), Vector3.ZERO, Vector3(0, 0.02, -0.015)]
const GRIP_L := [Vector3(0, -0.055, 0.04), Vector3(0, 0.035, -0.40), Vector3(0, 0.04, -0.39), Vector3(-0.3, 0.03, -0.14), Vector3(0, 0.048, -0.34)]


# tepki nuqtalari (model ichida)
const TRIGGER := [Vector3(0, 0.02, -0.025), Vector3(0, 0.018, -0.065), Vector3(0, -0.005, -0.083), Vector3.INF, Vector3(0, 0.0, -0.07)]


# kaft va barmoqlar. side: 1 = o'ng qo'l dastada, -1 = chap qo'l dasta ustidan
static func _grip_hand(parent: Node3D, p: Vector3, side: float, glove: Material, trig := Vector3.INF) -> Vector3:
	var at := func(x: float, y: float, z: float) -> Vector3: return p + Vector3(x * side, y, z)
	_box(parent, Vector3(0.022, 0.078, 0.05), at.call(0.027, -0.005, 0.012), glove)
	for n in 3:
		var y := 0.006 - 0.022 * n
		_limb(parent, at.call(0.028, y, -0.004), at.call(0.014, y, -0.032), 0.0105, glove)
		_limb(parent, at.call(0.014, y, -0.032), at.call(-0.02, y, -0.026), 0.0095, glove)
		_ball(parent, 0.012, at.call(0.029, y, -0.004), glove)
	if trig.is_finite():
		# ko'rsatkich barmoq tepkida
		var knuckle: Vector3 = at.call(0.028, 0.024, 0.0)
		var joint := Vector3(p.x + 0.022, trig.y + 0.002, trig.z + 0.012)
		_limb(parent, knuckle, joint, 0.0095, glove)
		_limb(parent, joint, trig + Vector3(0.002, 0, 0), 0.0085, glove)
	else:
		_limb(parent, at.call(0.028, 0.028, 0.0), at.call(0.012, 0.028, -0.055), 0.0095, glove)
	_limb(parent, at.call(0.018, 0.032, 0.028), at.call(-0.028, 0.022, -0.012), 0.012, glove)
	return at.call(0.026, -0.022, 0.042)


# chap qo'l qurol ostidan ushlaydi, barmoqlar yon tomonga o'raladi
static func _support_hand(parent: Node3D, p: Vector3, glove: Material) -> Vector3:
	_box(parent, Vector3(0.06, 0.024, 0.085), p + Vector3(0, -0.024, 0), glove)
	for n in 4:
		var z := -0.031 + 0.021 * n
		_limb(parent, p + Vector3(0.022, -0.024, z), p + Vector3(0.04, -0.004, z), 0.0105, glove)
		_limb(parent, p + Vector3(0.04, -0.004, z), p + Vector3(0.034, 0.024, z), 0.0095, glove)
	_limb(parent, p + Vector3(-0.024, -0.024, 0.02), p + Vector3(-0.036, 0.018, -0.022), 0.012, glove)
	return p + Vector3(-0.024, -0.036, 0.034)


static func _add_arms(gp: Node3D, holder: Node3D, w: int, tm: int) -> void:
	var old := gp.get_node_or_null("arms")
	if old != null:
		gp.remove_child(old)
		old.queue_free()
	var arms := Node3D.new()
	arms.name = "arms"
	gp.add_child(arms)
	holder.position = Vector3(0.06, -0.1, -0.46) if w == 0 else Vector3(0.13, -0.19, -0.4)
	var cloth := _mat(tcol(tm).darkened(0.25), false, 0.8)
	var glove := _mat(Color(0.07, 0.07, 0.08), false, 0.9)
	var rg: Vector3 = GRIP_R[w]
	if w == 3:
		rg = Transform3D(Basis.from_euler(KNIFE_ROT), KNIFE_POS) * Vector3(0, -0.01, 0.06)
	var trig: Vector3 = Vector3.INF if w == 3 else holder.position + TRIGGER[w]
	var wr := _grip_hand(arms, holder.position + rg, 1.0, glove, trig)
	var wl := Vector3(-0.3, -0.45, -0.1)
	if w == 0:
		wl = _grip_hand(arms, holder.position + GRIP_L[0], -1.0, glove)
	elif w != 3:
		wl = _support_hand(arms, holder.position + GRIP_L[w], glove)
	for side in [[Vector3(0.25, 0, 0), wr, 0.1], [Vector3(-0.25, 0, 0), wl, -0.08]]:
		var sh: Vector3 = side[0]
		var wrist: Vector3 = side[1]
		var el := sh.lerp(wrist, 0.5) + Vector3(side[2], -0.15, 0.04)
		_ball(arms, 0.08, sh, cloth)
		_limb(arms, sh, el, 0.064, cloth)
		_ball(arms, 0.06, el, cloth)
		_sleeve(arms, el, wrist, 0.046, cloth, glove)


# AK va M4 ga 1X kollimator, snayperga optik pritsel
static func _add_sight(g: Node3D, w: int) -> void:
	if w != 1 and w != 2 and w != 4:
		return
	var body := _mat(Color(0.06, 0.06, 0.07), false, 0.4, 0.6)
	var y: float = [0.0, 0.165, 0.155, 0.0, 0.15][w]
	var z := -0.15
	# pritsel kichikroq, tagi qurol ustida qoladi (o'lcham: sight_k)
	var k := 0.8 if w == 4 else SIGHT_K
	var base := Vector3(0, y - (0.065 if w == 4 else 0.056), z)
	var small := Node3D.new()
	small.position = base * (1.0 - k)
	small.scale = Vector3.ONE * k
	g.add_child(small)
	g = small
	if w == 4:
		var turn := Vector3(PI / 2.0, 0, 0)
		_cyl(g, 0.027, 0.26, Vector3(0, y, z), body, turn)
		_cyl(g, 0.04, 0.07, Vector3(0, y, z - 0.15), body, turn)
		_cyl(g, 0.035, 0.06, Vector3(0, y, z + 0.14), body, turn)
		_cyl(g, 0.012, 0.03, Vector3(0, y + 0.035, z), body, Vector3.ZERO)
		for dz in [-0.07, 0.07]:
			_box(g, Vector3(0.022, 0.05, 0.022), Vector3(0, y - 0.04, z + dz), body)
		return
	_box(g, Vector3(0.05, 0.022, 0.1), Vector3(0, y - 0.045, z), body)
	for sx in [-0.046, 0.046]:
		_box(g, Vector3(0.006, 0.075, 0.025), Vector3(sx, y, z), body)
	_box(g, Vector3(0.098, 0.006, 0.025), Vector3(0, y + 0.042, z), body)
	_box(g, Vector3(0.098, 0.006, 0.025), Vector3(0, y - 0.035, z), body)


static func build_model(cid: int, tm: int) -> Node3D:
	var root := Node3D.new()
	var sc: float = CHARS[cid].scale
	var tc: Color = tcol(tm)
	var skin := Color(0.87, 0.69, 0.56) if cid == 0 else Color(0.76, 0.58, 0.44)
	var wide := 1.0
	var cloth: Material = _mat(tc.darkened(0.25), false, 0.8)
	var dark := _mat(Color(0.09, 0.09, 0.11), false, 0.7)
	var vest := _mat(tc.darkened(0.55), false, 0.6)
	var teamm := _mat(tc, false, 0.5)
	var skinm := _mat(skin, false, 0.8)
	var legs: Array = []
	var knees: Array = []
	for sx in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.position = Vector3(sx * 0.14 * wide, 0.93, 0)
		root.add_child(piv)
		_limb(piv, Vector3(0, -0.04, 0), Vector3(0, -0.42, 0), 0.09 * wide, cloth)
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.43, 0)
		piv.add_child(knee)
		_limb(knee, Vector3.ZERO, Vector3(0, -0.34, 0), 0.075 * wide, cloth)
		_box(knee, Vector3(0.13 * wide, 0.12, 0.07), Vector3(0, -0.01, -0.08), vest)
		_box(knee, Vector3(0.15 * wide, 0.14, 0.31), Vector3(0, -0.41, -0.05), dark)
		_box(knee, Vector3(0.1, 0.2, 0.035), Vector3(0, -0.2, -0.085), vest)
		_box(knee, Vector3(0.165, 0.07, 0.17), Vector3(0, -0.34, 0), dark)
		_ball(knee, 0.078, Vector3(0, -0.43, -0.17), dark)
		_box(knee, Vector3(0.165, 0.025, 0.33), Vector3(0, -0.485, -0.05), vest)
		_ball(knee, 0.085, Vector3(0, 0, 0), cloth)
		_ball(piv, 0.1, Vector3(0, -0.04, 0), cloth)
		_box(piv, Vector3(0.11, 0.13, 0.03), Vector3(0, -0.22, -0.085), vest)
		legs.append(piv)
		knees.append(knee)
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
	_build_face(head, cid, tm, skin)
	# qo'shimcha detallar
	var metal := _mat(Color(0.55, 0.55, 0.58), false, 0.35, 0.8)
	var lens := _mat(Color(0.95, 0.6, 0.15), false, 0.15, 0.6)
	_cyl(root, 0.062, 0.11, Vector3(0, 1.51, 0), skin)
	_cyl(root, 0.105, 0.055, Vector3(0, 1.475, 0), dark)
	_box(root, Vector3(0.09, 0.07, 0.025), Vector3(0, 0.97, -0.14), metal)
	_box(root, Vector3(0.07, 0.15, 0.16), Vector3(0.245, 1.13, -0.02), dark)
	_box(root, Vector3(0.07, 0.15, 0.16), Vector3(-0.245, 1.13, -0.02), dark)
	_box(root, Vector3(0.07, 0.12, 0.05), Vector3(0.15, 1.44, -0.175), dark)
	_cyl(root, 0.008, 0.13, Vector3(0.17, 1.56, -0.17), dark)
	_box(root, Vector3(0.08, 0.05, 0.34), Vector3(0.13, 1.45, 0), dark)
	_box(root, Vector3(0.08, 0.05, 0.34), Vector3(-0.13, 1.45, 0), dark)
	_ball(root, 0.105, Vector3(0.27, 1.43, 0), cloth)
	_ball(root, 0.105, Vector3(-0.27, 1.43, 0), cloth)
	_box(root, Vector3(0.035, 0.035, 0.02), Vector3(-0.075, 1.18, -0.225), teamm)
	_box(root, Vector3(0.035, 0.035, 0.02), Vector3(0.075, 1.18, -0.225), teamm)
	_box(head, Vector3(0.2, 0.055, 0.035), Vector3(0, 0.125, -0.178), dark)
	_box(head, Vector3(0.075, 0.035, 0.012), Vector3(0.052, 0.125, -0.198), lens)
	_box(head, Vector3(0.075, 0.035, 0.012), Vector3(-0.052, 0.125, -0.198), lens)
	_ball(head, 0.05, Vector3(0.162, 0, 0), dark)
	_ball(head, 0.05, Vector3(-0.162, 0, 0), dark)
	_box(head, Vector3(0.015, 0.015, 0.13), Vector3(0.1, -0.075, -0.11), dark)
	var gp := Node3D.new()
	gp.position = Vector3(0, 1.42, 0)
	root.add_child(gp)
	var holder := Node3D.new()
	gp.add_child(holder)
	_add_arms(gp, holder, 1, tm)
	root.scale = Vector3.ONE * sc
	var upper := Node3D.new()
	for child in root.get_children():
		if not legs.has(child):
			root.remove_child(child)
			upper.add_child(child)
	root.add_child(upper)
	root.set_meta("upper", upper)
	root.set_meta("knees", knees)
	root.set_meta("legs", legs)
	root.set_meta("head", head)
	root.set_meta("gp", gp)
	root.set_meta("holder", holder)
	return root


# yeng, manjet va yumaloq kaft
static func _sleeve(parent: Node3D, elbow: Vector3, wrist: Vector3, r: float, cloth: Material, glove: Material) -> void:
	var mid := elbow.lerp(wrist, 0.55)
	_limb(parent, elbow, mid, r * 1.25, cloth)
	_limb(parent, mid, wrist, r, cloth)
	var dir := (wrist - elbow).normalized()
	_limb(parent, wrist - dir * 0.05, wrist - dir * 0.015, r * 1.12, glove)
	_ball(parent, r * 0.9, wrist + dir * 0.008, glove, 0.85)


func _make_hands(w: int) -> Node3D:
	var glove := _mat(Color(0.46, 0.34, 0.22), false, 0.9)  # och rang: qo'l quroldan ajralib tursin
	var h := Node3D.new()
	var cloth: Material = _tmat(_camo_tex()) if char_id == 0 else _tmat(_ripstop_tex())
	var rh: Vector3 = GRIP_R[w]
	var lh: Vector3 = GRIP_L[w]
	if w == 3:
		rh = Transform3D(Basis.from_euler(KNIFE_ROT), KNIFE_POS) * Vector3(0, -0.01, 0.06)
	var wr := _grip_hand(h, rh, 1.0, glove, TRIGGER[w])
	_sleeve(h, wr + (Vector3(0.16, -0.22, 0.2) if w == 0 else Vector3(0.11, -0.13, 0.45)), wr, 0.038, cloth, glove)
	if w == 3:
		var lg := Node3D.new()
		lg.position = lh
		_ball(lg, 0.05, Vector3.ZERO, glove)
		_limb(lg, Vector3(-0.08, -0.07, 0.25), Vector3(0, -0.01, 0.02), 0.045, cloth)
		h.add_child(lg)
		h.set_meta("lhand", lg)
		h.set_meta("lrest", lh)
		return h
	var lgun := Node3D.new()
	h.add_child(lgun)
	h.set_meta("lgun", lgun)
	var wl := _grip_hand(lgun, lh, -1.0, glove) if w == 0 else _support_hand(lgun, lh, glove)
	_sleeve(lgun, wl + (Vector3(-0.24, -0.22, 0.18) if w == 0 else Vector3(-0.2, -0.16, 0.42)), wl, 0.038, cloth, glove)
	# chap bilakdagi soat
	var wd := Vector3(0.2, 0.16, -0.42).normalized()
	_limb(lgun, wl - wd * 0.085, wl - wd * 0.07, 0.047, _mat(Color(0.03, 0.03, 0.03), false, 0.3, 0.7))
	_ball(lgun, 0.019, wl - wd * 0.078 + Vector3(0, 0.045, 0), _mat(Color(0.2, 0.7, 0.8), true), 0.4)
	var mag := _box(lgun, Vector3(0.032, 0.11 if w != 0 else 0.085, 0.055), lh + Vector3(0, 0.035, 0), _mat(Color(0.09, 0.09, 0.1), false, 0.4, 0.6))
	mag.visible = false
	h.set_meta("mag", mag)
	return h


func init_actor(pos: Vector3, yw: float) -> void:
	var cd: Dictionary = CHARS[char_id]
	max_hp = int(cd.hp)
	if peer == 0:
		max_hp = int(round(float(max_hp) * float(AI_HP[GameSettings.bot_level])))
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
	model = build_model(0 if team == 1 else 1, team)
	add_child(model)
	global_position = pos
	yaw = yw
	rotation.y = yw
	net_pos = pos
	net_yaw = yw
	prev_pos = pos
	ai_last_pos = pos
	ammo = [int(W[0].mag), int(W[1].mag), int(W[2].mag), int(W[3].mag), int(W[4].mag)]
	wpn = 1
	if ai_on:
		var r := randf()
		wpn = 0 if r < 0.2 else (1 if r < 0.82 else 2)
		if game.mode == "br":
			wpn = 0 if r < 0.12 else (1 if r < 0.5 else (2 if r < 0.88 else 4))
			ai_think_t = randf() * 0.35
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
		tag.modulate = tcol(team).lightened(0.35)
		tag.position = Vector3(0, 2.3, 0)
		tag.visible = false
		add_child(tag)
	if is_local:
		display_name = "SIZ"
		model.visible = false
		cam = Camera3D.new()
		cam.position = Vector3(0, 1.62, 0)
		cam.fov = GameSettings.fov
		cam.near = 0.05
		cam.far = 450.0
		add_child(cam)
		cam.current = true
		tcam = Camera3D.new()
		tcam.near = 0.05
		tcam.far = 450.0
		cam.add_child(tcam)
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
	_add_arms(model.get_meta("gp"), holder, wpn, team)
	third_flash = g.get_meta("flash")
	_bake(model)


func _set_view_weapon() -> void:
	for c in view_holder.get_children():
		c.queue_free()
	var g := make_gun(wpn)
	view_holder.add_child(g)
	var hands := _make_hands(wpn)
	view_holder.add_child(hands)
	view_lhand = hands.get_meta("lhand") if hands.has_meta("lhand") else null
	view_lrest = hands.get_meta("lrest") if hands.has_meta("lrest") else Vector3.ZERO
	view_lgun = hands.get_meta("lgun") if hands.has_meta("lgun") else null
	view_mag = hands.get_meta("mag") if hands.has_meta("mag") else null
	still_t = 0.0
	knife_idle = -2.0
	view_flash = g.get_meta("flash")
	_bake(view_holder)


var view_nade: Node3D


func update_nade_view(on: bool) -> void:
	if view_gun == null:
		return
	if view_nade == null:
		view_nade = Node3D.new()
		view_nade.position = Vector3(0.17, -0.17, -0.38)
		cam.add_child(view_nade)
		_nade_part(SphereMesh.new(), Vector3.ZERO, Vector3(0.11, 0.13, 0.11), Color(0.16, 0.34, 0.12))
		_nade_part(BoxMesh.new(), Vector3(0, 0.075, 0), Vector3(0.04, 0.035, 0.04), Color(0.5, 0.5, 0.52))
		_nade_part(BoxMesh.new(), Vector3(0.028, 0.05, 0), Vector3(0.012, 0.08, 0.02), Color(0.7, 0.7, 0.72))
		_nade_part(BoxMesh.new(), Vector3(0.01, -0.06, 0.02), Vector3(0.09, 0.05, 0.09), Color(0.12, 0.12, 0.13))
		_nade_part(BoxMesh.new(), Vector3(0.07, -0.15, 0.14), Vector3(0.08, 0.08, 0.32), tcol(team).darkened(0.35))
		view_nade.get_child(4).rotation = Vector3(0.6, 0.45, 0)
	view_nade.visible = on
	if on:
		view_gun.visible = false
	else:
		view_gun.visible = alive and not (wpn == 4 and zoom_k > 0.8)


func _nade_part(mesh: PrimitiveMesh, pos: Vector3, sc: Vector3, c: Color) -> void:
	var m = MeshInstance3D.new()
	if mesh is SphereMesh:
		mesh.radius = 0.5
		mesh.height = 1.0
	else:
		mesh.size = Vector3.ONE
	var mat = StandardMaterial3D.new()
	mat.albedo_color = c
	mesh.material = mat
	m.mesh = mesh
	m.position = pos
	m.scale = sc
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view_nade.add_child(m)


func set_weapon(i: int) -> void:
	if is_local and game.hud != null:
		game.hud.nade_mode = false
	if i == wpn:
		return
	wpn = i
	reload_t = 0.0
	swing_t = 0.0
	if zoomed:
		set_zoom(false)
	zoom_k = 0.0
	_set_model_weapon()
	if is_local:
		_set_view_weapon()
		draw_t = 1.0


func next_weapon() -> void:
	set_weapon((wpn + 1) % 5)


func set_zoom(z: bool) -> void:
	if not is_local:
		return
	zoomed = z and wpn != 3 and alive


func toggle_zoom() -> void:
	if wpn != 3:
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
	# battle royale: uzoqdagi o'yinchilarni chizmaymiz va animatsiya qilmaymiz (50 ta o'yinchi uchun)
	if game.mode == "br" and not is_local and alive and game.local != null:
		if drop_state == DROP_PLANE:
			model.visible = false
			return
		var far: bool = global_position.distance_squared_to(game.local.global_position) > 130.0 * 130.0
		model.visible = not far
		if chute != null and is_instance_valid(chute):
			chute.visible = not far
		if far:
			return
	_animate(delta)


# Qarash (burish) har kadrda, silliq qo'llanadi (fizika tikidan mustaqil)
var look_pending := Vector2.ZERO


func _process(delta: float) -> void:
	if not is_local or game == null or game.hud == null or cam == null:
		return
	var hud = game.hud
	if not alive or game.frozen:
		hud.consume_look()
		look_pending = Vector2.ZERO
		return
	var raw: Vector2 = hud.consume_look()
	var zf := ((0.4 if wpn == 4 else 0.6) if zoomed else 1.0)
	var accel := 1.0 + clampf(raw.length() / 45.0, 0.0, 1.0) * 0.6
	look_pending += raw * (0.0062 * GameSettings.look_mult * zf * accel)
	# jumlama harakatni bir necha millisekundga yoyib, titrashni yo'qotamiz
	var k := 1.0 - exp(-delta * 45.0)
	var step := look_pending * k
	look_pending -= step
	yaw -= step.x
	pitch = clampf(pitch - step.y, -1.4, 1.4)
	if GameSettings.gyro_on and OS.has_feature("mobile"):
		var gy := Input.get_gyroscope()
		var gx_r := gy.y if absf(gy.y) > 0.02 else 0.0
		var gy_r := gy.x if absf(gy.x) > 0.02 else 0.0
		var gk: float = delta * GameSettings.gyro_mult * (0.5 if zoomed else 1.0)
		yaw += gx_r * gk * (-1.0 if GameSettings.gyro_inv_x else 1.0)
		pitch = clampf(pitch + gy_r * gk * (-1.0 if GameSettings.gyro_inv_y else 1.0), -1.4, 1.4)
	rotation.y = yaw
	cam.rotation.x = pitch


func _local(delta: float) -> void:
	var hud = game.hud
	if not alive:
		velocity = Vector3.ZERO
		hud.consume_look()
		hud.fire_edge = false
		return
	if drop_state != DROP_NONE:
		_drop_local(delta)
		return
	if downed:
		_downed_local(delta)
		return
	velocity.y -= GRAV * delta
	if not alive or game.frozen:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		hud.consume_look()
		hud.fire_edge = false
		return
	var mv: Vector2 = hud.move_vec
	if Input.is_key_pressed(KEY_W): mv.y += 1.0
	if Input.is_key_pressed(KEY_S): mv.y -= 1.0
	if Input.is_key_pressed(KEY_D): mv.x += 1.0
	if Input.is_key_pressed(KEY_A): mv.x -= 1.0
	mv = mv.limit_length(1.0)
	var dir := global_transform.basis.x * mv.x - global_transform.basis.z * mv.y
	var cd: Dictionary = CHARS[char_id]
	var spd: float = float(cd.speed) * ((0.55 if wpn == 4 else 0.75) if zoomed else 1.0) * (0.7 if crouched else 1.0)
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	if is_on_floor() and (hud.jump_held or Input.is_key_pressed(KEY_SPACE)):
		if crouched:
			toggle_crouch()
		else:
			velocity.y = float(cd.jump)
	if Arena.map_id == 0 and is_on_floor() and absf(global_position.x) < 1.1 and absf(absf(global_position.z) - 7.5) < 1.1:
		velocity.y = sqrt(2.0 * GRAV * 5.8)
	_move_step(delta)
	var w: Dictionary = W[wpn]
	var want := false
	if bool(w.auto):
		want = hud.fire_held
	else:
		want = hud.fire_edge
	hud.fire_edge = false
	if want:
		try_fire()


const STEP_H := 0.3
var step_off := 0.0  # kamera sakrab ketmasligi uchun
var wall_k := 0.0    # qurol devorga qanchalik tiralgan (0..1)


# past to'siqqa sakramasdan chiqish
func _move_step(delta: float) -> void:
	var hv := Vector3(velocity.x, 0, velocity.z)
	if is_on_floor() and velocity.y <= 0.0 and hv.length() > 0.1:
		var motion := hv.normalized() * maxf(hv.length() * delta, 0.12)
		var from := global_transform
		var up := Vector3.UP * STEP_H
		if test_move(from, motion) and not test_move(from, up):
			var high := from.translated(up)
			if not test_move(high, motion):
				var over := high.translated(motion)
				var hit := KinematicCollision3D.new()
				if test_move(over, -up, hit) and hit.get_normal().y > 0.65:
					var land: Vector3 = over.origin + hit.get_travel()
					var rise := land.y - global_position.y
					if rise > 0.03:
						global_position = land
						velocity.y = 0.0
						step_off -= rise
						return
	move_and_slide()


# qurol oldida devor bormi: 0 = bo'sh, 1 = tiralib turibdi
func _wall_block() -> float:
	if wpn == 3:
		return 0.0
	var reach: float = [0.75, 1.1, 1.15, 0.0, 1.25][wpn]
	var t := cam.global_transform
	var space := get_world_3d().direct_space_state
	var near := reach
	for off in [Vector3.ZERO, Vector3(0.16, -0.14, 0.0)]:
		var from: Vector3 = t * off
		var q := PhysicsRayQueryParameters3D.create(from, from - t.basis.z * reach, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			near = minf(near, from.distance_to(hit.position))
	return clampf((reach - near) / (reach - 0.5), 0.0, 1.0)


func nade_origin() -> Vector3:
	var b := cam.global_transform.basis
	return cam.global_position + b.x * 0.25 - b.y * 0.2


func nade_velocity() -> Vector3:
	return -cam.global_transform.basis.z * 16.0 + Vector3.UP * 3.0


func throw_nade() -> void:
	if not alive or nades <= 0 or downed or drop_state != DROP_NONE:
		return
	nades -= 1
	game.to_host("on_nade", [aid, nade_origin(), nade_velocity()])


func try_fire() -> void:
	var w: Dictionary = W[wpn]
	if fire_cd > 0.0 or reload_t > 0.0 or not alive or downed or drop_state != DROP_NONE:
		return
	if wpn == 3:
		# pichoq: animatsiya boshlanadi, zarba harakat o'rtasida tushadi
		fire_cd = float(w.rate)
		swing_t = 1.0
		knife_idle = -3.0
		lhand_hide = 0.8
		get_tree().create_timer(0.17).timeout.connect(_knife_strike)
		return
	if int(ammo[wpn]) <= 0:
		start_reload()
		return
	ammo[wpn] = int(ammo[wpn]) - 1
	fire_cd = float(w.rate)
	var sp := float(w.spread)
	var hv := Vector2(velocity.x, velocity.z).length()
	if wpn == 4:
		sp = 0.0 if (zoomed and hv < 0.5) else 0.06
	else:
		sp *= 1.0 + hv * 0.1 + (0.0 if is_on_floor() else 1.5)
		if zoomed:
			sp *= 0.5
	if crouched:
		sp *= 0.7
	var b := Basis.looking_at(aim_dir())
	var d := (-b.z + b.x * randf_range(-sp, sp) + b.y * randf_range(-sp, sp)).normalized()
	game.shoot_ray(self, cam.global_position, d, w, 1.0)
	_eject_shell()
	kick = 1.0
	flash_t = 0.05
	knife_idle = -3.0
	lhand_hide = 1.2
	if wpn != 3:
		pitch = clampf(pitch + (0.03 if wpn == 4 else 0.01), -1.4, 1.4)
	if wpn != 3 and int(ammo[wpn]) == 0:
		start_reload()


func _eject_shell() -> void:
	var brass := _mat(Color(0.95, 0.72, 0.25), false, 0.3, 0.9)
	var shell := _cyl(cam, 0.006, 0.028, view_gun.position + Vector3(0.02, 0.06, -0.08), brass, Vector3(0, 0, PI / 2.0))
	var to := shell.position + Vector3(randf_range(0.18, 0.28), randf_range(-0.22, -0.1), randf_range(-0.02, 0.08))
	var tw := shell.create_tween()
	tw.tween_property(shell, "position", to, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(shell, "rotation", Vector3(randf() * 8.0, randf() * 8.0, randf() * 8.0), 0.35)
	tw.tween_callback(shell.queue_free)


func _knife_strike() -> void:
	if not alive or wpn != 3 or cam == null:
		return
	game.shoot_ray(self, cam.global_position, aim_dir(), W[3], 1.0)


func can_stand() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.0, 0), global_position + Vector3(0, 1.85, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func toggle_crouch() -> void:
	if not is_local or not alive:
		return
	if crouched:
		if can_stand():
			crouched = false
	else:
		crouched = true


func start_swing() -> void:
	swing_t = 1.0


static func _swing_u(p: float) -> float:
	if p < 0.3:
		return -smoothstep(0.0, 1.0, p / 0.3)
	if p < 0.55:
		return -1.0 + 2.0 * smoothstep(0.0, 1.0, (p - 0.3) / 0.25)
	return 1.0 - smoothstep(0.0, 1.0, (p - 0.55) / 0.45)


func _apply_crouch(delta: float) -> void:
	var tgt := 1.0 if (crouched and alive) else 0.0
	crouch_k = move_toward(crouch_k, tgt, delta * 10.0)
	var h := lerpf(1.8, 1.2, crouch_k)
	if downed:
		h = 0.8
	if absf(h - _cap_h) < 0.001:
		return
	_cap_h = h
	(col.shape as CapsuleShape3D).height = h
	col.position.y = h * 0.5
	var sc: float = CHARS[char_id].scale
	model.scale = Vector3.ONE * sc
	if is_local and alive:
		cam.position.y = 0.5 if downed else lerpf(1.62, 1.1, crouch_k)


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
	crouched = net_crouch


func _animate(delta: float) -> void:
	if not alive:
		_death_anim(delta)
		return
	var vel := Vector3.ZERO
	var grounded := true
	if is_local or (ai_on and game.is_host):
		vel = velocity
		grounded = is_on_floor()
	else:
		vel = (global_position - prev_pos) / maxf(delta, 0.001)
		prev_pos = global_position
		# tarmoq o'yinchisi: vertikal tezlikdan sakrashni aniqlaymiz
		air_hold = 0.2 if absf(vel.y) > 2.5 else maxf(0.0, air_hold - delta)
		grounded = air_hold <= 0.0
	var sp := Vector2(vel.x, vel.z).length()
	moving = sp > 0.6 and alive
	_apply_crouch(delta)
	_pose_override(delta)
	if moving:
		var local_v := global_transform.basis.inverse() * Vector3(vel.x, 0, vel.z)
		var dir := local_v.normalized()
		var k := minf(1.0, delta * 10.0)
		move_side = lerpf(move_side, dir.x, k)
		move_fwd = lerpf(move_fwd, -dir.z, k)
	var step_dir := -1.0 if move_fwd < -0.3 else 1.0  # orqaga yurganda qadam teskari
	if moving:
		walk_t += delta * clampf(sp, 2.0, 7.0) * 1.8 * step_dir
	walk_amp = move_toward(walk_amp, 1.0 if moving else 0.0, delta * 6.0)
	air_k = move_toward(air_k, 1.0 if (alive and not grounded) else 0.0, delta * 7.0)
	var legs: Array = model.get_meta("legs")
	var knees: Array = model.get_meta("knees")
	var upper: Node3D = model.get_meta("upper")
	var drop := 0.54 * crouch_k
	var swing := lerpf(0.65, 0.3, crouch_k) * walk_amp * (1.0 - air_k)
	# [son, tizza] burchaklari: o'tirish (bir tizzada) va sakrash
	var sit := [Vector2(1.45, -2.4), Vector2(0.6, -2.25)]
	var jump := [Vector2(1.0, -1.5), Vector2(0.2, -1.0)]
	for i in 2:
		var ph := walk_t + PI * i
		var hip := sin(ph) * swing * absf(move_fwd)
		var knee := -maxf(0.0, cos(ph) * step_dir) * swing * 1.6 - 0.08 * walk_amp
		var pose := Vector2(hip, knee).lerp(sit[i] + Vector2(hip * 0.5, 0), crouch_k)
		pose = pose.lerp(jump[i], air_k)
		legs[i].position.y = 0.93 - drop
		legs[i].rotation.x = pose.x
		legs[i].rotation.z = (-1.0 if i == 0 else 1.0) * maxf(0.0, sin(ph)) * swing * 0.55 * absf(move_side)
		knees[i].rotation.x = pose.y
	upper.position.y = -drop + absf(cos(walk_t)) * 0.035 * walk_amp * (1.0 - air_k)
	upper.rotation.z = sin(walk_t) * 0.03 * walk_amp - 0.06 * move_side * walk_amp
	var head: Node3D = model.get_meta("head")
	var gp: Node3D = model.get_meta("gp")
	head.rotation.x = pitch * 0.8
	if swing_t > 0.0:
		swing_t = maxf(0.0, swing_t - delta / 0.42)
		swing_u = _swing_u(1.0 - swing_t)
	else:
		swing_u = 0.0
	var su := swing_u
	gp.rotation = Vector3(pitch + 0.9 * maxf(-su, 0.0) - 0.8 * maxf(su, 0.0), 0.5 * su, 0.0)
	if moving and not crouched and (not is_local or is_on_floor()):
		step_t -= delta
		if step_t <= 0.0:
			step_t = 0.4 if not is_local else 0.45
			if game.local != null and (is_local or global_position.distance_to(game.local.global_position) < 28.0):
				game.play_sound("step%d" % (randi() % 4), global_position, -19.0)
	if tag != null:
		tag.visible = alive and game.local != null and team == game.local.team
	if flash_t > 0.0:
		flash_t -= delta
	if flash_t > 0.0:
		for fl in [third_flash, view_flash]:
			if fl:
				fl.rotation.z = randf() * TAU
				fl.scale = Vector3.ONE * randf_range(0.75, 1.3)
	if third_flash:
		third_flash.visible = flash_t > 0.0 and (not is_local or tp_on)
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
		var dr := smoothstep(0.0, 1.0, draw_t)
		var br := sin(idle_phase * 1.6) * 0.003
		var isw := sin(idle_phase * 0.9) * 0.004
		var rl := 0.0
		if reload_t > 0.0 and wpn != 3:
			var rp := 1.0 - reload_t / maxf(0.01, float(W[wpn].reload))
			rl = sin(clampf(rp, 0.0, 1.0) * PI)
		# tepki va qarash inersiyasi silliq
		kick_s = lerpf(kick_s, kick, minf(1.0, delta * 28.0))
		var look := Vector2(yaw, pitch)
		var turn := Vector2(_adiff(last_look.x, look.x), look.y - last_look.y)
		last_look = look
		look_lag = look_lag.lerp((turn * 1.6).limit_length(0.12), minf(1.0, delta * 9.0))
		# tinch turganda qurolni aylantirib ko'rish (pichoqdagidek)
		if wpn == 3 or moving or zoomed or reload_t > 0.0 or kick > 0.0 or not alive:
			still_t = 0.0
		else:
			still_t += delta
		var ins := 0.0
		var cy := fmod(still_t, 9.0)
		if still_t > 5.0 and cy > 5.0 and cy < 7.6:
			ins = smoothstep(0.0, 1.0, clampf(minf(cy - 5.0, 7.6 - cy) / 0.7, 0.0, 1.0))
		_animate_lgun()
		var sway := Vector2.ZERO
		if moving:
			sway = Vector2(sin(walk_t * 0.5) * 0.006, 0.0)
		view_gun.position = Vector3(0.19 + bob + isw + sway.x + rl * 0.03, -0.19 + absf(bob) + br - dr * 0.3 - rl * 0.1, -0.3 + kick_s * 0.07 + dr * 0.05)
		view_gun.rotation = Vector3(kick_s * 0.08 + dr * -0.9 - rl * 0.45 + br * 2.0, dr * 0.3 + rl * 0.25, isw * 2.0 + rl * 0.35 - kick_s * 0.02)
		view_gun.position += Vector3(-0.06 * ins + look_lag.x * 0.25, 0.03 * ins - look_lag.y * 0.2, 0.0)
		view_gun.rotation += Vector3(0.12 * ins - look_lag.y * 0.5, 0.75 * ins - look_lag.x * 0.6, 0.45 * ins)
		if wpn == 0:
			# pistolet va qo'llar ekranda to'liq ko'rinsin
			view_gun.position += Vector3(-0.05, 0.065, -0.1)
		zoom_k = move_toward(zoom_k, 1.0 if (zoomed and alive) else 0.0, delta * 11.0)
		var ek := smoothstep(0.0, 1.0, zoom_k)
		if alive:
			cam.fov = lerpf(GameSettings.fov, ZOOM_FOV[wpn], ek)
			view_gun.visible = drop_state == DROP_NONE and not downed and not (wpn == 4 and zoom_k > 0.8) and not (view_nade != null and view_nade.visible)
		if wpn == 1 or wpn == 2 or wpn == 4:
			var aim := Vector3(0.0, -float(SIGHT_Y[wpn]) * 0.68, -0.32 + kick_s * 0.035)
			view_gun.position = view_gun.position.lerp(aim, ek)
			view_gun.rotation = view_gun.rotation.lerp(Vector3(kick_s * 0.015, 0.0, 0.0), ek)
		_update_tp(delta)
		wall_k = lerpf(wall_k, _wall_block() if alive else 0.0, minf(1.0, delta * 14.0))
		view_gun.position += Vector3(-0.05, -0.03, 0.16) * wall_k
		view_gun.rotation += Vector3(0.35, 1.25, 0.25) * wall_k
		step_off = lerpf(step_off, 0.0, minf(1.0, delta * 12.0))
		cam.v_offset = step_off
		if su != 0.0:
			# pichoq zarbasi: o'ngdan chapga kesib o'tadi
			view_gun.position += Vector3(-0.2 * su, 0.05 * maxf(-su, 0.0) - 0.05 * maxf(su, 0.0), -0.13 * maxf(su, 0.0))
			view_gun.rotation += Vector3(0.45 * maxf(-su, 0.0) - 0.3 * maxf(su, 0.0), 0.9 * su, 0.55 * su)


# qayta o'qlash: chap qo'l magazinni oladi, tashlaydi, yangisini qo'yadi
func _animate_lgun() -> void:
	if view_lgun == null or not is_instance_valid(view_lgun):
		return
	var pos := Vector3.ZERO
	var has_mag := false
	if reload_t > 0.0 and wpn != 3:
		var rp := clampf(1.0 - reload_t / maxf(0.01, float(W[wpn].reload)), 0.0, 1.0)
		var wells := [Vector3(0, -0.1, 0.04), Vector3(0, -0.1, -0.17), Vector3(0, -0.1, -0.16), Vector3.ZERO, Vector3(0, -0.02, -0.08)]
		var well: Vector3 = wells[wpn] - GRIP_L[wpn]
		var low := well + Vector3(-0.1, -0.28, 0.08)
		# [vaqt, holat]
		var keys := [[0.0, Vector3.ZERO], [0.18, well], [0.38, low], [0.52, low], [0.72, well], [0.8, well + Vector3(0, -0.035, 0)], [0.85, well + Vector3(0, 0.015, 0)], [1.0, Vector3.ZERO]]
		for i in keys.size() - 1:
			if rp <= float(keys[i + 1][0]):
				var u := smoothstep(float(keys[i][0]), float(keys[i + 1][0]), rp)
				pos = (keys[i][1] as Vector3).lerp(keys[i + 1][1], u)
				break
		has_mag = (rp > 0.18 and rp < 0.38) or (rp > 0.52 and rp < 0.8)
	view_lgun.position = pos
	if view_mag != null:
		view_mag.visible = has_mag


func show_flash() -> void:
	flash_t = 0.05


# ---------------------------------------------------------------- life
func die(kw := 1, head := false, nade := false, src := Vector3.ZERO) -> void:
	var was_down := downed
	downed = false
	reviver = null
	revive_p = 0.0
	alive = false
	crouched = false
	col.set_deferred("disabled", true)
	velocity = Vector3.ZERO
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), global_position + Vector3(0, -20.0, 0), 1)
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(q)
	death_air = 0.0
	if not floor_hit.is_empty():
		death_air = global_position.y - floor_hit.position.y
		if death_air < 0.08:
			death_air = 0.0
		global_position.y = floor_hit.position.y
		net_pos.y = global_position.y
	_plan_death(kw, head, nade, src)
	if is_local:
		set_zoom(false)
		zoom_k = 0.0
		cam.fov = GameSettings.fov
		view_gun.visible = false
		# kamera ham zarba tomonga yiqiladi
		var fwd := -global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var right := global_transform.basis.x
		var lloc := global_transform.basis.inverse() * death_L
		var df := death_L.dot(fwd)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("cam%d|%d" % [aid, deaths])
		var roll := rng.randf_range(0.3, 0.7) * (1.0 if rng.randf() < 0.5 else -1.0)
		var pitch_t := pitch
		if df < -0.5:
			pitch_t = 1.1
		elif df > 0.5:
			pitch_t = -0.8
		else:
			roll = (1.3 if death_L.dot(right) > 0.0 else -1.3)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.set_trans(Tween.TRANS_QUAD)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(cam, "position", Vector3(lloc.x * death_slide * 0.8, 0.3, lloc.z * death_slide * 0.8), death_dur)
		tw.tween_property(cam, "rotation:z", roll, death_dur)
		tw.tween_property(cam, "rotation:x", pitch_t, death_dur)
	else:
		_begin_death_fall()
		if was_down:
			# allaqachon yotgan edi: yiqilish animatsiyasi o'tkazib yuboriladi
			death_t = death_dur + 0.5


# zarba kuchi va yo'nalishiga qarab yiqilishni rejalashtirish
func _plan_death(kw: int, head: bool, nade: bool, src: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("die%d|%d" % [aid, deaths + 31])
	death_p0 = global_position
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var d := global_position - src
	d.y = 0.0
	if src == Vector3.ZERO or d.length() < 0.2:
		d = -fwd
	d = d.normalized()
	# kuch: [turtki masofasi, sakrash balandligi, yiqilish vaqti]
	var push := 0.45
	var hop := 0.0
	var dur := 0.75
	if nade:
		push = 3.4
		hop = 0.6
		dur = 0.7
	else:
		match kw:
			0:
				push = 0.5
				dur = 0.8
			1:
				push = 0.7
				hop = 0.03
				dur = 0.7
			2:
				push = 0.65
				hop = 0.03
				dur = 0.7
			3:
				push = 0.1
				dur = 0.95
			4:
				push = 2.8
				hop = 0.35
				dur = 0.55
		if head and kw != 4:
			push *= 1.3
	death_nade = nade
	death_strong = push > 1.5
	death_hop = hop
	death_dur = dur
	var twist := rng.randf_range(-1.0, 1.0) * (0.3 if death_strong else (0.5 if (kw == 3 and not nade) else 1.0))
	d = d.rotated(Vector3.UP, twist)
	# devorga yoki bo'shliqqa tushmaydigan yo'nalishni tanlaymiz
	var need := 2.05
	var best_dir := d
	var best_room := -1.0
	for off in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, PI]:
		var dir: Vector3 = d.rotated(Vector3.UP, float(off))
		var room := _fall_room(dir)
		if room > best_room:
			best_room = room
			best_dir = dir
		if room >= need:
			break
	death_L = best_dir
	death_slide = clampf(minf(push, best_room - need), 0.0, push)
	death_axis = Vector3.UP.cross(death_L).normalized()
	death_gy0 = death_p0.y
	death_gy1 = death_p0.y
	var end := death_p0 + death_L * death_slide
	var g := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(end + Vector3(0, 1.0, 0), end + Vector3(0, -3.0, 0), 1))
	if not g.is_empty():
		death_gy1 = g.position.y
	# bosh tomondagi yer balandligi: tana qiyalikka mos yotadi
	death_slope = 0.0
	var hend := end + death_L * 1.7
	var hg := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(hend + Vector3(0, 1.0, 0), hend + Vector3(0, -3.0, 0), 1))
	if not hg.is_empty():
		death_slope = clampf(atan2(hg.position.y - death_gy1, 1.7), -0.5, 0.5)
	# a'zolarning har xil holati
	var sgn := 1.0 if rng.randf() < 0.5 else -1.0
	for i in 2:
		death_leg_x[i] = rng.randf_range(-0.35, 0.5)
		death_leg_z[i] = (-1.0 if i == 0 else 1.0) * rng.randf_range(0.08, 0.4)
		death_knee[i] = rng.randf_range(-1.1, -0.1)
	death_upper_y = rng.randf_range(-0.3, 0.3)
	death_upper_z = rng.randf_range(-0.15, 0.15)
	death_head_t = Vector3(rng.randf_range(-0.5, 0.6), rng.randf_range(-0.4, 0.4), sgn * rng.randf_range(0.1, 0.35))
	# qurol tepaga emas, pastga tushadi
	death_gp_t = Vector3(rng.randf_range(-0.95, -0.35), rng.randf_range(-0.4, 0.4), rng.randf_range(-0.3, 0.3))
	death_gun_rot = Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(-PI, PI), rng.randf_range(-1.2, 1.2))
	if nade:
		# boshi orqaga tashlanadi, oyoqlari ochiladi
		death_head_t = Vector3(rng.randf_range(0.3, 0.6), rng.randf_range(-0.3, 0.3), sgn * 0.2)
		for i in 2:
			death_leg_x[i] = rng.randf_range(-0.6, 0.7)
			death_knee[i] = rng.randf_range(-1.3, -0.2)


# berilgan yo'nalishda tanani yotqizish uchun joy qancha (devor, bo'shliq)
func _fall_room(dir: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var side := dir.cross(Vector3.UP).normalized()
	var room := 6.0
	for h in [0.35, 1.1]:
		for so in [-0.3, 0.0, 0.3]:
			var from: Vector3 = death_p0 + Vector3(0, float(h), 0) + side * float(so)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 6.0, 1))
			if not hit.is_empty():
				room = minf(room, from.distance_to(hit.position))
	var hp_pos := death_p0 + dir * 1.5 + Vector3(0, 1.0, 0)
	var g := space.intersect_ray(PhysicsRayQueryParameters3D.create(hp_pos, hp_pos + Vector3(0, -3.0, 0), 1))
	if g.is_empty() or absf(g.position.y - death_p0.y) > 0.4:
		room = minf(room, 0.5)
	return room


func _begin_death_fall() -> void:
	death_t = 0.0
	death_scale = model.scale
	var gt := model.global_transform
	model.top_level = true
	model.global_transform = gt
	death_basis0 = Basis(Vector3.UP, rotation.y)
	death_df = death_L.dot(-death_basis0.z)
	death_init.clear()
	for p in _death_parts():
		death_init.append((p as Node3D).rotation)
	var up0: Node3D = model.get_meta("upper")
	death_upper_z0 = up0.rotation.z
	death_upper_py0 = up0.position.y
	if death_nade:
		_heart_pose()


# granatadan o'lganda: qurol tushadi, chap qo'l yurakda, o'ng qo'l yonga tashlanadi
func _heart_pose() -> void:
	death_nade_pose = true
	var gp: Node3D = model.get_meta("gp")
	var holder: Node3D = model.get_meta("holder")
	var old_arms := gp.get_node_or_null("arms")
	if old_arms != null:
		old_arms.visible = false
	if holder.get_child_count() > 0 and get_parent() != null:
		var g: Node3D = holder.get_child(0)
		var gt := g.global_transform
		holder.remove_child(g)
		get_parent().add_child(g)
		g.global_transform = gt
		dropped_gun = g
		var end := gt.origin + death_L * (death_slide * 0.6 + 0.4)
		var gy := death_gy1
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(end + Vector3(0, 1.5, 0), end + Vector3(0, -3.0, 0), 1))
		if not hit.is_empty():
			gy = hit.position.y
		var tw := g.create_tween()
		tw.set_parallel(true)
		tw.tween_property(g, "global_position", Vector3(end.x, gy + 0.08, end.z), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(g, "rotation", death_gun_rot, 0.6)
	var upper: Node3D = model.get_meta("upper")
	var da := Node3D.new()
	da.name = "death_arms"
	upper.add_child(da)
	death_arms = da
	var cloth := _mat(tcol(team).darkened(0.25), false, 0.8)
	var glove := _mat(Color(0.07, 0.07, 0.08), false, 0.9)
	# chap qo'l yurak ustida
	var shl := Vector3(-0.25, 1.43, 0.0)
	var elb := Vector3(-0.34, 1.2, -0.1)
	var wl := Vector3(-0.1, 1.32, -0.205)
	_ball(da, 0.08, shl, cloth)
	_limb(da, shl, elb, 0.064, cloth)
	_ball(da, 0.06, elb, cloth)
	_sleeve(da, elb, wl, 0.046, cloth, glove)
	_box(da, Vector3(0.1, 0.09, 0.03), wl + Vector3(0.03, 0.0, -0.012), glove)
	# o'ng qo'l yon tomonga tashlangan
	var shr := Vector3(0.25, 1.43, 0.0)
	var elr := Vector3(0.45, 1.36, 0.1)
	var wr := Vector3(0.66, 1.2, 0.3)
	_ball(da, 0.08, shr, cloth)
	_limb(da, shr, elr, 0.064, cloth)
	_ball(da, 0.06, elr, cloth)
	_sleeve(da, elr, wr, 0.046, cloth, glove)
	_ball(da, 0.05, wr + Vector3(0.03, -0.02, 0.03), glove)


# modelning eng past nuqtasi (burilgan holatda) — yerga kirib ketmasligi uchun
func _low_y(n: Node, xf: Transform3D) -> float:
	var m := INF
	for c in n.get_children():
		if c is Node3D:
			if not c.visible:
				continue
			var t: Transform3D = xf * c.transform
			if c is MeshInstance3D and c.mesh != null:
				var bb: AABB = t * c.mesh.get_aabb()
				m = minf(m, bb.position.y)
			m = minf(m, _low_y(c, t))
	return m


func _death_parts() -> Array:
	var legs: Array = model.get_meta("legs")
	var knees: Array = model.get_meta("knees")
	return [legs[0], legs[1], knees[0], knees[1], model.get_meta("head"), model.get_meta("gp")]


func _death_targets() -> Array:
	return [
		Vector3(death_leg_x[0], 0.0, death_leg_z[0]),
		Vector3(death_leg_x[1], 0.0, death_leg_z[1]),
		Vector3(death_knee[0], 0.0, 0.0),
		Vector3(death_knee[1], 0.0, 0.0),
		death_head_t,
		death_gp_t,
	]


func _death_anim(delta: float) -> void:
	moving = false
	if tag != null:
		tag.visible = false
	if third_flash:
		third_flash.visible = false
	if death_t < 0.0 or is_local:
		return
	if death_t >= death_dur + 0.7:
		return
	death_t += delta
	var t := death_t
	var u := clampf(t / death_dur, 0.0, 1.0)
	var bt := maxf(0.0, t - death_dur)
	# yiqilish: avval tizzalar bukiladi, keyin tana ogirlik ostida tezlashib yiqiladi
	# (kuchli zarbada esa darrov uloqtiriladi)
	var f: float
	if death_strong:
		f = 1.0 - pow(1.0 - u, 2.2)
	else:
		f = pow(clampf((u - 0.1) / 0.9, 0.0, 1.0), 1.7)
	var ang := (PI * 0.5 - death_slope) * f
	# yerga urilgach tana ozgina sakrab tushadi
	var jig := exp(-6.0 * bt) * sin(22.0 * bt)
	if bt > 0.0:
		ang -= absf(sin(14.0 * bt)) * exp(-7.0 * bt) * (0.16 if death_strong else 0.1)
	var pk := 1.0 - exp(-t * 7.0)
	var parts := _death_parts()
	var targets := _death_targets()
	# yiqilayotganda qo'l-oyoqlar silkinadi, yerga urilganda tebranib to'xtaydi
	var flail := (1.0 - u) * (1.0 if death_strong else 0.6)
	for i in parts.size():
		var p: Node3D = parts[i]
		var r: Vector3 = (death_init[i] as Vector3).lerp(targets[i], pk)
		if i < 2:
			r.x += sin(t * 15.0 + float(i) * 2.4) * 0.32 * flail + jig * 0.18 * (1.0 if i == 0 else -1.0)
		elif i < 4:
			r.x -= absf(jig) * 0.22
		elif i == 4:
			r.x += jig * 0.3
			r.z += sin(t * 11.0) * 0.1 * flail
		else:
			r.x += jig * 0.22
			r.z += sin(t * 13.0 + 1.0) * 0.3 * flail
		p.rotation = r
	# bel egilishi: oldinga yiqilsa oldinga, orqaga yiqilsa orqaga buklanadi
	var bend := -death_df * 0.55 * sin(PI * u) + jig * 0.07
	var ub := Basis.from_euler(Vector3(bend, lerpf(0.0, death_upper_y, pk), lerpf(death_upper_z0, death_upper_z, pk)))
	var hip := Vector3(0.0, 0.97, 0.0)
	var upper: Node3D = model.get_meta("upper")
	upper.transform = Transform3D(ub, Vector3(0.0, lerpf(death_upper_py0, 0.0, pk), 0.0) + hip - ub * hip)
	var bas := Basis(death_axis, ang) * death_basis0 * Basis.from_scale(death_scale)
	var low := _low_y(model, Transform3D(bas, Vector3.ZERO))
	# eng past nuqta doim yerga tegib turadi (oyoqlar bukilsa tana pastga tushadi)
	var lift := -low + 0.012
	var s := 1.0 - pow(1.0 - u, 2.5)
	var pos := death_p0 + death_L * death_slide * s
	pos.y = lerpf(death_gy0, death_gy1, s) + lift + death_hop * 4.0 * u * (1.0 - u)
	# havoda o'lgan bo'lsa tana yerga qadar tushadi
	pos.y += maxf(0.0, death_air - 0.5 * GRAV * t * t)
	model.global_transform = Transform3D(bas, pos)


# ---------------------------------------------------------------- battle royale: tushish va yotib qolish
func enter_plane() -> void:
	drop_state = DROP_PLANE
	drop_delay = randf_range(0.2, 1.6)
	col.set_deferred("disabled", true)
	velocity = Vector3.ZERO
	var dd: Vector3 = game.plane_dir
	yaw = atan2(-dd.x, -dd.z)
	rotation.y = yaw
	net_yaw = yaw
	pitch = -0.4 if is_local else 0.0
	model.visible = false
	_drop_plane_follow()


# samolyot ostida turamiz (kamera pastga qaraydi, botlar ko'rinmaydi)
func _drop_plane_follow() -> void:
	global_position = game.plane_pos + Vector3(0, -5.0, 0)
	velocity = Vector3.ZERO
	net_pos = global_position
	prev_pos = global_position


func _leave_plane() -> void:
	if drop_state != DROP_PLANE:
		return
	drop_state = DROP_FALL
	col.set_deferred("disabled", false)
	var dd: Vector3 = game.plane_dir
	velocity = dd * PLANE_SPEED * 0.6 + Vector3(0, -3.0, 0)
	if not is_local:
		model.visible = true


func _open_chute() -> void:
	if drop_state != DROP_FALL:
		return
	drop_state = DROP_CHUTE
	_build_chute()


func _land() -> void:
	drop_state = DROP_NONE
	if chute != null and is_instance_valid(chute):
		chute.queue_free()
	chute = null
	velocity = Vector3.ZERO
	inv_t = 1.0
	if is_local:
		game.hud.show_banner("TUSHDINGIZ!", 1.2)


func _build_chute() -> void:
	if chute != null:
		return
	chute = Node3D.new()
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color.from_hsv(float(squad) / 10.0, 0.75, 1.0)
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 2.3
	sm.height = 2.3
	sm.is_hemisphere = true
	sm.radial_segments = 16
	sm.rings = 6
	dome.mesh = sm
	dome.material_override = cmat
	dome.position = Vector3(0, 3.6, 0)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chute.add_child(dome)
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.9, 0.9, 0.9)
	for i in 4:
		var ang := float(i) / 4.0 * TAU + 0.78
		var top := Vector3(cos(ang) * 2.2, 3.6, sin(ang) * 2.2)
		var bot := Vector3(cos(ang) * 0.18, 1.5, sin(ang) * 0.18)
		chute.add_child(_chute_line(top, bot, lmat))
	add_child(chute)


func _chute_line(a: Vector3, b: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.012
	cm.bottom_radius = 0.012
	cm.height = a.distance_to(b)
	cm.radial_segments = 4
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = (a + b) * 0.5
	mi.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# havoda uchish: dir = gorizontal yo'nalish (0..1), open_now = parashutni hozir ochish
func _drop_fly(delta: float, dir: Vector3, open_now: bool) -> void:
	var fall := drop_state == DROP_FALL
	var hs: float = FALL_H if fall else CHUTE_H
	var k := minf(1.0, delta * 2.5)
	velocity.x = lerpf(velocity.x, dir.x * hs, k)
	velocity.z = lerpf(velocity.z, dir.z * hs, k)
	var vt: float = FALL_V if fall else CHUTE_V
	velocity.y = move_toward(velocity.y, -vt, (45.0 if fall else 30.0) * delta)
	move_and_slide()
	if is_on_floor():
		_land()
	elif fall and (open_now or global_position.y <= CHUTE_Y):
		_open_chute()


func _drop_local(delta: float) -> void:
	var hud = game.hud
	hud.fire_edge = false
	var mv: Vector2 = hud.move_vec
	if Input.is_key_pressed(KEY_W): mv.y += 1.0
	if Input.is_key_pressed(KEY_S): mv.y -= 1.0
	if Input.is_key_pressed(KEY_D): mv.x += 1.0
	if Input.is_key_pressed(KEY_A): mv.x -= 1.0
	mv = mv.limit_length(1.0)
	var jh: bool = hud.jump_held or Input.is_key_pressed(KEY_SPACE)
	var jp := jh and not _jump_prev
	_jump_prev = jh
	if drop_state == DROP_PLANE:
		_drop_plane_follow()
		if jp and not game.frozen:
			_leave_plane()
		return
	var dir := global_transform.basis.x * mv.x - global_transform.basis.z * mv.y
	_drop_fly(delta, dir, jp)


func _drop_ai(delta: float) -> void:
	if drop_state == DROP_PLANE:
		_drop_plane_follow()
		if not game.frozen and game.bot_should_jump(self, delta):
			_leave_plane()
		return
	var to: Vector3 = game.drop_goal(self) - global_position
	to.y = 0.0
	var dist := to.length()
	var dir := Vector3.ZERO
	if dist > 0.5:
		dir = to / dist * clampf(dist / 10.0, 0.0, 1.0)
		yaw = lerp_angle(yaw, atan2(-to.x, -to.z), minf(1.0, delta * 3.0))
		rotation.y = yaw
	_drop_fly(delta, dir, false)


func _downed_local(delta: float) -> void:
	var hud = game.hud
	hud.fire_edge = false
	velocity.y -= GRAV * delta
	var mv: Vector2 = hud.move_vec
	if Input.is_key_pressed(KEY_W): mv.y += 1.0
	if Input.is_key_pressed(KEY_S): mv.y -= 1.0
	if Input.is_key_pressed(KEY_D): mv.x += 1.0
	if Input.is_key_pressed(KEY_A): mv.x -= 1.0
	mv = mv.limit_length(1.0)
	var dir := global_transform.basis.x * mv.x - global_transform.basis.z * mv.y
	velocity.x = dir.x * CRAWL_SPEED
	velocity.z = dir.z * CRAWL_SPEED
	_move_step(delta)


# yiqilish: o'lmaydi, yotib qoladi. Do'sti kelib ko'tarishi mumkin
func go_down() -> void:
	downed = true
	down_hp = DOWN_HP
	hp = 0
	revive_p = 0.0
	bleed_t = 1.0
	crouched = false
	reload_t = 0.0
	velocity = Vector3.ZERO
	if is_local:
		set_zoom(false)
		zoom_k = 0.0
		cam.fov = GameSettings.fov
		view_gun.visible = false
	if tag != null:
		tag.text = display_name + "  (YORDAM!)"
	if ai_on:
		ai_target = null
		ai_vis = false


func stand_up() -> void:
	downed = false
	hp = maxi(1, int(round(float(max_hp) * 0.4)))
	revive_p = 0.0
	reviver = null
	inv_t = 1.5
	if tag != null:
		tag.text = display_name


# yotgan / sakrab tushayotgan holatda model vaziyati (silliq o'tadi)
func _pose_override(delta: float) -> void:
	var rx := 0.0
	var py := 0.0
	var pz := 0.0
	if downed:
		rx = -1.45
		py = 0.25
		pz = 0.9
	elif drop_state == DROP_FALL:
		rx = -1.3
		py = 0.4
		pz = 0.5
	var active := rx != 0.0
	if not active and not _pose_on:
		return
	var k := minf(1.0, delta * 10.0)
	model.rotation.x = lerpf(model.rotation.x, rx, k)
	model.position = model.position.lerp(Vector3(0.0, py, pz), k)
	_pose_on = active or absf(model.rotation.x) > 0.01 or model.position.length() > 0.01
	if not _pose_on:
		model.rotation.x = 0.0
		model.position = Vector3.ZERO


func respawn(pos: Vector3, yw: float) -> void:
	alive = true
	hp = max_hp
	inv_t = 2.0
	reload_t = 0.0
	nades = NADES_PER_LIFE
	ammo = [int(W[0].mag), int(W[1].mag), int(W[2].mag), int(W[3].mag), int(W[4].mag)]
	global_position = pos
	velocity = Vector3.ZERO
	net_pos = pos
	prev_pos = pos
	yaw = yw
	net_yaw = yw
	pitch = 0.0
	rotation.y = yw
	col.set_deferred("disabled", false)
	death_t = -1.0
	model.top_level = false
	model.rotation = Vector3.ZERO
	model.position = Vector3.ZERO
	if death_nade_pose:
		death_nade_pose = false
		if death_arms != null and is_instance_valid(death_arms):
			death_arms.queue_free()
		death_arms = null
		if dropped_gun != null and is_instance_valid(dropped_gun):
			dropped_gun.queue_free()
		dropped_gun = null
		_set_model_weapon()
	var up_n: Node3D = model.get_meta("upper")
	up_n.transform = Transform3D.IDENTITY
	(model.get_meta("head") as Node3D).rotation = Vector3.ZERO
	for lg in model.get_meta("legs"):
		lg.rotation = Vector3.ZERO
	for kn in model.get_meta("knees"):
		kn.rotation = Vector3.ZERO
	crouched = false
	net_crouch = false
	crouch_k = 0.0
	_cap_h = 1.8
	swing_t = 0.0
	(col.shape as CapsuleShape3D).height = 1.8
	col.position.y = 0.9
	model.scale = Vector3.ONE * float(CHARS[char_id].scale)
	if is_local:
		cam.position = Vector3(0, 1.62, 0)
		cam.rotation = Vector3.ZERO
		view_gun.visible = true
	if ai_on:
		ai_target = null
		ai_vis = false


# ---------------------------------------------------------------- AI
# Battle royale da faqat boshqa jamoa (squad) dushman; do'stlarga zarar tegmaydi
func is_enemy(o: Actor) -> bool:
	if o == self:
		return false
	if game.mode == "br":
		return o.squad != squad
	return o.team != team


static func _adiff(a: float, b: float) -> float:
	return wrapf(b - a + PI, 0.0, TAU) - PI


# bot qiyinligi: [oson, o'rta, qiyin]
const AI_REACT_MIN := [0.6, 0.55, 0.42]
const AI_REACT_MAX := [1.1, 1.0, 0.8]
const AI_ERR_BASE := [0.03, 0.026, 0.019]
const AI_ERR_DIST := [0.0024, 0.002, 0.0015]
const AI_FIRE_AUTO := [3.2, 2.8, 2.3]
const AI_FIRE_OTHER := [2.4, 2.1, 1.8]
const AI_DMG := [0.35, 0.43, 0.54]
const AI_HP := [0.55, 0.66, 0.8]
const AI_STRAFE := [0.0, 0.25, 0.4]  # yonga siljish ehtimoli
const AI_TURN := [4.0, 4.6, 5.5]


func _ai(delta: float) -> void:
	if not alive:
		velocity = Vector3.ZERO
		return
	if drop_state != DROP_NONE:
		_drop_ai(delta)
		return
	if downed:
		# yotgan bot: joyida yotadi, do'sti ko'tarishini kutadi
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y -= GRAV * delta
		move_and_slide()
		return
	velocity.y -= GRAV * delta
	if not alive or game.frozen:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	ai_think_t -= delta
	if ai_think_t <= 0.0:
		ai_think_t = 0.35 if game.mode == "br" else 0.2
		_ai_pick_target()
		if game.mode == "br":
			ai_mate = game.br_downed_mate(self)
	ai_strafe_t -= delta
	if ai_strafe_t <= 0.0:
		# botlar asosan joyida turib otadi, ba'zan sekin yonga siljiydi
		var moving_side := ai_strafe == 0.0 and randf() < float(AI_STRAFE[GameSettings.bot_level])
		if moving_side:
			ai_strafe = 1.0 if randf() < 0.5 else -1.0
			ai_strafe_t = randf_range(0.4, 0.8)
		else:
			ai_strafe = 0.0
			ai_strafe_t = randf_range(1.8, 3.5)
	var move_dir := Vector3.ZERO
	var cd: Dictionary = CHARS[char_id]
	var spd: float = float(cd.speed) * 0.85
	# battle royale: zonadan tashqarida bo'lsa markazga qarab yuguradi
	var zone_goal := Vector3.ZERO
	var out_zone := false
	if game.mode == "br":
		var zc: Vector2 = game.zone_c
		if Vector2(global_position.x, global_position.z).distance_to(zc) > float(game.zone_r) - 2.0:
			out_zone = true
			zone_goal = Vector3(zc.x, global_position.y, zc.y)
	var want_yaw := yaw
	var turn_speed := 3.5
	if ai_target != null and is_instance_valid(ai_target) and ai_target.alive:
		turn_speed = float(AI_TURN[GameSettings.bot_level])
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
			pref = 15.0
		elif wpn == 0:
			pref = 8.0
		if dist > pref + 3.0:
			move_dir = fwd
		elif dist < pref - 4.0:
			move_dir = -fwd * 0.7
		move_dir += right * ai_strafe
		if out_zone:
			move_dir = (zone_goal - global_position).normalized()
		pitch = lerpf(pitch, atan2(to.y, maxf(dist, 0.1)), minf(1.0, delta * 8.0))
		ai_react -= delta
		var err := absf(_adiff(yaw, want_yaw))
		if ai_vis and ai_react <= 0.0 and err < 0.12:
			_ai_shoot(ep, tp, dist)
	else:
		var to2 := ai_wp - global_position
		if out_zone:
			to2 = zone_goal - global_position
		to2.y = 0.0
		if out_zone:
			move_dir = to2.normalized()
			want_yaw = atan2(-to2.x, -to2.z)
		elif ai_mate != null and is_instance_valid(ai_mate) and ai_mate.alive and ai_mate.downed:
			# yiqilgan do'stni ko'tarishga boradi
			var to3 := ai_mate.global_position - global_position
			to3.y = 0.0
			want_yaw = atan2(-to3.x, -to3.z)
			if to3.length() > 1.5:
				move_dir = to3.normalized()
		elif ai_wp == Vector3.ZERO or to2.length() < 2.5:
			ai_wp = game.random_waypoint(team, global_position, squad)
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
				ai_wp = game.random_waypoint(team, global_position, squad)
				ai_turn = randf_range(1.0, 2.2) * (1.0 if randf() < 0.5 else -1.0)
				ai_turn_t = 0.8
			ai_last_pos = global_position
	if ai_vis and ai_strafe != 0.0:
		spd *= 0.55
	velocity.x = move_dir.x * spd
	velocity.z = move_dir.z * spd
	_move_step(delta)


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
		if not is_enemy(a) or not a.alive or a.drop_state != DROP_NONE:
			continue
		var d := eye.distance_to(a.global_position)
		if d < bd and d < 60.0 and game.los(eye, a.global_position + Vector3(0, 1.2, 0)):
			bd = d
			best = a
	ai_vis = best != null
	if best != null:
		if best != ai_target:
			ai_react = randf_range(float(AI_REACT_MIN[GameSettings.bot_level]), float(AI_REACT_MAX[GameSettings.bot_level]))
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
	var lv := GameSettings.bot_level
	var mult: float = float(AI_FIRE_AUTO[lv]) if (wpn == 1 or wpn == 2) else float(AI_FIRE_OTHER[lv])
	fire_cd = float(w.rate) * mult + randf() * 0.15
	var err: float = float(AI_ERR_BASE[lv]) + dist * float(AI_ERR_DIST[lv])
	var d := (tp - ep).normalized()
	var right := d.cross(Vector3.UP).normalized()
	var up := right.cross(d).normalized()
	d = (d + right * randf_range(-1.0, 1.0) * err + up * randf_range(-1.0, 1.0) * err).normalized()
	flash_t = 0.05
	game.shoot_ray(self, ep, d, w, float(AI_DMG[lv]))


static var _faces := {}
static var _face_mat: StandardMaterial3D


# Butun bosh bitta meshda (vertex rang) - kuchsiz telefonda 1 ta draw call
static func _build_face(head: Node3D, cid: int, tm: int, skin: Color) -> void:
	var key := cid * 10 + tm
	if not _faces.has(key):
		var hair := Color(0.1, 0.07, 0.05) if cid == 0 else Color(0.3, 0.17, 0.08)
		var white := Color(0.96, 0.96, 0.94)
		var iris := Color(0.12, 0.07, 0.04) if cid == 0 else Color(0.12, 0.25, 0.3)
		var lip := Color(0.6, 0.28, 0.26)
		var shade := skin.darkened(0.12)
		var team := tcol(tm)
		# [radius, joy, o'lcham, rang, yarim shar]
		var parts: Array = [
			[0.14, Vector3.ZERO, Vector3(1, 1.12, 1), skin, false],
			[0.075, Vector3(0, -1.6, 0) * 0.075, Vector3(1.05, 0.7, 1.1), skin, false],
			[0.022, Vector3(0, -0.022, -0.14), Vector3(0.85, 1.4, 1.1), shade, false],
			[0.035, Vector3(0, -0.072, -0.122), Vector3(1.2, 0.28, 0.5), lip, false],
			[0.147, Vector3(0, -0.012, 0.022), Vector3(1, 1.05, 0.95), hair, false],
		]
		# orqa soch yuzni yopmasligi uchun orqaga suriladi
		parts[4][1] = Vector3(0, 0.012, 0.028)
		for x in [-1.0, 1.0]:
			parts.append([0.024, Vector3(x * 0.05, 0.012, -0.128), Vector3(1.15, 0.75, 0.6), white, false])
			parts.append([0.012, Vector3(x * 0.048, 0.012, -0.142), Vector3(1, 1, 0.5), iris, false])
			parts.append([0.03, Vector3(x * 0.052, 0.045, -0.134), Vector3(1.25, 0.25, 0.45), hair, false])
			parts.append([0.033, Vector3(x * 0.14, -0.005, 0.0), Vector3(0.5, 1.2, 0.9), shade, false])
		if cid == 0:
			# harbiy kaska, jamoa rangidagi tasma bilan
			parts.append([0.168, Vector3(0, 0.062, 0.008), Vector3(1, 0.95, 1.05), Color(0.27, 0.31, 0.18), true])
			parts.append([0.172, Vector3(0, 0.068, 0.008), Vector3(1, 0.2, 1.05), team, false])
		else:
			# kepka
			parts.append([0.153, Vector3(0, 0.068, 0.004), Vector3(1, 0.85, 1), team, true])
			parts.append([0.07, Vector3(0, 0.075, -0.155), Vector3(1.3, 0.12, 1), team.darkened(0.3), false])
		_faces[key] = _color_mesh(parts)
	if _face_mat == null:
		_face_mat = StandardMaterial3D.new()
		_face_mat.vertex_color_use_as_albedo = true
		_face_mat.vertex_color_is_srgb = true
		_face_mat.roughness = 0.9
		_face_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = _faces[key]
	mi.material_override = _face_mat
	mi.scale = Vector3.ONE * 1.08
	head.add_child(mi)


static func _color_mesh(parts: Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for p in parts:
		var sm := SphereMesh.new()
		sm.radius = p[0]
		sm.is_hemisphere = p[4]
		sm.height = sm.radius if sm.is_hemisphere else sm.radius * 2.0
		var big: bool = sm.radius > 0.06
		sm.radial_segments = 16 if big else 8
		sm.rings = 8 if big else 4
		var a: Array = sm.get_mesh_arrays()
		var pos: Vector3 = p[1]
		var sc: Vector3 = p[2]
		var col: Color = p[3]
		var base := verts.size()
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for k in v.size():
			verts.append(v[k] * sc + pos)
			norms.append((n[k] / sc).normalized())
			cols.append(col)
		var ind: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in ind:
			idx.append(base + t)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return am


# ---------------------------------------------------------------- optimizatsiya
static var _vc_mat: StandardMaterial3D


# Bitta bo'g'imdagi mayda bo'laklarni bitta meshga birlashtiradi (draw call juda kamayadi).
# Bo'g'imlar (oyoq, bosh, qo'l) alohida qoladi, shuning uchun animatsiya o'zgarmaydi.
static func _bake(n: Node) -> void:
	var groups := {}
	var old: Array = []
	for c in n.get_children():
		if c.is_queued_for_deletion():
			continue
		var mi := c as MeshInstance3D
		if mi == null or not mi.visible or mi.get_child_count() > 0 or not (mi.mesh is PrimitiveMesh):
			_bake(c)
			continue
		var m := mi.material_override as StandardMaterial3D
		if m == null or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var plain := m.albedo_texture == null and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and not m.emission_enabled
		var mat: Material = _vertex_mat() if plain else m
		if not groups.has(mat):
			groups[mat] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
		var g: Array = groups[mat]
		var src: Array = (mi.mesh as PrimitiveMesh).get_mesh_arrays()
		var v: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
		var nr: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
		var ind: PackedInt32Array = src[Mesh.ARRAY_INDEX]
		var verts: PackedVector3Array = g[0]
		var norms: PackedVector3Array = g[1]
		var cols: PackedColorArray = g[2]
		var idx: PackedInt32Array = g[3]
		var base := verts.size()
		var xf := mi.transform
		var nb := xf.basis.inverse().transposed()
		for k in v.size():
			verts.append(xf * v[k])
			norms.append((nb * nr[k]).normalized())
			cols.append(m.albedo_color)
		for t in ind:
			idx.append(base + t)
		# Packed massivlar nusxalanishi mumkin, qaytarib yozamiz
		g[0] = verts
		g[1] = norms
		g[2] = cols
		g[3] = idx
		old.append(mi)
	for mi in old:
		n.remove_child(mi)
		mi.free()
	for mat in groups:
		var g: Array = groups[mat]
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g[0]
		arr[Mesh.ARRAY_NORMAL] = g[1]
		arr[Mesh.ARRAY_COLOR] = g[2]
		arr[Mesh.ARRAY_INDEX] = g[3]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var out := MeshInstance3D.new()
		out.mesh = am
		out.material_override = mat
		n.add_child(out)


static func _vertex_mat() -> StandardMaterial3D:
	if _vc_mat == null:
		_vc_mat = StandardMaterial3D.new()
		_vc_mat.vertex_color_use_as_albedo = true
		_vc_mat.vertex_color_is_srgb = true
		_vc_mat.roughness = 0.8
		_vc_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
		_vc_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return _vc_mat


# ---------------------------------------------------------------- uchinchi shaxs (yelka ortidan)
const TP_OFFSET := Vector3(0.6, 0.18, 2.3)
var tcam: Camera3D
var tp_on := false
var tp_k := 1.0  # kamera masofasi ulushi: devor oldida kamayadi


func view_cam() -> Camera3D:
	return tcam if tp_on else cam


func _update_tp(delta: float) -> void:
	# nishonga olganda birinchi shaxsga o'tadi (CoD kabi)
	var want := GameSettings.third_person and alive and not zoomed and zoom_k < 0.01
	if want != tp_on:
		tp_on = want
		tp_k = 1.0
		view_cam().current = true
	model.visible = tp_on and drop_state != DROP_PLANE
	if not tp_on:
		return
	view_gun.visible = false
	# shar bilan tekshiramiz: kamera devorga kirmaydi
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.22
	q.shape = ball
	q.transform = Transform3D(Basis(), cam.global_position)
	q.motion = cam.global_transform.basis * TP_OFFSET
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var safe: float = get_world_3d().direct_space_state.cast_motion(q)[0]
	# devorga yaqinlashganda darhol, uzoqlashganda silliq
	tp_k = safe if safe < tp_k else lerpf(tp_k, safe, minf(1.0, delta * 6.0))
	tcam.position = TP_OFFSET * tp_k
	tcam.fov = GameSettings.fov
	tcam.h_offset = cam.h_offset
	tcam.v_offset = cam.v_offset


# o'q ekran markazidagi nuqtaga uchadi (uchinchi shaxsda ham aniq)
func aim_dir() -> Vector3:
	var fwd := -cam.global_transform.basis.z
	if not tp_on:
		return fwd
	var from := tcam.global_position
	# kamera bilan bosh orasidagi narsalarni hisobga olmaslik uchun oldinroqdan boshlanadi
	from += fwd * maxf(0.0, (cam.global_position - from).dot(fwd) + 0.5)
	var to := from + fwd * 150.0
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 3, [get_rid()]))
	var hit: Vector3 = to if r.is_empty() else r.position
	return (hit - cam.global_position).normalized()
