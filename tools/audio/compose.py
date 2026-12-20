"""De main en main. Compile editable phrases into a two-tempo score."""

from collections import defaultdict
import random

from bank import ROOT, save

CHART = """Dmaj9 Bm9 Em9 A13 F#m7 B7 Em9 A7sus4,A7
D69 F#m7 Am7 D9 Gmaj9 Gm6 F#m7,B7 Em7,A13
Bm9 F#m7 Gmaj9 Dmaj9/F# Em9 F#7 Bm7,E9 Em7,A7
Dmaj9 Bm9 Gmaj7 Gm6 F#m7 B7 Em9 A7sus4,A13""".split()


def notes(phrase):
    """Scientific pitch notation, C4 = middle C."""
    offsets = dict(C=0, D=2, E=4, F=5, G=7, A=9, B=11)
    return [
        12 * (1 + int(n[-1])) + offsets[n[0]] + n.count("#") - n.count("b")
        for n in phrase.split()
    ]


# Bass is a melody in its own right. On two-chord bars, the third attack
# states the second root. D# -> E, A# -> B and C# -> D lead into the downbeat.
BASS = [
    ("ask", "D2 A2 F#2"),
    ("answer", "B1 C#2 D2"),
    ("turn", "E2 B2 G2 E2"),
    ("space", "A1 E2"),
    ("ask", "F#2 A2 E2"),
    ("answer", "B1 F#2 D#2"),
    ("skip", "E2 E3 B2 G2"),
    ("split", "A1 E2 A2 C#2"),
    ("ask", "D2 A2 F#2"),
    ("answer", "F#2 C#2 F#2"),
    ("skip", "A1 A2 E2 C2"),
    ("ask", "D2 A2 F#2"),
    ("ask", "G2 D2 B1"),
    ("answer", "G2 D2 Bb1"),
    ("split", "F#2 C#2 B1 D#2"),
    ("split", "E2 G2 A1 C#2"),
    ("ask", "B1 F#2 D2"),
    ("answer", "F#2 A2 F#2"),
    ("skip", "G1 G2 D2 B1"),
    ("space", "F#2 D2"),
    ("ask", "E2 G2 B2"),
    ("answer", "F#2 C#2 A#1"),
    ("split", "B1 D2 E2 G#2"),
    ("split", "E2 G2 A1 C#2"),
    ("ask", "D2 A2 F#2"),
    ("answer", "B1 C#2 D2"),
    ("ask", "G1 D2 B1"),
    ("answer", "G1 D2 Bb1"),
    ("ask", "F#2 A2 E2"),
    ("answer", "B1 F#2 D#2"),
    ("skip", "E2 E3 B2 G2"),
    ("split", "A1 E2 A2 C#2"),
]
# Beat, gate in beats and velocity. All attacks share one eighth-note grid.
GROOVE = {
    "ask": [(0, 0.96, 97), (1.5, 0.51, 84), (3, 0.65, 88)],
    "answer": [(0, 1.24, 96), (2.5, 0.31, 77), (3, 0.61, 89)],
    "turn": [(0, 0.88, 98), (1.5, 0.49, 86), (2.5, 0.27, 76), (3, 0.58, 87)],
    "skip": [(0, 0.65, 97), (1, 0.24, 75), (1.5, 0.5, 87), (3, 0.55, 88)],
    "split": [(0, 0.88, 97), (1.5, 0.25, 79), (2, 0.7, 92), (3, 0.55, 85)],
    "space": [(0, 1.1, 98), (1.5, 0.82, 83)],
}

# A soft whistle carries the question, a rounded FM voice answers it.
# The opening duet returns at 25 after a longer, linked line in B minor.
# D#5 -> C#5 -> B4 is a passing ninth on B7, never a held extension.
MELODY = [
    ("flute", "ask", "F#4 A4 E5"),
    ("reply", "answer", "D5 C#5 B4"),
    ("flute", "turn", "B4 D5 B4 G4"),
    (),
    ("flute", "join", "F#4 A4 C#5 E5"),
    ("reply", "answer", "D#5 C#5 B4"),
    ("flute", "turn", "G4 B4 D5 E5"),
    (),
    ("piano", "join", "F#4 A4 B4 A4"),
    ("reply", "fall", "C#5 A4 F#4"),
    ("piano", "turn", "A4 C5 E5 C5"),
    (),
    ("flute", "turn", "B4 D5 A4 B4"),
    ("flute", "turn", "Bb4 D5 E5 D5"),
    ("reply", "join", "C#5 E5 D#5 B4"),
    (),
    ("flute", "join", "F#4 B4 C#5 D5"),
    ("flute", "fall", "C#5 A4 F#4"),
    ("reply", "join", "G4 B4 D5 A4"),
    (),
    ("flute", "join", "B4 D5 E5 D5"),
    ("flute", "line", "E5 C#5 A#4"),
    ("reply", "join", "B4 D5 B4 G#4"),
    (),
    ("flute", "ask", "F#4 A4 E5"),
    ("reply", "answer", "D5 C#5 B4"),
    ("flute", "turn", "B4 D5 B4 G4"),
    ("piano", "fall", "Bb4 D5 E5"),
    ("flute", "ask", "F#4 A4 E5"),
    ("reply", "answer", "D#5 C#5 B4"),
    ("flute", "turn", "B4 D5 E5 D5"),
    (),
]
PHRASING = {
    "ask": [(0, 1.04, 91), (1.5, 0.94, 86), (3, 0.77, 89)],
    "answer": [(0, 1.42, 92), (2.5, 0.32, 81), (3, 0.66, 87)],
    "turn": [(0.5, 0.88, 86), (1.5, 0.86, 91), (2.5, 0.32, 80), (3, 0.63, 86)],
    "line": [(0, 1.2, 91), (1.5, 1.03, 86), (3, 0.77, 89)],
    "fall": [(0, 1.06, 91), (1.5, 0.81, 86), (2.5, 1.02, 85)],
    "join": [(0, 1.26, 92), (1.5, 0.31, 81), (2, 0.8, 89), (3, 0.72, 84)],
}

# Piano and two-string nylon voicings. Keep room above for a single melody.
# On Bm9 the tune supplies the ninth, keeping it away from D5.
SHELLS = {
    "Dmaj9": ("F#3 C#4", "A3 C#4"),
    "Bm9": ("D3 F#3 A3", "F#3 A3"),
    "Em9": ("G3 B3 D4", "B3 F#4"),
    "A13": ("G3 C#4 F#4", "B3 E4"),
    "F#m7": ("E3 A3 C#4", "A3 E4"),
    "B7": ("F#3 A3 D#4", "A3 D#4"),
    "A7sus4": ("E3 G3 D4", "G3 D4"),
    "A7": ("E3 G3 C#4", "G3 C#4"),
    "D69": ("F#3 B3 E4", "A3 E4"),
    "Am7": ("G3 C4 E4", "G3 C4"),
    "D9": ("F#3 C4 E4", "A3 E4"),
    "Gmaj9": ("F#3 B3 D4", "A3 D4"),
    "Gm6": ("E3 Bb3 D4", "Bb3 E4"),
    "Dmaj9/F#": ("D3 A3 C#4", "A3 E4"),
    "F#7": ("E3 A#3 C#4", "A#3 E4"),
    "Bm7": ("F#3 A3 D4", "A3 D4"),
    "E9": ("G#3 D4 F#4", "B3 F#4"),
    "Em7": ("G3 B3 D4", "G3 D4"),
    "Gmaj7": ("F#3 B3 D4", "B3 D4"),
}
# The first guitar chord answers the downbeat. Subsequent chords anticipate
# or follow a bass attack. Never roll the last string across a chord change.
STRUM = [(1, 2.5), (0.5, 1.5, 3)]
# Keep F#4 out of the way whenever the upper voice settles on G4.
NYLON_OVERRIDES = {(3, 1): "G3 D4", (7, 0): "G3 D4", (19, 1): "B3 F#4"}
# Common tones and close inner voices carry the harmony through the rests.
# The pad owns E4 on Dmaj9, leaving a gap above the piano for the whistle.
PAD = [
    "D3 E4", "B3 F#4", "E3 E4", "E3 A3",
    "C#3 F#3", "B3 F#4", "D3 E4", "A3 E4,A3 E4",
    "D3 D4", "C#3 F#3", "A3 G4", "D4 F#4",
    "D3 F#4", "D3 G3", "F#4 A4,F#4 A4", "E4 G4,E3 A3",
    "B3 D4", "C#3 F#3", "D3 G3", "F#3",
    "E3 E4", "C#3 F#4", "B3 A4,D3 E4", "E4 G4,E4 G4",
    "D3 E4", "B3 F#4", "D3", "D3 G3",
    "C#3 F#3", "B3 F#4", "D3 E4", "A3 E4,A3 E3",
]
# Small bubbles fill the breath after the principal voice has stopped.
ECHO = {
    4: (1.5, "B4 C#5 B4"), 8: (1.5, "D5 C#5 A4"),
    12: (1.5, "A4 C5 A4"), 16: (1.5, "B4 A4 F#4"),
    20: (1, "F#4 A4"), 24: (1.5, "D5 C#5 A4"), 32: (1.5, "D5 C#5 A4"),
}
SOLO_LEVEL = {"piano": 1.45, "flute": 0.85, "reply": 0.95}


def write():
    rng = random.Random(3107)
    tracks = defaultdict(list)

    def put(section, id, at, n, d, v, pan=0, slide=0, slow=None, level=1):
        data = dict(
            id=id, beat=at, note=n, duration_beats=d, velocity=v, pan=pan, slide=slide, level=level
        )
        data["articulation"] = {
            "guitar": "finger",
            "bass": "mute" if d < 0.4 else "slide" if slide else "finger",
            "flute": "air",
        }.get(id, "hit" if section == "drums" else "sustain")
        if slow:
            if id == "bass":
                slow["articulation"] = "legato"
            if section == "nylon":
                slow["articulation"] = "arpeggio"
            data["reading"] = slow
        tracks[section].append(data)
        return data

    for index, cell in enumerate(CHART):
        bar = index + 1
        base = index * 4
        chords = cell.split(",")
        pattern, pitches = BASS[index]
        rhythm = GROOVE[pattern]
        for i, (n, (pos, d, v)) in enumerate(zip(notes(pitches), rhythm, strict=True)):
            following = rhythm[i + 1][0] if i + 1 < len(rhythm) else 4
            put(
                "bass", "bass", base + pos, n, d, v, 0,
                -0.45 if i == 0 and bar in (5, 17, 29) else 0,
                dict(
                    slide=0,
                    duration_beats=round(min(1.75, following - pos - 0.19), 2),
                    patch={
                        "amp": [0.018, 0.81, 0.68, 0.14, 1.4],
                        "cutoff": 900, "resonance": 0.72, "routes": [],
                    },
                    level=0.76,
                ),
            )

        def hit(pos, id, n, d, v, pan=0):
            put("drums", id, base + pos, n, d, v, pan)

        # Gentle half-time backbeat, with a quiet sixteenth-note pickup
        # on the shaker only at the ends of phrases.
        hit(0, "kick", 34, 0.32, 91)
        hit(1.5, "kick", 34, 0.29, 59)
        hit(2, "HandClap", 59, 0.31, 78, 0.05)
        for j, v in enumerate([55, 43, 52, 45, 54, 42, 52, 45]):
            hit(j / 2, "EggShaker", 56 - j % 2, 0.26, v + rng.randrange(-2, 3), -0.07)
        if bar % 4 == 0:
            hit(3.75, "EggShaker", 55, 0.19, 38, -0.06)
        if bar in (2, 10, 18, 26):
            hit(1, "Claves", 60, 0.18, 50, -0.15)
        if bar in (7, 15, 23, 31):
            hit(3.5, "Bongos", 52, 0.21, 58, 0.13)

        offsets = STRUM[0] if len(chords) > 1 else STRUM[index % 2]
        for j, off in enumerate(offsets):
            key = chords[int(off // 2)] if len(chords) > 1 else chords[0]
            nylon = NYLON_OVERRIDES.get((bar, j), SHELLS[key][1])
            for k, n in enumerate(notes(nylon)):
                event = put(
                    "nylon", "guitar", base + off, n, 0.47 if j == 0 else 0.33,
                    (72, 66, 61)[j] + rng.randrange(-2, 3), 0.19,
                    slow=dict(
                        beat=base + off + k * 0.5, strum_ms=0,
                        duration_beats=0.3 if off + k * 0.5 in (1.5, 3.5) else 0.63,
                        level=0.83,
                    ),
                )
                event["strum_ms"] = rng.randint(8, 14) if k else 0
        # Short piano shells beneath nylon, including the sus4 resolution.
        for part, key in enumerate(chords):
            shell = SHELLS[key][0]
            if bar == 19:
                shell = "B3 D4"
            short = offsets[0] == 0.5 or part == 1
            for n in notes(shell):
                put(
                    "keys", "piano", base + part * 2, n, 0.3 if short else 0.65, 60, -0.12,
                    slow=dict(
                        duration_beats=0.34 if short else 0.77,
                        patch={"amp": [0.026, 0.86, 0.2, 0.18, 1.7]},
                    ),
                )
        for part, shape in enumerate(PAD[index].split(",")):
            for n in notes(shape):
                put(
                    "air", "pad", base + part * 2, n, 1.68 if len(chords) > 1 else 3.64,
                    70, slow=dict(level=1.1),
                )
        if MELODY[index]:
            id, rhythm, pitches = MELODY[index]
            for n, (pos, d, v) in zip(notes(pitches), PHRASING[rhythm], strict=True):
                put(
                    "question" if id == "flute" else "answer", id, base + pos, n, d, v,
                    -0.18 if id == "flute" else 0.14 if id == "piano" else 0,
                    slow=dict(duration_beats=round(d * 1.06, 2)),
                    level=SOLO_LEVEL[id],
                )
        if bar in ECHO:
            start, pitches = ECHO[bar]
            for k, n in enumerate(notes(pitches)):
                put(
                    "glint", "reply" if k == 1 else "ask", base + start + k * 0.5,
                    n, 0.29, (78, 70, 77)[k], level=0.85,
                    slow=dict(duration_beats=0.35, level=0.64),
                )
    save(
        ROOT / "score.json",
        dict(
            version=1,
            title="De main en main",
            mix=dict(drums=2.2, bass=-1, nylon=0.1, keys=2.5, answer=2.6, glint=0, air=8.3, question=4.1),
            tempo=[128, 96],
            seed=3107,
            chords=CHART,
            tracks=tracks,
            wet={
                "drums": [0.29, 0],
                "bass": [0, 0.016],
                "nylon": [0.12, 0.16],
                "keys": [0.24, 0.23],
                "air": [0.26, 0.23],
                "question": [0.31, 0.24],
                "answer": [0.27, 0.22],
                "glint": [0.19, 0.25],
            },
        ),
    )


if __name__ == "__main__":
    write()
