# pixelgen.gd — génère les frames PNG d'un sprite à partir d'une description JSON.
# Lancé par build.ps1 (pas depuis l'éditeur) :
#   godot --headless --script pixelgen.gd -- <spec.json> <dossier_sortie>
# Écrit <dossier_sortie>/<name>_00.png, _01.png… que LibreSprite assemble en .ase.
#
# Deux types de spec :
#   "grid"   : le sprite est dessiné en texte, un caractère = un pixel, via "palette".
#   "planet" : sphère qui tourne, échantillonnée sur une carte texte (équirectangulaire).
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("Usage : -- <spec.json> <dossier_sortie>")
		quit(1)
		return

	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	if spec == null:
		printerr("Spec JSON illisible : %s" % args[0])
		quit(1)
		return

	var frames: Array[Image] = []
	match spec.get("type", "grid"):
		"grid":
			frames = _build_grid(spec)
		"planet":
			frames = _build_planet(spec)
		"starfield":
			frames = _build_starfield(spec)
		_:
			printerr("Type inconnu : %s" % spec.get("type"))
			quit(1)
			return

	DirAccess.make_dir_recursive_absolute(args[1])
	for i in frames.size():
		frames[i].save_png("%s/%s_%02d.png" % [args[1], spec["name"], i])
	print("pixelgen : %d frame(s) %dx%d" % [frames.size(), frames[0].get_width(), frames[0].get_height()])
	quit()


# --- grid : chaque frame est une liste de lignes de texte -------------------
func _build_grid(spec: Dictionary) -> Array[Image]:
	var palette := _parse_palette(spec["palette"])
	var result: Array[Image] = []
	for rows in spec["frames"]:
		var h: int = rows.size()
		var w: int = rows[0].length()
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			for x in w:
				var c: String = rows[y][x]
				if not palette.has(c):
					printerr("Caractère '%s' absent de la palette (ligne %d)" % [c, y])
				img.set_pixel(x, y, palette.get(c, Color(1, 0, 1)))
		result.append(img)
	return result


# --- planet : sphère éclairée, 3 tons par matière (clair, moyen, nuit) ------
func _build_planet(spec: Dictionary) -> Array[Image]:
	var size: int = spec["size"]
	var frame_count: int = spec["frames"]
	var map: Array = spec["map"]
	var map_w: int = map[0].length()
	var map_h: int = map.size()
	var materials: Dictionary = {}
	for key in spec["materials"]:
		materials[key] = spec["materials"][key].map(func(hex): return Color(hex))
	var l: Array = spec.get("light", [-0.55, -0.35, 0.75])  # direction de la lumière (x, y, z)
	var light := Vector3(l[0], l[1], l[2]).normalized()
	var thresholds: Array = spec.get("thresholds", [0.45, 0.05])
	var radius := size / 2.0

	var result: Array[Image] = []
	for f in frame_count:
		var rotation := TAU * f / frame_count
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for y in size:
			for x in size:
				var nx := (x + 0.5 - radius) / radius
				var ny := (y + 0.5 - radius) / radius
				var d2 := nx * nx + ny * ny
				if d2 > 1.0:
					continue
				var normal := Vector3(nx, ny, sqrt(1.0 - d2))
				var lon := fposmod(atan2(nx, normal.z) + rotation, TAU)
				var lat := asin(ny)
				var mx := clampi(int(lon / TAU * map_w), 0, map_w - 1)
				var my := clampi(int((lat / PI + 0.5) * map_h), 0, map_h - 1)
				var tones: Array = materials.get(map[my][mx], materials["."])
				var lambert := normal.dot(light)
				var tone := 2
				if lambert > thresholds[0]:
					tone = 0
				elif lambert > thresholds[1]:
					tone = 1
				img.set_pixel(x, y, tones[tone])
		result.append(img)
	return result


# --- starfield : fond uni + couches d'étoiles placées au hasard (seed fixe) ---
# Chaque couche : {"count": 80, "colors": ["#..."], "shape": "dot" | "big" | "cross"}
func _build_starfield(spec: Dictionary) -> Array[Image]:
	var w: int = spec["width"]
	var h: int = spec["height"]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(spec.get("background", "#07060f")))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(spec.get("seed", 1))
	for layer in spec["layers"]:
		var colors: Array = layer["colors"]
		for i in int(layer["count"]):
			var x := rng.randi_range(1, w - 2)
			var y := rng.randi_range(1, h - 2)
			var color := Color(colors[rng.randi_range(0, colors.size() - 1)])
			match layer.get("shape", "dot"):
				"dot":
					img.set_pixel(x, y, color)
				"big":
					img.fill_rect(Rect2i(x, y, 2, 2), color)
				"cross":
					img.set_pixel(x, y, color)
					var dim := color.darkened(0.45)
					for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						img.set_pixel(x + o.x, y + o.y, dim)
	return [img]


func _parse_palette(raw: Dictionary) -> Dictionary:
	var palette := {}
	for key in raw:
		palette[key] = Color(0, 0, 0, 0) if raw[key] == "transparent" else Color(raw[key])
	return palette
