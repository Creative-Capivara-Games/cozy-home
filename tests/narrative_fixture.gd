extends RefCounted

# Test-only delivery must parse against the approved baseline. Select an
# exact contract from the runtime resource, never accept either schema.
const EPISODE := "res://scripts/domain/episode_definition.gd"
const PALETTE := "res://scripts/domain/paint_palette.gd"


static func available() -> bool:
	return ResourceLoader.exists(EPISODE)


static func schema_version() -> int:
	if ResourceLoader.exists(PALETTE):
		return 3
	return 2 if available() else 1


static func has_street() -> bool:
	return ResourceLoader.exists("res://scripts/domain/residence_definition.gd")
