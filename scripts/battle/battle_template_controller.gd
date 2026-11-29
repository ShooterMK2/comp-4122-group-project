extends Control
# Thin coordinator for Battle_Scene_Template. Wires UI signals to systems.
# TODO: deadlock overlay scene, debug panel scene, turn-order bar scene.

const DEBUG_GRANT_KEY := KEY_F3     # TUNABLE: debug key; grants one copy of every spell
const LevelUpModalScript = preload("res://scripts/run/ui/level_up_modal.gd")

var state: BattleState
var board := CastingBoardModel.new()
var spells: Array[SpellDefinition] = []
var hand: Array[FragmentData] = []
var queue: Array[QueuedSpell] = []          # built spells waiting to be cast (shown as cards with counters)
var selected := -1                          # selected hand index, -1 = none

var _outlined: Dictionary = {}
var _ghosts: Dictionary = {}
var _placed_this_turn := 0
var _deadlock_open := false                 # true while the Backlash / Fizzle choice is on screen
var _casting := false                       # true during the Casting Period
var _selected_spell: SpellDefinition = null
var _inspect_player := false
var _awaiting_enemy := -1
var _cast_spell_total := 0
var _cast_basic_total := 0
var _deck_draw: FragmentDeckDraw
var _level_up_modal: CanvasLayer
var _won_battle := false
var _xp_granted := false

@onready var _battlefield: BattlefieldPanel = %Battlefield
@onready var _io: BattleIO = %BattleIO
@onready var _terrain_label: Label = %TerrainLabel
@onready var _round_label: Label = %RoundLabel
@onready var _order_label: Label = %OrderBar
@onready var _result: ResultOverlay = %ResultOverlay
@onready var _console: LogConsole = %LogConsole
@onready var _prompt: PanelContainer = %TargetPrompt
@onready var _deadlock: Control = %DeadlockOverlay


func _ready() -> void:
	randomize()
	if RunState.fragment_deck_count() <= 0:
		RunState.autofill_fragment_deck()
	spells = RunState.spell_deck()
	_deck_draw = RunState.create_battle_draw()
	var encounter := ZoneEncounters.build_pending_encounter()
	var terrain := TerrainSystem.compose(
			RunState.pending_primary_terrain, RunState.pending_secondary_terrain)
	state = BattleState.new(encounter, terrain)
	state.board = board
	state.encounter_tier = RunState.pending_encounter_tier
	_update_terrain_label()
	_battlefield.setup(state)
	_io.board_view.bind(board, _fragment_at)

	_deadlock.visible = false
	_level_up_modal = LevelUpModalScript.new()
	add_child(_level_up_modal)
	_level_up_modal.offer_chosen.connect(_on_level_up_offer_chosen)
	_connect_signals()
	_advance()
	ScreenTransition.fade_in()

func _connect_signals() -> void:
	_io.cast_pressed.connect(_on_cast)
	_io.end_turn_pressed.connect(_on_end_turn)
	_io.spell_zone.card_clicked.connect(_on_card_clicked)
	_io.board_view.cell_clicked.connect(_on_cell_clicked)
	_io.board_view.fragment_dropped.connect(_try_place)
	_io.hand_view.card_selected.connect(_on_card_selected)
	_io.hand_view.card_rotate.connect(_on_card_rotate)
	_io.hand_view.card_drag_started.connect(_on_card_drag_started)
	_battlefield.enemy_clicked.connect(_on_enemy_clicked)
	_battlefield.player_clicked.connect(_on_player_clicked)
	_battlefield.ultimate_pressed.connect(_on_ultimate_pressed)
	_battlefield.spell_dropped_on.connect(_on_spell_dropped)
	_result.restart_pressed.connect(_on_return_to_map)
	%PromptConfirm.pressed.connect(_on_prompt_confirmed)
	%BacklashButton.pressed.connect(_on_backlash)
	%FizzleButton.pressed.connect(_on_fizzle)

func _on_return_to_map() -> void:
	_sync_run_after_battle()
	if _won_battle and RunState.has_pending_level_ups():
		_present_next_level_up()
		return
	await ScreenTransition.fade_out() 
	get_tree().change_scene_to_file("res://scenes/exploration/exploration_scene.tscn")

func _present_next_level_up() -> void:
	if not RunState.has_pending_level_ups():
		await ScreenTransition.fade_out()
		get_tree().change_scene_to_file("res://scenes/exploration/exploration_scene.tscn")
		return
	if _result != null:
		_result.visible = false
	_level_up_modal.present(RunState.peek_pending_level_up())

func _on_level_up_offer_chosen(index: int) -> void:
	var err := RunState.choose_level_up_offer(index)
	if err != "":
		_log_line("system", err)
		return
	_level_up_modal.dismiss()
	if RunState.has_pending_level_ups():
		_present_next_level_up()
	else:
		await ScreenTransition.fade_out()
		get_tree().change_scene_to_file("res://scenes/exploration/exploration_scene.tscn")

func _sync_run_after_battle() -> void:
	if state != null and state.player != null:
		RunState.set_run_hp(state.player.hp)
	RunState.clear_pending_after_battle()
	
func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if _awaiting_enemy >= 0 and event.is_action_pressed("ui_accept"):
		_on_prompt_confirmed()
		return
	if _casting:
		if event.is_action_pressed("ui_cancel"):
			_clear_selection()
		return
	if event.keycode == KEY_R:
		_rotate(selected)
		return
	if event.keycode == DEBUG_GRANT_KEY:
		_debug_grant_spells()
	if event.keycode == KEY_K:
		_debug_kill_all_enemies()
		return

# ---------- round flow ----------
func _advance() -> void:
	while not state.over:
		var round_lines: Array[String] = []
		var actor := TurnOrderSystem.next_actor(state, round_lines)
		_log_lines(round_lines)
		if actor < 0:
			return
		if actor == TurnOrderSystem.PLAYER:
			_start_turn()
			return
		if BattleConfig.CONFIRM_ENEMY_ACTIONS and _enemy_will_cast(actor - 1):
			_awaiting_enemy = actor
			_show_enemy_prompt(actor - 1)
			return
		if not _run_enemy_actor(actor):
			return

func _run_enemy_actor(actor: int) -> bool:        # returns false if the battle ended
	var lines: Array[String] = []
	TurnResolver.run_enemy_action(state, actor - 1, lines)
	_log_lines(lines)
	TurnOrderSystem.finish_action(state, actor)
	var outcome := _outcome()
	if outcome != 0:
		_finish(outcome > 0)
		return false
	_refresh_all()
	return true

func _enemy_will_cast(i: int) -> bool:
	if state.enemies[i].is_broken() \
			or state.enemies[i].get_status(StatusTypes.Status.FREEZE) > 0:
		return false
	var intent := EnemyScriptedAi.get_intent(state, i)
	return str(intent.get("name", "")) != "Stands still"

func _show_enemy_prompt(i: int) -> void:
	var intent := EnemyScriptedAi.get_intent(state, i)
	var caster := state.enemies[i]
	var skill: SkillDefinition = intent.get("skill", null)
	var hit := state.player
	if skill != null and skill.target_kind != SkillDefinition.TargetKind.HOSTILE:
		hit = SkillResolver.resolve_target(skill, caster, state.player, state)
	%PromptTitle.text = "%s uses %s" % [caster.display_name, str(intent.get("name", "?"))]
	%PromptTarget.text = "Hits: %s" % hit.display_name
	%PromptHint.text = str(intent.get("kind", ""))
	%PromptCancel.visible = false
	_prompt.visible = true
	%PromptConfirm.grab_focus()

func _on_prompt_confirmed() -> void:
	if _awaiting_enemy < 0:
		return
	var actor := _awaiting_enemy
	_awaiting_enemy = -1
	_prompt.visible = false
	if _run_enemy_actor(actor):
		_advance()

func _start_turn() -> void:
	state.ultimate_active = false
	state.player.set_damage_output_multiplier(state.player.base_damage_output_multiplier)
	board.advance_special_tiles()
	state.player.advance_stat_tile_turn()
	for enemy in state.enemies:
		enemy.advance_stat_tile_turn()
	state.ensure_valid_target()
	_casting = false
	_selected_spell = null
	_inspect_player = false
	_log_line("round", "--- Your turn (round %d) ---" % state.turn)
	if SkillResolver.should_shock_skip(state.player):
		_log_line("system", "You are Shocked and fail to act.")
		var shock_lines: Array[String] = []
		_finish_turn(shock_lines)
		return
	var special_tiles := board.spawn_special_tiles()
	if not special_tiles.is_empty():
		var labels: Array[String] = []
		for tile in special_tiles:
			labels.append(_special_tile_name(tile))
		_log_line("system", "Special tiles appeared: %s." % ", ".join(labels))
	var n := maxi(1, BattleConfig.HAND_SIZE - state.overload_debt)
	if state.overload_debt > 0:
		_log_line("system", "Overload: you draw %d fewer fragment(s) this turn." % state.overload_debt)
	state.overload_debt = 0
	_discard_hand()
	hand = _deck_draw.draw(n)
	_placed_this_turn = 0
	selected = -1
	_outlined.clear()
	_ghosts.clear()
	_battlefield.set_drop_enabled(false)
	_io.set_phase(BattleIO.Phase.CHANTING)
	_io.set_hint("Chanting: drag a fragment onto the board (or click it, then a cell). R or right-click rotates. Then press CAST.")
	_refresh_all()
	_update_deadlock()

func _finish_turn(lines: Array[String]) -> void:
	TurnResolver.end_turn_effects(state.player, lines)
	_log_lines(lines)
	TurnOrderSystem.finish_action(state, TurnOrderSystem.PLAYER)
	var outcome := _outcome()
	if outcome != 0:
		_finish(outcome > 0)
		return
	queue.clear()
	_outlined.clear()
	_ghosts.clear()
	_casting = false
	_selected_spell = null
	_advance()

func _outcome() -> int:
	if state.player.is_dead():
		return -1
	if state.all_enemies_dead():
		return 1
	return 0

func _finish(won: bool) -> void:
	state.over = true
	_casting = false
	_awaiting_enemy = -1
	_won_battle = won
	_prompt.visible = false
	_battlefield.set_drop_enabled(false)
	var was_finale := RunState.pending_is_zone_finale
	var xp_line := ""
	var stats := "Rounds: %d" % state.turn
	if won and not _xp_granted:
		_xp_granted = true
		RunState.grant_battle_xp(state.enemy_defs)
		var battle_xp := RunState.last_battle_xp
		var zone_xp := 0
		var gold_bonus := 0
		if state.encounter_tier == &"elite":
			gold_bonus = RunConfig.ELITE_VICTORY_GOLD
		elif state.encounter_tier == &"boss":
			gold_bonus = RunConfig.BOSS_VICTORY_GOLD
		if gold_bonus > 0:
			RunState.add_gold(gold_bonus)
		if was_finale:
			RunState.claim_zone_exit_xp()
			zone_xp = RunState.last_zone_bonus_xp
		xp_line = "  |  +%d XP (Lv %d)" % [battle_xp + zone_xp, RunState.player_level]
		if gold_bonus > 0:
			xp_line += "  |  +%d gold" % gold_bonus
		if RunState.has_pending_level_ups():
			xp_line += "  |  level-up(s) pending"
		if was_finale:
			stats = "ZONE CLEARED\nBattle XP: +%d\nZone clear bonus: +%d\nGold: +%d\nTotal XP: +%d\nRounds: %d" % [
				battle_xp, zone_xp, gold_bonus, battle_xp + zone_xp, state.turn]
		else:
			stats = "Rounds: %d%s" % [state.turn, xp_line]
	_sync_run_after_battle()
	var title_sub := "All enemies are down." if won else "You ran out of HP."
	if won and was_finale:
		title_sub = "Zone Cleared! All enemies are down."
	_log_line("system", ("VICTORY! All enemies are down." if won else "DEFEAT... you ran out of HP.") + xp_line)
	_result.show_result(won, title_sub, stats, won and was_finale)
	_refresh_all()

# ---------- chanting period: hand and board ----------
func _fragment_at(i: int) -> FragmentData:
	if i < 0 or i >= hand.size():
		return null
	return hand[i]

func _copy_hand(src: Array[FragmentData]) -> Array[FragmentData]:
	var out: Array[FragmentData] = []
	for f in src:
		out.append(f)
	return out

func _on_card_selected(i: int) -> void:
	if _casting:
		return
	selected = -1 if selected == i else i
	_refresh_hand.call_deferred()

func _on_card_drag_started(i: int) -> void:
	selected = i

func _on_card_rotate(i: int) -> void:
	if _casting:
		return
	selected = i
	_rotate(i)

func _rotate(i: int) -> void:
	if i < 0 or i >= hand.size():
		return
	hand[i] = hand[i].rotated_cw()
	_refresh_hand.call_deferred()

func _on_cell_clicked(anchor: Vector2i) -> void:
	if selected < 0:
		_io.set_hint("Select a fragment first.")
		return
	_try_place(selected, anchor)

func _try_place(index: int, anchor: Vector2i) -> void:
	if state.over or _casting or _deadlock_open or _awaiting_enemy >= 0 or index < 0 or index >= hand.size():
		return
	var frag := hand[index]
	if not board.place(frag, anchor):
		_io.set_hint("Can't place there.")
		return
	hand.remove_at(index)
	_deck_draw.discard(frag)
	selected = -1
	_placed_this_turn += frag.cells.size()
	_outlined.clear()
	_ghosts.clear()
	_io.set_hint("Placed %d tiles." % frag.cells.size())
	_resolve_matches()
	_refresh_hand.call_deferred()

func _resolve_matches() -> void:
	var match_index := 0
	while true:
		var choices: Array = SpellMatcher.find_matches(board, spells)
		if choices.is_empty():
			break
		_commit_match(_best_match(choices), match_index)
		match_index += 1
	_refresh_board()
	_refresh_spells()
	_update_deadlock()

# Best = highest base damage, then most tiles, then earlier in the library.
func _best_match(choices: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_key: Array = []
	for hit: Dictionary in choices:
		var spell: SpellDefinition = hit["spell"]
		var key: Array = [spell.base_damage, (hit["cells"] as Array).size(), -spells.find(spell)]
		if best.is_empty() or key > best_key:
			best = hit
			best_key = key
	return best

func _commit_match(hit: Dictionary, match_index: int) -> void:
	var color := Color.from_hsv(float(match_index % 12) / 12.0, 0.8, 1.0)
	var hit_cells: Array = hit["cells"]
	var hit_elems: Array = hit["elements"]
	var hit_special_tiles: Array = hit["special_tiles"]
	for i in hit_cells.size():
		var cell: Vector2i = hit_cells[i]
		_outlined[cell] = color
		_ghosts[cell] = hit_elems[i]
	board.clear_cells(hit_cells)
	var elems: Array[int] = []
	for e in hit_elems:
		elems.append(e)
	var spell: SpellDefinition = hit["spell"]
	queue.append(QueuedSpell.new(spell, elems, hit_special_tiles))
	_apply_on_queue_effects(spell)
	_io.set_hint("Matched: %s" % spell.display_name)
	_log_line("player", "Formed %s." % spell.display_name)

func _apply_on_queue_effects(spell: SpellDefinition) -> void:
	for fx in spell.effects:
		if fx.kind == SpellEffect.Kind.OVERLOAD:
			var drawn := _deck_draw.draw(fx.amount)
			for f in drawn:
				hand.append(f)
			state.overload_debt += fx.amount2
			_log_line("system", "Overload! Drew %d extra fragment(s); next turn -%d." % [
				drawn.size(), fx.amount2])

func _discard_hand() -> void:
	_deck_draw.discard_many(hand)
	hand.clear()
	selected = -1

func _update_deadlock() -> void:
	var stuck := not state.over and not _casting and _placed_this_turn == 0 \
			and queue.is_empty() and DeadlockDetector.is_deadlocked(board, hand)
	if not stuck:
		_close_deadlock()
		return
	var tiles := board.filled_count()
	var check := DeadlockResolver.check_backlash(state)
	if not _deadlock_open:
		_io.set_hint("DEADLOCK: no fragment fits the board.")
		_log_line("system", "Deadlock! No fragment fits the board.")
	_deadlock_open = true
	var desc: Label = %DeadlockDescription
	desc.text = "No fragment in your hand fits the board (%d tile(s) in the way).\nChoose how to clear it. Either choice ends your turn." % tiles
	var back_btn = %BacklashButton
	state.ensure_valid_target()
	var backlash_target: CombatantState = null
	if not state.enemies.is_empty():
		backlash_target = state.enemies[state.target_index]
	back_btn.text = "Backlash (-%d HP, deal %d dmg)" % [
		check["cost"],
		DamageCalculator.basic_attack(tiles, state.player, backlash_target, state.terrain)]
	back_btn.disabled = not check["ok"]
	var fizzle_btn: Button = %FizzleButton
	fizzle_btn.text = "Fizzle (free)"
	_deadlock.visible = true
	_deadlock_open = true

func _on_backlash() -> void:
	var lines: Array[String] = []
	if not DeadlockResolver.backlash(state, board, lines):
		_log_lines(lines)
		return
	_close_deadlock()
	lines.append("Backlash ends your turn.")
	_finish_turn(lines)

func _on_fizzle() -> void:
	var lines: Array[String] = []
	DeadlockResolver.fizzle(board, lines)
	_close_deadlock()
	lines.append("Fizzle ends your turn.")
	_finish_turn(lines)

func _close_deadlock() -> void:
	_deadlock.visible = false
	_deadlock_open = false
	_outlined.clear()
	_ghosts.clear()

func _debug_grant_spells() -> void:
	if _casting or state.over:
		return
	for d in spells:
		queue.append(QueuedSpell.new(d, [], []))
	_log_line("system", "DEBUG: granted one copy of every spell.")
	_refresh_all()
	
func _debug_kill_all_enemies() -> void:
	if state == null or state.over:
		return
	for enemy in state.enemies:
		enemy.hp = 0
	_refresh_all()
	if state.all_enemies_dead():
		_finish(true)

# ---------- casting period ----------
func _on_cast() -> void:                    # one-way: no way back to chanting this turn
	if state.over or _casting or _deadlock_open or _awaiting_enemy >= 0:
		return
	_cast_spell_total = 0
	_cast_basic_total = 0
	_casting = true
	selected = -1
	_selected_spell = null
	_inspect_player = false
	_io.set_phase(BattleIO.Phase.CASTING)
	_battlefield.set_drop_enabled(true)
	_io.set_hint("Casting: click a target, click a card, click it again (or double-click). Esc deselects.")
	_log_line("system", "Casting begins: %d spell(s) built, %d tile(s) on the board." % [
		queue.size(), board.filled_count()])
	_refresh_all()

func _on_card_clicked(definition: SpellDefinition, is_double: bool) -> void:
	if not _casting or state.over:
		return
	if is_double or _selected_spell == definition:        # second click or double-click = cast
		var is_self := definition.target_kind == SpellDefinition.TargetKind.SELF
		state.ensure_valid_target()
		_on_spell_dropped(-1 if is_self else state.target_index, definition)
		_clear_selection()
	else:
		_selected_spell = definition
		_io.spell_zone.set_selected(definition)
		_refresh_detail()

func _clear_selection() -> void:
	_selected_spell = null
	_io.spell_zone.set_selected(null)
	_refresh_detail()

# target_index: enemy slot, or -1 for the player (self-target spells)
func _on_spell_dropped(target_index: int, definition: SpellDefinition) -> void:
	if not _casting or state.over:
		return
	var idx := -1
	for i in queue.size():
		if queue[i].definition == definition:
			idx = i
			break
	if idx < 0:
		return
	var is_self := definition.target_kind == SpellDefinition.TargetKind.SELF
	if is_self != (target_index < 0):
		_io.set_hint("Drop this spell on %s." % ("yourself" if is_self else "an enemy"))
		return
	if target_index >= 0:
		if state.enemies[target_index].is_dead():
			return
		state.target_index = target_index
	var q: QueuedSpell = queue.pop_at(idx)
	var lines: Array[String] = []
	_cast_spell_total += SpellResolver.resolve_spell(q, state, lines)
	_add_charge(_charge_for_spell(q), lines)
	_log_lines(lines)
	var hit: CombatantState = state.player if is_self else state.enemies[target_index]
	_log_line("system", "   -> %s now at HP %d/%d" % [hit.display_name, hit.hp, hit.max_hp])
	TurnOrderSystem.refresh(state)
	_refresh_all()
	if state.all_enemies_dead():
		_end_casting()

func _on_end_turn() -> void:               # basic attack on the remembered target
	if not _casting or state.over:
		return
	if board.filled_count() > 0:
		state.ensure_valid_target()
		var lines: Array[String] = []
		_cast_basic_total += SpellResolver.resolve_basic_attack(board.filled_count(), state, lines)
		_add_charge(BattleConfig.CHARGE_BASIC_ATTACK, lines)
		_log_lines(lines)
	_end_casting()

func _end_casting() -> void:
	_casting = false
	_battlefield.set_drop_enabled(false)
	var lines: Array[String] = []
	lines.append("Turn total: spells %d + tiles %d = %d" % [
		_cast_spell_total, _cast_basic_total, _cast_spell_total + _cast_basic_total])
	_finish_turn(lines)

func _on_enemy_clicked(i: int) -> void:
	if state.over or i < 0 or i >= state.enemies.size() or state.enemies[i].is_dead():
		return
	state.target_index = i
	_inspect_player = false
	_refresh_all()

func _on_player_clicked() -> void:
	if _casting:
		_inspect_player = true
		_refresh_detail()

func _on_ultimate_pressed() -> void:
	if state.over or _casting or _awaiting_enemy >= 0 or state.charge_gauge < 100.0:
		return
	var ult: UltimateDefinition = RunState.equipped_ultimate()
	if ult == null:
		_log_line("system", "No ultimate equipped.")
		return
	var spent: float = state.charge_gauge
	state.charge_gauge = 0.0
	var lines: Array[String] = []
	UltimateResolver.activate(state, ult, spent, lines)
	for line in lines:
		_log_line("player", line)
	if state.all_enemies_dead():
		_finish(true)
		return
	_refresh_all()

func _add_charge(amount: float, _lines: Array[String]) -> void:
	if state.ultimate_active:
		return
	state.charge_gauge = minf(BattleConfig.CHARGE_GAUGE_MAX, state.charge_gauge + amount)

func _charge_for_spell(q: QueuedSpell) -> float:
	var cell_count: int = q.definition.pattern.cells.size()
	var charge: float = BattleConfig.CHARGE_LEVEL_1
	if cell_count >= 8:
		charge = BattleConfig.CHARGE_LEVEL_3
	elif cell_count >= 5:
		charge = BattleConfig.CHARGE_LEVEL_2
	charge += q.special_tiles.size() * BattleConfig.CHARGE_SPECIAL_TILE
	return charge

# ---------- refresh ----------
func _refresh_all() -> void:
	var can_ultimate := (not state.over and not _casting and _awaiting_enemy < 0
			and state.charge_gauge >= 100.0 and RunState.equipped_ultimate() != null)
	_battlefield.refresh(state, can_ultimate)
	_round_label.text = "Round %d" % state.turn
	_order_label.text = _order_text()
	_update_terrain_label()
	_refresh_board()
	_refresh_hand()
	_refresh_spells()
	_io.set_cast_enabled(not state.over and not _casting and _awaiting_enemy < 0)
	_refresh_detail()

func _update_terrain_label() -> void:
	if _terrain_label == null or state == null or state.terrain == null:
		return
	_terrain_label.text = "TERRAIN: %s  |  %s" % [
		state.terrain.display_name, state.terrain.description().replace("\n", "  ")]

func _refresh_board() -> void:
	_io.board_view.outlined = _outlined
	_io.board_view.ghosts = _ghosts
	_io.board_view.refresh()

func _refresh_hand() -> void:
	_io.hand_view.show_hand(hand, selected)

func _order_text() -> String:
	var parts: Array[String] = []
	for e in TurnOrderSystem.summary(state):
		var s := "%s (%.1f)" % [e["name"], e["speed"]]
		if e["state"] == "now":
			s = "[" + s + "]"
		elif e["state"] == "done":
			s = "(" + s + ")"
		parts.append(s)
	return "Turn order: " + " > ".join(parts)

func _refresh_spells() -> void:
	var mode := SpellZone.Mode.CASTING if _casting else SpellZone.Mode.CHANTING
	var entries: Array[Dictionary] = []
	for d in spells:
		var n := 0
		var first: QueuedSpell = null
		for q in queue:
			if q.definition == d:
				n += 1
				if first == null:
					first = q
		var projected := -1
		if first != null:                    # projected damage versus the remembered target
			var p := SpellResolver.preview([first] as Array[QueuedSpell], 0, state)
			var dmg: Array = p["spell_damages"]
			projected = int(dmg[0]) if not dmg.is_empty() else 0
		entries.append({"definition": d, "count": n, "projected": projected})
	_io.spell_zone.show_spells(entries, mode)
	_io.spell_zone.set_selected(_selected_spell)

func _first_queued(d: SpellDefinition) -> QueuedSpell:
	for q in queue:
		if q.definition == d:
			return q
	return null

func _refresh_detail() -> void:
	if not _casting or state.enemies.is_empty():
		return
	state.ensure_valid_target()
	var d := _selected_spell
	var self_spell := d != null and d.target_kind == SpellDefinition.TargetKind.SELF
	var on_player := _inspect_player or self_spell
	var idx := state.target_index
	var sim := state.duplicate_state()
	sim.target_index = idx
	var subject: CombatantState = state.player if on_player else state.enemies[idx]
	var data := {"role": "YOU" if on_player else "TARGET"}
	if not on_player:
		var intent := EnemyScriptedAi.get_intent(state, idx)
		data["intent"] = str(intent["name"])
		if board.filled_count() > 0:
			data["basic_tiles"] = board.filled_count()
			data["basic_info"] = DamageCalculator.explain_basic_attack(
				board.filled_count(), sim.player, sim.enemies[idx], sim.terrain)
	if d != null:
		data["spell_name"] = d.display_name
		var fx: Array[String] = []
		for e in d.effects:
			fx.append(e.describe())
		data["spell_effects"] = ", ".join(fx)
		var q := _first_queued(d)
		if q != null and d.base_damage > 0 and not on_player:
			var target := sim.enemies[idx]
			SpellResolver.apply_special_tiles(q.special_tiles, sim.player, target, [])
			data["spell_info"] = DamageCalculator.explain_spell(d.base_damage, sim.player, target,
				d.primary_element(), d.other_multiplier, sim.terrain)
	_io.target_detail.show_data(subject, data)

# ---------- log ----------
func _log_line(kind: String, text: String) -> void:
	if kind == "round":
		_console.add_entry(kind, text)
	else:
		_console.add_entry(kind, "[R%d] %s" % [state.turn, text])

func _log_lines(lines: Array) -> void:
	for l in lines:
		_log_line(_classify(str(l)), str(l))

func _classify(line: String) -> String:
	if line.begins_with("===") or line.begins_with("---"):
		return "round"
	if "Shield Break" in line or "SHATTER" in line:
		return "weak"
	if line.begins_with(state.player.display_name):
		return "player"
	for e in state.enemies:
		if line.begins_with(e.display_name):
			return "enemy"
	return "system"

# ---------- helpers ----------
func _stat_name(stat: int) -> String:
	return ["ATK", "DEF", "SPD"][stat]

func _special_tile_name(tile: int) -> String:
	if CastingBoardModel.is_heal(tile):
		return "Heal"
	var prefix: String = "Buff" if CastingBoardModel.is_buff(tile) else "Debuff"
	return "%s %s" % [prefix, _stat_name(CastingBoardModel.special_stat(tile))]
