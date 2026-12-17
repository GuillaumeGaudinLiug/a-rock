# sprite_frames_rect.gd — affiche un SpriteFrames animé DANS l'interface.
#
# Équivalent d'un AnimatedSprite2D, mais c'est un Control (TextureRect) : il prend
# la taille du sprite et se place tout seul dans les conteneurs (VBox, HBox…).
# Plus besoin de SubViewportContainer + SubViewport + AnimatedSprite2D.
class_name SpriteFramesRect
extends TextureRect

@export var sprite_frames: SpriteFrames:
	set(value):
		sprite_frames = value
		_restart()

# Animation à jouer. Vide = "idle" si elle existe, sinon la première disponible.
@export var animation: StringName = &"":
	set(value):
		animation = value
		_restart()

var _current_animation: StringName
var _frame := 0
var _frame_time := 0.0


func _ready() -> void:
	_restart()


func _restart() -> void:
	_frame = 0
	_frame_time = 0.0
	_current_animation = _resolve_animation()
	_show_frame()


func _resolve_animation() -> StringName:
	if sprite_frames == null:
		return &""
	if animation != &"" and sprite_frames.has_animation(animation):
		return animation
	if sprite_frames.has_animation(&"idle"):
		return &"idle"
	var names := sprite_frames.get_animation_names()
	return names[0] if not names.is_empty() else &""


func _show_frame() -> void:
	if _current_animation == &"":
		texture = null
		return
	texture = sprite_frames.get_frame_texture(_current_animation, _frame)


func _process(delta: float) -> void:
	if _current_animation == &"":
		return
	var frame_count := sprite_frames.get_frame_count(_current_animation)
	var speed := sprite_frames.get_animation_speed(_current_animation)
	if frame_count <= 1 or speed <= 0.0:
		return

	# Même calcul de durée qu'AnimatedSprite2D : durée relative de la frame / FPS.
	_frame_time += delta
	var frame_duration := sprite_frames.get_frame_duration(_current_animation, _frame) / speed
	if _frame_time < frame_duration:
		return
	_frame_time -= frame_duration
	_frame += 1
	if _frame >= frame_count:
		_frame = 0 if sprite_frames.get_animation_loop(_current_animation) else frame_count - 1
	_show_frame()
