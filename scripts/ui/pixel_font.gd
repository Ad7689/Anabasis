extends RefCounted
## A 5 by 7 pixel font built in code, so the game needs no font files.
## Each glyph is five columns of bits, top row in the lowest bit.

const SIZE := 8
const CODES := "0000000000 00005F0000 0007000700 147F147F14 242A7F2A12 2313086462 3649562050 0008070300 001C224100 0041221C00 2A1C7F1C2A 08083E0808 0080703000 0808080808 0000606000 2010080402 " \
	+ "3E5149453E 00427F4000 7249494946 2141494D33 1814127F10 2745454539 3C4A494931 4121110907 3649494936 464949291E 0000140000 0040340000 0008142241 1414141414 0041221408 0201590906 3E415D594E " \
	+ "7C1211127C 7F49494936 3E41414122 7F4141413E 7F49494941 7F09090901 3E41415173 7F0808087F 00417F4100 2040413F01 7F08142241 7F40404040 7F021C027F 7F0408107F 3E4141413E 7F09090906 3E4151215E 7F09192946 2649494932 03017F0103 3F4040403F 1F2040201F 3F4038403F 6314081463 0304780403 6159494D43 " \
	+ "007F414141 0204081020 004141417F 0402010204 4040404040 0003070800 " \
	+ "2054547840 7F28444438 3844444428 384444287F 3854545418 00087E0902 18A4A49C78 7F08040478 00447D4000 2040403D00 7F10284400 00417F4000 7C04780478 7C08040478 3844444438 FC18242418 18242418FC 7C08040408 4854545424 04043F4424 3C4040207C 1C2040201C 3C4030403C 4428102844 4C9090907C 4464544C44 " \
	+ "0008364100 0000770000 0041360800 0201020402"
const EXTRA := {0x201C: "0601000601", 0x201D: "0403000403", 0x2019: "0008070300", 0xB7: "0000180000", 0xD7: "2214081422", 0x2212: "0808080808", 0x2026: "4000400040", 0x25B8: "007F3E1C08", 0x25BE: "0C1C3C1C0C"}


static func build() -> FontFile:
	var glyphs := {}
	var rows := CODES.split(" ", false)
	for i in rows.size():
		glyphs[32 + i] = rows[i]
	glyphs.merge(EXTRA)
	var image := Image.create(glyphs.size() * 7, 10, false, Image.FORMAT_LA8)
	var f := FontFile.new()
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.fixed_size = SIZE
	f.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	f.allow_system_fallback = false
	var key := Vector2i(SIZE, 0)
	f.set_cache_ascent(0, SIZE, 7)
	f.set_cache_descent(0, SIZE, 1)
	var x := 1
	var places := {}
	for code in glyphs:
		var bits: Array = range(5).map(func(i): return glyphs[code].substr(i * 2, 2).hex_to_int())
		while bits.size() > 1 and bits[0] == 0 and code != 32:
			bits.pop_front()
		while bits.size() > 1 and bits[-1] == 0 and code != 32:
			bits.pop_back()
		for i in bits.size():
			for j in 8:
				if bits[i] >> j & 1:
					image.set_pixel(x + i, 1 + j, Color.WHITE)
		places[code] = Rect2(x, 1, bits.size(), 8)
		x += 7
	f.set_texture_image(0, key, 0, image)
	for code in places:
		var r: Rect2 = places[code]
		f.set_glyph_advance(0, SIZE, code, Vector2(3 if code == 32 else r.size.x + 1, 0))
		f.set_glyph_offset(0, key, code, Vector2(0, -7))
		f.set_glyph_size(0, key, code, r.size)
		f.set_glyph_uv_rect(0, key, code, r)
		f.set_glyph_texture_idx(0, key, code, 0)
	return f
