class_name EventDatabase
extends RefCounted

const EVENTS = {
	# Wood (None) / Snow
	"ABANDONED_CAMPFIRE": {
		"id": 0,
		"title": "Abandoned Campfire",
		"description": "You find a recently extinguished campfire. A scattered backpack lies nearby.",
		"terrains": ["None", "Snow"],
		"choices": [
			{"text": "Search the backpack (+60 Gold, -1 Morality)", "effects": [{"type": "gold", "value": 60}], "morality": -1},
			{"text": "Rest here (+20 HP)", "effects": [{"type": "hp", "value": 20}], "morality": 0},
			{"text": "Leave", "effects": [], "morality": 0}
		]
	},
	"LOST_TRAVELER": {
		"id": 1,
		"title": "Lost Traveler",
		"description": "A traveler is trapped in the snow. He begs for help.",
		"terrains": ["None", "Snow"],
		"choices": [
			{"text": "Help him (+50 XP, -15 HP, +1 Morality)", "effects": [{"type": "hp", "value": -15}, {"type": "xp", "value": 50}], "morality": 1},
			{"text": "Rob him (+50 Gold, -1 Morality)", "effects": [{"type": "gold", "value": 50}], "morality": -1},
			{"text": "Ignore him", "effects": [], "morality": 0}
		]
	},
	"FROZEN_MERCHANT": {
		"id": 2,
		"title": "Frozen Merchant",
		"description": "A merchant lies dead in the snow, clutching a locked chest.",
		"terrains": ["None", "Snow"],
		"choices": [
			{"text": "Bury him (+30 XP, +1 Morality)", "effects": [{"type": "xp", "value": 30}], "morality": 1},
			{"text": "Break the chest (+30 Gold, -1 Morality)", "effects": [{"type": "gold", "value": 30}], "morality": -1},
			{"text": "Leave", "effects": [], "morality": 0}
		]
	},

	# Forest
	"ANCIENT_ALTAR": {
		"id": 3,
		"title": "Ancient Elemental Altar",
		"description": "An altar of vines and stone holds three glowing orbs: red, blue, and green.",
		"terrains": ["Forest"],
		"choices": [
			{"text": "Touch the Red Orb (+Fire Spell, -10 HP)", "effects": [{"type": "hp", "value": -10}, {"type": "spell", "value": "fire"}], "morality": 0},
			{"text": "Touch the Blue Orb (+Ice Spell, -10 HP)", "effects": [{"type": "hp", "value": -10}, {"type": "spell", "value": "ice"}], "morality": 0},
			{"text": "Worship and Leave (+30 HP)", "effects": [{"type": "hp", "value": 30}], "morality": 0}
		]
	},
	"MYSTIC_SPRING": {
		"id": 4,
		"title": "Mystic Spring",
		"description": "You discover a spring glowing with soft light.",
		"terrains": ["Forest"],
		"choices": [
			{"text": "Drink (+20 HP)", "effects": [{"type": "hp", "value": 20}], "morality": 0},
			{"text": "Bathe (+Random Fragment)", "effects": [{"type": "fragment", "value": "random"}], "morality": 0},
			{"text": "Leave", "effects": [], "morality": 0}
		]
	},
	"LOST_FAIRY": {
		"id": 5,
		"title": "Lost Fairy",
		"description": "A small fairy is trapped in a spider web, glowing weakly.",
		"terrains": ["Forest"],
		"choices": [
			{"text": "Free it (+20 XP, +1 Morality)", "effects": [{"type": "xp", "value": 20}], "morality": 1},
			{"text": "Kill it (+Random Fragment, -1 Morality)", "effects": [{"type": "fragment", "value": "random"}], "morality": -1},
			{"text": "Leave", "effects": [], "morality": 0}
		]
	},

	# Desert
	"CARAVAN_WRECKAGE": {
		"id": 6,
		"title": "Desert Caravan Wreckage",
		"description": "A massive caravan wagon is buried under the sand, still loaded with supplies.",
		"terrains": ["Desert"],
		"choices": [
			{"text": "Dig (+100 Gold, -20 HP)", "effects": [{"type": "gold", "value": 100}, {"type": "hp", "value": -20}], "morality": 0},
			{"text": "Search for relics (+Random Fragment)", "effects": [{"type": "fragment", "value": "random"}], "morality": 0},
			{"text": "Leave", "effects": [], "morality": 0}
		]
	},
	"GHOST_SANDSTORM": {
		"id": 7,
		"title": "Ghost in the Sandstorm",
		"description": "A translucent ghost appears before you, seemingly with unfinished business.",
		"terrains": ["Desert"],
		"choices": [
			{"text": "Listen (+20 XP)", "effects": [{"type": "xp", "value": 20}], "morality": 0},
			{"text": "Attack (Enter Battle)", "effects": [{"type": "battle", "value": "elite"}], "morality": 0},
			{"text": "Give offerings (-20 Gold, +50 XP, +1 Morality)", "effects": [{"type": "gold", "value": -20}, {"type": "xp", "value": 50}], "morality": 1}
		]
	},
	"THIRSTY_REFUGEES": {
		"id": 8,
		"title": "Thirsty Refugees",
		"description": "A group of ragged refugees begs you for water.",
		"terrains": ["Desert"],
		"choices": [
			{"text": "Share water (-10 Gold, +1 Morality)", "effects": [{"type": "gold", "value": -10}], "morality": 1},
			{"text": "Rob them (+30 Gold, -1 Morality)", "effects": [{"type": "gold", "value": 30}], "morality": -1},
			{"text": "Ignore them", "effects": [], "morality": 0}
		]
	},

	# Volcano
	"LAVA_CHEST": {
		"id": 9,
		"title": "Chest in the Lava",
		"description": "A glittering chest floats in the middle of a lava pool.",
		"terrains": ["Volcano"],
		"choices": [
			{"text": "Use ice magic (-1 Ice Fragment, +100 Gold, +Random Spell)", "effects": [{"type": "gold", "value": 100}, {"type": "spell", "value": "random"}], "morality": 0},
			{"text": "Jump across (-30 HP, +100 Gold, +Random Spell)", "effects": [{"type": "hp", "value": -30}, {"type": "gold", "value": 100}, {"type": "spell", "value": "random"}], "morality": 0},
			{"text": "Leave", "effects": [], "morality": 0}
		]
	}
}

const SPEC_EVENTS = {
	"VILLAGER_VENGEANCE": {
		"id": 99,
		"title": "Villager Vengeance",
		"description": "A group of angry villagers ambushes you on the road. They remember what you did.",
		"is_special": true,
		"choices": [
			{"text": "Apologize (-50 Gold)", "effects": [{"type": "gold", "value": -50}], "morality": 0},
			{"text": "Fight (Enter Battle)", "effects": [{"type": "battle", "value": "normal"}], "morality": 0},
			{"text": "Run away (-20 HP)", "effects": [{"type": "hp", "value": -20}], "morality": 0}
		]
	}
}

static func get_random_event(terrain: String, seen_ids: Array[int] = []) -> Dictionary:
	var valid_keys: Array = []
	var unseen_keys: Array = []
	for key in EVENTS.keys():
		var event_terrains: Array = EVENTS[key]["terrains"]
		if terrain in event_terrains:
			valid_keys.append(key)
			if not EVENTS[key]["id"] in seen_ids:
				unseen_keys.append(key)
	if valid_keys.is_empty():
		return EVENTS["ABANDONED_CAMPFIRE"]
	# Try to select events not seen before
	var pool = unseen_keys if not unseen_keys.is_empty() else valid_keys
	var random_key = pool.pick_random()
	return EVENTS[random_key]

static func get_karma_event() -> Dictionary:
	return SPEC_EVENTS["VILLAGER_VENGEANCE"]


const STORY_EVENTS = {
	"INTRO": {
		"title": "The King's Plea",
		"description": "King: 'It is the end of days. That Inferno Being... The Lava Beast deep within the volcano will awaken at the next eruption. Everyone is in imminent danger!!\n
						We know that the Ancient Magic Gem can stand against it. But the Gem shattered during a disaster, scattering into fragments across the world.\n
						To restore it, you must find three artifacts: the Anchor Stone, the Focus Crystal, and the Sword of Dawn.\n
						You are our greatest mage. Please, gather the fragments and the artifacts. Our survival depends on you.'",
		"is_story": true,
		"choices": [{"text": "I will do it.", "effects": [], "morality": 0}]
	},
	"MINI_BOSS_BEFORE": {
		"title": "The Noble Knight's Test",
		"description": "A group of elite soldiers blocks your path, their weapons drawn. Leading them is a knight in gleaming crimson armor, the crest of the sun emblazoned on his shield.\n
						'Stop right there, mage,' the Noble Knight commands. 'Beyond this point lies the path to the volcanic wasteland. We cannot let just anyone pass. Prove your worth to the kingdom!'\n",
		"is_story": true,
		"choices": [{"text": "I have no time for this.", "effects": [], "morality": 0}]
	},
	"MINI_BOSS_AFTER": {
		"title": "A Worthy Ally",
		"description": "The Noble Knight drops his sword and kneels, breathing heavily. The soldiers behind him lower their weapons.\n
						'You truly are the mage the King spoke of...' he says, looking up at you. 'Please forgive our rudeness. Take this artifact. It was entrusted to us for safekeeping by the King. May it guide you to victory.'\n",
		"is_story": true,
		"choices": [{"text": "Accept the Artifact", "effects": [], "morality": 0}]
	},
	"FINAL_BOSS_GOOD": {
		"title": "The Volcano's Edge",
		"description": "You stand at the crater's edge. The three artifacts hover in the air, glowing with immense power. The fragments of the Gem resonate with them.\n
						With a flash of light, the Ancient Magic Gem is fully restored. Its warmth fills you with overwhelming strength.\n",
		"is_story": true,
		"choices": [{"text": "Restore the Gem and Face the Beast", "effects": [], "morality": 0}]
	},
	"FINAL_BOSS_BAD": {
		"title": "The Volcano's Edge",
		"description": "You stand at the crater's edge, but the artifacts you hold are incomplete. The Gem remains shattered.\n
						Without its full power, this battle will be a desperate struggle. But you have no choice.\n",
		"is_story": true,
		"choices": [{"text": "Face the Beast Anyway", "effects": [], "morality": 0}]
	},
	"ENDING": {
		"title": "The World is Saved",
		"description": "The Lava Beast lets out a final roar before collapsing into the crater. The volcano settles, and the skies clear.\n
						You have saved the world. As the sun rises, a new era of peace begins.\n",
		"is_story": true,
		"choices": [{"text": "Return as a Hero", "effects": [], "morality": 0}]
	}
}
