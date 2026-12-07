class_name GroundProbe
extends RefCounted
## The rule for things dropped or lying in the world (coins, droppings, later loot): they
## rest on the ground under their own center, never hanging past an edge. [method below]
## casts a ray straight down from a point and reports the first surface it meets, and
## the draw depth of things lying there.

## Physics layers things rest on (terrain and crates).
const GROUND_MASK: int = 1


## The surface straight below [param at] (world), within [param max_drop] px: a dictionary
## with "position" (the hit point), "collider" and "stand_z" (draw depth of things lying
## there: the surface's "stand_z" metadata, 0 for the ground), or empty if none. With
## [param from_inside], a start inside something solid counts as a hit right there
## ("inside" true).
static func below(space: PhysicsDirectSpaceState2D, at: Vector2, max_drop: float = 4000.0,
		mask: int = GROUND_MASK, exclude: Array[RID] = [], from_inside: bool = false) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(at, at + Vector2(0.0, max_drop), mask, exclude)
	query.hit_from_inside = from_inside
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return {}
	var collider: Object = hit.collider
	hit["stand_z"] = int(collider.get_meta(&"stand_z", 0)) if collider != null else 0
	hit["inside"] = from_inside and (hit.normal as Vector2) == Vector2.ZERO
	return hit


## Whether shape [param shape_index] of [param other] is one-way (a crate or mesa top:
## solid from above only).
static func is_one_way(other: CollisionObject2D, shape_index: int) -> bool:
	var owner_id: int = other.shape_find_owner(shape_index)
	if owner_id < 0:
		return false
	if other.is_shape_owner_one_way_collision_enabled(owner_id):
		return true
	var shape_owner: Object = other.shape_owner_get_owner(owner_id)
	return shape_owner is CollisionShape2D and (shape_owner as CollisionShape2D).one_way_collision
