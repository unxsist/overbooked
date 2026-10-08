class_name Billboard
extends Sprite3D
## Pixel-perfect billboard sprite helper (icons, bubbles, bars).

const PX := 0.036


static func make(t: Texture2D, px := PX) -> Billboard:
	var b := Billboard.new()
	b.texture = t
	b.pixel_size = px
	b.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	b.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	b.shaded = false
	b.no_depth_test = true
	b.render_priority = 10
	b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	return b
