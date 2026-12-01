class_name BattleResult
extends RefCounted
# What the battle reports to whoever launched it. Contains no scene or UI references.

var won := false
var run_over := false          # defeat is an instant loss; the launcher decides what that means
var rounds := 0
var hp_left := 0
var xp_gained := 0
var zone_xp := 0
var gold_gained := 0
var levels_gained := 0
var level_up_text := ""
var zone_cleared := false
var result_subtitle := ""
var result_stats := ""


func summary() -> String:
	if not result_stats.is_empty():
		return result_stats
	var parts: Array[String] = ["Rounds %d" % rounds]
	if won:
		parts.append("HP left %d" % hp_left)
		var total_xp := xp_gained + zone_xp
		if total_xp > 0:
			parts.append("+%d XP" % total_xp)
		if gold_gained > 0:
			parts.append("+%d gold" % gold_gained)
		if not level_up_text.is_empty():
			parts.append(level_up_text)
	return " | ".join(parts)
