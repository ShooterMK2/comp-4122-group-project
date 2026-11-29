class_name BalanceHarness
extends RefCounted
## Expected-value balance dump for Zone 1 pacing (no Monte Carlo).

const EXPECTED_RANDOM := (BattleConfig.DAMAGE_RANDOM_MIN + BattleConfig.DAMAGE_RANDOM_MAX) * 0.5


static func dump_zone1() -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("=== BattleBalance Zone 1 dump ===")
	lines.append("P(1)=%.2f  P(10)=%.2f  P(20)=%.2f  P(40)=%.2f  P(120)=%.2f" % [
		BattleBalance.reference_power(1),
		BattleBalance.reference_power(10),
		BattleBalance.reference_power(20),
		BattleBalance.reference_power(40),
		BattleBalance.reference_power(120),
	])
	lines.append("Budgets: level=%.0f%% gear=%.0f%% item=%.0f%%" % [
		RunConfig.POWER_BUDGET_LEVEL * 100.0,
		RunConfig.POWER_BUDGET_GEAR * 100.0,
		RunConfig.POWER_BUDGET_CONSUMABLE * 100.0,
	])
	lines.append("")
	for primary in ["None", "Snow", "Forest", "Desert", "Volcano"]:
		var band: Vector2i = ZoneEncounters.PRIMARY_LEVEL_BANDS[primary]
		var mid := int(round((band.x + band.y) * 0.5))
		lines.append(_format_band(primary, mid, 2, EnemyDefinition.Rank.MINOR))
		lines.append(_format_band(primary, mid, 3, EnemyDefinition.Rank.MINOR))
	lines.append(_format_band("Elite@Desert", 14, 4, EnemyDefinition.Rank.ELITE))
	lines.append(_format_band("Boss@Volcano", 18, 1, EnemyDefinition.Rank.BOSS))
	lines.append("")
	lines.append("--- Level curve samples ---")
	for lv in [1, 5, 10, 15, 20, 40, 80, 120]:
		var e := LevelProgression.suggest_enemy_stats(lv)
		lines.append("L%03d  P=%.1f  eHP=%d eATK=%d eDEF=%d  pHP=%d pATK=%d pDEF=%d  grantHP=%d grantATK=%d" % [
			lv,
			BattleBalance.reference_power(lv),
			int(e["max_hp"]), int(e["attack"]), int(e["defence"]),
			BattleBalance.curve_player_max_hp(lv),
			BattleBalance.curve_player_attack(lv),
			BattleBalance.curve_player_defence(lv),
			BattleBalance.level_up_grant_hp(maxi(2, lv)),
			BattleBalance.level_up_grant_attack(maxi(2, lv)),
		])
	lines.append("")
	lines.append("--- Overlevel multipliers ---")
	for gap in [0, 5, 9, 18]:
		lines.append("gap %d: dealt=%.2f taken=%.2f" % [
			gap,
			LevelProgression.player_damage_mult(gap),
			LevelProgression.damage_taken_mult(gap),
		])
	return "\n".join(lines)


static func dump_print() -> void:
	print(dump_zone1())


static func evaluate_encounter(level: int, pack_size: int, rank: int,
		player_level: int = -1) -> Dictionary:
	var pl := player_level if player_level > 0 else level
	var n := maxi(1, pack_size)
	var d_index := BattleBalance.difficulty_index(level, rank, n)
	var enemy_hp := BattleBalance.enemy_max_hp(level)
	var enemy_atk := BattleBalance.enemy_attack(level)
	var enemy_def := BattleBalance.enemy_defence(level)
	var pack_atk := BattleBalance.pack_attack_scale(n)
	var e_atk_eff := maxf(1.0, float(enemy_atk) * pack_atk)

	var p_hp := BattleBalance.curve_player_max_hp(pl)
	var p_atk := BattleBalance.curve_player_attack(pl)
	var p_def := BattleBalance.curve_player_defence(pl)

	# Expected medium spell vs one enemy (neutral element, no break).
	var spell_core := BattleBalance.core_damage(1.0, pl, float(p_atk), true)
	var def_vs_enemy := _defence_mult(float(p_atk), float(enemy_def))
	var edpr_player := spell_core * def_vs_enemy * EXPECTED_RANDOM

	# Expected medium skill from one enemy vs player.
	var skill_core := BattleBalance.core_damage(1.0, level, e_atk_eff, false)
	var def_vs_player := _defence_mult(e_atk_eff, float(p_def))
	var edpr_one := skill_core * def_vs_player * EXPECTED_RANDOM
	var edpr_pack := edpr_one * float(n)

	var pack_ehp := float(enemy_hp) * float(n)
	var ttk := pack_ehp / maxf(1.0, edpr_player)
	var ttl := float(p_hp) / maxf(1.0, edpr_pack)
	var safety := ttl / maxf(0.01, ttk)

	var target_ttk := Vector2(BattleBalance.TTK_MINOR_MIN, BattleBalance.TTK_MINOR_MAX)
	var target_safety := BattleBalance.SAFETY_MINOR
	match rank:
		EnemyDefinition.Rank.ELITE:
			target_ttk = Vector2(BattleBalance.TTK_ELITE_MIN, BattleBalance.TTK_ELITE_MAX)
			target_safety = BattleBalance.SAFETY_ELITE
		EnemyDefinition.Rank.BOSS:
			target_ttk = Vector2(BattleBalance.TTK_BOSS_MIN, BattleBalance.TTK_BOSS_MAX)
			target_safety = BattleBalance.SAFETY_BOSS

	return {
		"level": level,
		"player_level": pl,
		"pack_size": n,
		"rank": rank,
		"D": d_index,
		"EHP_pack": pack_ehp,
		"EDPR_player": edpr_player,
		"EDPR_enemies": edpr_pack,
		"TTK": ttk,
		"TTL": ttl,
		"safety": safety,
		"TTK_target": target_ttk,
		"safety_target": target_safety,
		"in_ttk_band": ttk >= target_ttk.x and ttk <= target_ttk.y,
		"safe_enough": safety >= target_safety * 0.9,
	}


static func _defence_mult(atk: float, defence: float) -> float:
	var effective_attack := maxf(1.0, atk)
	var compared := maxf(0.0, defence) * BattleConfig.DEFENCE_REFERENCE_ATTACK / effective_attack
	return BattleConfig.DEFENCE_MULTIPLIER_BASE / (
		BattleConfig.DEFENCE_MULTIPLIER_BASE + compared)


static func _format_band(label: String, level: int, pack_size: int, rank: int) -> String:
	var ev := evaluate_encounter(level, pack_size, rank, level)
	return "%s L%d N=%d D=%.1f EHP=%.0f EDPR_p=%.1f EDPR_e=%.1f TTK=%.1f TTL=%.1f safety=%.2f ttk_ok=%s safe_ok=%s" % [
		label,
		int(ev["level"]),
		int(ev["pack_size"]),
		float(ev["D"]),
		float(ev["EHP_pack"]),
		float(ev["EDPR_player"]),
		float(ev["EDPR_enemies"]),
		float(ev["TTK"]),
		float(ev["TTL"]),
		float(ev["safety"]),
		str(ev["in_ttk_band"]),
		str(ev["safe_enough"]),
	]
