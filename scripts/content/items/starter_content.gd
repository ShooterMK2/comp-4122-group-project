class_name StarterContent
extends RefCounted

const E := Elements.Element

static func _with_icon(item: ItemDefinition) -> ItemDefinition:
	item.icon = IconLookup.for_item_id(item.id)
	return item

static func starter_rod() -> EquipmentDefinition:
	var e := EquipmentDefinition.new()
	e.id = &"starter_rod"
	e.display_name = "Starter Rod"
	e.description = "Weapon for beginner"
	e.slot = EquipmentSlot.Kind.WEAPON
	e.bonus_attack = 3
	e.max_stack = 1
	return _with_icon(e) as EquipmentDefinition

static func starter_robe() -> EquipmentDefinition:
	var e := EquipmentDefinition.new()
	e.id = &"starter_robe"
	e.display_name = "Starter Robe"
	e.description = "Robe for beginner"
	e.slot = EquipmentSlot.Kind.ARMOUR
	e.bonus_defence = 3
	e.bonus_max_hp = 20
	e.max_stack = 1
	return _with_icon(e) as EquipmentDefinition

static func starter_shoes() -> EquipmentDefinition:
	var e := EquipmentDefinition.new()
	e.id = &"starter_shoes"
	e.display_name = "Starter Shoes"
	e.description = "Shoes for beginner"
	e.slot = EquipmentSlot.Kind.ALT_ARMOUR
	e.bonus_speed = 2.0
	e.max_stack = 1
	return _with_icon(e) as EquipmentDefinition

static func starter_necklace() -> EquipmentDefinition:
	var e := EquipmentDefinition.new()
	e.id = &"starter_necklace"
	e.display_name = "Starter Necklace"
	e.description = "Start with 2 Shield"
	e.slot = EquipmentSlot.Kind.ACCESSORY
	e.passive = PassiveEffect.Kind.START_SHIELD
	e.passive_amount = 2
	e.max_stack = 1
	return _with_icon(e) as EquipmentDefinition

static func healing_potion() -> ConsumableDefinition:
	var c := ConsumableDefinition.new()
	c.id = &"healing_potion"
	c.display_name = "Healing Potion"
	c.description = "Restore 20 HP Immediately"
	c.use_effect = UseEffect.Kind.HEAL_HP
	c.use_amount = RunConfig.HEALING_POTION_HEAL
	c.max_stack = 99
	return _with_icon(c) as ConsumableDefinition

static func protective_ring() -> ConsumableDefinition:
	var c := ConsumableDefinition.new()
	c.id = &"protective_ring"
	c.display_name = "Protective Ring"
	c.description = "Next Battle: Start with 2 additional Shield"
	c.use_effect = UseEffect.Kind.START_SHIELD
	c.use_amount = 2
	c.max_stack = 99
	return _with_icon(c) as ConsumableDefinition

static func fire_booster() -> ConsumableDefinition:
	var c := ConsumableDefinition.new()
	c.id = &"fire_booster"
	c.display_name = "Fire Booster"
	c.description = "Next Battle: Slight Boost to Fire Damage"
	c.use_effect = UseEffect.Kind.FIRE_SPELL_DAMAGE
	c.use_amount = 20  # +20%
	c.max_stack = 99
	return _with_icon(c) as ConsumableDefinition

static func pieces_of_hp() -> ConsumableDefinition:
	var c := ConsumableDefinition.new()
	c.id = &"pieces_of_hp"
	c.display_name = "Pieces of HP"
	c.description = "+10 HP permanently"
	c.use_effect = UseEffect.Kind.PERM_MAX_HP
	c.use_amount = RunConfig.PIECES_OF_HP_BONUS
	c.max_stack = 1
	return _with_icon(c) as ConsumableDefinition

static func pieces_of_atk() -> ConsumableDefinition:
	var c := ConsumableDefinition.new()
	c.id = &"pieces_of_atk"
	c.display_name = "Pieces of ATK"
	c.description = "+1 ATK permanently"
	c.use_effect = UseEffect.Kind.PERM_ATK
	c.use_amount = RunConfig.PIECES_OF_ATK_BONUS
	c.max_stack = 1
	return _with_icon(c) as ConsumableDefinition

static func greater_healing_potion() -> ConsumableDefinition:
	var c := ConsumableDefinition.new()
	c.id = &"greater_healing_potion"
	c.display_name = "Greater Healing Potion"
	c.description = "Restore 50 HP Immediately"
	c.use_effect = UseEffect.Kind.HEAL_HP
	c.use_amount = RunConfig.GREATER_HEALING_POTION_HEAL
	c.max_stack = 99
	return _with_icon(c) as ConsumableDefinition

static func barrier_charm() -> ConsumableDefinition:
	var c := ConsumableDefinition.new()
	c.id = &"barrier_charm"
	c.display_name = "Barrier Charm"
	c.description = "Next Battle: Start with 4 additional Shield"
	c.use_effect = UseEffect.Kind.START_SHIELD
	c.use_amount = RunConfig.BARRIER_CHARM_SHIELD
	c.max_stack = 99
	return _with_icon(c) as ConsumableDefinition

static func _element_booster(id: StringName, name: String, element: int, label: String) -> ConsumableDefinition:
	var c := ConsumableDefinition.new()
	c.id = id
	c.display_name = name
	c.description = "Next Battle: Slight Boost to %s Damage" % label
	c.use_effect = UseEffect.Kind.ELEMENT_SPELL_DAMAGE
	c.use_amount = RunConfig.ELEMENT_BOOSTER_SPELL_BONUS_PCT
	c.use_element = element
	c.max_stack = 99
	return _with_icon(c) as ConsumableDefinition

static func ice_booster() -> ConsumableDefinition:
	return _element_booster(&"ice_booster", "Ice Booster", E.ICE, "Ice")

static func earth_booster() -> ConsumableDefinition:
	return _element_booster(&"earth_booster", "Earth Booster", E.EARTH, "Earth")

static func wind_booster() -> ConsumableDefinition:
	return _element_booster(&"wind_booster", "Wind Booster", E.WIND, "Wind")

static func lightning_booster() -> ConsumableDefinition:
	return _element_booster(&"lightning_booster", "Lightning Booster", E.LIGHTNING, "Lightning")

static func dark_booster() -> ConsumableDefinition:
	return _element_booster(&"dark_booster", "Dark Booster", E.DARK, "Dark")

static func strength_tonic() -> ConsumableDefinition:
	var c := ConsumableDefinition.new()
	c.id = &"strength_tonic"
	c.display_name = "Strength Tonic"
	c.description = "Next Battle: +3 ATK"
	c.use_effect = UseEffect.Kind.TEMP_ATK
	c.use_amount = RunConfig.STRENGTH_TONIC_ATK
	c.max_stack = 99
	return _with_icon(c) as ConsumableDefinition

static func iron_skin_elixir() -> ConsumableDefinition:
	var c := ConsumableDefinition.new()
	c.id = &"iron_skin_elixir"
	c.display_name = "Iron Skin Elixir"
	c.description = "Next Battle: +3 DEF"
	c.use_effect = UseEffect.Kind.TEMP_DEF
	c.use_amount = RunConfig.IRON_SKIN_ELIXIR_DEF
	c.max_stack = 99
	return _with_icon(c) as ConsumableDefinition

static func swift_draft() -> ConsumableDefinition:
	var c := ConsumableDefinition.new()
	c.id = &"swift_draft"
	c.display_name = "Swift Draft"
	c.description = "Next Battle: +2 SPD"
	c.use_effect = UseEffect.Kind.TEMP_SPD
	c.use_amount = RunConfig.SWIFT_DRAFT_SPD
	c.max_stack = 99
	return _with_icon(c) as ConsumableDefinition

static func vitality_draft() -> ConsumableDefinition:
	var c := ConsumableDefinition.new()
	c.id = &"vitality_draft"
	c.display_name = "Vitality Draft"
	c.description = "Next Battle: +30 Max HP"
	c.use_effect = UseEffect.Kind.TEMP_MAX_HP
	c.use_amount = RunConfig.VITALITY_DRAFT_MAX_HP
	c.max_stack = 99
	return _with_icon(c) as ConsumableDefinition

static func pieces_of_def() -> ConsumableDefinition:
	var c := ConsumableDefinition.new()
	c.id = &"pieces_of_def"
	c.display_name = "Pieces of DEF"
	c.description = "+1 DEF permanently"
	c.use_effect = UseEffect.Kind.PERM_DEF
	c.use_amount = RunConfig.PIECES_OF_DEF_BONUS
	c.max_stack = 1
	return _with_icon(c) as ConsumableDefinition

static func pieces_of_spd() -> ConsumableDefinition:
	var c := ConsumableDefinition.new()
	c.id = &"pieces_of_spd"
	c.display_name = "Pieces of SPD"
	c.description = "+1 SPD permanently"
	c.use_effect = UseEffect.Kind.PERM_SPD
	c.use_amount = RunConfig.PIECES_OF_SPD_BONUS
	c.max_stack = 1
	return _with_icon(c) as ConsumableDefinition

static func gold_dust() -> ConsumableDefinition:
	var c := ConsumableDefinition.new()
	c.id = &"gold_dust"
	c.display_name = "Gold Dust"
	c.description = "Gain 25 Gold"
	c.use_effect = UseEffect.Kind.GAIN_GOLD
	c.use_amount = RunConfig.GOLD_DUST_AMOUNT
	c.max_stack = 99
	return _with_icon(c) as ConsumableDefinition

static func sealed_letter() -> ImportantDefinition:
	var i := ImportantDefinition.new()
	i.id = &"sealed_letter"
	i.display_name = "Sealed Letter"
	i.description = "A story letter."
	i.usable = false
	i.story_flag = &"has_sealed_letter"
	i.max_stack = 1
	return _with_icon(i) as ImportantDefinition

static func shield_of_hero() -> ImportantDefinition:
	var i := ImportantDefinition.new()
	i.id = &"shield_of_hero"
	i.display_name = "Shield of Hero"
	i.description = "Permanently: Start with 3 additional Shield"
	i.usable = true
	i.consumed_on_use = true
	i.use_effect = UseEffect.Kind.PERM_START_SHIELD
	i.use_amount = RunConfig.SHIELD_OF_HERO_BONUS
	i.max_stack = 1
	return _with_icon(i) as ImportantDefinition

static func V(x: int, y: int) -> Vector2i:
	return Vector2i(x, y)

static func _frag(id: StringName, name: String, cells: Array, elements: Array) -> FragmentDefinition:
	var f := FragmentDefinition.new()
	f.id = id
	f.display_name = name
	f.description = ""
	f.fragment = FragmentData.make(cells, elements)
	f.icon = IconLookup.fragment()
	return f

static func fragments() -> Array[FragmentDefinition]:
	return FragmentLibrary.starter_deck() 

static func all_equipment() -> Array[EquipmentDefinition]:
	var out: Array[EquipmentDefinition] = [
		starter_rod(), starter_robe(), starter_shoes(), starter_necklace()]
	out.append_array(EquipmentLibrary.all())
	return out

static func all_consumables() -> Array[ConsumableDefinition]:
	return [
		healing_potion(), greater_healing_potion(), protective_ring(), barrier_charm(),
		fire_booster(), ice_booster(), earth_booster(), wind_booster(),
		lightning_booster(), dark_booster(),
		strength_tonic(), iron_skin_elixir(), swift_draft(), vitality_draft(),
		pieces_of_hp(), pieces_of_atk(), pieces_of_def(), pieces_of_spd(),
		gold_dust(),
	]

static func all_importants() -> Array[ImportantDefinition]:
	return [sealed_letter(), shield_of_hero()]

static func consumable_by_id(id: StringName) -> ConsumableDefinition:
	for c in all_consumables():
		if c.id == id:
			return c
	return null

static func equipment_by_id(id: StringName) -> EquipmentDefinition:
	for eq in all_equipment():
		if eq.id == id:
			return eq
	return null

## Extra fragments only available via level-up rewards (not starter-owned).
static func reward_fragments() -> Array[FragmentDefinition]:
	var out: Array[FragmentDefinition] = [
		_frag(&"reward_solar_arc", "Solar Arc",
			[V(0,0), V(1,0), V(2,0), V(1,1)], [E.FIRE, E.FIRE, E.FIRE, E.UNIVERSAL]),
		_frag(&"reward_tide_coil", "Tide Coil",
			[V(0,0), V(0,1), V(1,1), V(1,2)], [E.ICE, E.ICE, E.ICE, E.WIND]),
	]
	out.append_array(FragmentLibrary.core_fragments())
	return out

## Extra spells only available via level-up rewards.
static func reward_spells() -> Array[SpellDefinition]:
	var out: Array[SpellDefinition] = []
	out.append(SpellDefinition.make(&"reward_spark_lash", "Spark Lash",
		SpellPattern.make([V(0,0), V(1,0), V(1,1)]),
		[ElementRequirement.make(E.LIGHTNING, 3)], 3,
		[SpellEffect.make(SpellEffect.Kind.CONDUCTIVE, 1)]))
	return out

static func artifact_1() -> ImportantDefinition:
	var i := ImportantDefinition.new()
	i.id = &"artifact_stone"
	i.display_name = "Artifact: Anchor Stone"
	i.description = "The artifact to restore the Gem"
	i.icon = load("res://assets/exploration/artifact_stone.png")
	i.usable = false
	return i

static func artifact_2() -> ImportantDefinition:
	var i := ImportantDefinition.new()
	i.id = &"artifact_crystal"
	i.display_name = "Artifact: Focus Crystal"
	i.description = "The artifact to restore the Gem"
	i.icon = load("res://assets/exploration/artifact_crystal.png")
	i.usable = false
	return i

static func artifact_3() -> ImportantDefinition:
	var i := ImportantDefinition.new()
	i.id = &"artifact_sword"
	i.display_name = "Artifact: Sword of Dawn"
	i.description = "The artifact to restore the Gem"
	i.icon = load("res://assets/exploration/artifact_sword.png")
	i.usable = false
	return i

static func gem() -> ImportantDefinition:
	var i := ImportantDefinition.new()
	i.id = &"gem"
	i.display_name = "The Ancient Gem"
	i.description = "The ancient magic gem, the key to defeating the Boss"
	i.icon = load("res://assets/exploration/ancient_gem.png")
	i.usable = true
	return i
