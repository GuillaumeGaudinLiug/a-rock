# party_card_members.gd — carte d'un personnage dans le menu d'exploration :
# sprite, nom, niveau, classe, rang (avant / arrière) et jauges EP / SP.
#
# Rang : un personnage au rang arrière est décalé vers la droite (comme dans FF).
# En « mode Row » (commande Row du menu), la carte prend le focus : une flèche
# montre où le personnage va aller, Entrée / gauche / droite changent son rang.
class_name PartyCardMembers
extends PanelContainer

signal row_toggled

const DIM_COLOR := Color("#a3aed6")
const FRONT_COLOR := Color("#f1f4ff")
const BACK_COLOR := Color("#ffd27a")

@onready var portrait: SpriteFramesRect = %Portrait
@onready var back_gap: Control = %BackGap          # espace à GAUCHE du sprite : visible au rang arrière
@onready var front_gap: Control = %FrontGap        # espace à DROITE du sprite : visible au rang avant
@onready var to_front_arrow: TextureRect = %ToFrontArrow
@onready var to_back_arrow: TextureRect = %ToBackArrow
@onready var name_label: Label = %NameLabel
@onready var level_label: Label = %LevelLabel
@onready var class_label: Label = %ClassLabel
@onready var row_label: Label = %RowLabel
@onready var ep_bar: TextureProgressBar = %EPBar
@onready var ep_value: Label = %EPValue
@onready var sp_bar: TextureProgressBar = %SPBar
@onready var sp_value: Label = %SPValue

var character: CharacterInstance
var _row_mode := false
var _normal_style: StyleBox


func _ready() -> void:
	_normal_style = get_theme_stylebox("panel")
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE  # la carte ne prend le focus qu'en mode Row
	focus_entered.connect(_refresh_row_display)
	focus_exited.connect(_refresh_row_display)
	mouse_entered.connect(func(): if _row_mode: grab_focus())


func set_character(new_character: CharacterInstance) -> void:
	character = new_character
	name_label.text = character.character_name
	level_label.text = "Lv %d" % character.class_level
	class_label.text = character.character_class.class_name_display
	portrait.sprite_frames = character.character_class.idle_sprite_frame

	ep_bar.max_value = character.max_ep
	ep_bar.value = character.current_ep
	ep_value.text = "%d/%d" % [character.current_ep, character.max_ep]
	sp_bar.max_value = character.max_sp
	sp_bar.value = character.current_sp
	sp_value.text = "%d/%d" % [character.current_sp, character.max_sp]

	_refresh_row_display()


# Activé par le menu quand on choisit la commande Row.
func set_row_mode(enabled: bool) -> void:
	_row_mode = enabled
	focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	_refresh_row_display()


func is_back_row() -> bool:
	return character.row == CharacterInstance.PartyRow.BACK


func _gui_input(event: InputEvent) -> void:
	# Clic souris : change le rang, dans tous les modes (comportement historique).
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		toggle_row()
		accept_event()
		return
	if not has_focus():
		return
	if event.is_action_pressed("ui_accept"):
		toggle_row()
		accept_event()
	elif event.is_action_pressed("ui_left"):  # gauche = vers l'avant
		if is_back_row():
			toggle_row()
		accept_event()
	elif event.is_action_pressed("ui_right"):  # droite = vers l'arrière
		if not is_back_row():
			toggle_row()
		accept_event()


func toggle_row() -> void:
	if character == null:
		return
	character.set_row(CharacterInstance.PartyRow.FRONT if is_back_row() else CharacterInstance.PartyRow.BACK)
	_refresh_row_display()
	row_toggled.emit()


func _refresh_row_display() -> void:
	if character == null or not is_node_ready():
		return
	var back := is_back_row()
	# Le décalage du sprite : l'espace de 12 px passe d'un côté à l'autre.
	back_gap.visible = back
	front_gap.visible = not back
	row_label.text = "Back row" if back else "Front row"
	row_label.add_theme_color_override("font_color", BACK_COLOR if back else FRONT_COLOR)

	# Flèche de direction et surbrillance : seulement sur la carte choisie en mode Row.
	var selected := _row_mode and has_focus()
	to_front_arrow.visible = selected and back
	to_back_arrow.visible = selected and not back
	if selected:
		add_theme_stylebox_override("panel", get_theme_stylebox("focus", "Button"))
	else:
		add_theme_stylebox_override("panel", _normal_style)
