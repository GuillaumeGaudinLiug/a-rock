# menu_row_button.gd — ligne de menu sélectionnable : « [icône] libellé ... valeur  détail ».
# C'est un Button (focus, surbrillance et clic gérés par le thème) dont le texte
# est remplacé par des Labels alignés en colonnes.
class_name MenuRowButton
extends Button

const NORMAL_COLOR := Color("#f1f4ff")
const DIM_COLOR := Color("#a3aed6")
const FOCUS_COLOR := Color("#ffd27a")
const WARNING_COLOR := Color("#ff8a7a")

@onready var _icon: TextureRect = %Icon
@onready var _title: Label = %Title
@onready var _value: Label = %Value
@onready var _detail: Label = %Detail

var _dimmed := false


func _ready() -> void:
	# Les Labels enfants ne suivent pas les couleurs de focus du thème : on le fait ici.
	focus_entered.connect(_refresh_title_color)
	focus_exited.connect(_refresh_title_color)
	mouse_entered.connect(grab_focus)


func set_texts(title_text: String, value_text: String, detail_text: String) -> void:
	_title.text = title_text
	_value.text = value_text
	_detail.text = detail_text


# Icône facultative (arme, objet, compétence), affichée à sa taille réelle.
func set_icon(texture: Texture2D) -> void:
	_icon.texture = texture
	_icon.visible = texture != null


# Détail en rouge quand l'action n'est pas possible (pas assez d'XP…).
# Le bouton reste sélectionnable : la navigation ne saute pas de ligne.
func set_available(available: bool) -> void:
	_detail.add_theme_color_override("font_color", NORMAL_COLOR if available else WARNING_COLOR)


# Ligne grisée (compétence passive, objet inutilisable ici…), toujours sélectionnable.
func set_dimmed(dimmed: bool) -> void:
	_dimmed = dimmed
	_refresh_title_color()


func _refresh_title_color() -> void:
	var color := FOCUS_COLOR if has_focus() else (DIM_COLOR if _dimmed else NORMAL_COLOR)
	_title.add_theme_color_override("font_color", color)


# Largeur des colonnes valeur / détail (par défaut 52 / 64) : à réduire dans les
# fenêtres étroites, comme la liste du menu de combat.
func set_column_widths(value_width: float, detail_width: float) -> void:
	_value.custom_minimum_size.x = value_width
	_detail.custom_minimum_size.x = detail_width
