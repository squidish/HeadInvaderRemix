class_name ImageTools
extends RefCounted
## Helpers the designer uses to turn any picture into a good head.

const MAX_SIDE := 640


## Converts to RGBA and shrinks big photos so they stay quick to work with.
static func normalize(src: Image) -> Image:
	var img := src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var s := img.get_size()
	var longest := maxi(s.x, s.y)
	if longest > MAX_SIDE:
		var k := float(MAX_SIDE) / longest
		img.resize(maxi(1, int(s.x * k)), maxi(1, int(s.y * k)), Image.INTERPOLATE_LANCZOS)
	return img


## Magic-wand background removal: flood-fills from every edge pixel through
## colours similar to the corners, and makes them transparent.
static func remove_background(src: Image, tolerance: float) -> Image:
	var img := src.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()
	var seeds: Array[Color] = []
	for p in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, h - 1), Vector2i(w - 1, h - 1)]:
		seeds.append(img.get_pixelv(p))
	var tol := tolerance * tolerance * 3.0
	var visited := PackedByteArray()
	visited.resize(w * h)
	var queue := PackedInt32Array()
	for x in w:
		queue.append(x)
		queue.append((h - 1) * w + x)
	for y in h:
		queue.append(y * w)
		queue.append(y * w + w - 1)
	var head := 0
	while head < queue.size():
		var idx := queue[head]
		head += 1
		if visited[idx]:
			continue
		visited[idx] = 1
		var o := idx * 4
		if data[o + 3] < 10:
			pass
		else:
			var r := data[o] / 255.0
			var g := data[o + 1] / 255.0
			var b := data[o + 2] / 255.0
			var close := false
			for c in seeds:
				var d := (r - c.r) * (r - c.r) + (g - c.g) * (g - c.g) + (b - c.b) * (b - c.b)
				if d <= tol:
					close = true
					break
			if not close:
				continue
			data[o + 3] = 0
		var x := idx % w
		var y := idx / w
		if x > 0: queue.append(idx - 1)
		if x < w - 1: queue.append(idx + 1)
		if y > 0: queue.append(idx - w)
		if y < h - 1: queue.append(idx + w)
	var out := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
	return trim(out)


## Cuts the picture to a circle (handy for webcam photos and selfies).
static func crop_circle(src: Image) -> Image:
	var img := src.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var s := img.get_size()
	var d := mini(s.x, s.y)
	var square := img.get_region(Rect2i((s.x - d) / 2, (s.y - d) / 2, d, d))
	var c := Vector2(d, d) * 0.5
	var r := d * 0.5
	for y in d:
		for x in d:
			var dist := Vector2(x + 0.5, y + 0.5).distance_to(c)
			if dist > r:
				square.set_pixel(x, y, Color(0, 0, 0, 0))
			elif dist > r - 1.5:
				var px := square.get_pixel(x, y)
				px.a *= (r - dist) / 1.5
				square.set_pixel(x, y, px)
	return square


## Chunky pixel-art look, to match the built-in heads.
static func pixelate(src: Image, rows := 110) -> Image:
	var img := src.duplicate() as Image
	var s := img.get_size()
	var k := float(rows) / s.y
	img.resize(maxi(1, int(s.x * k)), rows, Image.INTERPOLATE_BILINEAR)
	# Crisp edges: alpha is either on or off.
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x, y)
			p.a = 1.0 if p.a > 0.5 else 0.0
			img.set_pixel(x, y, p)
	img.resize(int(img.get_width() / k), s.y, Image.INTERPOLATE_NEAREST)
	return img


## Removes empty transparent borders.
static func trim(src: Image) -> Image:
	var used := src.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0 or used.size == src.get_size():
		return src
	return src.get_region(used)
