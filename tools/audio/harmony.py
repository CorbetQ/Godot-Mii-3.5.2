"""Score regression checks before audio rendering. No sampler or cache needed."""

from collections import defaultdict
from pathlib import Path
import json

# Concert pitch classes. The fifth and ninth are optional in a dominant 13th.
# The bass of the slash chord is checked separately.
CHORDS = {
    "Dmaj9": {2, 6, 9, 1, 4},
    "Bm9": {11, 2, 6, 9, 1},
    "Em9": {4, 7, 11, 2, 6},
    "A13": {9, 1, 4, 7, 11, 6},
    "F#m7": {6, 9, 1, 4},
    "B7": {11, 3, 6, 9},
    "A7sus4": {9, 2, 4, 7},
    "A7": {9, 1, 4, 7},
    "D69": {2, 6, 9, 11, 4},
    "Am7": {9, 0, 4, 7},
    "D9": {2, 6, 9, 0, 4},
    "Gmaj9": {7, 11, 2, 6, 9},
    "Gm6": {7, 10, 2, 4},
    "Dmaj9/F#": {2, 6, 9, 1, 4},
    "F#7": {6, 10, 1, 4},
    "Bm7": {11, 2, 6, 9},
    "E9": {4, 8, 11, 2, 6},
    "Em7": {4, 7, 11, 2},
    "Gmaj7": {7, 11, 2, 6},
}
ROOTS = {"D": 2, "B": 11, "E": 4, "A": 9, "F#": 6, "G": 7}


def check(score):
    tracks = score["tracks"]
    chart = score["chords"]
    assert score["tempo"] == [128, 96] and len(chart) == 32
    assert {e["id"] for e in tracks["bass"]} == {"bass"}
    assert {e["id"] for e in tracks["drums"]} <= {
        "kick", "HandClap", "EggShaker", "Claves", "Bongos", "CajonFlamenco"
    }
    for bar in range(32):
        strums = {e["beat"] for e in tracks["nylon"] if e["beat"] // 4 == bar}
        assert 2 <= len(strums) <= 3, (bar + 1, strums)
        for sound, beats in (("kick", [0, 1.5]), ("HandClap", [2])):
            hits = [
                e["beat"] % 4 for e in tracks["drums"]
                if e["beat"] // 4 == bar and e["id"] == sound
            ]
            assert hits == beats, (bar + 1, sound, hits)

    for reading, bpm in enumerate(score["tempo"]):
        pitches = defaultdict(set)
        bass = {}
        lead = {}
        sounding = []
        for track, events in tracks.items():
            if reading and track == "drums":
                continue
            for event in events:
                e = (event | event.get("reading", {})) if reading else event
                beat, pitch = e["beat"], e["note"]
                grid = 4 if e["id"] == "EggShaker" else 2
                assert 0 <= beat < 128 and beat * grid == int(beat * grid), e
                assert pitch == event["note"], e
                assert track == "nylon" or beat == event["beat"], e
                if track == "drums":
                    continue
                assert e["id"] not in ("strings", "bow"), e
                strum = e.get("strum_ms", 0)
                if strum:
                    assert not reading and track == "nylon" and 8 <= strum <= 18, e
                onset = beat + strum * bpm / 60000
                stop = onset + e["duration_beats"]
                bar = int(beat // 4)
                cells = chart[bar].split(",")
                span = 4 // len(cells)
                cell = int(beat % 4 // span)
                start = 4 * bar + cell * span
                chord = cells[cell]
                # Leave the release a little time before the harmony changes.
                assert start <= onset < stop <= start + span - 0.15, (bpm, bar + 1, e)
                sounding.append((onset, stop, pitch, track))
                pitches[start, chord].add(pitch % 12)
                if track == "bass":
                    bass[beat] = pitch
                    assert not reading or not e["slide"], e
                if track in ("question", "answer"):
                    assert beat not in lead, e
                    lead[beat] = pitch

        assert len(pitches) == sum(len(cell.split(",")) for cell in chart)
        for (start, chord), heard in pitches.items():
            root = chord.split("/")[-1]
            assert bass[start] % 12 == next(v for k, v in ROOTS.items() if root.startswith(k))
            required = CHORDS[chord]
            allowed = required
            if chord == "A13":
                required = required - {4, 11}
            if chord == "B7" and start in (20, 116):
                # The passing ninth must resolve D#5 -> C#5 -> B4 in the answer.
                assert [lead[start + i] for i in (0, 2.5, 3)] == [75, 73, 71]
                allowed = allowed | {1}
            assert required <= heard <= allowed, (bpm, start, chord, heard)

        # A unison, a semitone or a minor ninth between sounding parts would
        # mask the tune. Check actual gates, including the staggered strings.
        active = []
        for note in sorted(sounding):
            onset, _, pitch, track = note
            active = [old for old in active if old[1] > onset]
            for old in active:
                assert old[2] != pitch and abs(old[2] - pitch) % 12 != 1, (old, note)
                assert track != "bass" or old[3] != "bass", (old, note)
            active.append(note)
        for start in (0, 96):
            seed = [start + b for b in (0, 1.5, 3, 4, 6.5, 7)]
            for line in (bass, lead):
                assert sorted(b for b in line if start <= b < start + 8) == seed
            assert [bass[b] for b in seed] == [38, 45, 42, 35, 37, 38]
            assert [lead[b] for b in seed] == [66, 69, 76, 74, 73, 71]
        print(bpm, "BPM:", len(sounding), "pitched notes,", len(pitches), "chord cells OK")


if __name__ == "__main__":
    check(json.loads(Path(__file__).with_name("score.json").read_text()))
