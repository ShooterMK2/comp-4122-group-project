# Returns every currently valid match, ordered by largest pattern first.
# Supports all 4 rotations of each spell pattern (orientation-independent).
static func find_matches(board: CastingBoardModel,
		spells: Array[SpellDefinition]) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	var sorted := spells.duplicate()
	sorted.sort_custom(func(a, b): return a.pattern.cells.size() > b.pattern.cells.size())
	for spell: SpellDefinition in sorted:
		for rot in _rotations(spell.pattern.cells):
			for y in board.size.y:
				for x in board.size.x:
					var hit := _try_at(board, spell, rot, Vector2i(x, y))
					if not hit.is_empty():
						matches.append(hit)
	return matches


# Kept for preview/debug callers.
static func find_first_match(board: CastingBoardModel, spells: Array[SpellDefinition]) -> Dictionary:
	var matches := find_matches(board, spells)
	return matches[0] if not matches.is_empty() else {}


# Validates a player-selected cell set against every spell and rotation.
static func match_selection(board: CastingBoardModel, cells: Array[Vector2i],
		spells: Array[SpellDefinition]) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	if cells.is_empty():
		return matches
	var norm: Array[Vector2i] = cells.duplicate()
	_normalize(norm)
	for spell: SpellDefinition in spells:
		if spell.pattern == null:
			continue
		for rot in _rotations(spell.pattern.cells):
			if _same_shape(norm, rot):
				var elems: Array[int] = []
				var special_tiles: Array[int] = []
				var valid := true
				for p in cells:
					if not board.in_bounds(p) or board.is_empty(p) or board.is_locked(p):
						valid = false
						break
					elems.append(board.get_tile(p))
					var special := board.special_tile_at(p)
					if special != CastingBoardModel.EMPTY:
						special_tiles.append(special)
				if valid and _meets_requirements(spell, elems):
					matches.append({"spell": spell, "cells": cells.duplicate(),
						"elements": elems, "special_tiles": special_tiles})
				break
	return matches


# Outer array untyped: Godot has no nested typed collections.
static func _rotations(cells: Array[Vector2i]) -> Array:
	var out: Array = []
	var current: Array[Vector2i] = cells.duplicate()
	_normalize(current)
	for i in 4:
		out.append(current.duplicate())
		var next: Array[Vector2i] = []
		for c in current:
			next.append(Vector2i(-c.y, c.x))
		_normalize(next)
		current = next
	return out


static func _normalize(cells: Array[Vector2i]) -> void:
	var minx := 9999
	var miny := 9999
	for c in cells:
		minx = mini(minx, c.x)
		miny = mini(miny, c.y)
	for i in cells.size():
		cells[i] = cells[i] - Vector2i(minx, miny)


static func _same_shape(a: Array[Vector2i], b: Array[Vector2i]) -> bool:
	if a.size() != b.size():
		return false
	var set_a := {}
	for c in a:
		set_a[c] = true
	for c in b:
		if not set_a.has(c):
			return false
	return true


static func _try_at(board: CastingBoardModel, spell: SpellDefinition,
		rotated_cells: Array[Vector2i], anchor: Vector2i) -> Dictionary:
	var cells: Array[Vector2i] = []
	var elems: Array[int] = []
	var special_tiles: Array[int] = []
	for c in rotated_cells:
		var p := anchor + c
		if not board.in_bounds(p) or board.is_empty(p) or board.is_locked(p):
			return {}
		cells.append(p)
		elems.append(board.get_tile(p))
		var special := board.special_tile_at(p)
		if special != CastingBoardModel.EMPTY:
			special_tiles.append(special)
	if not _meets_requirements(spell, elems):
		return {}
	return {"spell": spell, "cells": cells, "elements": elems,
		"special_tiles": special_tiles}


static func _meets_requirements(spell: SpellDefinition, elems: Array[int]) -> bool:
	var wild := elems.count(Elements.Element.UNIVERSAL)
	var wild_needed := 0
	for req in spell.requirements:
		wild_needed += maxi(0, req.min_count - elems.count(req.element))
	return wild_needed <= wild