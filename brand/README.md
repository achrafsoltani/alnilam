# Alnilam brand

This sheet records where the name comes from, what the mark shows, and how to use the brand's files.

![The Alnilam logo](exports/alnilam-logo-light.png)

## The name

Alnilam is the central star of Orion's Belt, ε Orionis. It is a blue supergiant about 1,250 light-years away, some 270,000 times as luminous as the Sun. Its name comes from the Arabic *al-niẓām*, "the arrangement" or "the string of pearls". That name first belonged to the whole Belt, whose three stars, Alnitak, Alnilam and Mintaka, stand in a row like pearls on a string. The International Astronomical Union's Working Group on Star Names approved "Alnilam" as the star's name in 2016.

The name fits the project in two ways. A distribution strings many packages together into one arrangement, as the Belt strings its three stars. And the name honours the Arabic astronomy behind so many of the star names in use today, which suits a Moroccan system.

> **Note:** In modern Arabic, نظام (*niẓām*) means "system" or "order", which suits an operating system, but it also means "regime". In Arabic script, write the name as a transliteration of "Alnilam" rather than as النظام.

The system's full name is Alnilam Linux. Write it in full in titles and at its first mention, and Alnilam alone after that; identifiers, such as the names of packages and folders, keep the lowercase `alnilam`. The logo's wordmark reads Alnilam.

## The mark

The mark shows the three stars of Orion's Belt strung on a gold thread inside an eight-pointed star. Alnilam, at the centre, is a four-pointed star; Alnitak, lower left, and Mintaka, upper right, are pearls. The stars sit where they appear from the Northern Hemisphere when Orion is near the meridian, with Mintaka on the right. Their sizes follow their real brightness: Alnilam is the brightest of the three at magnitude 1.69, Alnitak shines at 1.77 and Mintaka at 2.23. On dark backgrounds the stars shine white with a blue glow, after Alnilam's colour as a blue supergiant. On light backgrounds Alnilam is blue and the pearls are night blue.

The eight-pointed star is drawn in saffron gold as two squares, one turned by 45 degrees, and the thread is tied to it at both ends, so that the Belt hangs inside it. Eight-pointed stars are among the motifs of zellij, the mosaic tilework found in the architecture of Morocco; remains of one survive in the fourteenth-century Marinid ruins of Chellah, in Rabat.

In the wordmark, the dot of the "i" is a small four-pointed star, which ties the word to the mark.

The angle of the thread is the sky's own. On a chart of the sky drawn north up and east to the left, the line from Alnitak to Mintaka rises to the right at 36.9 degrees; the logo's thread rises at 36.5. It therefore crosses the eight-pointed star at an angle of its own, rather than along one of the star's diagonals.

## The wallpaper and the boot menu

The wallpaper shows the whole constellation of Orion as such a chart does: north up, east to the left, every star at its catalogue position, projected onto the plane of the sky that touches it at Alnilam. The Belt is strung on the gold thread, and Alnilam is drawn as in the logo, with its points at 4.5 times its disc's radius instead of 6.5, so that it does not dwarf its two companions at the wallpaper's scale. Betelgeuse, a red supergiant, is the only warm star. The other stars' positions and magnitudes come from Wikipedia's list of stars in Orion; the Belt's magnitudes are the logo's.

A second wallpaper, which the system offers beside the first, charts the same stars in the colours of Morocco's flag: a red sky, a green thread, and at the Belt's centre, in Alnilam's place, the flag's star, drawn with the flag's proportions on a pale halo against which its green shows. Its points reach 30 pixels from the centre, so that it stays clear of its two companions' glows.

The boot menu background is the dark logo on the night sky, at 640 by 480. The live image's boot loaders render it at 640 by 480 for BIOS and 800 by 600 for UEFI, and draw their menus over its lower part, so the logo stays in the top third.

![The wallpaper](exports/alnilam-wallpaper.png)

## The flag of Morocco

Alnilam shows the flag of Morocco beside its own marks, never inside them. `flag-morocco.svg` is drawn from the text that defines the flag, Dahir no. 1-05-99 of 23 November 2005 (Bulletin officiel no. 5378 of 15 December 2005, page 834). The text describes a bright red field whose height is two thirds of its length, and an open, palm-green star of five continuous branches, one point upward. The star is set in a circle whose radius is one sixth of the flag's length and whose centre is where the diagonals meet, and each branch is one twentieth as wide as it is long. The drawing reads the last two rules as the flag's drawing on Wikimedia Commons does: the star's outer points touch the circle, and a branch's length is measured from point to point. The dahir gives the colours no values; `#C1272D` and `#006233` are those of the Commons drawing.

- Never put the flag inside the logo, the icon or the wordmark, nor the logo on the flag. Article 6ter of the Paris Convention bars the flags of states as parts of trademarks without the authorisation of the state concerned.

- Show the flag whole and in its proportions: do not recolour, crop, stretch or rotate it, and do not draw over it.

![The flag of Morocco](exports/flag-morocco.png)

## Colours

| Colour | Hex | Use |
|---|---|---|
| Night | `#0B1B33` | Dark backgrounds; the wordmark and the pearls on light backgrounds |
| Deep night | `#17345F` | The icon's background gradient, with Night |
| Alnilam blue | `#7FB8FF` | The glows and the i's star on dark backgrounds |
| Deep Alnilam blue | `#3D7FD9` | Alnilam, its glow and the i's star on light backgrounds |
| Starlight | `#F5F8FF` | The stars and the wordmark on dark backgrounds |
| Saffron gold | `#E8B547` | The eight-pointed star and the thread on dark backgrounds |
| Deep saffron gold | `#B8862A` | The eight-pointed star and the thread on light backgrounds |
| Betelgeuse | `#FFB36B` | Betelgeuse's glow, in the wallpaper only |

## Typography

The wordmark is set in Inter Display SemiBold (weight 600) at 148 units. Inter is published by The Inter Project Authors under the SIL Open Font Licence 1.1 and packaged in Debian as `fonts-inter`. The "i" is a dotless ı topped by the star. The text is live in the masters; the exports include outlined versions, in which the text has become shapes, for systems without the font.

## Files

The masters are the files to edit, in Inkscape, Illustrator, Figma or Affinity:

- `alnilam-icon.svg`: the mark on its night-blue rounded square, for application icons and favicons;

- `alnilam-logo-light.svg`: the mark and wordmark, for light backgrounds;

- `alnilam-logo-dark.svg`: the mark and wordmark, for dark backgrounds;

- `alnilam-wallpaper.svg` and `alnilam-wallpaper-morocco.svg`: the two wallpapers, 1,920 by 1,080, which `tools/wallpaper.py` draws from the catalogue positions: to change them, change the script and run it again (`python3 -I brand/tools/wallpaper.py`);

- `alnilam-boot-splash.svg`: the boot menu background, 640 by 480;

- `flag-morocco.svg`: the flag of Morocco, 900 by 600, drawn from its dahir.

The exports in `exports/` are generated from the masters by `make brand`. Never edit them by hand. They comprise the icon as PNG at 512, 256, 128, 64 and 32 pixels and as PDF; each logo as PNG 1,640 pixels wide, as PDF and as outlined SVG; the dark logo on its night background, for light pages; the two wallpapers as PNG previews; the boot menu background as PNG and as outlined SVG, which is the copy the live image uses; and the flag as PNG 900 pixels wide and as PDF.

The packages that put the brand into the system, in `packages/alnilam-base`, render their own PNG files from the icon, the wallpaper and the outlined dark logo when they are built.

## Use

- Use the light logo on light backgrounds and the dark logo on dark ones. The icon carries its own background.

- Leave clear space around the logo of at least a quarter of its height.

- Do not recolour, stretch, rotate or rearrange the stars: their sizes and positions follow the real Belt.

- Do not use the icon below 32 pixels or the logo below 160 pixels in width.

## Licence

The brand's masters and exports are licensed under the Creative Commons Attribution-ShareAlike 4.0 International licence, whose text is in [LICENSES/CC-BY-SA-4.0.txt](../LICENSES/CC-BY-SA-4.0.txt), and its tools under the GNU General Public License, version 2 or later. The flag of Morocco is a state's emblem, not the project's: the project claims no rights in its drawing of it, `flag-morocco.svg` and its exports, which it dedicates to the public domain under CC0 1.0, whose text is in [LICENSES/CC0-1.0.txt](../LICENSES/CC0-1.0.txt). The licences cover the files only and grant no trademark rights: do not use the Alnilam name or logo in a way that suggests that the project endorses something.

## Sources

- [Alnilam](https://en.wikipedia.org/wiki/Alnilam), [Alnitak](https://en.wikipedia.org/wiki/Alnitak) and [Mintaka](https://en.wikipedia.org/wiki/Mintaka) on Wikipedia, for the stars' nature, distances and magnitudes.

- [List of stars in Orion](https://en.wikipedia.org/wiki/List_of_stars_in_Orion) on Wikipedia, for the positions (J2000) and magnitudes of the wallpaper's other stars.

- [Alnilam](https://kids.britannica.com/students/article/Alnilam/309791) in Britannica, for the name's meaning.

- [Zellij](https://en.wikipedia.org/wiki/Zellij) on Wikipedia, for the eight-pointed stars of zellij and their remains at Chellah.

- [نظام](https://en.wiktionary.org/wiki/%D9%86%D8%B8%D8%A7%D9%85) on Wiktionary, for the modern meanings of the Arabic word.
