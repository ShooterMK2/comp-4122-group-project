class_name BattleIcons
extends RefCounted
# Pixel icons in the same framed style as the spell and status art.
# One texture per effect. Terrain attacks fill the plate with the element
# color. Defense and speed keep the symbol, on a gray plate with no hue.

const DIR := "res://assets/icons/battle/"
const _STAT: Array[String] = ["atk", "def", "spd"]

static var _cache: Dictionary = {}


static func effect(key: String) -> Texture2D:
	return _load(key)


static func stat_mark(stat: int, is_buff: bool) -> Texture2D:
	return _load(_stat_file(stat, is_buff))


static func special_tile(tile: int) -> Texture2D:
	if CastingBoardModel.is_heal(tile):
		return _load("heal")
	return stat_mark(CastingBoardModel.special_stat(tile), CastingBoardModel.is_buff(tile))


static func terrain_mod(stat: int, up: bool, _arrows: int, element: int) -> Texture2D:
	var name := _stat_file(stat, up)
	var tint := -1
	if stat == TerrainDefinition.Stat.ATTACK and element > Elements.Element.NONE and Elements.is_valid(element):
		tint = element
	var key := "%s@%d" % [name, tint]
	if _cache.has(key):
		return _cache[key]
	var img := _image(name)
	if img == null:
		return null
	img = img.duplicate()
	var fill := Color(0.32, 0.32, 0.34)
	if tint >= 0:
		fill = Elements.color_of(tint)
	_paint_plate(img, fill)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func level_mark(up: bool, count: int) -> Texture2D:
	var n := clampi(count, 1, 3)
	var key := "lv:%s:%d" % [up, n]
	if _cache.has(key):
		return _cache[key]
	var stride := 10
	var img := Image.create(n * stride - 2, 11, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fill := Color(0.40, 0.92, 0.42) if up else Color(0.95, 0.28, 0.24)
	for i in n:
		_stamp_chevron(img, i * stride, up, fill)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _stat_file(stat: int, up: bool) -> String:
	var name: String = _STAT[clampi(stat, 0, _STAT.size() - 1)]
	return name + ("_up" if up else "_down")


static func _load(name: String) -> Texture2D:
	if _cache.has(name):
		return _cache[name]
	var img := _image(name)
	if img == null:
		_cache[name] = null
		return null
	var tex := ImageTexture.create_from_image(img)
	_cache[name] = tex
	return tex


static func _image(name: String) -> Image:
	var img := Image.new()
	if img.load(DIR + name + ".png") != OK:
		push_warning("Battle icon missing: %s" % name)
		return null
	return img


static func _stamp_chevron(img: Image, ox: int, up: bool, fill: Color) -> void:
	var ink := Color(0.04, 0.03, 0.05, 1.0)
	for yy in 9:
		for xx in 7:
			if not _chevron_pixel(xx, yy, up):
				continue
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					_ink(img, ox + xx + dx, yy + 1 + dy, ink)
	for yy in 9:
		for xx in 7:
			if _chevron_pixel(xx, yy, up):
				_ink(img, ox + xx, yy + 1, fill)


static func _chevron_pixel(x: int, y: int, up: bool) -> bool:
	var row := y if up else 8 - y
	if row == 0:
		return x == 3
	if row == 1:
		return x >= 2 and x <= 4
	if row == 2:
		return x >= 1 and x <= 5
	return x == 3 and row <= 7


static func _ink(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	img.set_pixel(x, y, c)


# Fills the rounded plate. The black outline, the stat symbol, and the arrow stay.
static func _paint_plate(img: Image, fill: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var dist := PackedInt32Array()
	dist.resize(w * h)
	dist.fill(999)
	var qx := PackedInt32Array()
	var qy := PackedInt32Array()
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a < 0.08:
				dist[y * w + x] = 0
				qx.append(x)
				qy.append(y)
	var head := 0
	while head < qx.size():
		var x := qx[head]
		var y := qy[head]
		head += 1
		var nd := dist[y * w + x] + 1
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				var nx := x + dx
				var ny := y + dy
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					continue
				var i := ny * w + nx
				if dist[i] > nd:
					dist[i] = nd
					qx.append(nx)
					qy.append(ny)
	var arrow := PackedByteArray()
	arrow.resize(w * h)
	for y in h:
		for x in w:
			if dist[y * w + x] <= 5:
				continue
			var c := img.get_pixel(x, y)
			if c.a < 0.08:
				continue
			var r := c.r8
			var g := c.g8
			var b := c.b8
			if (g > r + 28 and g > b + 8) or (r > 165 and r > g + 35 and r > b + 35):
				arrow[y * w + x] = 1
	var grown := arrow.duplicate()
	for y in h:
		for x in w:
			if arrow[y * w + x] == 0:
				continue
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var nx := x + dx
					var ny := y + dy
					if nx < 0 or ny < 0 or nx >= w or ny >= h:
						continue
					if dist[ny * w + nx] > 4:
						grown[ny * w + nx] = 1
	arrow = grown
	var glyph := PackedByteArray()
	glyph.resize(w * h)
	var sx := PackedInt32Array()
	var sy := PackedInt32Array()
	for y in h:
		for x in w:
			var i := y * w + x
			if arrow[i] == 1 or dist[i] <= 6:
				continue
			var c := img.get_pixel(x, y)
			if c.a < 0.08:
				continue
			if maxi(maxi(c.r8, c.g8), c.b8) > 145:
				glyph[i] = 1
				sx.append(x)
				sy.append(y)
	var ghead := 0
	while ghead < sx.size():
		var x := sx[ghead]
		var y := sy[ghead]
		ghead += 1
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var nx := x + dx
				var ny := y + dy
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					continue
				var i := ny * w + nx
				if glyph[i] == 1 or arrow[i] == 1 or dist[i] <= 5:
					continue
				var c := img.get_pixel(nx, ny)
				if c.a < 0.08 or maxi(maxi(c.r8, c.g8), c.b8) < 70:
					continue
				glyph[i] = 1
				sx.append(nx)
				sy.append(ny)
	for y in h:
		for x in w:
			var i := y * w + x
			var c := img.get_pixel(x, y)
			if c.a < 0.08 or arrow[i] == 1 or glyph[i] == 1:
				continue
			var vmax := maxi(maxi(c.r8, c.g8), c.b8)
			if vmax <= 30 and dist[i] <= 3:
				continue
			img.set_pixel(x, y, Color(fill.r, fill.g, fill.b, c.a))
