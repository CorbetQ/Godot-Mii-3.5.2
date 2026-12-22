package fr.corbetq.plaza

/** Focus belongs to the foreground transport. A movie recording has its own gain. */
internal class MusicRouting {
    enum class Source { OFF, HOME, PERSONAL, SCORE, FILM }
    data class Route(
        val source: Source, val audible: Boolean, val request: Boolean, val renew: Boolean,
        val reduced: Boolean
    )

    var requested = false
        private set
    var granted = false
        private set

    fun focus(gained: Boolean) { granted = requested && gained }

    // The switches choose when a score starts automatically. The listening
    // room can audition the same stems without changing either preference.
    fun scoreMode(
        share: Int, layer: Int, shareEnabled: Boolean, editorEnabled: Boolean, preview: Boolean
    ): Int = when {
        share in 1..3 && (preview || shareEnabled) -> share
        layer in 1..9 && (preview || editorEnabled) -> 10 + layer
        else -> 0
    }

    fun select(
        active: Boolean, level: Float, adaptive: Boolean, personal: Boolean,
        monitoring: Boolean, explicit: Boolean = false, homeReduced: Boolean = false,
        preview: Boolean = false
    ): Route {
        val source = when {
            monitoring -> Source.FILM
            level <= 0f -> Source.OFF
            adaptive -> Source.SCORE
            personal && !preview -> Source.PERSONAL
            else -> Source.HOME
        }
        val need = active && source != Source.OFF
        val renew = explicit && need && requested && !granted
        val request = need != requested || renew
        requested = need
        if (request) granted = false
        return Route(source, active && (!requested || granted), request, renew,
            source == Source.HOME && homeReduced)
    }
}
