class_name RagdollSettings
extends Resource
## Tunables for [PhysicsRagdoll]: the body parts (mass, size, joint limits, damping) and
## the solver, hits, ground and settling. All data, no code (see docs/tech/characters.md,
## "Physics ragdoll").

## One entry per rig bone. Order doesn't matter (the rig's bone order is used).
@export var parts: Array[RagdollPart] = []

@export_group("Bodies")
## Total mass (kg-ish units) the parts' shares add up to.
@export var total_mass: float = 70.0
## Gravity (px/s²); the characters use 2400.
@export var gravity: float = 2400.0

@export_group("Solver")
## Substeps per physics tick, and constraint passes per substep (more: stiffer, slower).
@export_range(1, 32) var substeps: int = 6
@export_range(1, 32) var iterations: int = 12
## Stop a substep's passes early, after at least min_iterations, once no pass corrects
## anything by more than converged_px (px): a body at rest converges in a few.
@export_range(1, 32) var min_iterations: int = 4
@export var converged_px: float = 0.02
## Physics layers the parts lie on (the world). Parts never collide with each other.
@export_flags_2d_physics var collision_mask: int = 1
## Extra reach (px) when looking for ground under the parts each tick.
@export var contact_margin: float = 2.0
## Ground friction (Coulomb, scaled by how hard the ground pushed the part back): static
## friction holds a touching point in place within the solver passes while that takes less
## than static_friction × the push (or it slid under static_slip px this substep); sliding
## friction slows it by dynamic_friction × the push, on the velocities after each substep.
@export var static_friction: float = 0.9
@export var dynamic_friction: float = 0.6
@export var static_slip: float = 0.05
## Bounce off the ground: the share of a part's speed into the ground it keeps going back
## out (0: none). Also removes the bounce the solver's own push-outs would add.
@export_range(0.0, 1.0) var contact_restitution: float = 0.0
## Joint friction (1/s): how fast the spin difference between two joined parts dies away,
## so a dangling limb stops swinging (a dead arm doesn't pendulum for seconds). Doesn't slow
## the body as a whole.
@export var joint_damping: float = 4.0
## Joint friction once the body has landed (a body lying down goes limp, not floppy: a
## dangling forearm stops swinging instead of pendulum-ing for seconds).
@export var landed_joint_damping: float = 10.0
## Share of a joint's excess past its limit corrected per solver pass (1: hard limits).
## Below 1 the limits give a little where the ground, a limit and a pin can't all hold (a
## planted foot or hand), instead of the pin opening.
@export_range(0.05, 1.0) var limit_stiffness: float = 1.0
## Past a joint limit by more than this (degrees) counts as a violation (debug overlay).
@export var limit_slack: float = 0.5

@export_group("Hits")
## Share of the killing hit's push given at the hit point on the part that was hit (the
## rest moves the whole body), so it spins and buckles as well as flies.
@export_range(0.0, 1.0) var hit_local_share: float = 0.45
## The most speed (px/s) the local part of a hit gives the part it lands on by itself.
@export var max_part_hit_speed: float = 300.0
## Multipliers on the push: a headshot, and a heavy weapon (on top of its own knockback).
@export var headshot_scale: float = 1.6
@export var heavy_scale: float = 1.0
## Speed limits for every part (px/s, rad/s).
@export var max_speed: float = 1600.0
@export var max_spin: float = 30.0

@export_group("Settling")
## Once a part has touched the ground, its damping rises to these.
@export var grounded_linear_damp: float = 1.0
@export var grounded_angular_damp: float = 2.0
## Each part sleeps on its own: once the body has landed and the part stayed slower than
## part_sleep_speed (px/s) and part_sleep_spin (rad/s) for part_sleep_time (s), its
## velocity is cleared every substep, until something moves it faster than wake_speed.
@export var part_sleep_speed: float = 20.0
@export var part_sleep_spin: float = 1.0
@export var part_sleep_time: float = 0.15
@export var wake_speed: float = 60.0
## At rest: every part slower than rest_speed (px/s) and rest_spin (rad/s) for rest_hold
## seconds after the body first touched the ground. Then it stops simulating.
@export var rest_speed: float = 8.0
@export var rest_spin: float = 0.3
@export var rest_hold: float = 0.25
## Give up and stop after this long (s), whatever happens.
@export var max_time: float = 6.0
## Most ragdolls simulating at once; when another starts, the oldest stops.
@export var max_active: int = 8

@export_group("Impacts")
## A part hitting the ground or a wall faster than impact_speed (px/s, into the surface)
## raises a dust impact (HumanoidRig.notify_impact), full strength at impact_full_speed.
## Each part at most once per impact_cooldown (s); the whole body at most once per
## impact_gap (s).
@export var impact_speed: float = 280.0
@export var impact_full_speed: float = 1100.0
@export var impact_cooldown: float = 0.35
@export var impact_gap: float = 0.08


## The part for [param bone], or null.
func get_part(bone: StringName) -> RagdollPart:
	for part: RagdollPart in parts:
		if part.bone == bone:
			return part
	return null
