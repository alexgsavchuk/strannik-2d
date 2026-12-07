class_name RagdollHit
extends RefCounted
## The hit that killed a character, as a [PhysicsRagdoll] takes it: where it landed, how
## hard (the speed it would give the whole body), and what kind of hit it was. Melee hits
## are turned into this by the NPC; guns and explosions will make their own.

enum Kind { MELEE, SHOT, HEAVY, EXPLOSION }

## World point of impact (for an explosion: its center).
var point: Vector2
## Speed (px/s, world) the hit would give the whole body; its direction is the push.
var velocity: Vector2
var kind: Kind = Kind.MELEE
## Forced headshot (otherwise a hit landing on the head counts as one).
var headshot: bool = false


static func make(at: Vector2, push: Vector2, hit_kind: Kind = Kind.MELEE) -> RagdollHit:
	var hit := RagdollHit.new()
	hit.point = at
	hit.velocity = push
	hit.kind = hit_kind
	return hit
