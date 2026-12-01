class_name BattleBalance
extends RefCounted
## Level-parameterized combat power. Zone 1 samples L in 1..20; formulas are global.

const POWER_AT_L1 := 10.0
const POWER_OFFSET := 10.0
const POWER_EXPONENT := 1.1
const CURVE_SPAN := 19.0  # Zone 1 calibration: L1..L20 → u in 0..1

const PLAYER_BASE_MAX_HP := 100
const PLAYER_BASE_ATTACK := 5
const PLAYER_BASE_DEFENCE := 3
const PLAYER_BASE_SPEED := 4.0

# Flat enough that a 2-pack dies in a few medium hits. Defence no longer
# eats the whole P(L) gain between Woods and Volcano.
const ENEMY_HP_L1 := 42.0
const ENEMY_HP_L20 := 90.0
const ENEMY_ATK_L1 := 8.0
const ENEMY_ATK_L20 := 18.0
const ENEMY_DEF_L1 := 1.0
const ENEMY_DEF_L20 := 6.0
const ENEMY_SPD_L1 := 2.0
const ENEMY_SPD_L20 := 6.0

const RANK_MINOR := 1.0
const RANK_ELITE := 1.8
const RANK_BOSS := 2.5
const PACK_REF_SIZE := 2.0
const TERRAIN_PRESSURE_DEFAULT := 1.0

const TTK_MINOR_MIN := 2.0
const TTK_MINOR_MAX := 4.0
const TTK_ELITE_MIN := 5.0
const TTK_ELITE_MAX := 8.0
const TTK_BOSS_MIN := 8.0
const TTK_BOSS_MAX := 12.0
const SAFETY_MINOR := 1.3
const SAFETY_ELITE := 1.2
const SAFETY_BOSS := 1.1


static func reference_power(level: int) -> float:
	var lv := maxi(1, level)
	return POWER_AT_L1 * pow((float(lv) + POWER_OFFSET) / (1.0 + POWER_OFFSET), POWER_EXPONENT)


static func curve_u(level: int) -> float:
	# Mild superlinear progress along the L1..L20 calibration span; continues past 20.
	var u := maxf(0.0, float(maxi(1, level) - 1) / CURVE_SPAN)
	return pow(u, POWER_EXPONENT)


static func _lerp_curve(l1: float, l20: float, level: int) -> float:
	return l1 + (l20 - l1) * curve_u(level)


static func enemy_max_hp(level: int) -> int:
	return maxi(1, int(round(_lerp_curve(ENEMY_HP_L1, ENEMY_HP_L20, level))))


static func enemy_attack(level: int) -> int:
	return maxi(1, int(round(_lerp_curve(ENEMY_ATK_L1, ENEMY_ATK_L20, level))))


static func enemy_defence(level: int) -> int:
	return maxi(0, int(round(_lerp_curve(ENEMY_DEF_L1, ENEMY_DEF_L20, level))))


static func enemy_speed(level: int) -> float:
	return maxf(0.5, _lerp_curve(ENEMY_SPD_L1, ENEMY_SPD_L20, level))


## Full-budget player combat stats at level (level share applied by grants).
static func curve_player_max_hp(level: int) -> int:
	var lv := maxi(1, level)
	var full := float(PLAYER_BASE_MAX_HP) + _lerp_curve(0.0, 95.0, lv)
	return maxi(1, int(round(PLAYER_BASE_MAX_HP + (full - float(PLAYER_BASE_MAX_HP)) * RunConfig.POWER_BUDGET_LEVEL)))


static func curve_player_attack(level: int) -> int:
	var lv := maxi(1, level)
	var full := float(PLAYER_BASE_ATTACK) + _lerp_curve(0.0, 18.0, lv)
	return maxi(1, int(round(PLAYER_BASE_ATTACK + (full - float(PLAYER_BASE_ATTACK)) * RunConfig.POWER_BUDGET_LEVEL)))


static func curve_player_defence(level: int) -> int:
	var lv := maxi(1, level)
	var full := float(PLAYER_BASE_DEFENCE) + _lerp_curve(0.0, 12.0, lv)
	return maxi(0, int(round(PLAYER_BASE_DEFENCE + (full - float(PLAYER_BASE_DEFENCE)) * RunConfig.POWER_BUDGET_LEVEL)))


static func curve_player_speed(level: int) -> float:
	var lv := maxi(1, level)
	var full := PLAYER_BASE_SPEED + _lerp_curve(0.0, 4.0, lv)
	return PLAYER_BASE_SPEED + (full - PLAYER_BASE_SPEED) * RunConfig.POWER_BUDGET_LEVEL


static func attack_ref_for(attacker_is_player: bool, level: int) -> float:
	if attacker_is_player:
		return maxf(1.0, float(curve_player_attack(level)))
	return maxf(1.0, float(enemy_attack(level)))


static func spell_role_coefficient(spell_base: float) -> float:
	# 3/5/8 patterns → 0.6 / 1.0 / 1.6; other sizes scale linearly through medium.
	if spell_base <= 0.0:
		return 0.0
	return spell_base / 5.0


static func skill_role_coefficient(tier: int) -> float:
	match tier:
		SkillDefinition.AttackTier.VERY_LIGHT:
			return 0.25
		SkillDefinition.AttackTier.LIGHT:
			return 0.50
		SkillDefinition.AttackTier.MEDIUM:
			return 1.00
		SkillDefinition.AttackTier.HEAVY:
			return 1.75
		SkillDefinition.AttackTier.VERY_HEAVY:
			return 2.50
	return 1.00


## Scale an L1 balance anchor by P(L)/P(1).
static func scale_from_l1(anchor: float, level: int) -> int:
	var p1 := reference_power(1)
	if p1 <= 0.0:
		return maxi(1, ceili(anchor))
	return maxi(1, ceili(anchor * reference_power(level) / p1))


static func scale_from_l1_float(anchor: float, level: int) -> float:
	var p1 := reference_power(1)
	if p1 <= 0.0:
		return maxf(0.0, anchor)
	return anchor * reference_power(level) / p1


static func rank_mult(rank: int) -> float:
	match rank:
		EnemyDefinition.Rank.ELITE:
			return RANK_ELITE
		EnemyDefinition.Rank.BOSS:
			return RANK_BOSS
		_:
			return RANK_MINOR


static func difficulty_index(level: int, rank: int, pack_size: int,
		terrain_pressure: float = TERRAIN_PRESSURE_DEFAULT) -> float:
	var n := maxi(1, pack_size)
	return float(maxi(1, level)) * rank_mult(rank) * sqrt(float(n)) * maxf(0.0, terrain_pressure)


static func pack_attack_scale(pack_size: int) -> float:
	var n := maxf(1.0, float(pack_size))
	return sqrt(PACK_REF_SIZE / n)


static func level_up_grant_hp(level_after: int) -> int:
	var lv := maxi(2, level_after)
	var delta := curve_player_max_hp(lv) - curve_player_max_hp(lv - 1)
	return maxi(1, delta)


static func level_up_grant_attack(level_after: int) -> int:
	var lv := maxi(2, level_after)
	# Two of three non-HP stats are rolled; expected ATK pick rate ≈ 2/3.
	var delta := curve_player_attack(lv) - curve_player_attack(lv - 1)
	return maxi(1, int(round(float(delta) / (2.0 / 3.0))))


static func level_up_grant_defence(level_after: int) -> int:
	var lv := maxi(2, level_after)
	var delta := curve_player_defence(lv) - curve_player_defence(lv - 1)
	return maxi(1, int(round(float(delta) / (2.0 / 3.0))))


static func level_up_grant_speed(level_after: int) -> float:
	var lv := maxi(2, level_after)
	var delta := curve_player_speed(lv) - curve_player_speed(lv - 1)
	return maxf(0.05, delta / (2.0 / 3.0))


## Core outgoing damage before defence / element / random / break.
static func core_damage(role_c: float, attacker_level: int, attack: float,
		attacker_is_player: bool) -> float:
	var p := reference_power(attacker_level)
	var atk_ref := attack_ref_for(attacker_is_player, attacker_level)
	return role_c * p * (maxf(1.0, attack) / atk_ref)
