@tool
class_name ChangeSceneTrigger extends Trigger

@export var action = Scene.Action.PUSH : set = _set_action
@export var scene: PackedScene

func execute():
	match action:
		Scene.Action.PUSH:
			Scene.push_scene(scene.resource_path)
		Scene.Action.POP:
			Scene.pop_scene()
		Scene.Action.CHANGE:
			Scene.change_scene(scene.resource_path)

func _validate_property(property: Dictionary) -> void:
	if property.name == "scene" and action == Scene.Action.POP:
		property.usage = PROPERTY_USAGE_NO_EDITOR

func _set_action(value):
	action = value
	notify_property_list_changed()
