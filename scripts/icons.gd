extends RefCounted
## Iconos de interfaz dibujados en código (sin assets externos): cada
## sprite es una imagen de 24x24 construida con primitivas (polígonos,
## discos, arcos y cápsulas) y se cachea la primera vez que se pide.

const SIZE := 24
static var _cache: Dictionary = {}


static func get_tex(name: String) -> Texture2D:
	if _cache.has(name):
		return _cache[name]
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match name:
		"bolt":
			_poly(img, [Vector2(15, 1), Vector2(5, 13), Vector2(11, 13), Vector2(8, 23), Vector2(19, 10), Vector2(13, 10), Vector2(17, 1)], Color8(0xff, 0xc8, 0x3d))
		"rep":
			_poly(img, [Vector2(5, 1), Vector2(10, 1), Vector2(9, 11), Vector2(5, 9)], Color8(0xd9, 0x42, 0x3f))
			_poly(img, [Vector2(14, 1), Vector2(19, 1), Vector2(19, 9), Vector2(15, 11)], Color8(0xd9, 0x42, 0x3f))
			_disc(img, Vector2(12, 15), 7.5, Color8(0xff, 0xc8, 0x3d))
			_ring(img, Vector2(12, 15), 4.5, 5.5, Color8(0xc9, 0x8f, 0x1e))
		"cone":
			_poly(img, [Vector2(12, 2), Vector2(3, 19), Vector2(21, 19)], Color8(0x8a, 0x94, 0xa6))
			_rect(img, Rect2(3, 19, 18, 3), Color8(0x5c, 0x66, 0x78))
			_disc(img, Vector2(12, 19), 2.0, Color8(0x2b, 0x2d, 0x33))
		"magnet":
			_ring_arc(img, Vector2(12, 13), 6.5, 10.0, Color8(0xd9, 0x42, 0x3f), true)
			_rect(img, Rect2(2, 13, 6, 9), Color8(0xd9, 0x42, 0x3f))
			_rect(img, Rect2(16, 13, 6, 9), Color8(0xe8, 0xe8, 0xe8))
		"coil":
			_ring(img, Vector2(12, 12), 6.0, 10.0, Color8(0xe0, 0x8a, 0x3a))
			_ring(img, Vector2(12, 12), 2.5, 4.0, Color8(0xb8, 0x62, 0x22))
		"panel":
			_rect(img, Rect2(3, 3, 18, 18), Color8(0xb9, 0x7a, 0x3f))
			for gy in [7, 11, 15, 19]:
				_rect(img, Rect2(4, gy, 16, 1), Color8(0x8a, 0x55, 0x26))
		"wrench":
			_capsule(img, Vector2(4, 20), Vector2(16, 8), 3.0, Color8(0xc7, 0xcc, 0xd6))
			_ring(img, Vector2(18, 6), 2.5, 5.0, Color8(0xc7, 0xcc, 0xd6))
		"ruler":
			_poly(img, [Vector2(3, 21), Vector2(3, 3), Vector2(19, 21)], Color8(0xe8, 0xc1, 0x5a))
			_poly(img, [Vector2(6, 19), Vector2(6, 9), Vector2(14, 19)], Color8(0xff, 0xf0, 0xd6))
		"lock":
			_ring_arc(img, Vector2(12, 10), 4.0, 6.5, Color8(0xc7, 0xcc, 0xd6), false)
			_rect(img, Rect2(5, 10, 14, 12), Color8(0xc7, 0xcc, 0xd6))
			_disc(img, Vector2(12, 15), 1.8, Color8(0x2b, 0x2d, 0x33))
		"close":
			_capsule(img, Vector2(5, 5), Vector2(19, 19), 1.6, Color8(0xf2, 0xf0, 0xe8))
			_capsule(img, Vector2(19, 5), Vector2(5, 19), 1.6, Color8(0xf2, 0xf0, 0xe8))
	var tex := ImageTexture.create_from_image(img)
	_cache[name] = tex
	return tex


static func _inside_poly(p: Vector2, pts: Array) -> bool:
	return Geometry2D.is_point_in_polygon(p, pts)


static func _poly(img: Image, pts: Array, col: Color) -> void:
	for y in SIZE:
		for x in SIZE:
			if _inside_poly(Vector2(x + 0.5, y + 0.5), pts):
				img.set_pixel(x, y, col)


static func _disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y in SIZE:
		for x in SIZE:
			if Vector2(x + 0.5, y + 0.5).distance_to(c) <= r:
				img.set_pixel(x, y, col)


static func _ring(img: Image, c: Vector2, r_in: float, r_out: float, col: Color) -> void:
	for y in SIZE:
		for x in SIZE:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			if d >= r_in and d <= r_out:
				img.set_pixel(x, y, col)


static func _ring_arc(img: Image, c: Vector2, r_in: float, r_out: float, col: Color, lower_half: bool) -> void:
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(c)
			var in_half := (p.y >= c.y) if lower_half else (p.y <= c.y)
			if d >= r_in and d <= r_out and in_half:
				img.set_pixel(x, y, col)


static func _rect(img: Image, r: Rect2, col: Color) -> void:
	for y in range(int(r.position.y), int(r.end.y)):
		for x in range(int(r.position.x), int(r.end.x)):
			if x >= 0 and y >= 0 and x < SIZE and y < SIZE:
				img.set_pixel(x, y, col)


static func _capsule(img: Image, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x + 0.5, y + 0.5)
			var ab := b - a
			var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			if p.distance_to(a + ab * t) <= w:
				img.set_pixel(x, y, col)
