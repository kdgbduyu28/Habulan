class_name PressClassifier
extends RefCounted
## Tap vs hold: a press shorter than `hold` seconds (default HOLD) is light, otherwise heavy.

const HOLD := 0.35


static func classify(duration: float, hold: float = HOLD) -> String:
	return "light" if duration < hold else "heavy"
