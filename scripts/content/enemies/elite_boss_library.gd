class_name EliteBossLibrary
extends RefCounted
# Elite pack (Noble Knight + Soldiers) and Boss (Inferno Being).

const E := Elements.Element
const A := AilmentTypes.Ailment
const Tier := SkillDefinition.AttackTier
const TK := SkillDefinition.TargetKind

static func noble_knight() -> EnemyDefinition:
	return _make("The Noble Knight", EnemyDefinition.Rank.ELITE, &"noble_knight",
			Color(0.72, 0.68, 0.55),
			[E.ICE, E.EARTH, E.DARK], [E.LIGHTNING], [
				SkillDefinition.make_attack(&"knight_light1", "Knight Slash", Tier.LIGHT),
				SkillDefinition.make_attack(&"knight_light2", "Knight Slash", Tier.LIGHT),
				SkillDefinition.make_attack(&"knight_light3", "Knight Slash", Tier.LIGHT),
				SkillDefinition.make_attack(&"knight_medium", "Knight Crush", Tier.MEDIUM),
			], {"hp": 1.45, "atk": 1.25, "def": 1.30, "spd": 0.95})

static func soldier_i() -> EnemyDefinition:
	return _make("Soldier I", EnemyDefinition.Rank.MINOR, &"soldier_i",
			Color(0.55, 0.42, 0.32),
			[E.FIRE, E.ICE, E.LIGHTNING], [E.WIND], [
				SkillDefinition.make_support(&"sol_i_rally", "Rally Atk", TK.ALLY_ELITE, [
					SkillEffect.stat_buff(0, 3),
				]),
				SkillDefinition.make_attack(&"sol_i_vl1", "Skirmish", Tier.VERY_LIGHT),
				SkillDefinition.make_attack(&"sol_i_vl2", "Skirmish", Tier.VERY_LIGHT),
				SkillDefinition.make_attack(&"sol_i_vl3", "Skirmish", Tier.VERY_LIGHT),
				SkillDefinition.make_attack(&"sol_i_light", "Pike Jab", Tier.LIGHT),
			], {"hp": 0.90, "atk": 0.95, "def": 0.95, "spd": 1.05})

static func soldier_ii() -> EnemyDefinition:
	return _make("Soldier II", EnemyDefinition.Rank.MINOR, &"soldier_ii",
			Color(0.48, 0.50, 0.58),
			[E.ICE, E.EARTH, E.LIGHTNING], [E.DARK], [
				SkillDefinition.make_support(&"sol_ii_guard", "Rally Def", TK.ALLY_ELITE, [
					SkillEffect.stat_buff(1, 3),
				]),
				SkillDefinition.make_attack(&"sol_ii_vl1", "Skirmish", Tier.VERY_LIGHT),
				SkillDefinition.make_attack(&"sol_ii_vl2", "Skirmish", Tier.VERY_LIGHT),
				SkillDefinition.make_attack(&"sol_ii_vl3", "Skirmish", Tier.VERY_LIGHT),
				SkillDefinition.make_attack(&"sol_ii_light", "Shield Bash", Tier.LIGHT),
			], {"hp": 1.00, "atk": 0.90, "def": 1.10, "spd": 0.95})

static func soldier_iii() -> EnemyDefinition:
	return _make("Soldier III", EnemyDefinition.Rank.MINOR, &"soldier_iii",
			Color(0.42, 0.55, 0.45),
			[E.ICE, E.WIND, E.LIGHTNING], [E.EARTH], [
				SkillDefinition.make_support(&"sol_iii_haste", "Rally Spd", TK.ALLY_ELITE, [
					SkillEffect.stat_buff(2, 3),
				]),
				SkillDefinition.make_attack(&"sol_iii_vl1", "Skirmish", Tier.VERY_LIGHT),
				SkillDefinition.make_attack(&"sol_iii_vl2", "Skirmish", Tier.VERY_LIGHT),
				SkillDefinition.make_attack(&"sol_iii_vl3", "Skirmish", Tier.VERY_LIGHT),
				SkillDefinition.make_attack(&"sol_iii_light", "Quick Cut", Tier.LIGHT),
			], {"hp": 0.85, "atk": 1.00, "def": 0.90, "spd": 1.20})

static func inferno_being() -> EnemyDefinition:
	var random_buff := SkillDefinition.make_support(
			&"inferno_random_buff", "Ember Guard", TK.SELF, [])
	return _make("The Inferno Being", EnemyDefinition.Rank.BOSS, &"inferno_being",
			Color(0.85, 0.28, 0.12),
			[E.ICE, E.WIND], [E.FIRE, E.DARK], [
				SkillDefinition.make_attack(&"inf_med1", "Magma Claw", Tier.MEDIUM),
				SkillDefinition.make_attack(&"inf_med2", "Magma Claw", Tier.MEDIUM),
				SkillDefinition.make_attack(&"inf_heavy", "Lava Smash", Tier.HEAVY),
				random_buff,
				SkillDefinition.make_attack(&"inf_med3", "Magma Claw", Tier.MEDIUM),
				SkillDefinition.make_attack(&"inf_med4", "Magma Claw", Tier.MEDIUM),
				SkillDefinition.make_ailment(&"inf_scorch", "Scorching Brand", A.SCORCH,
						BattleConfig.AILMENT_SCORCH_DEFAULT_TURNS),
			], {"hp": 1.70, "atk": 1.35, "def": 1.20, "spd": 0.90})

static func elite_roster() -> Array[EnemyDefinition]:
	return [noble_knight(), soldier_i(), soldier_ii(), soldier_iii()]

static func _make(display_name: String, rank: EnemyDefinition.Rank, behavior: StringName,
		color: Color, weak: Array, strong: Array, skills: Array,
		mults: Dictionary = {}) -> EnemyDefinition:
	var e := EnemyDefinition.new()
	e.display_name = display_name
	e.rank = rank
	e.behavior_id = behavior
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
	if e.elemental_strengths.size() > 0 and e.elemental_weaknesses.is_empty():
		push_error("EliteBossLibrary: %s has strengths but no weakness" % display_name)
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
