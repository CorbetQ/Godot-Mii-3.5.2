package fr.corbetq.plaza

// BitmapFactory treats an unset sample size (zero) as one during decoding.
// Calculate it independently of the platform default before dividing.
internal fun imageSample(width: Int, height: Int, limit: Int): Int {
    require(width > 0 && height > 0 && limit > 0)
    val side = maxOf(width, height)
    var sample = 1
    while ((side - 1) / sample >= limit) sample *= 2
    return sample
}
