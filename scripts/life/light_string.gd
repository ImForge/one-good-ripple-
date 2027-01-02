class_name LightString
## Cables with warm bulbs that hang between two points, like over a market.

const BULBS: Array[Color] = [Color(1.0, 0.80, 0.50), Color(1.0, 0.80, 0.50), Color(1.0, 0.42, 0.30), Color(1.0, 0.80, 0.50), Color(0.55, 0.85, 0.60)]


static func hang(kit: MeshKit, from: Vector3, to: Vector3, sag := 0.35) -> void:
	var count := maxi(roundi(from.distance_to(to) / 0.55), 2)
	var before := from
	for i in range(1, count + 1):
		var part := i / float(count)
		var spot := from.lerp(to, part) + Vector3.DOWN * sag * 4.0 * part * (1.0 - part)
		kit.bar("car_dark", before, spot, 0.008, 0.008, 4, Color.WHITE, false)
		if i < count:
			kit.bar("lamp_glow", spot, spot + Vector3.DOWN * 0.09, 0.022, 0.034, 6, BULBS[i % BULBS.size()])
		before = spot
