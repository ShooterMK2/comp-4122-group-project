class_name StatusVisuals
extends RefCounted
# Sprite tint per status. TINTS stays empty until a status needs one.

const TINTS := {
}

static func tint_for(statuses: Dictionary) -> Color:
	var tint := Color.WHITE
	for s in statuses.keys():
		if int(statuses[s]) > 0 and TINTS.has(s):
			tint *= TINTS[s]
	return tint