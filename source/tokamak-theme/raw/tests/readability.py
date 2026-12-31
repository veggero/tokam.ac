#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
# SPDX-License-Identifier: LGPL-2.0-or-later
"""
The accent color can be bright, dark or grey: all that the Tokamak schemes write with it or on it has to be readable (3 : 1).

Applies each scheme with plasma-apply-colorscheme to a configuration of its own, for vivid accent colors of every hue and for
greys, and checks the colors that land in kdeglobals.
"""
import colorsys
import configparser
import os
import subprocess
import sys
import tempfile

GROUPS = ["Colors:Window", "Colors:View", "Colors:Button", "Colors:Selection", "Colors:Tooltip", "Colors:Complementary",
          "Colors:Header", "Colors:Header][Inactive"]
ROLES = ["Normal", "Active", "Link", "Visited", "Negative", "Neutral", "Positive"]


def luma(rgb):
    # As KColorUtils::luma()
    r, g, b = (c / 255 for c in rgb)
    return 0.2126 * r**2.2 + 0.7152 * g**2.2 + 0.0722 * b**2.2


def contrast(a, b):
    la, lb = sorted((luma(a), luma(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def accent_colors():
    yield from ["#000000", "#ffffff", "#808080", "#a0a0a4"]
    for hue in range(0, 360, 5):
        r, g, b = colorsys.hls_to_rgb(hue / 360, 128 / 255, 1)
        yield "#%02x%02x%02x" % (round(r * 255), round(g * 255), round(b * 255))


def main():
    schemes_dir = sys.argv[1]
    failures = []
    for scheme in ["TokamakLight", "TokamakDark"]:
        with tempfile.TemporaryDirectory() as home:
            data = os.path.join(home, "data")
            os.makedirs(os.path.join(data, "color-schemes"))
            for name in os.listdir(schemes_dir):
                os.symlink(os.path.join(schemes_dir, name), os.path.join(data, "color-schemes", name))
            env = dict(os.environ, XDG_CONFIG_HOME=os.path.join(home, "config"), XDG_DATA_HOME=data)
            subprocess.run(["plasma-apply-colorscheme", scheme], env=env, check=True, capture_output=True)
            for accent in accent_colors():
                subprocess.run(["plasma-apply-colorscheme", "--accent-color", accent], env=env, check=True, capture_output=True)
                config = configparser.ConfigParser(interpolation=None, strict=False)
                config.optionxform = str
                config.read(os.path.join(home, "config", "kdeglobals"))
                for group in GROUPS:
                    background = tuple(int(c) for c in config[group]["BackgroundNormal"].split(","))
                    for role in ROLES:
                        color = tuple(int(c) for c in config[group]["Foreground" + role].split(","))
                        ratio = contrast(color, background)
                        if ratio < 2.99:  # the 8 bits of a channel take some of the 3 : 1
                            failures.append(f"{scheme}, accent {accent}: {role} of {group} {ratio:.2f} : 1")
    print("\n".join(failures) or "all readable")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
