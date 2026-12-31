// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQml

// The gradients, textures, dashes and line ends LibreOffice comes with, by the names it takes them by. Made by tools/presets.py.
QtObject {
    function picture(name) { return Qt.resolvedUrl("../../resources/textures/" + name) }
    readonly property var gradients: [
        { name: "Pastel Bouquet", text: i18nc("@item a gradient", "Pastel Bouquet"), style: "linear", angle: 30.0, border: 0.0, x: 0.5, y: 0.5, stops: [[0, "#dde8cb"], [1, "#ffd7d7"]] },
        { name: "Pastel Dream", text: i18nc("@item a gradient", "Pastel Dream"), style: "rectangular", angle: 45.0, border: 0.0, x: 0.5, y: 0.5, stops: [[0, "#ffd7d7"], [1, "#b4c7dc"]] },
        { name: "Blue Touch", text: i18nc("@item a gradient", "Blue Touch"), style: "linear", angle: 1.0, border: 0.0, x: 0.5, y: 0.5, stops: [[0, "#b4c7dc"], [1, "#dee6ef"]] },
        { name: "Blank with Gray", text: i18nc("@item a gradient", "Blank with Gray"), style: "linear", angle: 90.0, border: 0.75, x: 0.5, y: 0.5, stops: [[0, "#ffffff"], [1, "#dddddd"]] },
        { name: "London Mist", text: i18nc("@item a gradient", "London Mist"), style: "linear", angle: 30.0, border: 0.0, x: 0.5, y: 0.5, stops: [[0, "#cccccc"], [1, "#666666"]] },
        { name: "Submarine", text: i18nc("@item a gradient", "Submarine"), style: "linear", angle: 0.0, border: 0.0, x: 0.5, y: 0.5, stops: [[0, "#dde8cb"], [1, "#b4c7dc"]] },
        { name: "Midnight", text: i18nc("@item a gradient", "Midnight"), style: "linear", angle: 0.0, border: 0.0, x: 0.5, y: 0.5, stops: [[0, "#000000"], [1, "#2a6099"]] },
        { name: "Deep Ocean", text: i18nc("@item a gradient", "Deep Ocean"), style: "radial", angle: 0.0, border: 0.0, x: 0.5, y: 0.5, stops: [[0, "#000000"], [1, "#729fcf"]] },
        { name: "Mahogany", text: i18nc("@item a gradient", "Mahogany"), style: "square", angle: 45.0, border: 0.0, x: 0.5, y: 0.5, stops: [[0, "#000000"], [1, "#8d281e"]] },
        { name: "Green Grass", text: i18nc("@item a gradient", "Green Grass"), style: "linear", angle: 30.0, border: 0.0, x: 0.5, y: 0.5, stops: [[0, "#ffff00"], [1, "#81d41a"]] },
        { name: "Neon Light", text: i18nc("@item a gradient", "Neon Light"), style: "ellipsoid", angle: 0.0, border: 0.15, x: 0.5, y: 0.5, stops: [[0, "#127622"], [1, "#ffffff"]] },
        { name: "Sunshine", text: i18nc("@item a gradient", "Sunshine"), style: "radial", angle: 0.0, border: 0.33, x: 0.66, y: 0.33, stops: [[0, "#ffbf00"], [1, "#ffff00"]] },
        { name: "Rainbow", text: i18nc("@item a gradient", "Rainbow"), style: "radial", angle: 0.0, border: 0.0, x: 0.5, y: 1.0, stops: [[0.2, "#ffffff"], [0.2, "#ff0000"], [0.4, "#ffff00"], [0.5, "#00ff00"], [0.65, "#00ffff"], [0.8, "#ff00ff"], [0.8, "#ffffff"]] },
        { name: "Sunrise", text: i18nc("@item a gradient", "Sunrise"), style: "linear", angle: 0.0, border: 0.0, x: 0.5, y: 0.5, stops: [[0.0, "#38a8b6"], [0.5, "#81c8c4"], [0.75, "#b7ceb2"], [1.0, "#d6a085"]] },
        { name: "Sundown", text: i18nc("@item a gradient", "Sundown"), style: "linear", angle: 0.0, border: 0.0, x: 0.5, y: 0.5, stops: [[0.0, "#0f0b57"], [0.3, "#644eb0"], [0.5, "#d392d6"], [0.75, "#febbc2"], [1.0, "#ffbb70"]] }
    ]
    readonly property var textures: [
        { name: "Painted White", text: i18nc("@item a texture to fill with", "Painted White"), picture: "painted-white.jpg" },
        { name: "Paper Texture", text: i18nc("@item a texture to fill with", "Paper Texture"), picture: "texture-paper.jpg" },
        { name: "Paper Crumpled", text: i18nc("@item a texture to fill with", "Paper Crumpled"), picture: "crumpled-paper.jpg" },
        { name: "Parchment Paper", text: i18nc("@item a texture to fill with", "Parchment Paper"), picture: "parchment-paper.jpg" },
        { name: "Fence", text: i18nc("@item a texture to fill with", "Fence"), picture: "fence.jpg" },
        { name: "Invoice Paper", text: i18nc("@item a texture to fill with", "Invoice Paper"), picture: "invoice-paper.jpg" },
        { name: "Maple Leaves", text: i18nc("@item a texture to fill with", "Maple Leaves"), picture: "maple-leaves.jpg" },
        { name: "Lawn", text: i18nc("@item a texture to fill with", "Lawn"), picture: "leaf.jpg" },
        { name: "Colorful Pebbles", text: i18nc("@item a texture to fill with", "Colorful Pebbles"), picture: "stones.jpg" },
        { name: "Coffee Beans", text: i18nc("@item a texture to fill with", "Coffee Beans"), picture: "coffee.jpg" },
        { name: "Little Clouds", text: i18nc("@item a texture to fill with", "Little Clouds"), picture: "cloud.jpg" },
        { name: "Bathroom Tiles", text: i18nc("@item a texture to fill with", "Bathroom Tiles"), picture: "tiles.jpg" },
        { name: "Concrete", text: i18nc("@item a texture to fill with", "Concrete"), picture: "concrete.jpg" },
        { name: "Paper Graph", text: i18nc("@item a texture to fill with", "Paper Graph"), picture: "graph-paper.jpg" },
        { name: "Zebra", text: i18nc("@item a texture to fill with", "Zebra"), picture: "zebra.jpg" },
        { name: "Wall of Rock", text: i18nc("@item a texture to fill with", "Wall of Rock"), picture: "rock-wall.jpg" },
        { name: "Brick Wall", text: i18nc("@item a texture to fill with", "Brick Wall"), picture: "brick-wall.jpg" },
        { name: "Stone Wall", text: i18nc("@item a texture to fill with", "Stone Wall"), picture: "stone-wall.jpg" },
        { name: "Floral", text: i18nc("@item a texture to fill with", "Floral"), picture: "floral.jpg" },
        { name: "Space", text: i18nc("@item a texture to fill with", "Space"), picture: "space.jpg" },
        { name: "Color Stripes", text: i18nc("@item a texture to fill with", "Color Stripes"), picture: "color-stripes.jpg" },
        { name: "Ice light", text: i18nc("@item a texture to fill with", "Ice light"), picture: "ice-light.jpg" },
        { name: "Pool", text: i18nc("@item a texture to fill with", "Pool"), picture: "pool.jpg" },
        { name: "Marble", text: i18nc("@item a texture to fill with", "Marble"), picture: "marble.jpg" },
        { name: "Sand light", text: i18nc("@item a texture to fill with", "Sand light"), picture: "sand-light.jpg" },
        { name: "Stone", text: i18nc("@item a texture to fill with", "Stone"), picture: "stone.jpg" },
        { name: "White Diffusion", text: i18nc("@item a texture to fill with", "White Diffusion"), picture: "white-diffusion.jpg" },
        { name: "Surface", text: i18nc("@item a texture to fill with", "Surface"), picture: "surface.jpg" },
        { name: "Cardboard", text: i18nc("@item a texture to fill with", "Cardboard"), picture: "cardboard.jpg" },
        { name: "Studio", text: i18nc("@item a texture to fill with", "Studio"), picture: "studio.jpg" }
    ]
    readonly property var patterns: [
        { name: "5 Percent", text: i18nc("@item a pattern to fill with", "5 Percent"), picture: "01_pct5.png" },
        { name: "10 Percent", text: i18nc("@item a pattern to fill with", "10 Percent"), picture: "02_pct10.png" },
        { name: "20 Percent", text: i18nc("@item a pattern to fill with", "20 Percent"), picture: "03_pct20.png" },
        { name: "Dashed Downward Diagonal", text: i18nc("@item a pattern to fill with", "Dashed Downward Diagonal"), picture: "28_dashDnDiag.png" },
        { name: "Dotted Grid", text: i18nc("@item a pattern to fill with", "Dotted Grid"), picture: "45_dotGrid.png" },
        { name: "Dashed Dotted Upward Diagonal", text: i18nc("@item a pattern to fill with", "Dashed Dotted Upward Diagonal"), picture: "56_dashdotUpDiag.png" },
        { name: "Horizontal Brick", text: i18nc("@item a pattern to fill with", "Horizontal Brick"), picture: "35_horzBrick.png" },
        { name: "Diagonal Brick", text: i18nc("@item a pattern to fill with", "Diagonal Brick"), picture: "40_diagBrick.png" },
        { name: "Shingle", text: i18nc("@item a pattern to fill with", "Shingle"), picture: "47_shingle.png" },
        { name: "Zig Zag", text: i18nc("@item a pattern to fill with", "Zig Zag"), picture: "38_zigZag.png" },
        { name: "Weave", text: i18nc("@item a pattern to fill with", "Weave"), picture: "44_weave.png" },
        { name: "Sphere", text: i18nc("@item a pattern to fill with", "Sphere"), picture: "43_sphere.png" },
        { name: "Dashed Horizontal", text: i18nc("@item a pattern to fill with", "Dashed Horizontal"), picture: "32_dashHorz.png" },
        { name: "Large Confetti", text: i18nc("@item a pattern to fill with", "Large Confetti"), picture: "33_lgConfetti.png" },
        { name: "Divot", text: i18nc("@item a pattern to fill with", "Divot"), picture: "46_divot.png" }
    ]
    // Lengths in widths of the line.
    readonly property var dashes: [
        { name: "Dot", text: i18nc("@item a kind of dashed line", "Dot"), round: false, dash: 1.0, dots: 0, gap: 1.0 },
        { name: "Dot (Rounded)", text: i18nc("@item a kind of dashed line", "Dot (Rounded)"), round: true, dash: 0.01, dots: 0, gap: 1.99 },
        { name: "Long Dot", text: i18nc("@item a kind of dashed line", "Long Dot"), round: false, dash: 1.0, dots: 0, gap: 3.0 },
        { name: "Long Dot (Rounded)", text: i18nc("@item a kind of dashed line", "Long Dot (Rounded)"), round: true, dash: 0.01, dots: 0, gap: 3.99 },
        { name: "Dash", text: i18nc("@item a kind of dashed line", "Dash"), round: false, dash: 3.0, dots: 0, gap: 1.0 },
        { name: "Dash (Rounded)", text: i18nc("@item a kind of dashed line", "Dash (Rounded)"), round: true, dash: 2.01, dots: 0, gap: 1.99 },
        { name: "Long Dash", text: i18nc("@item a kind of dashed line", "Long Dash"), round: false, dash: 4.0, dots: 0, gap: 3.0 },
        { name: "Long Dash (Rounded)", text: i18nc("@item a kind of dashed line", "Long Dash (Rounded)"), round: true, dash: 3.01, dots: 0, gap: 3.99 },
        { name: "Double Dash", text: i18nc("@item a kind of dashed line", "Double Dash"), round: false, dash: 8.0, dots: 0, gap: 3.0 },
        { name: "Double Dash (Rounded)", text: i18nc("@item a kind of dashed line", "Double Dash (Rounded)"), round: true, dash: 7.01, dots: 0, gap: 3.99 },
        { name: "Dash Dot", text: i18nc("@item a kind of dashed line", "Dash Dot"), round: false, dash: 3.0, dots: 1, gap: 1.0 },
        { name: "Dash Dot (Rounded)", text: i18nc("@item a kind of dashed line", "Dash Dot (Rounded)"), round: true, dash: 2.01, dots: 1, gap: 1.99 },
        { name: "Long Dash Dot", text: i18nc("@item a kind of dashed line", "Long Dash Dot"), round: false, dash: 4.0, dots: 1, gap: 3.0 },
        { name: "Long Dash Dot (Rounded)", text: i18nc("@item a kind of dashed line", "Long Dash Dot (Rounded)"), round: true, dash: 3.01, dots: 1, gap: 3.99 },
        { name: "Double Dash Dot", text: i18nc("@item a kind of dashed line", "Double Dash Dot"), round: false, dash: 8.0, dots: 1, gap: 3.0 },
        { name: "Double Dash Dot (Rounded)", text: i18nc("@item a kind of dashed line", "Double Dash Dot (Rounded)"), round: true, dash: 7.01, dots: 1, gap: 3.99 },
        { name: "Dash Dot Dot", text: i18nc("@item a kind of dashed line", "Dash Dot Dot"), round: false, dash: 3.0, dots: 2, gap: 1.0 },
        { name: "Dash Dot Dot (Rounded)", text: i18nc("@item a kind of dashed line", "Dash Dot Dot (Rounded)"), round: true, dash: 2.01, dots: 2, gap: 1.99 },
        { name: "Double Dash Dot Dot", text: i18nc("@item a kind of dashed line", "Double Dash Dot Dot"), round: false, dash: 8.0, dots: 2, gap: 3.0 },
        { name: "Double Dash Dot Dot (Rounded)", text: i18nc("@item a kind of dashed line", "Double Dash Dot Dot (Rounded)"), round: true, dash: 7.01, dots: 2, gap: 3.99 }
    ]
    // Pointing up, in a box of their own.
    readonly property var ends: [
        { name: "Arrow short", text: i18nc("@item what a line ends with", "Arrow short"), box: [0.0, 7.0, 20.0, 13.0], path: "M 0,20 10,7 20,20 Z" },
        { name: "Concave short", text: i18nc("@item what a line ends with", "Concave short"), box: [0.0, 826.0, 1131.0, 754.0], path: "M 565.5 826.01953 L 0 1580 L 114 1495 L 250 1427 L 398 1381 L 559 1364 L 720 1377 L 873 1423 L 1013 1491 L 1131 1580 L 565.5 826.01953 z" },
        { name: "Arrow", text: i18nc("@item what a line ends with", "Arrow"), box: [0.0, 0.0, 20.0, 20.0], path: "M 0,20 10,0 20,20 Z" },
        { name: "Triangle", text: i18nc("@item what a line ends with", "Triangle"), box: [0.0, 0.0, 1013.0, 1130.0], path: "M1009 1050l-449-1008-22-30-29-12-34 12-21 26-449 1012-5 13v8l5 21 12 21 17 13 21 4h903l21-4 21-13 9-21 4-21v-8z" },
        { name: "Concave", text: i18nc("@item what a line ends with", "Concave"), box: [0.0, 0.0, 1131.0, 1580.0], path: "M1013 1491l118 89-567-1580-564 1580 114-85 136-68 148-46 161-17 161 13 153 46z" },
        { name: "Arrow large", text: i18nc("@item what a line ends with", "Arrow large"), box: [0.0, 0.0, 20.0, 40.0], path: "M 0,40 10,0 20,40 Z" },
        { name: "Circle", text: i18nc("@item what a line ends with", "Circle"), box: [0.0, 0.0, 1131.0, 1131.0], path: "M462 1118l-102-29-102-51-93-72-72-93-51-102-29-102-13-105 13-102 29-106 51-102 72-89 93-72 102-50 102-34 106-9 101 9 106 34 98 50 93 72 72 89 51 102 29 106 13 102-13 105-29 102-51 102-72 93-93 72-98 51-106 29-101 13z" },
        { name: "Square", text: i18nc("@item what a line ends with", "Square"), box: [0.0, 0.0, 10.0, 10.0], path: "M0 0h10v10h-10z" },
        { name: "Square 45", text: i18nc("@item what a line ends with", "Square 45"), box: [0.0, 0.0, 1131.0, 1131.0], path: "M0 564l564 567 567-567-567-564z" },
        { name: "Diamond", text: i18nc("@item what a line ends with", "Diamond"), box: [0.0, 0.0, 3000.0, 6000.0], path: "M1500 0l1500 3000-1500 3000-1500-3000z" },
        { name: "Half Circle", text: i18nc("@item what a line ends with", "Half Circle"), box: [0.0, 600.0, 15000.0, 8146.0], path: "M 29 600 L 0 1253 L 244 3196 L 1005 5000 L 2188 6560 L 3750 7742 L 5556 8502 L 7450 8746 L 9444 8502 L 11250 7742 L 12812 6560 L 13995 5000 L 14756 3196 L 15000 1253 L 14971 600 L 29 600 z" },
        { name: "Dimension Lines", text: i18nc("@item what a line ends with", "Dimension Lines"), box: [0.0, 0.0, 836.0, 110.0], path: "M0 0h278 278 280v36 36 38h-278-278-280v-36-36z" },
        { name: "Dimension Line Arrow", text: i18nc("@item what a line ends with", "Dimension Line Arrow"), box: [0.0, 0.0, 836.0, 946.0], path: "M 0 0 L 0 110 L 418 110 L 836 110 L 836 0 L 0 0 z M 418 110 L 0 946 L 836 946 L 418 110 z" },
        { name: "Dimension Line", text: i18nc("@item what a line ends with", "Dimension Line"), box: [0.0, 0.0, 840.3, 707.4], path: "M 0 0 L 0 110 L 418 110 L 413.51953 110.74609 L 408.66602 111.86719 L 402.69141 114.48047 L 397.46484 117.8418 L 392.98438 121.57422 L 388.87695 126.42969 L 12.921875 639.08008 L 7.28125 649.53516 L 4.6679688 659.24414 L 4.2929688 665.2168 L 5.4140625 674.55273 L 8.7753906 683.88672 L 13.255859 690.98047 L 17.361328 695.46094 L 21.84375 699.19531 L 28.9375 703.30273 L 36.404297 705.91602 L 46.486328 707.41016 L 55.447266 706.66211 L 65.154297 703.67578 L 74.115234 698.07422 L 81.957031 689.48633 L 422.48047 224.62891 L 763.00391 689.48633 L 767.85742 695.46094 L 772.33789 699.19531 L 778.3125 702.55469 L 783.91406 704.79492 L 791.00781 706.66211 L 798.10156 707.03711 L 802.95508 706.66211 L 811.16992 704.79492 L 816.39844 702.92969 L 823.11914 698.82227 L 829.0918 693.59375 L 833.19922 688.36719 L 837.30664 680.52539 L 839.54688 672.68555 L 840.29297 664.09766 L 839.91992 657.75 L 838.42773 651.40234 L 835.8125 645.42773 L 831.70703 639.08008 L 456.45898 126.80273 L 452.72461 122.32227 L 449.36328 119.33398 L 445.25586 116.34766 L 439.2832 113.36133 L 433.30859 111.49414 L 428.08203 110.37305 L 426.40234 110 L 836 110 L 836 0 L 0 0 z" },
        { name: "Line short", text: i18nc("@item what a line ends with", "Line short"), box: [0.0, 641.0, 2239.0, 1601.0], path: "m 1126,641 -18,1 -12,2 -13,3 -16,7 -14,9 -12,10 -11,13 L 23.11,2059 8,2087 1,2113 0,2129 l 3,25 9,25 12,19 11,12 12,10 19,11 20,7 27,4 24,-2 26,-8 24,-15 21,-23 912,-1245 912,1245 13,16 12,10 16,9 15,6 19,5 19,1 13,-1 22,-5 14,-5 18,-11 16,-14 c 0,0 11,-14 11,-14 l 11,-21 6,-21 2,-23 -1,-17 -4,-17 -7,-16 -11,-17 -1005,-1372 -10,-12 -9,-8 -11,-8 -16,-8 -16,-5 -14,-3 z" },
        { name: "Line", text: i18nc("@item what a line ends with", "Line"), box: [0.0, 0.0, 2239.0, 2244.0], path: "M 1125,0 1080,9 1042,34 1021,64 12,2074 1,2108 0,2142 l 12,41 27,32 23,15 23,9 26,4 37,-5 31,-15 23,-21 15,-23 905,-1804 899,1804 10,17 c 0,0 12,14 12,14 l 15,13 15,9 21,8 30,4 20,-2 15,-4 17,-7 16,-10 12,-10 13,-15 12,-21 7,-22 3,-27 -2,-20 -11,-30 L 1228,64 1204,31 1168,8 Z" },
        { name: "Triangle unfilled", text: i18nc("@item what a line ends with", "Triangle unfilled"), box: [0.0, 0.0, 3000.0, 3000.0], path: "M1500 0l1500 3000h-3000zM1500 447l-1176 2353h2353z" },
        { name: "Diamond unfilled", text: i18nc("@item what a line ends with", "Diamond unfilled"), box: [0.0, 0.0, 3000.0, 6000.0], path: "M1500 0l1500 3000-1500 3000-1500-3000zM1500 447l-1276 2553 1276 2553 1276-2553z" },
        { name: "Circle unfilled", text: i18nc("@item what a line ends with", "Circle unfilled"), box: [0.0, 0.0, 3000.0, 3000.0], path: "M1500 3000c-276 0-511-63-750-201s-411-310-549-549-201-474-201-750 63-511 201-750 310-411 549-549 474-201 750-201 511 63 750 201 411 310 549 549 201 474 201 750-63 511-201 750-310 411-549 549-474 201-750 201zM1500 2800c-239 0-443-55-650-174s-356-269-476-476-174-411-174-650 55-443 174-650 269-356 476-476c207-119 411-174 650-174s443 55 650 174c207 120 356 269 476 476s174 411 174 650-55 443-174 650-269 356-476 476c-207 119-411 174-650 174z" },
        { name: "Square 45 unfilled", text: i18nc("@item what a line ends with", "Square 45 unfilled"), box: [0.0, 0.0, 3000.0, 3000.0], path: "M1500 3000l-1500-1500 1500-1500 1500 1500zM1500 2715l-1215-1215 1215-1215 1215 1215z" },
        { name: "Square unfilled", text: i18nc("@item what a line ends with", "Square unfilled"), box: [0.0, 0.0, 300.0, 300.0], path: "M0 0h300v300h-300zM20 20h260v260h-260z" },
        { name: "Half Circle unfilled", text: i18nc("@item what a line ends with", "Half Circle unfilled"), box: [0.0, 0.0, 15000.0, 8746.0], path: "M14971 0c21 229 29 423 29 653 0 690-79 1328-244 1943-165 614-416 1206-761 1804-345 597-733 1110-1183 1560-451 450-964 837-1562 1182s-1190 596-1806 760c-600 161-1223 240-1894 244v600h-100v-600c-671-4-1294-83-1894-244-616-164-1208-415-1806-760s-1111-732-1562-1182c-450-450-838-963-1183-1560-345-598-596-1190-761-1804-165-615-244-1253-244-1943 0-230 8-424 29-653l298 26 299 26c-18 211-26 390-26 601 0 635 72 1222 224 1787 151 566 383 1110 700 1659 318 550 674 1022 1088 1437 415 414 888 769 1438 1087 550 317 1095 548 1661 700 566 151 1154 223 1789 223s1223-72 1789-223c566-152 1111-383 1661-700 550-318 1023-673 1438-1087 414-415 770-887 1088-1437 317-549 549-1093 700-1659 152-565 224-1152 224-1787 0-211-8-390-26-601l299-26z" },
        { name: "Half Arrow left", text: i18nc("@item what a line ends with", "Half Arrow left"), box: [-10.0, 0.0, 10.0, 15.0], path: "M0 0m-5 0 l-5 15h5z" },
        { name: "Half Arrow right", text: i18nc("@item what a line ends with", "Half Arrow right"), box: [0.0, 0.0, 10.0, 15.0], path: "M0 0m5 0 l5 15h-5z" },
        { name: "Reversed Arrow", text: i18nc("@item what a line ends with", "Reversed Arrow"), box: [0.0, 0.0, 20.0, 30.0], path: "M10 30l-10 -30h20z" },
        { name: "Double Arrow", text: i18nc("@item what a line ends with", "Double Arrow"), box: [0.0, 0.0, 1131.0, 1918.0], path: "M737 1131h394l-564-1131-567 1131h398l-398 787h1131z" },
        { name: "CF One", text: i18nc("@item what a line ends with", "CF One"), box: [-19.0, -40.0, 38.0, 40.0], path: "M0 0 h1 v-40 h-2 v40 h1 M1 0 h-20 v-2 h20 v2 M-1 0 h20 v-2 h-20 v2z" },
        { name: "CF Only One", text: i18nc("@item what a line ends with", "CF Only One"), box: [-19.0, -40.0, 38.0, 40.0], path: "M0 0 h1 v-40 h-2 v40 h1 M1 0 h-20 v-2 h20 v2 M-1 0 h20 v-2 h-20 v2 M1 -18 h-20 v-2 h20 v2 M-1 -18 h20 v-2 h-20 v2z" },
        { name: "CF Many", text: i18nc("@item what a line ends with", "CF Many"), box: [0.0, -3000.0, 3000.0, 3000.0], path: "M1500 0l1500 -2789v-211h-114l-1286 2392v-2392h-200v2392l-1286 -2392h-114v211z" },
        { name: "CF Many One", text: i18nc("@item what a line ends with", "CF Many One"), box: [0.0, -3200.0, 3000.0, 3200.0], path: "M1500 0 h1500 v-200 h-3000 v200 M1500 -200l1500 -2789v-211h-114l-1286 2392v-2392h-200v2392l-1286 -2392h-114v211z" },
        { name: "CF Zero One", text: i18nc("@item what a line ends with", "CF Zero One"), box: [-1600.0, -4300.0, 3200.0, 5800.5], path: "M-1500 0 A1500,1500 0 1 1 -1500,1 M-1350 0 A1350,1350 0 1 1 -1350,1 M0 -1500 h100 v-2800 h-200 v2800 h100 M100 -2900 v100 h1500 v-200 h-1500 v100z M-100 -2900 v100 h-1500 v-200 h1500 v100z" },
        { name: "CF Zero Many", text: i18nc("@item what a line ends with", "CF Zero Many"), box: [-1500.0, -4500.0, 3000.0, 6000.5], path: "M-1500 0 A1500,1500 0 1 1 -1500,1 M-1350 0 A1350,1350 0 1 1 -1350,1 M0 -1500l1500 -2789v-211h-114l-1286 2392v-2392h-200v2392l-1286 -2392h-114v211z" }
    ]
}
