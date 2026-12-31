// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 look; // of the wipe, as in transition.glsl; no kind below 0
    vec4 whole; // the one colour of everything, if its alpha is 1
    vec4 was[3]; // the shape's fill, line and text, those with an alpha of 1
    vec4 now[3];
    vec2 pixel; // the size of one in the picture
    float opacity;
    float progress;
    float aspect;
    float bold; // how many pixels wider letters are
};
