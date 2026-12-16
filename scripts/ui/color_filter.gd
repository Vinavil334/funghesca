class_name ColorFilter
extends CanvasLayer
## Filtro per daltonici sopra tutto il gioco (opzione di accessibilità): corregge i colori
## dello schermo ("daltonizzazione") così che rosso e verde, o blu e giallo, si distinguano meglio.
## Il filtro sposta la parte di colore che un occhio daltonico non vede su canali che vede.
## Modo 0 = spento, 1 = protanopia, 2 = deuteranopia, 3 = tritanopia.

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform int mode = 0;

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	// da RGB a LMS (coni del lungo, medio e corto)
	float L = 17.8824 * c.r + 43.5161 * c.g + 4.11935 * c.b;
	float M = 3.45565 * c.r + 27.1554 * c.g + 3.86714 * c.b;
	float S = 0.0299566 * c.r + 0.184309 * c.g + 1.46709 * c.b;
	float l = L; float m = M; float s = S;
	if (mode == 1) { l = 2.02344 * M - 2.52581 * S; }
	else if (mode == 2) { m = 0.494207 * L + 1.24827 * S; }
	else { s = -0.395913 * L + 0.801109 * M; }
	// di nuovo in RGB: il colore come lo vede un occhio daltonico
	vec3 seen = vec3(
		0.0809444479 * l - 0.130504409 * m + 0.116721066 * s,
		-0.0102485335 * l + 0.0540193266 * m - 0.113614708 * s,
		-0.000365296938 * l - 0.00412161469 * m + 0.693511405 * s);
	vec3 err = c - seen;
	// protanopia e deuteranopia: l'errore va su verde e blu; tritanopia: su rosso e verde
	vec3 shift = vec3(0.0, 0.7 * err.r + err.g, 0.7 * err.r + err.b);
	if (mode == 3) { shift = vec3(err.r + 0.7 * err.b, err.g + 0.7 * err.b, 0.0); }
	COLOR = vec4(clamp(c + shift, 0.0, 1.0), 1.0);
}
"""

var _rect := ColorRect.new()
var _material := ShaderMaterial.new()


func _ready() -> void:
	layer = 128
	var shader := Shader.new()
	shader.code = SHADER
	_material.shader = shader
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)


func set_mode(mode: int) -> void:
	_material.set_shader_parameter("mode", mode)
	visible = mode != 0
