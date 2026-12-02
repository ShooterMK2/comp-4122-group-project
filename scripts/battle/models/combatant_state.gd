class_name CombatantState
extends RefCounted

var display_name := ""
var max_hp := 1
var hp := 1
var level := 1
var attack := 1
var defence := 0
## Player side uses encounter max level for overlevel gap; enemies use player level.
var is_player := false
var compare_level := 1
var attack_multiplier := 1.0
var defence_multiplier := 1.0
var speed_multiplier := 1.0
var damage_output_multiplier := 1.0
## Gear baseline for damage_output_multiplier (restored each player turn).
var base_damage_output_multiplier := 1.0
## Incoming damage multiplier (necklace DR etc.). Default 1.0.
var damage_taken_multiplier := 1.0
## Additive spell damage by element this battle (0.2 = +20%; may be negative).
var element_spell_damage_mult: Dictionary = {}
## Per stat (ATK, DEF, SPD): each entry is one stack's remaining turns.
var stat_buff_stacks: Array = []
var stat_debuff_stacks: Array = []
var elemental_weaknesses: Array[int] = []
var elemental_strengths: Array[int] = []
var shield := 0
var statuses := {}
var ailments := {}  # AilmentTypes.Ailment -> turns remaining (durations stack)
var break_rank := EnemyDefinition.Rank.MINOR
var break_hits := 0
var break_threshold := 0
var break_last_processed_turn := -1
## Scripted elite/boss AI (own-action clock).
var behavior_id: StringName = &""
var ai_action_count := 0
var ai_cycle_index := 0
## none | charge_ult | fire_ult | postponed | charge_terrain | fire_terrain
var ai_mode: StringName = &"none"
var ai_postponed_index := -1
## Minor AI: effect key -> last battle turn it was cast (buff_0, debuff_1, ailment_2, …).
var ai_effect_last_turn: Dictionary = {}

func _init(p_name: String = "", p_max_hp: int = 1, p_level: int = 1,
		p_attack: int = 1, p_defence: int = 0) -> void:
	display_name = p_name
	max_hp = p_max_hp
	hp = p_max_hp
	level = p_level
	attack = p_attack
	defence = p_defence
	stat_buff_stacks = [[], [], []]
	stat_debuff_stacks = [[], [], []]

static func from_definition(definition: CombatantDefinition,
		name_override: String = "") -> CombatantState:
	var name := definition.display_name if name_override.is_empty() else name_override
	var state := CombatantState.new(name, definition.max_hp, definition.level,
		definition.attack, definition.defence)
	state.elemental_weaknesses = definition.elemental_weaknesses.duplicate()
	state.elemental_strengths = definition.elemental_strengths.duplicate()
	if definition is EnemyDefinition:
		var ed := definition as EnemyDefinition
		state.break_rank = ed.rank
		state.break_threshold = _break_threshold_for(ed.rank)
		state.behavior_id = ed.behavior_id
	return state

static func _break_threshold_for(rank: int) -> int:
	if rank == EnemyDefinition.Rank.MINOR:
		return randi_range(BattleConfig.BREAK_MINOR_HITS_MIN, BattleConfig.BREAK_MINOR_HITS_MAX)
	return randi_range(BattleConfig.BREAK_ELITE_HITS_MIN, BattleConfig.BREAK_ELITE_HITS_MAX)


func get_status(s: int) -> int:
	return statuses.get(s, 0)

func add_status(s: int, n: int) -> void:
	statuses[s] = get_status(s) + n

func consume_status(s: int, n: int = -1) -> int:
	var cur := get_status(s)
	var take := cur if n < 0 else mini(n, cur)
	if cur - take <= 0:
		statuses.erase(s)
	else:
		statuses[s] = cur - take
	return take

func take_damage(amount: int) -> Dictionary:
	var scaled := maxi(0, ceili(amount * incoming_ailment_multiplier()))
	var incoming := scaled
	var absorbed := 0
	if shield > 0:
		incoming = ceili(scaled * (1.0 - BattleConfig.SHIELD_DAMAGE_REDUCTION))
		absorbed = scaled - incoming
		shield -= 1
	var lost := mini(hp, incoming)
	hp -= lost
	return {"absorbed": absorbed, "hp": lost}

func heal(n: int) -> int:
	var healed := mini(n, max_hp - hp)
	hp += healed
	return healed

func is_dead() -> bool:
	return hp <= 0

func duplicate_state() -> CombatantState:
	var c := CombatantState.new(display_name, max_hp, level, attack, defence)
	c.elemental_weaknesses = elemental_weaknesses.duplicate()
	c.elemental_strengths = elemental_strengths.duplicate()
	c.attack_multiplier = attack_multiplier
	c.defence_multiplier = defence_multiplier
	c.speed_multiplier = speed_multiplier
	c.damage_output_multiplier = damage_output_multiplier
	c.base_damage_output_multiplier = base_damage_output_multiplier
	c.damage_taken_multiplier = damage_taken_multiplier
	c.element_spell_damage_mult = element_spell_damage_mult.duplicate()
	c.stat_buff_stacks = _copy_stat_stacks(stat_buff_stacks)
	c.stat_debuff_stacks = _copy_stat_stacks(stat_debuff_stacks)
	c.hp = hp
	c.shield = shield
	c.statuses = statuses.duplicate()
	c.ailments = ailments.duplicate()
	c.break_rank = break_rank
	c.break_hits = break_hits
	c.break_threshold = break_threshold
	c.break_last_processed_turn = break_last_processed_turn
	c.behavior_id = behavior_id
	c.ai_action_count = ai_action_count
	c.ai_cycle_index = ai_cycle_index
	c.ai_mode = ai_mode
	c.ai_postponed_index = ai_postponed_index
	c.ai_effect_last_turn = ai_effect_last_turn.duplicate()
	c.is_player = is_player
	c.compare_level = compare_level
	return c

func get_ailment(a: int) -> int:
	return ailments.get(a, 0)

func has_ailment(a: int) -> bool:
	return get_ailment(a) > 0

func apply_ailment(a: int, duration: int) -> void:
	if duration <= 0:
		ailments.erase(a)
		return
	ailments[a] = get_ailment(a) + duration  # stack duration

func tick_ailments() -> void:
	var keys: Array = ailments.keys()
	for a in keys:
		var left: int = ailments[a] - 1
		if left <= 0:
			ailments.erase(a)
		else:
			ailments[a] = left

func outgoing_ailment_multiplier() -> float:
	if has_ailment(AilmentTypes.Ailment.WEAKEN):
		return BattleConfig.AILMENT_WEAKEN_MULTIPLIER
	return 1.0

func incoming_ailment_multiplier() -> float:
	if has_ailment(AilmentTypes.Ailment.EXPOSE):
		return BattleConfig.AILMENT_EXPOSE_MULTIPLIER
	return 1.0

func apply_stat_tile(stat: int, is_buff: bool) -> void:
	apply_stat_mod(stat, is_buff, BattleConfig.SPECIAL_TILE_EFFECT_TURNS)

## One effect per stat and direction. A repeat adds its turns onto the time left.
## The opposite effect removes both. No timer is kept for the cancelled pair.
func apply_stat_mod(stat: int, is_buff: bool, turns: int) -> void:
	if stat < 0 or stat > 2 or turns <= 0:
		return
	var opposite: Array = stat_debuff_stacks if is_buff else stat_buff_stacks
	if not (opposite[stat] as Array).is_empty():
		opposite[stat] = []
		var same: Array = stat_buff_stacks if is_buff else stat_debuff_stacks
		same[stat] = []
		_refresh_stat_multipliers()
		return
	var stacks: Array = stat_buff_stacks if is_buff else stat_debuff_stacks
	var row: Array = stacks[stat]
	var left := turns
	for t in row:
		left += int(t)
	stacks[stat] = [left]
	_refresh_stat_multipliers()

## Drop one turn from every stack. A stack at 0 is removed. Call at the start of this unit's turn.
func advance_stat_timers() -> void:
	stat_buff_stacks = _tick_stat_stacks(stat_buff_stacks)
	stat_debuff_stacks = _tick_stat_stacks(stat_debuff_stacks)
	_refresh_stat_multipliers()

func stat_stack_count(stat: int, is_buff: bool) -> int:
	if stat < 0 or stat > 2:
		return 0
	var stacks: Array = stat_buff_stacks if is_buff else stat_debuff_stacks
	return (stacks[stat] as Array).size()

func stat_stack_turns(stat: int, is_buff: bool) -> Array:
	if stat < 0 or stat > 2:
		return []
	var stacks: Array = stat_buff_stacks if is_buff else stat_debuff_stacks
	return (stacks[stat] as Array).duplicate()

func clear_stat_tiles() -> void:
	stat_buff_stacks = [[], [], []]
	stat_debuff_stacks = [[], [], []]
	_refresh_stat_multipliers()

func set_damage_output_multiplier(multiplier: float) -> void:
	damage_output_multiplier = multiplier

func _refresh_stat_multipliers() -> void:
	attack_multiplier = _stat_multiplier(0)
	defence_multiplier = _stat_multiplier(1)
	speed_multiplier = _stat_multiplier(2)

func _stat_multiplier(stat: int) -> float:
	# Buff and debuff never stay on the same stat. Apply removes both.
	var nets := (1 if stat_stack_count(stat, true) > 0 else 0) \
			- (1 if stat_stack_count(stat, false) > 0 else 0)
	return maxf(0.1, 1.0 + BattleConfig.SPECIAL_TILE_STAT_MULTIPLIER * float(nets))

static func _copy_stat_stacks(src: Array) -> Array:
	var out: Array = []
	for row in src:
		var copy: Array = []
		for t in row:
			copy.append(int(t))
		out.append(copy)
	while out.size() < 3:
		out.append([])
	return out

static func _tick_stat_stacks(src: Array) -> Array:
	var out: Array = []
	for row in src:
		var left: Array = []
		for t in row:
			var n := int(t) - 1
			if n > 0:
				left.append(n)
		out.append(left)
	while out.size() < 3:
		out.append([])
	return out

func is_broken() -> bool:
	return get_status(StatusTypes.Status.BREAK) > 0

func register_weakness_hit() -> bool:
	if is_broken():
		return false
	break_hits += 1
	if break_hits < break_threshold:
		return false
	add_status(StatusTypes.Status.BREAK, BattleConfig.BREAK_TURNS)
	break_last_processed_turn = -1
	return true

func finish_break_turn(turn: int) -> void:
	if break_last_processed_turn == turn:
		return
	break_last_processed_turn = turn
	# One skipped action spends one stack. BREAK_TURNS (2) is two skips.
	# consume_status defaults to "all stacks" when the count is omitted.
	consume_status(StatusTypes.Status.BREAK, 1)
	if not is_broken():
		break_hits = 0