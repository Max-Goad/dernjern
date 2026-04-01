class_name TextboxTrigger extends Trigger

@export_multiline var text: String = ""
@export_range(0.0, 10.0) var timeout: float = 0.0
@export var settings: LabelSettings
@export var text_speed: float = 0.0
@export var canvas: CanvasLayer = null

const textbox_scene = preload("res://resources/ui/textbox.tscn")

func execute():
	var textbox: Textbox = textbox_scene.instantiate()
	textbox.text = text
	textbox.timeout = timeout
	textbox.settings = settings
	textbox.text_speed = text_speed
	if canvas == null:
		canvas = get_tree().get_first_node_in_group("ui_canvas")
	if canvas == null:
		push_error("TextboxTrigger: Can't find UI Canvas")
		get_tree().current_scene.add_child(textbox)
	else:
		canvas.add_child(textbox)
	textbox.start()
	await textbox.complete
