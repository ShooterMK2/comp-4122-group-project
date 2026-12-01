class_name SkillDefinition
extends Resource
# Enemy-only action. Not a board spell.

enum SkillKind { ATTACK, HEAL, SUPPORT, STATUS_AILMENT }
# VERY_LIGHT appended so existing .tres numeric tiers stay stable.
enum AttackTier { LIGHT, MEDIUM, HEAVY, VERY_HEAVY, VERY_LIGHT }
enum TargetKind { HOSTILE, SELF, ALLY_ELITE }

@export var id: StringName
@export var display_name: String = ""
@export var kind: SkillKind = SkillKind.ATTACK
@export var target_kind: TargetKind = TargetKind.HOSTILE
@export var attack_tier: AttackTier = AttackTier.MEDIUM
@export var heal_amount: int = 0
@export var effects: Array[SkillEffect] = []

static func make_attack(p_id: StringName, p_name: String, tier: AttackTier) -> SkillDefinition:
	var s := SkillDefinition.new()
	s.id = p_id
	s.display_name = p_name
	s.kind = SkillKind.ATTACK
	s.target_kind = TargetKind.HOSTILE
	s.attack_tier = tier
	return s

static func make_heal(p_id: StringName, p_name: String, amount: int) -> SkillDefinition:
	var s := SkillDefinition.new()
	s.id = p_id
	s.display_name = p_name
	s.kind = SkillKind.HEAL
	s.target_kind = TargetKind.SELF
	s.heal_amount = amount
	return s

static func make_support(p_id: StringName, p_name: String, target: TargetKind,
		p_effects: Array) -> SkillDefinition:
	var s := SkillDefinition.new()
	s.id = p_id
	s.display_name = p_name
	s.kind = SkillKind.SUPPORT
	s.target_kind = target
	for fx in p_effects:
		s.effects.append(fx)
	return s

static func make_ailment(p_id: StringName, p_name: String, ailment: int,
		duration: int) -> SkillDefinition:
	var s := SkillDefinition.new()
	s.id = p_id
	s.display_name = p_name
	s.kind = SkillKind.STATUS_AILMENT
	s.target_kind = TargetKind.HOSTILE
	s.effects.append(SkillEffect.apply_ailment(ailment, duration))
	return s

## Banner names shared by every minor-rank enemy. Elite and boss skills keep their own names.
const MINOR_HEAL_NAME := "Recovery"

static func minor_attack_name(tier: AttackTier) -> String:
	match tier:
		AttackTier.VERY_LIGHT:
			return "Feather Flick"
		AttackTier.LIGHT:
			return "Swift Cut"
		AttackTier.MEDIUM:
			return "Steady Strike"
		AttackTier.HEAVY:
			return "Crushing Blow"
		AttackTier.VERY_HEAVY:
			return "Cataclysm Smash"
	return "Steady Strike"

## stat: 0 ATK, 1 DEF, 2 SPD. One name per direction; the banner does not say who is targeted.
static func minor_support_name(stat: int, is_buff: bool) -> String:
	var label := "Attack"
	if stat == 1:
		label = "Defense"
	elif stat == 2:
		label = "Speed"
	return "%s %s" % [label, "Up" if is_buff else "Down"]

static func minor_attack(p_id: StringName, tier: AttackTier) -> SkillDefinition:
	return make_attack(p_id, minor_attack_name(tier), tier)

static func minor_heal(p_id: StringName, amount: int) -> SkillDefinition:
	return make_heal(p_id, MINOR_HEAL_NAME, amount)

static func minor_ailment(p_id: StringName, ailment: int, duration: int) -> SkillDefinition:
	return make_ailment(p_id, AilmentTypes.ailment_name(ailment), ailment, duration)

static func minor_support(p_id: StringName, target: TargetKind, stat: int,
		is_buff: bool, turns: int) -> SkillDefinition:
	var fx := SkillEffect.stat_buff(stat, turns) if is_buff else SkillEffect.stat_debuff(stat, turns)
	return make_support(p_id, minor_support_name(stat, is_buff), target, [fx])

func tier_power() -> int:
	match attack_tier:
		AttackTier.VERY_LIGHT:
			return BattleConfig.SKILL_ATTACK_POWER_VERY_LIGHT
		AttackTier.LIGHT:
			return BattleConfig.SKILL_ATTACK_POWER_LIGHT
		AttackTier.MEDIUM:
			return BattleConfig.SKILL_ATTACK_POWER_MEDIUM
		AttackTier.HEAVY:
			return BattleConfig.SKILL_ATTACK_POWER_HEAVY
		AttackTier.VERY_HEAVY:
			return BattleConfig.SKILL_ATTACK_POWER_VERY_HEAVY
	return BattleConfig.SKILL_ATTACK_POWER_MEDIUM

func tier_label() -> String:
	match attack_tier:
		AttackTier.VERY_LIGHT:
			return "Very Light"
		AttackTier.LIGHT:
			return "Light"
		AttackTier.MEDIUM:
			return "Medium"
		AttackTier.HEAVY:
			return "Heavy"
		AttackTier.VERY_HEAVY:
			return "Very Heavy"
	return "Medium"
