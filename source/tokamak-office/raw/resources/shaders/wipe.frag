#version 440
// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later
#extension GL_GOOGLE_include_directive : require

#include "transition.glsl"
#include "wipes.glsl"

// The next slide uncovered bit by bit where it is.
void main()
{
    vec2 p = qt_TexCoord0;
    fragColor = mix(texture(from, p), texture(to, p), wiped(p, look, progress, aspect)) * qt_Opacity;
}
