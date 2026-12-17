class_name GameSettings
extends RefCounted

const PATH := "user://settings.cfg"
const MIN_LOOK := 0.3
const MAX_LOOK := 3.0
const MIN_GYRO := 0.5
const MAX_GYRO := 4.0
const MIN_FOV := 60.0
const MAX_FOV := 100.0
const BOT_NAMES := ["OSON", "O'RTA", "QIYIN"]
const MAX_KILL_SEC := 5.0
const MAX_KILL_BYTES := 8 * 1024 * 1024
const MAX_KILL_SOUNDS := 10

# Ekran (qarash) tezligi ko'paytirgichi: 1.0 = standart
static var look_mult := 1.0
static var gyro_on := false
static var gyro_mult := 1.5
static var gyro_inv_x := false
static var gyro_inv_y := false
static var bot_level := 0
# tugma nomi -> Vector3(siljish x, siljish y, kattalik)
static var layout := {}
static var volume := 1.0
static var show_fps := false
static var fov := 75.0  # ko'rish burchagi
# kill ovozlari (foydalanuvchi qo'shgan, har biri 5 soniyagacha, kill paytida tasodifiy chaladi)
static var kill_names: Array = []
static var kill_paths: Array = []
static var kill_streams: Array = []
static var _last_kill := -1
static var _default_kill: AudioStreamWAV = null
# umumiy statistika (barcha o'yinlar)
static var st_games := 0
static var st_kills := 0
static var st_deaths := 0
static var st_assists := 0


static func load_cfg() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		look_mult = clampf(float(cf.get_value("input", "look_mult", 1.0)), MIN_LOOK, MAX_LOOK)
		gyro_on = bool(cf.get_value("input", "gyro_enabled", false))
		gyro_mult = clampf(float(cf.get_value("input", "gyro_mult", 1.5)), MIN_GYRO, MAX_GYRO)
		gyro_inv_x = bool(cf.get_value("input", "gyro_inv_x", false))
		gyro_inv_y = bool(cf.get_value("input", "gyro_inv_y", false))
		var saved = cf.get_value("hud", "layout", {})
		if saved is Dictionary:
			layout = saved
		volume = clampf(float(cf.get_value("game", "volume", 1.0)), 0.0, 1.0)
		show_fps = bool(cf.get_value("game", "show_fps", false))
		st_games = int(cf.get_value("stats", "games", 0))
		st_kills = int(cf.get_value("stats", "kills", 0))
		st_deaths = int(cf.get_value("stats", "deaths", 0))
		st_assists = int(cf.get_value("stats", "assists", 0))
		fov = clampf(float(cf.get_value("game", "fov", 75.0)), MIN_FOV, MAX_FOV)
		apply_volume()
		bot_level = clampi(int(cf.get_value("game", "bot_level", 0)), 0, 2)
		Arena.quality = clampi(int(cf.get_value("game", "quality", 0)), 0, 2)
		kill_names = []
		kill_paths = []
		kill_streams = []
		var kn = cf.get_value("game", "kill_names", PackedStringArray())
		var kp = cf.get_value("game", "kill_paths", PackedStringArray())
		if kn is PackedStringArray and kp is PackedStringArray:
			for i in mini(kn.size(), kp.size()):
				_add_loaded(kn[i], kp[i])
		# eski versiya: bitta ovoz
		var old_ext := str(cf.get_value("game", "kill_ext", ""))
		if kill_paths.is_empty() and old_ext != "":
			_add_loaded(str(cf.get_value("game", "kill_name", "")), "user://kill_sound." + old_ext)


static func save_cfg() -> void:
	var cf := ConfigFile.new()
	cf.set_value("input", "look_mult", look_mult)
	cf.set_value("input", "gyro_enabled", gyro_on)
	cf.set_value("input", "gyro_mult", gyro_mult)
	cf.set_value("input", "gyro_inv_x", gyro_inv_x)
	cf.set_value("input", "gyro_inv_y", gyro_inv_y)
	cf.set_value("game", "bot_level", bot_level)
	cf.set_value("game", "quality", Arena.quality)
	cf.set_value("game", "kill_names", PackedStringArray(kill_names))
	cf.set_value("game", "kill_paths", PackedStringArray(kill_paths))
	cf.set_value("hud", "layout", layout)
	cf.set_value("game", "volume", volume)
	cf.set_value("game", "show_fps", show_fps)
	cf.set_value("game", "fov", fov)
	cf.set_value("stats", "games", st_games)
	cf.set_value("stats", "kills", st_kills)
	cf.set_value("stats", "deaths", st_deaths)
	cf.set_value("stats", "assists", st_assists)
	cf.save(PATH)


static func _flat(c: Color, rad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(rad)
	return sb


static func _circle_tex(d: int, c: Color) -> ImageTexture:
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var r := d * 0.5
	for y in d:
		for x in d:
			var dist := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			var al := clampf(r - dist, 0.0, 1.0)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, al))
	return ImageTexture.create_from_image(img)


static func _label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func _button(t: String, col: Color) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, 52)
	b.add_theme_font_size_override("font_size", 20)
	var sb := _flat(col, 14)
	sb.border_width_bottom = 4
	sb.border_color = col.darkened(0.45)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 5
	var sp := _flat(col.lightened(0.25), 14)
	sp.border_width_bottom = 4
	sp.border_color = col.darkened(0.2)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sp)
	b.add_theme_stylebox_override("pressed", sp)
	b.add_theme_stylebox_override("focus", sb)
	return b


static func _slider(minv: float, maxv: float, val: float) -> HSlider:
	var sl := HSlider.new()
	sl.min_value = minv
	sl.max_value = maxv
	sl.step = 0.05
	sl.value = val
	sl.custom_minimum_size = Vector2(0, 48)
	var track := _flat(Color(0.25, 0.28, 0.35), 8)
	track.content_margin_top = 8
	track.content_margin_bottom = 8
	sl.add_theme_stylebox_override("slider", track)
	sl.add_theme_stylebox_override("grabber_area", _flat(Color(1.0, 0.55, 0.15), 8))
	sl.add_theme_stylebox_override("grabber_area_highlight", _flat(Color(1.0, 0.7, 0.3), 8))
	var gt := _circle_tex(52, Color(1, 1, 1))
	sl.add_theme_icon_override("grabber", gt)
	sl.add_theme_icon_override("grabber_highlight", gt)
	sl.add_theme_icon_override("grabber_disabled", gt)
	return sl


# ---------------------------------------------------------------- kill ovozi
static func _decode_wav(b: PackedByteArray) -> AudioStreamWAV:
	if b.size() < 44:
		return null
	if b.slice(0, 4).get_string_from_ascii() != "RIFF" or b.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null
	var pos := 12
	var ch := 0
	var rate := 0
	var bits := 0
	var tag := 0
	var data := PackedByteArray()
	while pos + 8 <= b.size():
		var id := b.slice(pos, pos + 4).get_string_from_ascii()
		var sz := b.decode_u32(pos + 4)
		var body := pos + 8
		if id == "fmt " and body + 16 <= b.size():
			tag = b.decode_u16(body)
			ch = b.decode_u16(body + 2)
			rate = b.decode_u32(body + 4)
			bits = b.decode_u16(body + 14)
		elif id == "data":
			data = b.slice(body, mini(body + sz, b.size()))
			break
		pos = body + sz + (sz & 1)
	if data.is_empty() or ch < 1 or ch > 2 or rate <= 0:
		return null
	if tag != 1 and tag != 0xFFFE:
		return null
	var w := AudioStreamWAV.new()
	w.mix_rate = rate
	w.stereo = (ch == 2)
	if bits == 16:
		w.format = AudioStreamWAV.FORMAT_16_BITS
	elif bits == 8:
		for i in data.size():
			data[i] = (int(data[i]) - 128) & 0xFF
		w.format = AudioStreamWAV.FORMAT_8_BITS
	else:
		return null
	w.data = data
	return w


static func decode_audio(b: PackedByteArray, ext: String) -> AudioStream:
	if b.is_empty():
		return null
	match ext:
		"mp3":
			var m := AudioStreamMP3.new()
			m.data = b
			return m
		"ogg":
			return AudioStreamOggVorbis.load_from_buffer(b)
		"wav":
			return _decode_wav(b)
	return null


static func _add_loaded(nm: String, path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	var st := decode_audio(FileAccess.get_file_as_bytes(path), path.get_extension().to_lower())
	if st == null:
		return
	kill_names.append(nm)
	kill_paths.append(path)
	kill_streams.append(st)


# Tanlangan faylni tekshiradi va ro'yxatga qo'shadi. Xato bo'lsa matn qaytaradi, muvaffaqiyatda ""
static func import_kill_sound(path: String) -> String:
	if kill_streams.size() >= MAX_KILL_SOUNDS:
		return "Ovozlar soni to'ldi (%d ta). Avval bittasini o'chiring." % MAX_KILL_SOUNDS
	var ext := path.get_extension().to_lower()
	if not (ext in ["mp3", "wav", "ogg"]):
		return "Faqat MP3, WAV yoki OGG fayl tanlang."
	if path.get_file() in kill_names:
		return "Bu ovoz allaqachon qo'shilgan: %s" % path.get_file()
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return "Faylni o'qib bo'lmadi. Ilovaga xotira/audio ruxsatini bering."
	if bytes.size() > MAX_KILL_BYTES:
		return "Fayl juda katta (8 MB gacha bo'lishi kerak)."
	var st := decode_audio(bytes, ext)
	if st == null:
		return "Bu fayl formati qo'llab-quvvatlanmaydi (WAV faqat 8/16 bit)."
	var secs := st.get_length()
	if secs < 0.05:
		return "Ovoz fayli bo'sh yoki buzilgan."
	if secs > MAX_KILL_SEC + 0.05:
		return "Ovoz uzun (%.1f soniya): %s. 5 soniyagacha bo'lsin." % [secs, path.get_file()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://kill_sounds"))
	var dst := "user://kill_sounds/k%d_%d.%s" % [Time.get_ticks_msec(), randi() % 100000, ext]
	var f := FileAccess.open(dst, FileAccess.WRITE)
	if f == null:
		return "Ovozni saqlab bo'lmadi."
	f.store_buffer(bytes)
	f.close()
	kill_names.append(path.get_file())
	kill_paths.append(dst)
	kill_streams.append(st)
	save_cfg()
	return ""


static func remove_kill_sound(i: int) -> void:
	if i < 0 or i >= kill_paths.size():
		return
	var fp: String = kill_paths[i]
	if FileAccess.file_exists(fp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(fp))
	kill_names.remove_at(i)
	kill_paths.remove_at(i)
	kill_streams.remove_at(i)
	_last_kill = -1
	save_cfg()


static func reset_kill_sounds() -> void:
	while kill_paths.size() > 0:
		remove_kill_sound(kill_paths.size() - 1)


static func kill_info() -> String:
	if kill_streams.is_empty():
		return "Hozir: standart ovoz (ovoz qo'shilmagan)"
	return "Ovozlar: %d ta - har kill'da tasodifiy chaladi" % kill_streams.size()


# Kill uchun ovoz tanlash: ro'yxatdan tasodifiy (ketma-ket bir xil kelmaydi)
static func pick_kill_stream() -> AudioStream:
	var n := kill_streams.size()
	if n == 0:
		return default_kill_stream()
	var i := randi() % n
	if n > 1 and i == _last_kill:
		i = (i + 1 + randi() % (n - 1)) % n
	_last_kill = i
	return kill_streams[i]


static func default_kill_stream() -> AudioStream:
	if _default_kill == null:
		var rate := 22050
		var n := int(0.22 * rate)
		var d := PackedByteArray()
		d.resize(n * 2)
		for i in n:
			var t := float(i) / rate
			var v := (randf() * 2.0 - 1.0) * 0.05 + sin(TAU * 1700.0 * t * (1.0 - t * 0.6)) * 0.95
			d.encode_s16(i * 2, int(clampf(v * exp(-14.0 * t), -1.0, 1.0) * 28000.0))
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = rate
		w.stereo = false
		w.data = d
		_default_kill = w
	return _default_kill


static func play_stream(host: Node, st: AudioStream, vol := 0.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = vol
	host.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


static func play_kill_sound(host: Node) -> void:
	# standart g'alati signal olib tashlandi: faqat foydalanuvchi qo'shgan ovozlar chaladi
	if kill_streams.is_empty():
		return
	play_stream(host, pick_kill_stream(), -4.0 if kill_streams.is_empty() else 0.0)


# Qo'shilgan ovozlar ro'yxatini chizish (har birida ijro va o'chirish tugmasi)
static func _fill_kill_list(box: VBoxContainer, info: Label) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	info.text = kill_info()
	if kill_names.is_empty():
		box.add_child(_label("Ovoz qo'shilmagan - standart signal chaladi.", 16, Color(0.7, 0.75, 0.8)))
		return
	for i in kill_names.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		box.add_child(row)
		var nl := _label("%d. %s" % [i + 1, str(kill_names[i])], 18, Color.WHITE)
		nl.autowrap_mode = TextServer.AUTOWRAP_OFF
		nl.clip_text = true
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(nl)
		var idx := i
		var pb := _button(">", Color(0.15, 0.55, 0.25))
		pb.custom_minimum_size = Vector2(64, 42)
		pb.pressed.connect(func() -> void: GameSettings.play_stream(box, GameSettings.kill_streams[idx]))
		row.add_child(pb)
		var db := _button("X", Color(0.7, 0.2, 0.2))
		db.custom_minimum_size = Vector2(64, 42)
		db.pressed.connect(func() -> void:
			GameSettings.remove_kill_sound(idx)
			GameSettings._fill_kill_list(box, info)
		)
		row.add_child(db)


static func _on_off(name: String, on: bool) -> String:
	return "%s: %s" % [name, "YOQILGAN" if on else "O'CHIRILGAN"]


static func stats_text() -> String:
	var kd := float(st_kills) / maxf(1.0, float(st_deaths))
	return "O'YIN %d   KILL %d   O'LIM %d\nASSIST %d   KD %.2f" % [st_games, st_kills, st_deaths, st_assists, kd]


# Sozlamalar oynasi (menyuda ham, o'yin ichida ham ishlatiladi)
static func build_panel(on_close: Callable) -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(900, 0)
	var psb := _flat(Color(0.06, 0.08, 0.12, 0.98), 24)
	psb.set_border_width_all(2)
	psb.border_color = Color(1.0, 0.55, 0.15, 0.7)
	psb.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", psb)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)
	vb.add_child(_label("SOZLAMALAR", 34, Color(1.0, 0.55, 0.15)))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	vb.add_child(tabs)
	var pages: Array = []
	var tab_btns: Array = []
	for title in ["GRAFIKA", "BOSHQARUV", "GYRO", "O'YIN", "OVOZ"]:
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 10)
		page.custom_minimum_size = Vector2(0, 300)
		page.visible = pages.is_empty()
		var tb := _button(title, Color(0.25, 0.3, 0.42))
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.modulate.a = 1.0 if pages.is_empty() else 0.5
		var n := pages.size()
		tb.pressed.connect(func() -> void:
			for k in pages.size():
				pages[k].visible = k == n
				tab_btns[k].modulate.a = 1.0 if k == n else 0.5
		)
		tabs.add_child(tb)
		pages.append(page)
		tab_btns.append(tb)
	for page in pages:
		vb.add_child(page)

	# ---- GRAFIKA
	_segment(pages[0], "Grafika sifati", ["PAST (tez)", "O'RTA", "YUQORI"], Arena.quality,
		func(i: int) -> void:
			Arena.quality = i
			Arena.pregen())
	pages[0].add_child(_label("Yangi o'yin boshlanganda kuchga kiradi. Telefon qizisa yoki sekin ishlasa - PAST tanlang.", 16, Color(0.7, 0.75, 0.8)))
	var fl := _label("Ko'rish burchagi (FOV): %d" % roundi(fov), 22, Color(1, 0.9, 0.5))
	pages[0].add_child(fl)
	var fs := _slider(MIN_FOV, MAX_FOV, fov)
	fs.step = 1.0
	fs.value_changed.connect(func(v: float) -> void:
		GameSettings.fov = v
		fl.text = "Ko'rish burchagi (FOV): %d" % roundi(v)
	)
	pages[0].add_child(fs)
	_toggle(pages[0], "FPS KO'RSATISH", show_fps, func() -> bool:
		GameSettings.show_fps = not GameSettings.show_fps
		return GameSettings.show_fps)

	# ---- BOSHQARUV
	var sl := _setting(pages[1], "Ekran tezligi", MIN_LOOK, MAX_LOOK, look_mult,
		func(v: float) -> void: GameSettings.look_mult = v)
	var eb := _button("TUGMALARNI SOZLASH", Color(0.5, 0.35, 0.1))
	eb.pressed.connect(func() -> void:
		root.add_child(load("res://scripts/hud_editor.gd").new())
	)
	pages[1].add_child(eb)

	# ---- GYRO
	_toggle(pages[2], "GYROSCOPE", gyro_on, func() -> bool:
		GameSettings.gyro_on = not GameSettings.gyro_on
		return GameSettings.gyro_on)
	var gs := _setting(pages[2], "Gyro tezligi", MIN_GYRO, MAX_GYRO, gyro_mult,
		func(v: float) -> void: GameSettings.gyro_mult = v)
	_toggle(pages[2], "CHAP-O'NG TESKARI", gyro_inv_x, func() -> bool:
		GameSettings.gyro_inv_x = not GameSettings.gyro_inv_x
		return GameSettings.gyro_inv_x)
	_toggle(pages[2], "TEPA-PAST TESKARI", gyro_inv_y, func() -> bool:
		GameSettings.gyro_inv_y = not GameSettings.gyro_inv_y
		return GameSettings.gyro_inv_y)

	# ---- O'YIN
	_segment(pages[3], "Botlar qiyinligi", BOT_NAMES, bot_level,
		func(i: int) -> void: GameSettings.bot_level = i)
	_setting(pages[4], "Ovoz balandligi", 0.0, 1.0, volume, func(v: float) -> void:
		GameSettings.volume = v
		GameSettings.apply_volume())
	pages[4].add_child(_label("Kill ovozlari (har biri 5 soniyagacha)", 22, Color(1, 0.9, 0.5)))
	var kl := _label(kill_info(), 16, Color(0.7, 0.75, 0.8))
	pages[4].add_child(kl)
	var ksc := ScrollContainer.new()
	ksc.custom_minimum_size = Vector2(0, 104)
	ksc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pages[4].add_child(ksc)
	var klist := VBoxContainer.new()
	klist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	klist.add_theme_constant_override("separation", 6)
	ksc.add_child(klist)
	_fill_kill_list(klist, kl)
	var kfd := FileDialog.new()
	kfd.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	kfd.access = FileDialog.ACCESS_FILESYSTEM
	kfd.filters = PackedStringArray(["*.mp3, *.wav, *.ogg ; Ovoz fayllari"])
	kfd.title = "Kill ovozlarini tanlang (har biri 5 soniyagacha)"
	kfd.size = Vector2i(900, 520)
	kfd.files_selected.connect(func(paths: PackedStringArray) -> void:
		var ok := 0
		var first_err := ""
		for pth in paths:
			var err := GameSettings.import_kill_sound(pth)
			if err == "":
				ok += 1
			elif first_err == "":
				first_err = err
		GameSettings._fill_kill_list(klist, kl)
		if first_err != "":
			kl.text = first_err if ok == 0 else "%s (qo'shildi: %d ta)" % [first_err, ok]
			kl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
		elif ok > 0:
			kl.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6))
			GameSettings.play_kill_sound(root)
	)
	root.add_child(kfd)
	var krow := HBoxContainer.new()
	krow.add_theme_constant_override("separation", 8)
	pages[4].add_child(krow)
	var kb1 := _button("OVOZ QO'SHISH", Color(0.2, 0.4, 0.8))
	kb1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kb1.pressed.connect(func() -> void:
		if OS.get_name() == "Android":
			OS.request_permissions()
			for dp in ["/storage/emulated/0/Download", "/storage/emulated/0/Music", "/storage/emulated/0"]:
				if DirAccess.dir_exists_absolute(dp):
					kfd.current_dir = dp
					break
		kfd.popup_centered()
	)
	krow.add_child(kb1)
	var kb2 := _button("SINASH", Color(0.15, 0.55, 0.25))
	kb2.pressed.connect(func() -> void: GameSettings.play_kill_sound(root))
	krow.add_child(kb2)
	var kb3 := _button("HAMMASINI O'CHIRISH", Color(0.5, 0.2, 0.2))
	kb3.pressed.connect(func() -> void:
		GameSettings.reset_kill_sounds()
		GameSettings._fill_kill_list(klist, kl)
		kl.add_theme_color_override("font_color", Color(0.7, 0.75, 0.8))
	)
	krow.add_child(kb3)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)
	var b1 := _button("STANDART", Color(0.3, 0.3, 0.38))
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b1.pressed.connect(func() -> void:
		sl.value = 1.0
		gs.value = 1.5
		fs.value = 75.0
	)
	row.add_child(b1)
	var b2 := _button("SAQLASH VA YOPISH", Color(0.15, 0.55, 0.25))
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b2.pressed.connect(func() -> void:
		GameSettings.save_cfg()
		on_close.call()
	)
	row.add_child(b2)
	return root


static func _segment(page: Control, title: String, opts: Array, cur: int, cb: Callable) -> void:
	page.add_child(_label(title, 22, Color(1, 0.9, 0.5)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var grp := ButtonGroup.new()
	for i in opts.size():
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = grp
		b.button_pressed = (i == cur)
		b.text = opts[i]
		b.custom_minimum_size = Vector2(0, 50)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_stylebox_override("normal", _flat(Color(0.22, 0.26, 0.34), 10))
		b.add_theme_stylebox_override("hover", _flat(Color(0.3, 0.35, 0.45), 10))
		b.add_theme_stylebox_override("pressed", _flat(Color(1.0, 0.55, 0.15), 10))
		b.add_theme_stylebox_override("hover_pressed", _flat(Color(1.0, 0.62, 0.25), 10))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var idx := i
		b.pressed.connect(func() -> void: cb.call(idx))
		row.add_child(b)


static func _setting(page: Control, title: String, minv: float, maxv: float, val: float, cb: Callable) -> HSlider:
	var l := _label("%s: %d%%" % [title, roundi(val * 100.0)], 22, Color(1, 0.9, 0.5))
	page.add_child(l)
	var sl := _slider(minv, maxv, val)
	sl.value_changed.connect(func(v: float) -> void:
		l.text = "%s: %d%%" % [title, roundi(v * 100.0)]
		cb.call(v)
	)
	page.add_child(sl)
	return sl


static func _toggle(page: Control, title: String, on: bool, flip: Callable) -> void:
	var b := _button(_on_off(title, on), Color(0.15, 0.45, 0.4))
	b.custom_minimum_size = Vector2(0, 52)
	b.pressed.connect(func() -> void:
		b.text = GameSettings._on_off(title, flip.call())
	)
	page.add_child(b)


static func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))


static var third_person := false


static func buttons(s: Vector2) -> Dictionary:
	var d := {
		"fire": [Vector2(s.x - 120, s.y - 130), 80.0],
		"jump": [Vector2(s.x - 285, s.y - 75), 50.0],
		"reload": [Vector2(s.x - 235, s.y - 215), 44.0],
		"nade": [Vector2(s.x - 220, s.y - 325), 44.0],
		"mark": [Vector2(s.x - 330, s.y - 300), 40.0],
		"swap": [Vector2(s.x - 100, s.y - 300), 44.0],
		"scope": [Vector2(s.x - 360, s.y - 185), 40.0],
		"crouch": [Vector2(s.x - 395, s.y - 65), 50.0],
		"view": [Vector2(s.x - 185, 45), 28.0],
		"settings": [Vector2(s.x - 115, 45), 28.0],
		"menu": [Vector2(s.x - 45, 45), 28.0],
		"ammo": [Vector2(s.x * 0.5, s.y - 75), Icons.PANEL_R["ammo"]],
		"kills": [Vector2(s.x * 0.5 + 190, 36), Icons.PANEL_R["kills"]],
	}
	for k in d:
		if layout.has(k):
			var v: Vector3 = layout[k]
			d[k][1] = d[k][1] * v.z
			d[k][0] = (d[k][0] + Vector2(v.x, v.y)).clamp(Vector2.ONE * 20.0, s - Vector2.ONE * 20.0)
	return d
