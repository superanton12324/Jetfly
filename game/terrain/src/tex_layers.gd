extends Resource
## Compressed layers of a texture array. Texture2DArray itself does not keep its pictures when saved.
@export var layers: Array[Image] = []

func make() -> Texture2DArray:
	var t := Texture2DArray.new()
	t.create_from_images(layers)
	return t
