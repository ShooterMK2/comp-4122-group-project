class_name BattleOutcome
extends RefCounted
# Writes the finished battle back into RunState and builds the BattleResult.
# Rewards (card / item choice) are the next milestone and will hook in here.


static func conclude(state: BattleState, won: bool) -> BattleResult:
	var result := BattleResult.new()
	result.won = won
	result.run_over = false
	result.rounds = state.turn
	result.hp_left = maxi(state.player.hp, 0)
	result.zone_cleared = won and RunState.pending_is_zone_finale
	result.result_subtitle = "You ran out of HP."
	if won:
		result.result_subtitle = "Zone Cleared! All enemies are down." if result.zone_cleared \
				else "All enemies are down."
		RunState.discard_battle_entry()
		RunState.set_run_hp(state.player.hp)
		result.levels_gained = RunState.grant_battle_xp(state.enemy_defs)
		result.xp_gained = RunState.last_battle_xp
		if state.encounter_tier == &"elite":
			result.gold_gained = RunConfig.ELITE_VICTORY_GOLD
		elif state.encounter_tier == &"boss":
			result.gold_gained = RunConfig.BOSS_VICTORY_GOLD
		if result.gold_gained > 0:
			RunState.add_gold(result.gold_gained)
		if result.zone_cleared:
			RunState.claim_zone_exit_xp()
			result.zone_xp = RunState.last_zone_bonus_xp
		if RunState.has_pending_level_ups():
			var pending: Dictionary = RunState.peek_pending_level_up()
			result.level_up_text = "Level up! Lv %d (%s)" % [
				int(pending.get("level", 0)), str(pending.get("stat_text", ""))]
		result.result_stats = _stats_text(result)
	else:
		RunState.undo_lost_battle()
		result.hp_left = RunState.run_hp
		result.result_subtitle = "You ran out of HP. HP and map progress are restored."
		result.result_stats = "Rounds: %d" % state.turn
	RunState.clear_pending_after_battle()
	return result


static func _stats_text(result: BattleResult) -> String:
	if result.zone_cleared:
		return "ZONE CLEARED\nBattle XP: +%d\nZone clear bonus: +%d\nGold: +%d\nTotal XP: +%d\nRounds: %d" % [
			result.xp_gained, result.zone_xp, result.gold_gained,
			result.xp_gained + result.zone_xp, result.rounds]
	var xp_line := ""
	var total_xp := result.xp_gained + result.zone_xp
	if total_xp > 0:
		xp_line += "  |  +%d XP (Lv %d)" % [total_xp, RunState.player_level]
	if result.gold_gained > 0:
		xp_line += "  |  +%d gold" % result.gold_gained
	if RunState.has_pending_level_ups():
		xp_line += "  |  level-up(s) pending"
	return "Rounds: %d%s" % [result.rounds, xp_line]
