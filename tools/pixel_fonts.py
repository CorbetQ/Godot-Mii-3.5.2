"""Build the five original Plaza pixel families. Requires fonttools 4.61.1.

Each hexadecimal number draws a row, MSB to the left. The last row sits on
the baseline, unless a glyph has a descender or is raised. For example
0e 11 11 1f 11 11 11 draws a five-pixel capital A with a solid crossbar.
All artwork and program in this file are original to the project.
"""
from pathlib import Path
import argparse
from io import BytesIO
import unicodedata as ud

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "android/src/main/res/font"
# Readable at 9–26 sp in short labels and longer paragraphs.
LETTERS = {
    "A":"0e 11 11 1f 11 11 11", "B":"1e 11 11 1e 11 11 1e",
    "C":"0f 10 10 10 10 10 0f", "D":"1e 11 11 11 11 11 1e",
    "E":"1f 10 10 1e 10 10 1f", "F":"1f 10 10 1e 10 10 10",
    "G":"0f 10 10 17 11 11 0f", "H":"11 11 11 1f 11 11 11",
    "I":"7 2 2 2 2 2 7", "J":"7 1 1 1 1 11 0e",
    "K":"11 12 14 18 14 12 11", "L":"8 8 8 8 8 8 f",
    "M":"11 1b 15 15 11 11 11", "N":"11 19 19 15 13 13 11",
    "O":"0e 11 11 11 11 11 0e", "P":"1e 11 11 1e 10 10 10",
    "Q":"0e 11 11 11 15 12 0d", "R":"1e 11 11 1e 14 12 11",
    "S":"0f 10 10 0e 01 01 1e", "T":"1f 4 4 4 4 4 4",
    "U":"11 11 11 11 11 11 0e", "V":"11 11 11 11 0a 0a 04",
    "W":"41 41 41 49 49 55 22", "X":"11 11 0a 04 0a 11 11",
    "Y":"11 11 0a 04 04 04 04", "Z":"1f 01 02 04 08 10 1f",
    "a":"0e 01 0f 11 0f", "b":"10 10 1e 11 11 11 1e",
    "c":"7 8 8 8 7", "d":"01 01 0f 11 11 11 0f",
    "e":"0e 11 1f 10 0f", "f":"3 4 4 f 4 4 4",
    "g":"0f 11 11 11 0f 01 0e", "h":"10 10 1e 11 11 11 11",
    "i":"1 0 1 1 1 1 1", "j":"1 0 1 1 1 1 1 1 6",
    "k":"8 8 9 a c a 9", "l":"2 2 2 2 2 2 1",
    "m":"76 49 49 49 49", "n":"1e 11 11 11 11",
    "o":"0e 11 11 11 0e", "p":"1e 11 11 11 1e 10 10",
    "q":"0f 11 11 11 0f 01 01", "r":"b c 8 8 8",
    "s":"7 8 6 1 e", "t":"4 4 f 4 4 4 3",
    "u":"11 11 11 11 0f", "v":"11 11 11 0a 04",
    "w":"41 41 49 55 22", "x":"11 0a 04 0a 11",
    "y":"11 11 11 11 0f 01 0e", "z":"1f 02 04 08 1f",
    "0":"0e 11 11 15 11 11 0e", "1":"04 0c 14 04 04 04 1f",
    "2":"0e 11 01 02 04 08 1f", "3":"1e 01 01 0e 01 01 1e",
    "4":"02 06 0a 12 1f 02 02", "5":"1f 10 10 1e 01 01 1e",
    "6":"0e 10 10 1e 11 11 0e", "7":"1f 01 02 04 08 08 08",
    "8":"0e 11 11 0e 11 11 0e", "9":"0e 11 11 0f 01 01 0e",
    "Æ":"3f 48 48 7f 48 48 4f", "æ":"76 09 7f 48 3f",
    "Œ":"3f 48 48 4f 48 48 3f", "œ":"36 49 4f 48 37",
    "Ø":"0f 11 13 15 19 11 1e", "ø":"0f 13 15 19 1e",
    "ß":"0c 12 12 14 12 11 16", "µ":"11 11 11 11 1f 10 10",
    "²":"6 1 2 4 7", "³":"6 1 2 1 6", "º":"6 9 9 6", "°":"2 5 2",
    "€":"07 08 1e 08 1e 08 07", "£":"06 09 08 1c 08 08 1f",
    "¥":"11 0a 04 1f 04 1f 04", "©":"3e 41 5d 51 5d 41 3e",
    "®":"3e 41 5d 55 59 55 41 3e", "¿":"2 0 2 2 4 9 6", "¡":"1 0 1 1 1 1 1",
    "!":"1 1 1 1 1 0 1", '"':"5 5", "#":"0a 1f 0a 0a 1f 0a",
    "$":"04 0f 14 0e 05 1e 04", "%":"19 1a 02 04 08 0b 13",
    "&":"0c 12 12 0c 15 12 0d", "'":"1 1", "(":"1 2 4 4 4 2 1",
    ")":"4 2 1 1 1 2 4", "*":"04 15 0e 15 04", "+":"4 4 1f 4 4",
    ",":"1 2", "-":"f", ".":"1", "/":"1 1 2 2 4 4 8",
    ":":"1 0 0 1", ";":"1 0 0 1 2", "<":"1 2 4 2 1",
    "=":"1f 0 1f", ">":"4 2 1 2 4", "?":"0e 11 01 02 04 00 04",
    "@":"3e 41 4d 55 55 4e 20 1f", "[":"7 4 4 4 4 4 7",
    "\\":"8 8 4 4 2 2 1", "]":"7 1 1 1 1 1 7",
    "^":"4 a 11", "_":"1f", "`":"2 1", "{":"3 4 4 8 4 4 3",
    "|":"1 1 1 1 1 1 1", "}":"c 2 2 1 2 2 c", "~":"9 16",
    "«":"09 12 24 12 09", "»":"24 12 09 12 24",
    "’":"1 2", "‘":"1 2", "”":"5 a", "“":"5 a",
    "…":"15", "·":"1", "•":"7 7 7", "×":"11 0a 04 0a 11",
    "÷":"04 00 1f 00 04", "±":"4 4 1f 4 4 0 1f",
    "−":"1f", "–":"1f", "—":"7f", "∕":"01 01 02 02 04 04 08 08 10",
    "★":"08 08 7f 3e 1c 36 22", "☆":"08 14 77 22 14 36 22",
    "✓":"01 02 04 28 10", "●":"0e 1f 1f 1f 0e", "○":"0e 11 11 11 0e",
    "◎":"3e 41 5d 55 5d 41 3e", "◉":"3e 41 5d 5d 5d 41 3e",
    "↶":"10 20 7e 21 11 01 1e", "↷":"04 02 3f 42 44 40 3c",
    "↑":"04 0e 15 04 04 04 04", "↓":"04 04 04 04 15 0e 04",
    "←":"08 10 3f 10 08", "→":"04 02 3f 02 04", "↔":"22 41 ff 41 22",
}
# Lower-case accents never take the dot with them. Precompose the customary
# Latin forms, so Android's normalisation can shape decomposed French too.
MARKS = {"\u0300":"2 1", "\u0301":"1 2", "\u0302":"2 5", "\u0308":"5",
         "\u0303":"5 a", "\u0327":"1 2"}
DESCENT = {c:-2 for c in "gjpqyµ"}
DESCENT.update({c:-1 for c in ",_∕@"})
for letters, bottom in [(r"""'"`‘’“”""",5), ("^°",4), ("º·~−–—-",3),
                        ("=²³*",2), ("<:>+•×÷«»→←↔✓●○",1)]:
    DESCENT.update({c:bottom for c in letters})
GAPS = {" ":320, "\u00a0":320, "\u2009":175, "\u202f":190}
ALIASES = {"‹":"<", "›":">", "‐":"-", "‑":"-"}
# A different outline vocabulary for each display. Stroke widths are given
# in quarter-cells. Keep at least one base cell for counters at regular weight.
# key: name, horizontal pitch, regular/bold stem width, alternative glyphs
FACES = {
    "nes": ("Arcade", 94, (5, 6), {
        "A":"04 0a 11 11 1f 11 11", "C":"0e 11 10 10 10 11 0e",
        "K":"11 11 12 1c 12 11 11", "0":"0e 11 13 15 19 11 0e",
        "V":"11 11 11 11 11 0a 04", "l":"6 2 2 2 2 2 3",
        "t":"4 4 f 4 4 5 2", "n":"16 19 11 11 11", "s":"0f 10 0e 01 1e",
    }),
    "snes": ("Lagoon", 89, (5, 6), {
        "R":"1e 11 11 1e 12 11 11", "K":"11 11 12 1c 12 11 11",
        "C":"0e 11 10 10 10 11 0e", "I":"1 1 1 1 1 1 1",
        "M":"21 33 2d 2d 21 21 21", "P":"1c 12 11 12 1c 10 10",
        "a":"0d 13 11 13 0d", "f":"3 4 e 4 4 4 4",
        "b":"10 10 16 19 11 11 1e", "d":"01 01 0d 13 11 11 0f",
        "o":"0e 11 11 11 0e", "u":"11 11 11 13 0d", "l":"2 2 2 2 2 2 3",
        "m":"2a 35 25 25 25", "r":"6 9 8 8 8",
    }),
    "gb": ("Pocket", 94, (4, 5), {
        "D":"c a 9 9 9 a c", "C":"7 8 8 8 8 8 7",
        "E":"f 8 8 e 8 8 f", "F":"f 8 8 e 8 8 8",
        "H":"9 9 9 f 9 9 9", "P":"e 9 9 e 8 8 8",
        "L":"8 8 8 8 8 8 f", "B":"e 9 9 e 9 9 e",
        "a":"6 1 7 9 7", "r":"5 6 4 4 4",
        "b":"8 8 e 9 9 9 e", "d":"1 1 7 9 9 9 7",
        "e":"6 9 f 8 7", "h":"8 8 e 9 9 9 9", "n":"e 9 9 9 9",
        "o":"6 9 9 9 6", "p":"e 9 9 9 e 8 8", "q":"7 9 9 9 7 1 1",
        "g":"7 9 9 9 7 1 6", "u":"9 9 9 9 7", "m":"1e 15 15 15 15",
        "i":"2 0 6 2 2 2 7", "w":"11 11 15 15 1f", "l":"6 2 2 2 2 2 3",
        "t":"2 2 7 2 2 2 1", "f":"1 2 2 7 2 2 2",
    }),
    "vb": ("Vector", 97, (4, 6), {
        "A":"0f 11 11 11 1f 11 11", "B":"1e 11 11 1e 11 11 1f",
        "C":"0f 10 10 10 10 10 1f", "D":"1e 11 11 11 11 11 1f",
        "G":"0f 10 10 17 11 11 1f", "M":"1f 15 15 15 15 11 11",
        "O":"0f 11 11 11 11 11 1e", "P":"1f 11 11 1e 10 10 10",
        "R":"1f 11 11 1e 14 12 11","S":"0f 10 10 1f 01 01 1e",
        "U":"11 11 11 11 11 11 1e", "0":"0f 11 11 15 11 11 1e",
        "2":"1f 01 01 0f 10 10 1f", "5":"1f 10 10 1f 01 01 1e",
        "a":"1f 01 0f 11 1f", "c":"7 8 8 8 f", "e":"0f 11 1f 10 1f",
        "i":"1 0 1 1 1 1 1", "l":"2 2 2 2 2 2 3", "m":"1f 15 15 15 15",
        "n":"1f 11 11 11 11", "o":"0f 11 11 11 1e", "r":"7 4 4 4 4",
        "s":"0f 10 1f 01 1e", "t":"4 4 f 4 4 4 7", "u":"11 11 11 11 1f",
    }),
    "n64": ("Summit", 90, (5, 6), {
        "A":"0c 12 12 21 3f 21 21", "M":"21 33 2d 2d 21 21 21",
        "O":"1e 21 21 21 21 21 1e", "S":"0e 11 10 0e 01 11 0e",
        "Z":"1f 01 03 04 18 10 1f", "U":"11 11 11 11 11 11 0e",
        "a":"0f 11 11 11 0f", "b":"10 10 1e 11 11 11 1e",
        "e":"0e 11 1f 10 0e", "i":"1 0 1 1 1 1 1", "l":"2 2 2 2 2 2 3",
        "m":"36 49 49 49 49", "n":"0e 11 11 11 11",
        "r":"7 8 8 8 8", "s":"0f 10 0e 01 1e",
        "t":"4 4 e 4 4 4 3", "u":"11 11 11 11 0e",
        "y":"11 11 11 11 0f 01 1e",
    }),
}


def points(rows):
    vals = [int(n, 16) for n in rows.split()]
    width = max(vals).bit_length()
    return {(x, y) for y, row in enumerate(reversed(vals))
            for x in range(width) if row & (1 << (width - 1 - x))}


def bitmap(ch, variant):
    decomposition = ud.normalize("NFD", ch)
    base = decomposition[0]
    mark = decomposition[1:]
    raw = variant.get(base, LETTERS[base])
    if mark and base in "ij":
        raw = raw[4:]
    bitmap = {(x, y + DESCENT.get(base, 0)) for x, y in points(raw)}
    if mark:
        accent = points(MARKS[mark])
        x0 = (max(x for x, y in bitmap) - max(x for x, y in accent)) // 2
        y0 = -2 if mark == "\u0327" else max(y for x, y in bitmap) + 2
        bitmap |= {(x + x0, y + y0) for x, y in accent}
    start = min(x for x, y in bitmap)
    return {(x - start, y) for x, y in bitmap}


def draw(bmp, profile, stroke):
    # Keep one-pixel thins. Arcade has heavy upright strokes, Lagoon uses
    # a stepped shoulder and Summit has softer, cut corners on both axes.
    high = 5 if profile == "n64" else 4
    ink = {(x*4 + i, y*4 + j) for x, y in bmp
           for i in range(stroke) for j in range(high)}
    if profile in ("snes", "n64"):
        for x, y in bmp:
            # At the joint of two diagonal steps, add a quarter-cell shoulder.
            for dx in (-1, 1):
                if (x + dx, y + 1) in bmp and (x + dx, y) not in bmp:
                    bx = x * 4 + (stroke if dx > 0 else -1)
                    ink.add((bx, y*4+3))
                    if profile == "n64":
                        ink.add((bx, y*4+2))
        if profile == "n64":
            clipped = {(x, y) for x, y in ink
                       if ((x-1, y) not in ink or (x+1, y) not in ink)
                       and ((x, y-1) not in ink or (x, y+1) not in ink)}
            ink -= clipped
    return ink


def contours(ink):
    # Merge touching cells. At a shared diagonal corner, prefer a right turn
    # so both strokes retain an independent clockwise outline.
    steps = [(0, 1), (1, 0), (0, -1), (-1, 0)]
    edges = set()
    for x, y in ink:
        for i, (dx, dy) in enumerate(steps):
            if (x - dy, y + dx) not in ink:
                edges.add((x + int(i in (2, 3)), y + int(i in (1, 2)), i))
    while edges:
        x, y, d = min(edges)
        path = []
        first = x, y
        while True:
            edges.remove((x, y, d))
            dx, dy = steps[d]
            x += dx
            y += dy
            if (x, y) == first:
                path.append(first)
                break
            nxt = next(k % 4 for k in (d + 1, d, d - 1) if (x, y, k % 4) in edges)
            if nxt != d:
                path.append((x, y))
            d = nxt
        yield path


def outline(bmp, profile, bold, digit=False):
    _, pitch, stems, _ = FACES[profile]
    pen = TTGlyphPen(None)
    ink = draw(bmp, profile, stems[bold])
    span = max(x for x, y in ink) + 1
    advance = max(span, 22 if digit else 0)
    width = round(advance * pitch / 4) + 96
    bearing = round((width - span * pitch / 4) / 2)
    for path in contours(ink):
        pixels = [(bearing + round(x * pitch / 4), y * 24) for x, y in path]
        pen.moveTo(pixels[0])
        for p in pixels[1:]:
            pen.lineTo(p)
        pen.closePath()
    return pen.glyph(), (width, bearing)


def family(profile, bold):
    label, _, _, variant = FACES[profile]
    family = "Plaza " + label
    weight = "Bold" if bold else "Regular"
    builder = FontBuilder(1000, isTTF=True)
    builder.font.recalcTimestamp = False
    builder.setupHead(created=3786912000, modified=3786912000, macStyle=int(bold))
    glyphs, metrics = {}, {}
    glyphs[".notdef"], metrics[".notdef"] = outline(
        points("1f 11 11 11 11 11 1f"), profile, bold)
    cmap = {}
    accented = {chr(i) for i in range(192, 384)
                if ud.normalize("NFD", chr(i))[1:] in MARKS
                and ud.normalize("NFD", chr(i))[0] in LETTERS}
    for ch in sorted(LETTERS.keys() | accented | GAPS.keys()):
        name = f"uni{ord(ch):04X}"
        cmap[ord(ch)] = name
        if ch in GAPS:
            glyphs[name] = TTGlyphPen(None).glyph()
            metrics[name] = (GAPS[ch], 0)
        else:
            glyphs[name], metrics[name] = outline(bitmap(ch, variant), profile, bold, ch.isdigit())
    for alias, ch in ALIASES.items():
        cmap[ord(alias)] = cmap[ord(ch)]
    builder.setupGlyphOrder(list(glyphs))
    builder.setupCharacterMap(cmap)
    builder.setupGlyf(glyphs)
    builder.setupHorizontalMetrics(metrics)
    builder.setupHorizontalHeader(ascent=1000, descent=-216, lineGap=0)
    builder.setupNameTable({
        "familyName":family, "styleName":weight, "fullName":family + " " + weight,
        "uniqueFontIdentifier":family + " " + weight + " 1.0", "version":"Version 1.0",
        "psName":family.replace(" ", "") + "-" + weight,
        "description":"Original pixel alphabet for the Mii Plaza interface",
    })
    builder.setupOS2(sTypoAscender=1000, sTypoDescender=-216, sTypoLineGap=0,
                     usWinAscent=1000, usWinDescent=216, usWeightClass=700 if bold else 400,
                     sxHeight=480, sCapHeight=672, fsSelection=32 if bold else 64, fsType=0)
    builder.setupPost()
    return builder


def check(ttf):
    required = ("ÀÂÆÇÉÈÊËÎÏÔŒÙÛÜŸàâæçéèêëîïôœùûüÿ ’•×·°…‹›«»"
                "↶↷∕✓★◉●○◎→←↑↓−–0123456789")
    with TTFont(ttf) as font:
        cmap = font.getBestCmap()
        assert set(range(32, 127)) <= cmap.keys()
        assert set(map(ord, required)) <= cmap.keys()
        head, hhea = font["head"], font["hhea"]
        assert head.yMin >= hhea.descent and head.yMax <= hhea.ascent
        glyphs = font["glyf"]
        for code, name in cmap.items():
            if chr(code) in GAPS:
                continue
            g = glyphs[name]
            assert g.numberOfContours > 0
            assert 0 <= g.xMin < g.xMax <= font["hmtx"][name][0]
        digits = [font["hmtx"][cmap[ord(c)]][0] for c in "0123456789"]
        assert len(set(digits)) == 1
        for label, sp, available in [("Bibliothèque", 11, 72), ("Réglages", 12, 59),
                                      ("Créer", 12, 59), ("Partage", 12, 59)]:
            units = sum(font["hmtx"][cmap[ord(c)]][0] for c in label)
            assert units * sp <= available * head.unitsPerEm, label
    return len(cmap)


def specimen(folder, target):
    """Render the packaged outlines in two colours using FreeType's mono mode."""
    from PIL import Image, ImageDraw, ImageFont
    themes = [
        ("nes", "NES", "#ECEEEC", "#000000", "#981222", "#001E74"),
        ("snes", "SNES", "#FFF7EF", "#211842", "#52318C", "#52427B"),
        ("gb", "Game Boy", "#DEF080", "#0B251B", "#0B251B", "#3E6334"),
        ("vb", "Virtual Boy", "#000000", "#FF0000", "#FF0000", "#FF0000"),
        ("n64", "Nintendo 64", "#21396B", "#FFFFFF", "#FFCE31", "#C6E7FF"),
    ]
    width, h = 860, 184
    sample = Image.new("RGB", (width, h * len(themes)))
    paint = ImageDraw.Draw(sample)
    paint.fontmode = "1"
    for i, (style, name, paper, ink, accent, muted) in enumerate(themes):
        y = i * h
        paint.rectangle((0, y, width, y + h), fill=paper)

        def label(x, dy, text, size, color, bold, anchor="ls"):
            fontfile = f"plaza_{style}{'_bold' if bold else ''}.ttf"
            font = ImageFont.truetype(folder / fontfile, size)
            bounds = paint.textbbox((x, y + dy), text, font, anchor=anchor)
            assert bounds[2] <= width and bounds[3] < y + h, text
            paint.text((x, y + dy), text, color, font, anchor=anchor)

        label(32, 54, "Mii Plaza", 48, ink, True)
        label(width-32, 53, name + "  /  " + FACES[style][0], 26, accent, True, "rs")
        paint.rectangle((32, y+74, width-32, y+76), fill=accent)
        label(32, 115, "Accueil    Bibliothèque    Créer    Partage    Réglages", 28, ink, True)
        label(32, 155, "À l’Atelier   •   Maîtriser l’éclairage   →   160 × 144   •   07 / 12",
              22, muted, False)
    sample.save(target)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=OUT)
    parser.add_argument("--check", action="store_true", help="verify the committed fonts in place")
    parser.add_argument("--specimen", type=Path, help="PNG preview (requires Pillow)")
    args = parser.parse_args()
    args.out.mkdir(exist_ok=True, parents=True)
    for profile in FACES:
        for bold in (False, True):
            path = args.out / f"plaza_{profile}{'_bold' if bold else ''}.ttf"
            buff = BytesIO()
            family(profile, bold).save(buff)
            if args.check:
                if path.read_bytes() != buff.getvalue():
                    raise SystemExit(f"{path} differs from its source")
            else:
                path.write_bytes(buff.getvalue())
            print(path.name, check(path), "characters")
    if args.specimen:
        specimen(args.out, args.specimen)


if __name__ == "__main__":
    main()
