package fr.corbetq.plaza

import org.junit.Assert.*
import org.junit.Test

class FilmSoundTest {
    @Test fun envelopeFollowsFramesAndReleasesInSilence() {
        val stride = 2 * FilmSound.RATE / 15
        val data = ByteArray(stride * 3 + 2)
        for (i in stride until 2 * stride step 2) data[i + 1] = -128
        assertArrayEquals(intArrayOf(0, 100, 55, 30), FilmSound.peaks(data))
        assertEquals(180, FilmSound.peaks(ByteArray(FilmSound.MAX_BYTES)).size)
    }

    @Test fun volumeClipsWithoutWrappingAndKeepsOriginal() {
        val raw = byteArrayOf(0, -128, -1, 127, 2, 0)
        val clipped = FilmSound.trim(raw, 9, 150)
        assertArrayEquals(byteArrayOf(0, -128, -1, 127, 3, 0), clipped)
        assertArrayEquals(ByteArray(6), FilmSound.trim(raw, 9, 0))
        assertArrayEquals(byteArrayOf(0, -64, -1, 63, 1, 0), FilmSound.trim(raw, 9, 50))
        assertArrayEquals(byteArrayOf(0, -128, -1, 127, 2, 0), raw)
    }

    @Test fun theEditorAndShortFilmsKeepTheirOwnLengths() {
        val samples = ByteArray(FilmSound.MAX_BYTES)
        for (length in 1..12) {
            val result = FilmSound.trim(samples, length, 100)
            assertEquals(length * 44100 * 2, result.size)
            assertEquals(length * 15, FilmSound.peaks(result).size)
        }
        assertEquals(12 * 44100 * 2, FilmSound.trim(samples, 999, 100).size)
        assertTrue(runCatching { FilmSound.peaks(ByteArray(3)) }.isFailure)
        assertTrue(runCatching { FilmSound.trim(ByteArray(FilmSound.MAX_BYTES+2), 9, 100) }.isFailure)
    }
}
