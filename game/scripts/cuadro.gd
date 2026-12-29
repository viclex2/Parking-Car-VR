extends Control
var coche: Coche
var fnt: Font = ThemeDB.fallback_font
func _t(p: Vector2, s: String, z: int, c := Color.WHITE, al := HORIZONTAL_ALIGNMENT_CENTER, w := 300.0) -> void:
	draw_string(fnt, p - Vector2(w * 0.5, 0) if al == HORIZONTAL_ALIGNMENT_CENTER else p, s, al, w, z, c)
func _reloj(c: Vector2, r: float, v: float, mx: float, pasos: int, div: float, rojo: float, col: Color) -> void:
	var a0 := deg_to_rad(140.0); var a1 := deg_to_rad(400.0)
	draw_arc(c, r, a0, a1, 60, Color(0.25, 0.28, 0.32), 3.0, true)
	if rojo < mx: draw_arc(c, r - 3, lerpf(a0, a1, rojo / mx), a1, 20, Color(0.85, 0.1, 0.08), 7.0, true)
	for i in pasos + 1:
		var a := lerpf(a0, a1, float(i) / pasos); var d := Vector2(cos(a), sin(a))
		draw_line(c + d * (r - 2), c + d * (r - 14), Color.WHITE, 3.0, true)
		_t(c + d * (r - 29) + Vector2(0, 7), str(int(round(mx / pasos * i / div))), 19, Color(0.85, 0.88, 0.92), HORIZONTAL_ALIGNMENT_CENTER, 60)
	var a := lerpf(a0, a1, clampf(v / mx, 0.0, 1.02)); var d := Vector2(cos(a), sin(a))
	draw_line(c - d * 12, c + d * (r - 12), col, 6.0, true); draw_circle(c, 13, Color(0.08, 0.08, 0.09)); draw_circle(c, 8, col)
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.006, 0.007, 0.009))
	if coche.llave < 1.0: return
	var f := coche.f
	_reloj(Vector2(165, 158), 118, f.rpm, 7000, 7, 1000, minf(6000.0, f.CORTE - 200.0), Color(1, 0.36, 0.1))
	_reloj(Vector2(603, 158), 118, absf(f.v) * 3.6, 120, 6, 1, 999, Color(1, 0.36, 0.1))
	_t(Vector2(165, 232), "x1000 rpm", 14, Color(0.6, 0.65, 0.7)); _t(Vector2(603, 232), "km/h", 14, Color(0.6, 0.65, 0.7))
	var g := {0: "N", -1: "R"}.get(f.marcha, str(f.marcha)) as String
	if f.modo == Fisica.Modo.AUTOMATICO and f.marcha > 0: g = "D"
	_t(Vector2(346, 122), g, 70, Color(1, 0.55, 0.15) if f.marcha == -1 else Color.WHITE)
	_t(Vector2(384, 158), "%d km/h" % roundi(absf(f.v) * 3.6), 25, Color(0.8, 0.85, 0.9))
	if f.modo == Fisica.Modo.MANUAL and f.encendido and f.marcha != 0 and f.agarre > 0.02 and f.agarre < 0.95:
		draw_rect(Rect2(314, 170, 140, 9), Color(0.15, 0.16, 0.18)); draw_rect(Rect2(314, 170, 140 * f.agarre, 9), Color(0.2, 0.85, 0.5)); _t(Vector2(384, 197), "embrague", 15, Color(0.5, 0.85, 0.6))
	# ruedas delanteras: hacia dónde apuntan
	var rc := Vector2(428, 92); var gi := -f.direccion * coche.f.GIRO_MAX
	draw_rect(Rect2(rc - Vector2(15, 22), Vector2(30, 48)), Color(0.40, 0.45, 0.52), false, 3.0)
	var recto := absf(rad_to_deg(gi)) < 1.2; var cr := Color(0.2, 0.9, 0.45) if recto else Color(1, 0.55, 0.15)
	for sx in [-1, 1]:
		var p := rc + Vector2(22 * sx, -13); var d := Vector2(sin(gi), -cos(gi)) * 12.0; draw_line(p - d, p + d, cr, 8.0, true)
	_t(rc + Vector2(0, 46), "recto" if recto else "%d°" % roundi(absf(rad_to_deg(gi))), 17, cr, HORIZONTAL_ALIGNMENT_CENTER, 90)
	var on := coche._int_on
	if on and (coche.interm < 0 or coche.emerg): _flecha(Vector2(302, 30), -1)
	if on and (coche.interm > 0 or coche.emerg): _flecha(Vector2(466, 30), 1)
	if f.mano > 0.12: draw_circle(Vector2(352, 32), 16, Color(0.9, 0.08, 0.05)); _t(Vector2(352, 41), "P", 24, Color.BLACK)
	if not f.encendido: draw_rect(Rect2(392, 18, 44, 28), Color(0.9, 0.08, 0.05), false, 4.0); _t(Vector2(414, 39), "- +", 20, Color(0.9, 0.08, 0.05))
	elif coche.luces > 0: _t(Vector2(414, 38), "LUZ", 18, Color(0.2, 0.85, 0.4) if not coche.largas else Color(0.35, 0.55, 1))
func _flecha(p: Vector2, s: int) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(20 * s, 0), p + Vector2(0, -16), p + Vector2(0, -7), p + Vector2(-16 * s, -7), p + Vector2(-16 * s, 7), p + Vector2(0, 7), p + Vector2(0, 16)]), Color(0.15, 0.95, 0.35))
