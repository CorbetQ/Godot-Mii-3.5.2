"""A Little More Like You — original score. Bar numbers start at one, beats at zero."""

from instruments import Take, RATE

STEMS = "00_CORE 01_FACE 02_HAIR 03_EYES 04_NOSE 05_MOUTH 06_ACCESSORIES 07_CLOTHES 08_BODY 09_PROFILE".split()

# Bass register, inner Rhodes voices and two available upper colours.
CHORDS = {
    "F69": (41, (57, 62, 67), (72, 81)),
    "Gm9": (43, (58, 65, 69), (74, 81)),
    "Am7": (45, (60, 64, 67), (72, 76)),
    "Gm7": (43, (58, 62, 65), (74, 77)),
    "C9": (36, (58, 62, 64), (67, 74)),
    "C13": (36, (58, 64, 69), (74, 79)),
    "Fmaj9": (41, (57, 64, 67), (72, 79)),
    "Dm9": (38, (53, 60, 64), (69, 76)),
    "Bbmaj7": (46, (57, 62, 65), (70, 77)),
    "D7": (38, (54, 60, 69), (74, 78)),
    "A7": (45, (55, 61, 64), (69, 79)),
    "G9": (43, (59, 65, 69), (74, 81)),
    "Cm7": (36, (58, 63, 67), (72, 79)),
    "F9": (41, (57, 63, 67), (72, 79)),
    "Fm7": (41, (56, 60, 63), (68, 75)),
    "Bbm7": (46, (56, 61, 65), (70, 77)),
    "Eb9": (39, (55, 61, 65), (70, 77)),
    "Abmaj9": (44, (55, 60, 70), (75, 79)),
    "Fm9": (41, (56, 63, 67), (72, 79)),
    "Eb13": (39, (55, 61, 72), (77, 82)),
    "Dbmaj7": (37, (56, 60, 65), (73, 80)),
    "F7": (41, (57, 63, 65), (72, 81)),
    "Bbm9": (46, (56, 60, 65), (73, 77)),
    "Ab69": (44, (60, 65, 70), (75, 82)),
    "C7": (36, (55, 58, 64), (72, 79)),
    "Abmaj7": (44, (55, 60, 63), (68, 75)),
    "Abm7": (44, (54, 59, 63), (68, 75)),
    "C9sus4": (36, (58, 62, 65), (67, 74)),
}

CHART = """
F69 Gm9 Am7 Gm7,C9 Fmaj9 Am7 Dm9 Gm7,C13
Bbmaj7 Am7,D7 Gm9 C13 F69 A7 Dm9 G9
Gm7 C13 Fmaj9 Cm7,F9 Bbmaj7 Am7,D7 Gm9 C13
Fmaj9 Fm7 Bbm7 Eb9 Abmaj9 Cm7 Fm9 Bbm7,Eb13
Dbmaj7 Cm7,F7 Bbm9 Eb13 Ab69 C7 Fm9 Bbm7,Eb9
Abmaj7 Abm7 Gm9 C13 F69 Dm9 Gm9 C9sus4,C9
""".split()


def harmony(bar, beat=0):
    names = CHART[(bar - 1) % 48].split(",")
    return CHORDS[names[-1 if beat >= 2 else 0]]


# Durations are in quarter notes. The little skip, the held ninth and
# the clipped last three notes come back with different landing tones.
RHYTHMS = {
    "a": [(0.5, 0.20), (0.75, 0.20), (1, 0.92), (2.5, 0.19), (2.75, 0.2), (3, 0.54)],
    "b": [(0.5, 0.2), (0.75, 0.2), (1, 1.08), (2.75, 0.20), (3, 0.23), (3.5, 0.28)],
    "c": [(0, 0.64), (1, 0.28), (1.5, 0.76), (3.25, 0.18), (3.5, 0.24)],
    "d": [(0.5, 0.24), (1, 0.78), (2.5, 0.29), (3, 0.67)],
    "e": [(0.75, 0.17), (1, 0.38), (1.5, 0.45), (2.75, 0.16), (3, 0.18), (3.25, 0.43)],
    "f": [(0.5, 0.16), (0.75, 0.21), (1, 0.47), (1.75, 0.15), (2, 0.82), (3.5, 0.32)],
    "g": [(0, 0.35), (0.5, 0.2), (1, 0.83), (2.75, 0.18), (3, 0.66)],
    "h": [(0.5, 0.44), (1, 1.32), (2.5, 1.12)],
    "i": [(0, 1.31), (1.5, 0.44), (2, 1.24)],
    "j": [(0.5, 0.42), (1, 1.44), (3, 0.28), (3.5, 0.28)],
    "k": [(0.5, 0.23), (0.75, 0.18), (1, 0.92)],
    "l": [(2.25, 0.21), (2.5, 0.26), (3, 0.55)],
    "m": [(0.5, 0.38), (1.5, 0.67)],
    "n": [(1.5, 0.36), (2, 0.46), (2.75, 0.21), (3, 0.34)],
    "p": [(2.5, 0.17), (2.75, 0.18), (3, 0.35), (3.5, 0.22)],
    "-": [],
}
# fmt: off
LINES = [
    ('l',69,72,74), ('m',77,74), ('k',67,69,76), ('l',74,71,70),
    ('a',69,72,79,77,74,72), ('b',67,72,76,74,72,69),
    ('c',65,69,76,74,72), ('m',70,69),
    ('a',65,69,77,76,74,69), ('d',67,72,69,66),
    ('f',62,65,70,69,65,62), ('l',64,67,69),
    ('b',72,74,81,79,77,74), ('e',73,76,79,76,73,69),
    ('g',69,72,76,74,65), ('k',65,67,71),
    ('n',62,65,69,70), ('-',), ('f',69,72,79,77,76,72), ('d',67,75,72,69),
    ('h',65,69,74), ('i',72,67,66), ('j',65,69,67,65), ('m',64,69),
    ('i',72,76,79), ('h',75,72,68), ('h',65,68,73), ('j',70,67,65,67),
    ('a',72,75,82,80,79,75), ('e',67,70,75,74,75,72),
    ('g',68,72,79,75,72), ('l',73,70,67),
    ('f',68,72,77,75,73,68), ('d',67,75,72,69),
    ('b',65,68,77,73,72,68), ('p',65,67,70,72),
    ('k',72,75,82), ('l',79,76,70), ('a',68,72,79,77,75,72), ('-',),
    ('c',75,72,67,68,70), ('d',71,75,71,66), ('e',65,69,74,72,70,65), ('m',64,67),
    ('l',69,72,74), ('m',72,69), ('-',), ('k',65,67,74),
]
# fmt: on
assert len(CHART) == len(LINES) == 48


def backing(t):
    for bar in range(1, 49):
        start = 4 * (bar - 1)
        bridge = 21 <= bar <= 28
        spare = bridge or bar >= 45
        half = "," in CHART[bar - 1]
        root, inner, high = harmony(bar)
        second = harmony(bar, 2)[0]
        dest = harmony(bar + 1)[0]
        fifth = root + 7 if root < 42 else root - 5
        # Interlocking kick, offbeat octave and alternating anticipations.
        t.hit(start, "kick", 0.31 if spare else 0.35)
        if bar not in (18, 24, 40, 48):
            t.hit(start + 2, "kick", 0.24 if spare else 0.30)
        extra = 0.5 if bar % 2 else 1.5
        if not spare and bar % 4 != 0:
            t.hit(start + extra, "kick", 0.137)
        for i in [1, 3]:
            if spare and i == 1:
                continue
            t.hit(start + i, "snare", 0.142)
            t.hit(start + i + 0.018, "clap", 0.111, 0.14)
        if bar in (6, 14, 30, 38):
            t.hit(start + 2.75, "snare", 0.051, -0.1)
        for i in range(8):
            if spare and not i % 2:
                continue
            t.hit(start + i / 2, "hat", (0.039 if i % 2 else 0.025) * (0.8 if spare else 1), 0.23)
            if bar % 4 == 3 and i % 2 and not spare:
                t.hit(start + i / 2 + 0.24, "shake", 0.026, -0.34)
        if bar in (4, 12, 20, 28, 36, 44, 48):
            t.hit(start + 3.25, "stick", 0.051, -0.24)
            t.hit(start + 3.75, "hat", 0.032, 0.3)
        if bar % 8 in (0, 3) or bar in (18, 40):
            for i, v in [(1.75, 0.06), (2.5, 0.087)]:
                t.hit(start + i, "bongo", v, -0.24)

        def bass(at, n, d, v=1, slide=0):
            t.play(start + at, "bass", n, d, 0.33 * v, slide=slide)

        bass(0, root, 0.63 if spare else 0.37)
        if not spare and bar % 3 != 0:
            bass(0.75 if extra == 0.5 else 0.5, root + 12, 0.21, 0.56)
        if bar % 4 != 0 and not bridge:
            bass(1.5, fifth, 0.32, 0.78)
        bass(2 if half or bar % 2 else 2.25, second, 0.45 if not spare else 0.72, 0.86)
        if not spare and bar % 4 in (1, 2):
            bass(2.75, second + 12, 0.21, 0.59, -1.6 if bar % 8 == 1 else 0)
        if bar % 4 == 0 or bar in (9, 10, 14, 17, 19, 30, 35, 39, 42, 46):
            bass(3.5, dest + (-1 if dest > 36 else 1), 0.29, 0.70)
        elif not spare:
            bass(3.25, fifth, 0.26, 0.61)
        stabs = (
            [(0, 1.28)]
            if spare
            else [
                [(0.5, 0.33), (1.5, 0.44)],
                [(0.25, 0.46), (1.75, 0.22), (2.5, 0.81)],
                [(0, 0.68), (1.5, 0.25), (3, 0.48)],
                [(0.5, 0.74), (2.25, 0.47)],
            ][bar % 4]
        )
        if half or bar in (24, 28):
            stabs = [(at, d) for at, d in stabs if at < 1.6] + [(2, 0.87 if spare else 0.48)]
        for at, d in stabs:
            for j, n in enumerate(harmony(bar, at)[1]):
                t.play(
                    start + at + 0.009 * j,
                    "keys",
                    n,
                    d,
                    0.086 * (0.89 if j == 1 else 1),
                    -0.19 + j * 0.065,
                )
        if bar in (2, 4, 8, 12, 16, 18, 24, 28, 32, 36, 37, 40, 44, 47, 48):
            at = 3.25 if bar in (2, 8, 16, 24, 37, 44, 48) else 1
            top = harmony(bar, at)[2]
            for j in [0, 1]:
                t.play(
                    start + at + j * 0.5,
                    "bubble",
                    top[1 - j],
                    0.33,
                    0.075 if not j else 0.061,
                    0.34 - j * 0.68,
                    echo=True,
                )


# The Profile conductor calls one section at a time, including the breaks.
# fmt: off
SOLOS = [
    1,1,3,3, 1,1,3,3, 1,1,2,2, 6,6,8,8, 4,4,7,7,
    5,5,5,5, 5,5,5,5, 6,6,4,4, 3,3,4,4, 1,2,1,1, 8,8,5,5, 3,3,3,3
]


# fmt: on
def variation(t, layer):
    for bar, (pattern, *notes) in enumerate(LINES, 1):
        lead = layer if layer != 9 else SOLOS[bar - 1]
        times = RHYTHMS[pattern]
        assert len(times) == len(notes)
        start = 4 * (bar - 1)
        bridge = 21 <= bar <= 28
        level = 0.78 if bar <= 4 or bar >= 45 else 1
        for j, ((at, d), n) in enumerate(zip(times, notes)):
            last = j == len(notes) - 1
            beat = start + at
            side = 0.32 if j % 2 else -0.32
            v = level * (1.07 if d > 0.6 else 0.82 if d < 0.24 else 0.94) * (1 if n < 79 else 0.90)
            if lead == 1:
                reply = bar % 4 == 0 or (last and bar % 4 == 2)
                if reply:
                    t.play(beat, "cello", n - 12, d, 0.219 * v, 0.19)
                else:
                    t.play(beat, "pizz", n, d, 0.188 * v, -0.23 + 0.085 * (j % 3))
                    if d > 0.6:
                        t.play(beat + 0.009, "pluck", n - 12, 0.26, 0.075 * v, 0.24)
            if lead == 2:
                p = n - 12 if n < 75 else n - 24
                if last and not bridge:
                    p += 12
                if j == 0 and at >= 0.5 and bar % 2:
                    t.play(beat - 0.25, "funk", p - 1, 0.13, 0.099 * v, 0.15)
                t.play(
                    beat, "funk", p, min(d, 0.39), 0.25 * v, 0.09, -2.8 if j == 2 and bar % 4 == 1 else 0
                )
            if lead == 3:
                # A tiny hold before the last pair on short downward turns.
                if len(notes) >= 5 and j >= len(notes) - 2 and at <= 3.5:
                    beat += 0.085
                t.play(beat, "marimba", n - 12, d, 0.172 * v, -side * 0.6)
                t.play(beat, "bubble", n, min(d, 0.38), 0.136 * v, side, echo=True)
            if lead == 4:
                t.play(beat, "brass", n - 12, min(d * 0.71, 0.76), 0.204 * v, 0.13)
                if last:
                    t.hit(
                        min(beat + d + 0.19, start + 3.86), "stick" if bar % 2 else "bongo", 0.087, -0.26
                    )
            if lead == 5:
                answer = bar % 4 in (3, 0)
                pitch = n - (12 if answer and not bridge else 0)
                t.play(
                    beat,
                    "whistle",
                    pitch,
                    d * (0.86 if answer else 1.06),
                    0.099 * v,
                    0.14 if answer else -0.12,
                    -0.54 if j == 0 else 0.13,
                    echo=answer,
                )
            if lead == 6:
                t.play(beat, "xylo", n, d, 0.20 * v, 0.23 if bar % 2 else -0.19)
                if j == 0 and bar % 2:
                    t.play(beat, "bell", harmony(bar, at)[2][1], 0.58, 0.063 * v, -0.25)
            if lead == 7:
                t.play(beat, "keys", n, d * 0.75, 0.132 * v, 0.18)
            if lead == 8:
                p = n - 12 if n < 77 else n - 24
                if j % 2 == 0:
                    t.play(beat, "cello", p, min(d, 0.77), 0.212 * v, -0.13)
                else:
                    t.play(
                        beat,
                        "pluck",
                        p + (12 if last and bar % 4 == 2 else 0),
                        d * 0.69,
                        0.187 * v,
                        0.18,
                        -2.6 if last else 0.8,
                    )
        if lead == 7:
            at = 1.5 if bar % 2 else 2.5
            for j, n in enumerate(harmony(bar, at)[2]):
                if n not in notes:
                    t.play(start + at + 0.01 * j, "keys", n, 0.31, 0.069, 0.21)
            for i in (0, 1, 2, 3):
                if not bridge or i % 2:
                    t.hit(start + i + 0.5, "shake", 0.039 if i % 2 else 0.028, 0.31)


def render(layer):
    t = Take(seed=571 + layer)
    if layer:
        variation(t, layer)
    else:
        backing(t)
    return t.print_fx([0.073, 0.155, 0.091, 0.115, 0.128, 0.162, 0.126, 0.118, 0.121, 0.133][layer])


def save(transpose):
    t = Take(round(2.78 * RATE), seed=714)
    for at, k, n, d, v, p in [
        (0, "pizz", 69, 0.22, 0.21, -0.13),
        (0.25, "bubble", 72, 0.24, 0.18, -0.21),
        (0.5, "bubble", 79, 0.5, 0.16, 0.22),
        (1.5, "marimba", 77, 0.23, 0.203, 0.17),
        (1.75, "marimba", 74, 0.24, 0.186, 0.06),
        (2, "marimba", 72, 0.44, 0.156, -0.15),
    ]:
        t.play(at, k, n + transpose, d, v, p)
    for j, n in enumerate([53, 60, 69, 74]):
        t.play(2.44 + j * 0.03, "keys", n + transpose, 1.18, 0.106, -0.16 + j * 0.07)
    return t.print_fx(0.148)
