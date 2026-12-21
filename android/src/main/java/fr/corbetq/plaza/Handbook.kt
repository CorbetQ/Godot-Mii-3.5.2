package fr.corbetq.plaza

import android.app.Activity
import android.content.Context
import android.graphics.*
import android.graphics.pdf.PdfDocument
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import android.util.Base64
import android.widget.Toast
import org.json.JSONObject
import java.io.ByteArrayOutputStream

/** Reuse the native reader's text and bundled screenshots, even offline.
 * Page data comes only from the compiled Rust catalogue, never from a saved Mii. */
internal object Handbook {
    private const val WIDTH = 595
    private const val HEIGHT = 842
    private val accent = 0xffc41048.toInt()
    private val ink = 0xff302134.toInt()
    private val muted = 0xff715e73.toInt()
    private val blush = 0xffffe7ed.toInt()

    private fun asset(context: Context, folder: String, key: String, sample: Int): Bitmap {
        require(key.matches(Regex("[a-zA-Z0-9-]{1,30}")))
        val options = BitmapFactory.Options().apply { inSampleSize = sample }
        return context.assets.open("art/$folder/$key.png").use {
            requireNotNull(BitmapFactory.decodeStream(it, null, options))
        }
    }

    fun illustration(context: Context, key: String, forPrint: Boolean = false): Bitmap =
        asset(context, "book", key, if (forPrint) 2 else 1)

    fun export(activity: Activity, plaza: Plaza, payload: String) {
        try {
            val data = JSONObject(payload)
            val pages = data.getJSONArray("pages")
            require(pages.length() in 1..16)
            val regular = Typeface.createFromAsset(activity.assets, "art/Regular.ttf")
            val bold = Typeface.createFromAsset(activity.assets, "art/Bold.ttf")
            val output = ByteArrayOutputStream()
            val pdf = PdfDocument()
            try {
                for (i in 0 until pages.length()) {
                    if (activity.isDestroyed || activity.isFinishing) return
                    val page = pdf.startPage(PdfDocument.PageInfo.Builder(WIDTH, HEIGHT, i + 1).create())
                    try {
                        draw(activity, page.canvas, data.getString("title"), pages.getJSONObject(i),
                            i + 1, pages.length(), regular, bold)
                    } finally {
                        pdf.finishPage(page)
                    }
                }
                pdf.writeTo(output)
            } finally {
                pdf.close()
            }
            val label = if (data.optBoolean("technical")) "Technique" else "Manuel"
            plaza.deliver("MiiPlaza-$label.pdf", "application/pdf",
                Base64.encodeToString(output.toByteArray(), Base64.NO_WRAP), "save")
        } catch (_: Exception) {
            activity.runOnUiThread {
                if (!activity.isDestroyed) Toast.makeText(activity,
                    "Impossible de préparer le manuel PDF.", Toast.LENGTH_LONG).show()
            }
        }
    }

    private fun draw(context: Context, canvas: Canvas, book: String, page: JSONObject,
                     index: Int, total: Int, regular: Typeface, bold: Typeface) {
        val paint = TextPaint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        fun rect(x: Int, y: Int, right: Int, bottom: Int, radius: Float, color: Int) {
            paint.color = color
            canvas.drawRoundRect(x.toFloat(), y.toFloat(), right.toFloat(), bottom.toFloat(), radius, radius, paint)
        }
        fun text(value: String, x: Int, y: Int, size: Float, color: Int = ink, face: Typeface = bold) {
            paint.typeface = face
            paint.textSize = size
            paint.color = color
            canvas.drawText(value, x.toFloat(), y.toFloat(), paint)
        }
        fun paragraph(value: String, x: Int, y: Int, width: Int, height: Int) {
            paint.typeface = regular
            paint.color = ink
            paint.textSize = 14f
            fun layout() = StaticLayout.Builder.obtain(value, 0, value.length, paint, width)
                .setAlignment(Layout.Alignment.ALIGN_NORMAL).setIncludePad(false)
                .setLineSpacing(1.5f, 1f).build()
            var lines = layout()
            while (lines.height > height && paint.textSize > 9f) {
                paint.textSize -= .5f
                lines = layout()
            }
            canvas.save()
            canvas.translate(x.toFloat(), y.toFloat())
            lines.draw(canvas)
            canvas.restore()
        }
        canvas.drawColor(0xfffff9f8.toInt())
        rect(0, 0, WIDTH, 66, 0f, accent)
        text("Mii Plaza", 32, 43, 26f, Color.WHITE)
        text(book, 253, 41, 16f, Color.WHITE)
        text("$index / $total", 514, 41, 14f, Color.WHITE)
        text(page.getString("title"), 32, 123, 26f)
        rect(30, 152, 565, 627, 22f, Color.WHITE)
        val figure = page.getString("figure")
        val bitmap = if (figure.isNotEmpty()) illustration(context, figure, true)
            else asset(context, "rouge", page.getString("icon"), 1)
        try {
            val scale = minOf(182f / bitmap.width, 420f / bitmap.height, 1f)
            val w = bitmap.width * scale
            val h = bitmap.height * scale
            if (figure.isEmpty()) {
                rect(62, 324, 196, 458, 38f, blush)
                paint.colorFilter = PorterDuffColorFilter(accent, PorterDuff.Mode.SRC_IN)
            }
            paint.alpha = 255
            canvas.drawBitmap(bitmap, null, RectF(129 - w/2, 391 - h/2, 129 + w/2, 391 + h/2), paint)
            paint.colorFilter = null
        } finally {
            bitmap.recycle()
        }
        val steps = page.getJSONArray("steps")
        for (i in 0..2) {
            val step = steps.getJSONArray(i)
            val y = 193 + 145 * i
            rect(232, y - 20, 258, y + 6, 13f, accent)
            text((i+1).toString(), 241, y - 2, 14f, Color.WHITE)
            text(step.getString(0), 267, y - 2, 16f)
            paragraph(step.getString(1), 232, y + 16, 309, 106)
        }
        rect(30, 652, 565, 768, 20f, blush)
        text("À retenir", 50, 684, 16f, accent)
        paragraph(page.getString("tip"), 50, 699, 496, 58)
        text("Mii Plaza    •    Android", 32, 808, 12f, muted)
        text("Guides hors ligne", 457, 808, 12f, muted)
    }
}
