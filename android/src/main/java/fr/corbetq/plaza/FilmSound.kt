package fr.corbetq.plaza

import java.util.Base64
import kotlin.math.max
import kotlin.math.roundToInt
import kotlin.math.sqrt
import org.json.JSONArray
import org.json.JSONObject

/**
 * One user-selected recording in RAM. The Rust session receives only its
 * transient handle and 15 envelope samples per second. No library entry,
 * QR, photo, GIF, or animated pose ever contains a reference to the PCM.
 */
internal class FilmSound {
    private data class Take(val id: Int, val samples: ByteArray)
    @Volatile private var current: Take? = null
    private var serial = 0

    @Synchronized fun clear() { current = null }

    /** Called on the import worker, never on a GL, UI, or audio thread. */
    @Synchronized fun importPcm(encoded: String, voice: Boolean): String {
        if (encoded.isEmpty() || encoded.length > MAX_BYTES / 3 * 4) return ""
        val data = runCatching { Base64.getDecoder().decode(encoded) }.getOrNull() ?: return ""
        if (data.size !in 2..MAX_BYTES || data.size % 2 != 0) return ""
        val levels = JSONArray()
        peaks(data).forEach { levels.put(it) }
        val id = ++serial
        current = Take(id, data)
        return JSONObject().put("source", id).put("voice", voice)
            .put("samples", data.size / 2).put("levels", levels).toString()
    }

    /** Monitor and AAC encoder always use the same trimming and gain rules. */
    fun pcm(metadata: JSONObject): ByteArray {
        val take = current ?: return ByteArray(0)
        if (metadata.optInt("source") != take.id) return ByteArray(0)
        return trim(take.samples, metadata.optInt("duration", 9), metadata.optInt("gain", 100))
    }

    companion object {
        const val RATE = 44100
        const val FPS = 15
        const val MAX_BYTES = RATE * 2 * 12

        private fun sample(data: ByteArray, offset: Int) =
            (data[offset].toInt() and 255) or (data[offset + 1].toInt() shl 8)

        fun trim(data: ByteArray, duration: Int, gain: Int): ByteArray {
            require(data.size in 2..MAX_BYTES && data.size % 2 == 0)
            val limit = minOf(data.size, duration.coerceIn(1, 12) * RATE * 2)
            val volume = gain.coerceIn(0, 150)
            if (volume == 100) return if (data.size == limit) data else data.copyOf(limit)
            val result = ByteArray(limit)
            if (volume > 0) for (i in 0 until limit step 2) {
                val value = (sample(data, i) * volume / 100).coerceIn(-32768, 32767)
                result[i] = value.toByte()
                result[i + 1] = (value shr 8).toByte()
            }
            return result
        }

        /** RMS with fast attack and short release. Keep a final partial window. */
        fun peaks(data: ByteArray): IntArray {
            require(data.size in 2..MAX_BYTES && data.size % 2 == 0)
            val stride = RATE * 2 / FPS
            var previous = 0.0
            return IntArray((data.size + stride - 1) / stride) { frame ->
                val first = frame * stride
                val end = minOf(data.size, first + stride)
                var power = 0L
                for (i in first until end step 2) {
                    val x = sample(data, i)
                    power += x * x
                }
                val rms = sqrt(power.toDouble() * 2 / (end - first)) / 32768
                previous = max((rms * 6).coerceAtMost(1.0), previous * .55)
                (previous * 100).roundToInt()
            }
        }
    }
}
