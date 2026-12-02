class_name FragmentLibrary
extends RefCounted
# Fragment templates from spell_and_fragment_design.md.
#  - 30 shared patterns (9 Common, 15 Rare, 6 Epic): shape only, "X" = the chosen element.
#  - 18 Core fragments (3 per element): fixed shapes, boss rewards.

const E := Elements.Element
const ELEMENT_LETTERS := {
	"F": E.FIRE, "I": E.ICE, "E": E.EARTH,
	"W": E.WIND, "L": E.LIGHTNING, "D": E.DARK,
}

# id -> [display name, rows]
const COMMON := {
	&"mono": ["Mono", ["X"]],
	&"domino": ["Domino", ["X X"]],
	&"line3": ["Line3", ["X X X"]],
	&"corner3": ["Corner3", ["X X", "X ."]],
	&"square": ["Square", ["X X", "X X"]],
	&"tee": ["Tee", ["X X X", ". X ."]],
	&"zig": ["Zig", [". X X", "X X ."]],
	&"hook4": ["Hook4", ["X X X", "X . ."]],
	&"cup": ["Cup", ["X . X", "X X X"]],
}

const RARE := {
	&"slab": ["Slab", ["X X X X", "X X X X"]],
	&"block": ["Block", ["X X X", "X X X", "X X X"]],
	&"ring": ["Ring", ["X X X", "X . X", "X X X"]],
	&"frame": ["Frame", ["X X X X", "X . . X", "X . . X", "X X X X"]],
	&"plate": ["Plate", ["X X X X", "X X X X", "X X X X"]],
	&"stair": ["Stair", ["X X . .", ". X X .", ". . X X", ". . . X"]],
	&"hook7": ["Hook7", ["X X X X", ". . . X", ". . . X", ". . . X"]],
	&"terrace": ["Terrace", [". . X X", ". X X X", "X X X X"]],
	&"bolt": ["Bolt", [". . X X", ". X X .", "X X X X"]],
	&"crescent": ["Crescent", ["X X X", "X . .", "X . .", "X X X"]],
	&"arch": ["Arch", ["X X X X", "X . . X", "X . . X"]],
	&"comb": ["Comb", ["X . X .", "X . X .", "X X X X"]],
	&"serpentine": ["Serpentine", ["X X X .", ". . X .", ". X X X", ". X . ."]],
	&"tee7": ["Tee7", ["X X X X", ". X . .", ". X . .", ". X . ."]],
	&"fork": ["Fork", ["X . . X", "X X X X", ". X . .", ". X . ."]],
}

const EPIC := {
	&"great_stair": ["Great Stair", [
		"X X . . . . .", ". X X . . . .", ". . X X . . .", ". . . X X . .",
		". . . . X X .", ". . . . . X X", ". . . . . . X"]],
	&"ladder": ["Ladder", [
		"X . . . . . X", "X X X X X X X", "X . . . . . X", "X X X X X X X", "X . . . . . X"]],
	&"lattice": ["Lattice", [
		". X . X .", "X X X X X", ". X . X .", "X X X X X", ". X . X ."]],
	&"chevron": ["Chevron", [
		"X X . . .", ". X X . .", ". . X X .", ". . . X X", ". . X X .", ". X X . .", "X X . . ."]],
	&"switchback": ["Switchback", [
		"X X X X X", "X . . . .", "X X X X X", ". . . . X", "X X X X X"]],
	&"offset_slabs": ["Offset Slabs", [
		"X X X X . . .", "X X X X . . .", ". . . X X X X", ". . . X X X X"]],
}

# id -> [display name, element letter, rows]
const CORE := {
	# Fire
	&"pyre_crown": ["Pyre Crown", "F", [
		". . . F . . .", ". F . F . F .", ". F . F . F .", "F F F F F F F"]],
	&"comet": ["Comet", "F", [
		". F . .", ". F . .", ". F . .", ". F F .", "F F F F", "F F F F", ". F F ."]],
	&"sun_heart": ["Sun Heart", "F", [
		". . F . .", ". F F F .", "F F . F F", ". F F F .", ". . F . ."]],
	# Ice
	&"snow_crystal": ["Snow Crystal", "I", [
		". . . I . . .", ". . . I . . .", ". . I I I . .", "I I I I I I I",
		". . I I I . .", ". . . I . . .", ". . . I . . ."]],
	&"glacier_bulwark": ["Glacier Bulwark", "I", [
		". . I I I . .", ". I I I I I .", ". I . . . I .", ". I . . . I .",
		"I I . . . I I", "I I . . . I I"]],
	&"rime_lance": ["Rime Lance", "I", [
		". . . I . . .", ". . I I I . .", ". I I I I I .", "I I I I I I I",
		". . . I . . .", ". . . I . . ."]],
	# Earth
	&"titan_torso": ["Titan Torso", "E", [
		"E E E E E E E", "E . E E E . E", "E . E E E . E"]],
	&"quarry_heap": ["Quarry Heap", "E", [
		". . E .", ". E E E", ". . E E", ". E E E", "E E E E"]],
	&"obelisk_anchor": ["Obelisk Anchor", "E", [
		". . E E E . .", ". . E E E . .", "E E E E E E E", ". . E E E . .", ". . E E E . ."]],
	# Wind
	&"storm_rim": ["Storm Rim", "W", [
		"W W W W W W W", ". . . . . . W", ". . . . . . W", ". . . . . . W",
		". . . . . . W", ". . . . . . W", "W W W W W W W"]],
	&"spooled_ribbon": ["Spooled Ribbon", "W", [
		"W . . . . . .", "W W W W . . .", "W . . . . . .", "W . . . . . .", "W W W W W W W"]],
	&"inner_eye": ["Inner Eye", "W", [
		"W W W W W", ". W W . W", ". . W . W", ". . W W ."]],
	# Lightning
	&"cloud_bank": ["Cloud Bank", "L", [
		". . L L L . .", ". L L L L L .", "L L L L L L L"]],
	&"lightning_rod": ["Lightning Rod", "L", [
		". . . L L L .", ". . L L L L .", ". L L . L L L"]],
	&"bolt_anchor": ["Bolt Anchor", "L", [
		". L L L L", "L L . . L", ". L L . L", "L L . . ."]],
	# Dark
	&"eclipse_crown": ["Eclipse Crown", "D", [
		". . D D D . .", ". D D . D D .", "D D . . . D D", "D . . . . . D"]],
	&"hungry_hollow": ["Hungry Hollow", "D", [
		". D . . . . .", ". D D . . . .", ". D D . . . .", "D D D D D D D", "D . D . D . D"]],
	&"wither_stem": ["Wither Stem", "D", [
		". . D . . . .", ". . D . . . .", "D D D D D D D", ". D D . D D .", ". . D D D . ."]],
}


static func _make(id: StringName, nm: String, rows: Array, element: int) -> FragmentDefinition:
	var cells: Array[Vector2i] = []
	var elems: Array[int] = []
	for y in rows.size():
		var tokens: PackedStringArray = (rows[y] as String).split(" ", false)
		for x in tokens.size():
			var t: String = tokens[x]
			if t == ".":
				continue
			cells.append(Vector2i(x, y))
			elems.append(element if t == "X" else int(ELEMENT_LETTERS[t]))
	var f := FragmentDefinition.new()
	f.id = id
	f.display_name = nm
	f.description = ""
	f.fragment = FragmentData.make(cells, elems)
	f.icon = IconLookup.fragment()
	return f


static func _entry(pattern_id: StringName) -> Array:
	if COMMON.has(pattern_id):
		return COMMON[pattern_id]
	if RARE.has(pattern_id):
		return RARE[pattern_id]
	if EPIC.has(pattern_id):
		return EPIC[pattern_id]
	return []


# One shared pattern in the element the player picks.
static func shared(pattern_id: StringName, element: int) -> FragmentDefinition:
	var e := _entry(pattern_id)
	if e.is_empty():
		return null
	var elem_name: String = Elements.name_of(element).to_lower()
	return _make(StringName("shared_%s_%s" % [pattern_id, elem_name]),
			"%s (%s)" % [e[0], Elements.name_of(element)], e[1], element)


static func shared_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for d in [COMMON, RARE, EPIC]:
		for k in d.keys():
			out.append(k)
	return out


static func rarity_of(pattern_id: StringName) -> String:
	if COMMON.has(pattern_id):
		return "common"
	if RARE.has(pattern_id):
		return "rare"
	if EPIC.has(pattern_id):
		return "epic"
	return ""


# The 18 boss-reward Core fragments.
static func core_fragments() -> Array[FragmentDefinition]:
	var out: Array[FragmentDefinition] = []
	for id in CORE.keys():
		var c: Array = CORE[id]
		out.append(_make(StringName("core_%s" % id), c[0], c[2], ELEMENT_LETTERS[c[1]]))
	return out


# Optional starter deck: a Corner3 and a Domino in each of the 6 elements (12 fragments).
static func starter_deck() -> Array[FragmentDefinition]:
	var out: Array[FragmentDefinition] = []
	for el in [E.FIRE, E.ICE, E.EARTH, E.WIND, E.LIGHTNING, E.DARK]:
		out.append(shared(&"corner3", el))
		out.append(shared(&"domino", el))
	return out
