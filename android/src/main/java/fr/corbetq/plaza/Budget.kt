package fr.corbetq.plaza

/** Power saver is optional. Thermal safety is independent of that choice. */
internal object Budget {
    fun limit(androidSaver: Boolean, hot: Boolean, followSaver: Boolean) =
        hot || (androidSaver && followSaver)

    fun interval(quality: Int, limited: Boolean, crowd: Boolean): Long = when {
        limited -> 125L
        quality <= 0 -> 100L
        crowd -> if (quality == 1) 67L else 56L
        else -> 66L
    }

    fun nextFrame(loading: Boolean, moving: Boolean, transition: Boolean,
                  duration: Double, loop: Boolean, elapsed: Float): Boolean =
        loading || moving || transition || (duration > 0 && (loop || elapsed < duration))
}
