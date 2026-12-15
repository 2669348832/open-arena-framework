class_name CharacterData
extends RefCounted

## Lightweight loader for CharacterData v0.1 packages.
##
## The Python validator in tools/validate_characters.py is the schema authority.
## This loader intentionally reads only the fields the grey-box combat spike needs.

const CHARACTER_DIR := "res://content/characters"


static func load_character(character_id: String) -> Dictionary:
	var path := "%s/%s/character.json" % [CHARACTER_DIR, character_id]
	if not FileAccess.file_exists(path):
		push_error("Character package not found: %s" % path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Character package is not valid JSON: %s" % path)
		return {}
	return parsed as Dictionary


static func get_max_health(character: Dictionary) -> float:
	var stats: Dictionary = character.get("stats", {})
	return float(stats.get("max_health", 100.0))


static func get_height(character: Dictionary) -> float:
	var stats: Dictionary = character.get("stats", {})
	var height := float(stats.get("height", 1.8))
	return height if height > 0.0 else 1.8


static func get_max_stamina(character: Dictionary) -> float:
	var stats: Dictionary = character.get("stats", {})
	return maxf(float(stats.get("max_stamina", 6.0)), 0.0)


static func get_stamina_regen(character: Dictionary) -> float:
	var stats: Dictionary = character.get("stats", {})
	return maxf(float(stats.get("stamina_regen", 1.0)), 0.0)


static func get_jump_height(character: Dictionary) -> float:
	var stats: Dictionary = character.get("stats", {})
	var height := get_height(character)
	var jump_height := float(stats.get("jump_height", height * 0.5))
	return jump_height if jump_height > 0.0 else height * 0.5


static func get_dodge_distance(character: Dictionary) -> float:
	var stats: Dictionary = character.get("stats", {})
	return maxf(float(stats.get("dodge_distance", 0.5)), 0.0)


static func get_basic_attack(character: Dictionary) -> Dictionary:
	return get_skill_binding(character, 1)


## Returns {"skill": ..., "module": ...} for a skill slot, or {} when the slot
## or its module is missing. This is intentionally shallow: params stay
## free-form and each module kind interprets its own keys in game/main.gd.
static func get_skill_binding(character: Dictionary, slot: int) -> Dictionary:
	var skills: Array = character.get("skills", [])
	var modules: Dictionary = character.get("modules", {})
	for skill_value in skills:
		if typeof(skill_value) != TYPE_DICTIONARY:
			continue
		var skill: Dictionary = skill_value
		if int(skill.get("slot", 0)) != slot:
			continue
		var module_id := str(skill.get("module", ""))
		for category in ["attack", "defense", "passive"]:
			var module_list: Array = modules.get(category, [])
			for module_value in module_list:
				if typeof(module_value) != TYPE_DICTIONARY:
					continue
				var module: Dictionary = module_value
				if str(module.get("id", "")) == module_id:
					return {"skill": skill, "module": module}
	return {}


static func get_passive(character: Dictionary) -> Dictionary:
	var modules: Dictionary = character.get("modules", {})
	var passive_list_value: Variant = modules.get("passive", [])
	if not (passive_list_value is Array):
		return {}
	var passive_list: Array = passive_list_value
	if passive_list.is_empty() or typeof(passive_list[0]) != TYPE_DICTIONARY:
		return {}
	return passive_list[0] as Dictionary
