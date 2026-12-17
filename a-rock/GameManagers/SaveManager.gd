extends Node

const SAVE_DIR := "user://saves/"
const SAVE_PASSWORD := "4a94c9c5-fbf6-41eb-b1cf-b40515040fcb"


@export var use_encryption: bool = false


func save_game(slot: int) -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)

	var data := {
		"adversity": GameData.adversity,
		"party_size": GameData.partySize,
		"party": GameData.party.map(func(member): return member.to_dict()),
		"inventory": GameData.inventory,
		"xp_global": GameData.xp_global,
		"current_scene_path": GameData.current_scene_path,
		"story_flags": GameData.story_flags,
		"chest_flags": GameData.chest_flags,
		"cycle_number": GameData.cycle_number,
	}

	var path := SAVE_DIR + "slot_%d.save" % slot
	var file: FileAccess

	if use_encryption:
		file = FileAccess.open_encrypted_with_pass(path, FileAccess.WRITE, SAVE_PASSWORD)
	else:
		file = FileAccess.open(path, FileAccess.WRITE)

	file.store_string(JSON.stringify(data, "\t"))
	file.close()


func load_game(slot: int) -> bool:
	if not load_game_from_path(get_slot_path(slot)):
		return false
	GameData.save_slot = slot  # les prochaines sauvegardes iront dans ce même emplacement
	return true


func get_slot_path(slot: int) -> String:
	return SAVE_DIR + "slot_%d.save" % slot


# Premier numéro d'emplacement sans fichier (0, 1, 2…) : pour une nouvelle partie.
func find_free_slot() -> int:
	var slot := 0
	while FileAccess.file_exists(get_slot_path(slot)):
		slot += 1
	return slot


func delete_save(slot: int) -> bool:
	var path := get_slot_path(slot)
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(path) == OK


# Charge n'importe quel fichier de sauvegarde (slot joueur dans user://,
# ou sauvegarde de test versionnée dans res://debug/saves/) dans GameData.
func load_game_from_path(path: String) -> bool:
	var data := read_save_data(path)
	if data.is_empty():
		return false

	# Chargée par chemin (ex. sauvegarde de test) : emplacement inconnu, la prochaine
	# sauvegarde ira dans un emplacement libre au lieu d'écraser quoi que ce soit.
	GameData.save_slot = -1

	GameData.adversity = data["adversity"]
	GameData.partySize = data["party_size"]

	GameData.party = []
	for member_data in data["party"]:
		GameData.party.append(CharacterInstance.from_dict(member_data))

	GameData.inventory = data["inventory"]
	GameData.xp_global = data["xp_global"]
	GameData.current_scene_path = data["current_scene_path"]
	GameData.story_flags = data["story_flags"]
	GameData.chest_flags.assign(data["chest_flags"])
	GameData.cycle_number = data["cycle_number"]

	return true


# Lit le contenu brut d'une sauvegarde SANS l'appliquer à GameData
# (ex. aperçu de l'équipe dans l'écran de chargement). {} si illisible.
func read_save_data(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("Aucune sauvegarde trouvée : %s" % path)
		return {}

	var file: FileAccess
	if use_encryption:
		file = FileAccess.open_encrypted_with_pass(path, FileAccess.READ, SAVE_PASSWORD)
	else:
		file = FileAccess.open(path, FileAccess.READ)

	if file == null:
		push_warning("Sauvegarde corrompue ou modifiée : %s" % path)
		return {}

	var text := file.get_as_text()
	file.close()

	var data = JSON.parse_string(text)
	if not data is Dictionary:
		push_warning("Fichier de sauvegarde corrompu : %s" % path)
		return {}
	return data
