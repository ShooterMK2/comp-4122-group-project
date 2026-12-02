class_name StatusDisplay
extends RefCounted
# Turns a CombatantState into a flat list of chip entries (status stacks, shield, stat buffs).
# Entry: {key, icon, letter, color, count, tooltip}

const COLORS := {
	"burn": Color(0.95, 0.4, 0.15),
	"chill": Color(0.5, 0.8, 1.0),
	"freeze": Color(0.75, 0.92, 1.0),
	"decay": Color(0.55, 0.4, 0.65),
	"corruption": Color(0.5, 0.2, 0.6),
	"tailwind": Color(0.6, 0.95, 0.7),
	"conductive": Color(0.85, 0.6, 1.0),
	"break": Color(1.0, 0.8, 0.2),
	"shield": Color(0.6, 0.7, 0.9),
	"buff": Color(0.5, 0.9, 0.5),
	"debuff": Color(0.95, 0.5, 0.5),
	"poison": Color(0.45, 0.85, 0.35),
	"shock": Color(0.95, 0.9, 0.35),
	"weaken": Color(0.7, 0.55, 0.4),
	"slow": Color(0.55, 0.7, 0.85),
	"expose": Color(0.95, 0.55, 0.7),
	"scorch": Color(1.0, 0.45, 0.1),
}
const STAT_NAMES := ["ATK", "DEF", "SPD"]

static func entries(c: CombatantState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in c.statuses.keys():
		var n: int = c.statuses[s]
		if n <= 0:
			continue
		# Break is the shield icon on the enemy card, not a chip in this row.
		if s == StatusTypes.Status.BREAK:
			continue
		var nm := StatusTypes.status_name(s)
		var key := nm.to_snake_case()
		out.append(_entry("s_" + key, key, nm.substr(0, 2), n))
	for a in c.ailments.keys():
		var turns: int = c.ailments[a]
		if turns <= 0:
			continue
		var an := AilmentTypes.ailment_name(a)
		var akey := an.to_snake_case()
		# Corner number is turns left. Status numbers above are stacks.
		out.append(_entry("a_" + akey, akey, an.substr(0, 2), turns))
	if c.shield > 0:
		var shield_entry := _entry("shield", "shield", "Sh", c.shield)
		shield_entry["icon"] = BattleIcons.effect("shield")
		out.append(shield_entry)
	for i in STAT_NAMES.size():
		if c.stat_stack_count(i, true) > 0:
			var up := c.stat_stack_turns(i, true)
			out.append(_stat_entry(i, int(up[0]) if not up.is_empty() else 1, true, up))
		if c.stat_stack_count(i, false) > 0:
			var down := c.stat_stack_turns(i, false)
			out.append(_stat_entry(i, int(down[0]) if not down.is_empty() else 1, false, down))
	return out

static func _stat_entry(stat: int, stacks: int, is_buff: bool, turns: Array) -> Dictionary:
	# Color key only. The chip uses atk/def/spd up-down art, so skip the
	# missing buff.png / debuff.png lookup.
	var entry := _entry("stat_%d_%s" % [stat, "up" if is_buff else "down"],
			"buff" if is_buff else "debuff",
			STAT_NAMES[stat].substr(0, 1) + ("+" if is_buff else "-"), stacks, false)
	entry["icon"] = BattleIcons.stat_mark(stat, is_buff)
	entry["letter"] = ""
	var sign := "+" if is_buff else "-"
	entry["tooltip"] = "%s %s60%% for %s" % [STAT_NAMES[stat], sign, _turns(turns)]
	return entry

static func _turns(turns: Array) -> String:
	var parts: Array[String] = []
	for t in turns:
		parts.append("%dt" % int(t))
	return ", ".join(parts)

static func _entry(key: String, icon_key: String, letter: String, count: int,
		load_icon: bool = true) -> Dictionary:
	var icon: Texture2D = null
	if load_icon:
		icon = AssetLookup.status_icon(icon_key)
		if icon == null:
			icon = BattleIcons.effect(icon_key)
	return {
		"key": key,
		"icon": icon,
		"letter": "" if icon != null else letter,
		"color": COLORS.get(icon_key, Color(0.8, 0.8, 0.8)),
		"count": count,
	}