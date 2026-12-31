#version 440
// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later
#extension GL_GOOGLE_include_directive : require

#include "transition.glsl"
#include "wipes.glsl"

// Transitions with depth: each point looks along its ray for the slides it meets. The kinds are
// TransitionLook::Space's. The world is `aspect` by 1 either side of the middle, y up, the eye `eye` away.
const float eye = 3.2;

vec4 black = vec4(0.0, 0.0, 0.0, 1.0);

vec4 slideAt(sampler2D slide, vec2 a) { return texture(slide, vec2(a.x, -a.y) * 0.5 + 0.5); }

struct Hit { vec2 at; float near; float there; };

// Where the ray through `p` meets the rectangle around `c` with the half sides `u` and `v`.
Hit meet(vec2 p, vec3 c, vec3 u, vec3 v)
{
    vec3 from = vec3(0.0, 0.0, eye), ray = vec3(p, -eye);
    vec3 n = cross(u, v);
    float s = dot(c - from, n) / dot(ray, n);
    vec3 at = from + s * ray - c;
    Hit h;
    h.at = vec2(dot(at, u) / dot(u, u), dot(at, v) / dot(v, v));
    vec2 soft = clamp(fwidth(h.at), 0.0005, 0.05);
    vec2 in2 = clamp((1.0 - abs(h.at)) / soft + 0.5, 0.0, 1.0);
    h.near = s;
    h.there = s > 0.0 ? in2.x * in2.y : 0.0;
    return h;
}

vec4 over(vec4 below, vec4 c, float light, float there) { return mix(below, vec4(c.rgb * light, 1.0), there); }

// Two slides met, the nearer over the other.
vec4 both(vec2 p, Hit f, float fl, Hit t, float tl)
{
    vec4 cf = slideAt(from, f.at), ct = slideAt(to, t.at);
    return f.near < t.near ? over(over(black, ct, tl, t.there), cf, fl, f.there) : over(over(black, cf, fl, f.there), ct, tl, t.there);
}

vec4 cube(vec2 p, bool within)
{
    float a = progress * pi / 2.0, side = within ? -1.0 : 1.0;
    vec3 middle = vec3(0.0, 0.0, -aspect * side), up = vec3(0.0, 1.0, 0.0);
    vec3 fn = vec3(-sin(a), 0.0, cos(a) * side), tn = vec3(cos(a), 0.0, sin(a) * side);
    Hit f = meet(p, middle + fn * aspect, vec3(cos(a), 0.0, sin(a) * side) * aspect, up);
    Hit t = meet(p, middle + tn * aspect, vec3(sin(a), 0.0, -cos(a) * side) * aspect, up);
    return both(p, f, mix(0.35, 1.0, cos(a)), t, mix(0.35, 1.0, sin(a)));
}

vec4 turnAround(vec2 p)
{
    float a = progress * pi, back = -0.9 * sin(a);
    Hit h = meet(p, vec3(0.0, 0.0, back), vec3(cos(a), 0.0, -sin(a)) * aspect, vec3(0.0, 1.0, 0.0));
    float light = mix(0.45, 1.0, abs(cos(a)));
    return progress < 0.5 ? over(black, slideAt(from, h.at), light, h.there) : over(black, slideAt(to, vec2(-h.at.x, h.at.y)), light, h.there);
}

vec4 fall(vec2 p)
{
    float a = progress * progress * pi / 2.0;
    vec3 up = vec3(0.0, cos(a), sin(a));
    Hit f = meet(p, vec3(0.0, -1.0, 0.0) + up, vec3(aspect, 0.0, 0.0), up);
    vec4 below = slideAt(to, p / vec2(aspect, 1.0));
    below.rgb *= mix(0.55, 1.0, smoothstep(0.0, 1.0, progress));
    return over(below, slideAt(from, f.at), mix(1.0, 0.5, sin(a)), f.there);
}

vec4 turnDown(vec2 p)
{
    float a = (1.0 - progress) * pi / 2.0;
    vec2 pin = vec2(-aspect, 1.0), q = p - pin;
    q = mat2(cos(a), -sin(a), sin(a), cos(a)) * q + pin;
    vec2 at = q / vec2(aspect, 1.0), soft = fwidth(at);
    vec2 in2 = clamp((1.0 - abs(at)) / soft + 0.5, 0.0, 1.0);
    vec2 away = max(abs(q) - vec2(aspect, 1.0), 0.0);
    vec4 below = slideAt(from, p / vec2(aspect, 1.0));
    below.rgb *= 1.0 - 0.4 * exp(-length(away) * 14.0) * step(progress, 0.999);
    return over(below, slideAt(to, at), 1.0, in2.x * in2.y);
}

vec4 rochade(vec2 p)
{
    float a = progress * pi;
    float lean = 0.7 * sin(a);
    vec3 fc = vec3(-sin(a) * aspect * 0.95, 0.0, -(1.0 - cos(a)) * 1.3), tc = vec3(sin(a) * aspect * 0.95, 0.0, -(1.0 + cos(a)) * 1.3);
    vec3 side = vec3(cos(lean), 0.0, -sin(lean)) * aspect, up = vec3(0.0, 1.0, 0.0);
    Hit f = meet(p, fc, side, up), t = meet(p, tc, side, up);
    return both(p, f, mix(1.0, 0.4, progress), t, mix(0.4, 1.0, progress));
}

// What is seen of a strip half as wide as `half`, turned by `a` about its middle, `x` away from it: its own x, or outside -1…1.
float turned(float x, float halfWidth, float a) { return x / (halfWidth * cos(a) + x * sin(a) / eye); }

vec4 tiles(vec2 p, vec2 count, bool rows)
{
    vec2 uv = p / vec2(aspect, 1.0) * 0.5 + 0.5; // from the bottom left
    vec2 cell = min(floor(uv * count), count - 1.0), middle = (cell + 0.5) / count;
    float delay = rows ? 1.0 - middle.y : (middle.x + 1.0 - middle.y) / 2.0;
    float a = clamp((progress * 1.6 - delay * 0.6), 0.0, 1.0);
    a = a * a * (3.0 - 2.0 * a) * pi;
    float w = aspect / count.x;
    float x = turned((uv.x - middle.x) * 2.0 * aspect, w, a);
    float there = clamp((1.0 - abs(x)) / clamp(fwidth(x), 0.002, 0.1) + 0.5, 0.0, 1.0);
    // Past the half turn it is seen from behind.
    vec2 at = vec2(middle.x * 2.0 - 1.0 + (a < pi / 2.0 ? x : -x) / count.x, uv.y * 2.0 - 1.0);
    return over(black, a < pi / 2.0 ? slideAt(from, at) : slideAt(to, at), mix(0.4, 1.0, abs(cos(a))), there);
}

vec4 prisms(vec2 p, float count, bool upright)
{
    vec2 a2 = p / vec2(aspect, 1.0);
    float along = (upright ? a2.x : a2.y) * 0.5 + 0.5;
    float cell = min(floor(along * count), count - 1.0), l = (along * count - cell) * 2.0 - 1.0;
    float a = progress * pi / 2.0, c = cos(a), s = sin(a), grow = c + s;
    float f = (l * grow + s) / max(c, 1e-4), t = (l * grow - c) / max(s, 1e-4);
    bool old = abs(f) <= 1.0 && c > 1e-3;
    float at = ((cell + ((old ? f : t) * 0.5 + 0.5)) / count) * 2.0 - 1.0;
    vec2 q = upright ? vec2(at, a2.y) : vec2(a2.x, at);
    return old ? vec4(slideAt(from, q).rgb * mix(0.35, 1.0, c), 1.0) : vec4(slideAt(to, q).rgb * mix(0.35, 1.0, s), 1.0);
}

vec4 circles(vec2 p, float count)
{
    float reach = length(vec2(aspect, 1.0));
    vec4 c = black;
    // From the outermost in, so that the inner ones are over them.
    for (float i = count - 1.0; i >= 0.0; i -= 1.0) {
        float inner = i / count, outer = (i + 1.0) / count;
        float a = clamp((progress - inner * 0.5) / 0.5 , 0.0, 1.0);
        a = a * a * (3.0 - 2.0 * a) * pi;
        vec2 axis = mod(i, 2.0) < 0.5 ? vec2(0.7071, 0.7071) : vec2(0.7071, -0.7071), across = vec2(-axis.y, axis.x);
        vec2 q = axis * dot(p, axis) + across * dot(p, across) / max(abs(cos(a)), 1e-3);
        float r = length(q) / reach, soft = clamp(fwidth(r), 0.001, 0.05);
        float there = clamp((r - inner) / soft + 0.5, 0.0, 1.0) * clamp((outer - r) / soft + 0.5, 0.0, 1.0);
        if (i < 0.5) there = clamp((outer - r) / soft + 0.5, 0.0, 1.0);
        vec2 at = q / vec2(aspect, 1.0);
        if (abs(at.x) > 1.0 || abs(at.y) > 1.0) there = 0.0;
        c = over(c, a < pi / 2.0 ? slideAt(from, at) : slideAt(to, at), mix(0.4, 1.0, abs(cos(a))), there);
    }
    return c;
}

vec4 iris(vec2 p)
{
    float open = abs(1.0 - 2.0 * progress);
    float n = 7.0, side = 2.0 * pi / n;
    float turn = open * 1.4;
    float a = atan(p.y, p.x) + turn;
    float r = length(p) * cos(mod(a, side) - side / 2.0);
    float hole = open * length(vec2(aspect, 1.0)) * 1.02;
    vec4 c = progress < 0.5 ? slideAt(from, p / vec2(aspect, 1.0)) : slideAt(to, p / vec2(aspect, 1.0));
    float soft = fwidth(length(p)) * 1.5;
    // Each blade is lit along its edge and shades the next one.
    float blade = mod(a + (r - hole) * 1.1, side) / side;
    vec3 metal = mix(vec3(0.13), vec3(0.34), blade) + 0.12 * exp(-(r - hole) * 60.0);
    return mix(c, vec4(metal, 1.0), clamp((r - hole) / soft + 0.5, 0.0, 1.0));
}

vec4 noise(vec2 p)
{
    vec2 uv = p / vec2(aspect, 1.0);
    float much = smoothstep(0.0, 0.3, progress) * smoothstep(1.0, 0.7, progress);
    float grain = random(floor(gl_FragCoord.xy / 2.0) + floor(progress * 40.0) * 17.0);
    vec4 c = mix(slideAt(from, uv), slideAt(to, uv), smoothstep(0.35, 0.65, progress));
    return mix(c, vec4(vec3(grain), 1.0), much);
}

// The slide blown away in specks that turn about its middle, from the left, and the next one settling out of them.
vec4 vortex(vec2 p)
{
    const float size = 0.022;
    float t = clamp(progress * 1.5 - (p.x / aspect * 0.5 + 0.5) * 0.5, 0.0, 1.0), blown = sin(t * pi);
    float a = blown * blown * mix(1.6, 0.6, length(p) / length(vec2(aspect, 1.0)));
    vec2 home = mat2(cos(a), sin(a), -sin(a), cos(a)) * p;
    vec2 speck = floor(home / size), in2 = abs(fract(home / size) - 0.5) * 2.0;
    float there = step(blown * 0.75, random(speck)) * step(max(in2.x, in2.y), 1.0 - 0.4 * blown);
    // One that is quite still is not cut.
    there = max(there, step(blown, 0.02));
    vec2 at = home / vec2(aspect, 1.0);
    there *= step(max(abs(at.x), abs(at.y)), 1.0);
    return over(black, t < 0.5 ? slideAt(from, at) : slideAt(to, at), mix(1.0, 0.6, blown), there);
}

vec4 ripple(vec2 p)
{
    float r = length(p), front = progress * (length(vec2(aspect, 1.0)) + 0.5);
    float wave = sin((r - front) * 26.0) * exp(-abs(r - front) * 5.0) * 0.06 * smoothstep(0.0, 0.12, progress) * smoothstep(1.0, 0.85, progress);
    vec2 at = clamp((p + normalize(p + 1e-5) * wave) / vec2(aspect, 1.0), -1.0, 1.0);
    vec4 c = mix(slideAt(from, at), slideAt(to, at), smoothstep(r - 0.12, r + 0.12, front - 0.2));
    c.rgb += wave * 2.0;
    return vec4(clamp(c.rgb, 0.0, 1.0), 1.0);
}

// The hexagon of a point, by its middle, and how near its edge it is (1 at the edge).
vec3 hexagon(vec2 p)
{
    const vec2 s = vec2(1.0, 1.7320508);
    vec2 a = mod(p, s) - s / 2.0, b = mod(p - s / 2.0, s) - s / 2.0;
    vec2 q = dot(a, a) < dot(b, b) ? a : b;
    vec2 middle = p - q;
    q = abs(q);
    return vec3(middle, 2.0 * max(q.x, dot(q, normalize(s))));
}

vec4 glitter(vec2 p)
{
    const float size = 0.045;
    vec3 h = hexagon(p / size);
    vec2 middle = h.xy * size;
    float delay = (middle.x / aspect * 0.5 + 0.5) * 0.6 + random(h.xy) * 0.2;
    float a = clamp((progress - delay) / 0.2, 0.0, 1.0);
    vec2 at = p / vec2(aspect, 1.0);
    vec4 c = a < 0.5 ? slideAt(from, at) : slideAt(to, at);
    float flash = sin(a * pi);
    c.rgb = mix(c.rgb, c.rgb * 0.5, flash * 0.6) + pow(flash, 6.0) * random(h.xy + 3.0) * 0.9;
    return vec4(min(c.rgb, 1.0), 1.0);
}

// The slide comes apart in cells as it nears, and the next one comes together from afar.
vec4 honeycomb(vec2 p)
{
    bool second = progress >= 0.5;
    float t = abs(progress * 2.0 - 1.0), apart = smoothstep(0.0, 1.0, 1.0 - t);
    float a = apart * (second ? -0.5 : 0.6);
    vec2 q = mat2(cos(a), sin(a), -sin(a), cos(a)) * p * (second ? 1.0 + apart : 1.0 - 0.6 * apart);
    vec3 h = hexagon(q / 0.2);
    float gone = random(h.xy + 5.0) * 0.4;
    float size = 1.02 - 0.45 * smoothstep(0.0, 0.5, apart), soft = clamp(fwidth(h.z), 0.001, 0.2);
    float there = apart < 0.001 ? 1.0 : clamp((size - h.z) / soft + 0.5, 0.0, 1.0);
    vec2 at = q / vec2(aspect, 1.0);
    there *= step(max(abs(at.x), abs(at.y)), 1.0);
    return over(black, second ? slideAt(to, at) : slideAt(from, at), 1.0 - smoothstep(0.55, 0.95, apart - gone * 0.5 + 0.2), there);
}

vec4 newsflash(vec2 p)
{
    bool second = progress >= 0.5;
    float t = abs(progress * 2.0 - 1.0), grow = max(t * t, 0.002);
    float a = (1.0 - t) * (second ? -1.0 : 1.0) * 3.0 * pi;
    vec2 q = mat2(cos(a), sin(a), -sin(a), cos(a)) * p / grow;
    vec2 at = q / vec2(aspect, 1.0), soft = clamp(fwidth(at), 0.0005, 0.5);
    vec2 in2 = clamp((1.0 - abs(at)) / soft + 0.5, 0.0, 1.0);
    return over(black, second ? slideAt(to, at) : slideAt(from, at), 1.0, in2.x * in2.y);
}

void main()
{
    vec2 p = vec2((qt_TexCoord0.x * 2.0 - 1.0) * aspect, 1.0 - qt_TexCoord0.y * 2.0);
    vec4 c;
    if (progress <= 0.0) c = texture(from, qt_TexCoord0);
    else if (progress >= 1.0) c = texture(to, qt_TexCoord0);
    else switch (int(look.x + 0.5)) {
    case 1: c = cube(p, true); break;
    case 2: c = turnAround(p); break;
    case 3: c = fall(p); break;
    case 4: c = turnDown(p); break;
    case 5: c = rochade(p); break;
    case 6: c = tiles(p, vec2(8.0, 6.0), false); break;
    case 7: c = tiles(p, vec2(1.0, look.y), true); break;
    case 8: c = circles(p, look.y); break;
    case 9: c = prisms(p, look.y, true); break;
    case 10: c = prisms(p, look.y, false); break;
    case 11: c = iris(p); break;
    case 12: c = noise(p); break;
    case 13: c = vortex(p); break;
    case 14: c = ripple(p); break;
    case 15: c = glitter(p); break;
    case 16: c = honeycomb(p); break;
    case 17: c = newsflash(p); break;
    default: c = cube(p, false);
    }
    fragColor = c * qt_Opacity;
}
