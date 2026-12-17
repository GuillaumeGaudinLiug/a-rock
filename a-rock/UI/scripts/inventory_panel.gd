# inventory_panel.gd — sous-menu Inventory : consulter et utiliser les objets.
extends MenuSubPanel
#
# Navigation : haut / bas = objet, gauche / droite = onglet (Items / Materials / Key items),
#              Entrée = choisir la cible (objets utilisables), Échap = recule.

const ROW_SCENE := preload("res://UI/scenes/MenuRowButton.tscn")
const CATEGORIES: Array[InventoryItem.ItemCategory] = [
	InventoryItem.ItemCategory.CONSUMABLE,
	InventoryItem.ItemCategory.MATERIAL,
	InventoryItem.ItemCategory.KEY,
]

@onready var tabs: Array[Button] = [%ConsumableTab, %MaterialTab, %KeyTab]
@onready var left_arrow: TextureRect = %LeftArrow
@onready var right_arrow: TextureRect = %RightArrow
@onready var item_rows: VBoxContainer = %ItemRows
@onready var empty_label: Label = %EmptyLabel
@onready var description_label: Label = %DescriptionLabel
@onready var hint_label: Label = %HintLabel
@onready var target_list: PartyTargetList = %TargetList

var _category_index := 0
var selected_item: InventoryItem
var _rows: Dictionary = {}  # InventoryItem -> MenuRowButton
var _last_feedback := ""


func _ready() -> void:
	super._ready()
	for i in tabs.size():
		tabs[i].pressed.connect(_set_category.bind(i))
	left_arrow.gui_input.connect(_on_arrow_gui_input.bind(-1))
	right_arrow.gui_input.connect(_on_arrow_gui_input.bind(1))
	target_list.target_chosen.connect(_on_target_list_target_chosen)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or target_list.visible:
		return
	if event.is_action_pressed("ui_left"):
		_set_category(wrapi(_category_index - 1, 0, CATEGORIES.size()))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_set_category(wrapi(_category_index + 1, 0, CATEGORIES.size()))
		get_viewport().set_input_as_handled()


func refresh() -> void:
	target_list.close()
	_set_category(0)


func grab_initial_focus() -> void:
	if not _rows.is_empty():
		(_rows.values()[0] as MenuRowButton).grab_focus()


func handle_cancel() -> bool:
	if target_list.visible:
		_close_target_list()
		return true
	return false


# --- Onglets et liste ------------------------------------------------------------------

func _set_category(index: int) -> void:
	_category_index = index
	for i in tabs.size():
		tabs[i].button_pressed = (i == index)  # l'onglet actif garde la surbrillance « pressed » du thème
	selected_item = null
	_populate()
	grab_initial_focus()


func _populate() -> void:
	var category := CATEGORIES[_category_index]
	for child in item_rows.get_children():
		item_rows.remove_child(child)
		child.queue_free()
	_rows.clear()

	for item in Database.all_items:
		if item.category != category or GameData.get_item_count(item) <= 0:
			continue
		var row: MenuRowButton = ROW_SCENE.instantiate()
		item_rows.add_child(row)
		row.pressed.connect(_on_item_row_pressed.bind(item))
		row.focus_entered.connect(_on_item_row_focused.bind(item))
		_rows[item] = row
	link_vertical_loop(_rows.values())
	_update_rows()

	empty_label.visible = _rows.is_empty()
	description_label.text = ""
	hint_label.text = "Left / Right: change tab" if _rows.is_empty() else ""


func _update_rows() -> void:
	for item: InventoryItem in _rows:
		var row: MenuRowButton = _rows[item]
		row.set_icon(item.icon)
		row.set_texts(item.item_name, "x%d" % GameData.get_item_count(item), "")
		row.set_dimmed(not _is_usable(item))


func _is_usable(item: InventoryItem) -> bool:
	return item.is_usable_in(GameManager.GameState.EXPLORATION) and not item.effects.is_empty()


func _on_item_row_focused(item: InventoryItem) -> void:
	description_label.text = item.description
	hint_label.text = "Enter: use %s" % item.item_name if _is_usable(item) else "Can't be used here."


func _on_item_row_pressed(item: InventoryItem) -> void:
	if not _is_usable(item):
		hint_label.text = "Can't be used here."
		return
	selected_item = item
	target_list.open("Use %s on:" % item.item_name, GameData.party)


# --- Utilisation sur une cible -----------------------------------------------------------

func _on_target_list_target_chosen(target: CharacterInstance) -> void:
	var item := selected_item
	_last_feedback = ""
	EffectSignalBus.effect_applied.connect(_on_effect_applied)
	for effect in item.effects:
		effect.execute({ "user": target, "target": target })
	EffectSignalBus.effect_applied.disconnect(_on_effect_applied)
	target.resync_attributes()
	GameData.remove_item(item)

	target_list.refresh_values()
	var remaining := GameData.get_item_count(item)
	if remaining <= 0:
		# Plus d'exemplaire : la ligne disparaît, le curseur revient en haut de la liste.
		target_list.close()
		selected_item = null
		_populate()
		grab_initial_focus()
	else:
		_update_rows()
	# Message écrit en dernier : le retour du focus sur une ligne réécrit l'aide.
	hint_label.text = "%s on %s%s" % [item.item_name, target.character_name, (": " + _last_feedback) if _last_feedback != "" else "."]


func _on_effect_applied(_target, result: EffectResult) -> void:
	if result.value_label != "":
		_last_feedback = result.value_label


func _close_target_list() -> void:
	target_list.close()
	if selected_item != null and _rows.has(selected_item):
		(_rows[selected_item] as MenuRowButton).grab_focus()
	selected_item = null


func _on_arrow_gui_input(event: InputEvent, direction: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_set_category(wrapi(_category_index + direction, 0, CATEGORIES.size()))
		get_viewport().set_input_as_handled()
