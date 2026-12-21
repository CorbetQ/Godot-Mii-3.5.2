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

/** One sampler for a running scene. An outlier (shader compilation, cold atlas,
 * waking up) cannot resize the surface. Called only on the EGL thread. */
internal class FrameBudget(val fps:Int, val adaptive:Boolean) {
    val gestureInterval = (1000L + fps - 1) / fps
    @Volatile var percent = 100
        private set
    private var window=0L
    private var busy=0L
    private var pressure=0
    fun sample(cost:Long, period:Long):Boolean {
        if(!adaptive || period<=0L) return false
        busy += cost.coerceIn(0L, period*2)
        window += period
        if(window < 1000L) return false
        pressure = when {
            busy*10 > window*9 -> pressure.coerceAtLeast(0)+1
            busy*10 < window*5 -> pressure.coerceAtMost(0)-1
            else -> 0
        }
        busy=0
        window=0
        val prev=percent
        if(pressure>=2 || pressure<=-5) {
            percent = (percent + if(pressure>0) -12 else 6).coerceIn(64,100)
            pressure=0
        }
        return prev!=percent
    }
}
