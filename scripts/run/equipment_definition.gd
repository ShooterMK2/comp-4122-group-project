class_name EquipmentDefinition
extends ItemDefinition

## start_stat_buff: -1 none, 0 ATK, 1 DEF, 2 SPD, -2 random one of ATK/DEF/SPD.
const START_BUFF_NONE := -1
const START_BUFF_ATK := 0
const START_BUFF_DEF := 1
const START_BUFF_SPD := 2
const START_BUFF_RANDOM := -2

@export var slot: EquipmentSlot.Kind = EquipmentSlot.Kind.WEAPON
@export var bonus_max_hp: int = 0
@export var bonus_attack: int = 0
@export var bonus_defence: int = 0
@export var bonus_speed: float = 0.0
@export var passive: PassiveEffect.Kind = PassiveEffect.Kind.NONE
@export var passive_amount: int = 0
@export var passive2: PassiveEffect.Kind = PassiveEffect.Kind.NONE
@export var passive2_amount: int = 0
## Element int -> additive spell damage (0.20 = +20%, can be negative).
@export var element_damage_bonuses: Dictionary = {}
## Applied to final flat max HP sum (e.g. -0.10 => ×0.9).
@export var max_hp_mult: float = 0.0
## Applied to final flat speed sum (e.g. 0.20 => ×1.2).
@export var speed_mult: float = 0.0
## Outgoing damage bonus while equipped (0.20 = +20%).
@export var damage_dealt_bonus: float = 0.0
@export var start_stat_buff: int = START_BUFF_NONE

func category() -> int:
	return ItemCategory.Kind.EQUIPMENT

## Flat stat bonuses with exact values (ATK +7, DEF +2, …).
func ui_stat_bits() -> Array[String]:
	var bits: Array[String] = []
	if bonus_attack != 0:
		bits.append("ATK %+d" % bonus_attack)
	if bonus_defence != 0:
		bits.append("DEF %+d" % bonus_defence)
	if not is_zero_approx(bonus_speed):
		bits.append("SPD %+.0f" % bonus_speed)
	if bonus_max_hp != 0:
		bits.append("MAX HP %+d" % bonus_max_hp)
	return bits

## Flat-stat deltas vs another piece (null = empty slot). Skips zero deltas.
func ui_diff_bits(other: EquipmentDefinition) -> Array[String]:
	var o_atk := other.bonus_attack if other != null else 0
	var o_def := other.bonus_defence if other != null else 0
	var o_spd := other.bonus_speed if other != null else 0.0
	var o_hp := other.bonus_max_hp if other != null else 0
	var bits: Array[String] = []
	var d_atk := bonus_attack - o_atk
	var d_def := bonus_defence - o_def
	var d_spd := bonus_speed - o_spd
	var d_hp := bonus_max_hp - o_hp
	if d_atk != 0:
		bits.append("ATK %+d" % d_atk)
	if d_def != 0:
		bits.append("DEF %+d" % d_def)
	if not is_zero_approx(d_spd):
		bits.append("SPD %+.0f" % d_spd)
	if d_hp != 0:
		bits.append("MAX HP %+d" % d_hp)
	return bits

## %-based effects and start-of-battle effects — qualitative, no exact percents.
## "~Slight" for typical ~20% mods; stronger values (e.g. Shock Point 45%) omit Slight.
const SLIGHT_PCT_MAX := 0.30

func ui_effect_bits() -> Array[String]:
	var bits: Array[String] = []
	if not is_zero_approx(damage_dealt_bonus):
		bits.append(_pct_effect_label("", "Damage", damage_dealt_bonus))
	if not is_zero_approx(speed_mult):
		bits.append(_pct_effect_label("", "Speed", speed_mult))
	if not is_zero_approx(max_hp_mult):
		bits.append(_pct_effect_label("", "Max HP", max_hp_mult))
	for el in element_damage_bonuses.keys():
		var pct := float(element_damage_bonuses[el])
		if is_zero_approx(pct):
			continue
		bits.append(_pct_effect_label(Elements.name_of(int(el)), "Damage", pct))
	_append_ui_passive(bits, passive, passive_amount)
	_append_ui_passive(bits, passive2, passive2_amount)
	match start_stat_buff:
		START_BUFF_ATK:
			bits.append("Start with Attack Buff")
		START_BUFF_DEF:
			bits.append("Start with Defence Buff")
		START_BUFF_SPD:
			bits.append("Start with Speed Buff")
		START_BUFF_RANDOM:
			bits.append("Start with a Random Attack/Defence/Speed Buff")
		_:
			pass
	return bits

func ui_detail_text() -> String:
	var parts: Array[String] = []
	var blurb := description.strip_edges()
	if not blurb.is_empty():
		parts.append(blurb)
	var stats := ", ".join(ui_stat_bits())
	if not stats.is_empty():
		parts.append(stats)
	var effects := ", ".join(ui_effect_bits())
	if not effects.is_empty():
		parts.append(effects)
	return " · ".join(parts)

## e.g. ("Fire", "Damage", 0.20) -> "Slight Fire Damage Boost"
##      ("Lightning", "Damage", 0.45) -> "Lightning Damage Boost"
##      ("", "Speed", 0.20) -> "Slight Speed Boost"
func _pct_effect_label(prefix: String, noun: String, pct: float) -> String:
	var slight := absf(pct) <= SLIGHT_PCT_MAX
	var head := "Slight " if slight else ""
	var mid := ("%s %s" % [prefix, noun]).strip_edges() if not prefix.is_empty() else noun
	var tail := "Boost" if pct > 0.0 else "Reduced"
	return "%s%s %s" % [head, mid, tail]

func _append_ui_passive(bits: Array[String], kind: int, amount: int) -> void:
	match kind:
		PassiveEffect.Kind.START_SHIELD:
			bits.append("Start with %d additional Shield" % amount)
		PassiveEffect.Kind.DAMAGE_RESISTANCE:
			# amount is percent (20 => Slight).
			var slight := absf(float(amount)) <= SLIGHT_PCT_MAX * 100.0
			bits.append(("%sDamage Resistance" % ("Slight " if slight else "")).strip_edges())
		PassiveEffect.Kind.ELEMENT_DAMAGE_BONUS:
			# Prefer element_damage_bonuses for named elements; keep a generic fallback.
			var slight := absf(float(amount)) <= SLIGHT_PCT_MAX * 100.0
			var head := "Slight " if slight else ""
			bits.append("%sElement Damage Boost" % head if amount >= 0 \
					else "%sElement Damage Reduced" % head)
		_:
			pass
