class_name ScrollbarSkin
extends RefCounted

## Applies the shared terminal-style skin to a ScrollContainer's vertical bar.

static func apply(scroll: ScrollContainer, track: Texture2D, grabber: Texture2D) -> void:
	assert(track != null, "ScrollbarSkin: track texture is not assigned")
	assert(grabber != null, "ScrollbarSkin: grabber texture is not assigned")
	var bar: ScrollBar = scroll.get_v_scroll_bar()
	bar.use_parent_material = true
	var track_style := _make_track_style(track)
	var grabber_style := _make_grabber_style(grabber)
	bar.add_theme_stylebox_override("scroll", track_style)
	bar.add_theme_stylebox_override("scroll_focus", track_style)
	bar.add_theme_stylebox_override("grabber", grabber_style)
	bar.add_theme_stylebox_override("grabber_highlight", grabber_style)
	bar.add_theme_stylebox_override("grabber_pressed", grabber_style)


static func _make_track_style(track: Texture2D) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = track
	style.texture_margin_left = 3.0
	style.texture_margin_right = 3.0
	style.texture_margin_top = 3.0
	style.texture_margin_bottom = 3.0
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.content_margin_left = 6.0
	style.content_margin_right = 6.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	style.expand_margin_left = 0.0
	style.expand_margin_right = 0.0
	style.expand_margin_top = 0.0
	style.expand_margin_bottom = 0.0
	return style


static func _make_grabber_style(grabber: Texture2D) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = grabber
	style.texture_margin_left = 1.0
	style.texture_margin_right = 1.0
	style.texture_margin_top = 1.0
	style.texture_margin_bottom = 1.0
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.expand_margin_left = -1.0
	style.expand_margin_right = -1.0
	style.expand_margin_top = 0.0
	style.expand_margin_bottom = 0.0
	return style
