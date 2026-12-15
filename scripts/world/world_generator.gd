class_name WorldGenerator
extends RefCounted
## Turns a seed and a [WorldGenSettings] into a [WorldLayout]. Deterministic, touches no nodes.
## A layout is one segment of the endless world: it starts at [param start_row] and is flat
## for safe_columns at both ends, so segments join seamlessly (see [method WorldLayout.mirrored]
## for one joined on the left).

enum Feature { FLAT, STEP, CLIFF, GAP }

## Cliffs are at most this much taller than a jump, so one crate stack always bridges them.
const MAX_CLIFF_EXTRA_ROWS: int = 2

var _settings: WorldGenSettings
var _rng: RandomNumberGenerator
var _layout: WorldLayout
## Columns already holding crates (int -> true).
var _crate_columns: Dictionary[int, bool] = {}


func generate(settings: WorldGenSettings, world_seed: int, start_row: int = 0) -> WorldLayout:
	_settings = settings
	_rng = RandomNumberGenerator.new()
	_rng.seed = world_seed
	_crate_columns.clear()
	_layout = WorldLayout.new()
	_layout.world_seed = world_seed
	_layout.bottom_row = settings.bottom_row

	_build_surface(clampi(start_row, settings.min_row, settings.max_row))
	_place_cliff_crates()
	_place_decorative_crates()
	_place_mesas()
	_place_plants(_layout.bushes, _settings.bush_chance, _settings.mesa_bush_chance, 1,
		Vector2(_settings.bush_scale_min, _settings.bush_scale_max))
	_place_plants(_layout.trees, _settings.tree_chance, _settings.mesa_tree_chance, _settings.tree_spacing,
		Vector2(_settings.tree_scale_min, _settings.tree_scale_max))
	_build_hills(world_seed)
	return _layout


# --- Terrain ---------------------------------------------------------------

func _build_surface(start_row: int) -> void:
	var row: int = start_row
	_append_columns(_settings.safe_columns, row)
	# Room for the widest pit, the widest plateau and the end zone.
	var reserve: int = _settings.max_gap_columns + _settings.plateau_max + _settings.safe_columns
	while _settings.width - _layout.width() >= reserve:
		match _pick_feature():
			Feature.STEP:
				row = _shift_row(row, _rng.randi_range(1, _settings.max_jump_rows))
			Feature.CLIFF:
				row = _shift_row(row, _settings.max_jump_rows + _rng.randi_range(1, MAX_CLIFF_EXTRA_ROWS))
			Feature.GAP:
				# A pit with a floor: jump it, or drop in and climb out either side.
				var gap_width: int = _rng.randi_range(2, _settings.max_gap_columns)
				var left: int = row
				row = _shift_row(row, _rng.randi_range(0, 1))
				_append_columns(gap_width, _pit_floor(left, row))
		_append_columns(_rng.randi_range(_settings.plateau_min, _settings.plateau_max), row)
	_append_columns(_settings.width - _layout.width(), row)


## Floor row of a pit between rims at rows [param left] and [param right]: a little below
## the lower rim (pit_depth_min..max rows), never deeper than a jump below the higher one,
## so it can always be climbed out of.
func _pit_floor(left: int, right: int) -> int:
	var lower_rim: int = maxi(left, right)
	var higher_rim: int = mini(left, right)
	var depth: int = _rng.randi_range(_settings.pit_depth_min, _settings.pit_depth_max)
	return mini(lower_rim + depth, higher_rim + _settings.max_jump_rows)


func _append_columns(count: int, row: int) -> void:
	for i: int in count:
		_layout.surface.append(row)


func _pick_feature() -> Feature:
	var weights := PackedFloat32Array([
		_settings.flat_weight, _settings.step_weight, _settings.cliff_weight, _settings.gap_weight,
	])
	return _rng.rand_weighted(weights) as Feature


## Moves up or down by [param amount], turning around at the height limits.
func _shift_row(row: int, amount: int) -> int:
	var delta: int = amount if _rng.randf() < 0.5 else -amount
	if row + delta < _settings.min_row or row + delta > _settings.max_row:
		delta = -delta
	return clampi(row + delta, _settings.min_row, _settings.max_row)


# --- Crates ----------------------------------------------------------------

## Stacks crates at the foot of every cliff too tall to jump, so it can be climbed.
func _place_cliff_crates() -> void:
	for column: int in range(1, _layout.width()):
		if not _layout.has_ground(column) or not _layout.has_ground(column - 1):
			continue
		var left: int = _layout.surface[column - 1]
		var right: int = _layout.surface[column]
		var extra: int = absi(left - right) - _settings.max_jump_rows
		if extra <= 0:
			continue
		var foot: int = column - 1 if left > right else column
		_stack_crates(foot, extra)
		if extra > 1:
			_stack_crates(foot + (-1 if left > right else 1), extra - 1)


func _place_decorative_crates() -> void:
	for plateau: Vector2i in _plateaus():
		if plateau.y < 6 or _rng.randf() >= _settings.crate_chance:
			continue
		var column: int = plateau.x + _rng.randi_range(2, plateau.y - 3)
		# Stay clear of cliff crates, so stacks never merge into a taller wall.
		if _has_crates_between(column - 1, column + 2):
			continue
		_stack_crates(column, 1)
		if _rng.randf() < 0.4:
			_stack_crates(column + 1, _rng.randi_range(1, mini(2, _settings.max_jump_rows)))


func _stack_crates(column: int, count: int) -> void:
	_crate_columns[column] = true
	for i: int in count:
		_layout.crates.append(Vector2i(column, _layout.surface[column] - 1 - i))


func _has_crates_between(first: int, last: int) -> bool:
	for column: int in range(first, last + 1):
		if _crate_columns.has(column):
			return true
	return false


## Runs of equal-height ground as (first column, length).
func _plateaus() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var start: int = 0
	for column: int in range(1, _layout.width() + 1):
		if column < _layout.width() and _layout.surface[column] == _layout.surface[start]:
			continue
		if _layout.has_ground(start):
			result.append(Vector2i(start, column - start))
		start = column
	return result


# --- Mesas -----------------------------------------------------------------

func _place_mesas() -> void:
	var column: int = _settings.safe_columns + 2
	var end: int = _layout.width() - _settings.safe_columns
	while column < end:
		var mesa: WorldLayout.Mesa = null
		if _rng.randf() < _settings.mesa_chance:
			mesa = _try_mesa(column, _mesa_width(), 0, WorldLayout.GAP)
		if mesa == null:
			column += _rng.randi_range(2, 4)
			continue
		if _rng.randf() < _settings.second_tier_chance:
			var offset: int = _rng.randi_range(1, mesa.width - 1)
			_try_mesa(mesa.first_column + offset, _mesa_width(), 1, mesa.top_row)
		column = mesa.last_column() + _rng.randi_range(4, 9)


func _mesa_width() -> int:
	return _rng.randi_range(_settings.mesa_width_min, _settings.mesa_width_max)


## Adds a mesa one jump above the ground, or above [param base_row] for higher tiers.
## Returns null where it would cross a pit, crowd the ground, be out of reach, or sit level
## with a mesa of the other depth less than mesa_level_gap columns away.
func _try_mesa(first: int, mesa_width: int, tier: int, base_row: int) -> WorldLayout.Mesa:
	var last: int = first + mesa_width - 1
	if first < _settings.safe_columns + 2 or last >= _layout.width() - _settings.safe_columns - 2:
		return null
	for other: WorldLayout.Mesa in _layout.mesas:
		if other.tier == tier and first <= other.last_column() + 1 and other.first_column <= last + 1:
			return null
	var highest: int = WorldLayout.GAP
	for column: int in range(first - 1, last + 2):
		if not _layout.has_ground(column):
			return null
		highest = mini(highest, _layout.surface[column])
	var top: int = mini(highest, base_row) - _settings.max_jump_rows
	if tier > 0 and base_row - top > _settings.max_jump_rows:
		return null
	for crate: Vector2i in _layout.crates:
		if crate.x >= first - 1 and crate.x <= last + 1 and crate.y <= top:
			return null
	# A mesa of the other depth at the same height would read as one shelf: keep a gap.
	var gap: int = _settings.mesa_level_gap
	for other: WorldLayout.Mesa in _layout.mesas:
		if other.tier != tier and other.top_row == top and first <= other.last_column() + gap and other.first_column <= last + gap:
			return null
	var mesa := WorldLayout.Mesa.new()
	mesa.first_column = first
	mesa.width = mesa_width
	mesa.top_row = top
	mesa.tier = tier
	_layout.mesas.append(mesa)
	return mesa


# --- Hills -----------------------------------------------------------------

## Bends the ground and mesa tops into hills (see WorldGenSettings, Hills). Its own
## random sequence, so the rest of a seed's world is the same with or without hills.
func _build_hills(world_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed * 31 + 7
	var corners: int = _layout.width() + 1
	# Edges: corners where the surface height changes (and the world's ends).
	var edges: Array[int] = [0, corners - 1]
	for c: int in range(1, corners - 1):
		if _layout.surface[c - 1] != _layout.surface[c]:
			edges.append(c)
	var noise: PackedFloat32Array = _hill_noise(rng, corners)
	_layout.ground_lift = PackedFloat32Array()
	_layout.ground_lift.resize(corners)
	for c: int in corners:
		var n: float = noise[c] * _taper(c, edges)
		_layout.ground_lift[c] = n * (_settings.hill_height if n > 0.0 else _settings.hill_dip)
	# Crates stand level: both corners of a crate column get their average.
	for column: int in _crate_columns:
		var level: float = (_layout.ground_lift[column] + _layout.ground_lift[column + 1]) * 0.5
		_layout.ground_lift[column] = level
		_layout.ground_lift[column + 1] = level
	# Mesa tops only sag, fading out at their ends.
	_layout.mesa_lift.clear()
	for tier: int in 2:
		var lifts := PackedFloat32Array()
		lifts.resize(corners)
		_layout.mesa_lift.append(lifts)
	var mesa_noise: PackedFloat32Array = _hill_noise(rng, corners)
	for mesa: WorldLayout.Mesa in _layout.mesas:
		var ends: Array[int] = [mesa.first_column, mesa.last_column() + 1]
		for c: int in range(mesa.first_column, mesa.last_column() + 2):
			var sag: float = (mesa_noise[c] * 0.5 + 0.5) * _taper(c, ends)
			_layout.mesa_lift[mesa.tier][c] = -sag * _settings.mesa_sag


## Smooth random values (-1..1) per corner: random heights every hill_period columns,
## eased between.
func _hill_noise(rng: RandomNumberGenerator, corners: int) -> PackedFloat32Array:
	var period: float = maxf(_settings.hill_period, 1.0)
	var phase: float = rng.randf() * period
	var controls := PackedFloat32Array()
	for i: int in ceili((corners + period) / period) + 2:
		controls.append(rng.randf_range(-1.0, 1.0))
	var result := PackedFloat32Array()
	result.resize(corners)
	for c: int in corners:
		var t: float = (float(c) + phase) / period
		var i: int = floori(t)
		result[c] = lerpf(controls[i], controls[i + 1], smoothstep(0.0, 1.0, t - float(i)))
	return result


## 0 at an edge corner, rising to 1 hill_taper columns away from the nearest one.
func _taper(corner: int, edges: Array[int]) -> float:
	var nearest: int = 1 << 30
	for edge: int in edges:
		nearest = mini(nearest, absi(corner - edge))
	return smoothstep(0.0, maxf(_settings.hill_taper, 0.01), float(nearest))


# --- Plants ----------------------------------------------------------------

## Scatters plants over plateaus and mesas. [param scales] is (smallest, largest).
func _place_plants(plants: Array[WorldLayout.Plant], ground_chance: float, mesa_chance: float,
		spacing: int, scales: Vector2) -> void:
	for plateau: Vector2i in _plateaus():
		_scatter(plants, plateau.x, plateau.y, _layout.surface[plateau.x], -1, ground_chance, spacing, scales)
	for mesa: WorldLayout.Mesa in _layout.mesas:
		_scatter(plants, mesa.first_column, mesa.width, mesa.top_row, mesa.tier, mesa_chance, spacing, scales)


func _scatter(plants: Array[WorldLayout.Plant], first: int, count: int, row: int, tier: int,
		chance: float, spacing: int, scales: Vector2) -> void:
	# Keep plants off the outer columns, where the edge art is inset.
	var column: int = first + 1
	while column < first + count - 1:
		var blocked: bool = tier < 0 and _crate_columns.has(column)
		if blocked or _rng.randf() >= chance:
			column += 1
			continue
		var plant := WorldLayout.Plant.new()
		plant.column = column + _rng.randf_range(0.25, 0.75)
		plant.row = row
		plant.variant_roll = _rng.randf()
		plant.scale = _rng.randf_range(scales.x, scales.y)
		plant.tier = tier
		plants.append(plant)
		column += spacing
