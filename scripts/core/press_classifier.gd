class_name PressClassifier
extends RefCounted
## Tap vs hold: a press shorter than HOLD seconds is light, otherwise heavy.

const HOLD := 0.35


static func classify(duration: float) -> String:
	return "light" if duration < HOLD else "heavy"
