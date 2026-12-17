# pixel_ui_root.gd — racine d'un écran d'interface en "pixels source".
#
# On construit l'écran comme s'il faisait (taille de la fenêtre / pixel_scale),
# avec des assets à leur taille réelle (cadre 16x16, police 8 px…), et ce nœud
# l'agrandit d'un facteur entier. Résultat : un pixel d'interface = pixel_scale
# pixels écran, comme les sprites de l'exploration (Camera2D zoom x2).
#
# Utilisation : nœud racine Control de l'écran (TitleScreen, LoadGameScene…),
# tous les autres nœuds en enfants, ancrés normalement (Full Rect, Center…).
class_name PixelUIRoot
extends Control

@export_range(1, 8) var pixel_scale: int = 2


func _ready() -> void:
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


func _fit_to_viewport() -> void:
	# Les ancres sont désactivées ici : la taille est calculée à la main.
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2.ZERO
	scale = Vector2(pixel_scale, pixel_scale)
	size = (get_viewport_rect().size / pixel_scale).floor()
