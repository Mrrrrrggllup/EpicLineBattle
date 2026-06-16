extends Node2D

var amount: float = 0.0

func _ready() -> void:
	$Label.text = "-%d" % [roundi(amount)]
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position:y", position.y - 40.0, 0.7)
	tween.tween_property(self, "modulate:a", 0.0, 0.7)
	tween.finished.connect(queue_free)
