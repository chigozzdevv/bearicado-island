extends RefCounted
## Shared world coordinates for the island mesh and the navigation chart.


static func river_point(z: float, side: float) -> Vector3:
	var offset := sin(z * 0.20) * 0.54
	var open := maxf(smoothstep(20.0, 34.0, z), 1.0 - smoothstep(-31.0, -21.0, z))
	return Vector3(17.72 + offset + side * (3.40 + open * 3.0 + cos(z * 0.26) * 0.23),
		lerpf(0.036, -2.24, open * open), z)


static func shore_point(angle: float, spread: float = 0.0, height: float = 0.0) -> Vector3:
	var detail := sin(angle * 3.0 + 0.44) * 2.2 + cos(angle * 7.0) * 0.9 + sin(angle * 14.0) * 0.45
	detail += sin(angle * 23.0 + 0.67) * 0.22 + cos(angle * 39.0 - 1.1) * 0.18
	# Twin river mouths expose smaller inlets in the east coast.
	var north := wrapf(angle - 1.12, -PI, PI)
	var south := wrapf(angle + 1.10, -PI, PI)
	detail -= exp(-pow(north / 0.12, 2.0)) * 1.42 + exp(-pow(south / 0.15, 2.0)) * 1.22
	return Vector3(3.2 + cos(angle) * (34.4 + spread + detail), height,
		3.6 + sin(angle) * (30.9 + spread + detail))
