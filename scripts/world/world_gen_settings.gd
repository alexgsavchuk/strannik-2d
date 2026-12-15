class_name WorldGenSettings
extends Resource
## Tuning data for [WorldGenerator]. All distances are in tiles; rows grow downward.

@export_group("Extent")
@export_range(40, 2000) var width: int = 240
## Columns per world segment: the world is endless, made of segments added as the player
## nears an end (see worldgen_test.gd).
## Flat, hazard-free columns at each end of a segment, where it joins its neighbor (so a
## join is twice this wide).
@export_range(2, 40) var safe_columns: int = 4
## Highest (smallest) row the ground surface may reach.
@export var min_row: int = -9
## Lowest (largest) row the ground surface may reach.
@export var max_row: int = 7
## Last row filled with dirt.
@export var bottom_row: int = 24

@export_group("Movement budget")
## Tallest rise the player is expected to jump. Taller cliffs get crate steps.
@export_range(1, 6) var max_jump_rows: int = 2
## Widest pit, in columns. The inset edge art adds almost one more tile.
@export_range(2, 8) var max_gap_columns: int = 3
## Pits have a floor this many rows below their lower rim (min and max), so nothing is
## bottomless. Capped at a jump below the higher rim, so every pit can be climbed out of.
@export_range(1, 4) var pit_depth_min: int = 1
@export_range(1, 4) var pit_depth_max: int = 2

@export_group("Terrain")
@export_range(4, 40) var plateau_min: int = 4
@export_range(4, 40) var plateau_max: int = 10
@export_range(0.0, 10.0) var flat_weight: float = 1.0
@export_range(0.0, 10.0) var step_weight: float = 4.0
@export_range(0.0, 10.0) var cliff_weight: float = 1.5
@export_range(0.0, 10.0) var gap_weight: float = 1.5

@export_group("Hills")
## The ground's top is bent up and down into hills between its edges: cliffs, steps,
## pit rims and the world's ends stay level (the bend fades out toward them), and so do
## crate columns, so every jump the generator promises is unchanged. Highest rise and
## deepest dip, in px (not tiles).
@export_range(0.0, 64.0) var hill_height: float = 18.0
@export_range(0.0, 64.0) var hill_dip: float = 6.0
## Columns between random control heights (smaller = bumpier).
@export_range(1.0, 12.0) var hill_period: float = 2.6
## Columns over which the bend fades out toward an edge.
@export_range(0.5, 6.0) var hill_taper: float = 1.5
## Deepest sag (px) of mesa tops. They only sag, never rise, so they stay in jump reach.
@export_range(0.0, 64.0) var mesa_sag: float = 10.0

@export_group("Mesas")
## Chance per attempted spot of a one-way mesa behind the ground.
@export_range(0.0, 1.0) var mesa_chance: float = 0.55
## Chance that a mesa gets a second, taller mesa behind it.
@export_range(0.0, 1.0) var second_tier_chance: float = 0.5
@export_range(3, 12) var mesa_width_min: int = 3
@export_range(3, 12) var mesa_width_max: int = 6
## Fewest empty columns between mesas of different depths whose tops are at the same height
## (closer, they'd look like one continuous shelf).
@export_range(1, 8) var mesa_level_gap: int = 3

@export_group("Props")
## Chance per plateau of a decorative crate stack.
@export_range(0.0, 1.0) var crate_chance: float = 0.3
## Chance per eligible column of a bush.
@export_range(0.0, 1.0) var bush_chance: float = 0.28
@export_range(0.0, 1.0) var mesa_bush_chance: float = 0.15
@export_range(0.1, 3.0) var bush_scale_min: float = 0.6
@export_range(0.1, 3.0) var bush_scale_max: float = 0.9
## Chance per eligible column of a tree.
@export_range(0.0, 1.0) var tree_chance: float = 0.2
@export_range(0.0, 1.0) var mesa_tree_chance: float = 0.06
## Fewest columns between two trees on the same plateau.
@export_range(1, 20) var tree_spacing: int = 2
@export_range(0.1, 3.0) var tree_scale_min: float = 0.64
@export_range(0.1, 3.0) var tree_scale_max: float = 0.86
