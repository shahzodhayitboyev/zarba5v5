class_name Icons
extends RefCounted

# Vektor (SVG) ikonkalar. Ishga tushganda teksturaga aylantiriladi, import kerak emas.


const BTN := {
	"view": '<circle cx="50" cy="35" r="12" fill="#fff"/><path fill="#fff" d="M29 76c0-17 9-25 21-25s21 8 21 25z"/><g fill="none" stroke="#ffcc59" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"><path d="M10 45C13 22 30 9 50 9s31 8 37 22M89 14l-2 18-17-3M90 57C87 79 70 92 50 92s-31-8-37-22M11 87l2-18 17 3"/></g>',
	"fire": '<g fill="#ffcc59"><path d="M14 46h18v34H14zM41 40h18v40H41zM68 46h18v34H68z"/></g><path fill="#fff" d="M14 42c0-12 4-20 9-24 5 4 9 12 9 24zM41 36c0-12 4-22 9-28 5 6 9 16 9 28zM68 42c0-12 4-20 9-24 5 4 9 12 9 24zM12 84h22v7H12zM39 84h22v7H39zM66 84h22v7H66z"/>',
	"jump": '<circle fill="#fff" cx="53" cy="17" r="10"/><g fill="none" stroke="#fff" stroke-width="9" stroke-linecap="round" stroke-linejoin="round"><path d="M49 34L44 56M49 35L33 30 24 12M50 35L67 36 80 18M44 56L63 58 60 76M44 56L32 70 14 68"/></g><g fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round"><path d="M40 78v12M52 82v13M28 82v8"/></g>',
	"crouch": '<circle fill="#fff" cx="58" cy="20" r="10"/><g fill="none" stroke="#fff" stroke-width="10" stroke-linecap="round" stroke-linejoin="round"><path d="M50 37L36 59l28 3-6 24h14M36 59L26 84H12M52 40l12 12 18-3"/></g>',
	"reload": '<g fill="none" stroke="#fff" stroke-width="8" stroke-linecap="round"><path d="M17 43A34 34 0 0 1 77 28M83 57A34 34 0 0 1 23 72"/></g><path fill="#fff" d="M87 14v27H60zM13 86V59h27zM42 45c0-9 4-15 8-18 4 3 8 9 8 18zM42 48h16v18H42zM40 68h20v6H40z"/>',
	"nade": '<ellipse fill="#8cb859" cx="47" cy="63" rx="27" ry="31"/><g stroke="#000" stroke-opacity="0.3" stroke-width="3" fill="none"><path d="M21 54h52M21 73h52M37 34v58M57 34v58"/></g><path fill="#fff" d="M35 21h25v13H35zM55 16l14 2c9 8 13 20 13 36l-8 1c-1-14-4-23-11-29l-8-2z"/><circle cx="28" cy="20" r="10" fill="none" stroke="#fff" stroke-width="5"/>',
	"mark": '<path fill="#fff" d="M50 5C31 5 18 19 18 37c0 22 32 57 32 57s32-35 32-57C82 19 69 5 50 5z"/><circle fill="#e64033" cx="50" cy="36" r="13"/>',
	"scope": '<g fill="none" stroke="#fff" stroke-width="7"><circle cx="50" cy="50" r="34"/><path d="M50 4v30M50 66v30M4 50h30M66 50h30"/></g><circle fill="#fff" cx="50" cy="50" r="5"/>',
	"settings": '<path fill="#fff" fill-rule="evenodd" d="M42 6h16l2 12 8 3 10-7 11 11-7 10 3 8 12 2v16l-12 2-3 8 7 10-11 11-10-7-8 3-2 12H42l-2-12-8-3-10 7-11-11 7-10-3-8-12-2V45l12-2 3-8-7-10 11-11 10 7 8-3zM50 34a16 16 0 1 0 0.1 0z"/>',
	"menu": '<g fill="none" stroke="#fff" stroke-width="10" stroke-linecap="round" stroke-linejoin="round"><path d="M42 14H18v72h24M40 50h44M66 30l20 20-20 20"/></g>',
}

# miltiq o'ngga qaragan, 240x100
const WPN := [
	# Glock-17
	'<path fill="#fff" d="M62 20h120l4 4v18h-6v6h-52l-4 6c-2 12-8 16-20 16h-8l-4 22-4 4H62l-3-5 11-43-10-6v-6l6-4zM96 52l-4 13h9c8 0 12-3 13-13z" fill-rule="evenodd"/><path fill="#fff" d="M68 14h8v6h-8zM172 14h6v6h-6z"/><g stroke="#000" stroke-opacity="0.35" stroke-width="3" fill="none"><path d="M64 40h118M72 24l-3 12M80 24l-3 12M88 24l-3 12"/></g>',
	# AK-47
	'<path fill="#c7732e" d="M4 40l58-10 6 4v18l-16 2-44 22-4-4zM140 33h40v18h-40zM76 53h17l-9 30-15-3z"/><path fill="#fff" d="M62 30h80v24H62zM72 24h50l8 6H68zM180 36h50v6h-50zM212 22h7l3 14h-12zM142 26h40v6h-40zM228 34h9v10h-9z"/><path fill="#fff" d="M106 54h22c2 16 9 27 22 36l-12 10c-18-11-29-25-32-46z"/><path fill="none" stroke="#fff" stroke-width="3" d="M90 54c0 14 6 16 18 14"/>',
	# MK-12
	'<path fill="#fff" d="M4 34h44v10h16v18H48L32 74H6zM62 30h76v24H62zM136 32h56v19h-56zM192 37h24v7h-24zM214 33h20v15h-20zM74 16h52v12H74zM84 8h30v9H84zM180 20h8v12h-8zM104 54h24v40h-24zM76 54h16l-9 30-16-2z"/><g stroke="#000" stroke-opacity="0.4" stroke-width="4" fill="none"><path d="M146 36v11M156 36v11M166 36v11M176 36v11M110 60v30M121 60v30"/></g><path fill="none" stroke="#fff" stroke-width="3" d="M90 54c0 13 5 15 15 14"/>',
	# KA-BAR
	'<path fill="#fff" d="M94 37h92l26 5 20 10-26 11-22 3H94z"/><path fill="#fff" d="M84 24h10v54H84zM26 40l8-4h50v30H34l-8-4zM12 38h13v26H12z"/><g stroke="#000" stroke-opacity="0.35" stroke-width="4" fill="none"><path d="M42 38v26M52 38v26M62 38v26M72 38v26M102 47h80"/></g>',
	# Orion snayper
	'<path fill="#fff" d="M2 40l52-8 12 4h88v10l-8 8h-42l-6 6H74L56 58 8 76l-6-4zM154 39h76v6h-76zM228 36h10v12h-10zM70 8h24l6 5h36l8-7h22v22h-22l-8-6h-36l-6 5H70zM96 24h8v12h-8zM126 22h8v14h-8zM104 54h18v18h-18z"/><path fill="none" stroke="#fff" stroke-width="3" d="M76 60c2 14 18 14 24 0M184 46l-10 34M188 46l12 34"/>',
]

static var _cache := {}


static func _tex(key: String, body: String, w: int, h: int) -> Texture2D:
	if not _cache.has(key):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>' % [w * 2, h * 2, w, h, body]
		var img := Image.new()
		if img.load_svg_from_string(svg) != OK:
			return null
		img.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


static func button(k: String) -> Texture2D:
	return _tex(k, BTN[k], 100, 100)


static func weapon(i: int) -> Texture2D:
	return _tex("w%d" % i, WPN[i], 240, 100)


# Suriladigan panellar: "ammo" (qurol va o'q) va "kills" (o'ldirishlar soni)
const PANEL_R := {"ammo": 62.0, "kills": 46.0}


static func draw_panel(ci: CanvasItem, k: String, c: Vector2, r: float, wpn: int, ammo: String, kills: int, note := "") -> void:
	var z: float = r / PANEL_R[k]
	var f := ThemeDB.fallback_font
	var size := Vector2(250, 72) * z if k == "ammo" else Vector2(130, 46) * z
	var o := c - size * 0.5
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.55)
	sb.border_color = Color(1, 1, 1, 0.25)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(12 * z))
	ci.draw_style_box(sb, Rect2(o, size))
	if k == "kills":
		ci.draw_string(f, o + Vector2(0, 31) * z, "KILL: %d" % kills, HORIZONTAL_ALIGNMENT_CENTER, size.x, int(22 * z), Color(1, 0.9, 0.5))
		return
	var t := weapon(wpn)
	if t != null:
		ci.draw_texture_rect(t, Rect2(o + Vector2(10, 14) * z, Vector2(106, 44) * z), false)
	var p := o + Vector2(122, 0) * z
	var w := 118.0 * z
	ci.draw_string(f, p + Vector2(0, 24) * z, str(Actor.W[wpn].name), HORIZONTAL_ALIGNMENT_CENTER, w, int(14 * z), Color.WHITE)
	ci.draw_string(f, p + Vector2(0, 56) * z, ammo, HORIZONTAL_ALIGNMENT_CENTER, w, int(28 * z), Color(1, 0.9, 0.5))
	if note != "":
		ci.draw_string(f, o + Vector2(0, -8) * z, note, HORIZONTAL_ALIGNMENT_CENTER, size.x, int(18 * z), Color(1, 0.5, 0.3))
