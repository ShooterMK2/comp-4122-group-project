class_name EnemyIntentSystem
extends RefCounted

static func pick_skill(def: EnemyDefinition, turn: int) -> SkillDefinition:
	if def == null or def.skills.is_empty():
		return null
	return def.skills[(maxi(turn, 1) - 1) % def.skills.size()]

# {"name", "kind", "damage", "heal", "skill"}
static func get_intent(def: EnemyDefinition, turn: int,
		caster: CombatantState = null) -> Dictionary:
	return get_intent_from_skill(pick_skill(def, turn), caster)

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
			heal = skill.heal_amount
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
