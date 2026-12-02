class_name MinorEnemyLibrary
extends RefCounted
# Zone 1 minor enemies by primary terrain. Built in code (skills + weak/strong).
# Rule: weaknesses.size() > strengths.size(). No weak/strong overlap.
# Counts are mixed on purpose (1/0, 2/0, 3/0, 2/1, 3/1, 3/2, 4/1, 4/2, 5/1).
# The elements still follow the creature: ice bodies resist Ice, straw burns, and so on.
# Attack tiers by area: None/Snow mostly Light (few Medium);
# Forest/Desert mostly Medium (few Light); Volcano Heavy + Medium balance.
# Banner names come from SkillDefinition.minor_*: Feather Flick / Swift Cut /
# Steady Strike / Crushing Blow / Cataclysm Smash, the ailment name, Recovery, or
# Attack/Defense/Speed Up/Down. Skill ids stay unique.

const E := Elements.Element
const A := AilmentTypes.Ailment
const Tier := SkillDefinition.AttackTier
const TK := SkillDefinition.TargetKind

static func pool_for_primary(primary: String) -> Array[EnemyDefinition]:
	match primary.strip_edges():
		"Snow":
			return _snow()
		"Forest":
			return _forest()
		"Desert":
			return _desert()
		"Volcano":
			return _volcano()
		_:
			return _none()

static func human_bandit() -> EnemyDefinition:
	return _make("Human Bandit", Color(0.55, 0.35, 0.28), [E.FIRE, E.LIGHTNING], [], [
		SkillDefinition.minor_attack(&"bandit_slash", Tier.LIGHT),
		SkillDefinition.minor_support(&"dirty_feint", TK.HOSTILE, 1, false, 3),
		SkillDefinition.minor_attack(&"quick_stab", Tier.LIGHT),
	], {"hp": 0.95, "atk": 1.05, "def": 0.90, "spd": 1.05})

static func _none() -> Array[EnemyDefinition]:
	# Mostly Light; only Field Slime keeps Medium.
	return [
		human_bandit(),
		_make("Stray Dog", Color(0.45, 0.4, 0.35), [E.ICE], [], [
			SkillDefinition.minor_attack(&"nip", Tier.LIGHT),
			SkillDefinition.minor_ailment(&"hobble", A.SLOW, 3),
		], {"hp": 0.80, "atk": 1.00, "def": 0.75, "spd": 1.25}),
		_make("Field Slime", Color(0.35, 0.65, 0.35), [E.FIRE, E.WIND, E.LIGHTNING], [E.EARTH], [
			SkillDefinition.minor_attack(&"blob_slap", Tier.MEDIUM),
			SkillDefinition.minor_heal(&"ooze_mend", 10),
		], {"hp": 1.25, "atk": 0.90, "def": 1.15, "spd": 0.75}),
		_make("Scarecrow Scout", Color(0.7, 0.6, 0.3), [E.FIRE, E.LIGHTNING], [E.WIND], [
			SkillDefinition.minor_support(&"rattle", TK.HOSTILE, 2, false, 3),
			SkillDefinition.minor_attack(&"straw_jab", Tier.LIGHT),
		], {"hp": 0.75, "atk": 0.95, "def": 0.70, "spd": 1.15}),
		_make("Road Wisp", Color(0.75, 0.85, 1.0), [E.DARK, E.EARTH, E.ICE], [E.LIGHTNING, E.WIND], [
			SkillDefinition.minor_attack(&"spark_touch", Tier.LIGHT),
			SkillDefinition.minor_ailment(&"static_snap", A.SHOCK, 3),
		], {"hp": 0.70, "atk": 1.10, "def": 0.65, "spd": 1.30}),
		_make("Carrion Crow", Color(0.2, 0.2, 0.25), [E.LIGHTNING], [], [
			SkillDefinition.minor_attack(&"peck", Tier.LIGHT),
			SkillDefinition.minor_attack(&"peck2", Tier.LIGHT),
			SkillDefinition.minor_ailment(&"mark_prey", A.EXPOSE, 3),
		], {"hp": 0.85, "atk": 1.00, "def": 0.80, "spd": 1.20}),
	]

static func _snow() -> Array[EnemyDefinition]:
	# Mostly Light; only Ice Golem keeps Medium.
	return [
		_make("Frost Hare", Color(0.85, 0.9, 1.0), [E.FIRE, E.EARTH], [E.ICE], [
			SkillDefinition.minor_attack(&"frost_nip", Tier.LIGHT),
			SkillDefinition.minor_ailment(&"chill_bind", A.SLOW, 3),
			SkillDefinition.minor_attack(&"frost_nip2", Tier.LIGHT),
		], {"hp": 0.75, "atk": 1.05, "def": 0.70, "spd": 1.35}),
		_make("Ice Golem Shard", Color(0.55, 0.7, 0.9), [E.FIRE, E.LIGHTNING, E.WIND, E.DARK], [E.ICE, E.EARTH], [
			SkillDefinition.minor_attack(&"shard_slam", Tier.MEDIUM),
			SkillDefinition.minor_support(&"ice_armor", TK.SELF, 1, true, 3),
		], {"hp": 1.30, "atk": 0.95, "def": 1.35, "spd": 0.65}),
		_make("Snow Stalker", Color(0.7, 0.75, 0.8), [E.FIRE, E.EARTH, E.LIGHTNING], [], [
			SkillDefinition.minor_attack(&"ambush", Tier.LIGHT),
			SkillDefinition.minor_ailment(&"sapping_cold", A.WEAKEN, 3),
		], {"hp": 0.95, "atk": 1.15, "def": 0.90, "spd": 1.15}),
		_make("Glacier Slug", Color(0.5, 0.7, 0.75), [E.FIRE, E.WIND, E.LIGHTNING, E.EARTH], [E.ICE], [
			SkillDefinition.minor_ailment(&"toxic_melt", A.POISON, 3),
			SkillDefinition.minor_heal(&"glacial_ooze", 12),
		], {"hp": 1.20, "atk": 0.85, "def": 1.10, "spd": 0.60}),
		_make("Rime Bat", Color(0.6, 0.65, 0.8), [E.FIRE, E.LIGHTNING, E.EARTH], [E.ICE, E.WIND], [
			SkillDefinition.minor_attack(&"rime_bite", Tier.LIGHT),
			SkillDefinition.minor_ailment(&"wing_shock", A.SHOCK, 3),
		], {"hp": 0.70, "atk": 1.00, "def": 0.70, "spd": 1.40}),
		_make("Frozen Marionette", Color(0.75, 0.8, 0.9), [E.FIRE, E.LIGHTNING, E.EARTH, E.WIND], [E.ICE, E.DARK], [
			SkillDefinition.minor_support(&"cut_strings", TK.HOSTILE, 0, false, 3),
			SkillDefinition.minor_attack(&"puppet_slash", Tier.LIGHT),
		], {"hp": 0.90, "atk": 0.95, "def": 0.95, "spd": 1.00}),
	]

static func _forest() -> Array[EnemyDefinition]:
	# Mostly Medium; Canopy Sprite + Venom Asp keep Light.
	return [
		_make("Thorn Boar", Color(0.45, 0.55, 0.3), [E.FIRE, E.ICE], [E.EARTH], [
			SkillDefinition.minor_attack(&"gore", Tier.MEDIUM),
			SkillDefinition.minor_support(&"frenzy", TK.SELF, 0, true, 3),
		], {"hp": 1.15, "atk": 1.25, "def": 1.05, "spd": 0.90}),
		_make("Canopy Sprite", Color(0.4, 0.8, 0.5), [E.DARK, E.FIRE, E.ICE, E.EARTH], [E.WIND], [
			SkillDefinition.minor_heal(&"leaf_balm", 14),
			SkillDefinition.minor_attack(&"thorn_dart", Tier.LIGHT),
		], {"hp": 0.80, "atk": 0.85, "def": 0.80, "spd": 1.20}),
		_make("Rootbound Horror", Color(0.35, 0.4, 0.25), [E.FIRE, E.ICE, E.LIGHTNING], [E.EARTH, E.DARK], [
			SkillDefinition.minor_ailment(&"entangle", A.SLOW, 3),
			SkillDefinition.minor_attack(&"root_lash", Tier.MEDIUM),
		], {"hp": 1.20, "atk": 1.05, "def": 1.20, "spd": 0.70}),
		_make("Venom Asp", Color(0.3, 0.55, 0.35), [E.ICE, E.FIRE], [], [
			SkillDefinition.minor_ailment(&"venom", A.POISON, 3),
			SkillDefinition.minor_attack(&"fang", Tier.LIGHT),
		], {"hp": 0.85, "atk": 1.10, "def": 0.85, "spd": 1.15}),
		_make("Owlkin Stalker", Color(0.4, 0.35, 0.3), [E.LIGHTNING, E.FIRE, E.ICE], [E.DARK], [
			SkillDefinition.minor_ailment(&"expose_prey", A.EXPOSE, 3),
			SkillDefinition.minor_attack(&"talon", Tier.MEDIUM),
		], {"hp": 0.90, "atk": 1.15, "def": 0.85, "spd": 1.20}),
		_make("Moss Golem", Color(0.3, 0.5, 0.3), [E.FIRE, E.WIND, E.LIGHTNING, E.ICE, E.DARK], [E.EARTH], [
			SkillDefinition.minor_attack(&"boulder_fist", Tier.MEDIUM),
			SkillDefinition.minor_support(&"moss_shell", TK.SELF, 1, true, 3),
		], {"hp": 1.35, "atk": 0.95, "def": 1.40, "spd": 0.60}),
	]

static func _desert() -> Array[EnemyDefinition]:
	# Mostly Medium; Mirage Jackal + Dust Wraith keep Light.
	return [
		_make("Dune Scarab", Color(0.7, 0.55, 0.25), [E.ICE, E.WIND, E.LIGHTNING], [E.FIRE, E.EARTH], [
			SkillDefinition.minor_attack(&"carapace_bash", Tier.MEDIUM),
			SkillDefinition.minor_support(&"harden", TK.SELF, 1, true, 3),
		], {"hp": 1.20, "atk": 1.00, "def": 1.30, "spd": 0.80}),
		_make("Sand Serpent", Color(0.8, 0.65, 0.35), [E.ICE, E.LIGHTNING], [E.FIRE], [
			SkillDefinition.minor_ailment(&"sand_venom", A.POISON, 3),
			SkillDefinition.minor_attack(&"coil_strike", Tier.MEDIUM),
		], {"hp": 1.00, "atk": 1.15, "def": 0.95, "spd": 1.10}),
		_make("Mirage Jackal", Color(0.75, 0.6, 0.4), [E.ICE, E.EARTH, E.DARK], [], [
			SkillDefinition.minor_attack(&"mirage_bite", Tier.LIGHT),
			SkillDefinition.minor_support(&"heat_haze", TK.SELF, 2, true, 3),
		], {"hp": 0.85, "atk": 1.05, "def": 0.80, "spd": 1.35}),
		_make("Cactus Brute", Color(0.4, 0.65, 0.3), [E.FIRE, E.ICE], [], [
			SkillDefinition.minor_attack(&"spine_crash", Tier.MEDIUM),
			SkillDefinition.minor_ailment(&"needle_mark", A.EXPOSE, 3),
		], {"hp": 1.25, "atk": 1.20, "def": 1.15, "spd": 0.75}),
		_make("Dust Wraith", Color(0.65, 0.6, 0.5), [E.LIGHTNING, E.ICE, E.EARTH, E.FIRE, E.WIND], [E.DARK], [
			SkillDefinition.minor_ailment(&"withering_dust", A.WEAKEN, 3),
			SkillDefinition.minor_attack(&"dust_claw", Tier.LIGHT),
		], {"hp": 0.75, "atk": 1.00, "def": 0.70, "spd": 1.25}),
		_make("Sunbaked Skeleton", Color(0.9, 0.85, 0.7), [E.EARTH, E.ICE, E.WIND, E.LIGHTNING], [E.FIRE, E.DARK], [
			SkillDefinition.minor_attack(&"bone_swing", Tier.MEDIUM),
			SkillDefinition.minor_heal(&"bone_mend", 12),
		], {"hp": 1.05, "atk": 1.05, "def": 1.00, "spd": 0.95}),
	]

static func _volcano() -> Array[EnemyDefinition]:
	# Heavy + Medium balance (no Light).
	return [
		_make("Magma Beetle", Color(0.85, 0.35, 0.15), [E.ICE, E.WIND, E.LIGHTNING], [E.FIRE], [
			SkillDefinition.minor_attack(&"magma_ram", Tier.MEDIUM),
			SkillDefinition.minor_attack(&"eruption_horn", Tier.HEAVY),
			SkillDefinition.minor_support(&"shell_heat", TK.SELF, 1, true, 3),
		], {"hp": 1.20, "atk": 1.15, "def": 1.25, "spd": 0.80}),
		_make("Ember Imp", Color(0.95, 0.4, 0.2), [E.ICE, E.EARTH, E.WIND], [E.FIRE], [
			SkillDefinition.minor_attack(&"ember_poke", Tier.MEDIUM),
			SkillDefinition.minor_support(&"kindle", TK.SELF, 0, true, 3),
		], {"hp": 0.70, "atk": 1.15, "def": 0.65, "spd": 1.40}),
		_make("Ash Elemental", Color(0.45, 0.4, 0.4), [E.ICE, E.WIND, E.EARTH], [E.FIRE], [
			SkillDefinition.minor_attack(&"ash_blast", Tier.HEAVY),
			SkillDefinition.minor_ailment(&"choking_ash", A.WEAKEN, 3),
		], {"hp": 1.05, "atk": 1.10, "def": 0.95, "spd": 1.00}),
		_make("Obsidian Crab", Color(0.2, 0.2, 0.25), [E.ICE, E.LIGHTNING, E.WIND, E.DARK], [E.EARTH], [
			SkillDefinition.minor_attack(&"obsidian_pinch", Tier.MEDIUM),
			SkillDefinition.minor_support(&"glass_shell", TK.SELF, 1, true, 3),
		], {"hp": 1.30, "atk": 1.00, "def": 1.45, "spd": 0.55}),
		_make("Lava Skitter", Color(0.9, 0.45, 0.15), [E.ICE, E.WIND], [E.FIRE], [
			SkillDefinition.minor_attack(&"skitter_bite", Tier.MEDIUM),
			SkillDefinition.minor_ailment(&"spark_frenzy", A.SHOCK, 3),
		], {"hp": 0.75, "atk": 1.05, "def": 0.75, "spd": 1.35}),
		_make("Cinder Drake Pup", Color(0.8, 0.3, 0.2), [E.ICE, E.EARTH, E.LIGHTNING, E.DARK], [E.FIRE, E.WIND], [
			SkillDefinition.minor_attack(&"cinder_breath", Tier.HEAVY),
			SkillDefinition.minor_support(&"drake_rage", TK.SELF, 0, true, 3),
		], {"hp": 1.15, "atk": 1.30, "def": 1.05, "spd": 1.05}),
	]

## mults: {hp, atk, def, spd} relative to level curve (1.0 = average).
static func _make(display_name: String, color: Color, weak: Array, strong: Array,
		skills: Array, mults: Dictionary = {}) -> EnemyDefinition:
	var e := EnemyDefinition.new()
	e.display_name = display_name
	e.rank = EnemyDefinition.Rank.MINOR
	e.max_hp = 60
	e.level = 1
	e.attack = 4
	e.defence = 2
	e.speed = 3.0
	e.art_name = _art_for(display_name)
	e.placeholder_color = color
	e.hp_mult = float(mults.get("hp", 1.0))
	e.attack_mult = float(mults.get("atk", 1.0))
	e.defence_mult = float(mults.get("def", 1.0))
	e.speed_mult = float(mults.get("spd", 1.0))
	e.elemental_weaknesses = _to_int_array(weak)
	e.elemental_strengths = _to_int_array(strong)
	if e.elemental_weaknesses.size() <= e.elemental_strengths.size():
		push_error("MinorEnemyLibrary: %s needs more weaknesses than strengths" % display_name)
	for element in e.elemental_weaknesses:
		if element in e.elemental_strengths:
			push_error("MinorEnemyLibrary: %s lists %s as both weak and strong" % [display_name, element])
	for s in skills:
		if s is SkillDefinition:
			e.skills.append(s)
	return e

static func _art_for(display_name: String) -> String:
	# Basename only; AssetLookup appends .png/.webp under assets/enemies/.
	var key := display_name.strip_edges().to_lower().replace(" ", "_")
	if key.begins_with("the_"):
		key = key.substr(4)
	return "enemy_%s" % key

static func _to_int_array(raw: Array) -> Array[int]:
	var out: Array[int] = []
	for v in raw:
		out.append(int(v))
	return out
