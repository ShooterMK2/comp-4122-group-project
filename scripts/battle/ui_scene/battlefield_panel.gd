class_name BattlefieldPanel
extends Control
# Glue between the battle controller and the stage (current Control-based layout).
# It never changes game state; the battle controller owns that.

signal enemy_clicked(index: int)
signal player_clicked
signal ultimate_pressed
signal spell_dropped_on(target_index: int, definition: SpellDefinition)

const ENEMY_SCENE := preload("res://scenes/battle/ui/enemy_actor.tscn")
const PLAYER_ACTOR_PATH := "res://scenes/battle/ui/player_actor.tscn"
const ENEMY_HEIGHT := 128.0       # TUNABLE: on-screen enemy sprite height in pixels
const POPUP_RISE := 36.0          # TUNABLE: pixels the popup floats upward
const POPUP_TIME := 1.1           # TUNABLE: seconds before the popup has faded out
const POPUP_FONT_SIZE := 16
const POPUP_COLOR := Color(1.0, 0.45, 0.4)
# Skill name plaque under the info bar. On screen for this long, then a short gap before the next skill.
const SKILL_BANNER_DURATION := 2.8
const SKILL_BANNER_GAP := 0.2
const SKILL_BANNER_TOP := 58.0
const SKILL_BANNER_FONT := 18
const SKILL_BANNER_PAD_X := 14
const SKILL_BANNER_PAD_Y := 6
const SKILL_BANNER_MIN_W := 140.0

@onready var _player_panel: PlayerPanel = %PlayerPanel
@onready var _enemy_slots: HBoxContainer = %EnemySlots
@onready var _player_slots: HBoxContainer = get_node_or_null("%PlayerSlots") as HBoxContainer

var player_actor: PlayerActor
var _drop_enabled := false
var _popup: Label
var _skill_banner: Control
var _skill_banner_tween: Tween


func _ready() -> void:
	_player_panel.ultimate_pressed.connect(func(): ultimate_pressed.emit())
	_player_panel.clicked.connect(func(): player_clicked.emit())


# ---------- spawning ----------

func setup(state: BattleState) -> void:
	var pd := PlayerDefinition.default_player()
	_player_panel.setup(pd.art_name, pd.placeholder_color)
	_spawn_player(pd)
	_spawn_enemies(state.enemy_defs)
	refresh(state, false)


# One actor per definition, in slot order: slot i must match state.enemies[i].
func _spawn_enemies(defs: Array[EnemyDefinition]) -> void:
	_clear(_enemy_slots)
	var count := mini(defs.size(), EncounterDefinition.MAX_ENEMIES)
	if defs.size() > count:
		push_warning("Encounter has %d enemies; only %d are shown." % [defs.size(), count])
	for i in count:
		var actor := ENEMY_SCENE.instantiate() as EnemyActor
		if actor == null:
			push_error("enemy_actor.tscn root is not an EnemyActor (script missing or failed to compile).")
			return
		actor.name = "Enemy%d" % (i + 1)
		actor.size_flags_vertical = Control.SIZE_SHRINK_END
		_enemy_slots.add_child(actor)
		# setup_enemy may await ready before applying art from ZoneEncounters defs.
		actor.setup_enemy(defs[i], ENEMY_HEIGHT)
		actor.connect("clicked", func(): enemy_clicked.emit(i))
		actor.connect("spell_dropped", func(d: SpellDefinition): spell_dropped_on.emit(i, d))
		if actor.has_method("set_drop_enabled"):
			actor.call("set_drop_enabled", _drop_enabled)


func _spawn_player(def: PlayerDefinition) -> void:
	if _player_slots == null or not ResourceLoader.exists(PLAYER_ACTOR_PATH):
		return
	_clear(_player_slots)
	var scene := load(PLAYER_ACTOR_PATH) as PackedScene
	player_actor = scene.instantiate() as PlayerActor
	if player_actor == null:
		push_error("player_actor.tscn root is not a PlayerActor.")
		return
	player_actor.size_flags_vertical = Control.SIZE_SHRINK_END
	_player_slots.add_child(player_actor)
	player_actor.setup(def)


func _clear(slots: Container) -> void:
	for c in slots.get_children():
		slots.remove_child(c)
		c.queue_free()


# ---------- API used by the battle controller ----------

func set_drop_enabled(on: bool) -> void:
	_drop_enabled = on
	for a in _enemy_slots.get_children():
		if a.has_method("set_drop_enabled"):
			a.call("set_drop_enabled", on)


# can_ultimate is decided by the controller (phase + charge), so the panel never
# duplicates the charge threshold.
func refresh(state: BattleState, can_ultimate: bool) -> void:
	var ult_name := "NONE"
	var ult: UltimateDefinition = RunState.equipped_ultimate()
	if ult != null:
		ult_name = ult.display_name.to_upper()
	_player_panel.refresh(state.player, state.charge_gauge, can_ultimate, ult_name)
	if player_actor != null:
		player_actor.set_dead(state.player.is_dead())
	for i in mini(_enemy_slots.get_child_count(), state.enemies.size()):
		var actor := _enemy_slots.get_child(i) as EnemyActor
		var enemy := state.enemies[i]
		actor.refresh(enemy)
		if actor.has_method("set_alive"):
			actor.call("set_alive", not enemy.is_dead())
		if actor.has_method("set_selected"):
			actor.call("set_selected", not enemy.is_dead() and i == state.target_index)


# Floating message beside the player panel. One at a time; a new call replaces the old one.
func show_popup_at_player(text: String) -> void:
	if _popup != null and is_instance_valid(_popup):
		_popup.queue_free()
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 50
	label.add_theme_font_size_override("font_size", POPUP_FONT_SIZE)
	label.add_theme_color_override("font_color", POPUP_COLOR)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	add_child(label)
	var origin := _player_panel.global_position - global_position
	label.position = origin + Vector2(_player_panel.size.x + 8.0, 4.0)
	_popup = label
	var tween := create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - POPUP_RISE, POPUP_TIME)
	tween.tween_property(label, "modulate:a", 0.0, POPUP_TIME).set_delay(POPUP_TIME * 0.4)
	tween.chain().tween_callback(label.queue_free)


## Shows the skill name immediately. finish_enemy_skill_banner() clears it after 2.8 seconds.
func begin_enemy_skill_banner(_enemy_index: int, skill_name: String) -> void:
	_clear_skill_banner()
	var name_text := skill_name.strip_edges()
	if name_text.is_empty():
		name_text = "Attack"
	var banner := _make_skill_banner(name_text)
	add_child(banner)
	_skill_banner = banner
	banner.position = _banner_rest_position(banner)
	banner.modulate.a = 1.0
	banner.scale = Vector2.ONE
	_skill_banner_tween = create_tween()
	_skill_banner_tween.tween_interval(SKILL_BANNER_DURATION)


## Drops the skill plaque immediately. Used when the battle ends before the wait finishes.
func cancel_enemy_skill_banner() -> void:
	_clear_skill_banner()


## Waits out the 2.8 seconds, removes the banner, then leaves a short gap before the next skill.
func finish_enemy_skill_banner() -> void:
	var tween := _skill_banner_tween
	if tween != null and tween.is_valid():
		await tween.finished
	_clear_skill_banner()
	await get_tree().create_timer(SKILL_BANNER_GAP).timeout


func _make_skill_banner(skill_name: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = 60
	panel.pivot_offset = Vector2(SKILL_BANNER_MIN_W * 0.5, 16.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.1, 0.92)
	style.border_color = Color(0.92, 0.84, 0.55, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(2)
	style.content_margin_left = SKILL_BANNER_PAD_X
	style.content_margin_right = SKILL_BANNER_PAD_X
	style.content_margin_top = SKILL_BANNER_PAD_Y
	style.content_margin_bottom = SKILL_BANNER_PAD_Y
	panel.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = skill_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", SKILL_BANNER_FONT)
	label.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.06, 1.0))
	label.add_theme_constant_override("outline_size", 3)
	panel.add_child(label)
	panel.custom_minimum_size = Vector2(SKILL_BANNER_MIN_W, 0.0)
	return panel


func _banner_rest_position(banner: Control) -> Vector2:
	banner.reset_size()
	var banner_size := banner.get_combined_minimum_size()
	if banner_size.x < SKILL_BANNER_MIN_W:
		banner_size.x = SKILL_BANNER_MIN_W
	banner.pivot_offset = banner_size * 0.5
	# Fixed under the top info bar, centered. Does not follow which enemy is acting.
	return Vector2((size.x - banner_size.x) * 0.5, SKILL_BANNER_TOP)


func _clear_skill_banner() -> void:
	if _skill_banner_tween != null and _skill_banner_tween.is_valid():
		_skill_banner_tween.kill()
	_skill_banner_tween = null
	if _skill_banner != null and is_instance_valid(_skill_banner):
		_skill_banner.queue_free()
	_skill_banner = null
