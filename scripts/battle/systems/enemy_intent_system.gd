class_name EnemyIntentSystem
extends RefCounted

const K := SkillEffect.Kind
const LAST_NON_ATTACK_KEY := "last_non_attack"

static func pick_skill(def: EnemyDefinition, turn: int,
		caster: CombatantState = null) -> SkillDefinition:
	if def == null or def.skills.is_empty():
		return null
	var skill: SkillDefinition = def.skills[(maxi(turn, 1) - 1) % def.skills.size()]
	# Minors: a buff, heal, or ailment cannot follow another one, and the same
	# effect cannot repeat until MINOR_EFFECT_RECAST_COOLDOWN rounds have passed.
	if caster != null and not caster.is_player and caster.behavior_id == &"" \
			and (_effect_on_cooldown(caster, skill, turn) or _repeats_non_attack(caster, skill)):
		return _filler_attack(def, skill)
	return skill

static func effect_keys(skill: SkillDefinition) -> Array[String]:
	var keys: Array[String] = []
	if skill == null:
		return keys
	for fx in skill.effects:
		match fx.kind:
			K.STAT_BUFF:
				keys.append("buff_%d" % clampi(fx.amount, 0, 2))
			K.STAT_DEBUFF:
				keys.append("debuff_%d" % clampi(fx.amount, 0, 2))
			K.APPLY_AILMENT:
				keys.append("ailment_%d" % fx.amount)
	return keys

static func _repeats_non_attack(caster: CombatantState, skill: SkillDefinition) -> bool:
	if skill == null or skill.kind == SkillDefinition.SkillKind.ATTACK:
		return false
	return int(caster.ai_effect_last_turn.get(LAST_NON_ATTACK_KEY, 0)) == 1


static func _effect_on_cooldown(caster: CombatantState, skill: SkillDefinition, turn: int) -> bool:
	var cd := BattleConfig.MINOR_EFFECT_RECAST_COOLDOWN
	for key in effect_keys(skill):
		var last: int = int(caster.ai_effect_last_turn.get(key, -9999))
		if turn - last < cd:
			return true
	return false

static func _filler_attack(def: EnemyDefinition, blocked: SkillDefinition) -> SkillDefinition:
	for s in def.skills:
		if s != null and s.kind == SkillDefinition.SkillKind.ATTACK and s != blocked:
			return s
	for s in def.skills:
		if s != null and s.kind == SkillDefinition.SkillKind.ATTACK:
			return s
	return SkillDefinition.make_attack(&"minor_filler_strike", "Strike",
			SkillDefinition.AttackTier.LIGHT)

static func mark_effects_cast(caster: CombatantState, skill: SkillDefinition, turn: int) -> void:
	if caster == null or skill == null or caster.is_player or caster.behavior_id != &"":
		return
	caster.ai_effect_last_turn[LAST_NON_ATTACK_KEY] = \
			0 if skill.kind == SkillDefinition.SkillKind.ATTACK else 1
	for key in effect_keys(skill):
		caster.ai_effect_last_turn[key] = turn

# {"name", "kind", "damage", "heal", "skill"}
static func get_intent(def: EnemyDefinition, turn: int,
		caster: CombatantState = null) -> Dictionary:
	return get_intent_from_skill(pick_skill(def, turn, caster), caster)

static func get_intent_from_skill(skill: SkillDefinition,
		caster: CombatantState = null) -> Dictionary:
	if skill == null:
		return {"name": "Stands still", "kind": "", "damage": 0, "heal": 0, "skill": null}
	var damage := 0
	var heal := 0
	var kind_name: String = str(SkillDefinition.SkillKind.keys()[skill.kind])
	match skill.kind:
		SkillDefinition.SkillKind.ATTACK:
			damage = preview_attack_damage(skill, caster)
			kind_name = "ATTACK/%s" % skill.tier_label()
		SkillDefinition.SkillKind.HEAL:
			heal = SkillResolver.heal_amount_for(caster)
		SkillDefinition.SkillKind.SUPPORT:
			kind_name = "SUPPORT"
		SkillDefinition.SkillKind.STATUS_AILMENT:
			kind_name = "AILMENT"
	return {
		"name": skill.display_name,
		"kind": kind_name,
		"damage": damage,
		"heal": heal,
		"skill": skill,
	}

## Expected-value attack preview (no defence/random); used by intent UI.
static func preview_attack_damage(skill: SkillDefinition, caster: CombatantState,
		power_mult: float = 1.0) -> int:
	if skill == null:
		return 0
	var role_c := BattleBalance.skill_role_coefficient(skill.attack_tier)
	var level := caster.level if caster != null else 1
	var atk := float(caster.attack) if caster != null else float(BattleBalance.enemy_attack(level))
	var raw := BattleBalance.core_damage(role_c, level, atk, false)
	if caster != null:
		raw *= caster.attack_multiplier
	raw *= maxf(0.0, power_mult)
	return maxi(0, ceili(raw))
