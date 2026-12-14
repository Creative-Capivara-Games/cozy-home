extends RefCounted

# Test-only delivery must parse against the approved baseline. Select an
# exact contract from the runtime resource, never accept either schema.
const EPISODE := "res://scripts/domain/episode_definition.gd"


static func available() -> bool:
	return ResourceLoader.exists(EPISODE)


static func schema_version() -> int:
	return 2 if available() else 1
