#version 440
// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later
#extension GL_GOOGLE_include_directive : require

#include "transition.glsl"

bool inside(vec2 p) { return p.x >= 0.0 && p.x < 1.0 && p.y >= 0.0 && p.y < 1.0; }

// How dark the slide below is beside the one over it, which is moved by `at`.
float shadow(vec2 p, vec2 at)
{
    vec2 q = abs(p - at - 0.5) - 0.5;
    float away = length(max(vec2(q.x * aspect, q.y), 0.0));
    return 0.45 * exp(-away * 28.0);
}

// Fades and slides that move whole. The kinds are TransitionLook::Slide's.
void main()
{
    vec2 p = qt_TexCoord0;
    vec4 c;
    switch (int(look.x + 0.5)) {
    case 1: // through a colour
        c = progress < 0.5 ? mix(texture(from, p), tint, progress * 2.0) : mix(tint, texture(to, p), progress * 2.0 - 1.0);
        break;
    case 2: // cut through a colour
        c = progress < 0.33 ? texture(from, p) : progress < 0.67 ? tint : texture(to, p);
        break;
    case 3: { // push
        vec2 at = way * (progress - 1.0);
        vec2 q = p - at;
        c = inside(q) ? texture(to, q) : texture(from, p - way * progress);
        break;
    }
    case 4: { // cover
        vec2 at = way * (progress - 1.0);
        vec2 q = p - at;
        c = inside(q) ? texture(to, q) : texture(from, p) * vec4(vec3(1.0 - shadow(p, at) * min(1.0, progress * 8.0)), 1.0);
        break;
    }
    case 5: { // uncover
        vec2 at = way * progress;
        vec2 q = p - at;
        c = inside(q) ? texture(from, q) : texture(to, p) * vec4(vec3(1.0 - shadow(p, at) * min(1.0, (1.0 - progress) * 8.0)), 1.0);
        break;
    }
    case 6: { // comb: the strips go one way and the other
        vec2 across = vec2(abs(way.y), abs(way.x));
        float side = mod(floor(dot(p, across) * look.y), 2.0) < 0.5 ? 1.0 : -1.0;
        vec2 q = p - way * side * progress;
        c = inside(q) ? texture(from, q) : texture(to, p - way * side * (progress - 1.0));
        break;
    }
    case 7: // to a colour, then the next slide at once
        c = progress < 1.0 ? mix(texture(from, p), tint, progress) : texture(to, p);
        break;
    case 8:
        c = mix(tint, texture(to, p), progress);
        break;
    default:
        c = mix(texture(from, p), texture(to, p), progress);
    }
    fragColor = c * qt_Opacity;
}
