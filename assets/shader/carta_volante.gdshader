shader_type spatial;
// carta che vola sul tavolo: fronte con l'immagine, retro rosso e oro, e la dissolvenza bruciata
render_mode unshaded, cull_disabled, depth_draw_always;

uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float dissolve = 0.0;
uniform float alpha = 1.0;
uniform float lampo = 0.0;
uniform vec4 bordo : source_color = vec4(1.0, 0.55, 0.12, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float rumore(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec3 c;
	if (FRONT_FACING) {
		c = texture(tex, UV).rgb;
	} else {
		vec2 q = abs(UV - 0.5);
		float cornice = step(0.42, max(q.x, q.y * 0.98)) * step(max(q.x, q.y), 0.47);
		float rombo = step(abs(q.x * 1.4 + q.y) , 0.22) * step(0.17, abs(q.x * 1.4 + q.y));
		c = mix(vec3(0.42, 0.05, 0.07), vec3(0.94, 0.78, 0.42), max(cornice, rombo));
	}
	float n = rumore(UV * 9.0) * 0.65 + rumore(UV * 23.0) * 0.35;
	if (n < dissolve) {
		discard;
	}
	float e = (1.0 - smoothstep(dissolve, dissolve + 0.09, n)) * step(0.001, dissolve);
	ALBEDO = mix(c, bordo.rgb * 1.6, e) + vec3(lampo);
	ALPHA = alpha;
}
