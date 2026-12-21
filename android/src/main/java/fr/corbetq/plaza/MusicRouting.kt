package fr.corbetq.plaza

/** Focus belongs to the foreground transport. A movie recording has its own gain. */
internal class MusicRouting {
    enum class Source { OFF, HOME, PERSONAL, SCORE, FILM }
    data class Route(
        val source: Source, val audible: Boolean, val request: Boolean, val renew: Boolean
    )

    var requested = false
        private set
    var granted = false
        private set

    fun focus(gained: Boolean) { granted = requested && gained }

    fun select(
        active: Boolean, level: Float, adaptive: Boolean, personal: Boolean,
        monitoring: Boolean, explicit: Boolean = false
    ): Route {
        val source = when {
            monitoring -> Source.FILM
            level <= 0f -> Source.OFF
            adaptive -> Source.SCORE
            personal -> Source.PERSONAL
            else -> Source.HOME
        }
        val need = active && source != Source.OFF
        val renew = explicit && need && requested && !granted
        val request = need != requested || renew
        requested = need
        if (request) granted = false
        return Route(source, active && (!requested || granted), request, renew)
    }
}

/** Short native loop. Decoding can finish after a pause or a source switch. */
internal class HomeVoice(
    private val start: (Float) -> Int,
    private val stop: (Int) -> Unit,
    private val gain: (Int, Float) -> Unit
) {
    private var ready = false
    private var failed = false
    private var stream = 0
    private var volume = 0f

    fun loaded(ok: Boolean) {
        ready = ok
        failed = !ok
    }

    /** Returns false only if a requested loop needs the generated fallback. */
    fun select(level: Float, restart: Boolean = false): Boolean {
        if (stream != 0 && (level <= 0f || restart)) {
            stop(stream)
            stream = 0
        }
        if (level <= 0f) return true
        if (failed) return false
        if (!ready) return true
        if (stream == 0) {
            stream = start(level)
            if (stream == 0) {
                failed = true
                return false
            }
        } else if (volume != level) gain(stream, level)
        volume = level
        return true
    }
}
