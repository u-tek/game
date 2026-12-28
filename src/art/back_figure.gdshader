shader_type canvas_item;
// The one battle rig every heroine shares, seen from behind (src/art/back_figure.gd). Ten landmarks
// read off her outline (tools/art_back_rig.py -> data/back_rigs.json) are all it knows about her: she
// breathes, leans to her aim, ducks behind her cover, takes the gun's kick, and whatever stands away
// from her spine (wings, long hair, cloth, a staff) trails after her.
// A painted back view is shown as painted, with the field's light on its edges. Without one (painted
// = 0) her front painting is a backlit silhouette: ink, a breath of her own colours with no detail, and
// the light round her outline.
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
uniform float rim_px = 8.0;
uniform vec4 ink : source_color = vec4(0.055, 0.05, 0.075, 1.0);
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

float edge(sampler2D tex, vec2 uv, vec2 dir) {
	float a = textureLod(tex, uv + dir * px * rim_px, 1.0).a;
	float b = textureLod(tex, uv + dir * px * rim_px * 2.4, 2.0).a;
	return 1.0 - (a * 0.62 + b * 0.38);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// The field's light comes from in front of her, over her head: the top edges take it full, the sides half.
	float top = edge(TEXTURE, UV, vec2(0.0, -1.0));
	float lft = edge(TEXTURE, UV, vec2(-flip, -0.35));
	float rgt = edge(TEXTURE, UV, vec2(flip, -0.35));
	float low_fade = mix(0.35, 1.0, smoothstep(0.05, 0.7, v_h));
	float line = clamp(max(top, 0.8 * max(lft, rgt)), 0.0, 1.0) * low_fade;
	float lit = (gun_side > 0.0 ? rgt : lft) * gun_flash;
	vec3 c;
	if (painted > 0.5) {
		c = tex.rgb * (0.86 + 0.14 * smoothstep(0.0, 0.8, v_h));
		c = mix(c, c * 0.55 + rim.rgb * 0.6, line * 0.55);
		c += gun_light.rgb * (lit * 0.55 + gun_flash * 0.05);
	} else {
		// Her colours from a mip so coarse that only regions are left (her hair, a coat), never a face.
		vec4 soft = textureLod(TEXTURE, UV, 5.0);
		vec3 own = soft.rgb / max(soft.a, 0.35);
		c = ink.rgb + own * mix(0.05, 0.16, smoothstep(0.1, 0.9, v_h));
		c = mix(c, rim.rgb * (0.55 + 0.45 * own), line);
		c += gun_light.rgb * (lit * 0.9 + gun_flash * 0.06);
	}
	COLOR = halo_tint(vec4(c, tex.a), v_mod);
}
