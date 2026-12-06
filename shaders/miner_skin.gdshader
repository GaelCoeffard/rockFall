shader_type canvas_item;
// Assemble une planche de mineur : corps + costume + casque, le costume et le casque recolorés à la couleur
// du joueur là où leur masque est blanc (teinte remplacée, ombres conservées). Rendu une seule fois dans un
// SubViewport par MinerSkins ; blend_disabled pour écrire un alpha « droit » (non prémultiplié).
render_mode unshaded, blend_disabled;

uniform sampler2D body : filter_linear;
uniform sampler2D suit : filter_linear;
uniform sampler2D suit_mask : filter_linear;
uniform sampler2D helmet : filter_linear;
uniform sampler2D helmet_mask : filter_linear;
uniform bool has_suit = true;
uniform bool has_helmet = true;
// x : teinte cible (0..1, négative = couleurs d'origine), y : facteur de saturation,
// z, w : nouvelle valeur = z + valeur d'origine * w
uniform vec4 tint = vec4(-1.0, 1.0, 0.0, 1.0);

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

vec4 recolor(vec4 c, float w) {
	if (tint.x < 0.0 || w <= 0.0) {
		return c;
	}
	vec3 h = rgb2hsv(c.rgb);
	vec3 n = hsv2rgb(vec3(tint.x, clamp(h.y * tint.y, 0.0, 1.0), clamp(tint.z + h.z * tint.w, 0.0, 1.0)));
	return vec4(mix(c.rgb, n, w), c.a);
}

vec4 over(vec4 top, vec4 bot) {
	float a = top.a + bot.a * (1.0 - top.a);
	vec3 rgb = (top.rgb * top.a + bot.rgb * bot.a * (1.0 - top.a)) / max(a, 1.0e-4);
	return vec4(rgb, a);
}

void fragment() {
	vec4 o = texture(body, UV);
	if (has_suit) {
		o = over(recolor(texture(suit, UV), texture(suit_mask, UV).r), o);
	}
	if (has_helmet) {
		o = over(recolor(texture(helmet, UV), texture(helmet_mask, UV).r), o);
	}
	COLOR = o;
}
