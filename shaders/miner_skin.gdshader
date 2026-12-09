shader_type canvas_item;
// Assemble une planche de mineur : corps (+ cheveux longs pour la femme) (éventuellement masqué sous le menton par body_mask, pour les
// costumes qui le recouvrent entièrement) + costume + casque, le costume et le casque recolorés à la couleur
// du joueur là où leur masque est blanc (teinte remplacée, ombres conservées). Rendu une seule fois dans un
// SubViewport par MinerSkins ; blend_disabled pour écrire un alpha « droit » (non prémultiplié).
render_mode unshaded, blend_disabled;

uniform sampler2D body : filter_linear;
uniform sampler2D suit : filter_linear;
uniform sampler2D suit_mask : filter_linear;
uniform sampler2D helmet : filter_linear;
uniform sampler2D helmet_mask : filter_linear;
uniform sampler2D body_mask : filter_linear;
// Cheveux longs (corps féminin) : sous le costume de face (1re ligne de la planche), par-dessus de profil et de dos.
uniform sampler2D hair : filter_linear;
uniform bool has_hair = false;
uniform bool has_body_mask = false;
uniform bool has_suit = true;
uniform bool has_helmet = true;
// x : teinte cible (0..1, négative = couleurs d'origine), y : facteur de saturation,
// z, w : nouvelle valeur = z + valeur d'origine * w
uniform vec4 tint = vec4(-1.0, 1.0, 0.0, 1.0);
uniform vec4 helmet_tint = vec4(-1.0, 1.0, 0.0, 1.0);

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

vec4 recolor(vec4 c, float w, vec4 tn) {
	if (tn.x < 0.0 || w <= 0.0) {
		return c;
	}
	vec3 h = rgb2hsv(c.rgb);
	vec3 n = hsv2rgb(vec3(tn.x, clamp(h.y * tn.y, 0.0, 1.0), clamp(tn.z + h.z * tn.w, 0.0, 1.0)));
	return vec4(mix(c.rgb, n, w), c.a);
}

vec4 over(vec4 top, vec4 bot) {
	float a = top.a + bot.a * (1.0 - top.a);
	vec3 rgb = (top.rgb * top.a + bot.rgb * bot.a * (1.0 - top.a)) / max(a, 1.0e-4);
	return vec4(rgb, a);
}

void fragment() {
	vec4 o = texture(body, UV);
	if (has_body_mask) {
		o.a *= texture(body_mask, UV).r;
	}
	bool hair_over = UV.y >= 0.25;   // lignes 2 à 4 : profils et dos
	if (has_hair && !hair_over) {
		o = over(texture(hair, UV), o);
	}
	if (has_suit) {
		o = over(recolor(texture(suit, UV), texture(suit_mask, UV).r, tint), o);
	}
	if (has_hair && hair_over) {
		o = over(texture(hair, UV), o);
	}
	if (has_helmet) {
		o = over(recolor(texture(helmet, UV), texture(helmet_mask, UV).r, helmet_tint), o);
	}
	COLOR = o;
}
