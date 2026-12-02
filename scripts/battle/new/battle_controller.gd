class_name BattleController
extends Control
# Wires the battle scene to a BattleSession. Rules live in BattleSession; "what is allowed
# right now" lives in BattleFlow; this node only translates UI input and redraws.

signal battle_finished(result: BattleResult)
signal enemy_acted(enemy_index: int, text: String)

const LevelUpModalScript = preload("res://scripts/run/ui/level_up_modal.gd")
const EXPLORATION_SCENE := "res://scenes/exploration/exploration_scene.tscn"

@export var encounter: EncounterDefinition
@export var enemy_action_delay := 0.6
## When true (default), build enemies from RunState / ZoneEncounters. Exported encounter is editor fallback.
@export var use_run_encounter := true

@onready var _battlefield: BattlefieldPanel = %Battlefield
@onready var _top_panel: TopPanel = %TopPanel
@onready var _io: BattleIO = %BattleIO
@onready var _result: ResultOverlay = %ResultOverlay
@onready var _console: LogConsole = %LogConsole
@onready var _deadlock: n_DeadlockOverlay = %DeadlockOverlay

var SpellMatcher := preload("res://scripts/battle/systems/spell_matcher.gd")
var _session: BattleSession
var _flow := BattleFlow.new()
var _selected_fragment := -1
var _selected_spell: SpellDefinition
var _inspect_player := false
var _result_data: BattleResult
var _started := false
var _level_up_modal: CanvasLayer

var _manual_selection: Array[Vector2i] = []
var _manual_choice := 0            # which matching spell Tab / wheel selected (0 = strongest)
var _dragging := false
var _last_press_cell := Vector2i(-1, -1)
var _last_press_ms := 0
var _ignore_drag := false


func _ready() -> void:
	_deadlock.hide()
	_level_up_modal = LevelUpModalScript.new()
	add_child(_level_up_modal)
	_level_up_modal.offer_chosen.connect(_on_level_up_offer_chosen)
	if use_run_encounter:
		start_from_run()
	elif encounter != null:
		start(encounter)
	ScreenTransition.fade_in()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.keycode == KEY_K:
		_debug_kill_all_enemies()
		return


func _debug_kill_all_enemies() -> void:
	if _session == null or _session.state.over:
		return
	for enemy in _session.state.enemies:
		enemy.hp = 0
	_refresh_all()
	if _session.state.all_enemies_dead():
		_conclude(true)


func start_from_run() -> void:
	start(BattleSetup.pending_encounter_definition())


func start(p_encounter: EncounterDefinition) -> void:
	if _started:
		return
	_session = BattleSetup.create(p_encounter)
	if _session == null:
		push_error("BattleController: the battle could not be built.")
		return
	_started = true
	encounter = p_encounter
	_session.log_line.connect(_on_log_line)
	_battlefield.setup(_session.state)
	_io.board_view.bind(_session.board, _session.deck.fragment_at)
	_io.board_view.placeable = _session.can_place_over_plan
	_connect_signals()
	_refresh_all()
	_advance()


func _connect_signals() -> void:
	_io.cast_pressed.connect(_on_cast_pressed)
	_io.end_turn_pressed.connect(_on_end_turn_pressed)
	_io.spell_zone.card_clicked.connect(_on_card_clicked)
	_io.board_view.cell_clicked.connect(_on_cell_clicked)
	_io.board_view.fragment_dropped.connect(_place)
	_io.board_view.manual_press.connect(_on_manual_press)
	_io.board_view.manual_drag.connect(_on_manual_drag)
	_io.board_view.manual_remove.connect(_on_manual_remove)
	_io.hand_view.card_selected.connect(_on_hand_selected)
	_io.hand_view.card_rotate.connect(_on_hand_rotate)
	_io.hand_view.card_drag_started.connect(_on_hand_drag_started)
	_battlefield.enemy_clicked.connect(_on_enemy_clicked)
	_battlefield.player_clicked.connect(_on_player_clicked)
	_battlefield.ultimate_pressed.connect(_on_ultimate_pressed)
	_battlefield.spell_dropped_on.connect(_on_spell_dropped)
	_deadlock.backlash_pressed.connect(_on_backlash)
	_deadlock.fizzle_pressed.connect(_on_fizzle)
	_result.restart_pressed.connect(_on_result_confirmed)


# Tab / mouse wheel cycles through the spells that fit the current manual selection.
# Uses _input because Tab is otherwise consumed by focus navigation.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and not event.pressed and _dragging:
		_dragging = false
		if _started:
			_refresh_board()
	if not _started or not _manual_ok() or _manual_selection.is_empty():
		return
	var step := 0
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == KEY_TAB:
		step = -1 if event.shift_pressed else 1
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			step = -1
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			step = 1
	if step == 0:
		return
	var hits: Array = _session.selection_matches(_manual_selection)
	if hits.size() < 2:
		return
	_manual_choice = posmod(_manual_choice + step, hits.size())
	_describe_selection()
	_refresh_board()
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not _started or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if _flow.can_cast_spell() and event.is_action_pressed("ui_cancel"):
		_clear_spell_selection()
	elif _flow.can_place() and event.keycode == KEY_R:
		_rotate(_selected_fragment)


func _advance() -> void:
	while not _session.state.over:
		var actor := _session.next_actor()
		if actor < 0:
			_check_outcome()
			return
		if actor == TurnOrderSystem.PLAYER:
			_begin_player_turn()
			return
		_flow.enter(BattleFlow.Phase.ENEMY_TURN)
		_io.set_phase(BattleIO.Phase.ENEMY)
		_io.set_hint("Enemy turn...")
		_session.prepare_enemy_turn(actor)
		_refresh_all()
		var enemy_index := actor - 1
		var skill_name := _session.intent_text(enemy_index)
		# Name appears at once, the hit lands, then the plaque stays for 2.8 seconds.
		_battlefield.begin_enemy_skill_banner(enemy_index, skill_name)
		if not is_inside_tree() or _flow.is_ended():
			return
		var text := _session.run_enemy_turn(actor)
		enemy_acted.emit(enemy_index, text)
		_refresh_all()
		if _session.state.player.is_dead():
			_battlefield.cancel_enemy_skill_banner()
			_check_outcome()
			return
		await _battlefield.finish_enemy_skill_banner()
		if not is_inside_tree() or _flow.is_ended():
			return
		_session.complete_enemy_turn(actor)
		_refresh_all()
		if _check_outcome():
			return


func _begin_player_turn() -> void:
	if not _session.begin_player_turn():
		_finish_player_turn()
		return
	_selected_fragment = -1
	_selected_spell = null
	_inspect_player = false
	_manual_selection.clear()
	_manual_choice = 0
	_flow.enter(BattleFlow.Phase.CHANTING)
	_battlefield.set_drop_enabled(false)
	_io.set_phase(BattleIO.Phase.CHANTING)
	_io.set_hint("Chanting: bright frames = spells that will form (★ = strongest). Right-click a frame to disable it. Draw your own shape and double-click to lock it. Then CAST.")
	if _session.is_deadlocked():
		_open_deadlock()
	_refresh_all()


func _finish_player_turn(extra: Array[String] = []) -> void:
	_session.finish_player_turn(extra)
	_selected_fragment = -1
	_selected_spell = null
	_manual_selection.clear()
	_manual_choice = 0
	_flow.enter(BattleFlow.Phase.ENEMY_TURN)
	if _check_outcome():
		return
	_advance()


func _check_outcome() -> bool:
	var result := _session.outcome()
	if result == 0:
		return false
	_conclude(result > 0)
	return true


func _conclude(won: bool) -> void:
	if _flow.is_ended():
		return
	_flow.enter(BattleFlow.Phase.ENDED)
	_session.state.over = true
	_battlefield.set_drop_enabled(false)
	_deadlock.hide()
	_result_data = BattleOutcome.conclude(_session.state, won)
	var xp_note := ""
	if won:
		var total_xp := _result_data.xp_gained + _result_data.zone_xp
		if total_xp > 0:
			xp_note = "  |  +%d XP" % total_xp
		if _result_data.gold_gained > 0:
			xp_note += "  |  +%d gold" % _result_data.gold_gained
	_session.say("system", ("VICTORY! All enemies are down." if won else "DEFEAT... you ran out of HP.") + xp_note)
	_refresh_all()
	_result.show_result(won, _result_data.result_subtitle, _result_data.summary(),
			_result_data.zone_cleared)


func _on_result_confirmed() -> void:
	if not battle_finished.get_connections().is_empty():
		battle_finished.emit(_result_data)
		return
	if _result_data != null and _result_data.won and RunState.has_pending_level_ups():
		_present_next_level_up()
		return
	await _return_to_map()


func _present_next_level_up() -> void:
	if not RunState.has_pending_level_ups():
		await _return_to_map()
		return
	if _result != null:
		_result.visible = false
	_level_up_modal.present(RunState.peek_pending_level_up())


func _on_level_up_offer_chosen(index: int) -> void:
	var err := RunState.choose_level_up_offer(index)
	if err != "":
		_on_log_line("system", err)
		return
	_level_up_modal.dismiss()
	if RunState.has_pending_level_ups():
		_present_next_level_up()
	else:
		await _return_to_map()


func _return_to_map() -> void:
	await ScreenTransition.fade_out()
	get_tree().change_scene_to_file(EXPLORATION_SCENE)


# ---------- chanting input: fragments ----------

func _on_hand_selected(index: int) -> void:
	if not _flow.can_place():
		return
	_selected_fragment = -1 if _selected_fragment == index else index
	_refresh_hand.call_deferred()


func _on_hand_drag_started(index: int) -> void:
	if _flow.can_place():
		_selected_fragment = index


func _on_hand_rotate(index: int) -> void:
	if not _flow.can_place():
		return
	_selected_fragment = index
	_rotate(index)


func _rotate(index: int) -> void:
	if index < 0 or index >= _session.deck.hand.size():
		return
	_session.deck.rotate_at(index)
	_refresh_hand.call_deferred()


# Placement only: with no fragment selected, clicks belong to the manual-selection handlers.
func _on_cell_clicked(anchor: Vector2i) -> void:
	if not _flow.can_place() or _selected_fragment < 0:
		return
	_place(_selected_fragment, anchor)


func _place(index: int, anchor: Vector2i) -> void:
	if not _flow.can_place():
		return
	# Selection already valid: commit it first so its cells are free.
	_commit_manual_selection()
	var fragment := _session.deck.fragment_at(index)
	var tiles := fragment.cells.size() if fragment != null else 0
	var error := _session.place_fragment(index, anchor)
	if not error.is_empty():
		_io.set_hint(error)
		return
	_selected_fragment = -1
	# Selection completed by the new tiles: commit it now.
	_commit_manual_selection()
	_io.set_hint("Placed %d tiles." % tiles)
	_refresh_all.call_deferred()


func _commit_manual_selection() -> void:
	if _manual_selection.is_empty():
		return
	var matches := _valid_manual_matches()
	if matches.is_empty():
		return
	_session.commit_manual_match(_session.pick(matches, _manual_choice))
	_manual_selection.clear()
	_manual_choice = 0


# ---------- chanting input: manual selection ----------

func _manual_ok() -> bool:
	return _flow.can_place() and _selected_fragment < 0


func _on_manual_press(anchor: Vector2i, _is_double: bool) -> void:
	if not _manual_ok():
		return
	_ignore_drag = false
	var now := Time.get_ticks_msec()
	var is_double := anchor == _last_press_cell and now - _last_press_ms < 400
	_last_press_cell = anchor
	_last_press_ms = now
	if _session.board.is_empty(anchor):
		_ignore_drag = true
		_last_press_cell = Vector2i(-1, -1)
		if not _manual_selection.is_empty():
			_manual_selection.clear()
			_manual_choice = 0
			_io.set_hint("Selection cleared.")
			_refresh_board()
		return
	if _session.is_reserved(anchor):
		_session.unreserve_at(anchor)
		_ignore_drag = true
		_last_press_cell = Vector2i(-1, -1)
		_io.set_hint("Unlocked.")
		_refresh_board()
		return
	if is_double:
		_last_press_cell = Vector2i(-1, -1)
		if _valid_manual_matches().is_empty() and _session.commit_plan_at(anchor):
			for i in range(_manual_selection.size() - 1, -1, -1):
				if _session.board.is_empty(_manual_selection[i]):
					_manual_selection.remove_at(i)
			_manual_choice = 0
			_io.set_hint("Locked.")
			_refresh_all()
			return
		_lock_selection()
		return
	_dragging = true
	_add_to_selection(anchor)

func _on_manual_drag(anchor: Vector2i) -> void:
	if _manual_ok() and not _ignore_drag:
		_add_to_selection(anchor)


func _valid_manual_matches() -> Array[Dictionary]:
	if _manual_selection.is_empty():
		return []
	return SpellMatcher.match_selection(_session.board, _manual_selection, _session.spells)


func _strongest_match(matches: Array[Dictionary]) -> Dictionary:
	var best: Dictionary = {}
	var best_damage := -1
	for m in matches:
		var dmg := _match_damage(m)
		if dmg > best_damage:
			best_damage = dmg
			best = m
	return best


func _match_damage(m: Dictionary) -> int:
	var q := QueuedSpell.new(m["spell"], [], m["special_tiles"])
	var one: Array[QueuedSpell] = [q]
	var preview := SpellResolver.preview(one, 0, _session.state)
	var damages: Array = preview["spell_damages"]
	return int(damages[0]) if not damages.is_empty() else 0


# Right-click: unlock > drop from selection > disable auto match > restore > clear selection.
func _on_manual_remove(anchor: Vector2i) -> void:
	if not _manual_ok():
		return
	_manual_choice = 0
	if _session.unreserve_at(anchor):
		_io.set_hint("Unlocked.")
	elif _manual_selection.has(anchor):
		_manual_selection.erase(anchor)
	elif _session.reject_at(anchor):
		_io.set_hint("Auto match disabled (grey). Right-click it again to restore.")
	elif _session.restore_rejected_at(anchor):
		_io.set_hint("Auto match restored.")
	else:
		_manual_selection.clear()
	_refresh_board()


func _add_to_selection(anchor: Vector2i) -> void:
	if _session.board.is_empty(anchor) or _session.is_reserved(anchor) \
			or _manual_selection.has(anchor):
		return
	if _session.is_reserved(anchor) or _manual_selection.has(anchor):
		return
	_manual_selection.append(anchor)
	_manual_choice = 0
	_describe_selection()
	_refresh_board()


func _describe_selection() -> void:
	var hits: Array = _session.selection_matches(_manual_selection)
	if hits.is_empty():
		_io.set_hint("Selection: %d cells (not a spell yet)." % _manual_selection.size())
		return
	var spell: SpellDefinition = _session.pick(hits, _manual_choice)["spell"]
	var extra := ""
	if hits.size() > 1:
		extra = " (%d/%d, Tab or wheel to switch)" % [
				posmod(_manual_choice, hits.size()) + 1, hits.size()]
	_io.set_hint("Valid: %s%s. Double-click to lock." % [spell.display_name, extra])


func _lock_selection() -> void:
	var matches := _valid_manual_matches()
	if matches.is_empty():
		_io.set_hint("No valid match in selection.")
		_refresh_board()
		return
	var chosen := _strongest_match(matches)
	_session.commit_manual_match(chosen)
	_manual_selection.clear()
	_manual_choice = 0
	_refresh_board()


func _on_cast_pressed() -> void:
	if not _flow.can_start_casting():
		return
	if not _manual_selection.is_empty():
		var matches := _valid_manual_matches()
		if not matches.is_empty():
			_session.commit_manual_match(_strongest_match(matches))
	_manual_selection.clear()
	_manual_choice = 0
	_session.start_casting()
	_selected_fragment = -1
	_selected_spell = null
	_inspect_player = false
	_flow.enter(BattleFlow.Phase.CASTING)
	_io.set_phase(BattleIO.Phase.CASTING)
	_battlefield.set_drop_enabled(true)
	_io.set_hint("Casting: drag a spell card onto a target, or select a card and double-click it. Esc deselects.")
	_refresh_all()


func _on_ultimate_pressed() -> void:
	if not _flow.can_use_ultimate() or not _session.use_ultimate():
		return
	if _check_outcome():
		return
	_refresh_all()


# ---------- casting input ----------

func _on_card_clicked(definition: SpellDefinition, is_double: bool) -> void:
	if not _flow.can_cast_spell():
		return
	if is_double or _selected_spell == definition:
		var is_self := definition.target_kind == SpellDefinition.TargetKind.SELF
		_session.state.ensure_valid_target()
		_cast(-1 if is_self else _session.state.target_index, definition)
		return
	_selected_spell = definition
	_io.spell_zone.set_selected(definition)
	_refresh_detail()


func _on_spell_dropped(target_index: int, definition: SpellDefinition) -> void:
	if _flow.can_cast_spell():
		_cast(target_index, definition)


func _cast(target_index: int, definition: SpellDefinition) -> void:
	var error := _session.cast_queued(definition, target_index)
	if not error.is_empty():
		_io.set_hint(error)
		return
	if _selected_spell == definition and _session.queued_count(definition) == 0:
		_selected_spell = null
	if _check_outcome():
		return
	_refresh_all()


func _on_end_turn_pressed() -> void:
	if not _flow.can_end_turn():
		return
	_session.cast_basic_attack()
	_battlefield.set_drop_enabled(false)
	_clear_spell_selection(false)
	var lines: Array[String] = [_session.turn_total_line()]
	_finish_player_turn(lines)


func _clear_spell_selection(redraw := true) -> void:
	_selected_spell = null
	_io.spell_zone.set_selected(null)
	if redraw:
		_refresh_detail()


func _on_enemy_clicked(index: int) -> void:
	var state := _session.state
	if not _flow.can_select_target() or index < 0 or index >= state.enemies.size() \
			or state.enemies[index].is_dead():
		return
	state.target_index = index
	if _flow.phase == BattleFlow.Phase.CHANTING:
		_session.refresh_plan()
	_inspect_player = false
	_refresh_all()


func _on_player_clicked() -> void:
	if _flow.can_cast_spell():
		_inspect_player = true
		_refresh_detail()


# ---------- deadlock ----------

func _open_deadlock() -> void:
	_flow.enter(BattleFlow.Phase.DEADLOCK)
	_io.set_hint("DEADLOCK: no fragment fits the board.")
	_session.say("system", "Deadlock! No fragment fits the board.")
	_deadlock.open(_session.board.filled_count(), _session.backlash_check())


func _on_backlash() -> void:
	if not _flow.can_resolve_deadlock() or not _session.backlash():
		return
	_deadlock.hide()
	var lines: Array[String] = ["Backlash ends your turn."]
	_finish_player_turn(lines)


func _on_fizzle() -> void:
	if not _flow.can_resolve_deadlock():
		return
	_session.fizzle()
	_deadlock.hide()
	var lines: Array[String] = ["Fizzle ends your turn."]
	_finish_player_turn(lines)


# ---------- drawing ----------

func _on_log_line(kind: String, text: String) -> void:
	_console.add_entry(kind, text if kind == "round" else "R%d %s" % [_session.state.turn, text])


func _can_use_ultimate() -> bool:
	return _flow.can_use_ultimate() and _session.can_use_ultimate()


func _refresh_all() -> void:
	var state := _session.state
	_battlefield.refresh(state, _can_use_ultimate())
	_top_panel.refresh(state)
	_refresh_board()
	_refresh_hand()
	_refresh_spells()
	_io.set_cast_enabled(_flow.can_start_casting())
	_refresh_detail()


func _refresh_board() -> void:
	var outlined: Dictionary = _session.outlined.duplicate()
	if not _manual_selection.is_empty():
		var hits: Array = _session.selection_matches(_manual_selection)
		var col := Color.WHITE if _dragging else Color(1.0, 0.35, 0.75)
		if not hits.is_empty():
			col = _element_color(_session.pick(hits, _manual_choice)["spell"])
		for p in _manual_selection:
			outlined[p] = col
	var best: Dictionary = _session.strongest_match()
	var star := Vector2i(-1, -1)
	var tip := ""
	if not best.is_empty():
		for p: Vector2i in best["cells"]:
			if star.x < 0 or p.y < star.y or (p.y == star.y and p.x < star.x):
				star = p
		var best_spell: SpellDefinition = best["spell"]
		tip = "Strongest: %s (%d dmg)" % [best_spell.display_name, _session.match_damage(best)]
	_io.board_view.outlined = outlined
	_io.board_view.ghosts = _session.ghosts
	_io.board_view.dimmed = _session.reserved_cells()
	_io.board_view.star_cell = star
	_io.board_view.star_tip = tip
	_io.board_view.refresh()


func _element_color(spell: SpellDefinition) -> Color:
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


func _refresh_hand() -> void:
	_io.hand_view.show_hand(_session.deck.hand, _selected_fragment)


func _refresh_spells() -> void:
	var mode := SpellZone.Mode.CASTING if _flow.phase == BattleFlow.Phase.CASTING \
			else SpellZone.Mode.CHANTING
	var best: Dictionary = _session.strongest_match()
	var entries: Array[Dictionary] = []
	for definition in _session.spells:
		var first := _session.first_queued(definition)
		var projected := -1
		if first != null:
			projected = _projected_damage(first)
		elif _flow.phase == BattleFlow.Phase.CHANTING:
			projected = _session.pending_projected(definition)
		entries.append({"definition": definition, "count": _session.queued_count(definition),
				"projected": projected,
				"strongest": not best.is_empty() and best["spell"] == definition})
	_io.spell_zone.show_spells(entries, mode)
	_io.spell_zone.set_selected(_selected_spell)


func _projected_damage(q: QueuedSpell) -> int:
	var one: Array[QueuedSpell] = [q]
	var preview := SpellResolver.preview(one, 0, _session.state)
	var damages: Array = preview["spell_damages"]
	return int(damages[0]) if not damages.is_empty() else 0


func _refresh_detail() -> void:
	var state := _session.state
	if _flow.phase != BattleFlow.Phase.CASTING or state.enemies.is_empty():
		return
	state.ensure_valid_target()
	var spell := _selected_spell
	var self_spell := spell != null and spell.target_kind == SpellDefinition.TargetKind.SELF
	var on_player := _inspect_player or self_spell
	var index := state.target_index
	var sim := state.duplicate_state()
	sim.target_index = index
	var subject: CombatantState = state.player if on_player else state.enemies[index]
	var data := {"role": "YOU" if on_player else "TARGET"}
	if not on_player:
		data["intent"] = _session.intent_text(index)
		var tiles := _session.board.filled_count()
		if tiles > 0:
			data["basic_tiles"] = tiles
			data["basic_info"] = DamageCalculator.explain_basic_attack(
					tiles, sim.player, sim.enemies[index], sim.terrain)
	if spell != null:
		data["spell_name"] = spell.display_name
		var fx: Array[String] = []
		for effect in spell.effects:
			fx.append(effect.describe())
		data["spell_effects"] = ", ".join(fx)
		var first := _session.first_queued(spell)
		var shown_base := SpellResolver.damage_base_of(spell)
		if first != null and shown_base > 0 and not on_player:
			var target := sim.enemies[index]
			SpellResolver.apply_special_tiles(first.special_tiles, sim.player, target, [])
			data["spell_info"] = DamageCalculator.explain_spell(
					float(shown_base), sim.player, target,
					spell.primary_element(), spell.other_multiplier, sim.terrain)
	_io.target_detail.show_data(subject, data)
