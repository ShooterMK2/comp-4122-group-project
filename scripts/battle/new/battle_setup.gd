class_name BattleSetup
extends RefCounted
# Builds a BattleSession from the run: RunState (stats, gear, HP, decks) + an encounter.


## Map / run entry: enemies from ZoneEncounters, terrain from RunState pending fields.
static func create_from_run() -> BattleSession:
	var enc := pending_encounter_definition()
	return create(enc)


## Runtime encounter for the current map node (not a .tres file).
static func pending_encounter_definition() -> EncounterDefinition:
	var enc := EncounterDefinition.new()
	enc.id = "run_pending"
	enc.enemies = ZoneEncounters.build_pending_encounter()
	# Blank terrain ids → EncounterDefinition.make_terrain() reads RunState pending.
	enc.primary_terrain_id = ""
	enc.secondary_terrain_id = ""
	return enc


static func create(encounter: EncounterDefinition) -> BattleSession:
	if encounter == null:
		push_error("BattleSetup: no encounter given.")
		return null
	var defs := encounter.make_enemies()
	if defs.is_empty():
		push_error("BattleSetup: encounter '%s' has no enemies." % encounter.id)
		return null
	var state := BattleState.new(defs, encounter.make_terrain())
	state.encounter_tier = RunState.pending_encounter_tier
	_apply_player(state)
	var session := BattleSession.new(state, _fragment_draw(), spell_loadout())
	# Boss board-lock / Break unlock needs this link.
	state.board = session.board
	return session


# The spells the player carries into battle: RunState's spell deck, capped at
# RunConfig.SPELL_DECK_SIZE (the cap itself is set in run_config.gd).
static func spell_loadout() -> Array[SpellDefinition]:
	var out: Array[SpellDefinition] = []
	var cap: int = RunConfig.SPELL_DECK_SIZE
	for spell in RunState.spell_deck():
		if out.size() >= cap:
			push_warning("Spell deck has more than %d spells; extras are left out of battle." % cap)
			break
		out.append(spell)
	return out


static func _fragment_draw() -> FragmentDeckDraw:
	if RunState.fragment_deck_count() == 0:
		push_warning("Fragment deck is empty; autofilling it from the bag.")
		RunState.autofill_fragment_deck()
	return RunState.create_battle_draw()


# BattleState already built this player from RunState, including the
# start-of-battle ATK/DEF/SPD buffs. Replacing that combatant drops those buffs.
# Pending heal is the only run piece the constructor does not apply.
static func _apply_player(state: BattleState) -> void:
	var player := state.player
	if player == null:
		push_error("BattleSetup: battle has no player.")
		return
	RunState.apply_pending_to_combatant(player)
	# Overlevel gap: the player compares against the strongest enemy, enemies against the player.
	var top_level := 1
	for enemy in state.enemies:
		top_level = maxi(top_level, enemy.level)
		enemy.is_player = false
		enemy.compare_level = player.level
	player.compare_level = top_level
