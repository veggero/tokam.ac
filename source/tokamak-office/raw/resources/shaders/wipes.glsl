// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// When each point is reached by a wipe: 0 at once, 1 at the end. `p` goes from 0 to 1 across what is
// wiped, y down; `count` is how many bars, blades or cells there are. The kinds are TransitionLook::Wipe's.

const float pi = 3.14159265;

float random(vec2 p)
{
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

// Turns clockwise from twelve o'clock, 0 to 1.
float turnOf(vec2 v) { return fract(atan(v.x, -v.y) / (2.0 * pi) + 1.0); }

// How much a polygon of `corners` corners grows to reach a point. The first corner is up; `inset` is how far the middle
// of a side is, 1 being the corners' distance.
float figureOf(vec2 v, float corners, float inset)
{
    float side = 2.0 * pi / corners;
    float a = abs(mod(atan(v.x, -v.y) + side / 2.0, side) - side / 2.0);
    vec2 corner = vec2(1.0, 0.0), middle = inset * vec2(cos(side / 2.0), sin(side / 2.0));
    vec2 normal = vec2(middle.y - corner.y, corner.x - middle.x);
    vec2 q = length(v) * vec2(cos(a), sin(a));
    return dot(q, normal) / dot(corner, normal);
}

// Along the rows of cells, back and forth.
float snakeOf(vec2 p, float n)
{
    float row = min(floor(p.y * n), n - 1.0);
    return (row + (mod(row, 2.0) < 0.5 ? p.x : 1.0 - p.x)) / n;
}

float diagonalSnakeOf(vec2 p, float n)
{
    float line = min(floor((p.x + p.y) * n), 2.0 * n - 1.0);
    float along = mod(line, 2.0) < 0.5 ? p.x : p.y;
    float room = min(line + 1.0, 2.0 * n - line) / n;
    return (line + clamp((along - max(0.0, line / n - 1.0)) / room, 0.0, 1.0)) / (2.0 * n);
}

// From the outside in, ring after ring of cells.
float spiralOf(vec2 p, float n)
{
    vec2 cell = min(floor(p * n), n - 1.0);
    float ring = min(min(cell.x, cell.y), min(n - 1.0 - cell.x, n - 1.0 - cell.y));
    float edge = n - 2.0 * ring;
    float before = n * n - edge * edge;
    vec2 q = p * n - ring;
    vec2 c = cell - ring;
    float along;
    if (edge < 1.5) along = q.x;
    else if (c.y < 0.5 && c.x < edge - 1.0) along = q.x;
    else if (c.x > edge - 1.5 && c.y < edge - 1.0) along = edge - 1.0 + q.y;
    else if (c.y > edge - 1.5 && c.x > 0.5) along = 2.0 * (edge - 1.0) + edge - q.x;
    else along = 3.0 * (edge - 1.0) + edge - q.y;
    return (before + along) / (n * n);
}

float wipeTime(vec2 p, int kind, float count, float aspect)
{
    vec2 c = p - 0.5;
    // The same, in a square world: circles stay round.
    vec2 round = vec2(c.x * aspect, c.y);
    float reach = length(vec2(aspect, 1.0)) / 2.0;
    switch (kind) {
    case 0: return p.x;
    case 1: return fract(p.x * count);
    case 2: return max(p.x, p.y); // box from a corner
    case 3: return max(abs(c.x) * 2.0, p.y); // box from the middle of a side
    case 4: { vec2 q = min(p, 1.0 - p); return 2.0 * max(q.x, q.y); } // four boxes from the corners
    case 5: { vec2 q = min(p, 1.0 - p); return 4.0 * max(abs(q.x - 0.25), abs(q.y - 0.25)); }
    case 6: return 2.0 * abs(c.x); // barn doors
    case 7: return 4.0 * min(abs(c.x), abs(c.y));
    case 8: return 2.0 * max(abs(c.x), abs(c.y));
    case 9: return abs(c.x) + abs(c.y);
    case 10: { float s = abs(c.x) + abs(c.y); return s < 0.25 ? 1.0 - s * 4.0 : (s - 0.25) / 0.75; }
    case 11: return (p.y + 2.0 * abs(c.x)) / 2.0; // vee
    case 12: return (p.y + floor(p.x * count) / count) / 2.0; // waterfall
    case 13: return fract(turnOf(round) * count); // clock, pinwheel
    case 14: { float a = turnOf(round); return 2.0 * min(a, 1.0 - a); } // fan from the middle
    case 15: { float a = turnOf(vec2(round.x, round.y - 0.5)); return 4.0 * min(a, 1.0 - a); } // fan from the bottom
    case 16: { float a = turnOf(round); return 4.0 * min(min(a, 1.0 - a), abs(a - 0.5)); } // two fans
    case 17: return clamp((turnOf(vec2(round.x, round.y + 0.5)) - 0.25) * 2.0, 0.0, 1.0); // sweep from the middle of a side
    case 18: return clamp((turnOf(vec2(p.x * aspect, p.y)) - 0.25) * 4.0, 0.0, 1.0); // from a corner
    case 19: { // two sweeps, the same way
        float a = turnOf(vec2(round.x, round.y + 0.5)), b = turnOf(vec2(-round.x, 0.5 - round.y));
        return clamp((min(a < 0.25 ? 1.0 : a, b < 0.25 ? 1.0 : b) - 0.25) * 4.0, 0.0, 1.0);
    }
    case 20: { // two sweeps from facing sides
        float a = turnOf(vec2(round.x, round.y + 0.5)), b = turnOf(vec2(round.x, 0.5 - round.y));
        return clamp((min(a < 0.25 ? 1.0 : a, b < 0.25 ? 1.0 : b) - 0.25) * 2.0, 0.0, 1.0);
    }
    case 21: return length(round) / reach; // circle
    case 22: return length(vec2(c.x * min(1.0, aspect * aspect), c.y)) * 1.41421356; // oval: as wide as what it wipes, or the other way
    case 23: { // eye
        float w = 0.5 * aspect;
        vec2 q = abs(round) / vec2(w, 0.5);
        return clamp((q.x * q.x + q.y) / 2.0, 0.0, 1.0);
    }
    case 24: { // rounded box
        vec2 q = abs(c) * 2.0;
        return pow(pow(q.x, 5.0) + pow(q.y, 5.0), 0.2) / pow(2.0, 0.2);
    }
    case 25: return clamp(figureOf(round, count, cos(pi / count)) / (reach / cos(pi / count)), 0.0, 1.0); // triangle, pentagon, hexagon
    case 26: return clamp(figureOf(round, count, 0.5) / (reach * 2.0), 0.0, 1.0); // star
    case 27: { // arrow head
        vec2 q = vec2(abs(round.x), round.y);
        return clamp(max(q.x * 1.7 - q.y, q.y - q.x * 0.55) / (1.7 * aspect / 2.0 + 0.5), 0.0, 1.0);
    }
    case 28: { // zigzag
        float d = 1.0 / count, z = abs(fract(p.y * count) - 0.5) * 2.0 * d;
        return (p.x + z) / (1.0 + d);
    }
    case 29: {
        float d = 1.0 / count, z = (abs(fract(p.y * count) - 0.5) - 0.25) * d;
        return clamp(2.0 * abs(c.x + z), 0.0, 1.0);
    }
    case 30: return snakeOf(p, count);
    case 31: return diagonalSnakeOf(p, count);
    case 32: return spiralOf(p, count);
    case 33: return snakeOf(vec2(p.x, min(p.y, 1.0 - p.y) * 2.0), count / 2.0); // snakes from the top and the bottom
    case 34: return snakeOf(p.y < 0.5 ? vec2(p.x, p.y * 2.0) : vec2(1.0 - p.x, (1.0 - p.y) * 2.0), count / 2.0);
    case 35: return diagonalSnakeOf(p.x + p.y < 1.0 ? p : 1.0 - p, count) * 2.0;
    case 36: return spiralOf(vec2(p.x, fract(p.y * 2.0)), count); // boxed snakes: two, four
    case 37: return spiralOf(fract(p * 2.0), count);
    case 38: { // two sweeps from facing corners
        float a = turnOf(vec2(p.x * aspect, p.y)), b = turnOf(vec2((1.0 - p.x) * aspect, 1.0 - p.y));
        return clamp((min(a < 0.25 ? 1.0 : a, b < 0.25 ? 1.0 : b) - 0.25) * 8.0, 0.0, 1.0);
    }
    case 39: return random(vec2(floor(p.x * count), 7.0)); // random bars
    case 40: { // checkerboard
        float row = floor(p.y * count);
        return fract(p.x * count / 2.0 + mod(row, 2.0) / 2.0);
    }
    case 41: return random(floor(vec2(p.x * aspect, p.y) * count) * vec2(17.3, 31.7) + 3.0); // dissolve
    case 42: { // heart
        vec2 q = round / reach * 1.05 + vec2(0.0, 0.1);
        float a = atan(abs(q.x), -q.y) / pi;
        float r = (13.0 * a - 22.0 * a * a + 10.0 * a * a * a) / (6.0 - 5.0 * a);
        return clamp(length(q) / max(r, 0.12) * 0.62, 0.0, 1.0);
    }
    case 43: { // keyhole
        float hole = length(round - vec2(0.0, -0.12)) / 0.2;
        float slot = max(abs(round.x) / max(0.02, 0.09 + (round.y + 0.1) * 0.22), round.y < -0.1 ? 9.0 : round.y / 0.32);
        return clamp(min(hole, slot) / (reach / 0.2), 0.0, 1.0);
    }
    }
    return 0.0;
}

// How much of the new is there: `look` is kind, count, a turn in radians, 1 mirrored + 2 upside down + 4 from the outside in.
float wiped(vec2 p, vec4 look, float progress, float aspect)
{
    int flags = int(look.w + 0.5);
    if ((flags & 1) != 0) p.x = 1.0 - p.x;
    if ((flags & 2) != 0) p.y = 1.0 - p.y;
    if (look.z != 0.0) {
        float s = sin(look.z), c = cos(look.z);
        p = mat2(c, -s, s, c) * (p - 0.5);
        // At half a right angle its corners reach further.
        p = (abs(s * c) > 0.1 ? p / 1.41421356 : p) + 0.5;
        if (abs(c) < 0.5) aspect = 1.0 / aspect;
    }
    float at = clamp(wipeTime(p, int(look.x + 0.5), look.y, aspect), 0.0, 1.0);
    if ((flags & 4) != 0) at = 1.0 - at;
    // The edge is a pixel or two wide; where the time jumps, from one cell to the next, it is no edge.
    float soft = clamp(fwidth(at) * 1.5, 0.0005, 0.02);
    return clamp((progress * (1.0 + soft) - at) / soft, 0.0, 1.0);
}
