class_name IconLookup
extends RefCounted

const ITEM_DIR := "res://assets/icons/items/"
const SPELL_DIR := "res://assets/icons/spells/"
const KEY_THRESHOLD := 48.0  # TUNABLE: higher = more aggressive background removal

static var _cache := {}
static var _clear_cache := {}
static var _matte_cache := {}

static func load_tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_cache[path] = tex
		return tex
	return null

static func load_tex_clear(path: String) -> Texture2D:
	if _clear_cache.has(path):
		return _clear_cache[path]
	var src := load_tex(path)
	if src == null:
		return null
	var cleared := make_background_transparent(src)
	_clear_cache[path] = cleared
	return cleared

static func for_item_id(id: StringName) -> Texture2D:
	return load_tex_clear(ITEM_DIR + String(id) + ".png")

## Equipment-type silhouette for empty gear slots (staff / chest / gloves / necklace).
static func for_equipment_slot(slot: int) -> Texture2D:
	var path := ""
	match slot:
		EquipmentSlot.Kind.WEAPON:
			path = "res://assets/icons/slots/weapon_staff.png"
		EquipmentSlot.Kind.ARMOUR:
			path = "res://assets/icons/slots/armour_chest.png"
		EquipmentSlot.Kind.ACCESSORY:
			path = "res://assets/icons/slots/accessory_necklace.png"
		EquipmentSlot.Kind.ALT_ARMOUR:
			path = "res://assets/icons/slots/alt_armour_gloves_shoes.png"
		_:
			return null
	return load_tex(path)

static func fragment() -> Texture2D:
	return load_tex_clear(ITEM_DIR + "fragment.png")

static func spell() -> Texture2D:
	return load_tex_clear(SPELL_DIR + "spell.png")

static func panel_bg() -> Texture2D:
	return load_tex("res://assets/ui/inventory/panel_bg.png")

## Leather/bronze plate behind the Player Card portrait (keyed character sits on top).
static func player_portrait_plate() -> Texture2D:
	return load_tex("res://assets/ui/inventory/player_portrait_plate.png")

## Borderless wood/leather field for the Player Card panel (not inventory chrome).
static func player_card_bg() -> Texture2D:
	return load_tex("res://assets/ui/inventory/player_card_bg.png")

## Autokey near-corner / near-white studio backgrounds to alpha (4B).
static func make_background_transparent(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null:
		return tex
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	if w < 2 or h < 2:
		return tex
	var key := _average_corner_color(img, w, h)
	# Prefer light studio backdrops when corners disagree.
	if key.get_luminance() < 0.55:
		key = Color(0.92, 0.9, 0.86, 1.0)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if _color_distance(c, key) <= KEY_THRESHOLD:
				c.a = 0.0
				img.set_pixel(x, y, c)
	var out := ImageTexture.create_from_image(img)
	return out

## Flood-fill from corners: removes connected matte (black or white) without
## punching holes in dark clothing / hair that isn't connected to the edge.
static func clear_corner_matte(tex: Texture2D, threshold: float = KEY_THRESHOLD,
		trim: bool = true) -> Texture2D:
	if tex == null:
		return null
	var cache_key := tex.resource_path
	if cache_key.is_empty():
		cache_key = "anon:%s:%s" % [str(tex.get_width()), str(tex.get_height())]
	cache_key = "matte:%s:%s" % [cache_key, "trim" if trim else "full"]
	if _matte_cache.has(cache_key):
		return _matte_cache[cache_key]
	var img := tex.get_image()
	if img == null:
		return tex
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	if w < 2 or h < 2:
		return tex
	var key := _average_corner_color(img, w, h)
	var visited := PackedByteArray()
	visited.resize(w * h)
	var stack: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(w - 1, 0),
		Vector2i(0, h - 1), Vector2i(w - 1, h - 1),
	]
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		var idx := p.y * w + p.x
		if visited[idx] != 0:
			continue
		visited[idx] = 1
		var c := img.get_pixel(p.x, p.y)
		if c.a < 0.01:
			continue
		if _color_distance(c, key) > threshold:
			continue
		c.a = 0.0
		img.set_pixel(p.x, p.y, c)
		stack.append(Vector2i(p.x + 1, p.y))
		stack.append(Vector2i(p.x - 1, p.y))
		stack.append(Vector2i(p.x, p.y + 1))
		stack.append(Vector2i(p.x, p.y - 1))
	if trim:
		var used := img.get_used_rect()
		if used.size != Vector2i.ZERO and used.size != Vector2i(w, h):
			img = img.get_region(used)
	var out := ImageTexture.create_from_image(img)
	_matte_cache[cache_key] = out
	return out

static func _average_corner_color(img: Image, w: int, h: int) -> Color:
	var samples: Array[Color] = [
		img.get_pixel(0, 0),
		img.get_pixel(w - 1, 0),
		img.get_pixel(0, h - 1),
		img.get_pixel(w - 1, h - 1),
		img.get_pixel(mini(2, w - 1), mini(2, h - 1)),
	]
	var r := 0.0
	var g := 0.0
	var b := 0.0
	for c in samples:
		r += c.r
		g += c.g
		b += c.b
	var n := float(samples.size())
	return Color(r / n, g / n, b / n, 1.0)

static func _color_distance(a: Color, b: Color) -> float:
	var dr := (a.r - b.r) * 255.0
	var dg := (a.g - b.g) * 255.0
	var db := (a.b - b.b) * 255.0
	return sqrt(dr * dr + dg * dg + db * db)
