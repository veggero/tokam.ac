// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// What the shaders between two slides have in common.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    float aspect;
    vec4 look; // kind, count, turn, flags
    vec2 way; // where it moves, y down
    vec4 tint;
};
layout(binding = 1) uniform sampler2D from;
layout(binding = 2) uniform sampler2D to;
