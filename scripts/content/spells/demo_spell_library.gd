class_name DemoSpellLibrary
extends RefCounted
# All 54 spells from spell_and_fragment_design.md (9 per element).
# Row legend: F I E W L D = required tile of that element, o / * = any tile (fuel / partner),
# . = don't care, B = Bedrock (treated as a plain Earth tile until that feature exists).

const E := Elements.Element
const K := SpellEffect.Kind
const T := SpellDefinition.TargetKind

const ELEMENT_LETTERS := {
	"F": E.FIRE, "I": E.ICE, "E": E.EARTH, "B": E.EARTH,
	"W": E.WIND, "L": E.LIGHTNING, "D": E.DARK,
}


static func _fx(k: SpellEffect.Kind, n: int = 1, n2: int = 0) -> SpellEffect:
	return SpellEffect.make(k, n, n2)


# rows: tokens separated by spaces. Required element count = number of element letters.
static func _spell(id: StringName, nm: String, rows: Array, base_damage: int,
		effects: Array, target: int = T.HOSTILE) -> SpellDefinition:
	var cells: Array[Vector2i] = []
	var element: int = E.NONE
	var required := 0
	for y in rows.size():
		var tokens: PackedStringArray = (rows[y] as String).split(" ", false)
		for x in tokens.size():
			var t: String = tokens[x]
			if t == ".":
				continue
			cells.append(Vector2i(x, y))
			if ELEMENT_LETTERS.has(t):
				element = ELEMENT_LETTERS[t]
				required += 1
	var s := SpellDefinition.make(id, nm, SpellPattern.make(cells),
			[ElementRequirement.make(element, required)], base_damage, effects)
	s.target_kind = target
	return s


# Demo starter deck (30 = RunConfig.SPELL_DECK_SIZE):
# per element → even I/II mix + 1 easy-to-cast III (fewest tiles / compact shape).
static func starter_ids() -> Array[StringName]:
	return [
		# Fire: I + II×3 + fireball (III, compact 4×4)
		&"flicker", &"flame_lash", &"torch", &"brazier", &"fireball",
		# Ice: I + II×3 + glacial_dome (III, smallest ice III)
		&"cold_snap", &"hoarfrost", &"icicle", &"frost_ward", &"glacial_dome",
		# Earth: I + II×3 + avalanche (III, 10 tiles)
		&"pebble", &"pillar", &"rampart", &"scree", &"avalanche",
		# Wind: I×2 + II×2 + jetstream (III, 8 tiles, simple lines)
		&"breeze", &"gust", &"whirl", &"eddy", &"jetstream",
		# Lightning: I×3 + II + static_field (III, 8 tiles, 2-row)
		&"spark", &"jolt", &"surge", &"static", &"static_field",
		# Dark: I + II×3 + waning_crescent (III, 11 tiles)
		&"leech", &"gloom", &"wither", &"shadow_claw", &"waning_crescent",
	]


static func build() -> Array[SpellDefinition]:
	var s: Array[SpellDefinition] = []

	# ---------------- Fire ----------------
	s.append(_spell(&"flicker", "Flicker", ["F F", "o ."], 4, [_fx(K.BURN, 1)]))
	s.append(_spell(&"flame_lash", "Flame Lash", ["o F .", ". F F", ". . o"], 0,
			[_fx(K.BURN, 3)]))
	s.append(_spell(&"torch", "Torch", ["F F F", ". o .", ". o ."], 5, [_fx(K.BURN, 1)]))
	s.append(_spell(&"brazier", "Brazier", ["F F F", "o . o"], 0, [_fx(K.BURN, 4)]))
	s.append(_spell(&"fireball", "Fireball",
			[". F F .", "F F F F", "F F F F", ". F F ."], 14, [_fx(K.BURN, 2)]))
	s.append(_spell(&"firewall", "Firewall",
			["F F . . . .", ". F F . . .", ". . F F . .", ". . . F F .", ". . . . F F"],
			6, [_fx(K.BURN, 6)]))
	s.append(_spell(&"backdraft", "Backdraft",
			["F F F F F", ". . . . F", "F F F . F", "F . . . F", "F F F F F"],
			0, [_fx(K.DETONATE, 6)]))
	s.append(_spell(&"phoenix_pyre", "Phoenix Pyre",
			[". . . F . . .", ". F . F . F .", ". F . F . F .", "F F F F F F F",
			". . . F . . .", ". . . F . . .", ". F F F F F ."],
			20, [_fx(K.BURN, 7), _fx(K.SELF_BURN, 3)]))
	s.append(_spell(&"supernova", "Supernova",
			["F F F F F F F", "F . . F . . F", "F . F F F . F", "F F F . F F F",
			"F . F F F . F", "F . . F . . F", "F F F F F F F"],
			0, [_fx(K.DETONATE, 12), _fx(K.SELF_BURN, 5)]))

	# ---------------- Ice ----------------
	s.append(_spell(&"hoarfrost", "Hoarfrost", [". I .", "I * I", ". I ."], 2,
			[_fx(K.CHILL, 1)]))
	s.append(_spell(&"icicle", "Icicle", ["I * I", ". I .", ". I ."], 5, [_fx(K.CHILL, 1)]))
	# Block is mapped to Fortify (Shield) until a separate Block effect exists.
	s.append(_spell(&"frost_ward", "Frost Ward", ["I I I", "I * I"], 0,
			[_fx(K.FORTIFY, 6), _fx(K.CHILL, 1)]))
	s.append(_spell(&"cold_snap", "Cold Snap", ["I I .", ". * I"], 0, [_fx(K.CHILL, 2)]))
	s.append(_spell(&"ice_lance", "Ice Lance",
			[". . I . .", ". I I I .", "I I I I I", ". . I . .", ". . I . .", ". . I . ."],
			8, [_fx(K.CHILL, 2)]))
	s.append(_spell(&"blizzard", "Blizzard",
			[". . I . .", ". I I I .", "I I I I I", ". I I I .", ". . I . ."],
			3, [_fx(K.CHILL, 3)]))
	s.append(_spell(&"glacial_dome", "Glacial Dome",
			[". I I I .", "I I I I I", "I . . . I", "I . . . I"], 0,
			[_fx(K.FORTIFY, 14), _fx(K.CHILL, 1)]))
	s.append(_spell(&"absolute_zero", "Absolute Zero",
			["I . . I . . I", ". I . I . I .", ". . I I I . .", "I I I I I I I",
			". . I I I . .", ". I . I . I .", "I . . I . . I"],
			6, [_fx(K.CHILL, 6)]))
	# TODO: +1 Freeze when the target is already Frozen.
	s.append(_spell(&"frozen_citadel", "Frozen Citadel",
			[". . I I I . .", ". I I I I I .", "I I . . . I I", "I I . . . I I",
			"I I . . . I I", "I I . . . I I", "I I I . I I I"],
			0, [_fx(K.FORTIFY, 20), _fx(K.CHILL, 3)]))

	# ---------------- Earth (B = plain Earth for now) ----------------
	s.append(_spell(&"pebble", "Pebble", ["E E", "B B"], 0, [_fx(K.FORTIFY, 4)], T.SELF))
	s.append(_spell(&"rampart", "Rampart", ["E E E", "B B B"], 0, [_fx(K.FORTIFY, 8)], T.SELF))
	s.append(_spell(&"pillar", "Pillar", [". E .", ". E .", "B B B"], 4,
			[_fx(K.FORTIFY, 2), _fx(K.SMITE, 4, 2)]))
	s.append(_spell(&"scree", "Scree", [". . E", ". E E", "B B B"], 3,
			[_fx(K.FORTIFY, 3), _fx(K.SMITE, 5, 2)]))
	s.append(_spell(&"bulwark", "Bulwark", ["E . E . E", "E E E E E", "B B B B B"], 0,
			[_fx(K.FORTIFY, 16), _fx(K.SMITE, 8, 2)]))
	s.append(_spell(&"avalanche", "Avalanche",
			[". . . E", ". . E E", ". E E E", "B B B B"], 8,
			[_fx(K.FORTIFY, 4), _fx(K.SMITE, 8, 3)]))
	s.append(_spell(&"obelisk", "Obelisk", ["E E E", "E E E", "E E E", "E E E", "B B B"], 6,
			[_fx(K.FORTIFY, 6), _fx(K.SMITE, 10, 2)]))
	s.append(_spell(&"mountain", "Mountain",
			[". . . E . . .", ". . E E E . .", ". E E E E E .", "E E E E E E E", "B B B B B B B"],
			0, [_fx(K.FORTIFY, 35), _fx(K.SMITE, 20, 3)]))
	s.append(_spell(&"colossus", "Colossus",
			[". . E E E . .", ". . E E E . .", "E E E E E E E", "E . E E E . E",
			"E . E E E . E", ". . E . E . .", ". . B . B . ."],
			10, [_fx(K.FORTIFY, 12), _fx(K.SMITE, 24, 4)]))

	# ---------------- Wind ----------------
	s.append(_spell(&"breeze", "Breeze", ["W W W"], 2, [_fx(K.TAILWIND, 1)]))
	s.append(_spell(&"gust", "Gust", ["W W", ". W"], 3, [_fx(K.TAILWIND, 1)]))
	s.append(_spell(&"whirl", "Whirl", ["W W .", ". W .", ". W W"], 5, [_fx(K.TAILWIND, 1)]))
	# TODO: Draft = "refund 2 Wind monos"; no effect kind for that yet.
	s.append(_spell(&"draft", "Draft", [". W W", "W W ."], 0, []))
	# TODO: Eddy = "next Wind attack spell grants +1 extra Tailwind"; not implemented yet.
	s.append(_spell(&"eddy", "Eddy", ["W W", "W .", "W W"], 0, []))
	s.append(_spell(&"squall", "Squall", ["W W . . .", ". W W . .", ". . W W ."], 6,
			[_fx(K.TAILWIND, 2)]))
	s.append(_spell(&"twister", "Twister",
			["W W W W .", ". . . W .", ". W W W .", ". W . . .", ". W W W W"], 8,
			[_fx(K.TAILWIND, 2)]))
	# TODO: Jetstream = refund 4 Wind monos + next 2 Wind spells grant extra Tailwind.
	s.append(_spell(&"jetstream", "Jetstream",
			[". . . . W .", "W W W W W W", ". . . . W ."], 0, []))
	s.append(_spell(&"eye_of_the_storm", "Eye of the Storm",
			["W W W W W W W", ". . . . . . W", "W W W W W . W", "W . . . W . W",
			"W . . . W . W", "W . . . . . W", "W W W W W W W"],
			12, [_fx(K.TAILWIND, 5)]))

	# ---------------- Lightning ----------------
	s.append(_spell(&"spark", "Spark", ["L L .", ". L L"], 3, [_fx(K.CONDUCTIVE, 1)]))
	s.append(_spell(&"static", "Static", ["L . L", "L L L"], 0, [_fx(K.CONDUCTIVE, 2)]))
	s.append(_spell(&"jolt", "Jolt", ["L L L", ". . L"], 4, []))
	s.append(_spell(&"surge", "Surge", ["L L L", ". L ."], 2, [_fx(K.OVERLOAD, 1, 1)]))
	# Adjacent spread comes from the existing Conductive splash rule.
	s.append(_spell(&"chain_lightning", "Chain Lightning",
			[". . L L", ". L L .", "L L L L", ". L L .", "L L . ."], 8,
			[_fx(K.CONDUCTIVE, 1)]))
	s.append(_spell(&"thunderclap", "Thunderclap",
			["L . . . L", "L L . L L", ". L L L .", ". . L . .", ". . L . ."], 12,
			[_fx(K.OVERLOAD, 2, 2)]))
	# "Up to 3 enemies" is approximated as all enemies.
	s.append(_spell(&"static_field", "Static Field", ["L . L . L", "L L L L L"], 0,
			[_fx(K.CONDUCTIVE, 2)], T.ALL_HOSTILE))
	s.append(_spell(&"thunderhead", "Thunderhead",
			[". . L L L . .", ". L L L L L .", "L L L L L L L", ". . . L L . .",
			". . L L . . .", ". . . L L . .", ". . L L . . ."],
			20, [_fx(K.CONDUCTIVE, 3), _fx(K.OVERLOAD, 3, 3)], T.ALL_HOSTILE))
	s.append(_spell(&"judgment_bolt", "Judgment Bolt",
			[". . . . L L L", ". . . L L L .", ". . L L L . .", ". L L L L L L",
			". . . L L L .", ". . L L L . .", ". L L . . . ."],
			30, [_fx(K.OVERLOAD, 3, 4)]))

	# ---------------- Dark ----------------
	s.append(_spell(&"gloom", "Gloom", ["D D", "D D", "D ."], 2, [_fx(K.DECAY, 2)]))
	s.append(_spell(&"wither", "Wither", ["D . .", "D . .", "D D D"], 0, [_fx(K.DECAY, 3)]))
	s.append(_spell(&"leech", "Leech", ["D D D", "D . ."], 1,
			[_fx(K.DECAY, 1), _fx(K.HEAL, 3)]))
	s.append(_spell(&"shadow_claw", "Shadow Claw", [". D D", "D D .", ". D ."], 4,
			[_fx(K.DECAY, 1)]))
	s.append(_spell(&"blight", "Blight",
			[". D D D .", "D D . D D", "D D D D .", ". D D . ."], 3, [_fx(K.DECAY, 4)]))
	s.append(_spell(&"hollow_maw", "Hollow Maw",
			["D . D . D", "D D D D D", "D . . . D", "D . . . D", "D D D D D"], 6,
			[_fx(K.DECAY, 2), _fx(K.HEAL, 6)]))
	# TODO: Corruption +1 has no spell effect kind yet.
	s.append(_spell(&"waning_crescent", "Waning Crescent",
			[". D D D .", "D D . . .", "D . . . .", "D D . . .", ". D D D ."], 3,
			[_fx(K.DECAY, 2)]))
	s.append(_spell(&"eclipse", "Eclipse",
			[". . D D D . .", ". D D . D D .", "D D . . . D D", "D . . . . . D",
			"D D . . . D D", ". D D . D D .", ". . D D D . ."],
			8, [_fx(K.DECAY, 8)]))
	s.append(_spell(&"abyssal_maw", "Abyssal Maw",
			["D . D . D . D", "D D D D D D D", "D . . . . . D", "D . . . . . D",
			"D . . . . . D", "D D D D D D D", "D . D . D . D"],
			10, [_fx(K.DECAY, 5), _fx(K.HEAL, 12)]))
	return s
