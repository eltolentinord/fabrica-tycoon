extends RefCounted
## Lee texturas PNG desde res:// incluso antes de que el editor genere su caché de importación.

static var _cache: Dictionary = {}

static func from_file(resource_path: String) -> Texture2D:
	if _cache.has(resource_path):
		return _cache[resource_path] as Texture2D
	if ResourceLoader.exists(resource_path):
		_cache[resource_path] = load(resource_path)
		return _cache[resource_path] as Texture2D
	var absolute_path := ProjectSettings.globalize_path(resource_path)
	var image := Image.new()
	var error := image.load(absolute_path)
	if error != OK:
		push_warning("No se pudo leer la textura: " + resource_path)
		return null
	var texture := ImageTexture.create_from_image(image)
	_cache[resource_path] = texture
	return texture
