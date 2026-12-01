class_name DamageCalculator
extends RefCounted

# Spell damage uses BattleBalance role coef × P(L) × ATK/ATK_ref, then shared
# multipliers. Effect bonuses stay flat (already P-scaled by callers) after.
static func finalize(raw: float, attacker: CombatantState,
		defender: CombatantState = null, element: int = Elements.Element.NONE,
		other_multiplier: float = BattleConfig.OTHER_MULTIPLIER_DEFAULT,
		terrain: TerrainDefinition = null, flat_bonus: float = 0.0) -> int:
	var role_c := BattleBalance.spell_role_coefficient(raw)
	var base := BattleBalance.core_damage(role_c, attacker.level, float(attacker.attack),
			attacker.is_player)
	base *= attacker.attack_multiplier * _attack_multiplier(attacker, element, terrain)
	base *= attacker.damage_output_multiplier
	base *= _element_spell_multiplier(attacker, element)
	return _apply_multipliers(base, attacker, defender, element, other_multiplier,
		terrain, flat_bonus)

static func _apply_multipliers(base: float, attacker: CombatantState,
		defender: CombatantState, element: int,
		other_multiplier: float, terrain: TerrainDefinition = null,
		flat_bonus: float = 0.0) -> int:
	var defence_multiplier := defence_multiplier_of(attacker, defender, element, terrain)
	var elemental_multiplier := elemental_multiplier_of(defender, element)
	var random_multiplier := randf_range(
		BattleConfig.DAMAGE_RANDOM_MIN, BattleConfig.DAMAGE_RANDOM_MAX)
	var broken_multiplier := broken_multiplier_of(defender)
	var weaken_multiplier := attacker.outgoing_ailment_multiplier()
	var overlevel_multiplier := overlevel_multiplier_of(attacker, defender)
	var taken_multiplier := 1.0
	if defender != null:
		taken_multiplier = defender.damage_taken_multiplier
	var gem_multiplier := 1.0
	if attacker != null and attacker.is_player and RunState.has_full_gem:
		if RunState.pending_encounter_tier == &"boss" or RunState.pending_is_zone_finale:
			gem_multiplier = 1.5
	return maxi(0, ceili((base * other_multiplier * defence_multiplier
		* elemental_multiplier * random_multiplier * weaken_multiplier
		* overlevel_multiplier * taken_multiplier * gem_multiplier + flat_bonus) * broken_multiplier))

## Soft combat penalty when fighting above your level (gap harsh ~18).
## Uses encounter level stored on the player as compare_level.
static func overlevel_multiplier_of(attacker: CombatantState, defender: CombatantState) -> float:
	if attacker == null or defender == null:
		return 1.0
	if attacker.is_player and not defender.is_player:
		var gap := LevelProgression.overlevel_gap(attacker.level, attacker.compare_level)
		return LevelProgression.player_damage_mult(gap)
	if not attacker.is_player and defender.is_player:
		var gap2 := LevelProgression.overlevel_gap(defender.level, defender.compare_level)
		return LevelProgression.damage_taken_mult(gap2)
	return 1.0

static func basic_attack(tile_count: int, attacker: CombatantState,
		defender: CombatantState = null, terrain: TerrainDefinition = null) -> int:
	# Basic attack: tiles × 0.25 expressed as a fraction of medium-hit P(L).
	var role_c := float(tile_count) * BattleConfig.BASIC_DAMAGE_PER_TILE / 5.0
	var base := BattleBalance.core_damage(role_c, attacker.level, float(attacker.attack),
			attacker.is_player)
	base *= attacker.attack_multiplier
	base *= _attack_multiplier(attacker, Elements.Element.NONE, terrain)
	base *= attacker.damage_output_multiplier
	return _apply_multipliers(base, attacker, defender, Elements.Element.NONE,
		BattleConfig.OTHER_MULTIPLIER_DEFAULT, terrain)

static func explain_basic_attack(tile_count: int, attacker: CombatantState,
		defender: CombatantState, terrain: TerrainDefinition = null) -> Dictionary:
	var role_c := float(tile_count) * BattleConfig.BASIC_DAMAGE_PER_TILE / 5.0
	var attack_terrain: float = _attack_multiplier(attacker, Elements.Element.NONE, terrain)
	var base := BattleBalance.core_damage(role_c, attacker.level, float(attacker.attack),
			attacker.is_player)
	base *= attacker.attack_multiplier * attack_terrain
	base *= attacker.damage_output_multiplier
	var defence: float = defence_multiplier_of(attacker, defender, Elements.Element.NONE, terrain)
	var elemental: float = elemental_multiplier_of(defender, Elements.Element.NONE)
	var expected_random: float = (BattleConfig.DAMAGE_RANDOM_MIN
		+ BattleConfig.DAMAGE_RANDOM_MAX) * 0.5
	var broken_multiplier := 1.0
	if defender.is_broken():
		broken_multiplier += BattleConfig.BREAK_DAMAGE_BONUS
	var expected := maxi(0, ceili(
		(base * defence * elemental * expected_random) * broken_multiplier))
	return {
		"damage": ceili(tile_count * BattleConfig.BASIC_DAMAGE_PER_TILE),
		"tiles": tile_count,
		"effective_attack": float(attacker.attack),
		"attack_factor": role_c,
		"attack": attacker.attack_multiplier,
		"ultimate": attacker.damage_output_multiplier,
		"attack_terrain": attack_terrain,
		"base": base,
		"other": BattleConfig.OTHER_MULTIPLIER_DEFAULT,
		"defence": defence,
		"elemental": elemental,
		"break": 1.0,
		"random": expected_random,
		"expected": expected,
	}

static func explain_spell(raw: float, attacker: CombatantState,
		defender: CombatantState, element: int, other_multiplier: float,
		terrain: TerrainDefinition = null) -> Dictionary:
	var role_c := BattleBalance.spell_role_coefficient(raw)
	var attack_terrain: float = _attack_multiplier(attacker, element, terrain)
	var base := BattleBalance.core_damage(role_c, attacker.level, float(attacker.attack),
			attacker.is_player)
	base *= attacker.attack_multiplier * attack_terrain
	base *= attacker.damage_output_multiplier
	base *= _element_spell_multiplier(attacker, element)
	var defence: float = defence_multiplier_of(attacker, defender, element, terrain)
	var elemental: float = elemental_multiplier_of(defender, element)
	var expected_random: float = (BattleConfig.DAMAGE_RANDOM_MIN
		+ BattleConfig.DAMAGE_RANDOM_MAX) * 0.5
	var broken_multiplier := 1.0
	if defender.is_broken():
		broken_multiplier += BattleConfig.BREAK_DAMAGE_BONUS
	var taken := defender.damage_taken_multiplier if defender != null else 1.0
	var expected := maxi(0, ceili(
		(base * other_multiplier * defence * elemental * expected_random * taken)
		* broken_multiplier))
	return {
		"damage": raw,
		"base": base,
		"effective_attack": float(attacker.attack),
		"attack_factor": role_c,
		"attack": attacker.attack_multiplier,
		"ultimate": attacker.damage_output_multiplier,
		"attack_terrain": attack_terrain,
		"other": other_multiplier,
		"defence": defence,
		"elemental": elemental,
		"break": 1.0,
		"random": expected_random,
		"expected": expected,
	}

static func broken_multiplier_of(defender: CombatantState) -> float:
	if defender != null and defender.is_broken():
		return 1.0 + BattleConfig.BREAK_DAMAGE_BONUS
	return 1.0

static func defence_multiplier_of(attacker: CombatantState, defender: CombatantState,
		element: int = Elements.Element.NONE, terrain: TerrainDefinition = null) -> float:
	if attacker == null or defender == null:
		return 1.0
	var effective_attack: float = maxf(1.0,
		attacker.attack * attacker.attack_multiplier)
	var effective_defence: float = maxf(0.0,
		defender.defence * defender.defence_multiplier)
	if terrain != null:
		# Flat DEF terrain applies only when the player is defending.
		effective_defence *= terrain.defence_multiplier_for(defender.is_player)
	var compared_defence: float = effective_defence \
		* BattleConfig.DEFENCE_REFERENCE_ATTACK / effective_attack
	return BattleConfig.DEFENCE_MULTIPLIER_BASE / (
		BattleConfig.DEFENCE_MULTIPLIER_BASE + compared_defence)

static func _attack_multiplier(attacker: CombatantState, element: int,
		terrain: TerrainDefinition) -> float:
	if terrain == null or attacker == null:
		return 1.0
	# Element ATK terrain applies only when the player is attacking.
	return terrain.attack_multiplier_for(element, attacker.is_player)

static func _element_spell_multiplier(attacker: CombatantState, element: int) -> float:
	if attacker == null or attacker.element_spell_damage_mult.is_empty():
		return 1.0
	return 1.0 + float(attacker.element_spell_damage_mult.get(element, 0.0))

static func elemental_multiplier_of(defender: CombatantState, element: int) -> float:
	if defender == null or element == Elements.Element.NONE:
		return BattleConfig.ELEMENTAL_MULTIPLIER_DEFAULT
	if element in defender.elemental_weaknesses:
		return BattleConfig.ELEMENTAL_MULTIPLIER_COUNTERED
	if element in defender.elemental_strengths:
		return BattleConfig.ELEMENTAL_MULTIPLIER_COUNTERING
	return BattleConfig.ELEMENTAL_MULTIPLIER_DEFAULT
