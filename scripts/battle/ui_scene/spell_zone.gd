class_name SpellZone
extends ScrollContainer
# Pool of SpellCard slots. Reuses scene children, then spawns extras so the
# visible list can match the full spell deck (RunConfig.SPELL_DECK_SIZE).

enum Mode { CHANTING, CASTING }

const SPELL_CARD_SCENE := preload("res://scenes/battle/ui/spell_card.tscn")

signal card_clicked(definition: SpellDefinition, is_double: bool)

var _selected: SpellDefinition = null
var _slots: Array[SpellCard] = []
var _flow: HFlowContainer


func _ready() -> void:
	_flow = %Flow
	for child in _flow.get_children():
		var card := child as SpellCard
		if card == null:
			push_warning("SpellZone: '%s' has no spell_card.gd attached; it is ignored" % child.name)
			child.visible = false
			continue
		_wire_card(card)
		_slots.append(card)


func _wire_card(card: SpellCard) -> void:
	card.visible = false
	if not card.clicked.is_connected(_on_card_clicked):
		card.clicked.connect(_on_card_clicked)


func _on_card_clicked(definition: SpellDefinition, is_double: bool) -> void:
	card_clicked.emit(definition, is_double)


func _ensure_slots(needed: int) -> void:
	while _slots.size() < needed:
		var card := SPELL_CARD_SCENE.instantiate() as SpellCard
		if card == null:
			push_error("SpellZone: spell_card.tscn root is not a SpellCard.")
			return
		card.name = "Card%02d" % (_slots.size() + 1)
		_flow.add_child(card)
		_wire_card(card)
		_slots.append(card)


# entries: [{"definition": SpellDefinition, "count": int, "projected": int, "strongest": bool}]
func show_spells(entries: Array[Dictionary], mode: Mode) -> void:
	var compact := mode == Mode.CHANTING
	var visible_entries: Array[Dictionary] = []
	for e in entries:
		if not compact and int(e.get("count", 0)) <= 0:
			continue  # Casting shows only spells that were built
		visible_entries.append(e)
	_ensure_slots(visible_entries.size())
	var used := 0
	for e in visible_entries:
		var card := _slots[used]
		card.strongest = e.get("strongest", false)
		card.show_spell(e["definition"], e["count"], e.get("projected", -1), compact)
		card.draggable = not compact
		card.selectable = not compact
		card.set_selected(card.definition == _selected and not compact, true)
		used += 1
	for i in range(used, _slots.size()):
		_slots[i].visible = false


# Pass null to clear the selection.
func set_selected(definition: SpellDefinition) -> void:
	_selected = definition
	for card in _slots:
		card.set_selected(definition != null and card.visible and card.definition == definition)
