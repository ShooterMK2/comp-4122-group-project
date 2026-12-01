class_name SkillResolver
extends RefCounted
# Resolves enemy SkillDefinition actions. Does not use SpellResolver / board spells.

const K := SkillEffect.Kind
const A := AilmentTypes.Ailment

# damage = ceil(C_tier * P(L) * ATK/ATK_ref * atk_mult * weaken * defence * random)
# defence_mult uses the same curve as player spells; random uses DAMAGE_RANDOM_MIN/MAX.
static func attack_damage(skill: SkillDefinition, caster: CombatantState,
		defender: CombatantState = null, terrain: TerrainDefinition = null,
		power_mult: float = 1.0) -> int:
	var role_c := BattleBalance.skill_role_coefficient(skill.attack_tier)
	var raw: float = BattleBalance.core_damage(role_c, caster.level, float(caster.attack),
			caster.is_player)
	raw *= caster.attack_multiplier
	raw *= maxf(0.0, power_mult)
	raw *= caster.outgoing_ailment_multiplier()
	if defender != null:
		# Terrain ATK does not apply to enemy skills; player DEF terrain does when defending.
		raw *= DamageCalculator.defence_multiplier_of(
				caster, defender, Elements.Element.NONE, terrain)
	raw *= DamageCalculator.overlevel_multiplier_of(caster, defender)
	raw *= randf_range(BattleConfig.DAMAGE_RANDOM_MIN, BattleConfig.DAMAGE_RANDOM_MAX)
	return maxi(0, ceili(raw))

static func resolve_target(skill: SkillDefinition, caster: CombatantState,
		chosen: CombatantState, state: BattleState) -> CombatantState:
	match skill.target_kind:
		SkillDefinition.TargetKind.SELF:
			return caster
		SkillDefinition.TargetKind.ALLY_ELITE:
			if state != null:
				for e in state.enemies:
					if e != null and not e.is_dead() and e.break_rank == EnemyDefinition.Rank.ELITE:
						return e
			return caster
		_:
			return chosen

static func cast(skill: SkillDefinition, caster: CombatantState, chosen: CombatantState,
		state: BattleState, _log: Array[String], power_mult: float = 1.0) -> int:
	var target := resolve_target(skill, caster, chosen, state)
	var dealt := 0
	var notes: Array[String] = []
	var terrain: TerrainDefinition = state.terrain if state != null else null

	match skill.kind:
		SkillDefinition.SkillKind.ATTACK:
			var dmg := attack_damage(skill, caster, target, terrain, power_mult)
			if dmg > 0:
				var res := target.take_damage(dmg)
				dealt = res["hp"] + res["absorbed"]
			notes.append("%s (%d dmg)" % [skill.tier_label(), dealt])
		SkillDefinition.SkillKind.HEAL:
			var healed := target.heal(heal_amount_for(target))
			notes.append("heals %d HP" % healed)
		SkillDefinition.SkillKind.SUPPORT, SkillDefinition.SkillKind.STATUS_AILMENT:
			pass

	for fx in skill.effects:
		match fx.kind:
			K.STAT_BUFF:
				var buff_turns := fx.amount2 if fx.amount2 > 0 else 3
				target.apply_stat_mod(fx.amount, true, buff_turns)
				notes.append("+%s %d turns" % [["ATK", "DEF", "SPD"][clampi(fx.amount, 0, 2)], buff_turns])
			K.STAT_DEBUFF:
				target.apply_stat_mod(fx.amount, false, fx.amount2)
				notes.append(fx.describe())
			K.APPLY_AILMENT:
				target.apply_ailment(fx.amount, fx.amount2)
				notes.append("applies %s" % fx.describe())

	var on := "itself" if target == caster else target.display_name
	_log.append("%s uses %s on %s%s" % [
		caster.display_name, skill.display_name, on,
		(" | " + ", ".join(notes)) if not notes.is_empty() else ""])
	return dealt

static func heal_amount_for(target: CombatantState) -> int:
	if target == null:
		return 1
	return maxi(1, ceili(float(target.max_hp) * BattleConfig.ENEMY_HEAL_MAX_HP_FRACTION))

static func should_shock_skip(c: CombatantState) -> bool:
	if not c.has_ailment(A.SHOCK):
		return false
	return randf() < BattleConfig.AILMENT_SHOCK_CHANCE
