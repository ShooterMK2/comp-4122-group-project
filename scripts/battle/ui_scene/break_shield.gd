class_name BreakShield
extends Control
# One shield at the enemy card's bottom-right. Four pictures, not one icon per hit.
# Major (67% and up, still unbroken) uses the middle scratch.

enum Stage { FULL, SMALL, MIDDLE, BROKEN }

const MINOR_LIMIT := 0.34
const _PATHS: Array[String] = [
	"res://assets/icons/battle/break_full.png",
	"res://assets/icons/battle/break_small.png",
	"res://assets/icons/battle/break_middle.png",
	"res://assets/icons/battle/break_broken.png",
]

var _stage: Stage = Stage.FULL
var _textures: Array[Texture2D] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_textures.resize(_PATHS.size())
	for stage in _PATHS.size():
		var img := Image.new()
		if img.load(_PATHS[stage]) == OK:
			_textures[stage] = ImageTexture.create_from_image(img)


func show_combatant(c: CombatantState) -> void:
	if c == null or c.break_threshold <= 0:
		visible = false
		return
	visible = true
	if c.is_broken():
		_stage = Stage.BROKEN
	elif c.break_hits <= 0:
		_stage = Stage.FULL
	elif float(c.break_hits) / float(c.break_threshold) < MINOR_LIMIT:
		_stage = Stage.SMALL
	else:
		_stage = Stage.MIDDLE
	queue_redraw()


func _draw() -> void:
	if _stage < 0 or _stage >= _textures.size():
		return
	var tex := _textures[_stage]
	if tex == null or size.x < 1.0 or size.y < 1.0:
		return
	draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
