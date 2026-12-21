package fr.corbetq.plaza

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.os.Build
import android.view.View
import kotlin.math.min

/** The scanner sees square, whole pixels even on high-density and themed screens. */
internal class QrView(context: Context, private val modules: Bitmap, private val limit: Int) : View(context) {
    private val destination = Rect()
    private val ink = Paint(0).apply { isFilterBitmap = false }

    init {
        if (Build.VERSION.SDK_INT >= 29) isForceDarkAllowed = false
        setBackgroundColor(Color.WHITE)
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val width = MeasureSpec.getSize(widthMeasureSpec)
        setMeasuredDimension(width, resolveSize(min(width, limit), heightMeasureSpec))
    }

    override fun onDraw(canvas: Canvas) {
        val available = min(width, height)
        val pitch = available / modules.width
        val edge = if (pitch > 0) pitch * modules.width else available
        val x = (width - edge) / 2
        val y = (height - edge) / 2
        destination.set(x, y, x + edge, y + edge)
        canvas.drawBitmap(modules, null, destination, ink)
    }

    companion object {
        // Only used for our own unmarked symbols with a four-module border.
        fun compact(source: Bitmap): Bitmap {
            if (source.width != source.height) return source
            val start = (0 until source.width / 2).firstOrNull {
                Color.red(source.getPixel(it, it)) < 128
            } ?: return source
            val cells = QrSymbol.gridSize(source.width, start) ?: return source
            return Bitmap.createScaledBitmap(source, cells, cells, false)
        }
    }
}
