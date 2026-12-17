# character_creation_card.gd — carte d'un personnage dans l'écran de création :
# sprite de la classe (animé), choix de la classe (◀ ▶) et champ du nom.
class_name CharacterCreationCard
extends PanelContainer

signal name_submitted  # Entrée validée dans le champ du nom

const NAME_MAX_LENGTH := 10

@onready var portrait: SpriteFramesRect = %Portrait
@onready var class_selector: ArrowSelector = %ClassSelector
@onready var name_input: LineEdit = %NameInput

var _classes: Array[CharacterClass] = []


func _ready() -> void:
	name_input.max_length = NAME_MAX_LENGTH
	name_input.text_submitted.connect(func(_text: String): name_submitted.emit())
	class_selector.selection_changed.connect(_on_class_selector_selection_changed)


# À appeler par l'écran : la liste des classes jouables et celle affichée au départ.
func setup(classes: Array[CharacterClass], initial_index: int) -> void:
	_classes = classes
	var names := PackedStringArray()
	for character_class in classes:
		names.append(character_class.class_name_display)
	class_selector.options = names
	class_selector.selected = initial_index
	_on_class_selector_selection_changed(initial_index)


func get_selected_class() -> CharacterClass:
	return _classes[class_selector.selected]


func get_character_name() -> String:
	return name_input.text.strip_edges()


func _on_class_selector_selection_changed(index: int) -> void:
	portrait.sprite_frames = _classes[index].idle_sprite_frame
