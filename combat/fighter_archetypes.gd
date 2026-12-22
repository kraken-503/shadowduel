extends RefCounted

## The player's selected weapon style is also the fighter archetype ID.
## These IDs intentionally match CombatSim's existing weapon values so LAN
## match setup remains compact and backward-compatible.

const KATANA := 0
const NAGINATA := 1
const DUAL_JITTE := 2
const UNARMED := 3
const NODACHI := 4

static func get_definition(style: int) -> Dictionary:
	match style:
		KATANA:
			return {
				"id": "katana_duelist",
				"hero_id": "musashi",
				"character_name": "Miyamoto Musashi",
				"class_name": "Katana Duelist",
				"weapon_name": "Uchigatana",
				"menu_label": "Musashi · Katana · Balanced",
				"description": "MIYAMOTO MUSASHI — Katana Duelist. Balanced reach and recovery, with decisive sword cuts. His original weapon-bearing animation set is used in combat.",
				"embedded_weapon": true
			}
		NAGINATA:
			return {
				"id": "naginata_vanguard",
				"hero_id": "hanzo",
				"character_name": "Hattori Hanzō",
				"class_name": "Naginata Vanguard",
				"weapon_name": "Naginata",
				"menu_label": "Hanzō · Naginata · Long Reach",
				"description": "HATTORI HANZŌ — Naginata Vanguard. Exceptional reach and powerful thrusts, balanced by slower recovery. His polearm remains part of the original hand-authored animation frames.",
				"embedded_weapon": true
			}
		DUAL_JITTE:
			return {
				"id": "dual_jitte_shinobi",
				"hero_id": "miko",
				"character_name": "Miko",
				"class_name": "Dual Jitte Shinobi",
				"weapon_name": "Dual Jitte",
				"menu_label": "Miko · Dual Jitte · Fast",
				"description": "MIKO — Dual Jitte Shinobi. Fast startup and quick recovery at close range. Two separate Jitte sprites attach to her authored primary and offhand sockets.",
				"embedded_weapon": false
			}
		NODACHI:
			return {
				"id": "nodachi_warlord",
				"hero_id": "nobunaga",
				"character_name": "Oda Nobunaga",
				"class_name": "Nodachi Warlord",
				"weapon_name": "Nodachi",
				"menu_label": "Nobunaga · Nodachi · Heavy",
				"description": "ODA NOBUNAGA — Nodachi Warlord. The heaviest weapon style: excellent reach and high impact, offset by the slowest startup and recovery. The original oversized blade and slash animation are built into his combat cels.",
				"embedded_weapon": true
			}
		UNARMED:
			return {
				"id": "unarmed_ascetic",
				"hero_id": "onmyoji",
				"character_name": "Onmyoji",
				"class_name": "Unarmed Ascetic",
				"weapon_name": "Unarmed",
				"menu_label": "Onmyoji · Unarmed · Close Range",
				"description": "ONMYOJI — Unarmed Ascetic. A close-range fighter using punches, kicks and fast recovery. No weapon sprites are rendered.",
				"embedded_weapon": false
			}
	return get_definition(KATANA)

static func get_hero_id(style: int) -> String:
	return String(get_definition(style).get("hero_id", "musashi"))

static func get_character_name(style: int) -> String:
	return String(get_definition(style).get("character_name", "Miyamoto Musashi"))

static func get_class_name(style: int) -> String:
	return String(get_definition(style).get("class_name", "Katana Duelist"))

static func get_menu_label(style: int) -> String:
	return String(get_definition(style).get("menu_label", "Musashi · Katana · Balanced"))

static func get_description(style: int) -> String:
	return String(get_definition(style).get("description", "Choose a fighter archetype."))

static func uses_embedded_weapon(style: int) -> bool:
	return bool(get_definition(style).get("embedded_weapon", false))

static func get_all_styles() -> Array[int]:
	return [KATANA, NAGINATA, NODACHI, DUAL_JITTE, UNARMED]
