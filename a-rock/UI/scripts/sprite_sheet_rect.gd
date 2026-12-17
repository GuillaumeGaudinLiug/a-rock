# sprite_sheet_rect.gd — TextureRect qui joue une planche horizontale (frames côte à côte),
# comme celles exportées par tools/pixelgen/export.ps1.
# Équivalent "interface" d'un AnimatedSprite2D : il se place dans les conteneurs (VBox, Center…).
class_name SpriteSheetRect
extends TextureRect

@export var sheet: Texture2D
@export_range(1, 256) var frame_count: int = 1
@export var fps: float = 8.0

var _atlas := AtlasTexture.new()
var _frame_width: float
var _time := 0.0


func _ready() -> void:
	if sheet == null:
		return
	_frame_width = sheet.get_width() / float(frame_count)
	_atlas.atlas = sheet
	_atlas.region = Rect2(0, 0, _frame_width, sheet.get_height())
	texture = _atlas


func _process(delta: float) -> void:
	if sheet == null or frame_count <= 1:
		return
	_time += delta
	var frame := int(_time * fps) % frame_count
	_atlas.region = Rect2(frame * _frame_width, 0, _frame_width, sheet.get_height())
