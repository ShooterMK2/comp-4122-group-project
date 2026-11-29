class_name TerrainRitual
extends RefCounted
# Mid-battle terrain mutation for Inferno Being.

const TIERS: Array[float] = [
	BattleConfig.TERRAIN_MULT_LOW,
	BattleConfig.TERRAIN_MULT_MEDIUM,
	BattleConfig.TERRAIN_MULT_HIGH,
]
const COMBAT_ELEMENTS: Array[int] = [
	Elements.Element.FIRE, Elements.Element.ICE, Elements.Element.EARTH,
	Elements.Element.WIND, Elements.Element.LIGHTNING, Elements.Element.DARK,
]

static func mutate(terrain: TerrainDefinition) -> void:
	if terrain == null:
		return
	# Ensure we can edit a duplicate-friendly array.
	var mods: Array[Dictionary] = []
	for m in terrain.modifiers:
		mods.append(m.duplicate())
	if mods.is_empty():
		mods.append(_atk_mod(Elements.Element.FIRE, BattleConfig.TERRAIN_MULT_MEDIUM))
		mods.append(_atk_mod(Elements.Element.WIND, BattleConfig.TERRAIN_MULT_LOW))
		mods.append(_atk_mod(Elements.Element.ICE, -BattleConfig.TERRAIN_MULT_LOW))
	var indices: Array[int] = []
	for i in mods.size():
		indices.append(i)
	indices.shuffle()
	var change_n := mini(2, indices.size())
	for n in change_n:
		_transform_mod(mods, indices[n])
	_enforce_invariants(mods)
	terrain.modifiers = mods
	terrain.display_name = "%s · %s (shifted)" % [
		terrain.primary_id if not terrain.primary_id.is_empty() else "Terrain",
		terrain.secondary_id if not terrain.secondary_id.is_empty() else "Ritual",
	]

static func _transform_mod(mods: Array[Dictionary], index: int) -> void:
	var m: Dictionary = mods[index]
	var roll := randi() % 3
	match roll:
		0: # flip sign
			m["delta"] = -float(m["delta"])
		1: # retier magnitude, keep sign
			var sign_v := 1.0 if float(m["delta"]) >= 0.0 else -1.0
			m["delta"] = sign_v * TIERS[randi() % TIERS.size()]
		2: # retarget element for ATK mods, else retier
			if int(m.get("stat", 0)) == TerrainDefinition.Stat.ATTACK:
				m["element"] = COMBAT_ELEMENTS[randi() % COMBAT_ELEMENTS.size()]
			else:
				var sign_v2 := 1.0 if float(m["delta"]) >= 0.0 else -1.0
				m["delta"] = sign_v2 * TIERS[randi() % TIERS.size()]
	mods[index] = m

static func _enforce_invariants(mods: Array[Dictionary]) -> void:
	# No overlapping +/- ATK on same element.
	var by_elem: Dictionary = {}
	for i in mods.size():
		var m: Dictionary = mods[i]
		if int(m.get("stat", -1)) != TerrainDefinition.Stat.ATTACK:
			continue
		var el := int(m.get("element", Elements.Element.NONE))
		if by_elem.has(el):
			# Keep the stronger absolute delta.
			var j: int = by_elem[el]
			if absf(float(mods[j]["delta"])) >= absf(float(m["delta"])):
				mods[i] = mods[j].duplicate()
				mods[i]["delta"] = 0.0  # mark remove
			else:
				mods[j]["delta"] = 0.0
				by_elem[el] = i
		else:
			by_elem[el] = i
	var cleaned: Array[Dictionary] = []
	for m2 in mods:
		if not is_zero_approx(float(m2.get("delta", 0.0))):
			cleaned.append(m2)
	mods.clear()
	mods.append_array(cleaned)

	var buffs := _count_buffs(mods)
	var debuffs := _count_debuffs(mods)
	while buffs < 2:
		mods.append(_atk_mod(COMBAT_ELEMENTS[randi() % COMBAT_ELEMENTS.size()],
				TIERS[randi() % TIERS.size()]))
		_strip_atk_overlap(mods)
		buffs = _count_buffs(mods)
		debuffs = _count_debuffs(mods)
	while debuffs < 1:
		mods.append(_atk_mod(COMBAT_ELEMENTS[randi() % COMBAT_ELEMENTS.size()],
				-TIERS[randi() % TIERS.size()]))
		_strip_atk_overlap(mods)
		buffs = _count_buffs(mods)
		debuffs = _count_debuffs(mods)
	while buffs <= debuffs:
		mods.append(_atk_mod(COMBAT_ELEMENTS[randi() % COMBAT_ELEMENTS.size()],
				TIERS[randi() % TIERS.size()]))
		_strip_atk_overlap(mods)
		buffs = _count_buffs(mods)
		debuffs = _count_debuffs(mods)

static func _strip_atk_overlap(mods: Array[Dictionary]) -> void:
	var seen: Dictionary = {}
	var out: Array[Dictionary] = []
	for m in mods:
		if int(m.get("stat", -1)) != TerrainDefinition.Stat.ATTACK:
			out.append(m)
			continue
		var el := int(m.get("element", Elements.Element.NONE))
		if seen.has(el):
			continue
		seen[el] = true
		out.append(m)
	mods.clear()
	mods.append_array(out)

static func _count_buffs(mods: Array[Dictionary]) -> int:
	var n := 0
	for m in mods:
		if float(m.get("delta", 0.0)) > 0.0:
			n += 1
	return n

static func _count_debuffs(mods: Array[Dictionary]) -> int:
	var n := 0
	for m in mods:
		if float(m.get("delta", 0.0)) < 0.0:
			n += 1
	return n

static func _atk_mod(element: int, delta: float) -> Dictionary:
	return {
		"element": element,
		"stat": TerrainDefinition.Stat.ATTACK,
		"delta": delta,
		"player_only": true,
	}
