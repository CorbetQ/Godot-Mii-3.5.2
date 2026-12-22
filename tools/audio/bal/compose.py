"""Le Bal des voisins • editable concert-pitch score and all ten realisations.

An atom is eighth:pitch[+pitch]:length:velocity. A dot after the pitch
requests a marcato. Positions count from zero. C4 = middle C.
A duration of 1 is 250 ms. Leave space for the actual release.
"""
import argparse
import json
from pathlib import Path
from random import Random

HERE = Path(__file__).resolve().parent
SEED = 120480
RATE, EIGHTH, BAR, FRAMES = 48000, 12000, 96000, 4608000
NAMES = ["P0", "P1", "P2", "P3", "P4", "P5", "P6A", "P6B", "P7A", "P7B"]
# General MIDI substitutes, in part order. Percussion channel 10 is unused.
PROGRAMS = {"whistle": 78, "tuba": 58, "accordion": 21, "clarinet": 71,
            "bassoon": 70, "brass": 60, "bell": 10}
SECTIONS = ["A", "A'", "B", "C", "A''", "D"]
CHART = """
F6 C7/E Dm7 A7/C# Bb6 F/A Gm7 C7
F6 F7/Eb Bb/D Bbm/Db F/C D7 Gm7 C7
Dm7 G7 Cmaj7 A7 Dm7 G7 Gm7 C7
Bb6 Bdim7 F/C D7 Gm7 C7 F6 C7
F6 C7/E Dm7 F7/C Bb6 Bbm6 F/A D7
Gm7 C7 Am7 D7 Gm7 G7 C7sus4 C7
""".split()
# A square with two door knocks, a descending staircase, a deeper breath,
# a game of statues, the street parade, and the walk home.
QUESTION = "1:C5.:.75:84 2:A4:.46:70 4:A4:.5:76 5:C5:.83:73 6:D5:1.04:82"
ANSWER = "0:F5:2.9:87 3:E5:.84:71 4:C5:1.55:74"
SONG = [
    QUESTION,
    ANSWER,
    "1:F4:.75:70 3:A4:.7:72 4:D5:1.58:80",
    "0:C#5:.88:76 1:E5:.8:69 2:A4:1.26:74",
    "0:Bb4:1.44:79 2:D5:.75:75 3:F5.:.66:80 5:D5:.6:70 6:C5:.81:64 7:Bb4:.72:66",
    "0:A4:2.4:76 3:C5:.75:68 5:F4:1.22:72",
    "1:G4:.55:75 2:Bb4:.55:72 4:D5:.7:79 5:C5:.69:71 6:Bb4:1.25:76",
    "0:E5:1.36:81 2:D5:.79:71 3:C5:.7:74 5:G4:.55:68",
    # A' — reverse the first call, bright F7 to soft minor IV.
    "0:A4:1.4:77 2:C5:.52:69 3:C5:.47:77 5:A4:.84:72 6:F4:1.39:76",
    "1:G4:.6:70 2:A4:.58:73 3:C5:1.33:81 5:Eb5:1.91:76",
    "0:D5:2.78:82 3:F5:.75:73 5:Bb4:.57:72 6:D5:1.25:79",
    "0:Db5:2.88:80 3:Bb4:.74:68 4:F4:1.9:65",
    "1:A4:.75:78 2:C5:.48:70 4:C5:.52:79 5:A4:.79:74 6:F4:.87:73",
    "0:F#4:1.56:79 2:A4:.68:71 3:D5:1.45:81 6:C5:.63:72 7:A4:.7:65",
    "0:Bb4:2.84:83 3:A4:.76:69 4:G4:1.48:73",
    "1:E5:.62:79 2:D5:.65:68 3:C5:1.55:77 6:G4:.64:68 7:A4:.74:73",
    # B — the accordion takes over the whole line when present.
    "0:D5:3.85:84 4:F5:.88:75 5:E5:.78:69 6:C5:1.65:74",
    "0:B4:2.8:82 3:D5:.78:72 4:G4:1.75:70",
    "0:G4:.82:71 1:C5:2.82:79 4:E5:2.79:84 7:D5:.74:70",
    "0:C#5:2.91:80 3:E5:.86:73 4:A4:1.6:75",
    "0:A4:1.93:76 2:D5:2.88:82 5:C5:.81:71 6:A4:1.7:73",
    "0:B4:3.74:80 4:A4:.74:71 5:G4:.81:69 6:B4:1.28:76",
    "0:Bb4:1.84:78 2:D5:.77:69 3:F5:2.6:85 6:D5:.84:73 7:Bb4:.72:66",
    "0:G4:1.77:78 2:C5:1.4:78 4:E5:1.16:75",
    # C — tiny interruptions then a deliberately disproportionate ascent.
    "1:D5.:.57:84 2:Bb4:.39:67",
    "3:D5.:.58:81 4:B4:.45:68",
    "1:C5:.7:71 3:A4:.54:69 4:C5:.68:76 5:F5:2.5:84",
    "0:F#5:3.46:82 5:D5:.6:69 6:C5:.53:68",
    "1:Bb4:.52:74 2:G4:.47:67 4:G4:.48:73 5:Bb4:.68:70 6:D5:1.3:78",
    "0:E5:2.76:82 3:D5:.7:71 4:Bb4:1.64:77",
    "1:A4:.68:72 2:C5:.63:74 3:D5:.72:78 4:F5:2.64:84",
    "0:E5:1.31:79 2:G4:.56:71 4:C5.:.66:86",
    # A'' — two short slurs in the reprise.
    "1:C5.:.72:84 2:A4:.48:70 4:A4:.53:77 5:C5:.94:73 6:D5:1.76:79",
    "0:F5:2.8:84 3:E5:.84:71 4:C5:.65:72 5:G4:.55:66",
    "1:F4:.67:70 2:A4:.52:72 4:C5:.62:75 5:D5:1.65:80",
    "0:Eb5:2.33:83 3:C5:.71:69 5:A4:.56:72 6:C5:1.25:76",
    "0:Bb4:.79:77 1:D5:.88:72 2:F5:2.47:83 5:D5:1.45:74",
    "0:Db5:2.66:79 3:Bb4:.85:69 5:G4:.75:71 6:Bb4:1.16:73",
    "0:A4:1.21:76 2:F4:.66:64 3:A4:.56:72 5:C5:.67:73 6:D5:.78:78",
    "0:F#5:1.78:84 2:E5:.72:69 3:D5:1.55:78 6:A4:.59:67",
    # D — compress the question and leave its last answer open.
    "0:G4:1.21:72 2:Bb4:.73:70 3:D5:2.62:80 6:Bb4:.71:69",
    "0:G4:2.84:71 3:E5:.69:75 4:C5:1.59:70",
    "1:A4:.7:71 2:C5:.47:67 4:C5:.54:73 5:E5:.81:72 6:G5:1.48:79",
    "0:F#5:2.82:79 3:D5:.77:70 4:A4:1.41:67",
    "1:Bb4:.67:70 2:G4:.56:67 4:G4:.58:72 5:Bb4:.7:68 6:D5:1.42:76",
    "0:B4:2.86:73 3:G4:.78:63 5:D5:1.56:69",
    "0:C5:.78:69 1:F5:2.75:77 4:C5:1.55:70",
    "0:Bb4:.58:69 2:G4:.53:64 5:C5:.76:68 6:E5:1.04:71"
]
# Bass in sounding pitch. Each final chromatic pickup points directly
# to the bass note on the next downbeat, including the loop boundary.
BASS = [
    "0:F2:1.23:82 4:C3:.82:72 7:F2:.59:62",
    "0:E2:1.32:82 4:G2:.87:75",
    "0:D2:1.03:84 2:A2:.74:73 5:D3:.78:80",
    "0:C#2:1.6:80 3:E2:.63:70",
    "0:Bb1:1.18:85 4:F2:1.04:75 7:Bb2:.64:65",
    "0:A2:1.55:81 4:C3:.74:76 7:Ab2:.65:68",
    "0:G2:1.12:83 4:D3:.79:76 7:Db3:.62:66",
    "0:C3:1.58:80 4:G2:.66:69 7:E2:.64:71",
    "0:F2:1.23:85 4:C3:.83:74 7:E2:.69:70",
    "0:Eb2:1.66:83 4:C3:.92:74 7:Eb2:.58:66",
    "0:D2:1.2:84 4:F2:.94:75",
    "0:Db2:1.84:81 4:F2:.98:71 7:Db2:.67:67",
    "0:C2:1.55:82 4:A2:.83:74 7:C#2:.72:67",
    "0:D2:1.62:85 4:A2:.85:74 6:F#2:.87:71",
    "0:G2:1.34:84 4:D3:.89:76 7:Db3:.66:72",
    "0:C3:1.1:86 3:G2:.95:74 5:E2:.64:71 7:C#2:.6:65",
    "0:D2:1.93:84 4:A2:1.23:74",
    "0:G2:1.83:80 4:D3:.8:75 6:B2:.72:68 7:Db3:.63:66",
    "0:C3:1.68:81 4:G2:1.11:71 7:Ab2:.74:68",
    "0:A2:1.94:85 4:E2:.87:73 6:A2:.64:69 7:C#3:.72:71",
    "0:D3:1.59:82 4:A2:1.34:73 7:F#2:.68:66",
    "0:G2:1.8:83 4:B2:.88:71 6:D3:.76:74",
    "0:G2:1.34:83 4:D3:.82:75 7:Db3:.6:68",
    "0:C3:1.85:85 4:E2:.83:76 6:G2:.63:69 7:B2:.64:68",
    "0:Bb2:.68:82 4:F2:.65:71",
    "0:B2:.61:83 5:F2:.66:73 7:B2:.6:70",
    "0:C3:1.22:83 4:F2:.89:72 7:C#3:.67:70",
    "0:D3:1.61:84 4:A2:.89:71 7:F#2:.64:68",
    "0:G2:1.08:80 4:D3:.72:75 7:Db3:.66:70",
    "0:C3:1.66:82 4:Bb2:.7:74 6:G2:.65:71 7:E2:.62:68",
    "0:F2:1.29:85 4:C3:.85:73",
    "0:C3:.71:81 2:G2:.53:71 4:C2:.7:84",
    "0:F2:1.26:85 4:C3:.82:72 7:F2:.59:62",
    "0:E2:1.27:82 4:G2:.88:75 7:Eb2:.59:67",
    "0:D2:.93:85 3:F2:.79:73 6:A2:.8:71 7:B2:.6:67",
    "0:C3:1.45:81 4:F2:.8:73",
    "0:Bb1:1.22:84 4:F2:.96:73 7:A2:.7:63",
    "0:Bb2:1.64:82 4:G2:.83:73",
    "0:A2:1.31:83 4:C3:.8:76 7:C#3:.62:69",
    "0:D3:1.54:84 4:A2:.94:75 7:F#2:.61:68",
    "0:G2:1.52:82 4:D3:.92:74 7:Db3:.7:66",
    "0:C3:1.74:81 4:G2:.82:73 6:Bb2:.61:70 7:Ab2:.63:64",
    "0:A2:1.42:81 4:E2:.87:74",
    "0:D2:1.65:82 4:A2:.89:71 7:F#2:.61:67",
    "0:G2:1.42:79 4:D3:.97:71",
    "0:G2:1.56:81 4:B2:.87:69 7:B2:.68:65",
    "0:C3:1.94:77 4:G2:1.22:68",
    "0:C3:1.4:80 4:G2:.82:70 7:E2:.61:66"
]

# Pocket accordion, two voices led by nearest neighbours. No double of
# the bass in the octave below. F -> E at bar 2 is a 4-3 suspension.
DYADS = """
A3+D4 G3+Bb3 F3+C4 G3+C#4 G3+D4 F3+C4 Bb3+F4 Bb3+E4
A3+D4 A3+C4 Bb3+F4 Bb3+F4 A3+F4 C4+F#4 Bb3+F4 Bb3+E4
- - - - - - - -
Bb3+D4 Ab3+D4 A3+C4 F#3+C4 Bb3+D4 G3+E4 A3+D4 G3+Bb3
A3+D4 G3+Bb3 F3+C4 A3+Eb4 G3+D4 G3+Db4 F3+C4 F#3+C4
Bb3+D4 G3+E4 A3+E4 F#3+C4 Bb3+D4 B3+F4 Bb3+F4 Bb3+E4
""".split()
# Seconds of silence between these stamps are as important as their accents.
OFFBEATS = """
15 35 13 1 157 15 35 13
35 15 157 5 15 135 15 35
- - - - - - - -
5 1 35 13 15 35 157 3
15 35 13 57 15 15 35 15
135 15 35 15 15 5 15 3
""".split()
# The two woodwinds finish the other's sentences, never a permanent layer.
REEDS = {
    2: ("bassoon", "6:E4:.72:75 7:C4:.63:66"),
    3: ("clarinet", "5.5:F4:.58:68 6.5:A4:.71:74"),
    4: ("bassoon", "0:E3:.74:70 2:A3:.59:74 3:C#4:.69:72"),
    6: ("clarinet", "3.5:A4:.63:68 4.5:F4:1.55:74 7:C4:.73:68"),
    8: ("bassoon", "3:E3:.65:67 4:G3:.54:69 6:C4:.71:75"),
    9: ("clarinet", "3.5:C4:.62:71 5:A3:.61:69 6:C4:1.31:76"),
    10: ("bassoon", "0:Eb3:.71:69 2:F3:.84:72 4:A3:1.43:77"),
    11: ("clarinet", "0:Bb3:1.63:65 2:D4:.68:71 3:F4:.64:66"),
    12: ("bassoon", "3:Db4:.67:70 5:Bb3:.74:69 6:F3:1.28:74"),
    14: ("clarinet", "0:A3:1.63:67 3:C4:1.44:72 5:F#4:.72:77"),
    15: ("bassoon", "4:D3:.74:70 6:Bb3:.58:76 7:G3:.64:70"),
    16: ("clarinet", "0:E4:.64:71 1:G4:.59:68 3:Bb4:.75:72"),
    17: ("bassoon", "3:D3:.8:72 5:G3:.78:68 6:A3:1.27:76"),
    18: ("clarinet", "1:B3:1.36:67 3:D4:.62:70"),
    19: ("bassoon", "1:E3:1.82:74 4:G3:.61:68 5:C4:1.43:79"),
    20: ("clarinet", "0:G4:.74:68 1:E4:.72:69 3:C#4:.63:74"),
    21: ("bassoon", "0:D3:.81:82 1:F3:.66:71 3:A3:1.58:77 5:C4:.82:74 6:A3:.91:72"),
    22: ("clarinet", "0:D4:1.69:71 2:F4:.83:73 3:D4:.59:68"),
    23: ("bassoon", "0:Bb3:.66:67 2:G3:.7:72 4:D3:1.47:74"),
    24: ("clarinet", "0:E4:.64:72 1:G4:.74:66 2:Bb4:1.33:77"),
    25: ("bassoon", "4:F3:.61:74 5:D3:.55:67"),
    26: ("clarinet", "0:B3:.63:74 1:D4:.44:69"),
    27: ("bassoon", "0:A3:.6:74 2:C4:.61:71 4:F4:.72:78"),
    28: ("clarinet", "2:A3:.62:69 3:C4:.59:72 4:F#4:.64:78"),
    29: ("bassoon", "0:Bb3:.68:74 2:G3:.54:71 4:D3:1.43:74"),
    30: ("clarinet", "3:G4:.67:74 4:E4:.76:71 6:Bb3:.7:69 7:G3:.7:65"),
    31: ("bassoon", "1:C4:.64:69 3:A3:.59:72 5:F3:.88:74"),
    32: ("clarinet", "4:E4.:.66:80"),
    34: ("bassoon", "5:E3:.64:72 6:G3:.6:68 7:C4:.7:74"),
    36: ("clarinet", "0:F4:.73:72 2:A4:.67:68 3:Eb4:1.45:75"),
    37: ("bassoon", "3:Bb3:.74:70 5:F3:.67:74 7:D3:.72:69"),
    38: ("clarinet", "0:Bb3:.68:74 1:Db4:.81:70 2:F4:1.55:76"),
    40: ("bassoon", "0:A3:.62:72 2:F#3:.6:70 4:D3:1.24:77"),
    41: ("clarinet", "0:D4:.65:71 2:F4:.7:69 4:Bb3:1.27:75"),
    42: ("bassoon", "3:G3:.64:71 5:E3:.67:70 6:C3:1.25:73"),
    44: ("clarinet", "0:A3:1.44:68 2:C4:.65:74 3:D4:.78:68"),
    45: ("bassoon", "1:Bb3:.63:71 3:G3:.54:69 5:D3:.92:74"),
    47: ("clarinet", "3:Bb3:.68:68 5:G3:.67:64 6:C4:1.22:71"),
}
# Theme handoffs, one designated principal at any instant.
RELAY = {3:"bassoon", 10:"clarinet", 14:"bassoon", 26:"bassoon",
         29:"clarinet", 35:"bassoon", 36:"clarinet", 38:"clarinet",
         39:"bassoon", 42:"clarinet"}
HORNS = {
    3:"7:F4.:.64:66", 5:"3:Bb3+F4:.76:61", 7:"6:Bb3+D4:.59:63",
    8:"1:G3+E4:.69:68 3:Bb3+G4:.59:65 5:E4.:.92:75",
    11:"5:D4+F4:.78:66", 12:"5:Db4+F4:.74:62",
    15:"5:Bb3:.63:66 6:D4:.67:71",
    16:"1:E4+Bb4:.62:67 3:G4.:.71:73 4:E4:.58:67",
    19:"6:C4+E4:.67:61", 21:"2:F3+A3:.84:63",
    23:"6:D4:.58:65 7:F4:.69:71",
    24:"1:G3+E4:.74:66 3:Bb3+G4:.66:69 4:E4+C5.:1.09:71",
    25:"6:Bb3+D4.:.78:71", 26:"6:B3+F4.:.75:73",
    27:"1:F3+A3:.73:62 3:A3+C4:.66:67 5:C4+F4:1.56:70",
    28:"0:C4+F#4.:1.65:74 6:A3:.66:65",
    30:"1:G3+E4:.69:65", 31:"4:A3+C4:1.3:72",
    32:"0:G3+Bb3:.73:68 2:E4:.61:71 4:C4+G4.:.64:78",
    35:"3:F3+C4:.72:65", 36:"5:A3+Eb4:.67:68",
    39:"5:A3+C4:.65:63", 40:"1:F#3+C4:.7:64 4:A3+D4:.64:66",
    43:"3:A3+C4:.84:61", 44:"5:F#3+C4:.71:64", 47:"0:G3+Bb3:1.5:60",
}
COUNTER = {18:"6:D5:.67:71 7:B4:.53:64", 20:"6:E5:.74:72 7:C#5:.66:67",
           22:"5:B4:.55:70 6:D5:.52:74", 24:"6:G4:.58:69 7:E5:.62:73"}
GLASS = {3:"6:A5:.81:64", 8:"6:C5:.8:58", 12:"7:F5:.74:56",
         15:"6:D5:.86:59", 18:"6:G5:.87:58", 24:"6:C5:.78:63",
         26:"6:D5:.74:58", 29:"0:G5:.81:55", 34:"7:C5:.78:62",
         37:"7:F5:.72:56", 40:"5:D5:.8:62", 44:"6:A5:.78:56",
         46:"7:G5:.74:58", 48:"3:G5:.79:60"}
# Soloists replace, rather than double, lead and response at P6/P7.
SOLO_A = {
    9:("bassoon","0:F3:.54:83 1:A3:.64:72 2:C4:.52:81 3:C4:.58:86 5:A3:.73:70 6:F3:.78:77"),
    10:("bassoon","1:Eb3:.57:78 2:F3:.65:71 3:A3:1.47:85 5:C4:.63:70 6:Eb4:1.33:84"),
    11:("bassoon","0:D4:1.34:86 2:Bb3:.53:72 3:F3:.67:76 5:D3:.57:73 6:F3:.73:81 7:Bb3:.59:75"),
    12:("bassoon","0:Db4:2.52:86 3:Bb3:.67:75 4:F3:1.32:73"),
}
SOLO_B = {
    17:("clarinet","0:F4:1.83:78 2:A4:.83:75 3:C5:1.95:83 5:D5:2.68:85"),
    18:("clarinet","0:D5:1.77:78 2:B4:.82:74 3:G4:2.8:81"),
    19:("clarinet","0:E4:.94:73 1:G4:1.87:76 3:B4:.83:75 4:C5:1.87:84 6:E5:1.74:80"),
    20:("clarinet","0:C#5:2.91:84 3:E5:.78:73 4:A4:1.49:76"),
    21:("clarinet","0:F4:1.83:78 2:A4:.84:76 3:D5:1.8:82 5:C5:.89:72 6:A4:1.67:75"),
    22:("clarinet","0:B4:2.8:80 3:G4:.83:74 4:F4:2.88:78"),
    23:("clarinet","0:G4:.83:71 1:Bb4:1.8:79 3:D5:2.78:84 6:F5:1.76:82"),
    24:("clarinet","0:E5:1.8:82 2:C5:.91:75 3:Bb4:1.56:72 5:G4:1.2:74"),
}

TUTTI = {
    1:"5:A3:.72:64 6:F4:.71:68", 2:"1:G3:1.55:65",
    9:"2:F4:.57:68 3:F4:.53:64", 13:"1:F4:.74:66 2:A4:.51:67",
    17:"0:F3+A3:1.45:60", 22:"3:B3+D4:.79:63",
    33:"1:A4.:.64:70 2:F4:.54:66 4:F4:.52:71 5:A4:.72:67 6:Bb4:.72:70",
    37:"3:Bb3+D4:.76:63", 41:"3:Bb3+F4:1.39:61",
}
PARADE_A = {
    1:"1:F4+A4.:.71:73 2:C4+F4:.52:71 4:F4:.53:76 5:A4:.76:69 6:F4+A4:.85:69",
    2:"0:G4+Bb4:1.73:72 3:G4:.73:68 4:E4+G4:.86:71",
    8:"0:G3+E4.:.94:75 2:Bb3+G4:.61:70 3:E4+C5.:.67:72 5:Bb3+G4:.61:65",
    13:"1:F4+A4:.74:73 2:A4:.56:71 4:A4:.54:73 5:F4:.78:67 6:C4+F4:.8:69",
    16:"0:Bb3+E4.:.68:75 1:E4+G4:.62:70 3:E4+G4:.66:71 4:C4+E4.:.65:72",
    25:"1:F4+Bb4.:.58:74 2:D4+F4:.49:70 6:Bb3+D4.:.75:73",
    26:"3:F4+Ab4.:.58:76 4:D4+F4:.58:73 6:B3+F4.:.75:75",
    35:"1:F3+A3.:.72:77 4:A3+C4:.66:68 5:C4+F4:.84:73",
    36:"0:A3+Eb4:1.46:73 3:F3+C4:.65:68 6:A3+Eb4:.72:73",
    39:"1:F3+C4:.64:70 3:C4+F4:.67:69 5:F4+A4:.64:72 6:A3+D4:.86:66",
    40:"0:A3+F#4.:1.38:75 2:A3+E4:.61:65 3:F#3+D4:.71:73 6:A3+C4:.72:69",
    45:"0:Bb3+D4.:.87:72 3:D4+G4:.61:69 5:G3+Bb3:.61:65",
    46:"0:B3+D4:1.58:73 3:G3+B3:.69:67 5:B3+F4:.72:65",
    47:"0:C4+F4:1.81:71 3:G3+Bb3:.65:68 4:F4+G4:.7:64",
    48:"0:E4+G4.:.62:72 2:G3+E4:.59:67",
}
PARADE_B = {
    1:"1:A3+F4.:.63:72 2:C4+F4:.51:68 5:A3+F4:.69:71 6:D4+A4:.83:74",
    2:"0:Bb3+G4:.71:70 2:G3+Bb3:.7:67 4:G3+E4:1.36:75",
    24:"0:G3+E4.:.83:72 2:E4+G4:.62:68 3:G4+Bb4:.58:76 5:G3+E4:.67:68",
    30:"0:E4+G4.:1.46:73 3:G3+Bb3:.65:71 6:C4+E4:.59:73 7:E4+G4:.67:75",
    39:"0:A3+F4.:.61:71 2:F3+C4:.63:66 3:A3+F4:.62:70 5:F4+A4:.73:74",
    40:"0:C4+A4:1.51:75 3:A3+F#4:.72:74 4:F#3+D4:.68:67",
    47:"1:G3+Bb3.:.72:73 3:Bb3+F4:.68:67 5:F4+G4:.76:74",
    48:"0:E4+G4:1.34:73 2:Bb3+E4:.69:70 4:G3+C4:.62:64"
}


def pitch(name):
    return 12 * (1 + int(name[-1])) + "C D EF G A B".index(name[0]) + name.count("#") - name.count("b")


def version(v):
    events = []
    level = min(v, 6) if v < 8 else 7
    party = v >= 8
    for bar, (song, bass, chords, pattern) in enumerate(zip(SONG, BASS, DYADS, OFFBEATS), 1):
        def line(part, data, transpose=0, boost=0):
            for atom in data.split():
                when, names, length, velocity = atom.split(":")
                length = float(length)
                pos = round(float(when) * EIGHTH)
                # Hard subdivision boundaries stay exact. Reuse an identical
                # performance on every pass and at every population threshold.
                rnd = Random(f"{SEED}.{bar}.{part}.{when}")
                lag = {"tuba": -70, "clarinet": -180, "accordion": 125,
                       "brass": 90, "bassoon": 170}.get(part, 0)
                offset = 0 if pos == 0 else lag + rnd.randint(-145, 145)
                start = (bar - 1) * BAR + pos + offset
                duration = round(length * EIGHTH) + rnd.randint(-160, 160)
                art = "accent" if "." in names else "short" if length <= .85 else "long"
                for name in names.rstrip(".").split("+"):
                    events.append([start, part, pitch(name) + transpose, duration,
                                   int(velocity) + boost + rnd.randint(-2, 2), art])

        if party and bar in (33, 34):
            line("whistle", QUESTION if bar == 33 else ANSWER)
            continue
        if level:
            if party and bar == 35:
                bass = "1:D2.:1.08:88 3:A2:.66:71 5:D3:.91:81 7:B2:.6:70"
            line("tuba", bass)
        if level >= 2 and chords != "-":
            for j, off in enumerate(pattern):
                if level >= 4 and bar in (8, 16, 24, 27, 32):
                    continue
                if party and bar in (1, 2, 13, 35, 39, 40, 45, 46, 47, 48) and j > 0:
                    continue
                line("accordion", f"{off}:{chords}:{.58 if j else .73}:{56 if j else 62}")
        principal = "accordion" if level >= 2 and 17 <= bar <= 24 else "whistle"
        if level >= 3:
            principal = RELAY.get(bar, principal)
        solo = (SOLO_A if v in (6, 8) else SOLO_B if v in (7, 9) else {}).get(bar)
        if solo:
            principal, song = solo
        shift = -12 if principal in ("accordion", "bassoon") else 0
        if solo:
            shift = 0
        if party and not solo and bar in (5, 11, 15, 27, 31, 37, 43):
            for i, atom in enumerate(song.split()):
                who = ("whistle", "clarinet", "bassoon")[((i + (v == 9)) // 2) % 3]
                if who == "bassoon" and pitch(atom.split(":")[1].rstrip(".")) > 77:
                    who = "whistle"
                line(who, atom, -12 if who == "bassoon" else 0)
        else:
            line(principal, song, shift, 3 if principal == "accordion" else 0)
        if level >= 2 and bar in COUNTER:
            line("whistle", COUNTER[bar])
        if level >= 3 and bar in REEDS and not solo:
            reed, answer = REEDS[bar]
            if principal != reed and not (party and bar in (5, 11, 15, 27, 31, 37, 43)):
                line(reed, answer)
        horn = HORNS.get(bar)
        if level >= 5:
            horn = TUTTI.get(bar, horn)
        if party:
            horn = (PARADE_B if v == 9 else {}).get(bar, PARADE_A.get(bar, horn))
        if level >= 4 and horn:
            line("brass", horn)
        if level == 0 or level >= 5:
            if bar in GLASS and (level == 0 or bar in (8, 12, 15, 26, 34, 37, 40, 44, 46, 48)):
                line("bell", GLASS[bar], boost=0 if level == 0 else -3)
    return sorted(events)


def score():
    return {"id": "plaza.le_bal_des_voisins", "rate": RATE, "frames": FRAMES,
            "bpm": 120, "chords": CHART, "labels": NAMES, "seed": SEED,
            "versions": [version(i) for i in range(len(NAMES))]}


def validate(song):
    """Check invariants that matter to the live score, before any audio I/O."""
    assert len(SONG) == len(BASS) == len(OFFBEATS) == len(DYADS) == len(CHART) == 48
    assert BAR * len(CHART) == FRAMES == RATE * 96
    assert len(song["versions"]) == len(NAMES) == 10
    parts = list(PROGRAMS)
    boundaries = [(65, 81), (33, 50), (53, 77), (55, 77), (43, 65), (53, 75), (72, 84)]
    for i, events in enumerate(song["versions"]):
        expected = {"whistle", "bell"} if i == 0 else set(parts[:[0, 2, 3, 5, 6, 7][min(i, 5)]])
        assert {n[1] for n in events} == expected
        assert events == sorted(events)
        assert len(set(map(tuple, events))) == len(events)
        active = []
        for e in events:
            start, part, note, duration, velocity, art = e
            end = start + duration
            assert 0 <= start < end <= FRAMES
            assert not (start < 32 * BAR and end > 32 * BAR - 2 * EIGHTH), e
            assert 0 < velocity < 128 and art in {"short", "accent", "long"}
            low, high = boundaries[parts.index(part)]
            assert low <= note <= high, e
            active = [p for p in active if p[0] + p[3] > start]
            for t, inst, key, d, _, _ in active:
                if inst == part:
                    assert inst in {"accordion", "brass"} and start == t and note != key
                if (note - key) % 12 in (1, 11) and min(t + d - start, duration) > 5200:
                    # Only the 4-3 suspension F5 over E2 is meant to rub.
                    assert start // BAR in (1, 33) and {note, key} == {40, 77}, e
            active.append(e)
            assert len(active) <= 6
        calls = [e for e in events if e[0] < 2 * BAR and e[1] == "whistle"]
        assert [e[2] for e in calls] == [72, 69, 69, 72, 74, 77, 76, 72]
        assert [round(e[0]/EIGHTH) for e in calls] == [1, 2, 4, 5, 6, 8, 11, 12]
        assert all(any(e[0] // (8 * BAR) == section for e in events) for section in range(6))
        if i >= 8:
            assert {e[1] for e in events if 32 * BAR <= e[0] < 34 * BAR} == {"whistle"}
            assert min(e[0] for e in events if e[0] >= 34 * BAR) >= 34 * BAR + EIGHTH - 360
    v = song["versions"]
    assert [n for n in v[2] if n[1] == "tuba"] == [n for n in v[3] if n[1] == "tuba"]
    assert any(n[:2] == [20 * BAR, "bassoon"] for n in v[3])
    for a, b in ((6, 7), (8, 9)):
        assert len(set(map(tuple, v[a])) ^ set(map(tuple, v[b]))) > 110


def midi(song, version_number):
    """Type 1 SMF. 24,000 ticks per quarter = exactly one 48 kHz frame per tick."""
    from io import BytesIO
    from mido import Message, MetaMessage, MidiFile, MidiTrack

    smf = MidiFile(type=1, ticks_per_beat=2 * EIGHTH)

    def track(name, messages):
        output = MidiTrack()
        smf.tracks.append(output)
        output.append(MetaMessage("track_name", name=name))
        cursor = 0
        for position, _, msg in sorted(messages, key=lambda x: (x[0], x[1])):
            output.append(msg.copy(time=position-cursor))
            cursor = position
        output.append(MetaMessage("end_of_track", time=FRAMES-cursor))

    conductor = [(0, 0, MetaMessage("time_signature", numerator=4, denominator=4)),
                 (0, 0, MetaMessage("key_signature", key="F")),
                 (0, 0, MetaMessage("set_tempo", tempo=500000))]
    for bar, label in enumerate(CHART):
        if bar % 8 == 0:
            conductor.append((bar * BAR, 1, MetaMessage("marker", text=SECTIONS[bar // 8])))
        conductor.append((bar * BAR, 2, MetaMessage("text", text=label)))
    track("Le Bal des voisins / " + NAMES[version_number], conductor)
    events = song["versions"][version_number]
    for ch, (instrument, program) in enumerate(PROGRAMS.items()):
        changes = [(0, 0, Message("program_change", channel=ch, program=program))]
        for start, inst, pitch_number, duration, velocity, art in events:
            if inst != instrument:
                continue
            changes.append((start, 2, Message("note_on", channel=ch, note=pitch_number, velocity=velocity)))
            changes.append((start+duration, 1, Message("note_off", channel=ch, note=pitch_number, velocity=0)))
        track(instrument, changes)

    raw = BytesIO()
    smf.save(file=raw)
    raw.seek(0)
    # Check the emitted MIDI, including staccato note-offs and exact loop duration.
    back = MidiFile(file=raw)
    assert len(back.tracks) == 8 and abs(back.length - 96) < 1e-8
    for part in back.tracks[1:]:
        seen, expected, cursor = [], [], 0
        for msg in part:
            cursor += msg.time
            if msg.type in ("note_on", "note_off"):
                seen.append((cursor, msg.note, msg.velocity))
        assert cursor == FRAMES
        for start, inst, n, duration, velocity, _ in events:
            if inst == part.name:
                expected.extend([(start, n, velocity), (start + duration, n, 0)])
        assert sorted(seen) == sorted(expected)
    return raw.getvalue()


def export(check=False, midi_dir=None):
    compiled = score()
    validate(compiled)
    metadata = {k: v for k, v in compiled.items() if k != "versions"}
    lines = [json.dumps(metadata, indent=2)[:-2] + ',', '  "versions": [']
    for i, arrangement in enumerate(compiled["versions"]):
        lines.append('    [')
        lines.append(',\n'.join('      ' + json.dumps(event) for event in arrangement))
        lines.append('    ]' + (',' if i+1 < len(NAMES) else ''))
    lines.append('  ]\n}\n')
    document = '\n'.join(lines).encode()
    assert json.loads(document) == compiled
    sessions = {label: midi(compiled, i) for i, label in enumerate(NAMES)}
    for filename, data in (("score.json", document), ("score.mid", sessions["P7A"])):
        path = HERE / filename
        if check:
            if data != path.read_bytes():
                raise ValueError(f"{path} differs from compose.py")
        else:
            path.write_bytes(data)
    if midi_dir:
        midi_dir.mkdir(exist_ok=True, parents=True)
        for label, payload in sessions.items():
            (midi_dir / f"{label}.mid").write_bytes(payload)
    print("Le Bal des voisins • 48 mesures × 96 000 trames • 10 MIDI vérifiés")
    print(", ".join(f"{n} {len(e)} notes" for n, e in zip(NAMES, compiled["versions"])))


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--check", action="store_true", help="Check JSON and MIDI without overwriting")
    cli.add_argument("--midi-dir", type=Path, help="Also write all ten MIDI sessions to a directory")
    args = cli.parse_args()
    export(args.check, args.midi_dir)
