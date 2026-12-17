# party_target_list.gd — fenêtre « sur qui ? » : choisir un membre de l'équipe
# comme cible d'un objet ou d'une compétence. Partagée par Skills et Inventory.
# Elle s'affiche par-dessus le sous-menu (voile sombre + fenêtre centrée).
class_name PartyTargetList
extends ColorRect

signal target_chosen(character: CharacterInstance)

const ROW_SCENE := preload("res://UI/scenes/MenuRowButton.tscn")

@onready var _title: Label = %TargetTitle
@onready var _rows: VBoxContainer = %TargetRows

var _party: Array[CharacterInstance] = []
var _buttons: Array[MenuRowButton] = []


func open(title_text: String, party: Array[CharacterInstance]) -> void:
	_title.text = title_text
	_party = party
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_buttons.clear()

	for character in party:
		var row: MenuRowButton = ROW_SCENE.instantiate()
		_rows.add_child(row)
		row.pressed.connect(func(): target_chosen.emit(character))
		_buttons.append(row)
	MenuSubPanel.link_vertical_loop(_buttons)
	refresh_values()
	show()
	if not _buttons.is_empty():
		_buttons[0].grab_focus()


# Après une utilisation : les EP / SP affichés changent, le curseur ne bouge pas.
func refresh_values() -> void:
	for i in _buttons.size():
		var character := _party[i]
		_buttons[i].set_texts(character.character_name,
			"EP %d/%d" % [character.current_ep, character.max_ep],
			"SP %d/%d" % [character.current_sp, character.max_sp])


func close() -> void:
	hide()
