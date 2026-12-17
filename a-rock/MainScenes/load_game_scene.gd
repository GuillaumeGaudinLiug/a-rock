# load_game_scene.gd
extends PixelUIRoot
# Hérite de PixelUIRoot : l'écran est construit en pixels source et agrandi x2.

const SAVE_DIR := "user://saves/"
const TITLE_SCREEN := "res://MainScenes/TitleScreen.tscn"

@onready var slots_container: VBoxContainer = %SlotsContainer
@onready var empty_label: Label = %EmptyLabel
@onready var back_button: Button = %BackButton


func _ready() -> void:
	super._ready()
	back_button.pressed.connect(_on_back_button_pressed)
	_populate_slots()

	# Focus clavier / manette : premier emplacement, sinon le bouton Retour.
	if slots_container.get_child_count() > 0:
		(slots_container.get_child(0) as Button).grab_focus()
	else:
		empty_label.show()
		back_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cancel"):
		_on_back_button_pressed()


func _populate_slots() -> void:
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		return

	# Les fichiers ne sont pas listés dans un ordre garanti : on trie les numéros.
	var slot_numbers: Array[int] = []
	for file_name in DirAccess.get_files_at(SAVE_DIR):
		if file_name.ends_with(".save"):
			slot_numbers.append(file_name.trim_prefix("slot_").trim_suffix(".save").to_int())
	slot_numbers.sort()

	for slot_number in slot_numbers:
		_add_slot_button(slot_number)


func _add_slot_button(slot_number: int) -> void:
	var button := Button.new()  # hérite du thème de l'écran : pas de style à définir ici
	button.text = "Emplacement %d" % slot_number
	button.pressed.connect(func(): _on_slot_selected(slot_number))
	slots_container.add_child(button)


func _on_slot_selected(slot_number: int) -> void:
	if not SaveManager.load_game(slot_number):
		push_warning("Impossible de charger le slot %d." % slot_number)
		return

	var scene_to_load := GameData.current_scene_path
	if scene_to_load == "":
		push_warning("current_scene_path vide dans la sauvegarde, impossible de charger.")
		return

	GameManager.goto_scene(scene_to_load)


func _on_back_button_pressed() -> void:
	GameManager.goto_scene(TITLE_SCREEN, GameManager.GameState.TITLESCREEN)
