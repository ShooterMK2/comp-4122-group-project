class_name StatGlyph
extends RefCounted
# Shared sword / shield / shoes / heart icons for tiles, terrain rows, and stat chips.

const ATK := "res://assets/icons/stats/stat_atk.png"
const DEF := "res://assets/icons/stats/stat_def.png"
const SPD := "res://assets/icons/stats/stat_spd.png"
const HP := "res://assets/icons/stats/stat_max_hp.png"
const SHIELD := "res://assets/icons/stats/stat_shield.png"


static func stat(index: int) -> Texture2D:
	match index:
		0:
			return IconLookup.load_tex(ATK)
		1:
			return IconLookup.load_tex(DEF)
		2:
			return IconLookup.load_tex(SPD)
	return null


static func heart() -> Texture2D:
	return IconLookup.load_tex(HP)


static func shield() -> Texture2D:
	return IconLookup.load_tex(SHIELD)


static func for_special(tile: int) -> Texture2D:
	if CastingBoardModel.is_heal(tile):
		return heart()
	return stat(CastingBoardModel.special_stat(tile))
