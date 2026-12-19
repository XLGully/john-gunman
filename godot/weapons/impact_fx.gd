class_name ImpactFx
extends RefCounted
## Bullet and body impacts: a crisp flash plus a short particle burst. Everything plays
## through FxPool, which reuses nodes, caps overlap and drops distant detail first.
##
## Colours and sizes here are presentation constants, not gameplay numbers.

const SPARK_COLOR := Color(1.0, 0.72, 0.28)
const DUST_COLOR := Color(0.55, 0.52, 0.48)
const BLOOD_COLOR := Color(0.75, 0.05, 0.08)  # placeholder "blood-ish" red
const BLOOD_DARK := Color(0.45, 0.02, 0.04)
const WALL_POP := Color(1.0, 0.8, 0.45)
const FLESH_POP := Color(1.0, 0.45, 0.3)
const DEATH_POP := Color(1.0, 0.9, 0.7)


## Bullet into a wall / floor / door: a hot pinprick, sparks off the normal, a lick of dust.
static func wall_hit(ctx: Node, pos: Vector3, normal: Vector3, bullet_dir: Vector3) -> void:
	var fx := FxPool.of(ctx)
	if fx == null:
		return
	var refl := bullet_dir.bounce(normal.normalized()).normalized() if normal.length_squared() > 0.0 else normal
	fx.burst(FxPool.Kind.POP, pos + normal * 0.04, normal, WALL_POP, 0.35)
	fx.burst(FxPool.Kind.SPARK, pos, normal + refl * 0.6, SPARK_COLOR)
	fx.burst(FxPool.Kind.DUST, pos, normal, DUST_COLOR)


## Enemy round into a wall: a smaller hit than a hero's, and no dust, so it never crowds his out.
static func enemy_wall_hit(ctx: Node, pos: Vector3, normal: Vector3, bullet_dir: Vector3) -> void:
	var fx := FxPool.of(ctx)
	if fx == null:
		return
	var refl := bullet_dir.bounce(normal.normalized()).normalized() if normal.length_squared() > 0.0 else normal
	fx.burst(FxPool.Kind.POP, pos + normal * 0.04, normal, WALL_POP, 0.25)
	fx.burst(FxPool.Kind.SPARK, pos, normal + refl * 0.6, SPARK_COLOR, 0.7)


## Enemy round into a hero: one small pop, nothing that could cover his view.
static func player_hit(ctx: Node, pos: Vector3, bullet_dir: Vector3) -> void:
	var fx := FxPool.of(ctx)
	if fx != null:
		fx.burst(FxPool.Kind.POP, pos - bullet_dir * 0.1, bullet_dir, FLESH_POP, 0.3)


## Bullet into a body: a small red-hot pop and a puff blown along the bullet (exit spray).
static func flesh_hit(ctx: Node, pos: Vector3, bullet_dir: Vector3) -> void:
	var fx := FxPool.of(ctx)
	if fx == null:
		return
	fx.burst(FxPool.Kind.POP, pos - bullet_dir * 0.1, bullet_dir, FLESH_POP, 0.4)
	fx.burst(FxPool.Kind.BLOOD, pos, bullet_dir, BLOOD_COLOR)
	fx.burst(FxPool.Kind.DROPS, pos, -bullet_dir + Vector3.UP * 0.3, BLOOD_DARK)


## The death pop: a flash, a big red burst and chunks of uniform flying away from the shooter.
static func death_pop(ctx: Node, pos: Vector3, away_dir: Vector3, body_color: Color) -> void:
	var fx := FxPool.of(ctx)
	if fx == null:
		return
	var d := away_dir.normalized() + Vector3.UP * 0.5
	fx.burst(FxPool.Kind.POP, pos, Vector3.UP, DEATH_POP, 1.3)
	fx.burst(FxPool.Kind.GORE, pos, d, BLOOD_COLOR)
	fx.burst(FxPool.Kind.CHUNK, pos, d, body_color)
	fx.burst(FxPool.Kind.MIST, pos, Vector3.UP, BLOOD_DARK)


## A dark scorch mark; the oldest is recycled past FxPool.MAX_HOLES.
static func bullet_hole(ctx: Node, pos: Vector3, normal: Vector3, lifetime: float) -> void:
	var fx := FxPool.of(ctx)
	if fx != null:
		fx.bullet_hole(pos, normal, lifetime)
