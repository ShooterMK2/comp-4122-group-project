extends Control

const MAP_NODE_SCENE = preload("res://scenes/exploration/map_node.tscn")
const LevelUpModalScript = preload("res://scripts/run/ui/level_up_modal.gd")
const PlayerCardOverlayScene = preload("res://scenes/run/player_card_overlay.tscn")
const InventoryScreenScene = preload("res://scenes/run/inventory_screen.tscn")
const EventModalScript = preload("res://scenes/exploration/event_scene.tscn")
const TREASURE_SCENE = preload("res://scenes/exploration/treasure_scene.tscn")
const TRADE_SCENE = preload("res://scenes/exploration/trade_scene.tscn")
const ARTIFACT_SCENE = preload("res://scenes/exploration/artifact_scene.tscn")
const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"

@onready var camera = $Camera2D
@onready var notif_container = %NotificationContainer

const NODE_TYPES = {
	"BATTLE": { "name": "Battle", "icon": "res://assets/exploration/battle.png" },
	"EVENT": { "name": "Event", "icon": "res://assets/exploration/event.png" },
	"TREASURE": { "name": "Treasure", "icon": "res://assets/exploration/treasure.png" },
	"TRADE": { "name": "Trade", "icon": "res://assets/exploration/trade.png" }
}

const MAP_LAYOUT = [1, 2, 3, 2, 3, 2, 3, 2, 1, 2, 3, 2, 1]

const LAYER_Y_POSITIONS = [
	2100, 1900,			# Layer 0 - 1: Woods
	1750, 1600, 1450,	# Layer 2 - 4: Snow
	1300, 1150, 1000,	# Layer 5 - 7: Forest
	850, 700, 550,		# Layer 8 - 10: Desert
	400, 250			# Layer 11 - 12: Volcano
]

const FIXED_TYPES = {
	"0_0": "BATTLE",	# Tutorial Level
	"8_0": "BATTLE",	# Mini Boss
	"12_0": "BATTLE",	# Final Boss
}

## Map encounter tiers (minors use terrain pools; elite/boss use dummy placeholders).
const FIXED_TIERS = {
	"8_0": &"elite",
	"12_0": &"boss",
}

# Determines the terrain
func get_terrain(layer_idx: int) -> String:
	if layer_idx <= 1: return "None"
	elif layer_idx <= 4: return "Snow"
	elif layer_idx <= 7: return "Forest"
	elif layer_idx <= 10: return "Desert"
	else: return "Volcano"


var map_nodes: Array = []
var connections: Dictionary = {}			# Format: { "Next_Node": ["Last_Node_1", "Last_Node_2"] }
var _level_up_modal: CanvasLayer
var _player_card: CanvasLayer
var _inventory: CanvasLayer
var _event_scene: CanvasLayer
var _treasure_scene: CanvasLayer
var _trade_scene: CanvasLayer
var _artifact_scene: CanvasLayer
var start_layer = 0
var _pending_node_after_karma: Control = null
var _overlay_busy := false
var _returning_to_menu := false

func _ready() -> void:
	AudioManager.play_exploration()
	if RunState.pending_node_to_clear != "":
		if RunState.pending_node_to_clear not in RunState.cleared_nodes:
			RunState.cleared_nodes.append(RunState.pending_node_to_clear)
		RunState.pending_node_to_clear = ""
	generate_map_graph()
	_ensure_hud()
	_player_card = PlayerCardOverlayScene.instantiate()
	add_child(_player_card)
	_inventory = InventoryScreenScene.instantiate()
	add_child(_inventory)
	_level_up_modal = LevelUpModalScript.new()
	add_child(_level_up_modal)
	_level_up_modal.offer_chosen.connect(_on_level_up_offer_chosen)
	if RunState.has_pending_level_ups():
		_present_next_level_up()
	if "current_layer" in RunState:
		start_layer = RunState.current_layer
	start_layer = maxi(0, start_layer)
	_move_camera(start_layer)
	_event_scene = EventModalScript.instantiate()
	_event_scene.visible = false
	add_child(_event_scene)
	_event_scene.choice_made.connect(_on_event_choice_made)
	_treasure_scene = TREASURE_SCENE.instantiate()
	_treasure_scene.visible = false
	add_child(_treasure_scene)
	_treasure_scene.notify_player.connect(_show_notification)
	_trade_scene = TRADE_SCENE.instantiate()
	_trade_scene.visible = false
	add_child(_trade_scene)
	_trade_scene.notify_player.connect(_show_notification)
	_update_valid_node()
	_artifact_scene = ARTIFACT_SCENE.instantiate()
	_artifact_scene.visible = false
	add_child(_artifact_scene)
	ScreenTransition.fade_in()
	if not RunState.pending_reward_notifications.is_empty():
		call_deferred("_show_pending_notifications")
	if RunState.current_layer == -1 and RunState.seen_events.is_empty():
		call_deferred("_handle_intro_sequence")
	if RunState.current_layer == 8:
		if "8_0" in RunState.cleared_nodes:
			call_deferred("_handle_mini_boss_sequence")
	if RunState.current_layer == 12:
		if "12_0" in RunState.cleared_nodes:
			call_deferred("_show_ending_story")
	
	
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _menu_return_blocked():
		_return_to_main_menu()
		get_viewport().set_input_as_handled()
		return
	if _overlay_busy \
			or (_inventory != null and _inventory.visible) \
			or (_player_card != null and _player_card.visible):
		return
	# Mouse wheel events: scroll the camera
	if event is InputEventMouseButton and event.pressed:
		var scroll_speed := 20.0
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.position.y -= scroll_speed
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.position.y += scroll_speed
		var viewport_half_height = get_viewport_rect().size.y / 2.0
		var map_height = 2276.0
		camera.position.y = clampf(camera.position.y, viewport_half_height, map_height - viewport_half_height)

func _menu_return_blocked() -> bool:
	if _overlay_busy or _returning_to_menu:
		return true
	if _inventory != null and _inventory.visible:
		return true
	if _player_card != null and _player_card.visible:
		return true
	if _event_scene != null and _event_scene.visible:
		return true
	if _treasure_scene != null and _treasure_scene.visible:
		return true
	if _trade_scene != null and _trade_scene.visible:
		return true
	if _artifact_scene != null and _artifact_scene.visible:
		return true
	if _level_up_modal != null and _level_up_modal.visible:
		return true
	return false

func _return_to_main_menu() -> void:
	_returning_to_menu = true
	await ScreenTransition.fade_out()
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)

func _ensure_hud() -> void:
	if has_node("RunHudLayer"):
		return
	# Bottom HUD bar: Player / Backpack left, gold right.
	# Zone-clear XP is granted on winning the final map battle (no HUD button).
	var hud_layer := CanvasLayer.new()
	hud_layer.name = "RunHudLayer"
	hud_layer.layer = 1
	add_child(hud_layer)

	var hud := Control.new()
	hud.name = "RunHud"
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(hud)

	# One bottom bar: actions left, gold right — same content row height + outer margin.
	const HUD_EDGE := 16.0
	const HUD_ROW_H := 34.0
	var bar := HBoxContainer.new()
	bar.name = "HudBar"
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = HUD_EDGE
	bar.offset_top = -HUD_EDGE - HUD_ROW_H
	bar.offset_right = -HUD_EDGE
	bar.offset_bottom = -HUD_EDGE
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 8)
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	bar.clip_contents = false
	hud.add_child(bar)

	var actions := HBoxContainer.new()
	actions.name = "HudActions"
	actions.add_theme_constant_override("separation", 8)
	actions.custom_minimum_size.y = HUD_ROW_H
	actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.mouse_filter = Control.MOUSE_FILTER_PASS
	actions.clip_contents = false
	bar.add_child(actions)

	var player_btn := _make_hud_action_button(
		"PlayerCardButton",
		"Player",
		"res://assets/ui/hud/hud_player.png",
		HUD_ROW_H)
	player_btn.pressed.connect(_on_player_card_pressed)
	actions.add_child(player_btn)

	var inv_btn := _make_hud_action_button(
		"InventoryButton",
		"Backpack",
		"res://assets/ui/hud/hud_backpack.png",
		HUD_ROW_H)
	inv_btn.pressed.connect(_on_inventory_pressed)
	actions.add_child(inv_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(spacer)

	# Match inventory scale: FONT_GOLD 33. Light fill + dark outline for map contrast.
	var gold := Label.new()
	gold.name = "GoldLabel"
	gold.text = "$%d" % RunState.gold
	gold.add_theme_font_size_override("font_size", 33)
	gold.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
	gold.add_theme_color_override("font_outline_color", Color(0.08, 0.07, 0.06, 0.9))
	gold.add_theme_constant_override("outline_size", 6)
	gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gold.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gold.custom_minimum_size.y = HUD_ROW_H
	gold.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(gold)

	RunState.changed.connect(func():
		if is_instance_valid(gold):
			gold.text = "$%d" % RunState.gold)

func _make_hud_action_button(node_name: String, label: String, icon_path: String, row_h: float) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.focus_mode = Control.FOCUS_NONE
	btn.flat = true
	btn.clip_contents = false
	btn.custom_minimum_size = Vector2(0, row_h)
	var empty := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", empty)
	btn.add_theme_stylebox_override("pressed", empty)
	btn.add_theme_stylebox_override("focus", empty)

	# Content row only (icon + label). Underline is overlaid below so it
	# does not push text off the shared bar baseline with gold.
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn.add_child(row)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(28, 28)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex: Texture2D = load(icon_path) as Texture2D
	if tex != null:
		icon.texture = tex
	row.add_child(icon)

	var lab := Label.new()
	lab.text = label
	lab.add_theme_font_size_override("font_size", 22)
	lab.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
	lab.add_theme_color_override("font_outline_color", Color(0.08, 0.07, 0.06, 0.9))
	lab.add_theme_constant_override("outline_size", 5)
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lab)

	const UNDERLINE_GAP := 6.0
	var underline := ColorRect.new()
	underline.color = Color(0.96, 0.92, 0.84, 0.95)
	underline.custom_minimum_size = Vector2(0, 2)
	underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	underline.modulate.a = 0.0
	btn.add_child(underline)

	var sync_layout := func() -> void:
		var min_w: float = row.get_combined_minimum_size().x
		btn.custom_minimum_size = Vector2(maxf(min_w, 1.0), row_h)
		row.position = Vector2.ZERO
		row.size = Vector2(btn.size.x, row_h)
		underline.position = Vector2(0.0, row_h + UNDERLINE_GAP)
		underline.size = Vector2(btn.size.x, 2.0)

	btn.resized.connect(sync_layout)
	btn.mouse_entered.connect(func(): underline.modulate.a = 1.0)
	btn.mouse_exited.connect(func(): underline.modulate.a = 0.0)
	call_deferred("_hud_sync_action_button", sync_layout)
	return btn

func _hud_sync_action_button(sync_layout: Callable) -> void:
	if sync_layout.is_valid():
		sync_layout.call()

func _on_player_card_pressed() -> void:
	if _overlay_busy:
		return
	if _player_card != null and _player_card.visible \
			and not (_player_card.has_method("is_animating") and _player_card.is_animating()):
		return
	_overlay_busy = true
	# Crossfade: start closing backpack while player card opens.
	if _inventory != null and _inventory.visible and _inventory.has_method("close"):
		_inventory.close()
	if _player_card != null and _player_card.has_method("open"):
		await _player_card.open()
	_overlay_busy = false

func _on_inventory_pressed() -> void:
	if _overlay_busy:
		return
	if _inventory != null and _inventory.visible \
			and not (_inventory.has_method("is_animating") and _inventory.is_animating()):
		return
	_overlay_busy = true
	if _player_card != null and _player_card.visible and _player_card.has_method("close"):
		_player_card.close()
	if _inventory != null and _inventory.has_method("open"):
		await _inventory.open()
	_overlay_busy = false

func _present_next_level_up() -> void:
	if not RunState.has_pending_level_ups():
		return
	_level_up_modal.present(RunState.peek_pending_level_up())

func _on_level_up_offer_chosen(index: int) -> void:
	var err := RunState.choose_level_up_offer(index)
	if err != "":
		return
	_level_up_modal.dismiss()
	if RunState.has_pending_level_ups():
		_present_next_level_up()

func generate_map_graph() -> void:
	seed(RunState.map_seed)
	var screen_width = get_viewport_rect().size.x
	var x_offset = 50.0
	var forced_types := _generate_forced_quotas()

	for layer_idx in range(MAP_LAYOUT.size()):
		var nodes_in_layer = MAP_LAYOUT[layer_idx]
		var layer_array: Array = []
		for node_idx in range(nodes_in_layer):
			var new_node = MAP_NODE_SCENE.instantiate()
			add_child(new_node)
			# Calculate Position
			var y_pos = LAYER_Y_POSITIONS[layer_idx]
			var spacing = 250
			var total_width = (nodes_in_layer - 1) * spacing
			var start_x = (screen_width - total_width) / 2.0 - x_offset
			var x_pos = start_x + (node_idx * spacing)
			new_node.position = Vector2(x_pos, y_pos)
			# Determine Node Type
			var type_key = "%d_%d" % [layer_idx, node_idx]
			var random_type = ""
			if FIXED_TYPES.has(type_key):
				random_type = FIXED_TYPES[type_key]
			elif forced_types.has(type_key):  # For Treasure and Trade Nodes
				random_type = forced_types[type_key]
			else:  # Remaining Nodes: Randomly picked between Battle and Event
				random_type = _pick_weighted_node_type()
			new_node.set_meta("node_type", random_type)
			new_node.set_meta("layer", layer_idx)
			new_node.set_meta("index", node_idx)
			var encounter_tier: StringName = FIXED_TIERS.get(type_key, &"minor")
			new_node.set_meta("encounter_tier", encounter_tier)
			# Battle terrain: primary from layer, secondary fixed for this node (seeded RNG).
			var primary_terrain := get_terrain(layer_idx)
			var secondary_terrain := TerrainSystem.pick_secondary(primary_terrain)
			new_node.set_meta("primary_terrain", primary_terrain)
			new_node.set_meta("secondary_terrain", secondary_terrain)
			# Set Visuals
			var icon_rect = new_node.get_node("NodePanel/NodeIcon")
			var panel = new_node.get_node("NodePanel")
			var label = new_node.get_node("NodePanel/NodeNameLabel")
			var icon_path = NODE_TYPES[random_type]["icon"]
			if ResourceLoader.exists(icon_path):
				icon_rect.texture = load(icon_path)
			if encounter_tier == &"elite":
				label.text = "Elite"
			elif encounter_tier == &"boss":
				label.text = "Boss"
			else:
				label.text = NODE_TYPES[random_type]["name"]
			if not panel.gui_input.is_connected(_on_node_clicked):
				panel.gui_input.connect(_on_node_clicked.bind(new_node))
			# Visuals for cleared Nodes
			var node_key = "%d_%d" % [layer_idx, node_idx]
			if node_key in RunState.cleared_nodes:
				_visual_for_cleared_node(new_node)
			layer_array.append(new_node)
		map_nodes.append(layer_array)
	build_connections()
	draw_connections()
	_update_valid_node()

func _generate_forced_quotas() -> Dictionary:
	var forced := {}
	var terrain_slots := {}
	for layer_idx in range(MAP_LAYOUT.size()):
		var nodes_in_layer = MAP_LAYOUT[layer_idx]
		for node_idx in range(nodes_in_layer):
			var type_key = "%d_%d" % [layer_idx, node_idx]
			if FIXED_TYPES.has(type_key):
				continue
			var terrain = get_terrain(layer_idx)
			if not terrain_slots.has(terrain):
				terrain_slots[terrain] = []
			terrain_slots[terrain].append(type_key)
			
	# Treasure: One in each Terrain
	for terrain in terrain_slots.keys():
		var slots: Array = terrain_slots[terrain]
		if slots.size() < 1: 
			continue
		var chosen_slot = slots.pick_random()
		forced[chosen_slot] = "TREASURE"
		terrain_slots[terrain].erase(chosen_slot)
	# Trade: Total 2-3, Maximum one in each Terrain
	var trade_count = randi_range(2, 3)
	var available_terrains = []
	for terrain in terrain_slots.keys():
		if terrain_slots[terrain].size() > 0:
			available_terrains.append(terrain)
	available_terrains.shuffle()
	for i in range(mini(trade_count, available_terrains.size())):
		var terrain = available_terrains[i]
		var slots: Array = terrain_slots[terrain]
		var valid_slots := []
		for slot in slots:
			if int(slot.split("_")[0]) >= 5:  # Only appear in Forest or above
				valid_slots.append(slot)
		if valid_slots.is_empty():
			continue
		var chosen_slot = valid_slots.pick_random()
		forced[chosen_slot] = "TRADE"
		slots.erase(chosen_slot)
	return forced

func _pick_weighted_node_type() -> String:
	var weights := {
		"BATTLE": 60,
		"EVENT": 40
	}
	var total_weight := 0
	for w in weights.values():
		total_weight += w

	var roll = randi_range(1, total_weight)
	var cumulative := 0
	for type in weights.keys():
		cumulative += weights[type]
		if roll <= cumulative:
			return type
	return "BATTLE" # Fallback

func build_connections() -> void:
	connections.clear()
	for layer_idx in range(map_nodes.size() - 1):
		var current_layer = map_nodes[layer_idx]
		var next_layer = map_nodes[layer_idx + 1]
		# Connect each parent to its closest child
		for node in current_layer:
			var closest_child = _get_closest_node(node, next_layer)
			if closest_child != null:
				_add_connection(closest_child, node)
		# Ensure no unreachable nodes
		for next_node in next_layer:
			var closest_parent = _get_closest_node(next_node, current_layer)
			if closest_parent != null:
				_add_connection(next_node, closest_parent)

func _get_closest_node(target_node: Control, candidates: Array) -> Control:
	var closest_node = null
	var min_dist = 99999.0
	for c in candidates:
		var dist = abs(target_node.position.x - c.position.x)
		if dist < min_dist:
			min_dist = dist
			closest_node = c
	return closest_node

func _add_connection(child_node: Control, parent_node: Control) -> void:
	if not connections.has(child_node):
		connections[child_node] = []
	if parent_node not in connections[child_node]:
		connections[child_node].append(parent_node)
		
func draw_connections() -> void:
	var line_layer = Node2D.new()
	line_layer.z_index = -1
	add_child(line_layer)
	for child_node in connections.keys():
		for parent_node in connections[child_node]:
			var line = Line2D.new()
			var start_pos = parent_node.position + Vector2(50, 50)
			var end_pos = child_node.position + Vector2(50, 50)
			line.points = [start_pos, end_pos]
			line.width = 8
			line.default_color = Color(0.971, 0.82, 0.727, 0.8)
			line_layer.add_child(line)

func _grant_node_milestone_xp() -> void:
	RunState.grant_milestone_xp()
	_show_notification("+%d XP" % RunConfig.MILESTONE_NODE_XP, Color.CYAN)


func _mark_node_as_cleared() -> void:
	if RunState.pending_node_to_clear == "":
		return
	if RunState.pending_node_to_clear not in RunState.cleared_nodes:
		RunState.cleared_nodes.append(RunState.pending_node_to_clear)
	var parts = RunState.pending_node_to_clear.split("_")
	var l = int(parts[0])
	var n = int(parts[1])
	var target_node = map_nodes[l][n]
	_visual_for_cleared_node(target_node)
	RunState.pending_node_to_clear = ""
	
func _visual_for_cleared_node(target_node: Control) -> void:
	var panel = target_node.get_node("NodePanel")
	var overlay = ColorRect.new()
	overlay.color = Color(0.2, 0.2, 0.2, 0.7)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(overlay)

func _update_valid_node() -> void:
	for layer in map_nodes:
		for node in layer:
			_visual_for_valid_node(node, false)
	if RunState.current_layer == -1:
		for node in map_nodes[0]:
			_visual_for_valid_node(node, true)
		return
	var current_node = map_nodes[RunState.current_layer][RunState.current_node_index]
	for node in map_nodes[RunState.current_layer]:
		if node == current_node:
			continue
		var node_key = "%d_%d" % [node.get_meta("layer"), node.get_meta("index")]
		if node_key in RunState.cleared_nodes:
			continue
		_visual_for_valid_node(node, true)
	if RunState.current_layer + 1 < map_nodes.size():
		for node in map_nodes[RunState.current_layer + 1]:
			if connections.has(node) and current_node in connections[node]:
				var node_key = "%d_%d" % [node.get_meta("layer"), node.get_meta("index")]
				if node_key in RunState.cleared_nodes:
					continue
				_visual_for_valid_node(node, true)

func _visual_for_valid_node(node: Control, enabled: bool) -> void:
	node.get_node("HighlightTL").visible = enabled
	node.get_node("HighlightTR").visible = enabled
	node.get_node("HighlightBL").visible = enabled
	node.get_node("HighlightBR").visible = enabled

func _band_for_index(index: int) -> StringName:
	var total := maxi(1, map_nodes.size() - 1)
	var t := float(index) / float(total)
	if t < 0.34:
		return &"early"
	if t < 0.67:
		return &"mid"
	return &"late"

func _sync_pending_terrain_from_current_node() -> void:
	var layer_idx := RunState.current_layer
	var node_idx := RunState.current_node_index
	var primary := get_terrain(maxi(0, layer_idx))
	var secondary := "Clearing"
	if layer_idx >= 0 and layer_idx < map_nodes.size() \
			and node_idx >= 0 and node_idx < map_nodes[layer_idx].size():
		var n: Control = map_nodes[layer_idx][node_idx]
		primary = str(n.get_meta("primary_terrain", primary))
		secondary = str(n.get_meta("secondary_terrain", secondary))
	RunState.pending_primary_terrain = primary
	RunState.pending_secondary_terrain = secondary

func _on_event_choice_made(choice: Dictionary) -> void:
	var effects: Array = choice.get("effects", [])
	var battle_triggered = _apply_effects(effects)
	
	# Morality: <= -2 will trigger special event (Villager Vengeance)
	var morality_change: int = choice.get("morality", 0)
	if morality_change != 0:
		RunState.morality += morality_change
		var color = Color.GREEN if morality_change > 0 else Color.RED
		var sign_str = "+" if morality_change > 0 else ""
		_show_notification("%s%d Morality" % [sign_str, morality_change], color)
		if RunState.morality <= -2 and not RunState.karma_pending:
			RunState.karma_pending = true
	if battle_triggered:  # choose battle in special event / karma
		_pending_node_after_karma = null
		_sync_pending_terrain_from_current_node()
		# Override set in _apply_effects (bandit / elite).
		if RunState.pending_encounter_override == &"" \
				and RunState.pending_encounter_tier == &"minor":
			# Karma Fight defaults to bandit pack.
			RunState.pending_encounter_override = &"bandit"
		RunState.pending_is_zone_finale = false
		_mark_node_as_cleared()
		_clear_notifications()
		RunState.note_battle_entry(RunState.current_layer, RunState.current_node_index)
		await ScreenTransition.fade_out()
		get_tree().change_scene_to_file("res://scenes/battle/level_battle.tscn")
		return
		
	_mark_node_as_cleared()
	if RunState.has_pending_level_ups():
		_present_next_level_up()
	if _pending_node_after_karma != null:
		var node_to_enter = _pending_node_after_karma
		_pending_node_after_karma = null
		await get_tree().process_frame
		var fake_event = InputEventMouseButton.new()
		fake_event.button_index = MOUSE_BUTTON_LEFT
		fake_event.pressed = true
		_on_node_clicked(fake_event, node_to_enter)
		return

func _apply_effects(effects: Array) -> bool:
	var battle_triggered := false
	for effect in effects:
		var type: String = effect.get("type", "")
		var value = effect.get("value", 0)
		match type:
			"gold":
				if value > 0:
					RunState.add_gold(value)
					_show_notification("+%d Gold" % value, Color.GOLD)
				else:
					RunState.spend_gold(abs(value))
					_show_notification("%d Gold" % value, Color.GOLD)
			"hp":
				if value > 0:
					RunState.heal_run_hp(value)
					_show_notification("+%d HP" % value, Color.GREEN)
				else:
					RunState.set_run_hp(RunState.run_hp + value)
					_show_notification("%d HP" % value, Color.RED)
			"xp":
				RunState.add_xp(value)
				_show_notification("+%d XP" % value, Color.CYAN)
			"fragment":
				var reward = RewardHelper._get_random_reward(RewardHelper.RewardType.FRAGMENT)
				if reward.has("resource"):
					var res = reward["resource"]
					var err = RunState.grant_fragment(res)
					if err == "":
						_show_notification(_get_fragment_rarity_text(res), Color.MAGENTA)
					else:
						_show_notification("+Fragment (Already Owned)", Color.GRAY)
			"spell":
				var spell_value = str(value).to_lower()
				var filter_elem = "" if spell_value == "random" or spell_value == "" else spell_value
				var reward = RewardHelper._get_random_reward(RewardHelper.RewardType.SPELL, filter_elem)
				if reward["type"] == RewardHelper.RewardType.SPELL:
					var res = reward["resource"]
					var success = RunState.grant_spell(res)
					if success:
						_show_notification("+%s Spell" % res.display_name, Color.MAGENTA)
					else:
						_show_notification("+Spell (Already Owned)", Color.GRAY)
				else:
					RunState.add_gold(reward["amount"])
					_show_notification("+%d Gold (No Spell Found)" % reward["amount"], Color.GOLD)
			"equipment":
				var reward = RewardHelper._get_random_reward(RewardHelper.RewardType.EQUIPMENT)
				if reward.has("resource"):
					var success = RunState.grant_equipment(reward["resource"])
					if success:
						_show_notification("+%s" % reward["resource"].display_name, Color.ORANGE)
					else:
						_show_notification("+Equipment (Already Owned)", Color.GRAY)
			"consumable":
				var reward = RewardHelper._get_random_reward(RewardHelper.RewardType.CONSUMABLE)
				if reward.has("resource"):
					RunState.grant_consumable(reward["resource"], 1)
					_show_notification("+%s" % reward["resource"].display_name, Color.LIGHT_GREEN)
			"battle":
				battle_triggered = true
				var battle_kind := str(value)
				if battle_kind == "elite":
					RunState.pending_encounter_override = &""
					RunState.pending_encounter_tier = &"elite"
				else:
					# Karma / normal event fight → Human Bandit pack.
					RunState.pending_encounter_override = &"bandit"
					RunState.pending_encounter_tier = &"minor"
	return battle_triggered

func _get_fragment_rarity_text(frag: FragmentDefinition) -> String:
	var rarity_str = "Common"
	var roman = "I"
	if frag.id.begins_with("core_"):
		rarity_str = "Core"
		roman = "IV"
	else:
		var parts = frag.id.split("_")
		if parts.size() >= 2:
			var pattern_id = parts[1]
			var rarity = FragmentLibrary.rarity_of(pattern_id)
			if rarity == "epic":
				rarity_str = "Epic"
				roman = "III"
			elif rarity == "rare":
				rarity_str = "Rare"
				roman = "II"
	return "%s - %s (%s)" % [rarity_str, frag.display_name, roman]

func _on_node_clicked(event: InputEvent, node: Control) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var type = node.get_meta("node_type")
		var layer_idx = node.get_meta("layer")
		var node_idx = node.get_meta("index")
		if layer_idx < RunState.current_layer: return  # Can move within same layer, not going back
		if RunState.current_layer == -1:
			if layer_idx != 0:  # Starting: Can only click the first layer
				return
		else:
			if layer_idx == RunState.current_layer:
				if node_idx == RunState.current_node_index: return
				pass 
			else: 
				var current_node = map_nodes[RunState.current_layer][RunState.current_node_index]
				if connections.has(node):
					if current_node not in connections[node]: return  # Not connected with current node
				else: return  # Not recorded in dictionary
		
		if RunState.karma_pending:
			RunState.karma_pending = false
			RunState.morality = 0
			_clear_notifications()
			_pending_node_after_karma = node
			var karma_event = EventDatabase.get_karma_event()
			_event_scene.show_event(karma_event)
			return

		var return_layer := RunState.current_layer
		var return_node := RunState.current_node_index
		RunState.current_layer = layer_idx
		RunState.current_node_index = node_idx
		RunState.pending_node_to_clear = "%d_%d" % [layer_idx, node_idx]
		_move_camera(layer_idx)

		if type == "BATTLE":
			if layer_idx == 8 and not 8 in RunState.seen_events:
				RunState.seen_events.append(8)
				await _show_story_event(EventDatabase.STORY_EVENTS["MINI_BOSS_BEFORE"])
			if type == "BATTLE" and layer_idx == 12:
				if RunState.artifact_count >= 3:
					await _show_story_event(EventDatabase.STORY_EVENTS["FINAL_BOSS_GOOD"])
					RunState.grant_ancient_gem()
					await _handle_artifact()
					_show_notification("+ Ancient Gem", Color.CYAN)
					RunState.has_full_gem = true
				else:
					await _show_story_event(EventDatabase.STORY_EVENTS["FINAL_BOSS_BAD"])
			if RunState.fragment_deck_count() <= 0:
				RunState.autofill_fragment_deck()
			RunState.pending_encounter_band = _band_for_index(layer_idx)
			RunState.pending_primary_terrain = str(node.get_meta("primary_terrain", get_terrain(layer_idx)))
			RunState.pending_secondary_terrain = str(node.get_meta("secondary_terrain", "Clearing"))
			RunState.pending_encounter_tier = node.get_meta("encounter_tier", &"minor")
			RunState.pending_encounter_override = &""
			RunState.pending_is_zone_finale = (RunState.pending_encounter_tier == &"boss") \
					or (layer_idx == 12 and node_idx == 0)
			_clear_notifications()
			RunState.note_battle_entry(return_layer, return_node)
			await ScreenTransition.fade_out()
			get_tree().change_scene_to_file("res://scenes/battle/level_battle.tscn")
		elif type == "EVENT":
			var terrain = get_terrain(layer_idx)
			var event_data = EventDatabase.get_random_event(terrain, RunState.seen_events)
			if not event_data["id"] in RunState.seen_events:
				RunState.seen_events.append(event_data["id"])
			_clear_notifications()
			_event_scene.show_event(event_data)
			RunState.pending_node_to_clear = "%d_%d" % [layer_idx, node_idx]
			_update_valid_node()
		elif type == "TREASURE":
			_clear_notifications()
			RunState.pending_node_to_clear = "%d_%d" % [layer_idx, node_idx]
			_treasure_scene.show_treasure()
			await _treasure_scene.closed
			# Grant artifact if in Snow & Desert terrain
			var terrain = get_terrain(layer_idx)
			if terrain == "Snow" or terrain == "Desert":
				await _handle_artifact()
			_grant_node_milestone_xp()
			_mark_node_as_cleared()
			if RunState.has_pending_level_ups():
				_present_next_level_up()
			_update_valid_node()
		elif type == "TRADE":
			_clear_notifications()
			RunState.pending_node_to_clear = "%d_%d" % [layer_idx, node_idx]
			_trade_scene.show_trade()
			await _trade_scene.closed
			_grant_node_milestone_xp()
			_mark_node_as_cleared()
			if RunState.has_pending_level_ups():
				_present_next_level_up()
			_update_valid_node()

func _move_camera(layer_idx: int) -> void:
	if layer_idx < 0 or layer_idx >= LAYER_Y_POSITIONS.size():
		return
	var target_y = LAYER_Y_POSITIONS[layer_idx] + 50
	camera.position.y = target_y

func _show_notification(text: String, color: Color = Color.WHITE) -> void:
	var label = Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 24)
	var offset_y = notif_container.get_child_count() * 35.0  # Prevent stacking
	label.position.y = offset_y
	notif_container.add_child(label)
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", offset_y - 50, 3).set_trans(Tween.TRANS_SINE)
	tween.tween_property(label, "modulate:a", 0.0, 3.0).set_trans(Tween.TRANS_SINE)
	tween.finished.connect(func():
		if is_instance_valid(label):
			label.queue_free()
	)
	
func _show_pending_notifications() -> void:
	await get_tree().create_timer(0.5).timeout
	for notif in RunState.pending_reward_notifications:
		if notif.has("type") and notif["type"] == "fragment":
			var frag = notif["resource"]
			_show_notification(_get_fragment_rarity_text(frag), Color.MAGENTA)
		else:
			_show_notification(notif.get("text", ""), notif.get("color", Color.WHITE))
		await get_tree().create_timer(0.2).timeout
	RunState.pending_reward_notifications.clear()

func _clear_notifications() -> void:
	for child in notif_container.get_children():
		child.queue_free()

func _handle_artifact() -> void:
	var art = RunState.grant_next_artifact()
	if art != null:
		_artifact_scene.show_artifact(art)
		await _artifact_scene.closed
		
func _show_story_event(event_data: Dictionary) -> void:
	_clear_notifications()
	_event_scene.show_event(event_data)
	await _event_scene.choice_made

func _handle_intro_sequence() -> void:
	await _show_story_event(EventDatabase.STORY_EVENTS["INTRO"])
	
func _handle_mini_boss_sequence() -> void:
	await _show_story_event(EventDatabase.STORY_EVENTS["MINI_BOSS_AFTER"])
	await _handle_artifact()
	
func _show_ending_story() -> void:
	await _show_story_event(EventDatabase.STORY_EVENTS["ENDING"])
