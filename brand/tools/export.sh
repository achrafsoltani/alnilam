#!/bin/sh
# Renders the brand's exports from its SVG masters: PNG and PDF files, and
# outlined SVG files in which the wordmark's text has become shapes. Runs
# inside the builder container (make brand), which has rsvg-convert and the
# Inter font, with the brand folder mounted at /brand.
set -eu
cd /brand
mkdir -p exports

for size in 512 256 128 64 32; do
	rsvg-convert -w "${size}" alnilam-icon.svg -o "exports/alnilam-icon-${size}.png"
done
rsvg-convert -f pdf alnilam-icon.svg -o exports/alnilam-icon.pdf

for variant in light dark; do
	master="alnilam-logo-${variant}.svg"
	rsvg-convert -f svg "${master}" -o "exports/alnilam-logo-${variant}-outlined.svg"
	rsvg-convert -f pdf "${master}" -o "exports/alnilam-logo-${variant}.pdf"
	rsvg-convert -w 1640 "${master}" -o "exports/alnilam-logo-${variant}.png"
done

# The dark logo on its night background, for pages that are themselves light.
rsvg-convert -w 1640 -b '#0B1B33' alnilam-logo-dark.svg -o exports/alnilam-logo-dark-on-night.png

# The two wallpapers (drawn by tools/wallpaper.py), as previews.
rsvg-convert -w 1920 alnilam-wallpaper.svg -o exports/alnilam-wallpaper.png
rsvg-convert -w 1920 alnilam-wallpaper-morocco.svg -o exports/alnilam-wallpaper-morocco.png

# The flag of Morocco, drawn from its dahir (see README.md): a PNG for pages
# and a PDF for print.
rsvg-convert -w 900 flag-morocco.svg -o exports/flag-morocco.png
rsvg-convert -f pdf flag-morocco.svg -o exports/flag-morocco.pdf

# The boot menu background: the live image renders the outlined copy, because
# its build has no Inter font.
rsvg-convert -f svg alnilam-boot-splash.svg -o exports/alnilam-boot-splash-outlined.svg
rsvg-convert -w 640 alnilam-boot-splash.svg -o exports/alnilam-boot-splash.png

echo "Exports written to brand/exports/"
