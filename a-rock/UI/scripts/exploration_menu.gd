# exploration_menu.gd
extends CanvasLayer
# Menu ouvert en exploration. Deux parties :
#  - MainPage (PixelUIRoot, thème pixel) : équipe, commandes, infos ;
#  - Root : les sous-panneaux (Status, Skills…), pas encore restylés, en positions absolues.
#
# Navigation : commandes -> (Row) choix d'un personnage pour changer son rang
#              -> (Quit) confirmation. Échap recule d'un niveau.

signal close_requested

const PARTY_CARD_SCENE := preload("res://UI/scenes/PartyCardMembers.tscn")
const TITLE_SCREEN := "res://MainScenes/TitleScreen.tscn"

# Ligne d'aide affichée sous l'équipe pour la commande sous le curseur.
const COMMAND_HELP := {
	"StatusButton": "Spend XP on class level and stats.",
	"SkillsButton": "Use skills outside of combat.",
	"WeaponsButton": "Equip and improve weapons.",
	"InventoryButton": "Check and use your items.",
	"RowButton": "Move a character to the front or back row.",
	"EndDayButton": "Go back to the prison (costs half your XP).",
	"QuitButton": "Return to the title screen.",
}
const ROW_MODE_HELP := "Enter / Left / Right: change row    Esc: done"

# --- Page principale ---
@onready var main_page: Control = $MainPage
@onready var party_list: VBoxContainer = %PartyList
@onready var hint_label: Label = %HintLabel
@onready var commands: VBoxContainer = %Commands
@onready var status_button: Button = %StatusButton
@onready var skills_button: Button = %SkillsButton
@onready var weapons_button: Button = %WeaponsButton
@onready var inventory_button: Button = %InventoryButton
@onready var row_button: Button = %RowButton
@onready var end_day_button: Button = %EndDayButton
@onready var quit_button: Button = %QuitButton
@onready var location_label: Label = %LocationLabel
@onready var xp_label: Label = %XPLabel
@onready var cycle_label: Label = %CycleLabel
@onready var quit_overlay: ColorRect = %QuitOverlay
@onready var cancel_quit_button: Button = %CancelQuitButton
@onready var confirm_quit_button: Button = %ConfirmQuitButton

# --- Sous-panneaux (MenuSubPanel : refresh, grab_initial_focus, handle_cancel) ---
@onready var level_stats_panel: MenuSubPanel = $StatusPanel
@onready var weapons_panel: MenuSubPanel = $WeaponsPanel
@onready var skills_panel: MenuSubPanel = $SkillsPanel
@onready var inventory_panel: MenuSubPanel = $InventoryPanel
@onready var return_to_prison_panel: MenuSubPanel = $EndDayPanel
@onready var sub_panels: Array[MenuSubPanel] = [level_stats_panel, weapons_panel, skills_panel, inventory_panel, return_to_prison_panel]

var _row_mode := false
var _cards: Array[PartyCardMembers] = []
var _last_command: Button  # commande qui a ouvert le sous-panneau : le curseur y revient
var _current_panel: MenuSubPanel  # sous-panneau ouvert (null = page principale)


func _ready() -> void:
	status_button.pressed.connect(func(): _show_panel(level_stats_panel, status_button))
	skills_button.pressed.connect(func(): _show_panel(skills_panel, skills_button))
	weapons_button.pressed.connect(func(): _show_panel(weapons_panel, weapons_button))
	inventory_button.pressed.connect(func(): _show_panel(inventory_panel, inventory_button))
	row_button.pressed.connect(_enter_row_mode)
	end_day_button.pressed.connect(func(): _show_panel(return_to_prison_panel, end_day_button))
	quit_button.pressed.connect(_open_quit_confirm)

	for button: Button in commands.get_children():
		button.focus_entered.connect(func(): hint_label.text = COMMAND_HELP.get(button.name, ""))
		button.mouse_entered.connect(func(): if not _row_mode and _current_panel == null and not quit_overlay.visible: button.grab_focus())
	_link_vertical_loop(commands.get_children())

	cancel_quit_button.pressed.connect(_close_quit_confirm)
	confirm_quit_button.pressed.connect(_on_confirm_quit_button_pressed)
	cancel_quit_button.focus_neighbor_left = confirm_quit_button.get_path()
	confirm_quit_button.focus_neighbor_right = cancel_quit_button.get_path()
	for button in [cancel_quit_button, confirm_quit_button]:
		button.focus_neighbor_top = button.get_path()
		button.focus_neighbor_bottom = button.get_path()

	for panel in sub_panels:
		panel.back_requested.connect(_show_main_panel)
	_show_main_panel()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	# Échap (ui_cancel) ou X (cancel) recule d'un niveau :
	# fenêtre ou sous-panneau -> commandes -> fermeture.
	# Attention : "open_menu" ne doit PAS fermer le menu, il partage Entrée / Espace
	# avec "ui_accept" (valider) : Entrée validerait et fermerait en même temps.
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("cancel"):
		if quit_overlay.visible:
			_close_quit_confirm()
		elif _current_panel != null:
			# Le sous-panneau ferme d'abord son niveau intérieur (choix de cible…).
			if not _current_panel.handle_cancel():
				_show_main_panel()
		elif _row_mode:
			_exit_row_mode()
		else:
			close_requested.emit()
		get_viewport().set_input_as_handled()


# Appelé par MenuManager à chaque ouverture : on repart de la première commande.
func refresh() -> void:
	_last_command = null
	_show_main_panel()


# --- Page principale ---------------------------------------------------------------

func _show_main_panel() -> void:
	for panel in sub_panels:
		panel.hide()
	quit_overlay.hide()
	_row_mode = false
	_current_panel = null
	main_page.show()
	_populate_party_list()
	_refresh_info()
	(_last_command if _last_command != null else status_button).grab_focus()


func _populate_party_list() -> void:
	for child in party_list.get_children():
		party_list.remove_child(child)  # retiré tout de suite : la nouvelle liste ne doit pas cohabiter avec l'ancienne
		child.queue_free()
	_cards.clear()

	for character in GameData.party:
		var card: PartyCardMembers = PARTY_CARD_SCENE.instantiate()
		party_list.add_child(card)
		card.set_character(character)
		card.focus_entered.connect(_refresh_row_hint)
		card.row_toggled.connect(_refresh_row_hint)
		_cards.append(card)
	_link_vertical_loop(_cards)


func _refresh_info() -> void:
	# Le nom du lieu est porté par la scène d'exploration (exploration_scene.gd).
	var scene := get_tree().current_scene
	var location = scene.get("scene_name") if scene != null else null
	location_label.text = location if location is String else ""
	xp_label.text = str(GameData.xp_global)
	cycle_label.text = str(GameData.cycle_number)


func _show_panel(panel: MenuSubPanel, from_command: Button) -> void:
	_last_command = from_command
	_current_panel = panel
	main_page.visible = panel.keeps_main_page  # End day s'affiche par-dessus la page principale
	for other in sub_panels:
		other.hide()
	panel.show()
	panel.refresh()
	panel.grab_initial_focus()


# --- Mode Row : choisir un personnage et changer son rang --------------------------

func _enter_row_mode() -> void:
	if _cards.is_empty():
		return
	_row_mode = true
	for card in _cards:
		card.set_row_mode(true)
	_cards[0].grab_focus()


func _exit_row_mode() -> void:
	_row_mode = false
	for card in _cards:
		card.set_row_mode(false)
	row_button.grab_focus()


func _refresh_row_hint() -> void:
	if not _row_mode:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is PartyCardMembers:
		var target_row := "front" if focused.is_back_row() else "back"
		hint_label.text = "Move %s to the %s row?   %s" % [focused.character.character_name, target_row, "Esc: done"]
	else:
		hint_label.text = ROW_MODE_HELP


# --- Quit -------------------------------------------------------------------------

func _open_quit_confirm() -> void:
	quit_overlay.show()
	cancel_quit_button.grab_focus()  # par défaut sur Cancel : un Entrée en trop ne quitte pas


func _close_quit_confirm() -> void:
	quit_overlay.hide()
	quit_button.grab_focus()


func _on_confirm_quit_button_pressed() -> void:
	MenuManager.close_menu()
	MenuManager.show_message2("")  # nom du lieu affiché par le HUD : inutile sur l'écran titre
	GameManager.goto_scene(TITLE_SCREEN, GameManager.GameState.TITLESCREEN)


# Haut / bas parcourent la liste en boucle ; gauche / droite ne sortent pas de la liste.
func _link_vertical_loop(controls: Array) -> void:
	for i in controls.size():
		var control: Control = controls[i]
		var next_path := (controls[(i + 1) % controls.size()] as Control).get_path()
		var previous_path := (controls[(i - 1 + controls.size()) % controls.size()] as Control).get_path()
		control.focus_neighbor_bottom = next_path
		control.focus_neighbor_top = previous_path
		control.focus_next = next_path
		control.focus_previous = previous_path
		control.focus_neighbor_left = control.get_path()
		control.focus_neighbor_right = control.get_path()
