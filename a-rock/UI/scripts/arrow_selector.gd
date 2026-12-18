# arrow_selector.gd — sélecteur « ◀ valeur ▶ » réglable aux flèches gauche / droite.
#
# C'est un Button : il prend le focus, la surbrillance et les couleurs du thème
# comme les autres boutons. Gauche / droite changent la valeur (et ne déplacent donc
# pas le focus) ; un clic sur une flèche aussi, un clic au centre passe à la suivante.
class_name ArrowSelector
extends Button

signal selection_changed(index: int)

@export var options: PackedStringArray = []:
	set(value):
		options = value
		selected = clampi(selected, 0, maxi(options.size() - 1, 0))
		_refresh()

@export var selected: int = 0:
	set(value):
		selected = value
		_refresh()

# true : valider (Entrée / clic au centre) passe à la valeur suivante (écran de création).
# false : valider émet seulement `pressed`, pour que l'écran décide (menu de combat).
@export var press_cycles := true

@onready var _left_arrow: TextureRect = $LeftArrow
@onready var _right_arrow: TextureRect = $RightArrow


func _ready() -> void:
	if press_cycles:
		pressed.connect(select_next)
	_left_arrow.gui_input.connect(_on_arrow_gui_input.bind(-1))
	_right_arrow.gui_input.connect(_on_arrow_gui_input.bind(1))
	_refresh()


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		select_previous()
		accept_event()  # l'évènement est consommé : le focus ne part pas à gauche
	elif event.is_action_pressed("ui_right"):
		select_next()
		accept_event()


func select_next() -> void:
	_step(1)


func select_previous() -> void:
	_step(-1)


func _step(direction: int) -> void:
	if options.is_empty():
		return
	selected = wrapi(selected + direction, 0, options.size())  # boucle : après le dernier, le premier
	selection_changed.emit(selected)


func _refresh() -> void:
	text = options[selected] if selected < options.size() else ""


func _on_arrow_gui_input(event: InputEvent, direction: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		grab_focus()
		_step(direction)
		accept_event()
