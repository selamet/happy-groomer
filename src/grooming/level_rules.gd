class_name LevelRules
extends RefCounted
## Rules that decide when a grooming job is done.

## Past this share the remaining scraps clear by themselves, so the player never
## hunts for the last bit of fur.
const COMPLETE_AT := 0.95


static func is_complete(progress: float) -> bool:
	return progress >= COMPLETE_AT
