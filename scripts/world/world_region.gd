class_name WorldRegion
extends Resource
## A named stretch of the world, shown at the top of the screen while the player is in
## it: its own name, and the larger area it belongs to. It may have its own trees.

@export var name: String = ""
@export var area: String = ""
## Its own trees (e.g. a birch forest's birches), picked by the same variant roll as the
## world's own (GeneratedWorld.tree_textures). Empty: the world's own trees.
@export var tree_textures: Array[Texture2D] = []
## Share of its trees that are its own (the rest the world's own), well inside it; near
## its edges it blends with the next region's (see the level's region_tree_blend).
@export_range(0.0, 1.0) var tree_share: float = 0.95
