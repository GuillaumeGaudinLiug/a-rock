extends PixelUIRoot
# Hérite de PixelUIRoot : l'écran est construit en pixels source et agrandi x2.

# %Nom = nœud marqué "Access as Unique Name" : le chemin peut changer sans casser le script.
@onready var new_game_button: Button = %NewGameButton
@onready var load_game_button: Button = %LoadGameButton
@onready var quit_button: Button = %QuitButton


func _ready() -> void:
	super._ready()  # garde le comportement de PixelUIRoot (taille + échelle)
	GameManager.change_state(GameManager.GameState.TITLESCREEN)
	new_game_button.pressed.connect(_on_new_game_pressed)
	load_game_button.pressed.connect(_on_load_game_pressed)
	quit_button.pressed.connect(_on_quit_button_pressed)
	MenuSubPanel.link_vertical_loop([new_game_button, load_game_button, quit_button])  # haut / bas bouclent
	new_game_button.grab_focus()  # navigation clavier / manette dès l'ouverture


func _on_new_game_pressed() -> void:
	GameManager.goto_scene("res://MainScenes/CharacterCreation.tscn", GameManager.GameState.TITLESCREEN)


func _on_load_game_pressed() -> void:
	GameManager.goto_scene("res://MainScenes/LoadGameScene.tscn", GameManager.GameState.TITLESCREEN)


# Ferme le jeu. get_tree().quit() demande à Godot de s'arrêter proprement à la fin de
# l'image en cours (sans effet dans un export web : un onglet ne se ferme pas tout seul).
func _on_quit_button_pressed() -> void:
	get_tree().quit()
