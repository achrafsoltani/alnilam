#!/usr/bin/env python3
"""Draws Alnilam's wallpapers, brand/alnilam-wallpaper.svg and
brand/alnilam-wallpaper-morocco.svg.

The wallpaper shows the constellation of Orion as a star chart does: north up,
east to the left, each star at its catalogue position, projected onto the
plane of the sky tangent at Alnilam. The three stars of the Belt are strung on
the brand's gold thread, and Alnilam is drawn as in the logo. On such a chart
the Belt rises to the right at 36.9 degrees, within half a degree of the
logo's thread (36.5), so the wallpaper needs no rotation to match the logo.

The Moroccan variant charts the same stars in the colours of Morocco's flag:
a red sky, a green thread, and at the Belt's centre, in Alnilam's place, the
flag's star, an open green star of five branches drawn with the flag's
proportions (brand/flag-morocco.svg): its outer points on a circle, each
branch one twentieth as wide as it is long from point to point.

Positions (J2000) and visual magnitudes come from Wikipedia's "List of stars
in Orion", retrieved on 2026-11-27. The Belt's magnitudes are the logo's, from
the three stars' own Wikipedia articles: for the multiple stars Alnitak and
Mintaka, the list gives their brightest components instead.

Run from the repository root with: python3 -I brand/tools/wallpaper.py
"""
import math
from pathlib import Path

WIDTH, HEIGHT = 1920, 1080
SCALE = 42.0              # pixels per degree of sky
CENTRE = (960.0, 556.0)   # where Alnilam is drawn

STARLIGHT = "#F5F8FF"
ALNILAM_BLUE = "#7FB8FF"
SAFFRON_GOLD = "#E8B547"
NIGHT = "#0B1B33"
DEEP_NIGHT = "#17345F"
BETELGEUSE = "#FFB36B"    # a red supergiant: the only warm star, wallpaper only

# The Moroccan variant's colours: the flag's palm green for its star, a dark
# version of the flag's red for the sky, a lighter green for the thread and a
# pale rose for the glows, which stay readable on the red.
PALM_GREEN = "#006233"
DEEP_RED = "#7A1A20"
DARK_RED = "#2E070A"
THREAD_GREEN = "#2FA265"
ROSE = "#FFD9D9"
HALO = "#FFF3F0"

# Each variant: its file, its title, and its colours for the sky's centre and
# edge, the thread and the cool glows.
VARIANTS = [
    ("alnilam-wallpaper.svg",
     "Alnilam wallpaper: Orion as charted, north up, with the Belt strung on a "
     "gold thread",
     DEEP_NIGHT, NIGHT, SAFFRON_GOLD, ALNILAM_BLUE, False),
    ("alnilam-wallpaper-morocco.svg",
     "Alnilam wallpaper in Morocco's colours: Orion as charted, north up, with "
     "the Belt strung on a green thread and the star of Morocco's flag at its "
     "centre",
     DEEP_RED, DARK_RED, THREAD_GREEN, ROSE, True),
]

# Name, right ascension (h, m, s), declination (sign, degrees, minutes,
# seconds), visual magnitude, glow colour.
STARS = [
    ("Betelgeuse", (5, 55, 10.29), (+1, 7, 24, 25.3), 0.42, BETELGEUSE),
    ("Rigel", (5, 14, 32.27), (-1, 8, 12, 5.9), 0.18, ALNILAM_BLUE),
    ("Bellatrix", (5, 25, 7.87), (+1, 6, 20, 59.0), 1.64, ALNILAM_BLUE),
    ("Saiph", (5, 47, 45.39), (-1, 9, 40, 10.6), 2.07, ALNILAM_BLUE),
    ("Meissa", (5, 35, 8.28), (+1, 9, 56, 3.0), 3.47, ALNILAM_BLUE),
    ("Hatysa", (5, 35, 25.98), (-1, 5, 54, 35.6), 2.75, ALNILAM_BLUE),
    ("Alnitak", (5, 40, 45.52), (-1, 1, 56, 33.3), 1.77, ALNILAM_BLUE),
    ("Alnilam", (5, 36, 12.81), (-1, 1, 12, 6.9), 1.69, ALNILAM_BLUE),
    ("Mintaka", (5, 32, 0.40), (-1, 0, 17, 56.7), 2.23, ALNILAM_BLUE),
]

# The flag's star in the Moroccan variant: the radius of the circle that its
# outer points touch. Its two companions' glows begin some 39 pixels from
# Alnilam, so the star stays within 30.
MOROCCO_STAR_RADIUS = 30.0


def right_ascension(h, m, s):
    return 15.0 * (h + m / 60 + s / 3600)


def declination(sign, d, m, s):
    return sign * (d + m / 60 + s / 3600)


def project(ra, dec, ra0, dec0):
    """Gnomonic projection onto the plane tangent at (ra0, dec0).

    Returns the offsets east and north of the tangent point, in degrees."""
    a, d, a0, d0 = map(math.radians, (ra, dec, ra0, dec0))
    cos_c = math.sin(d0) * math.sin(d) + math.cos(d0) * math.cos(d) * math.cos(a - a0)
    east = math.cos(d) * math.sin(a - a0) / cos_c
    north = (math.cos(d0) * math.sin(d)
             - math.sin(d0) * math.cos(d) * math.cos(a - a0)) / cos_c
    return math.degrees(east), math.degrees(north)


def radius(magnitude):
    """Radius of a star's disc: brighter stars, with smaller magnitudes, are
    drawn larger, linearly in magnitude."""
    return 1.8 + 2.0 * (3.7 - magnitude)


def star_path(x, y, r):
    """The logo's four-pointed star: tips at distance r, curves pulled in to
    14/104 of r, as in the 512-unit icon."""
    k = r * 14 / 104
    return (f"M{x:.1f} {y - r:.1f} Q{x + k:.1f} {y - k:.1f} {x + r:.1f} {y:.1f} "
            f"Q{x + k:.1f} {y + k:.1f} {x:.1f} {y + r:.1f} "
            f"Q{x - k:.1f} {y + k:.1f} {x - r:.1f} {y:.1f} "
            f"Q{x - k:.1f} {y - k:.1f} {x:.1f} {y - r:.1f} Z")


def flag_star(x, y, outer):
    """The flag's star, as in brand/flag-morocco.svg: one point up, its outer
    points on a circle of radius outer, each branch one twentieth as wide as
    it is long from point to point. Returns the path of its centre lines and
    the width of its branches."""
    width = 2 * outer * math.sin(math.radians(72)) / 20
    # A mitred point reaches beyond the centre lines' corner by half the
    # width divided by the sine of half the point's angle of 36 degrees.
    r = outer - (width / 2) / math.sin(math.radians(18))
    corners = [(x + r * math.cos(math.radians(-90 + 72 * k)),
                y + r * math.sin(math.radians(-90 + 72 * k))) for k in range(5)]
    order = [0, 2, 4, 1, 3]
    path = "M" + " L".join(f"{corners[k][0]:.2f} {corners[k][1]:.2f}" for k in order) + " Z"
    return path, width


def draw(points, title, sky_centre, sky_edge, thread, glow_colour, morocco):
    (tx, ty), (mx, my) = points["Alnitak"], points["Mintaka"]
    length = math.hypot(mx - tx, my - ty)
    ux, uy = (mx - tx) / length, (my - ty) / length
    extend = 560.0
    x1, y1 = tx - ux * extend, ty - uy * extend
    x2, y2 = mx + ux * extend, my + uy * extend

    out = []
    add = out.append
    add(f'<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH}" height="{HEIGHT}" '
        f'viewBox="0 0 {WIDTH} {HEIGHT}" preserveAspectRatio="xMidYMid slice">')
    add(f"  <title>{title}</title>")
    add("  <!-- Generated by brand/tools/wallpaper.py from catalogue positions; "
        "edit the script and run it again rather than editing this file. -->")
    add("  <defs>")
    add(f'    <radialGradient id="sky" gradientUnits="userSpaceOnUse" '
        f'cx="{CENTRE[0]:.0f}" cy="{CENTRE[1]:.0f}" r="1150">')
    add(f'      <stop offset="0" stop-color="{sky_centre}"/>')
    add(f'      <stop offset="1" stop-color="{sky_edge}"/>')
    add("    </radialGradient>")
    add(f'    <linearGradient id="thread" gradientUnits="userSpaceOnUse" '
        f'x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}">')
    add(f'      <stop offset="0" stop-color="{thread}" stop-opacity="0"/>')
    add(f'      <stop offset="0.3" stop-color="{thread}" stop-opacity="0.9"/>')
    add(f'      <stop offset="0.7" stop-color="{thread}" stop-opacity="0.9"/>')
    add(f'      <stop offset="1" stop-color="{thread}" stop-opacity="0"/>')
    add("    </linearGradient>")
    for gradient_id, colour in (("glow", glow_colour), ("glow-warm", BETELGEUSE)):
        add(f'    <radialGradient id="{gradient_id}">')
        add(f'      <stop offset="0" stop-color="{colour}" stop-opacity="0.8"/>')
        add(f'      <stop offset="0.4" stop-color="{colour}" stop-opacity="0.28"/>')
        add(f'      <stop offset="1" stop-color="{colour}" stop-opacity="0"/>')
        add("    </radialGradient>")
    if morocco:
        add('    <radialGradient id="halo">')
        add(f'      <stop offset="0" stop-color="{HALO}" stop-opacity="0.95"/>')
        add(f'      <stop offset="0.55" stop-color="{HALO}" stop-opacity="0.6"/>')
        add(f'      <stop offset="1" stop-color="{HALO}" stop-opacity="0"/>')
        add("    </radialGradient>")
    add("  </defs>")
    add("")
    add("  <!-- Night sky, lightest around the Belt -->")
    add(f'  <rect width="{WIDTH}" height="{HEIGHT}" fill="url(#sky)"/>')
    add("")
    add("  <!-- The thread through the Belt -->")
    add(f'  <line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" '
        f'stroke="url(#thread)" stroke-width="3" stroke-linecap="round"/>')
    add("")
    add("  <!-- Stars, sized by visual magnitude; glows as in the logo -->")
    for name, ra, dec, magnitude, colour in STARS:
        x, y = points[name]
        r = radius(magnitude)
        glow = "glow-warm" if colour == BETELGEUSE else "glow"
        add(f"  <!-- {name}, magnitude {magnitude} -->")
        if name == "Alnilam" and morocco:
            # The flag's star, on a pale halo against which its green shows.
            path, width = flag_star(x, y, MOROCCO_STAR_RADIUS)
            add(f'  <circle cx="{x:.1f}" cy="{y:.1f}" r="{MOROCCO_STAR_RADIUS * 1.45:.1f}" '
                f'fill="url(#halo)"/>')
            add(f'  <path d="{path}" fill="none" stroke="{PALM_GREEN}" '
                f'stroke-width="{width:.3f}" stroke-linejoin="miter" stroke-miterlimit="4"/>')
        elif name == "Alnilam":
            # The logo's star, with tips at 4.5 times the disc's radius: the
            # logo uses 6.5, which at the wallpaper's scale would dwarf its
            # two companions.
            tip = r * 4.5
            add(f'  <circle cx="{x:.1f}" cy="{y:.1f}" r="{tip * 150 / 104:.1f}" '
                f'fill="url(#{glow})"/>')
            add(f'  <path d="{star_path(x, y, tip)}" fill="{STARLIGHT}"/>')
            add(f'  <circle cx="{x:.1f}" cy="{y:.1f}" r="{tip * 16 / 104:.1f}" fill="#FFFFFF"/>')
        else:
            add(f'  <circle cx="{x:.1f}" cy="{y:.1f}" r="{r * 3.2:.1f}" '
                f'fill="url(#{glow})"/>')
            fill = "#FFF1E2" if colour == BETELGEUSE else STARLIGHT
            add(f'  <circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="{fill}"/>')
    add("</svg>")
    return "\n".join(out) + "\n"


def main():
    by_name = {s[0]: s for s in STARS}
    ra0 = right_ascension(*by_name["Alnilam"][1])
    dec0 = declination(*by_name["Alnilam"][2])

    points = {}
    for name, ra, dec, magnitude, colour in STARS:
        east, north = project(right_ascension(*ra), declination(*dec), ra0, dec0)
        # East is to the left on a chart of the sky seen from the ground.
        points[name] = (CENTRE[0] - SCALE * east, CENTRE[1] - SCALE * north)

    brand = Path(__file__).resolve().parent.parent
    for filename, title, sky_centre, sky_edge, thread, glow, morocco in VARIANTS:
        target = brand / filename
        target.write_text(draw(points, title, sky_centre, sky_edge, thread, glow, morocco),
                          encoding="utf-8")
        print(f"Wrote {target}")
    for name in by_name:
        x, y = points[name]
        print(f"{name:11s} x={x:7.1f} y={y:7.1f} r={radius(by_name[name][3]):.1f}")
    (tx, ty), (mx, my) = points["Alnitak"], points["Mintaka"]
    print(f"Belt angle: {math.degrees(math.atan2(ty - my, mx - tx)):.1f} degrees")


if __name__ == "__main__":
    main()
