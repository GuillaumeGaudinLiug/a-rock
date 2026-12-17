# weapons_panel.gd — sous-menu Weapons : équiper et améliorer les armes.
extends MenuSubPanel
#
# Navigation : haut / bas = arme, gauche / droite = personnage,
#              Entrée = fenêtre d'actions (Equip / Improve / Cancel), Échap = recule.
# À droite, l'aperçu du prochain niveau de l'arme sous le curseur.

const ROW_SCENE := preload("res://UI/scenes/MenuRowButton.tscn")
const PREVIEW_STATS := ["determination", "courage", "passion", "spirit", "adaptability", "max_ep", "max_sp"]
const STAT_TITLES := { "max_ep": "Max EP", "max_sp": "Max SP" }
const DIM_COLOR := Color("#a3aed6")
const GAIN_COLOR := Color("#ffd27a")
const WARNING_COLOR := Color("#ff8a7a")

@onready var switcher: PartyMemberSwitcher = %Switcher
@onready var weapon_rows: VBoxContainer = %WeaponRows
@onready var hint_label: Label = %HintLabel
@onready var preview: VBoxContainer = %Preview
@onready var xp_label: Label = %XPLabel
@onready var actions_overlay: ColorRect = %ActionsOverlay
@onready var actions_title: Label = %ActionsTitle
@onready var actions_info: Label = %ActionsInfo
@onready var equip_button: Button = %EquipButton
@onready var improve_button: Button = %ImproveButton
@onready var cancel_actions_button: Button = %CancelActionsButton

var selected_character: CharacterInstance
var _focused_weapon: Weapon
var _rows: Dictionary = {}  # Weapon -> MenuRowButton


func _ready() -> void:
	super._ready()
	switcher.character_changed.connect(_on_switcher_character_changed)
	equip_button.pressed.connect(_on_equip_button_pressed)
	improve_button.pressed.connect(_on_improve_button_pressed)
	cancel_actions_button.pressed.connect(_close_actions)
	link_vertical_loop([equip_button, improve_button, cancel_actions_button])


# Gauche / droite changent de personnage (dans _input : avant la navigation du focus).
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or actions_overlay.visible:
		return
	if event.is_action_pressed("ui_left"):
		switcher.select_previous()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		switcher.select_next()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	actions_overlay.hide()
	_focused_weapon = null
	switcher.set_party(GameData.party)
	_on_switcher_character_changed(switcher.get_character())


func grab_initial_focus() -> void:
	# Le curseur commence sur l'arme équipée.
	var start: Weapon = selected_character.equipped_weapon if _rows.has(selected_character.equipped_weapon) else null
	if start == null and not _rows.is_empty():
		start = _rows.keys()[0]
	if start != null:
		(_rows[start] as MenuRowButton).grab_focus()


func handle_cancel() -> bool:
	if actions_overlay.visible:
		_close_actions()
		return true
	return false


# --- Liste des armes -------------------------------------------------------------

func _on_switcher_character_changed(character: CharacterInstance) -> void:
	selected_character = character
	_populate()


func _populate() -> void:
	var keep_focus := _focused_weapon
	for child in weapon_rows.get_children():
		weapon_rows.remove_child(child)
		child.queue_free()
	_rows.clear()

	for weapon in Database.all_weapons:
		var row: MenuRowButton = ROW_SCENE.instantiate()
		weapon_rows.add_child(row)
		row.pressed.connect(_open_actions.bind(weapon))
		row.focus_entered.connect(_on_row_focused.bind(weapon))
		_rows[weapon] = row
		_update_row(weapon)
	link_vertical_loop(_rows.values())

	switcher.refresh_texts()
	xp_label.text = str(GameData.xp_global)
	if keep_focus != null and _rows.has(keep_focus) and not actions_overlay.visible:
		(_rows[keep_focus] as MenuRowButton).grab_focus()
	elif is_visible_in_tree():
		grab_initial_focus()


func _update_row(weapon: Weapon) -> void:
	var row: MenuRowButton = _rows[weapon]
	var level: int = selected_character.weapon_levels.get(weapon, 0)
	var equipped := selected_character.equipped_weapon == weapon
	row.set_icon(weapon.icon)
	row.set_texts(weapon.weapon_name, "Lv %d/%d" % [level, weapon.max_level], "Equipped" if equipped else "")


func _on_row_focused(weapon: Weapon) -> void:
	_focused_weapon = weapon
	_update_preview()
	hint_label.text = "Enter: equip or improve %s" % weapon.weapon_name


# --- Aperçu du prochain niveau (colonne de droite) ----------------------------------

func _update_preview() -> void:
	for child in preview.get_children():
		preview.remove_child(child)
		child.queue_free()
	var weapon := _focused_weapon
	if weapon == null:
		return

	var level: int = selected_character.weapon_levels.get(weapon, 0)
	if level >= weapon.max_level:
		_add_preview_line("Max level", DIM_COLOR)
		return
	var entry := weapon.get_level_entry(level + 1)
	if entry == null:
		_add_preview_line("No data for Lv %d" % (level + 1), WARNING_COLOR)
		return

	_add_preview_line("Next: Lv %d" % (level + 1), DIM_COLOR)
	var any_gain := false
	for stat_name in PREVIEW_STATS:
		var gain := weapon.get_stat_bonus(stat_name, level + 1) - weapon.get_stat_bonus(stat_name, level)
		if gain != 0:
			any_gain = true
			_add_preview_line("%+d %s" % [gain, STAT_TITLES.get(stat_name, stat_name.capitalize())], GAIN_COLOR)
	if not any_gain:
		_add_preview_line("No stat change", DIM_COLOR)
	for skill in _skills_unlocked_at(weapon, level + 1):
		_add_preview_line("New: %s" % skill.skill_name, GAIN_COLOR)

	_add_preview_line("%d XP" % entry.xp_required, Color.WHITE if GameData.xp_global >= entry.xp_required else WARNING_COLOR)
	if entry.required_material != null:
		var owned := GameData.get_item_count(entry.required_material)
		var enough := owned >= entry.required_material_quantity
		var line := _add_preview_line("%s x%d (%d)" % [entry.required_material.item_name, entry.required_material_quantity, owned], Color.WHITE if enough else WARNING_COLOR)
		var icon := TextureRect.new()
		icon.texture = entry.required_material.icon
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.custom_minimum_size = Vector2(12, 12)
		var row := HBoxContainer.new()
		preview.remove_child(line)
		row.add_child(icon)
		row.add_child(line)
		preview.add_child(row)


func _add_preview_line(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	preview.add_child(label)
	return label


func _skills_unlocked_at(weapon: Weapon, level: int) -> Array[Skill]:
	var result: Array[Skill] = []
	for unlock in weapon.level_unlocks:
		if unlock.level == level:
			result.append_array(unlock.skills)
	return result


# --- Fenêtre d'actions : Equip / Improve / Cancel -------------------------------------

func _open_actions(weapon: Weapon) -> void:
	_focused_weapon = weapon
	actions_title.text = weapon.weapon_name
	var equipped := selected_character.equipped_weapon == weapon
	equip_button.text = "Equipped" if equipped else "Equip"
	var level: int = selected_character.weapon_levels.get(weapon, 0)
	var entry := weapon.get_level_entry(level + 1) if level < weapon.max_level else null
	improve_button.text = "Improve" if entry != null else "Max level"
	_set_actions_info("")
	actions_overlay.show()
	(improve_button if equipped else equip_button).grab_focus()


func _close_actions() -> void:
	actions_overlay.hide()
	if _focused_weapon != null and _rows.has(_focused_weapon):
		(_rows[_focused_weapon] as MenuRowButton).grab_focus()


func _on_equip_button_pressed() -> void:
	var weapon := _focused_weapon
	if selected_character.equipped_weapon == weapon:
		_set_actions_info("Already equipped.")
		return
	selected_character.equip_weapon(weapon)  # inclut resync_attributes()
	actions_overlay.hide()
	_populate()
	hint_label.text = "%s equipped." % weapon.weapon_name


func _on_improve_button_pressed() -> void:
	var weapon := _focused_weapon
	var problem := _improve_problem(weapon)
	if problem != "":
		_set_actions_info(problem)  # la raison s'affiche dans la fenêtre, qui reste ouverte
		return
	if selected_character.try_level_up_weapon(weapon):
		actions_overlay.hide()
		_populate()
		hint_label.text = "%s improved to Lv %d!" % [weapon.weapon_name, selected_character.weapon_levels.get(weapon, 0)]


# Pourquoi l'amélioration est impossible ("" = possible). Mêmes règles que
# CharacterInstance.try_level_up_weapon, mais avec un message pour le joueur.
func _improve_problem(weapon: Weapon) -> String:
	var level: int = selected_character.weapon_levels.get(weapon, 0)
	if level >= weapon.max_level:
		return "Max level reached."
	var entry := weapon.get_level_entry(level + 1)
	if entry == null:
		return "No data for this level."
	if GameData.xp_global < entry.xp_required:
		return "Not enough XP (%d needed)." % entry.xp_required
	if entry.required_material != null and GameData.get_item_count(entry.required_material) < entry.required_material_quantity:
		return "Missing %s." % entry.required_material.item_name
	return ""


# Ligne d'information de la fenêtre d'actions : masquée quand elle est vide (pas de trou).
func _set_actions_info(text: String) -> void:
	actions_info.text = text
	actions_info.visible = text != ""
