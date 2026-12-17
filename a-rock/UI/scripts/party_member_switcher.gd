# party_member_switcher.gd — en-tête « ◀ sprite  nom / classe ▶ » des sous-menus.
# Le panneau qui l'utilise appelle select_next() / select_previous() (touches ← →) ;
# les flèches sont aussi cliquables.
class_name PartyMemberSwitcher
extends HBoxContainer

signal character_changed(character: CharacterInstance)

@onready var _left_arrow: TextureRect = %LeftArrow
@onready var _right_arrow: TextureRect = %RightArrow
@onready var _portrait: SpriteFramesRect = %Portrait
@onready var _name_label: Label = %NameLabel
@onready var _class_label: Label = %ClassLabel
@onready var _index_label: Label = %IndexLabel

var _party: Array[CharacterInstance] = []
var _index := 0


func _ready() -> void:
	_left_arrow.gui_input.connect(_on_arrow_gui_input.bind(-1))
	_right_arrow.gui_input.connect(_on_arrow_gui_input.bind(1))


func set_party(party: Array[CharacterInstance], start_index: int = 0) -> void:
	_party = party
	_index = clampi(start_index, 0, maxi(party.size() - 1, 0))
	_refresh()


func get_character() -> CharacterInstance:
	return _party[_index] if not _party.is_empty() else null


func select_next() -> void:
	_step(1)


func select_previous() -> void:
	_step(-1)


# À rappeler après une montée de niveau : le niveau affiché change.
func refresh_texts() -> void:
	_refresh()


func _step(direction: int) -> void:
	if _party.size() <= 1:
		return
	_index = wrapi(_index + direction, 0, _party.size())
	_refresh()
	character_changed.emit(get_character())


func _refresh() -> void:
	var character := get_character()
	if character == null:
		return
	_portrait.sprite_frames = character.character_class.idle_sprite_frame
	_name_label.text = character.character_name
	_class_label.text = "%s  Lv %d" % [character.character_class.class_name_display, character.class_level]
	_index_label.text = "%d/%d" % [_index + 1, _party.size()]
	var several := _party.size() > 1
	_left_arrow.modulate.a = 1.0 if several else 0.0
	_right_arrow.modulate.a = 1.0 if several else 0.0


func _on_arrow_gui_input(event: InputEvent, direction: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_step(direction)
		accept_event()
