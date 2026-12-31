#version 440
// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later
#extension GL_GOOGLE_include_directive : require

#include "layer.glsl"
#include "wipes.glsl"

layout(location = 0) in vec2 inPicture;
layout(location = 1) in vec2 inShape;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D picture;

vec4 thicker(vec4 color)
{
    for (int i = 0; i < 8; ++i) {
        float a = float(i) * pi / 4.0;
        vec4 beside = texture(picture, inPicture + vec2(cos(a), sin(a)) * pixel * bold);
        if (beside.a > color.a) color = beside;
    }
    return color;
}

// The colours of the shape are changed for others by how near each point is to them: what is between two stays between.
vec3 recolored(vec3 color)
{
    vec3 change = vec3(0.0);
    float all = 0.0;
    for (int i = 0; i < 3; ++i) {
        vec3 away = color - was[i].rgb;
        float near = was[i].a / (dot(away, away) + 0.0005);
        change += near * (now[i].rgb - was[i].rgb);
        all += near;
    }
    return all > 0.0 ? clamp(color + change / all, 0.0, 1.0) : color;
}

void main()
{
    vec4 color = texture(picture, inPicture);
    if (bold > 0.0) color = thicker(color);
    if (whole.a > 0.5) color.rgb = whole.rgb * color.a;
    else if (was[0].a + was[1].a + was[2].a > 0.5 && color.a > 0.0) color.rgb = recolored(color.rgb / color.a) * color.a;
    float shown = look.x < 0.0 ? 1.0 : wiped(clamp(inShape, 0.0, 1.0), look, progress, aspect);
    fragColor = color * opacity * shown;
}
