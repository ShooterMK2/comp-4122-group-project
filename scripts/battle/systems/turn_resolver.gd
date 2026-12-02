class_name TurnResolver
extends RefCounted

const S := StatusTypes.Status

# END of a unit's own turn: Burn, Decay, then natural stack loss, then ailments.
static func end_turn_effects(c: CombatantState, _log: Array[String]) -> void:
	var burn := c.get_status(S.BURN)
	if burn > 0:
		var burn_tick := BattleBalance.scale_from_l1(BattleConfig.BURN_DAMAGE_PER_STACK, c.level)
		var dmg := StatusSystem.deal_direct(c, burn * burn_tick)
		c.consume_status(S.BURN, BattleConfig.BURN_LOSS_PER_TURN)
		_log.append("%s takes %d Burn damage." % [c.display_name, dmg])
	var decay := c.get_status(S.DECAY)
	if decay > 0:
		var decay_tick := BattleBalance.scale_from_l1(BattleConfig.DECAY_DAMAGE_PER_STACK, c.level)
		var dmg2 := StatusSystem.deal_direct(c, decay * decay_tick)
		c.consume_status(S.DECAY, BattleConfig.DECAY_LOSS_PER_TURN)
		_log.append("%s takes %d Decay damage." % [c.display_name, dmg2])
	c.consume_status(S.CHILL, BattleConfig.CHILL_LOSS_PER_TURN)
	AilmentSystem.end_turn(c, _log)

static func run_enemy_action(state: BattleState, i: int, _log: Array[String]) -> void:
	var e := state.enemies[i]
	if e.is_dead():
		return
	# Stat timers are ticked in BattleSession.prepare_enemy_turn, before this action.
	var corruption_triggered := 0
	var skipped := false

	if e.get_status(S.BREAK) > 0:
		e.finish_break_turn(state.turn)
		_log.append("%s is Broken and skips its turn." % e.display_name)
		skipped = true
	elif e.get_status(S.FREEZE) > 0:
		e.consume_status(S.FREEZE, BattleConfig.FREEZE_LOSS_PER_SKIP)
		_log.append("%s is Frozen and skips its turn (no Corruption trigger)." % e.display_name)
		skipped = true
	elif SkillResolver.should_shock_skip(e):
		_log.append("%s is Shocked and fails to act." % e.display_name)
		skipped = true
	else:
		var corr := e.get_status(S.CORRUPTION)
		if corr > 0:
			var corr_tick := BattleBalance.scale_from_l1(BattleConfig.CORRUPTION_DAMAGE_PER_STACK, e.level)
			var cdmg := StatusSystem.deal_direct(e, corr * corr_tick)
			e.consume_status(S.CORRUPTION, BattleConfig.CORRUPTION_STACKS_CONSUMED)
			corruption_triggered = corr
			_log.append("Corruption x%d deals %d Dark damage to %s." % [corr, cdmg, e.display_name])
		if e.is_dead():
			return
		if e.behavior_id != &"":
			EnemyScriptedAi.run_action(state, i, state.board, _log)
		else:
			var skill := EnemyIntentSystem.pick_skill(state.enemy_defs[i], state.turn, e)
			if skill != null:
				SkillResolver.cast(skill, e, state.player, state, _log)
				EnemyIntentSystem.mark_effects_cast(e, skill, state.turn)
			else:
				_log.append("%s stands still." % e.display_name)

	if state.player.is_dead():
		return

	# Charge/ult/terrain slots still advance when stunned so timers do not soft-lock.
	if skipped and e.behavior_id != &"" and not e.is_dead():
		EnemyScriptedAi.advance_skipped_action(state, i)

	end_turn_effects(e, _log)

	if corruption_triggered > 0:
		var steal := BattleBalance.scale_from_l1(
				BattleConfig.CORRUPTION_LIFESTEAL_PER_STACK, state.player.level)
		var heal := state.player.heal(corruption_triggered * steal)
		_log.append("Life steal: you restore %d HP." % heal)
