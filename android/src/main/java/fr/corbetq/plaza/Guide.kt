package fr.corbetq.plaza

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.RectF
import android.util.Base64
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import org.json.JSONObject
import java.io.ByteArrayOutputStream

/** Vector PDF: text can be selected and the calibrated console grids remain
 * legible when a reader zooms in. All data comes from the Rust guide. */
internal object Guide {
    fun print(book: JSONObject): ByteArray {
        // The GL renderer supplies this once. A missing preview must not
        // invalidate an otherwise complete guide or trigger another render.
        val portrait = book.optString("portrait").takeIf { it.isNotBlank() }?.let {
            runCatching {
                val png = Base64.decode(it, Base64.DEFAULT)
                BitmapFactory.decodeByteArray(png, 0, png.size)
            }.getOrNull()
        }
        val pdf = PdfDocument()
        return try { render(book, pdf, portrait) } finally {
            pdf.close()
            portrait?.recycle()
        }
    }

    private fun render(book: JSONObject, pdf: PdfDocument, portrait: Bitmap?): ByteArray {
        val steps = book.getJSONArray("steps")
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        val ink = Color.rgb(53,30,51)
        val accent = Color.rgb(202,23,65)
        val paper = Color.rgb(255,246,247)
        for (page in 0 until 5) {
            val sheet = pdf.startPage(PdfDocument.PageInfo.Builder(595,842,page + 1).create())
            val c = sheet.canvas
            fun text(v: String,x: Float,y: Float,sz: Float,bold: Boolean=false,tint: Int=ink) {
                paint.typeface = if (bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
                paint.textSize = sz
                paint.color = tint
                c.drawText(v,x,y,paint)
            }
            text("MII PLAZA    /    GUIDE CONSOLE",32f,44f,12f,true,accent)
            text(book.getString("title"),32f,81f,27f,true)
            text(book.getString("path"),32f,107f,13f)
            for (slot in 0..1) {
                val n = 2*page + slot
                val step = steps.getJSONObject(n)
                val top = 136f + 322f * slot
                paint.color = paper
                c.drawRoundRect(27f,top,568f,top+304f,18f,18f,paint)
                text("${n+1}     ${step.getString("title")}",49f,top+40f,20f,true,accent)
                val rows = step.getJSONArray("rows")
                for (i in 0 until rows.length()) {
                    val y = top+80f+31f*i
                    val row = rows.getJSONArray(i)
                    text(row.getString(0),49f,y,12f)
                    text(row.getString(1),165f,y,12f,true)
                    if (row.length()>2) {
                        paint.color = Color.parseColor("#"+row.getString(2))
                        c.drawCircle(348f,y-4,9f,paint)
                    }
                }
                if (n == 0 && portrait != null) {
                    val scale = 169f / maxOf(portrait.width, portrait.height)
                    val w = portrait.width * scale
                    val h = portrait.height * scale
                    val cx = 462f
                    val cy = top + 138f
                    paint.color = Color.WHITE
                    c.drawRoundRect(cx - 89f, cy - 89f, cx + 89f, cy + 89f, 4f, 4f, paint)
                    val dest = RectF(cx - w / 2f, cy - h / 2f, cx + w / 2f, cy + h / 2f)
                    c.drawBitmap(portrait, null, dest, Paint(Paint.FILTER_BITMAP_FLAG))
                    text("Modèle de référence", 401f, top + 253f, 11f, true, accent)
                }
                val g = step.optJSONObject("grid") ?: continue
                val cols = g.getInt("cols")
                val pitch = minOf(30f,173f/cols)
                for (i in 0 until g.getInt("count")) {
                    val x = 462f+pitch*((i%cols)-(cols-1)/2f)
                    val y = top+159f+pitch*((i/cols)-(g.getInt("rows")-1)/2f)
                    paint.color = if (g.getInt("at")==i) accent else Color.rgb(230,213,218)
                    val half = pitch*0.43f
                    c.drawRoundRect(x-half,y-half,x+half,y+half,4f,4f,paint)
                }
            }
            text(if(page==4) "Termine puis confirme l’enregistrement sur la console."
                else "Choisis le modèle avant de le régler. Les lignes se comptent depuis le haut.",32f,813f,11f)
            text("${page+1}   /   5",524f,813f,11f,true,accent)
            pdf.finishPage(sheet)
        }
        return ByteArrayOutputStream().use { out -> pdf.writeTo(out); out.toByteArray() }
    }
}
