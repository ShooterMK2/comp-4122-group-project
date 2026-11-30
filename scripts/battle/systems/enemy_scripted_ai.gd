class_name EnemyScriptedAi
extends RefCounted
# Charge / ult / postpone AI for elite & boss. Falls back to skill cycle for minors.

enum IntentKind { CYCLE, CHARGE, ULT, TERRAIN, HP_HEAVY, SPECIAL_HEAL, POSTPONED }

static func living_soldier_count(state: BattleState) -> int:
	var n := 0
	for e in state.enemies:
		if e == null or e.is_dead():
			continue
		if str(e.behavior_id).begins_with("soldier_"):
			n += 1
	return n

static func find_elite(state: BattleState) -> CombatantState:
	for e in state.enemies:
		if e != null and not e.is_dead() and e.break_rank == EnemyDefinition.Rank.ELITE:
			return e
	return null

## Intent preview for UI. {"name","kind","damage","heal","skill","intent_kind"}
static func get_intent(state: BattleState, enemy_index: int) -> Dictionary:
	if enemy_index < 0 or enemy_index >= state.enemies.size():
		return EnemyIntentSystem.get_intent(null, 1)
	var e := state.enemies[enemy_index]
	var def := state.enemy_defs[enemy_index] if enemy_index < state.enemy_defs.size() else null
	if e.behavior_id == &"" or def == null:
		return EnemyIntentSystem.get_intent(def, state.turn, e)
	var plan := _plan_next(state, e, def)
	return _intent_from_plan(plan, e, def, state)

static func run_action(state: BattleState, enemy_index: int, board: CastingBoardModel,
		_log: Array[String]) -> void:
	if enemy_index < 0 or enemy_index >= state.enemies.size():
		return
	var e := state.enemies[enemy_index]
	var def := state.enemy_defs[enemy_index]
	if e.behavior_id == &"":
		var skill := EnemyIntentSystem.pick_skill(def, state.turn, e)
		if skill != null:
			SkillResolver.cast(skill, e, state.player, state, _log)
			EnemyIntentSystem.mark_effects_cast(e, skill, state.turn)
		else:
			_log.append("%s stands still." % e.display_name)
		return
	var plan := _plan_next(state, e, def)
	_execute_plan(state, e, def, board, plan, _log)
	_advance_ai_after_action(e, def, plan)

## Consume the next AI slot without dealing damage (Break / Freeze / Shock skip).
static func advance_skipped_action(state: BattleState, enemy_index: int) -> void:
	if enemy_index < 0 or enemy_index >= state.enemies.size():
		return
	var e := state.enemies[enemy_index]
	var def := state.enemy_defs[enemy_index] if enemy_index < state.enemy_defs.size() else null
	if e.behavior_id == &"" or def == null:
		return
	var plan := _plan_next(state, e, def)
	_advance_ai_after_action(e, def, plan)

static func _plan_next(state: BattleState, e: CombatantState, def: EnemyDefinition) -> Dictionary:
	# Ongoing multi-step modes first.
	match e.ai_mode:
		&"fire_ult":
			return {"kind": IntentKind.ULT, "skill": _ult_skill(def, e.behavior_id)}
		&"postponed":
			var sk := _cycle_skill(def, e.ai_postponed_index)
			return {"kind": IntentKind.POSTPONED, "skill": sk, "cycle_index": e.ai_postponed_index}
		&"fire_terrain":
			return {"kind": IntentKind.TERRAIN, "skill": null}
		_:
			pass

	var next_count := e.ai_action_count + 1
	match e.behavior_id:
		&"noble_knight":
			if next_count % BattleConfig.KNIGHT_ULT_INTERVAL == 0:
				return {"kind": IntentKind.CHARGE, "follow": &"ult",
					"postponed": e.ai_cycle_index}
		&"soldier_i", &"soldier_ii", &"soldier_iii":
			if next_count % BattleConfig.SOLDIER_HEAL_INTERVAL == 0:
				return {"kind": IntentKind.SPECIAL_HEAL, "skill": null}
		&"inferno_being":
			# Priority: ult > terrain > hp heavy > cycle
			if next_count % BattleConfig.BOSS_ULT_INTERVAL == 0:
				return {"kind": IntentKind.CHARGE, "follow": &"ult",
					"postponed": e.ai_cycle_index}
			if next_count % BattleConfig.BOSS_TERRAIN_INTERVAL == 0:
				return {"kind": IntentKind.CHARGE, "follow": &"terrain",
					"postponed": e.ai_cycle_index}
			var hp_frac := float(e.hp) / float(maxi(1, e.max_hp))
			if hp_frac <= BattleConfig.BOSS_HP_PHASE_THRESHOLD \
					and next_count % BattleConfig.BOSS_HP_PHASE_INTERVAL == 0:
				return {"kind": IntentKind.HP_HEAVY,
					"skill": SkillDefinition.make_attack(&"inferno_phase", "Molten Surge",
							SkillDefinition.AttackTier.HEAVY)}
		_:
			pass

	var skill := _cycle_skill(def, e.ai_cycle_index)
	return {"kind": IntentKind.CYCLE, "skill": skill, "cycle_index": e.ai_cycle_index}

static func _execute_plan(state: BattleState, e: CombatantState, def: EnemyDefinition,
		board: CastingBoardModel, plan: Dictionary, _log: Array[String]) -> void:
	var kind: int = int(plan.get("kind", IntentKind.CYCLE))
	match kind:
		IntentKind.CHARGE:
			_log.append("%s is charging..." % e.display_name)
		IntentKind.ULT:
			_fire_ult(state, e, def, board, _log)
		IntentKind.TERRAIN:
			_fire_terrain(state, e, _log)
		IntentKind.SPECIAL_HEAL:
			_soldier_heal_knight(state, e, _log)
		IntentKind.HP_HEAVY, IntentKind.CYCLE, IntentKind.POSTPONED:
			var skill: SkillDefinition = plan.get("skill", null)
			if skill == null:
				_log.append("%s stands still." % e.display_name)
			elif skill.id == &"inferno_random_buff":
				_random_self_buff(e, _log)
			else:
				SkillResolver.cast(skill, e, state.player, state, _log)
		_:
			_log.append("%s stands still." % e.display_name)

static func _advance_ai_after_action(e: CombatantState, def: EnemyDefinition,
		plan: Dictionary) -> void:
	e.ai_action_count += 1
	var kind: int = int(plan.get("kind", IntentKind.CYCLE))
	match kind:
		IntentKind.CHARGE:
			var follow: StringName = plan.get("follow", &"ult")
			e.ai_postponed_index = int(plan.get("postponed", e.ai_cycle_index))
			e.ai_mode = &"fire_ult" if follow == &"ult" else &"fire_terrain"
		IntentKind.ULT, IntentKind.TERRAIN:
			e.ai_mode = &"postponed"
		IntentKind.POSTPONED:
			e.ai_mode = &"none"
			e.ai_cycle_index = (e.ai_postponed_index + 1) % maxi(1, def.skills.size())
			e.ai_postponed_index = -1
		IntentKind.CYCLE:
			e.ai_mode = &"none"
			if not def.skills.is_empty():
				e.ai_cycle_index = (e.ai_cycle_index + 1) % def.skills.size()
		IntentKind.HP_HEAVY, IntentKind.SPECIAL_HEAL:
			e.ai_mode = &"none"
			# Do not advance cycle for specials / phase heavy.
		_:
			e.ai_mode = &"none"

static func _fire_ult(state: BattleState, e: CombatantState, def: EnemyDefinition,
		board: CastingBoardModel, _log: Array[String]) -> void:
	var skill := _ult_skill(def, e.behavior_id)
	var power := 1.0
	if e.behavior_id == &"noble_knight":
		var missing := 3 - living_soldier_count(state)
		power = maxf(0.25, 1.0 - BattleConfig.KNIGHT_ULT_MISSING_SOLDIER_PENALTY * float(missing))
		_log.append("%s unleashes a formation strike (×%.0f%%)!" % [e.display_name, power * 100.0])
	elif e.behavior_id == &"inferno_being":
		_log.append("%s unleashes Inferno Cataclysm!" % e.display_name)
		if board != null:
			var locked := board.lock_random_cells(BattleConfig.BOSS_BOARD_LOCK_COUNT)
			if not locked.is_empty():
				_log.append("Board tiles locked: %d cells." % locked.size())
	SkillResolver.cast(skill, e, state.player, state, _log, power)

static func _fire_terrain(state: BattleState, e: CombatantState, _log: Array[String]) -> void:
	_log.append("%s reshapes the battlefield!" % e.display_name)
	TerrainRitual.mutate(state.terrain)
	var heal := maxi(1, ceili(float(state.player.max_hp) * BattleConfig.BOSS_TERRAIN_PLAYER_HEAL_FRACTION))
	var got := state.player.heal(heal)
	_log.append("Terrain shifts: %s" % state.terrain.description())
	_log.append("You recover %d HP from the shifting heat." % got)

static func _soldier_heal_knight(state: BattleState, soldier: CombatantState,
		_log: Array[String]) -> void:
	var knight := find_elite(state)
	if knight == null:
		_log.append("%s finds no knight to support." % soldier.display_name)
		return
	var amount := maxi(1, ceili(float(knight.max_hp) * BattleConfig.SOLDIER_HEAL_KNIGHT_FRACTION))
	var got := knight.heal(amount)
	_log.append("%s tends the knight (+%d HP)." % [soldier.display_name, got])

static func _random_self_buff(e: CombatantState, _log: Array[String]) -> void:
	var stat := randi_range(0, 2)
	var turns := 3
	e.apply_stat_mod(stat, true, turns)
	var names := ["ATK", "DEF", "SPD"]
	_log.append("%s steels itself (+%s %d turns)." % [e.display_name, names[stat], turns])

static func _cycle_skill(def: EnemyDefinition, index: int) -> SkillDefinition:
	if def == null or def.skills.is_empty():
		return null
	return def.skills[posmod(index, def.skills.size())]

static func _ult_skill(def: EnemyDefinition, behavior: StringName) -> SkillDefinition:
	match behavior:
		&"noble_knight":
			return SkillDefinition.make_attack(&"knight_ult", "Formation Strike",
					SkillDefinition.AttackTier.HEAVY)
		&"inferno_being":
			return SkillDefinition.make_attack(&"inferno_ult", "Inferno Cataclysm",
					SkillDefinition.AttackTier.VERY_HEAVY)
		_:
			return _cycle_skill(def, 0)

static func _intent_from_plan(plan: Dictionary, e: CombatantState, def: EnemyDefinition,
		state: BattleState) -> Dictionary:
	var kind: int = int(plan.get("kind", IntentKind.CYCLE))
	match kind:
		IntentKind.CHARGE:
			return {"name": "Charging...", "kind": "CHARGE", "damage": 0, "heal": 0, "skill": null}
		IntentKind.ULT:
			var us: SkillDefinition = plan.get("skill", _ult_skill(def, e.behavior_id))
			var power_mult := 1.0
			if e.behavior_id == &"noble_knight":
				var missing := 3 - living_soldier_count(state)
				power_mult = maxf(0.25, 1.0 - 0.25 * float(missing))
			var dmg := EnemyIntentSystem.preview_attack_damage(us, e, power_mult) if us != null else 0
			return {"name": us.display_name if us else "Ultimate", "kind": "ULTIMATE",
				"damage": dmg, "heal": 0, "skill": us}
		IntentKind.TERRAIN:
			return {"name": "Terrain Shift", "kind": "TERRAIN", "damage": 0, "heal": 0, "skill": null}
		IntentKind.SPECIAL_HEAL:
			return {"name": "Field Aid", "kind": "SUPPORT", "damage": 0, "heal": 0, "skill": null}
		IntentKind.HP_HEAVY:
			var hs: SkillDefinition = plan.get("skill", null)
			var heavy_dmg := EnemyIntentSystem.preview_attack_damage(hs, e) if hs != null else \
					EnemyIntentSystem.preview_attack_damage(
						SkillDefinition.make_attack(&"tmp", "tmp", SkillDefinition.AttackTier.HEAVY), e)
			return {"name": hs.display_name if hs else "Molten Surge", "kind": "ATTACK/Heavy",
				"damage": heavy_dmg, "heal": 0, "skill": hs}
		_:
			var skill: SkillDefinition = plan.get("skill", null)
			if skill == null:
				return {"name": "Stands still", "kind": "", "damage": 0, "heal": 0, "skill": null}
			if skill.id == &"inferno_random_buff":
				return {"name": "Ember Guard (random)", "kind": "SUPPORT",
					"damage": 0, "heal": 0, "skill": skill}
			return EnemyIntentSystem.get_intent_from_skill(skill, e)
