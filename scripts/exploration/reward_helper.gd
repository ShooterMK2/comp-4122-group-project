class_name RewardHelper
extends RefCounted

enum RewardType { GOLD, FRAGMENT, SPELL, EQUIPMENT, CONSUMABLE }

static func _get_fragment_pool() -> Array[FragmentDefinition]:
	var out: Array[FragmentDefinition] = []
	out.append_array(StarterContent.fragments())
	out.append_array(StarterContent.reward_fragments())
	var shared_ids = FragmentLibrary.shared_ids()
	var all_elements = [
		Elements.Element.FIRE, Elements.Element.ICE, Elements.Element.EARTH,
		Elements.Element.WIND, Elements.Element.LIGHTNING, Elements.Element.DARK
	]
	for pid in shared_ids:
		var rarity = FragmentLibrary.rarity_of(pid)
		
		# Epic: After player reached lv.6
		if rarity == "epic" and RunState.player_level <= 6:
			continue
		for el in all_elements:
			var frag = FragmentLibrary.shared(pid, el)
			if frag != null:
				out.append(frag)	
	# Core: After player defeated mini-boss
	if RunState.current_layer >= 8:
		out.append_array(FragmentLibrary.core_fragments())
	return out

static func _get_spell_pool() -> Array[SpellDefinition]:
	var out: Array[SpellDefinition] = []
	out.append_array(DemoSpellLibrary.build())
	out.append_array(StarterContent.reward_spells())
	return out

static func _get_equipment_pool() -> Array[EquipmentDefinition]:
	return StarterContent.all_equipment()

static func _get_consumable_pool() -> Array[ConsumableDefinition]:
	return StarterContent.all_consumables()

static func roll_treasure_reward() -> Dictionary:
	var roll = randf()
	if roll < 0.20:
		return {"type": RewardType.GOLD, "amount": 100}
	elif roll < 0.50:
		return _get_random_reward(RewardType.FRAGMENT)
	elif roll < 0.70:
		return _get_random_reward(RewardType.SPELL)
	elif roll < 0.80:
		return _get_random_reward(RewardType.EQUIPMENT)
	else:
		var r = _get_random_reward(RewardType.CONSUMABLE)
		r["amount"] = 2
		return r

static func _get_random_reward(type: RewardType, filter_value: String = "") -> Dictionary:
	var pool = []
	var filter_owned = not RunState.is_debug
	match type:
		RewardType.FRAGMENT:
			pool = _get_fragment_pool()
			pool = pool.filter(func(f: FragmentDefinition): return not RunState.owns_fragment(f.id))
		RewardType.SPELL:
			pool = _get_spell_pool()
			if filter_value != "":
				var target_element = _string_to_element(filter_value)
				pool = pool.filter(func(s: SpellDefinition): return s.primary_element() == target_element)
			if filter_owned:
				pool = pool.filter(func(s: SpellDefinition): return not RunState.owns_spell(s.id))
		RewardType.EQUIPMENT:
			pool = _get_equipment_pool()
			if filter_owned:
				pool = pool.filter(func(e: EquipmentDefinition): return not RunState.get_item(e.id))
		RewardType.CONSUMABLE:
			pool = _get_consumable_pool()
	if pool.is_empty():  # Fallback
		return {"type": RewardType.GOLD, "amount": 100}
	var res = pool.pick_random()
	return {"type": type, "resource": res, "amount": 1}

static func _string_to_element(s: String) -> int:
	match s.to_lower():
		"fire": return Elements.Element.FIRE
		"ice": return Elements.Element.ICE
		"earth": return Elements.Element.EARTH
		"wind": return Elements.Element.WIND
		"lightning": return Elements.Element.LIGHTNING
		"dark": return Elements.Element.DARK
		_: return Elements.Element.NONE

static func grant_reward(reward: Dictionary) -> bool:
	match reward["type"]:
		RewardType.GOLD:
			RunState.add_gold(reward["amount"])
			return true
		RewardType.FRAGMENT:
			var err = RunState.grant_fragment(reward["resource"])
			return err == ""
		RewardType.SPELL:
			return RunState.grant_spell(reward["resource"])
		RewardType.EQUIPMENT:
			return RunState.grant_equipment(reward["resource"])
		RewardType.CONSUMABLE:
			return RunState.grant_consumable(reward["resource"], reward.get("amount", 1))
	return false

static func get_reward_name(reward: Dictionary) -> String:
	var prefix = ""
	match reward["type"]:
		RewardType.FRAGMENT: prefix = "Fragment"
		RewardType.SPELL: prefix = "Spell"
		RewardType.EQUIPMENT: prefix = "Equipment"
		RewardType.CONSUMABLE: prefix = "Consumable"
		RewardType.GOLD: prefix = "Gold"
	if reward.has("resource") and "display_name" in reward["resource"]:
		return "%s: %s" % [prefix, reward["resource"].display_name]
	elif reward["type"] == RewardType.GOLD:
		return "Gold"
	return prefix
