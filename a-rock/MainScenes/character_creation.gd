extends PixelUIRoot
# Hérite de PixelUIRoot : l'écran est construit en pixels source et agrandi x2.

const TITLE_SCREEN := "res://MainScenes/TitleScreen.tscn"
const FIRST_SCENE := "res://donjon/prison/prison.tscn"
const DEFAULT_PARTY_SIZE := 3

@onready var party_size_selector: ArrowSelector = %PartySizeSelector
@onready var cards: Array[CharacterCreationCard] = [$Center/Layout/Cards/Card1, $Center/Layout/Cards/Card2, $Center/Layout/Cards/Card3]
@onready var confirm_button: Button = %ConfirmButton
@onready var back_button: Button = %BackButton


func _ready() -> void:
	super._ready()

	var options := PackedStringArray()
	for size in range(1, cards.size() + 1):
		options.append(str(size))
	party_size_selector.options = options
	party_size_selector.selected = DEFAULT_PARTY_SIZE - 1
	party_size_selector.selection_changed.connect(func(index: int): _apply_party_size(index + 1))

	# Chaque carte démarre sur une classe différente, pour montrer la variété.
	for i in cards.size():
		cards[i].setup(Database.all_classes, i % Database.all_classes.size())
		cards[i].name_submitted.connect(_on_card_name_submitted.bind(i))

	confirm_button.pressed.connect(_on_confirm_pressed)
	back_button.pressed.connect(_on_back_button_pressed)

	_apply_party_size(DEFAULT_PARTY_SIZE)
	party_size_selector.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		_on_back_button_pressed()


func _current_party_size() -> int:
	return party_size_selector.selected + 1


func _apply_party_size(size: int) -> void:
	for i in cards.size():
		cards[i].visible = (i < size)
	_link_focus_chain()


# Ordre du curseur haut / bas : taille d'équipe -> (classe, nom) de chaque carte
# visible -> Confirm. Gauche / droite sont réservés aux sélecteurs ◀ ▶,
# donc on passe d'une carte à l'autre en descendant, comme une liste.
func _link_focus_chain() -> void:
	var chain: Array[Control] = [party_size_selector]
	for i in _current_party_size():
		chain.append(cards[i].class_selector)
		chain.append(cards[i].name_input)
	chain.append(confirm_button)

	for i in chain.size():
		var control := chain[i]
		control.focus_neighbor_top = chain[maxi(i - 1, 0)].get_path()
		control.focus_neighbor_bottom = chain[mini(i + 1, chain.size() - 1)].get_path()
		control.focus_next = control.focus_neighbor_bottom
		control.focus_previous = control.focus_neighbor_top

	# Confirm / Back côte à côte ; depuis Back, haut remonte au dernier nom.
	confirm_button.focus_neighbor_right = back_button.get_path()
	back_button.focus_neighbor_left = confirm_button.get_path()
	back_button.focus_neighbor_top = chain[chain.size() - 2].get_path()
	back_button.focus_neighbor_bottom = back_button.get_path()
	back_button.focus_previous = confirm_button.get_path()
	confirm_button.focus_next = back_button.get_path()


# Entrée dans un nom : on passe à la carte suivante, ou à Confirm après la dernière.
func _on_card_name_submitted(card_index: int) -> void:
	if card_index + 1 < _current_party_size():
		cards[card_index + 1].class_selector.grab_focus()
	else:
		confirm_button.grab_focus()


func _on_confirm_pressed() -> void:
	var party_size := _current_party_size()

	for i in party_size:
		if cards[i].get_character_name() == "":
			push_warning("Le personnage %d n'a pas de nom." % (i + 1))
			cards[i].name_input.grab_focus()  # le curseur va directement sur le nom manquant
			return

	GameData.reset()  # nouvelle partie : rien n'est hérité d'une partie chargée avant
	TransitionManager.pending_spawn_name = ""
	GameData.partySize = party_size

	for i in party_size:
		GameData.party.append(_create_character_instance(cards[i].get_selected_class(), cards[i].get_character_name()))

	GameManager.goto_scene(FIRST_SCENE)


func _on_back_button_pressed() -> void:
	GameManager.goto_scene(TITLE_SCREEN, GameManager.GameState.TITLESCREEN)


# Creation des premiere CHaracter Instance
func _create_character_instance(character_class: CharacterClass, character_name: String) -> CharacterInstance:
	var instance := CharacterInstance.new()
	instance.character_name = character_name
	instance.character_class = character_class
	instance.class_level = 1

	instance.determination_lvl = 0
	instance.courage_lvl = 0
	instance.passion_lvl = 0
	instance.spirit_lvl = 0
	instance.adaptability_lvl = 0

	instance.equipped_weapon = character_class.default_weapon
	instance.weapon_levels = { instance.equipped_weapon: 1 }

	instance.resync_attributes()
	instance.current_ep = instance.max_ep
	instance.current_sp = instance.max_sp

	return instance
