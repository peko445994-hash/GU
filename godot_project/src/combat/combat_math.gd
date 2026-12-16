class_name CombatMath
extends RefCounted

## 2.5D Oblique Projection (ISO_Y = 0.62) + Orthogonal Logic-Plane Collision & Damage Math.
## All hitboxes resolve cleanly in orthogonal (x, y) space so diagonal strikes never warp!

const ISO_Y: float = 0.62
const SCALE_3D: float = 0.025


static func to_3d(world_pos: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(world_pos.x * SCALE_3D, height * SCALE_3D, world_pos.y * SCALE_3D)


static func from_3d(pos3d: Vector3) -> Vector2:
	return Vector2(pos3d.x / SCALE_3D, pos3d.z / SCALE_3D)


static func to_iso(world_pos: Vector2, z: float = 0.0) -> Vector2:
	return Vector2(world_pos.x, world_pos.y * ISO_Y - z)


static func iso_to_world(iso_pos: Vector2) -> Vector2:
	return Vector2(iso_pos.x, iso_pos.y / ISO_Y)


static func normalize_angle(a: float) -> float:
	return wrapf(a, -PI, PI)


static func angle_diff(from_a: float, to_a: float) -> float:
	return normalize_angle(to_a - from_a)


static func move_angle_toward(from_a: float, to_a: float, max_delta: float) -> float:
	var diff := angle_diff(from_a, to_a)
	if absf(diff) <= max_delta:
		return to_a
	return normalize_angle(from_a + signf(diff) * max_delta)


static func point_to_segment_dist_sq(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.0001:
		return p.distance_squared_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	var closest := a + ab * t
	return p.distance_squared_to(closest)


static func circle_intersects_capsule(p: Vector2, pr: float, a: Vector2, b: Vector2, cap_r: float) -> bool:
	var r := pr + cap_r
	return point_to_segment_dist_sq(p, a, b) <= r * r


static func circle_intersects_arc(
	p: Vector2,
	pr: float,
	origin: Vector2,
	reach: float,
	facing: float,
	arc_start: float,
	arc_end: float
) -> bool:
	var d_vec := p - origin
	var d := d_vec.length()
	if d > reach + pr:
		return false
	if d <= pr * 0.9:
		return true

	var min_a := minf(arc_start, arc_end)
	var max_a := maxf(arc_start, arc_end)
	var span := max_a - min_a
	if span >= TAU - 0.05:
		return true

	var mid := (min_a + max_a) * 0.5
	var half := span * 0.5
	var target_ang := d_vec.angle()
	var rel := absf(angle_diff(facing + mid, target_ang))
	var angular_slack := asin(clampf(pr / maxf(d, 1.0), 0.0, 1.0))
	return rel <= half + angular_slack
