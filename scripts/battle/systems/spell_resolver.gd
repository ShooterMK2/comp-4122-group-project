class_name SpellResolver
extends RefCounted

const K := SpellEffect.Kind
const S := StatusTypes.Status
const E := Elements.Element

# ---------- player side ----------
static func resolve_queue(queue: Array[QueuedSpell], state: BattleState,
		_log: Array[String]) -> int:
	var total := 0
	for q in queue:
		state.ensure_valid_target()
		if state.all_enemies_dead():
			_log.append("No targets left.")
			break
		total += resolve_spell(q, state, _log)
	return total

# A board spell: the caster is the player, the target is the selected enemy.
static func resolve_spell(q: QueuedSpell, state: BattleState, log: Array[String]) -> int:
	var targets: Array[CombatantState] = []
	if q.definition.target_kind == SpellDefinition.TargetKind.SELF:
		targets.append(state.player)
	elif q.definition.target_kind == SpellDefinition.TargetKind.ALL_HOSTILE:
		for e in state.enemies:
			if not e.is_dead():
				targets.append(e)
	else:
		targets.append(state.enemies[state.target_index])

	if targets.is_empty():
		return 0
	# Heal and buff once per spell. An all-enemy spell must not repeat them per target.
	# Debuff tiles never land on the player. A self spell still spends them on the
	# current enemy, once.
	_apply_caster_tiles(q.special_tiles, state.player, log)
	var total := 0
	if q.definition.target_kind == SpellDefinition.TargetKind.SELF:
		var enemy := _living_enemy(state)
		if enemy != null:
			_apply_target_tiles(q.special_tiles, enemy, log)
		total += cast(q.definition, state.player, enemy if enemy != null else state.player, state, log)
	else:
		for t in targets:
			_apply_target_tiles(q.special_tiles, t, log)
			total += cast(q.definition, state.player, t, state, log)
	return total


static func _living_enemy(state: BattleState) -> CombatantState:
	state.ensure_valid_target()
	if state.enemies.is_empty():
		return null
	var enemy := state.enemies[state.target_index]
	if enemy == null or enemy.is_dead() or enemy.is_player:
		return null
	return enemy


## Hostile status. Never applied to the player. `name_target` names the enemy when the spell itself was aimed at the player.
static func _apply_debuff(target: CombatantState, status: int, amount: int,
		side: Array[String], notes: Array[String], label: String, name_target := false) -> int:
	if target == null or target.is_player or target.is_dead():
		return 0
	var dealt := StatusSystem.apply_status(target, status, amount, side)
	if name_target:
		notes.append("+%d %s on %s" % [amount, label, target.display_name])
	else:
		notes.append("+%d %s" % [amount, label])
	return dealt

static func _apply_caster_tiles(tiles: Array[int], caster: CombatantState,
		_log: Array[String]) -> void:
	for tile in tiles:
		if CastingBoardModel.is_heal(tile):
			var amount := ceili(caster.max_hp * BattleConfig.SPECIAL_TILE_HEAL_FRACTION)
			var healed := caster.heal(amount)
			_log.append("Heal tile restored %d HP." % healed)
		elif CastingBoardModel.is_buff(tile):
			var stat: int = CastingBoardModel.special_stat(tile)
			caster.apply_stat_tile(stat, true)
			_log.append("Buff tile increased player's %s for 3 turns." % _stat_name(stat))

static func _apply_target_tiles(tiles: Array[int], target: CombatantState,
		_log: Array[String]) -> void:
	if target == null or target.is_player:
		return
	for tile in tiles:
		if CastingBoardModel.is_debuff(tile):
			var stat: int = CastingBoardModel.special_stat(tile)
			target.apply_stat_tile(stat, false)
			_log.append("Debuff tile reduced %s's %s for 3 turns." % [
				target.display_name, _stat_name(stat)])

## Preview helper: heal and buff the caster once, and debuff this one target.
static func apply_special_tiles(tiles: Array[int], caster: CombatantState,
		target: CombatantState, _log: Array[String]) -> void:
	_apply_caster_tiles(tiles, caster, _log)
	_apply_target_tiles(tiles, target, _log)

static func damage_base_of(d: SpellDefinition) -> int:
	var elem := d.primary_element()
	if d.base_damage <= 0 and d.target_kind != SpellDefinition.TargetKind.SELF \
			and elem != E.NONE and elem != E.UNIVERSAL:
		return BattleConfig.ELEMENTAL_CHIP_BASE
	return d.base_damage

static func _stat_name(stat: int) -> String:
	return ["ATK", "DEF", "SPD"][stat]

static func resolve_basic_attack(tile_count: int, state: BattleState,
		_log: Array[String]) -> int:
	state.ensure_valid_target()
	var target := state.enemies[state.target_index]
	if target.is_dead() or tile_count <= 0:
		return 0
	var dmg := DamageCalculator.basic_attack(tile_count, state.player, target, state.terrain)
	var res := target.take_damage(dmg)
	var dealt: int = res["hp"] + res["absorbed"]
	_log.append("Tiles on board: %d -> %d basic dmg to %s." % [tile_count, dealt, target.display_name])
	return dealt

# ---------- generic: anyone casts a spell ----------
# Order: 1 passive modifiers (Tailwind, Shatter, Conductive)  2 consumers (Detonate, Smite)
#        3 damage  4 Conductive splash  5 appliers (statuses, Fortify, Heal ...)
static func cast(d: SpellDefinition, caster: CombatantState, chosen: CombatantState,
		state: BattleState, _log: Array[String]) -> int:
	var target := caster if d.target_kind == SpellDefinition.TargetKind.SELF else chosen
	# Burn, Chill, Decay, and Conductive are hostile. A spell aimed at the player
	# keeps its heals and shields, and puts those debuffs on the current enemy.
	var debuff_on: CombatantState = null
	if not target.is_player:
		debuff_on = target
	elif chosen != null and not chosen.is_player and not chosen.is_dead():
		debuff_on = chosen
	var elem := d.primary_element()
	# A zero-base spell aimed at an enemy still deals a chip of its element, so
	# weakness, strength, and Break are not skipped for that element.
	var damage_base := damage_base_of(d)
	var damaging := damage_base > 0
	var bonus := 0
	var conductive_hit := false
	var notes: Array[String] = []

	var lv := caster.level
	if damaging:
		var tw := caster.get_status(S.TAILWIND)
		if tw > 0 and elem in BattleConfig.TAILWIND_ELEMENTS:
			var tw_unit := BattleBalance.scale_from_l1(BattleConfig.TAILWIND_DAMAGE_PER_STACK, lv)
			var b := tw * tw_unit
			caster.consume_status(S.TAILWIND, BattleConfig.TAILWIND_STACKS_CONSUMED)
			bonus += b
			notes.append("Tailwind x%d +%d" % [tw, b])
		var fr := target.get_status(S.FREEZE)
		if fr > 0 and elem in BattleConfig.SHATTER_ELEMENTS:
			var sh_unit := BattleBalance.scale_from_l1(BattleConfig.SHATTER_DAMAGE_PER_STACK, lv)
			var b2 := fr * sh_unit
			target.consume_status(S.FREEZE)
			bonus += b2
			notes.append("SHATTER x%d +%d (unfrozen)" % [fr, b2])
		var cd := target.get_status(S.CONDUCTIVE)
		if cd > 0 and elem == E.LIGHTNING:
			var cd_unit := BattleBalance.scale_from_l1(BattleConfig.CONDUCTIVE_DAMAGE_PER_STACK, lv)
			var b3 := cd * cd_unit
			target.consume_status(S.CONDUCTIVE, BattleConfig.CONDUCTIVE_STACKS_CONSUMED)
			bonus += b3
			conductive_hit = true
			notes.append("Conductive x%d +%d" % [cd, b3])

	for fx in d.effects:
		match fx.kind:
			K.DETONATE:
				var n := target.consume_status(S.BURN)
				var per := BattleBalance.scale_from_l1(float(fx.amount), lv)
				bonus += n * per
				notes.append("Detonate %d Burn = +%d" % [n, n * per])
			K.SMITE:
				if caster.shield >= fx.amount:
					caster.shield -= fx.amount
					var per_smite := BattleBalance.scale_from_l1(float(fx.amount2), lv)
					bonus += fx.amount * per_smite
					notes.append("Smite spent %d Shield = +%d" % [fx.amount, fx.amount * per_smite])
				else:
					notes.append("Smite fizzled (needs %d Shield)" % fx.amount)

	var final := DamageCalculator.finalize(float(damage_base), caster, target, elem,
		d.other_multiplier, state.terrain, bonus)
	var dealt := 0
	if final > 0:
		var res := target.take_damage(final)
		dealt = res["hp"] + res["absorbed"]
		_register_weakness_hit(target, elem, notes, caster, state)

	if conductive_hit:
		for adj in state.adjacent_to(target):
			var splash_raw := float(damage_base) * BattleConfig.CONDUCTIVE_SPLASH_RATIO
			var splash_bonus := bonus * BattleConfig.CONDUCTIVE_SPLASH_RATIO
			var splash := DamageCalculator.finalize(splash_raw, caster, adj,
				E.LIGHTNING, d.other_multiplier, state.terrain, splash_bonus)
			var r2 := adj.take_damage(splash)
			if splash > 0:
				_register_weakness_hit(adj, E.LIGHTNING, notes, caster, state)
			adj.add_status(S.CONDUCTIVE, 1)
			dealt += r2["hp"] + r2["absorbed"]
			notes.append("%s takes %d splash, now Conductive" % [adj.display_name, splash])

	var side: Array[String] = []
	for fx in d.effects:
		match fx.kind:
			K.BURN:
				dealt += _apply_debuff(debuff_on, S.BURN, fx.amount, side, notes, "Burn", debuff_on != target)
			K.SELF_BURN:
				StatusSystem.apply_status(caster, S.BURN, fx.amount, side)
				notes.append("%s gains %d Burn" % [caster.display_name, fx.amount])
			K.CHILL:
				dealt += _apply_debuff(debuff_on, S.CHILL, fx.amount, side, notes, "Chill", debuff_on != target)
			K.FORTIFY:
				caster.shield += fx.amount
				notes.append("+%d Shield" % fx.amount)
			K.TAILWIND:
				caster.add_status(S.TAILWIND, fx.amount)
				notes.append("+%d Tailwind" % fx.amount)
			K.DECAY:
				dealt += _apply_debuff(debuff_on, S.DECAY, fx.amount, side, notes, "Decay", debuff_on != target)
			K.CONDUCTIVE:
				if debuff_on != null and not debuff_on.is_player and not debuff_on.is_dead():
					debuff_on.add_status(S.CONDUCTIVE, fx.amount)
					if debuff_on != target:
						notes.append("+%d Conductive on %s" % [fx.amount, debuff_on.display_name])
					else:
						notes.append("+%d Conductive" % fx.amount)
			K.HEAL:
				notes.append("heals %d HP" % caster.heal(fx.amount))

	var on := "itself" if target == caster else target.display_name
	_log.append("%s casts %s on %s: %d dmg (base %d, bonus +%d)%s" % [
		caster.display_name, d.display_name, on, dealt, damage_base, bonus,
		(" | " + ", ".join(notes)) if not notes.is_empty() else ""])
	_log.append_array(side)
	return dealt

static func _register_weakness_hit(target: CombatantState, element: int,
		notes: Array[String], caster: CombatantState, state: BattleState) -> void:
	if element == E.NONE or element not in target.elemental_weaknesses:
		return
	if target.register_weakness_hit():
		if caster == state.player and not state.ultimate_active:
			state.charge_gauge = minf(BattleConfig.CHARGE_GAUGE_MAX,
				state.charge_gauge + BattleConfig.CHARGE_BREAK)
			notes.append("+%d%% charge from Break" % int(BattleConfig.CHARGE_BREAK))
		notes.append("Shield Break! %s is broken for %d turns" % [
		 target.display_name, BattleConfig.BREAK_TURNS])
		# Boss board locks clear when the boss becomes Broken.
		if target.break_rank == EnemyDefinition.Rank.BOSS and state.board != null:
			state.board.clear_all_locks()
			notes.append("Board locks released.")

static func preview(queue: Array[QueuedSpell], tile_count: int, state: BattleState) -> Dictionary:
	var sim := state.duplicate_state()
	var lines: Array[String] = []
	var spell_damages: Array[int] = []
	var spells := 0
	for q in queue:
		sim.ensure_valid_target()
		if sim.all_enemies_dead():
			break
		var damage := resolve_spell(q, sim, lines)
		spell_damages.append(damage)
		spells += damage
	var basic := resolve_basic_attack(tile_count, sim, lines)
	var after: Array[Dictionary] = []
	for e in sim.enemies:
		after.append({"name": e.display_name, "hp": e.hp, "max_hp": e.max_hp})
	return {"spells": spells, "spell_damages": spell_damages, "basic": basic,
		"lines": lines, "enemies_after": after,
		"player_hp": sim.player.hp, "player_max_hp": sim.player.max_hp}