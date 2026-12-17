# load_game_scene.gd
extends PixelUIRoot
# Hérite de PixelUIRoot : l'écran est construit en pixels source et agrandi x2.
#
# Navigation : liste des slots -> (valider un slot) menu d'actions Load / Delete / Cancel
#              -> (Delete) double confirmation.

const SAVE_DIR := "user://saves/"
const TITLE_SCREEN := "res://MainScenes/TitleScreen.tscn"
const PREVIEW_DIM_COLOR := Color("#a3aed6")

@onready var slots_container: VBoxContainer = %SlotsContainer
@onready var empty_label: Label = %EmptyLabel
@onready var back_button: Button = %BackButton
@onready var preview_list: VBoxContainer = %PreviewList

@onready var actions_overlay: ColorRect = %ActionsOverlay
@onready var actions_label: Label = %ActionsLabel
@onready var load_slot_button: Button = %LoadSlotButton
@onready var delete_slot_button: Button = %DeleteSlotButton
@onready var cancel_actions_button: Button = %CancelActionsButton

@onready var confirm_overlay: ColorRect = %ConfirmOverlay
@onready var confirm_label: Label = %ConfirmLabel
@onready var cancel_delete_button: Button = %CancelDeleteButton
@onready var confirm_delete_button: Button = %ConfirmDeleteButton

var _slot_data: Dictionary = {}     # numéro de slot -> contenu brut de la sauvegarde
var _slot_buttons: Dictionary = {}  # numéro de slot -> son Button
var _selected_slot: int = -1        # slot validé, sur lequel portent Load / Delete
var _confirm_step: int = 0          # suppression : 0 = 1re validation, 1 = 2e validation


func _ready() -> void:
	super._ready()
	back_button.pressed.connect(_on_back_button_pressed)

	load_slot_button.pressed.connect(_on_load_slot_button_pressed)
	delete_slot_button.pressed.connect(_on_delete_slot_button_pressed)
	cancel_actions_button.pressed.connect(_close_actions)
	_trap_focus([load_slot_button, delete_slot_button, cancel_actions_button], true)

	cancel_delete_button.pressed.connect(_close_delete_confirm)
	confirm_delete_button.pressed.connect(_on_confirm_delete_button_pressed)
	_trap_focus([cancel_delete_button, confirm_delete_button], false)

	_populate_slots()
	_refresh_after_slots_change()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("cancel"):
		return
	get_viewport().set_input_as_handled()
	# Échap / X recule d'un niveau : confirmation -> actions -> liste -> écran titre.
	if confirm_overlay.visible:
		_close_delete_confirm()
	elif actions_overlay.visible:
		_close_actions()
	else:
		_on_back_button_pressed()


# --- Liste des emplacements ---------------------------------------------------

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
	_slot_data[slot_number] = SaveManager.read_save_data(SaveManager.get_slot_path(slot_number))

	var button := Button.new()  # hérite du thème de l'écran : pas de style à définir ici
	button.text = "Slot %d" % slot_number
	button.pressed.connect(func(): _open_actions(slot_number))
	# Le curseur (focus clavier) ou la souris sur un slot -> aperçu de son équipe.
	button.focus_entered.connect(func(): _show_preview(slot_number))
	button.mouse_entered.connect(func(): _show_preview(slot_number))
	slots_container.add_child(button)
	_slot_buttons[slot_number] = button


# Met l'écran en cohérence avec les slots restants (au démarrage et après une suppression).
func _refresh_after_slots_change() -> void:
	var has_slots := not _slot_buttons.is_empty()
	empty_label.visible = not has_slots
	preview_list.get_parent().visible = has_slots  # pas d'aperçu sans sauvegarde

	# Focus clavier / manette : premier emplacement, sinon Back.
	if has_slots:
		_focus_slot(_slot_buttons.keys().min())
	else:
		back_button.grab_focus()


func _focus_slot(slot_number: int) -> void:
	if _slot_buttons.has(slot_number):
		(_slot_buttons[slot_number] as Button).grab_focus()


# --- Aperçu de l'équipe ---------------------------------------------------------

func _show_preview(slot_number: int) -> void:
	for child in preview_list.get_children():
		child.queue_free()

	var data: Dictionary = _slot_data.get(slot_number, {})
	if data.is_empty():
		var error_label := Label.new()
		error_label.text = "Unreadable save"
		preview_list.add_child(error_label)
		return

	for member_data in data.get("party", []):
		preview_list.add_child(_build_member_row(member_data))


# Une ligne d'aperçu : sprite de la classe + nom + classe et niveau.
func _build_member_row(member_data: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)

	var character_class: CharacterClass = null
	if member_data.get("character_class", "") != "":
		character_class = load(member_data["character_class"])

	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(32, 24)  # largeur fixe : noms alignés même si les sprites diffèrent
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	if character_class != null and character_class.idle_sprite_frame != null:
		var frames := character_class.idle_sprite_frame
		# Les SpriteFrames des classes n'ont qu'une animation "default" : on prend
		# "idle" si elle existe un jour, sinon la première disponible.
		var anim: StringName = &"idle" if frames.has_animation(&"idle") else frames.get_animation_names()[0]
		portrait.texture = frames.get_frame_texture(anim, 0)
	row.add_child(portrait)

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(info)

	var name_label := Label.new()
	name_label.text = member_data.get("character_name", "?")
	info.add_child(name_label)

	var class_label := Label.new()
	var class_display := character_class.class_name_display if character_class != null else "?"
	class_label.text = "%s  Lv %d" % [class_display, member_data.get("class_level", 0)]
	class_label.add_theme_color_override("font_color", PREVIEW_DIM_COLOR)
	info.add_child(class_label)

	return row


# --- Menu d'actions d'un slot : Load / Delete / Cancel ----------------------------

func _open_actions(slot_number: int) -> void:
	_selected_slot = slot_number
	actions_label.text = "Slot %d" % slot_number
	actions_overlay.show()
	load_slot_button.grab_focus()


func _close_actions() -> void:
	actions_overlay.hide()
	_focus_slot(_selected_slot)  # on revient sur le slot d'où l'on venait


func _on_load_slot_button_pressed() -> void:
	if not SaveManager.load_game(_selected_slot):
		push_warning("Impossible de charger le slot %d." % _selected_slot)
		return

	var scene_to_load := GameData.current_scene_path
	if scene_to_load == "":
		push_warning("current_scene_path vide dans la sauvegarde, impossible de charger.")
		return

	GameManager.goto_scene(scene_to_load)


# --- Suppression avec double validation -----------------------------------------

func _on_delete_slot_button_pressed() -> void:
	actions_overlay.hide()
	_confirm_step = 0
	confirm_label.text = "Delete Slot %d ?" % _selected_slot
	confirm_delete_button.text = "Delete"
	confirm_overlay.show()
	cancel_delete_button.grab_focus()  # par défaut sur Cancel : un Entrée en trop ne supprime rien


func _on_confirm_delete_button_pressed() -> void:
	if _confirm_step == 0:
		# 1re validation : on demande une confirmation explicite.
		_confirm_step = 1
		confirm_label.text = "Slot %d will be lost forever." % _selected_slot
		confirm_delete_button.text = "Confirm"
		cancel_delete_button.grab_focus()
		return

	# 2e validation : suppression réelle.
	var deleted_slot := _selected_slot
	if not SaveManager.delete_save(deleted_slot):
		push_warning("Impossible de supprimer le slot %d." % deleted_slot)
		_close_delete_confirm()
		return

	_slot_data.erase(deleted_slot)
	(_slot_buttons[deleted_slot] as Button).queue_free()
	_slot_buttons.erase(deleted_slot)
	for child in preview_list.get_children():
		child.queue_free()

	confirm_overlay.hide()
	_selected_slot = -1
	_refresh_after_slots_change()


func _close_delete_confirm() -> void:
	confirm_overlay.hide()
	_focus_slot(_selected_slot)


# Tant qu'une fenêtre est ouverte, les flèches ne doivent pas sortir vers les boutons
# derrière : on relie les boutons entre eux en boucle (focus_neighbor_*).
func _trap_focus(buttons: Array[Button], vertical: bool) -> void:
	for i in buttons.size():
		var button := buttons[i]
		var next_path := buttons[(i + 1) % buttons.size()].get_path()
		var previous_path := buttons[(i - 1 + buttons.size()) % buttons.size()].get_path()
		var self_path := button.get_path()
		if vertical:
			button.focus_neighbor_top = previous_path
			button.focus_neighbor_bottom = next_path
			button.focus_neighbor_left = self_path
			button.focus_neighbor_right = self_path
		else:
			button.focus_neighbor_left = previous_path
			button.focus_neighbor_right = next_path
			button.focus_neighbor_top = self_path
			button.focus_neighbor_bottom = self_path
		button.focus_next = next_path
		button.focus_previous = previous_path


# --- Navigation ---------------------------------------------------------------------

func _on_back_button_pressed() -> void:
	GameManager.goto_scene(TITLE_SCREEN, GameManager.GameState.TITLESCREEN)
