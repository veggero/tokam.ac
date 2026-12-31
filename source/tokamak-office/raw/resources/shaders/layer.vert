#version 440
// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later
#extension GL_GOOGLE_include_directive : require

#include "layer.glsl"

layout(location = 0) in vec4 vertex;
layout(location = 1) in vec2 pictureAt;
layout(location = 2) in vec2 shapeAt;
layout(location = 0) out vec2 inPicture;
layout(location = 1) out vec2 inShape;

void main()
{
    inPicture = pictureAt;
    inShape = shapeAt;
    gl_Position = qt_Matrix * vertex;
}
