shader_type canvas_item;
// The one battle rig every heroine shares, seen from behind (src/art/back_figure.gd). Ten landmarks
// read off her outline (tools/art_back_rig.py -> data/back_rigs.json) are all it knows about her: she
// breathes, leans to her aim, ducks behind her cover, takes the gun's kick, and whatever stands away
// from her spine (wings, long hair, cloth, a staff) trails after her.
// A painted back view is shown as painted, with the field's light on its edges. Without one (painted
// = 0) her front painting stands in, mirrored and backlit: her clothes, legs and wings in shadow, and the
// back of her hair, drawn here in her own hair colour, falling over what faces the other way.
#include "res://src/art/rig/rig_tint.gdshaderinc"

uniform vec4 y_a;                       // heights over the soles: chin, shoulder, waist, hip
uniform vec4 y_b;                       // knee, spine x at the head, spine x at the hip, half width
uniform vec2 breath;                    // now (-1..1), the slow drift of her weight
uniform float lean = 0.0;               // radians, + to the right
uniform float duck = 0.0;               // 0 standing, 1 down behind the cover
uniform vec2 kick = vec2(0.0);          // the gun's push on her shoulders, rig px
uniform vec2 trail = vec2(0.0);         // how far loose parts lag, rig px
uniform float flap = 0.0;               // wings lifting, radians
uniform float clock = 0.0;

uniform float painted = 0.0;
uniform float flip = 1.0;               // -1 when the picture is mirrored
uniform vec2 px;                        // one rig pixel in UV
uniform float wave_seed = 0.0;
uniform float rim_px = 9.0;
uniform vec4 hair : source_color = vec4(0.4, 0.35, 0.4, 1.0);
uniform float crown = 1700.0;           // the top of her head over the soles
uniform vec4 rim : source_color = vec4(1.0, 0.66, 0.6, 1.0);
uniform vec4 gun_light : source_color = vec4(1.0, 0.8, 0.5, 1.0);
uniform float gun_flash = 0.0;          // 0..1: the muzzle lighting her
uniform float gun_side = 1.0;

varying float v_h;

vec2 turn(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(v.x * c - v.y * s, v.x * s + v.y * c);
}

void vertex() {
	part_pos = VERTEX;
	v_mod = COLOR;
	vec2 p = VERTEX;
	float h = -p.y;
	float chin = y_a.x;
	float shoulder = y_a.y;
	float waist = y_a.z;
	float hip = y_a.w;
	float knee = y_b.x;
	float half_w = y_b.w;
	float up = clamp((h - hip) / max(chin - hip, 1.0), 0.0, 1.0);
	float spine = h > hip ? mix(y_b.z, y_b.y, up) : y_b.z * clamp(h / max(hip, 1.0), 0.0, 1.0);
	float d = p.x - spine;
	float side = sign(d);
	// Loose: everything standing clear of her body (her head's own hair stays with her head).
	float loose = smoothstep(half_w * 1.15, half_w * 3.0, abs(d));
	float low = 1.0 - smoothstep(hip * 0.55, hip * 1.05, h);
	// Wings and whatever hangs beside her torso turn about her shoulder blades; cloth swings from the hips.
	vec2 root = vec2(spine, -mix(shoulder, waist, 0.25));
	float wing = loose * (1.0 - low);
	p = root + turn(p - root, side * flap * wing);
	float wave = sin(clock * 2.1 + h * 0.0042 + side * 0.9);
	p.x += loose * (wave * 6.0 + trail.x * (0.6 + 0.8 * low)) + low * smoothstep(half_w * 0.5, half_w * 1.6, abs(d)) * trail.x * 0.5;
	p.y += loose * (trail.y * 0.6 + sin(clock * 1.6 + side) * 3.0);
	// Breath: the ribs widen and the shoulders rise.
	float ribs = smoothstep(hip, waist, h) * (1.0 - smoothstep(shoulder, chin, h));
	p.x += d * 0.02 * breath.x * ribs * (1.0 - loose);
	p.y -= 5.0 * breath.x * smoothstep(waist, shoulder, h);
	p.x += breath.y * 9.0 * smoothstep(0.0, hip, h);
	// Ducking folds the legs (seen from behind they shorten and the knees go out) and bends her forward.
	float legs = min(h, hip) * 0.46 * duck;
	p.y += legs + max(h - hip, 0.0) * 0.10 * duck;
	p.x += d * duck * 0.22 * exp(-pow((h - knee) / max(hip * 0.38, 1.0), 2.0)) * (1.0 - loose);
	// Lean and the kick, from the hips up.
	float back = smoothstep(hip * 0.7, shoulder, h);
	vec2 pelvis = vec2(y_b.z, -hip * (1.0 - 0.46 * duck));
	p = pelvis + turn(p - pelvis, lean * back);
	p += kick * smoothstep(knee, shoulder, h);
	v_h = h / max(chin, 1.0);
	VERTEX = p;
}

// How bare the picture is just off this point that way. A macro: Godot 4.5's compiler logs an error when
// the built-in TEXTURE is handed to a function.
#define EDGE(dir) (1.0 - (textureLod(TEXTURE, UV + (dir) * px * rim_px, 0.8).a * 0.7 + textureLod(TEXTURE, UV + (dir) * px * rim_px * 2.6, 1.4).a * 0.3))

// The back of her hair at p (rig px): how much of it covers here (x), its strands' light (y), and how far
// down it is (z, 0 at the crown .. 1 at the tips).
vec3 back_hair(vec2 p) {
	float h = -p.y;
	float chin = y_a.x;
	float shoulder = y_a.y;
	float head = crown - chin;
	// It falls to the small of her back.
	float end = mix(y_a.z, y_a.w, 0.62);
	float down = clamp((crown - h) / (crown - end), 0.0, 1.0);
	float d = p.x - mix(y_b.y, y_b.z, smoothstep(0.35, 1.0, down) * 0.8);
	// It hangs loose: it lags as she moves, and it has a wave of its own (each heroine's is different).
	d -= trail.x * 0.8 * down * down + breath.y * 7.0 * down * down;
	d += sin(down * 8.5 + wave_seed) * head * 0.035 * smoothstep(0.25, 0.7, down);
	float u = d / head;
	float gather = mix(0.62, 1.0, smoothstep(0.0, 0.45, down)) * mix(1.0, 0.6, smoothstep(0.6, 1.0, down));
	float su = u / gather + sin(down * 6.0 + wave_seed + u * 3.0) * 0.03;
	float strand = halo_noise(vec2(su * 30.0 + wave_seed, down * 2.6)) * 0.55 + halo_noise(vec2(su * 74.0, down * 5.0)) * 0.45;
	float lock = halo_noise(vec2(su * 8.0 + 9.0 + wave_seed, down * 1.6));
	// Her head is round; from there it widens over her shoulders and tapers to the tips.
	float over = max((h - (chin + head * 0.42)) / (head * 0.5), 0.0);
	float w = mix(max(y_b.w * 1.02, head * 0.5), head * 0.47, smoothstep(shoulder, chin + head * 0.5, h));
	w *= sqrt(max(1.0 - over * over, 0.0));
	w *= mix(1.0, 0.42, pow(smoothstep(0.5, 1.0, down), 1.4));
	float side = 1.0 - smoothstep(w - head * 0.03, w + head * 0.015, abs(d) + (lock - 0.5) * head * 0.17 * smoothstep(0.2, 0.6, down));
	float tip = 1.0 - smoothstep(0.90, 0.95, (crown - h) / (crown - end) + (lock - 0.5) * 0.24 + (strand - 0.5) * 0.10);
	// It grows out of the painting's own hair (or hat) above the forehead.
	float root = 1.0 - smoothstep(chin + head * 0.70, chin + head * 0.86, h + abs(d) * 0.25);
	float gloss = exp(-pow((h - (chin + head * (0.52 - 0.5 * u * u + 0.05 * (lock - 0.5)))) / (head * 0.09), 2.0));
	float light = 0.34 + 0.52 * strand + 0.55 * (lock - 0.4) + gloss * (0.15 + 0.75 * strand);
	light *= 1.0 - 0.45 * smoothstep(0.35, 1.0, abs(d) / max(w, 1.0));
	return vec3(side * tip * root, max(light, 0.08), down);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// The field's light comes from in front of her, over her head: the top edges take it full, the sides half.
	float top = EDGE(vec2(0.0, -1.0));
	float lft = EDGE(vec2(-flip, -0.35));
	float rgt = EDGE(vec2(flip, -0.35));
	float low_fade = mix(0.35, 1.0, smoothstep(0.05, 0.7, v_h));
	float line = clamp(max(top, 0.85 * max(lft, rgt)), 0.0, 1.0) * low_fade;
	float lit = (gun_side > 0.0 ? rgt : lft) * gun_flash;
	vec3 c = tex.rgb;
	if (painted > 0.5) {
		c *= 0.86 + 0.14 * smoothstep(0.0, 0.8, v_h);
	} else {
		vec3 hb = back_hair(part_pos);
		// In shadow, deepest down the middle of her: the light is in front of her.
		vec2 mid = vec2((part_pos.x - y_b.z) / (y_b.w * 1.5), (-part_pos.y - y_a.w) / (y_a.z - y_b.x) * 1.5);
		vec3 sh = mix(vec3(0.05, 0.045, 0.075), vec3(0.54, 0.53, 0.64), smoothstep(0.0, 1.05, v_h));
		sh *= 1.0 - 0.72 * exp(-dot(mid, mid));
		c = mix(c * c * 0.4 + c * 0.45, c, 0.25) * sh;
		vec3 hc = hair.rgb * hb.y * mix(vec3(0.74, 0.72, 0.78), vec3(0.36, 0.34, 0.42), hb.z);
		c = mix(c, hc, hb.x);
	}
	c = mix(c, c * 0.4 + rim.rgb * 0.75, line * (painted > 0.5 ? 0.55 : 0.85));
	c += gun_light.rgb * (lit * 0.8 + gun_flash * 0.05);
	COLOR = halo_tint(vec4(c, tex.a), v_mod);
}
