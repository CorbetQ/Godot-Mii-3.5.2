"""De main en main. Compile editable phrases into a two-tempo score."""

from bank import ROOT, save
import random
from collections import defaultdict

CHART = """Dmaj9 Bm9 Em9 A13 F#m7 B7 Em9 A7sus4,A7
D69 F#m7 Am7 D9 Gmaj9 Gm6 F#m7,B7 Em7,A13
Bm9 F#m7 Gmaj9 Dmaj9/F# Em9 F#7 Bm7,E9 Em7,A7
Dmaj9 Bm9 Gmaj7 Gm6 F#m7 B7 Em9 A7sus4,A13""".split()
# bass root / fifth or approach / third / guitar top and piano voicing
CH = {
    "Dmaj9": (38, 45, 42, [54, 61, 64, 69]),
    "Bm9": (35, 37, 38, [50, 57, 61, 66]),
    "Em9": (40, 47, 43, [55, 59, 62, 66]),
    "A13": (33, 40, 37, [55, 61, 66, 71]),
    "F#m7": (42, 37, 45, [52, 57, 61, 66]),
    "B7": (35, 42, 39, [51, 57, 63, 66]),
    "A7sus4": (33, 40, 38, [52, 55, 62, 69]),
    "A7": (33, 40, 37, [52, 55, 61, 69]),
    "D69": (38, 45, 42, [54, 59, 64, 69]),
    "Am7": (33, 40, 36, [55, 60, 64, 69]),
    "D9": (38, 45, 42, [54, 60, 64, 69]),
    "Gmaj9": (31, 38, 35, [54, 59, 62, 69]),
    "Gm6": (31, 38, 34, [52, 58, 62, 67]),
    "Dmaj9/F#": (42, 45, 38, [54, 61, 64, 69]),
    "F#7": (42, 37, 34, [52, 58, 61, 66]),
    "Bm7": (35, 42, 38, [54, 57, 62, 66]),
    "E9": (40, 35, 44, [56, 59, 62, 66]),
    "Em7": (40, 47, 43, [55, 59, 62, 67]),
    "Gmaj7": (31, 38, 35, [54, 59, 62, 67]),
}
# Question and reply. One-bar breaths on 4, 8, 12, 16, 20, 24 and 32.
MELODY = [
    ("flute", "q", 66, 69, 76),
    ("guitar", "r", 74, 73, 71),
    ("strings", "p", 67, 71, 78, 76),
    (),
    ("flute", "q", 69, 73, 76),
    ("reply", "r", 75, 73, 71),
    ("guitar", "s", 67, 71, 74, 78, 76),
    (),
    ("guitar", "q", 66, 71, 76),
    ("piano", "r", 73, 69, 66),
    ("guitar", "p", 64, 67, 72, 76),
    (),
    ("piano", "h", 71, 74, 81),
    ("guitar", "h", 70, 74, 76),
    ("strings", "s", 69, 73, 76, 75, 71),
    (),
    ("flute", "h", 66, 71, 73),
    ("flute", "j", 76, 73, 69, 66),
    ("flute", "h", 67, 71, 74),
    (),
    ("flute", "p", 71, 74, 78, 76),
    ("flute", "h", 73, 70, 66),
    ("guitar", "r", 69, 68, 66),
    (),
    ("flute", "q", 66, 69, 76),
    ("reply", "r", 74, 73, 71),
    ("guitar", "p", 67, 71, 78, 74),
    ("piano", "r", 76, 74, 70),
    ("flute", "q", 69, 73, 76),
    ("guitar", "r", 75, 73, 71),
    ("strings", "p", 67, 71, 74, 78),
    (),
]
RHYTHM = {
    "q": [(0, 0.64), (1.5, 0.51), (3, 0.83)],
    "r": [(0, 0.78), (2.5, 0.35), (3, 0.76)],
    "p": [(0.5, 0.34), (1, 0.7), (2.25, 0.25), (2.75, 0.65)],
    "s": [(0, 0.41), (0.75, 0.16), (1, 0.74), (2, 0.57), (3.5, 0.36)],
    "h": [(0, 1.18), (1.5, 1.03), (3, 0.93)],
    "j": [(0, 0.86), (1, 0.4), (1.5, 1), (3, 0.91)],
}


def write():
    rng = random.Random(3107)
    tracks = defaultdict(list)

    def put(section, id, at, n, d, v, pan=0, slide=0, slow=None, level=1):
        data = dict(
            id=id, beat=at, note=n, duration_beats=d, velocity=v, pan=pan, slide=slide, level=level
        )
        data["articulation"] = {
            "guitar": "finger",
            "strings": "pizz",
            "bass": "mute" if d < 0.4 else "slide" if slide else "finger",
            "flute": "air",
        }.get(id, "hit" if section == "drums" else "sustain")
        if slow:
            if id == "strings":
                slow["articulation"] = "bow"
            if id == "bass":
                slow["articulation"] = "legato"
            if section == "nylon":
                slow["articulation"] = "arpeggio"
            data["reading"] = slow
        tracks[section].append(data)

    for index, cell in enumerate(CHART):
        bar = index + 1
        base = index * 4
        ch = cell.split(",")
        root, fifth, third, voicing = CH[ch[0]]
        # The first and 25th statements begin on bass alone, with a tiny flute breath.
        pattern = [(0, root, 0.81), (1.5, fifth, 0.41), (3, third, 0.49)]
        if bar in (2, 26):
            pattern = [(0, 35, 0.89), (2.5, 37, 0.29), (3, 38, 0.51)]
        elif len(ch) > 1:
            pattern = [
                (0, root, 0.7),
                (1.5, fifth, 0.27),
                (2, CH[ch[1]][0], 0.57),
                (3.5, CH[ch[1]][2], 0.24),
            ]
        elif bar % 4 == 0:
            pattern = [(0, root, 0.86), (2.5, fifth, 0.3), (3.5, root + 12, 0.22)]
        elif bar in (7, 11, 15, 19, 23, 27, 31):
            pattern = [(0, root, 0.67), (1, root + 12, 0.22), (1.5, fifth, 0.43), (3, third, 0.62)]
        elif bar % 4 == 2:
            pattern = [(0, root, 0.62), (2.5, third, 0.26), (3, fifth, 0.54)]
        for i, (pos, n, d) in enumerate(pattern):
            following = pattern[i + 1][0] if i + 1 < len(pattern) else 4
            put(
                "bass",
                "bass",
                base + pos,
                n,
                d,
                [99, 80, 89, 72][i] + rng.randrange(-3, 4),
                0,
                -1.75 if i == 0 and bar in [5, 13, 17, 25, 29] else 0,
                dict(
                    duration_beats=max(0.26, following - pos - 0.10),
                    patch={"amp": [0.018, 0.81, 0.68, 0.15, 1.4], "cutoff": 1200},
                    level=0.76,
                ),
            )

        def hit(pos, id, n, d, v, pan=0):
            put("drums", id, base + pos, n, d, v, pan)

        hit(0, "kick", 34, 0.35, 96)
        hit(1.75 if bar % 4 in [1, 3] else 1.5, "kick", 34, 0.32, 64 if bar % 4 else 52)
        hit(2, "HandClap", 59, 0.31, rng.randrange(74, 85), 0.08)
        for j in range(8):
            if j == 7 and bar % 4 == 0:
                continue
            hit(
                j / 2,
                "EggShaker",
                56 if j % 2 == 0 else 55,
                0.32,
                (61 if j % 2 else 46) + rng.randrange(-4, 5),
                -0.19 if j % 2 else 0.16,
            )
        if bar % 4 in [0, 3]:
            hit(3.25, "Claves", 60, 0.18, 69, -0.21)
        if bar % 8 == 0:
            hit(3.67, "Bongos", 51, 0.21, 61, 0.19)
        if bar in (6, 14, 18, 22, 30):
            hit(0.75, "CajonFlamenco", 49, 0.25, 56, 0.11)
        # Stagger the nylon strings by actual milliseconds, independent of tempo.
        for part, key in enumerate(ch):
            t = base + 2 * part
            voicing = CH[key][3]
            short = len(ch) > 1
            offsets = (
                [0.5, 1.5]
                if short
                else [[0.5, 2.5], [0.5, 1.75, 3.5], [0.5, 2.5, 3.5], [0.75, 2.5]][index % 4]
            )
            for j, off in enumerate(offsets):
                ms = 0
                for k, n in enumerate(voicing[1:] if j % 2 == 0 else voicing[:3]):
                    if k:
                        ms += rng.randint(8, 18)
                    put(
                        "nylon",
                        "guitar",
                        t + off,
                        n,
                        0.39 if j else 0.63,
                        66 + rng.randint(-6, 6),
                        0.21,
                        slow=dict(
                            beat=t
                            + (0.14 + j * 0.96 + k * 0.23 if short else 0.27 + j * 1.14 + k * 0.37),
                            duration_beats=0.92,
                            level=0.83,
                        ),
                    )
                    tracks["nylon"][-1]["strum_ms"] = ms
            for k, n in enumerate(voicing[:3]):
                at = t + (0.75 if not short and bar % 3 == 0 else 0.015 * k)
                put(
                    "keys",
                    "piano",
                    at,
                    n,
                    0.98 if short else 1.4 + (index % 3) * 0.28,
                    69 + rng.randrange(-4, 6),
                    -0.14,
                    slow=dict(
                        beat=t + 0.02 * k,
                        duration_beats=1.56 if short else 3.04,
                        patch={"amp": [0.029, 1.54, 0.18, 0.41, 1.8]},
                    ),
                )
            if bar >= 5:
                for n in voicing[1:3]:
                    put("air", "pad", t, n, 1.78 if short else 3.72, 74, slow=dict(level=1.23))
        phrase = MELODY[index]
        if phrase:
            id, rhythm, *notes = phrase
            for k, (n, (pos, d)) in enumerate(zip(notes, RHYTHM[rhythm])):
                v = [94, 81, 91, 78, 85][k]
                level = {"strings": 1.32, "guitar": 1.88, "piano": 1.7, "flute": 0.88, "reply": 1.17}[id]
                slow = dict(duration_beats=d * 1.09, level=level)
                if id == "strings":
                    slow.update(id="bow", duration_beats=d + 0.13, level=1.56)
                put(
                    "question" if id == "flute" else "answer",
                    id,
                    base + pos,
                    n,
                    d,
                    v,
                    -0.24 if id == "flute" else 0.23,
                    -0.52 if id == "flute" and k == 0 else 0,
                    slow,
                    level,
                )
        if bar in [2, 6, 10, 14, 22, 26, 30]:
            put("glint", "ask", base + 1.5, CH[ch[0]][3][2] + 12, 0.27, 61, -0.12, slow=dict(level=0.51))
            put(
                "glint", "reply", base + 1.94, CH[ch[0]][3][1] + 12, 0.24, 60, 0.11, slow=dict(level=0.63)
            )
    save(
        ROOT / "score.json",
        dict(
            version=1,
            title="De main en main",
            mix=dict(drums=1.5, bass=-1, nylon=-1, keys=1.8, answer=-3.6, glint=0, air=2.8, question=0),
            tempo=[128, 96],
            seed=3107,
            chords=CHART,
            tracks=tracks,
            wet={
                "drums": [0.047, 0],
                "bass": [0, 0.016],
                "nylon": [0.08, 0.14],
                "keys": [0.10, 0.23],
                "air": [0.13, 0.20],
                "question": [0.115, 0.245],
                "answer": [0.13, 0.18],
                "glint": [0.16, 0.26],
            },
        ),
    )


if __name__ == "__main__":
    write()
