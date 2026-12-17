# return_to_prison_panel.gd — sous-menu End day : fenêtre de confirmation
# affichée par-dessus la page principale (keeps_main_page = true dans la scène).
extends MenuSubPanel

@onready var message_label: Label = %MessageLabel
@onready var confirm_button: Button = %ConfirmButton
@onready var back_button: Button = %BackButton


func _ready() -> void:
	super._ready()
	confirm_button.pressed.connect(_on_confirm_pressed)
	back_button.pressed.connect(func(): back_requested.emit())
	# Cancel / End day côte à côte : gauche / droite passent de l'un à l'autre, sans sortir.
	back_button.focus_neighbor_right = confirm_button.get_path()
	back_button.focus_neighbor_left = confirm_button.get_path()
	confirm_button.focus_neighbor_left = back_button.get_path()
	confirm_button.focus_neighbor_right = back_button.get_path()
	for button in [back_button, confirm_button]:
		button.focus_neighbor_top = button.get_path()
		button.focus_neighbor_bottom = button.get_path()


func refresh() -> void:
	var cost: int = round(float(GameData.xp_global) / 2)
	message_label.text = "Going back to the prison costs %d XP\n(half of your %d XP)." % [cost, GameData.xp_global]


func grab_initial_focus() -> void:
	back_button.grab_focus()  # par défaut sur Cancel : un Entrée en trop ne coûte pas d'XP


func _on_confirm_pressed() -> void:
	GameData.xp_global -= round(float(GameData.xp_global) / 2)
	MenuManager.close_menu()
	GameManager.goto_scene("res://donjon/prison/prison.tscn")
