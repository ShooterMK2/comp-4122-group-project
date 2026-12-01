class_name StatusSystem
extends RefCounted

const S := StatusTypes.Status

static func describe(c: CombatantState) -> String:
	var parts: Array[String] = []
	if c.shield > 0:
		parts.append("Shield %d" % c.shield)
	for s in c.statuses.keys():
		if s == S.BREAK:
			continue
		parts.append("%s %d" % [StatusTypes.status_name(s), c.statuses[s]])
	for stat in 3:
		if c.stat_stack_count(stat, true) > 0:
			parts.append("Buff %s x%d (%s)" % [_stat_name(stat), c.stat_stack_count(stat, true),
				_turn_list(c.stat_stack_turns(stat, true))])
		if c.stat_stack_count(stat, false) > 0:
			parts.append("Debuff %s x%d (%s)" % [_stat_name(stat), c.stat_stack_count(stat, false),
				_turn_list(c.stat_stack_turns(stat, false))])
	var ailment_text := AilmentSystem.describe(c)
	if not ailment_text.is_empty():
		parts.append(ailment_text)
	return ", ".join(parts) if not parts.is_empty() else "-"

static func _stat_name(stat: int) -> String:
	return ["ATK", "DEF", "SPD"][stat]

static func _turn_list(turns: Array) -> String:
	var parts: Array[String] = []
	for t in turns:
		parts.append("%dt" % int(t))
	return ", ".join(parts)

# Damage that may bypass shield (DoTs, Detonate, Corruption). Returns HP/shield lost.
static func deal_direct(target: CombatantState, amount: int) -> int:
	if amount <= 0:
		return 0
	var adjusted_amount := amount
	if target.is_broken():
		adjusted_amount = ceili(amount * (1.0 + BattleConfig.BREAK_DAMAGE_BONUS))
	adjusted_amount = ceili(adjusted_amount * target.incoming_ailment_multiplier())
	if BattleConfig.DOT_IGNORES_SHIELD:
		var lost := mini(target.hp, adjusted_amount)
		target.hp -= lost
		return lost
	var r := target.take_damage(adjusted_amount)
	return r["hp"] + r["absorbed"]

# Adds stacks, then handles threshold conversions. Returns extra damage dealt.
static func apply_status(target: CombatantState, status: int, n: int, _log: Array[String]) -> int:
	var dealt := 0
	target.add_status(status, n)
	match status:
		S.BURN:
			if target.get_status(S.BURN) >= BattleConfig.DETONATE_THRESHOLD:
				var stacks := target.consume_status(S.BURN)
				var det := BattleBalance.scale_from_l1(BattleConfig.DETONATE_FIXED_DAMAGE, target.level)
				dealt += deal_direct(target, det)
				_log.append("%s: Burn reached the Detonate threshold! %d stacks consumed, %d dmg." % [
					target.display_name, stacks, det])
		S.CHILL:
			while target.get_status(S.CHILL) >= BattleConfig.FREEZE_THRESHOLD:
				target.consume_status(S.CHILL, BattleConfig.FREEZE_THRESHOLD)
				target.add_status(S.FREEZE, BattleConfig.FREEZE_STACKS_PER_CONVERSION)
				_log.append("%s: Chill reached the Freeze threshold -> Frozen!" % target.display_name)
		S.DECAY:
			while target.get_status(S.DECAY) >= BattleConfig.CORRUPTION_THRESHOLD:
				target.consume_status(S.DECAY, BattleConfig.CORRUPTION_THRESHOLD)
				target.add_status(S.CORRUPTION, 1)
				_log.append("%s: Decay reached the Corruption threshold -> +1 Corruption." % target.display_name)
	return dealt
