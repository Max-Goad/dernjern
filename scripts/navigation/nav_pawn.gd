# Note: Replace UID when copying from template
@icon("uid://caotv31fjq3l3")
class_name NavPawn extends Sprite2D

## The options for how the target size should be interpreted
enum TargetSizeOption
{
	## The target size will be ignored and the scale will be set to `(1.0, 1.0)`
	DISABLED,
	## The sprite will resize such that the width matches the target size
	WIDTH,
	## The sprite will resize such that the height matches the target size
	HEIGHT,
	## The sprite will resize such that the smallest of the width or height matches the target size
	SMALLEST,
	## The sprite will resize such that the largest of the width or height matches the target size
	LARGEST,
}

#region Variables
@export_range(0.5, 4.0) var move_speed : float = 1.0
@export var target_size := 0.0
@export var target_size_option := TargetSizeOption.DISABLED

var path: Path2D
var follow: PathFollow2D
var moving : bool
var direction: Vector2
var destination: NavDestination
#endregion

#region Signals
signal reached_destination
#endregion

#region Engine Functions
func _ready():
	_instantiate_path()
	_reset()

func _process(delta):
	if moving:
		if follow.progress_ratio >= 1.0 or self.position == destination.position:
			_reach_destination()
		else:
			follow.progress += move_speed * 250 * delta
			position = follow.position
			direction = _determine_direction()
#endregion

#region Public Functions
func at_destination(d: NavDestination) -> bool:
	return not moving and self.position == d.position

func initiate_move(p: Array[NavDestination]):
	# If we have no path it means the destination is unreachable.
	# Do nothing.
	if not p:
		return

	# Create curve from path
	path.curve.clear_points()
	# If we're not at a destination, add our current position at the start
	if position != p.front().position:
		path.curve.add_point(position)
	for d in p:
		path.curve.add_point(d.position)
	#
	follow.progress = 0
	destination = p.back()
	moving = true

func move_instantly(d: NavDestination):
	initiate_move([d])
	self.position = destination.position

func get_base_scale() -> Vector2:
	var new_scale = 1.0
	match target_size_option:
		TargetSizeOption.DISABLED:
			pass
		TargetSizeOption.WIDTH:
			new_scale = _get_scale_ratio(texture.get_width(), target_size)
		TargetSizeOption.HEIGHT:
			new_scale = _get_scale_ratio(texture.get_height(), target_size)
		TargetSizeOption.SMALLEST:
			var smallest = min(texture.get_width(), texture.get_height())
			new_scale = _get_scale_ratio(smallest, target_size)
		TargetSizeOption.LARGEST:
			var smallest = max(texture.get_width(), texture.get_height())
			new_scale = _get_scale_ratio(smallest, target_size)
	return Vector2(new_scale, new_scale)

#endregion

#region Private Functions
func _instantiate_path():
	self.path = Path2D.new()
	self.path.curve = Curve2D.new()
	add_child(self.path)
	self.follow = PathFollow2D.new()
	self.follow.loop = false
	self.path.add_child(self.follow)

func _get_scale_ratio(current: float, target: float) -> float:
	if current <= 0.0:
		return 1.0
	return target / current

func _reset():
	path.curve.clear_points()
	follow.progress = 0
	moving = false
	direction = Vector2.ZERO

func _determine_direction() -> Vector2:
	var original_progress = follow.progress
	var original_position = follow.position
	follow.progress += 5
	var predicted_position = follow.position
	follow.progress = original_progress
	return (predicted_position - original_position).normalized()

func _reach_destination():
	reached_destination.emit(self.destination)
	_reset()
#endregion
