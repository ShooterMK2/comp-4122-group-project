class_name BattleSession
extends RefCounted
# All battle rules for one fight, with no nodes and no UI.
# Chanting model: matches that already exist on the board are "planned" (bright frames).
# They are committed (queued + cleared) when you lock one, place a fragment onto one,
# or press CAST.

signal log_line(kind: String, text: String)

const ULTIMATE_MIN_CHARGE := 100.0   # must equal the literal in UltimateResolver.charge_ratio
const STAT_NAMES := ["ATK", "DEF", "SPD"]
const REJECTED_COLOR := Color(0.55, 0.55, 0.55)
const _Matcher := preload("res://scripts/battle/systems/spell_matcher.gd")

var state: BattleState
var board := CastingBoardModel.new()
var deck: TurnDeck
var spells: Array[SpellDefinition] = []
var queue: Array[QueuedSpell] = []
var outlined: Dictionary = {}          # cell -> colour: committed frames + planned frames
var ghosts: Dictionary = {}            # cell -> element of cleared cells
var placed_this_turn := 0
var spell_damage_total := 0
var basic_damage_total := 0
var plan: Array[Dictionary] = []       # planned matches; each has "rejected": bool
var reserved: Array[Dictionary] = []   # unused now (locking commits immediately); kept for callers
var _rejected: Dictionary = {}
var _committed_frames: Dictionary = {}


func _init(p_state: BattleState, p_draw: FragmentDeckDraw, p_spells: Array[SpellDefinition]) -> void:
	state = p_state
	deck = TurnDeck.new(p_draw)
	spells = p_spells


# ---------- outcome and turn order ----------

func outcome() -> int:
	if state.player.is_dead():
		return -1
	if state.all_enemies_dead():
		return 1
	return 0


func next_actor() -> int:
	var lines: Array[String] = []
	var actor := TurnOrderSystem.next_actor(state, lines)
	say_lines(lines)
	return actor


## Tick this enemy's stat timers and re-sort the bar before the action is shown.
func prepare_enemy_turn(actor: int) -> void:
	var index := actor - 1
	if index < 0 or index >= state.enemies.size():
		return
	var enemy := state.enemies[index]
	if enemy.is_dead():
		return
	enemy.advance_stat_timers()
	TurnOrderSystem.refresh(state)


func run_enemy_turn(actor: int) -> String:
	var index := actor - 1
	var text := intent_text(index)
	var lines: Array[String] = []
	TurnResolver.run_enemy_action(state, index, lines)
	TurnOrderSystem.refresh(state)
	say_lines(lines)
	return text


func complete_enemy_turn(actor: int) -> void:
	TurnOrderSystem.finish_action(state, actor)


func intent_text(index: int) -> String:
	var enemy := state.enemies[index]
	if enemy.is_dead():
		return "Destroyed"
	if enemy.is_broken():
		return "BROKEN (skips turn)"
	if enemy.get_status(StatusTypes.Status.FREEZE) > 0:
		return "FROZEN (skips turn)"
	var intent := EnemyScriptedAi.get_intent(state, index)
	return str(intent.get("name", "Idle"))


## Returns false when Shock skips the turn. Aging and stat timers still happen.
## New special tiles and the draw do not, and the caller must end the turn.
func begin_player_turn() -> bool:
	state.ultimate_active = false
	state.player.set_damage_output_multiplier(state.player.base_damage_output_multiplier)
	board.advance_special_tiles()
	state.player.advance_stat_timers()
	TurnOrderSystem.refresh(state)
	state.ensure_valid_target()
	say("round", "--- Your turn (round %d) ---" % state.turn)
	if SkillResolver.should_shock_skip(state.player):
		say("system", "Shock: you lose this turn.")
		return false
	var tiles := board.spawn_special_tiles()
	if not tiles.is_empty():
		var names: Array[String] = []
		for tile in tiles:
			names.append(_special_name(tile))
		say("system", "Special tiles appeared: %s." % ", ".join(names))
	var count := maxi(1, BattleConfig.HAND_SIZE - state.overload_debt)
	if state.overload_debt > 0:
		say("system", "Overload: you draw %d fewer fragments this turn." % state.overload_debt)
		state.overload_debt = 0
	deck.draw_hand(count)
	placed_this_turn = 0
	spell_damage_total = 0
	basic_damage_total = 0
	_rejected.clear()
	_committed_frames.clear()
	ghosts.clear()
	refresh_plan()
	return true


func finish_player_turn(lines: Array[String] = []) -> void:
	TurnResolver.end_turn_effects(state.player, lines)
	say_lines(lines)
	TurnOrderSystem.finish_action(state, TurnOrderSystem.PLAYER)
	deck.end_turn()
	queue.clear()
	_clear_visuals()


# ---------- chanting: placing ----------

# True if the fragment fits, treating the cells of planned (enabled) matches as free,
# because placing there commits that match first.
func can_place_over_plan(f: FragmentData, anchor: Vector2i) -> bool:
	var planned := _planned_cells()
	for c in f.cells:
		var p: Vector2i = anchor + c
		if not board.in_bounds(p) or board.is_locked(p):
			return false
		if not board.is_empty(p) and not planned.has(p):
			return false
	return true


func place_fragment(index: int, anchor: Vector2i) -> String:
	var fragment := deck.fragment_at(index)
	if fragment == null:
		return "Select a fragment first."
	if not can_place_over_plan(fragment, anchor):
		return "Can't place there."
	_committed_frames.clear()
	ghosts.clear()
	_commit_plan_overlapping(fragment, anchor)
	if not board.place(fragment, anchor):
		refresh_plan()
		return "Can't place there."
	deck.play(index)
	placed_this_turn += fragment.cells.size()
	refresh_plan()
	return ""


func _planned_cells() -> Dictionary:
	var cells := {}
	for entry in plan:
		if entry["rejected"]:
			continue
		for p in entry["cells"]:
			cells[p] = true
	return cells


# Placing onto a planned match counts as locking it: commit it, then place.
func _commit_plan_overlapping(f: FragmentData, anchor: Vector2i) -> void:
	var target := {}
	for c in f.cells:
		target[anchor + c] = true
	var to_commit: Array[Dictionary] = []
	for entry in plan:
		if entry["rejected"]:
			continue
		for p in entry["cells"]:
			if target.has(p):
				to_commit.append(entry)
				break
	for entry in to_commit:
		_commit_match(entry, queue.size())


# ---------- chanting: planning ----------

# Rebuilds the planned matches: strongest first, no overlapping cells.
func refresh_plan() -> void:
	plan.clear()
	var hits: Array = _Matcher.find_matches(board, spells)
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank(a) > _rank(b))
	var used := {}
	for hit: Dictionary in hits:
		var clash := false
		for p in hit["cells"]:
			if used.has(p):
				clash = true
				break
		if clash:
			continue
		for p in hit["cells"]:
			used[p] = true
		var entry: Dictionary = hit.duplicate()
		entry["rejected"] = _rejected.has(_key(hit))
		plan.append(entry)
	_rebuild_outlined()


func _rank(hit: Dictionary) -> Array:
	var spell: SpellDefinition = hit["spell"]
	return [spell.base_damage, (hit["cells"] as Array).size(), -spells.find(spell)]


func _key(hit: Dictionary) -> String:
	var top := Vector2i(9999, 9999)
	for p: Vector2i in hit["cells"]:
		if p.y < top.y or (p.y == top.y and p.x < top.x):
			top = p
	return "%s@%d,%d" % [(hit["spell"] as SpellDefinition).id, top.x, top.y]


func _rebuild_outlined() -> void:
	outlined = _committed_frames.duplicate()
	for entry in plan:
		var col: Color = REJECTED_COLOR if entry["rejected"] else element_color(entry["spell"])
		for p in entry["cells"]:
			outlined[p] = col


func strongest_match() -> Dictionary:
	var best: Dictionary = {}
	var best_damage := -1
	for entry in plan:
		if entry["rejected"]:
			continue
		var dmg := match_damage(entry)
		if dmg > best_damage:
			best_damage = dmg
			best = entry
	return best


func pending_projected(definition: SpellDefinition) -> int:
	for entry in plan:
		if not entry["rejected"] and entry["spell"] == definition:
			return match_damage(entry)
	return -1


func match_damage(hit: Dictionary) -> int:
	var q := QueuedSpell.new(hit["spell"], [], hit["special_tiles"])
	var one: Array[QueuedSpell] = [q]
	var preview := SpellResolver.preview(one, 0, state)
	var damages: Array = preview["spell_damages"]
	return int(damages[0]) if not damages.is_empty() else 0


# Right-click on a planned frame disables it; right-click again restores it.
func reject_at(anchor: Vector2i) -> bool:
	for entry in plan:
		if not entry["rejected"] and (entry["cells"] as Array).has(anchor):
			_rejected[_key(entry)] = true
			refresh_plan()
			return true
	return false


func restore_rejected_at(anchor: Vector2i) -> bool:
	for entry in plan:
		if entry["rejected"] and (entry["cells"] as Array).has(anchor):
			_rejected.erase(_key(entry))
			refresh_plan()
			return true
	return false


# ---------- chanting: manual selection ----------

# Spells whose pattern is exactly the selected cells, strongest first.
func selection_matches(selection: Array) -> Array:
	var out: Array = []
	if selection.is_empty():
		return out
	var want := {}
	for p in selection:
		want[p] = true
	for hit: Dictionary in _Matcher.find_matches(board, spells):
		var cells: Array = hit["cells"]
		if cells.size() != want.size():
			continue
		var same := true
		for p in cells:
			if not want.has(p):
				same = false
				break
		if same:
			out.append(hit)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return match_damage(a) > match_damage(b))
	return out


func pick(hits: Array, choice: int) -> Dictionary:
	if hits.is_empty():
		return {}
	return hits[posmod(choice, hits.size())]


# Locks a match immediately: queues the spell and clears its cells.
func commit_manual_match(hit: Dictionary) -> void:
	if hit.is_empty():
		return
	_commit_match(hit, queue.size())
	refresh_plan()

func commit_plan_at(anchor: Vector2i) -> bool:
	for entry in plan:
		if not entry["rejected"] and (entry["cells"] as Array).has(anchor):
			_commit_match(entry, queue.size())
			refresh_plan()
			return true
	return false


# Locking commits at once, so nothing is ever held in a reserved state.
func reserved_cells() -> Dictionary:
	return {}


func is_reserved(_p: Vector2i) -> bool:
	return false


func unreserve_at(_p: Vector2i) -> bool:
	return false


func _commit_match(hit: Dictionary, match_index: int) -> void:
	var spell: SpellDefinition = hit["spell"]
	var color := element_color(spell)
	var cells: Array = hit["cells"]
	var elements: Array = hit["elements"]
	var special: Array = hit["special_tiles"]
	for i in cells.size():
		_committed_frames[cells[i]] = color
		ghosts[cells[i]] = elements[i]
	board.clear_cells(cells)
	var element_list: Array[int] = []
	for e in elements:
		element_list.append(e)
	var special_list: Array[int] = []
	for t in special:
		special_list.append(t)
	queue.append(QueuedSpell.new(spell, element_list, special_list))
	for fx in spell.effects:
		if fx.kind == SpellEffect.Kind.OVERLOAD:
			deck.draw_extra(fx.amount)
			state.overload_debt += fx.amount2
			say("system", "Overload! Drew %d extra fragments, next turn -%d." % [fx.amount, fx.amount2])
	say("player", "Formed %s." % spell.display_name)
	_rebuild_outlined()


func queued_count(definition: SpellDefinition) -> int:
	var n := 0
	for q in queue:
		if q.definition == definition:
			n += 1
	return n


func first_queued(definition: SpellDefinition) -> QueuedSpell:
	for q in queue:
		if q.definition == definition:
			return q
	return null


func is_deadlocked() -> bool:
	return not state.over and placed_this_turn == 0 and queue.is_empty() \
			and DeadlockDetector.is_deadlocked(board, deck.hand)


# ---------- casting ----------

# Commits every enabled planned match, then starts casting.
func start_casting() -> void:
	var todo: Array[Dictionary] = plan.duplicate()
	for entry in todo:
		if not entry["rejected"]:
			_commit_match(entry, queue.size())
	plan.clear()
	_rejected.clear()
	_rebuild_outlined()
	spell_damage_total = 0
	basic_damage_total = 0
	say("system", "Casting begins: %d spells built, %d tiles on the board." % [
			queue.size(), board.filled_count()])


# target_index: enemy slot, or -1 for the player (self-target spells only).
func cast_queued(definition: SpellDefinition, target_index: int) -> String:
	var queue_index := -1
	for i in queue.size():
		if queue[i].definition == definition:
			queue_index = i
			break
	if queue_index < 0:
		return "That spell is not in your queue."
	var is_self := definition.target_kind == SpellDefinition.TargetKind.SELF
	if is_self != (target_index < 0):
		return "Drop this spell on yourself." if is_self else "Drop this spell on an enemy."
	if target_index >= 0:
		if target_index >= state.enemies.size() or state.enemies[target_index].is_dead():
			return "Choose a living enemy."
		state.target_index = target_index
	var q: QueuedSpell = queue.pop_at(queue_index)
	var lines: Array[String] = []
	spell_damage_total += SpellResolver.resolve_spell(q, state, lines)
	_add_charge(_charge_for(q))
	say_lines(lines)
	var hit := state.player if is_self else state.enemies[target_index]
	say("system", "- %s now at HP %d/%d" % [hit.display_name, hit.hp, hit.max_hp])
	TurnOrderSystem.refresh(state)
	return ""


func cast_basic_attack() -> void:
	var tiles := board.filled_count()
	state.ensure_valid_target()
	var lines: Array[String] = []
	basic_damage_total = SpellResolver.resolve_basic_attack(tiles, state, lines)
	say_lines(lines)


func turn_total_line() -> String:
	return "Turn total: spells %d + tiles %d = %d" % [spell_damage_total, basic_damage_total,
			spell_damage_total + basic_damage_total]


func _charge_for(q: QueuedSpell) -> float:
	var cells := q.definition.pattern.cells.size()
	var charge: float = BattleConfig.CHARGE_LEVEL_1
	if cells >= 8:
		charge = BattleConfig.CHARGE_LEVEL_3
	elif cells >= 5:
		charge = BattleConfig.CHARGE_LEVEL_2
	charge += q.special_tiles.size() * BattleConfig.CHARGE_SPECIAL_TILE
	return charge


func _add_charge(amount: float) -> void:
	if state.ultimate_active:
		return
	state.charge_gauge = minf(BattleConfig.CHARGE_GAUGE_MAX, state.charge_gauge + amount)


# ---------- ultimate ----------

func can_use_ultimate() -> bool:
	return not state.over and not state.ultimate_active and state.charge_gauge >= ULTIMATE_MIN_CHARGE


func use_ultimate() -> bool:
	if not can_use_ultimate():
		return false
	var spent := state.charge_gauge
	state.charge_gauge = 0.0
	var lines: Array[String] = []
	UltimateResolver.activate(state, RunState.equipped_ultimate(), spent, lines)
	say_lines(lines)
	return true


# ---------- deadlock ----------

func backlash_check() -> Dictionary:
	return DeadlockResolver.check_backlash(state)


func backlash() -> bool:
	var lines: Array[String] = []
	var ok := DeadlockResolver.backlash(state, board, lines)
	say_lines(lines)
	if ok:
		_clear_visuals()
	return ok


func fizzle() -> void:
	var lines: Array[String] = []
	DeadlockResolver.fizzle(board, lines)
	say_lines(lines)
	_clear_visuals()


func _clear_visuals() -> void:
	plan.clear()
	_rejected.clear()
	_committed_frames.clear()
	ghosts.clear()
	_rebuild_outlined()


# ---------- colours ----------

static func element_color(spell: SpellDefinition) -> Color:
	match spell.primary_element():
		Elements.Element.FIRE:
			return Color(1.0, 0.4, 0.3)
		Elements.Element.ICE:
			return Color(0.4, 0.8, 1.0)
		Elements.Element.EARTH:
			return Color(0.6, 0.8, 0.3)
		Elements.Element.WIND:
			return Color(0.5, 1.0, 0.7)
		Elements.Element.LIGHTNING:
			return Color(1.0, 0.9, 0.3)
		Elements.Element.DARK:
			return Color(0.6, 0.4, 0.8)
		_:
			return Color.WHITE


# ---------- log ----------

func say(kind: String, text: String) -> void:
	log_line.emit(kind, text)


func say_lines(lines: Array[String]) -> void:
	for line in lines:
		log_line.emit(_classify(line), line)


func _classify(line: String) -> String:
	if line.begins_with("=") or line.begins_with("---"):
		return "round"
	if "Shield Break" in line or "SHATTER" in line:
		return "weak"
	if line.begins_with(state.player.display_name):
		return "player"
	for enemy in state.enemies:
		if line.begins_with(enemy.display_name):
			return "enemy"
	return "system"


static func _special_name(tile: int) -> String:
	if CastingBoardModel.is_heal(tile):
		return "Heal"
	var prefix := "Buff" if CastingBoardModel.is_buff(tile) else "Debuff"
	return "%s %s" % [prefix, STAT_NAMES[CastingBoardModel.special_stat(tile)]]
