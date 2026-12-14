extends CanvasLayer
# clanker cuz no time for multiplayer

# hate u AI

var info: Label
var shout: Label
var board: Label
var dot: ColorRect
var shout_left = 0.0

func _ready():
	info = make_label(22)
	shout = make_label(44)
	shout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board = make_label(18)
	dot = ColorRect.new()
	dot.size = Vector2(4, 4)
	dot.color = Color(1, 1, 1, 0.8)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dot)

func make_label(fs: int) -> Label:
	var l = Label.new()
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func _process(delta: float) -> void:
	var vp = get_viewport().get_visible_rect().size
	info.position = Vector2(16, 12)
	shout.size.x = vp.x
	shout.position = Vector2(0, 90)
	board.position = Vector2(16, vp.y - board.size.y - 12)
	dot.position = vp * 0.5 - dot.size * 0.5
	shout_left = maxf(0.0, shout_left - delta)
	shout.visible = shout_left > 0.0

func set_info(t: String) -> void:
	info.text = t

func set_board(t: String) -> void:
	board.text = t
	board.reset_size()

func banner(t: String, time: float = 3.0) -> void:
	shout.text = t
	shout_left = time
