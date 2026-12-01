class_name BattleSession
extends RefCounted
# All battle rules for one fight, with no nodes and no UI. The controller calls these methods
# after checking BattleFlow, and redraws afterwards. Methods that can be refused return an
# error text ("" = success).

signal log_line(kind: String, text: String)

const ULTIMATE_MIN_CHARGE := 100.0   # must equal the literal in UltimateResolver.charge_ratio
const STAT_NAMES := ["ATK", "DEF", "SPD"]

var SpellMatcher := preload("res://scripts/battle/systems/spell_matcher.gd")
var state: BattleState
var board := CastingBoardModel.new()
var deck: TurnDeck
var spells: Array[SpellDefinition] = []
var queue: Array[QueuedSpell] = []
var outlined: Dictionary = {}          # cell -> colour, the matched cells shown on the board
var ghosts: Dictionary = {}            # cell -> element of those cells
var placed_this_turn := 0
var spell_damage_total := 0
var basic_damage_total := 0

var pending_matches: Array[Dictionary] = []   # live auto plan (strongest first)
var reserved: Array[Dictionary] = []          # matches the player locked by hand
var rejected: Dictionary = {}                 # match key -> true, auto matches the player disabled
var _score_cache: Dictionary = {}             # match key -> projected damage (one pass only)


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


func run_enemy_turn(actor: int) -> String:
	var index := actor - 1
	var text := intent_text(index)
	var lines: Array[String] = []
	TurnResolver.run_enemy_action(state, index, lines)
	say_lines(lines)
	return text


## Call after the skill banner finishes so the turn bar advances with the action.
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


## false = Shock skipped the action. The controller still runs end-of-turn effects.
func begin_player_turn() -> bool:
	state.ultimate_active = false
	state.player.set_damage_output_multiplier(state.player.base_damage_output_multiplier)
	board.advance_special_tiles()
	state.player.advance_stat_tile_turn()
	for enemy in state.enemies:
		enemy.advance_stat_tile_turn()
	state.ensure_valid_target()
	say("round", "--- Your turn (round %d) ---" % state.turn)
	if SkillResolver.should_shock_skip(state.player):
		say("system", "You are Shocked and fail to act.")
		placed_this_turn = 0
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
	_reset_marks()
	_highlight_matches()
	return true


func finish_player_turn(lines: Array[String] = []) -> void:
	TurnResolver.end_turn_effects(state.player, lines)
	say_lines(lines)
	TurnOrderSystem.finish_action(state, TurnOrderSystem.PLAYER)
	deck.end_turn()
	queue.clear()
	_reset_marks()


func _reset_marks() -> void:
	outlined.clear()
	ghosts.clear()
	pending_matches.clear()
	reserved.clear()
	rejected.clear()
	_score_cache.clear()


# ---------- chanting: fragments and matching ----------

# Places the fragment and refreshes the live match highlights. Nothing is committed here.
func place_fragment(index: int, anchor: Vector2i) -> String:
	var fragment := deck.fragment_at(index)
	if fragment == null:
		return "Select a fragment first."
	if not board.place(fragment, anchor):
		return "Can't place there."
	deck.play(index)
	placed_this_turn += fragment.cells.size()
	ghosts.clear()
	_highlight_matches()
	return ""


static func element_color(spell: SpellDefinition) -> Color:
	return Color.from_hsv(fmod(float(spell.primary_element()) * 0.13, 1.0), 0.75, 1.0)


func is_reserved(p: Vector2i) -> bool:
	for hit in reserved:
		if (hit["cells"] as Array).has(p):
			return true
	return false


func reserved_cells() -> Dictionary:
	var out := {}
	for hit in reserved:
		for p in hit["cells"]:
			out[p] = true
	return out


func selection_matches(cells: Array[Vector2i]) -> Array[Dictionary]:
	return SpellMatcher.match_selection(board, cells, spells)


# choice: which of the matching spells to lock (0 = strongest, wraps around).
func reserve_selection(cells: Array[Vector2i], choice: int = 0) -> String:
	if cells.is_empty():
		return "Select some cells first."
	for p in cells:
		if is_reserved(p):
			return "Part of that is already locked."
	var hits := selection_matches(cells)
	if hits.is_empty():
		return "That shape is not a valid spell."
	_score_cache.clear()
	reserved.append(pick(hits, choice))
	_highlight_matches()
	return ""


func unreserve_at(p: Vector2i) -> bool:
	for i in reserved.size():
		if (reserved[i]["cells"] as Array).has(p):
			reserved.remove_at(i)
			_highlight_matches()
			return true
	return false


func _match_key(hit: Dictionary) -> String:
	var cs: Array = (hit["cells"] as Array).duplicate()
	cs.sort()
	return "%d:%s" % [spells.find(hit["spell"]), str(cs)]


func reject_at(p: Vector2i) -> bool:
	for hit in pending_matches:
		if (hit["cells"] as Array).has(p):
			rejected[_match_key(hit)] = true
			_highlight_matches()
			return true
	return false


func restore_rejected_at(p: Vector2i) -> bool:
	for hit in SpellMatcher.find_matches(board, spells):
		var key := _match_key(hit)
		if rejected.has(key) and (hit["cells"] as Array).has(p):
			rejected.erase(key)
			_highlight_matches()
			return true
	return false


func _overlaps(cells: Array, taken: Dictionary) -> bool:
	for p in cells:
		if taken.has(p):
			return true
	return false


# Always-on: recomputes the casting plan from the current board. Locked groups keep their
# frame (the grid dims them), free auto matches are bright, disabled ones are grey.
func _highlight_matches() -> void:
	_score_cache.clear()
	outlined.clear()
	pending_matches.clear()
	var taken := reserved_cells()
	for hit in reserved:
		var locked_col := element_color(hit["spell"])
		for p in hit["cells"]:
			outlined[p] = locked_col
	var all_hits: Array = SpellMatcher.find_matches(board, spells)
	var candidates: Array = all_hits.filter(func(h):
		return not _overlaps(h["cells"], taken) and not rejected.has(_match_key(h)))
	while not candidates.is_empty():
		var best := _best_match(candidates)
		pending_matches.append(best)
		var col := element_color(best["spell"])
		for p in best["cells"]:
			taken[p] = true
			outlined[p] = col
		candidates = candidates.filter(func(h): return not _overlaps(h["cells"], taken))
	for h in all_hits:
		if rejected.has(_match_key(h)):
			for p in h["cells"]:
				if not outlined.has(p):
					outlined[p] = Color(0.5, 0.5, 0.5)


# Re-rank after something the ranking depends on changed (for example the target).
func refresh_plan() -> void:
	_highlight_matches()


# ---------- ranking (SpellResolver.preview) ----------

# Projected damage of one match against the current target.
func _projected_damage(hit: Dictionary) -> int:
	var key := _match_key(hit)
	if _score_cache.has(key):
		return _score_cache[key]
	var element_list: Array[int] = []
	for e in hit["elements"]:
		element_list.append(e)
	var special_list: Array[int] = []
	for t in hit["special_tiles"]:
		special_list.append(t)
	var one: Array[QueuedSpell] = [QueuedSpell.new(hit["spell"], element_list, special_list)]
	var result := SpellResolver.preview(one, 0, state)
	var damages: Array = result["spell_damages"]
	var dmg := int(damages[0]) if not damages.is_empty() else 0
	_score_cache[key] = dmg
	return dmg


func match_damage(hit: Dictionary) -> int:
	return _projected_damage(hit)


# Ranking: projected damage, then most tiles, then base damage, then earlier in the list.
func _rank_key(hit: Dictionary) -> Array:
	var spell: SpellDefinition = hit["spell"]
	return [_projected_damage(hit), (hit["cells"] as Array).size(),
			spell.base_damage, -spells.find(spell)]


func _best_match(choices: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_key: Array = []
	for hit: Dictionary in choices:
		var key := _rank_key(hit)
		if best.is_empty() or key > best_key:
			best = hit
			best_key = key
	return best


func best_of(hits: Array) -> Dictionary:
	return _best_match(hits)


# All matches, strongest first. Used by the Tab / wheel chooser.
func ranked(hits: Array) -> Array:
	var out: Array = hits.duplicate()
	out.sort_custom(func(a, b): return _rank_key(a) > _rank_key(b))
	return out


# The choice-th strongest match (wraps around).
func pick(hits: Array, choice: int) -> Dictionary:
	if hits.is_empty():
		return {}
	var r := ranked(hits)
	return r[posmod(choice, r.size())]


# ---------- strongest-spell marker ----------

# Strongest of everything planned (locked + auto). {} if nothing deals damage.
func strongest_match() -> Dictionary:
	var all: Array = reserved.duplicate()
	all.append_array(pending_matches)
	if all.is_empty():
		return {}
	var best := _best_match(all)
	return best if _projected_damage(best) > 0 else {}


# Projected damage for a spell's best planned match; -1 if it has none.
func pending_projected(definition: SpellDefinition) -> int:
	var best := -1
	var all: Array = reserved.duplicate()
	all.append_array(pending_matches)
	for hit in all:
		if hit["spell"] == definition:
			best = maxi(best, _projected_damage(hit))
	return best


# ---------- committing ----------

func _commit_match(hit: Dictionary, _match_index: int) -> void:
	var color := element_color(hit["spell"])
	var cells: Array = hit["cells"]
	var elements: Array = hit["elements"]
	var special: Array = hit["special_tiles"]
	for i in cells.size():
		outlined[cells[i]] = color
		ghosts[cells[i]] = elements[i]
	board.clear_cells(cells)
	var element_list: Array[int] = []
	for e in elements:
		element_list.append(e)
	var special_list: Array[int] = []
	for t in special:
		special_list.append(t)
	var spell: SpellDefinition = hit["spell"]
	queue.append(QueuedSpell.new(spell, element_list, special_list))
	for fx in spell.effects:
		if fx.kind == SpellEffect.Kind.OVERLOAD:
			deck.draw_extra(fx.amount)
			state.overload_debt += fx.amount2
			say("system", "Overload! Drew %d extra fragments, next turn -%d." % [fx.amount, fx.amount2])
	say("player", "Formed %s." % spell.display_name)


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

# Commits your locked groups first, then the auto plan for the remaining cells.
func start_casting() -> void:
	_score_cache.clear()
	_highlight_matches()
	var auto_plan := pending_matches.duplicate()
	var locked := reserved.duplicate()
	outlined.clear()
	ghosts.clear()
	var n := 0
	for hit in locked:
		_commit_match(hit, n)
		n += 1
	for hit in auto_plan:
		_commit_match(hit, n)
		n += 1
	reserved.clear()
	rejected.clear()
	pending_matches.clear()
	_score_cache.clear()
	spell_damage_total = 0
	basic_damage_total = 0
	say("system", "Casting begins: %d spells built, %d tiles on the board." % [
			queue.size(), board.filled_count()])


# target_index: enemy slot, or -1 for the player (self-target spells only).
func cast_queued(definition: SpellDefinition, target_index: int) -> String:
	_score_cache.clear()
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
	if tiles > 0:
		_add_charge(BattleConfig.CHARGE_BASIC_ATTACK)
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
		_reset_marks()
	return ok


func fizzle() -> void:
	var lines: Array[String] = []
	DeadlockResolver.fizzle(board, lines)
	say_lines(lines)
	_reset_marks()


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
