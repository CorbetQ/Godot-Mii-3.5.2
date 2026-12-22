"""Chassé-croisé. Handwritten score for the two mixes and five console profiles.

Positions and lengths in the phrases below count eighth notes from zero.
Pitch names are in concert pitch. JSON and SMF are generated siblings.
"""
import argparse
import json
from pathlib import Path
from random import Random

HERE = Path(__file__).resolve().parent
SEED = 271828
RATE, BEAT, BAR, FRAMES = 48000, 25000, 100000, 4800000
FAMILIES = {
    "B": ["bass"],
    "P": ["kick", "brush", "shaker", "rim", "skin"],
    "H": ["pad"],
    "M": ["keys", "clarinet", "violin", "viola", "cello", "ep", "mallet"],
}
SECTIONS = [
    ("A", "Premiers pas"), ("A'", "Deuxième rencontre"),
    ("B", "Changement de lumière"), ("C", "Jeu de réponses"),
    ("A''", "Retour du thème"), ("D", "Retour sur la place"),
]
CHART = """
Ebmaj9 Cm9 Fm9 Bb13 Gm7 C7b9 Fm9 Bb13sus4,Bb13
Eb6/9 G7/B Cm9 Bbm7,Eb9 Abmaj9 Abm6 Eb/G Fm7,Bb13
Gm7 C9 Fmaj9 Dm9 Gm9 C13 F6/9 Bb13
Ebmaj9 Ab6/9 Gm7 C7b9 Fm9 Abm6 Eb/Bb Bb7
Ebmaj9 Cm9 Fm9 Bb13 Gm7 C9 Fm7 Bb13
Abmaj9 Abm6 Eb/G C7b9 Fm9 Gm7,C7 Fm9 Bb13sus4,Bb13
""".split()

# Bass pitch class, pad voicing, two defining tones for the four-voice chips.
# The same guide notes are present in the acoustic voicing. Inverted triads
# keep the third and root, the sus4 resolves Eb down to D within the bar.
CHORDS = {
    "Ebmaj9":   ("Eb", "G3 Bb3 D4 F4",  "G3 D4"),
    "Cm9":      ("C",  "G3 Bb3 D4 Eb4", "Bb3 Eb4"),
    "Fm9":      ("F",  "Ab3 C4 Eb4 G4", "Ab3 Eb4"),
    "Bb13":     ("Bb", "Ab3 C4 D4 G4",  "Ab3 D4"),
    "Gm7":      ("G",  "G3 Bb3 D4 F4",  "Bb3 F4"),
    "C7b9":     ("C",  "G3 Bb3 Db4 E4", "Bb3 E4"),
    "Bb13sus4": ("Bb", "Ab3 C4 Eb4 G4", "Ab3 Eb4"),
    "Eb6/9":    ("Eb", "G3 Bb3 C4 F4",  "G3 C4"),
    "G7/B":     ("B",  "F3 G3 B3 D4",   "F3 B3"),
    "Bbm7":     ("Bb", "F3 Ab3 Bb3 Db4","Ab3 Db4"),
    "Eb9":      ("Eb", "F3 G3 Bb3 Db4", "G3 Db4"),
    "Abmaj9":   ("Ab", "G3 Bb3 C4 Eb4", "G3 C4"),
    "Abm6":     ("Ab", "F3 Ab3 Cb4 Eb4","F3 Cb4"),
    "Eb/G":     ("G",  "G3 Bb3 Eb4",    "G3 Eb4"),
    "Fm7":      ("F",  "F3 Ab3 C4 Eb4", "Ab3 Eb4"),
    "C9":       ("C",  "G3 Bb3 D4 E4",  "Bb3 E4"),
    "Fmaj9":    ("F",  "A3 C4 E4 G4",   "A3 E4"),
    "Dm9":      ("D",  "F3 A3 C4 E4",   "F3 C4"),
    "Gm9":      ("G",  "Bb3 D4 F4 A4",  "Bb3 F4"),
    "C13":      ("C",  "Bb3 D4 E4 A4",  "Bb3 E4"),
    "F6/9":     ("F",  "A3 C4 D4 G4",   "A3 D4"),
    "Ab6/9":    ("Ab", "F3 Bb3 C4 Eb4", "F3 C4"),
    "Eb/Bb":    ("Bb", "G3 Bb3 Eb4",    "G3 Eb4"),
    "Bb7":      ("Bb", "F3 Ab3 Bb3 D4", "Ab3 D4"),
    "C7":       ("C",  "G3 Bb3 C4 E4",  "Bb3 E4"),
}
# Bar-specific bass. Pitch, duration and dynamic on the downbeat are kept
# separate from the finger's lighter answers. A final short note can point
# at the following chord *before* it arrives.
BASS = [
    "0:Eb2:2.1:88 3:Bb2:1.55:74 6:G2:1.0:80",
    "0:C2:1.8:87 4:G2:1.15:69 5.5:Bb2:.62:63 7:E2:.6:70",
    "0:F2:2.0:87 3:C3:1.05:71 5:Ab2:1.55:77",
    "0:Bb1:2.4:89 3:F2:.85:69 6:D2:1.3:78",
    "0:G2:1.35:87 2:D2:1.1:68 4:Bb1:1.6:74 7:B1:.58:66",
    "0:C2:2.5:90 4:G2:.9:75 6:E2:.9:76",
    "0:F2:2.2:84 3:C3:1.45:75 6:Ab2:1.1:76",
    "0:Bb1:2.7:89 4:Bb2:1.15:80 6:F2:.65:68 7:D2:.7:72",
    # A' — descending inner line under a rising answer.
    "0:Eb2:1.85:86 3:Bb2:1.35:75 5:C3:.88:72 7:Bb2:.65:66",
    "0:B1:2.3:86 4:G2:1.5:75 6:B1:1.05:70",
    "0:C2:1.6:86 2:G2:.8:72 4:Bb2:1.4:77 7:C3:.6:63",
    "0:Bb1:1.6:84 2:Db2:1.05:70 4:Eb2:2:86 7:G2:.68:71",
    "0:Ab2:2.3:88 3:Eb2:1.25:71 6:C2:.95:74",
    "0:Ab2:2:85 3:Eb2:1.3:70 6:Cb2:.9:71",
    "0:G2:2.5:86 4:Eb2:1.35:72 7:E2:.6:64",
    "0:F2:1.75:84 3:C3:.65:66 4:Bb1:2.2:85 7:F2:.68:67",
    # B — two longer breaths, then a short pickup.
    "0:G2:3.1:84 4:D2:1.8:73",
    "0:C2:2.6:85 3:G2:1.7:70 6:E2:1.35:72",
    "0:F2:3.2:86 5:C3:1.6:72",
    "0:D2:2.6:86 4:A2:1.2:71 6:F2:1.0:74",
    "0:G2:2.2:84 3:D2:1.2:70 5:Bb1:1.7:71",
    "0:C2:2.85:86 4:G2:1.7:73 7:E2:.61:66",
    "0:F2:2.7:86 3:C3:1.1:72 6:A2:1.2:75",
    "0:Bb1:2.1:86 3:F2:1.25:72 5:Ab2:.85:70 7:D2:.6:69",
    # C — leave a hole after each longer statement.
    "0:Eb2:1.45:89 3:G2:.88:71 4:Bb2:1.2:75 7:G2:.6:64",
    "0:Ab2:2.6:84 4:Eb2:1.1:72",
    "0:G2:1.75:87 2:Bb2:.72:69 3:D3:1.1:74 6:F2:1.25:79",
    "0:C2:2.45:86 5:G2:1.1:71 7:E2:.55:66",
    "0:F2:1.75:88 3:C3:1.15:76 5:Ab2:.76:72 6:F2:1.15:74",
    "0:Ab2:2.25:85 4:Eb2:1.7:71",
    "0:Bb1:1.4:88 2:Eb2:1.05:70 4:G2:1.4:76 7:Bb2:.55:67",
    "0:Bb1:2.35:84 4:F2:1.2:73 6:D2:1.05:74",
    # A'' — hold the opening bass while the woodwind takes more time.
    "0:Eb2:2.5:85 3:Bb2:1.45:72 6:G2:1.2:75",
    "0:C2:2.15:87 4:Eb2:1.25:70 6:G2:1.15:72",
    "0:F2:2.3:85 3:Ab2:1.25:73 5:C3:1.6:74",
    "0:Bb1:2.8:86 4:F2:1.1:73 6:Ab2:1.25:72",
    "0:G2:1.45:87 2:D2:1.35:69 5:Bb1:1.2:75 7:B1:.64:66",
    "0:C2:2.2:88 3:G2:1.5:73 6:E2:1.05:70",
    "0:F2:1.55:85 3:C3:.9:73 5:Ab2:1.1:72 7:A2:.66:64",
    "0:Bb1:2.45:88 4:F2:1.6:77 7:G2:.6:68",
    # D — return C/Cb in the same register, descend into the turnaround.
    "0:Ab2:1.85:86 3:Eb2:1.3:69 6:C2:1.06:75",
    "0:Ab2:1.85:86 3:Eb2:1.3:69 6:Cb2:1.06:75",
    "0:G2:1.85:86 3:Bb2:1.25:74 6:Eb2:1.18:75",
    "0:C2:1.75:88 2:G2:.76:68 4:Bb2:1.4:70 7:E2:.65:68",
    "0:F2:2.1:87 3:C3:1.3:71 6:Ab2:1.05:73",
    "0:G2:1.65:85 2:D2:1.15:71 4:C2:1.9:88 7:E2:.68:70",
    "0:F2:1.8:87 3:C3:1.15:74 5:Ab2:1.05:72 7:A2:.61:68",
    "0:Bb1:2.1:88 3:F2:.6:69 4:Bb2:1.0:79 6:F2:.75:70 7:D2:.68:72",
]

# Foreground relay. At most one lead note sounds at once, including the
# delayed pizzicato comments. A stopped sentence does not imply a fill.
# Entries are "position:pitch:length:velocity". A slash suffix sets the bow.
LEAD = [
    {"keys": "1:Bb4:1:82 2:G4:3:76 5:D5:1:88 6:C5:2:79"},
    {"keys": "2:F4:2:74 5:Eb4:.9:79", "viola": "6:G3:.5:71 7:Bb3:.6:76"},
    {"clarinet": "1:Ab4:.92:78 2:F4:2.7:82 5:C5:.8:85 6:Bb4:1.75:74"},
    {"clarinet": "1:Ab4:1.35:72", "keys": "4.5:E4:.45:62 5:F4:1.9:78"},
    {"keys": "0:G4:1.65:78 3:D5:1.3:87 5:Bb4:.72:73 6:F4:1.15:69"},
    {"clarinet": "2:E4:1.35:78 4:G4:.8:74 5:Bb4:1.65:82"},
    {"cello/pizz": "1:Ab3:.62:77 2:F3:.85:70", "keys": "4:Eb4:1.66:72 6:C4:1.12:70"},
    {"clarinet": "1:Eb4:2.4:75 4:D4:1.46:73", "violin": "7:F4:.56:65"},
    # A' — the clarinet asks first. Eb descends through D into C.
    {"clarinet": "1:Bb4:.9:78 2:G4:2.75:77 5:C5:.94:85 6:Bb4:1.6:73"},
    {"clarinet": "2:G4:1.2:72 4:D4:1.24:75", "keys": "6:B3:.66:71 7:D4:.78:74"},
    {"keys": "1:G4:.82:81 2:C4:2.4:79 5:Bb4:.84:83 6:G4:1.78:74"},
    {"keys": "1:F4:1.7:72", "clarinet": "4:Db4:1.1:73 6:Eb4:1.58:78"},
    {"clarinet": "1:G4:1.4:74 3:Bb4:.83:76 4:C5:3.3:81"},
    {"clarinet/legato": "0:Cb5:3.5:75", "mallet": "5:Ab4:.69:72 6:F4:1.15:68"},
    {"keys": "1:Eb4:1.73:79 3:G4:1.44:75 5:Bb4:1.8:81"},
    {"violin": "1:Ab4:.68:71 2:F4:.68:68", "keys": "4:D4:1.28:72 6:F4:.93:68"},
    # B — F major. Bowed alto takes over in its middle register.
    {"viola/bow": "0:Bb3:3.6:76 4:D4:3.18:77"},
    {"viola/bow": "0:E4:5.2:79", "clarinet": "6:G4:1.75:72"},
    {"clarinet/legato": "0:A4:3.65:78 4:C5:2.9:81"},
    {"clarinet/legato": "0:A4:2.65:74 3:D4:3.68:75"},
    {"cello/bow": "0:D3:2.65:74 3:G3:3.76:79"},
    {"cello/bow": "0:G3:2.9:78 3:E3:2.22:71", "keys": "6:E4:1.4:69"},
    {"keys": "0:F4:3.7:74 4:A4:1.4:77 6:G4:1.5:74"},
    {"clarinet": "1:F4:2.65:76 4:D4:1.64:77", "viola": "7:Ab3:.55:72"},
    # C — short, muted knocks against pizzicato replies.
    {"mallet": "1:G4:.72:80 2:Bb4:.65:72 5:D5:.75:75",
     "violin": "3:D4:.73:72 6:Bb3:.49:73 7:G3:.52:66"},
    {"clarinet": "2:C4:1.28:73 4:Eb4:2.6:77"},
    {"keys": "0:D4:.79:77 1:G4:1.23:82 3:Bb4:.84:79",
     "viola": "4:D4:.67:79 5:Bb3:.54:75", "mallet": "7:F4:.7:71"},
    {"clarinet": "1:E4:2.23:76 5:Db4:1.25:71"},
    {"mallet": "0:C4:.7:73 1:F4:.96:82 3:G4:.82:75",
     "violin": "4:Ab4:.68:79 5:C4:.76:74", "viola": "7:Ab3:.66:72"},
    {"cello/bow": "1:F3:2.2:75 4:Ab3:2.85:77"},
    {"keys": "1:G4:.89:78 2:Eb4:1.68:77 4:Bb4:.7:83",
     "violin": "5:G4:.65:70", "mallet": "6:Eb4:.66:67 7:Bb3:.54:66"},
    {"clarinet": "1:D4:2.7:74", "viola": "6:F3:.62:65"},
    # A'' — double the first pair and let the seventh cross the bar line.
    {"clarinet": "1:Bb4:2:79 3:G4:6:77"},
    {"clarinet/legato": "1:D5:.88:82 2:C5:2.55:74",
     "keys": "5:F4:1.3:76 7:Eb4:.86:73"},
    {"keys": "1:Ab4:.87:75 2:F4:2.8:79 5:C5:.85:84 6:Bb4:1.7:72"},
    {"violin": "2:Ab4:.63:71 3:F4:.78:68", "keys": "5:D4:1.08:72 7:F4:.74:72"},
    {"keys": "1:G4:.88:82 2:Bb4:2.74:76 5:D5:.84:84 6:Bb4:1.62:75"},
    {"keys": "1:G4:1.33:77 3:E4:1.77:78", "cello/bow": "5:G3:2.65:76"},
    {"cello/bow": "0:Ab3:2.72:77 3:F3:1.56:75 5:C3:2.55:71"},
    {"cello/bow": "0:D3:3.32:75", "viola": "5:Ab3:.6:67 6:Bb3:.74:71"},
    # D — return to the minor-sixth colour, then exchange shorter answers.
    {"keys": "1:Eb4:1.1:76 3:G4:.93:78 4:C5:3.27:82"},
    {"keys": "0:Cb5:2.6:80", "clarinet": "3:Ab4:1.2:77 5:F4:2.05:72"},
    {"clarinet": "1:Eb4:.86:75 2:Bb3:2.2:71", "keys": "5:Bb4:.9:81 6:G4:1.7:76"},
    {"violin": "1:G4:.65:68 2:E4:.7:75", "clarinet": "4:Db4:1.74:72 6:Bb3:1.38:75"},
    {"keys": "0:C4:.88:72 1:F4:1.59:80 3:Ab4:.83:77",
     "clarinet": "5:G4:1.31:76 7:F4:.79:69"},
    {"keys": "0:D4:1.33:73 2:Bb4:1.4:78", "viola": "4:G3:.58:73 5:Bb3:.6:70",
     "mallet": "7:E4:.72:71"},
    {"clarinet": "0:F4:1.28:73 2:Ab4:.93:80 3:C5:1.27:76",
     "violin": "5:Ab4:.64:77", "keys": "6:F4:1.09:73"},
    {"keys": "0:Eb4:1.47:76 2:C4:1.2:73", "clarinet": "4:D4:1.26:74 6:F4:.8:71",
     "mallet": "7:G4:.68:68"},
]
# Quiet counterlines. Leave each solo room to complete its arc.
INNER = {
    2: {"ep": "1:G3:1.26:57 1:Bb3:1.18:55"},
    4: {"cello/pizz": "2:Bb2:.86:68 3:D3:.72:65"},
    6: {"ep": "1:G3:1:58 1:Db4:.85:55"},
    7: {"violin": "5:Ab4:.48:61 7:F4:.5:64"},
    9: {"viola/bow": "0:C4:4.9:60"},
    10: {"viola/bow": "0:B3:4.9:60"},
    11: {"viola/bow": "0:Bb3:5.5:59"},
    12: {"viola/bow": "0:Ab3:3.7:60 4:G3:3.48:60"},
    13: {"ep": "1:C4:1.32:58 1:Eb4:1.25:55"},
    14: {"cello/pizz": "4:Cb3:.7:67 5:Eb3:.67:68"},
    15: {"mallet": "6:Eb5:.58:55"},
    17: {"ep": "2:F4:1.3:60 2:G4:1.27:55"},
    18: {"cello/pizz": "3:C3:.75:68 4:G3:.68:70"},
    19: {"viola/bow": "0:E4:5.88:59"},
    20: {"viola/bow": "0:C4:5.15:60"},
    21: {"ep": "1:F4:1.9:55 1:A4:1.87:57"},
    22: {"ep": "1:E4:1.48:56 1:G4:1.42:57"},
    23: {"cello/bow": "0:A3:4.8:62"},
    24: {"cello/bow": "0:Ab3:3.89:63"},
    26: {"ep": "1:Bb3:.94:60 1:F4:.88:61"},
    28: {"cello/pizz": "4:Bb2:.82:70 5:G3:.66:67"},
    30: {"ep": "4:Cb4:1.32:60 4:Eb4:1.2:59"},
    32: {"ep": "4:Ab3:1:59 4:D4:1:62"},
    33: {"viola": "5:G3:.55:70 6:Bb3:.66:67"},
    35: {"cello/pizz": "0:C3:.83:64 3:F3:.8:67"},
    36: {"ep": "1:Ab3:1.3:58 1:D4:1.05:55"},
    38: {"violin": "6:D4:.62:68 7:E4:.71:70"},
    39: {"ep": "2:C4:1.78:61 2:Eb4:1.76:61"},
    40: {"ep": "1:Ab3:1:59 1:C4:1:60"},
    41: {"viola/bow": "0:C4:5.09:60"},
    42: {"viola/bow": "0:Cb4:4.92:61"},
    43: {"cello/pizz": "3:Eb3:.66:65 4:G3:.75:71"},
    44: {"ep": "0:Bb3:1.45:60 0:Db4:1.43:57"},
    47: {"viola": "4:F3:.63:71 5:Ab3:.66:66"},
}

# Positions in eighths. X = normal, o = lighter, g = ghost. Each group of
# four bars has its own end. The brief brush on 1 replaces the first kick.
# GM notes are only audition guides for the percussion in the MIDI export.
DRUMS = {
    # MIDI, eighths, velocity, humanisation delay (in frames)
    "kick": (36, .55, 81, 0), "brush": (38, .82, 72, 0),
    "shaker": (82, .34, 58, 210), "rim": (37, .39, 68, 150),
    "skin": (63, .55, 72, 100),
}
BEATS = [
    # kick, brush, shaker, rim, skin
    ("...o....", "X...o...", ".o.X.o.X", "......g.", "........"),
    ("X...o...", "..o.....", ".X.o.X..", "....o...", "...g...."),
    ("X....o..", "....X...", ".o.X.go.", "..o.....", ".......g"),
    ("X..o....", "....o..g", ".X.o..X.", "......o.", ".....g.."),
    ("X...o...", "..o...X.", ".o.X..o.", ".....o..", "........"),
    ("X.....o.", "....X...", "..oX.o..", "...o....", ".......g"),
    ("X..o....", "......o.", ".o.X.o.X", "....X...", "..g....."),
    ("X...o...", "..X.....", ".o...Xo.", "......g.", ".....o.."),
    ("X.......", "....X...", ".o...X..", "......g.", "........"),
    ("X..g....", "......o.", ".X.o..o.", "....o...", "........"),
    ("X.......", "....o...", "...X.o..", "........", "......o."),
    ("X...o...", "..g.....", ".o...X.g", "......o.", "........"),
    ("X..o....", "......o.", ".o.X....", "..o..g..", "....o..."),
    ("X.......", "....X...", ".X...o..", "......g.", "........"),
    ("X...g...", ".....o..", ".o.X.o..", "..o.....", "......o."),
    ("X.......", "....o...", "...X...o", ".....g..", "........"),
]
GROOVE = [
    0,1,2,3, 4,5,6,7, 6,5,4,1, 2,3,6,7,
    8,9,10,11, 9,8,10,3, 12,13,14,15, 14,13,12,11,
    4,5,2,7, 6,1,2,3, 4,5,6,1, 12,7,14,11,
]


def note(p):
    return 12*(1+int(p[-1])) + "C D EF G A B".index(p[0]) - p.count("b")


def notes(phrase):
    return [note(p) for p in phrase.split()]


def frame(eighths):
    return round(float(eighths) * BEAT / 2)


def compile_score():
    rng = Random(SEED)
    tracks = {name: [] for family in FAMILIES.values() for name in family}
    chords = []

    def add(track, start, duration, pitch, velocity, art="normal", lead=False):
        tracks[track].append(dict(start=start, duration=duration, note=pitch,
                                  velocity=velocity, art=art, variant=len(tracks[track]) % 3,
                                  lead=lead))

    def phrase(name, line, lead):
        track, _, art = name.partition("/")
        art = art or ("pizz" if track in ("violin", "viola", "cello") else "normal")
        for token in line.split():
            position, pitch, length, velocity = token.split(":")
            add(track, at+frame(position), frame(length), note(pitch), int(velocity), art, lead)

    for bar, name in enumerate(CHART):
        at = bar * BAR
        changes = name.split(",")
        length = BAR//len(changes)
        phrase("bass", BASS[bar], False)
        for i, change in enumerate(changes):
            start = at+i*length
            _, pad, guide = CHORDS[change]
            root = next(n["note"] for n in reversed(tracks["bass"]) if n["start"]==start)
            chords.append(dict(start=start, duration=length, name=change, bass=root,
                               pad=notes(pad), guide=notes(guide)))
            # The opening offbeat lets the bass and brush speak alone.
            pickup = BEAT//2 if start == 0 else 0
            short = length < BAR
            velocity = [63, 61, 64, 61, 64, 66][bar//8] + rng.randint(-2,2)
            for part, pitch in enumerate(notes(pad)):
                add("pad", start+pickup, length-pickup-(4500 if short else 7200),
                    pitch, velocity+[0, -2, 1, -3][part], "short" if short else "held")
        for instrument, pattern in zip(DRUMS, BEATS[GROOVE[bar]], strict=True):
            pitch, duration, velocity, lag = DRUMS[instrument]
            for i, hit in enumerate(pattern):
                if hit == ".":
                    continue
                delay = lag+rng.randint(-90,90) if lag else 0
                dynamic = velocity + {"X":0, "o":-10, "g":-20}[hit]+rng.randint(-3,3)
                add(instrument, at+frame(i)+delay, frame(duration), pitch, dynamic)
        for track, line in LEAD[bar].items():
            phrase(track, line, True)
        for track, line in INNER.get(bar+1, {}).items():
            phrase(track, line, False)

    return dict(id="chasse-croise", title="Chassé-croisé / Interface", rate=RATE, frames=FRAMES,
                beat=BEAT, bar=BAR, bpm=115.2, seed=SEED, key="Eb", time_signature=[4,4],
                sections=[dict(id=k, title=t, start=i*BAR*8) for i,(k,t) in enumerate(SECTIONS)],
                chords=chords, tracks=tracks, families=FAMILIES)


def validate(score):
    """Check against harmonic intervals, independent of the written voicings."""
    intervals = {
        "": (0, 4, 7), "m6": (0, 3, 7, 9), "6/9": (0, 4, 7, 9, 2),
        "maj9": (0, 4, 7, 11, 2), "m9": (0, 3, 7, 10, 2),
        "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10), "7b9": (0, 4, 7, 10, 1),
        "9": (0, 4, 7, 10, 2), "13": (0, 4, 7, 10, 2, 9),
        "13sus4": (0, 5, 7, 10, 2, 9),
    }
    assert score["rate"] == RATE and score["frames"] == 48 * BAR == 100 * RATE
    assert 4 * score["beat"] == score["bar"] == BAR
    assert score["bpm"] == RATE * 60 / BEAT
    assert len(BASS) == len(GROOVE) == len(LEAD) == len(CHART) == 48
    tracks, chords = score["tracks"], score["chords"]
    assert score["families"] == FAMILIES
    assert set(tracks) == {k for names in FAMILIES.values() for k in names}
    assert [c["name"] for c in chords] == [ch for bar in CHART for ch in bar.split(",")]
    cursor = 0
    for c, following in zip(chords, chords[1:]+chords[:1]):
        name, pitches, bass = c["name"], c["pad"], c["bass"]
        assert c["start"] == cursor and c["duration"] in (BAR, BAR//2)
        assert following["start"] == (cursor + c["duration"]) % FRAMES
        root = name[:2] if name[1:2] == "b" else name[:1]
        quality = name[len(root):]
        if "/" in quality and quality != "6/9":
            quality, bottom = quality.split("/")
        else:
            bottom = root
        assert bass % 12 == note(bottom+"2") % 12
        assert any(e["note"] == bass and e["start"] == cursor for e in tracks["bass"])
        shape = intervals[quality]
        relative = lambda pitch: (pitch - note(root+"2")) % 12
        guides = {shape[1], shape[3] if quality else 0}
        assert set(c["guide"]) <= set(pitches)
        assert {relative(p) for p in c["guide"]} == guides
        assert len(pitches) in (3, 4) and pitches == sorted(set(pitches))
        assert min(pitches) >= 53 and max(pitches) <= 69
        if len(pitches) == len(following["pad"]):
            assert all(abs(p-q)<=5 for p,q in zip(pitches, following["pad"]))
        end = cursor + c["duration"]
        pad = [e for e in tracks["pad"] if cursor <= e["start"] < end]
        assert [e["note"] for e in pad] == pitches
        assert {e["start"] for e in pad} == {cursor or BEAT//2}
        assert len({e["duration"] for e in pad}) == 1
        assert {e["art"] for e in pad} == {"held" if c["duration"] == BAR else "short"}
        for k, track in tracks.items():
            if k in DRUMS:
                continue
            for event in track:
                on, pitch, length = event["start"], event["note"], event["duration"]
                if not (on < end and on + length > cursor):
                    continue
                distance = relative(pitch)
                if distance in shape:
                    continue
                # Last eighth ascending chromatically into a new bass root.
                if (k == "bass" and on == end-BEAT//2 and length < BEAT//2
                        and (pitch+1) % 12 == following["bass"] % 12):
                    continue
                # A sixth on the opening motif and an eleventh on m9.
                if k in FAMILIES["M"] and (quality, distance) in {("maj9",9), ("m9",5)}:
                    continue
                # The short E natural in bar four leads immediately into F.
                if (k == "keys" and on == 3*BAR+frame(4.5) and pitch == 64
                        and length < BEAT//4
                        and any(n["start"] == on+BEAT//4 and n["note"] == 65 for n in track)):
                    continue
                raise AssertionError((k, name, event))
        cursor = end
    assert cursor == FRAMES
    lead = []
    for track, events in tracks.items():
        assert events
        ends = {}
        for e in events:
            start, pitch, length = e["start"], e["note"], e["duration"]
            assert all(type(v) is int for v in (start, pitch, length, e["velocity"]))
            assert 0 <= start < start+length <= FRAMES
            assert 0 <= pitch <= 127 and 1 <= e["velocity"] <= 127
            assert start >= ends.get(pitch, 0), (track, e)
            ends[pitch] = start+length
            assert e["variant"] in (0, 1, 2)
            if track in DRUMS:
                assert pitch == DRUMS[track][0]
            if track == "bass":
                assert 34 <= pitch <= 51
            if track in ("violin", "viola", "cello"):
                assert pitch <= 70 and e["art"] in ("pizz", "bow")
            if e["lead"]:
                assert track in FAMILIES["M"]
                lead.append(e)
            if track in FAMILIES["M"]:
                # Avoid long minor seconds between exposed solo and pad.
                for p in tracks["pad"]:
                    if abs(pitch-p["note"]) == 1:
                        overlap = min(start+length, p["start"]+p["duration"]) - max(start, p["start"])
                        assert overlap < frame(1.5), (e, p)
    lead.sort(key=lambda e: e["start"])
    assert all(e["start"]+e["duration"] <= f["start"] for e,f in zip(lead, lead[1:]))
    assert [e["note"] for e in lead[:8]] == notes("Bb4 G4 D5 C5 F4 Eb4 G3 Bb3")
    assert [e["duration"] for e in lead[:2]] == [BEAT//2, 3*BEAT//2]
    assert [e["duration"] for e in lead if 32*BAR <= e["start"] < 33*BAR] == [BEAT, 3*BEAT]
    assert {k for k,v in tracks.items() if v[0]["start"]<BEAT//2} == {"bass","brush"}


# MIDI type 1 is an editable audition map. The actual HD timbres are made
# from the separate presets. Each player gets its own channel except GM drums.
PROGRAMS = {
    "bass": (0,33), "pad": (1,89), "keys": (2,4), "clarinet": (3,71),
    "violin": (4,40), "viola": (5,41), "cello": (6,42),
    "ep": (7,5), "mallet": (8,12),
}


def midi(score):
    import io
    from mido import Message, MetaMessage, MidiFile, MidiTrack

    # 1 tick = 1 frame. MIDI stores an integer number of microseconds per
    # quarter, so bracket 520833+1/3 with a symmetric 16+16+16 beat cycle.
    # This keeps every event within 0.256 frame and ends at exactly 100 s.
    song = MidiFile(type=1, ticks_per_beat=BEAT)

    def write(title, changes):
        part = MidiTrack()
        song.tracks.append(part)
        part.name = title
        now = 0
        for t, _, msg in sorted(changes, key=lambda x:x[:2]):
            part.append(msg.copy(time=t-now))
            now = t
        part.append(MetaMessage("end_of_track", time=FRAMES-now))

    conductor = [(0, 0, MetaMessage("time_signature", numerator=4, denominator=4))]
    for beat in range(0, 192, 16):
        up = beat % 48 == 16
        if beat == 0 or beat % 48 != 0:
            conductor.append((beat*BEAT, 0, MetaMessage("set_tempo", tempo=520833+int(up))))
    for bar, key in [(0,"Eb"), (16,"F"), (24,"Eb")]:
        conductor.append((bar*BAR, 1, MetaMessage("key_signature", key=key)))
    for s in score["sections"]:
        label = f"{s['id']}  {s['title']}"
        conductor.append((s["start"], 2, MetaMessage("marker", text=label)))
    for c in score["chords"]:
        conductor.append((c["start"], 3, MetaMessage("text", text=c["name"])))
    write(score["title"], conductor)

    for family, members in score["families"].items():
        for track in members:
            channel, program = PROGRAMS.get(track, (9,None))
            changes = []
            previous = None
            for e in score["tracks"][track]:
                which = 45 if e["art"]=="pizz" else program
                if which != previous:
                    message = Message("program_change", channel=channel, program=which)
                    changes.append((e["start"], 1, message))
                    previous = which
                on = Message("note_on", channel=channel, note=e["note"], velocity=e["velocity"])
                off = Message("note_off", channel=channel, note=e["note"], velocity=0)
                changes.append((e["start"], 2, on))
                changes.append((e["start"]+e["duration"], 0, off))
            write(f"{family} / {track}", changes)

    stream = io.BytesIO()
    song.save(file=stream)
    stream.seek(0)
    exported = MidiFile(file=stream)
    assert len(exported.tracks) == len(score["tracks"])+1
    assert abs(exported.length-100) < 1e-8
    ticks = elapsed = tempo = 0
    for meta in exported.tracks[0]:
        ticks += meta.time
        elapsed += meta.time * tempo
        # The tempo error is linear between markers. Check both endpoints
        # using integer arithmetic, with 0.256 frame of tolerance.
        assert abs(elapsed * RATE - ticks * BEAT * 1_000_000) <= BEAT * 256_000
        if meta.type == "set_tempo":
            tempo = meta.tempo
    assert elapsed == 100_000_000 * BEAT
    for part in exported.tracks:
        assert sum(m.time for m in part) == FRAMES
    # Compare every decoded MIDI onset, note-off, pitch and velocity.
    for part in exported.tracks[1:]:
        data = []
        tick = 0
        for m in part:
            tick += m.time
            if m.type in ("note_on","note_off"):
                data.append((tick,m.note,m.velocity))
        expected = []
        for e in score["tracks"][part.name.split(" / ")[1]]:
            expected.append((e["start"], e["note"], e["velocity"]))
            expected.append((e["start"]+e["duration"], e["note"], 0))
        assert sorted(data) == sorted(expected)
    return stream.getvalue()


def export(check=False):
    score = compile_score()
    validate(score)
    # Keep one event per line in the JSON so edits are visible in diffs.
    lines = ["{"]
    for key, value in score.items():
        if key in ("sections", "chords"):
            body = ",\n".join("    "+json.dumps(v, ensure_ascii=False) for v in value)
            field = "[\n"+body+"\n  ]"
        elif key == "tracks":
            members = []
            for name, events in value.items():
                body = ",\n".join("      "+json.dumps(e) for e in events)
                members.append('    "'+name+'": [\n'+body+"\n    ]")
            field = "{\n"+",\n".join(members)+"\n  }"
        else:
            field = json.dumps(value, ensure_ascii=False)
        lines.append('  "'+key+'": '+field+',')
    document = ("\n".join(lines)[:-1]+"\n}\n").encode()
    assert json.loads(document) == score
    for name, payload in (("score.json", document), ("score.mid", midi(score))):
        target = HERE/name
        if check:
            if target.read_bytes() != payload:
                raise ValueError(f"{target} differs from compose.py")
        else:
            target.write_bytes(payload)
    print(score["title"], len(score["chords"]), "chords", len(score["tracks"]),
          "tracks", sum(map(len,score["tracks"].values())), "notes", FRAMES, "frames")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Check JSON and MIDI without writing")
    export(parser.parse_args().check)
