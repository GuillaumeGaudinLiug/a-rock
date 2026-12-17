# level_stats_panel.gd — sous-menu Status : dépenser l'XP en niveau de classe et en stats.
extends MenuSubPanel
# Hérite de MenuSubPanel (lui-même un PixelUIRoot : pixels source agrandis x2).
#
# Navigation : haut / bas = ligne (niveau de classe, puis les 5 stats),
#              gauche / droite = personnage, Entrée = acheter, Échap = retour (géré par le menu).


const STATS := ["determination", "courage", "passion", "spirit", "adaptability"]
const FOCUS_COLOR := Color("#ffd27a")
const NORMAL_COLOR := Color("#f1f4ff")

@onready var switcher: PartyMemberSwitcher = %Switcher
@onready var class_row: MenuRowButton = %ClassRow
@onready var unlock_label: Label = %UnlockLabel
@onready var hint_label: Label = %HintLabel
@onready var max_ep_label: Label = %MaxEPLabel
@onready var max_sp_label: Label = %MaxSPLabel
@onready var xp_label: Label = %XPLabel
@onready var stat_rows: Dictionary = {
	"determination": %DeterminationRow,
	"courage": %CourageRow,
	"passion": %PassionRow,
	"spirit": %SpiritRow,
	"adaptability": %AdaptabilityRow,
}

var selected_character: CharacterInstance
var _focused_key := ""  # "class" ou nom de stat : la ligne sous le curseur


func _ready() -> void:
	super._ready()
	class_row.pressed.connect(_on_class_row_pressed)
	class_row.focus_entered.connect(_on_row_focused.bind("class"))
	for stat_name in STATS:
		var row: MenuRowButton = stat_rows[stat_name]
		row.pressed.connect(_on_stat_row_pressed.bind(stat_name))
		row.focus_entered.connect(_on_row_focused.bind(stat_name))
	switcher.character_changed.connect(_on_switcher_character_changed)

	var rows: Array[Control] = [class_row]
	for stat_name in STATS:
		rows.append(stat_rows[stat_name])
	link_vertical_loop(rows)


# Gauche / droite changent de personnage. Dans _input (avant l'interface) :
# sinon la navigation du focus consommerait ces touches avant nous.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_left"):
		switcher.select_previous()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		switcher.select_next()
		get_viewport().set_input_as_handled()


# --- Interface commune des sous-panneaux (appelée par exploration_menu.gd) ----------

func refresh() -> void:
	switcher.set_party(GameData.party)
	_on_switcher_character_changed(switcher.get_character())


func grab_initial_focus() -> void:
	class_row.grab_focus()


# --- Affichage -----------------------------------------------------------------------

func _on_switcher_character_changed(character: CharacterInstance) -> void:
	selected_character = character
	_update_all()


func _update_all() -> void:
	if selected_character == null:
		return
	switcher.refresh_texts()
	xp_label.text = str(GameData.xp_global)

	# Niveau de classe (même calcul de coût que CharacterInstance.try_level_up_class).
	var class_cost := _class_cost()
	var level := selected_character.class_level
	if class_cost < 0:
		class_row.set_texts("Class level", "%d" % level, "Max")
		class_row.set_available(false)
	else:
		class_row.set_texts("Class level", "%d > %d" % [level, level + 1], "%d XP" % class_cost)
		class_row.set_available(GameData.xp_global >= class_cost)
	unlock_label.text = _next_unlock_text()

	# Stats : un seul coût pour toutes, il dépend du total de points déjà investis.
	var stat_cost := _stat_cost()
	for stat_name in STATS:
		var row: MenuRowButton = stat_rows[stat_name]
		var value: int = selected_character.get(stat_name)
		if stat_cost < 0:
			row.set_texts(stat_name.capitalize(), "%d" % value, "Max")
			row.set_available(false)
		else:
			row.set_texts(stat_name.capitalize(), "%d > %d" % [value, value + 1], "%d XP" % stat_cost)
			row.set_available(GameData.xp_global >= stat_cost)

	_update_preview()


# Colonne de droite : Max EP / Max SP, avec l'effet de la ligne sous le curseur.
func _update_preview() -> void:
	var ep_gain := 0
	var sp_gain := 0
	if _focused_key in STATS and _stat_cost() >= 0:
		ep_gain = LvlConfig.ep_bonus_per_stat.get(_focused_key, 0)
		sp_gain = LvlConfig.sp_bonus_per_stat.get(_focused_key, 0)
	_show_preview_value(max_ep_label, selected_character.max_ep, ep_gain)
	_show_preview_value(max_sp_label, selected_character.max_sp, sp_gain)


func _show_preview_value(label: Label, current: int, gain: int) -> void:
	label.text = "%d > %d" % [current, current + gain] if gain > 0 else str(current)
	label.add_theme_color_override("font_color", FOCUS_COLOR if gain > 0 else NORMAL_COLOR)


func _next_unlock_text() -> String:
	var next_unlock: LevelUnlock = null
	for unlock in selected_character.character_class.level_unlocks:
		if unlock.level > selected_character.class_level and (next_unlock == null or unlock.level < next_unlock.level):
			next_unlock = unlock
	if next_unlock == null:
		return "All class skills unlocked."
	var names := PackedStringArray()
	for skill in next_unlock.skills:
		names.append(skill.skill_name)
	return "Lv %d unlocks: %s" % [next_unlock.level, ", ".join(names)]


func _on_row_focused(key: String) -> void:
	_focused_key = key
	_update_preview()
	_show_row_hint()


func _show_row_hint() -> void:
	var cost := _class_cost() if _focused_key == "class" else _stat_cost()
	var what := "class level" if _focused_key == "class" else _focused_key.capitalize()
	if cost < 0:
		hint_label.text = "%s is at its maximum." % what.capitalize()
	elif GameData.xp_global < cost:
		hint_label.text = "Not enough XP (%d needed)." % cost
	else:
		hint_label.text = "Enter: raise %s for %d XP" % [what, cost]


# --- Achats --------------------------------------------------------------------------

func _on_class_row_pressed() -> void:
	if selected_character.try_level_up_class():
		_after_purchase("Class level raised to %d!" % selected_character.class_level)
	else:
		_show_row_hint()


func _on_stat_row_pressed(stat_name: String) -> void:
	if selected_character.try_level_up_stat(stat_name):
		_after_purchase("%s raised!" % stat_name.capitalize())
	else:
		_show_row_hint()


func _after_purchase(message: String) -> void:
	_update_all()
	hint_label.text = message


func _class_cost() -> int:
	return LvlConfig.get_stat_level_cost(selected_character.class_level)


func _stat_cost() -> int:
	var total := selected_character.determination_lvl + selected_character.courage_lvl \
		+ selected_character.passion_lvl + selected_character.spirit_lvl \
		+ selected_character.adaptability_lvl
	return LvlConfig.get_stat_level_cost(total)

