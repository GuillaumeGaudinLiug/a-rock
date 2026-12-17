# GameData.gd (Autoload)
extends Node

var adversity : int
var partySize : int
var party: Array[CharacterInstance] = []
var inventory: Dictionary = {}   # ex: { "potion": 3, "elixir": 1 }
var xp_global: int = 0
var current_scene_path: String = ""
var story_flags: Dictionary = {}  # ex: { "boss_forest_defeated": true }
var chest_flags: Array[String] = []  # ex: { "Zone1_chest1" }
var cycle_number : int = 1
var save_slot: int = -1  # emplacement de la partie en cours ; -1 = jamais sauvegardée (nouvelle partie)


# Nouvelle partie : rien ne doit être hérité de la partie précédente.
# Toute nouvelle variable de partie ajoutée plus haut doit aussi être remise à zéro ici.
func reset() -> void:
	adversity = 0
	partySize = 0
	party.clear()
	inventory.clear()
	xp_global = 0
	current_scene_path = ""
	story_flags.clear()
	chest_flags.clear()
	cycle_number = 1
	save_slot = -1  # un emplacement libre sera pris à la 1re sauvegarde


func add_item(item: InventoryItem, quantity: int = 1) -> void:
	var key := item.resource_path
	inventory[key] = inventory.get(key, 0) + quantity


func remove_item(item: InventoryItem, quantity: int = 1) -> bool:
	var key := item.resource_path
	var current: int = inventory.get(key, 0)
	if current < quantity:
		return false
	current -= quantity
	if current <= 0:
		inventory.erase(key)
	else:
		inventory[key] = current
	return true


func get_item_count(item: InventoryItem) -> int:
	return inventory.get(item.resource_path, 0)
