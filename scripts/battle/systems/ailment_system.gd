class_name AilmentSystem
extends RefCounted

const A := AilmentTypes.Ailment

static func describe(c: CombatantState) -> String:
	if c.ailments.is_empty():
		return ""
	var parts: Array[String] = []
	for a in c.ailments.keys():
		parts.append("%s(%d)" % [AilmentTypes.ailment_name(a), c.ailments[a]])
	return ", ".join(parts)

# End of afflicted unit's turn: Poison / Scorch damage, then tick ailment durations.
static func end_turn(c: CombatantState, _log: Array[String]) -> void:
	if c.has_ailment(A.POISON):
		var poison := BattleBalance.scale_from_l1(BattleConfig.AILMENT_POISON_DAMAGE, c.level)
		var dmg := StatusSystem.deal_direct(c, poison)
		_log.append("%s takes %d Poison damage." % [c.display_name, dmg])
	if c.has_ailment(A.SCORCH):
		# Scorch stays % max HP (does not use P(L)).
		var scorch := maxi(1, ceili(float(c.max_hp) * BattleConfig.AILMENT_SCORCH_MAX_HP_FRACTION))
		var sdmg := StatusSystem.deal_direct(c, scorch)
		_log.append("%s takes %d Scorch damage." % [c.display_name, sdmg])
	c.tick_ailments()
