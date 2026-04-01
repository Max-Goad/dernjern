# Note: Replace UID when copying from template
@icon("uid://ddjw4kyq1rqmn")
class_name NavDestination extends Area2D

#region Variables
@export var selectable: bool = true: set = _set_selectable
@export var collision: CollisionShape2D
@export var triggers: Triggers

@export_group("Slots")
@export_range(1, 9, 1) var slot_num: int = 4
var _slots: Array[NavPawn] = []

@export_group("Optional")
@export var display_name: String : set = _set_display_name
@export var name_label: Label

var index: int = -1

signal selected(dest)

func _ready() -> void:
	if display_name.is_empty():
		# By default, use the node's name
		display_name = self.name
	else:
		# Force update
		display_name = display_name
	_slots.resize(slot_num)

func reach():
	triggers.execute()

## Returns the Rect2 representing the boundaries of this destination
## NOTE: The rect's position is relative to the destination's position.
func get_bounding_rect() -> Rect2:
	return collision.shape.get_rect()

## Returns whether this destination has any empty slots
func has_available_slots() -> bool:
	for pawn in _slots:
		if pawn == null:
			return true
	return false

## Returns all slots (null or otherwise)
func slots() -> Array[NavPawn]:
	return _slots

## Returns all non-null slots (indices not preserved)
func filled_slots() -> Array[NavPawn]:
	return _slots.filter(func(p): return p != null)

## Inserts a pawn into the first available slot
## Returns the index that the pawn was slotted into
func insert_into_slot(pawn: NavPawn) -> int:
	assert(has_available_slots(), "Can't insert into a full destination!")
	for i in _slots.size():
		if _slots[i] == null:
			_slots[i] = pawn
			return i
	# Should never reach here
	return -1

## Removes a pawn from the slot it occupies
## Returns the index that the pawn was removed from
func remove_from_slot(pawn: NavPawn):
	assert(slots().has(pawn), "Can't remove unknown pawn from slot")
	for i in _slots.size():
		if _slots[i] == pawn:
			_slots[i] = null
			return i
	# Should never reach here
	return -1

func _input_event(_viewport: Viewport, event: InputEvent, _shape_idx: int) -> void:
	if (event is InputEventMouseButton
	and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]
	and event.is_released()
	and selectable):
		selected.emit(self)

func _set_selectable(value: bool):
	selectable = value
	if is_instance_valid(collision):
		collision.disabled = not value

func _set_display_name(value: String):
	display_name = value
	if is_instance_valid(name_label):
		name_label.text = value
