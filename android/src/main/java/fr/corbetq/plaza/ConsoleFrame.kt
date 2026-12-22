package fr.corbetq.plaza

import android.app.AlertDialog
import android.content.Context
import android.graphics.*
import android.util.Base64
import android.view.MotionEvent
import android.view.View
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.*

/** One decoded screenshot for both the correction grid and the crop dialog.
 * Drags invalidate only this view. The Rust reducer receives a single edit
 * when the user confirms, never an intermediate frame or an Android back. */
internal class ConsoleFrame private constructor(
    context: Context,
    private val photo: Bitmap,
    private val cols: Int,
    private val rows: Int,
    private val candidate: Int,
    private val area: RectF,
    private val accent: Int,
    private val editing: Boolean,
    private val send: (String, String) -> Unit
) : View(context) {

    constructor(context: Context, data: JSONObject, accent: Int, send: (String, String) -> Unit) :
        this(context, decode(data), data.getInt("cols"), data.getInt("rows"),
            data.optInt("candidate", -1), bounds(data.getJSONArray("crop")), accent, false, send)

    companion object {
        private fun decode(data: JSONObject): Bitmap {
            val bytes = Base64.decode(data.getString("base64"), Base64.NO_WRAP)
            return checkNotNull(BitmapFactory.decodeByteArray(bytes, 0, bytes.size))
        }

        private fun bounds(rect: JSONArray): RectF {
            val x = rect.getDouble(0).toFloat()
            val y = rect.getDouble(1).toFloat()
            return RectF(x, y, x + rect.getDouble(2).toFloat(), y + rect.getDouble(3).toFloat())
        }
    }

    private val density = resources.displayMetrics.density
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    private val pixels = if (editing) Rect(0, 0, photo.width, photo.height) else Rect(
        (area.left * photo.width).roundToInt(), (area.top * photo.height).roundToInt(),
        (area.right * photo.width).roundToInt(), (area.bottom * photo.height).roundToInt()
    )
    private val image = RectF()
    private val frame = RectF()
    private val start = RectF()
    private var x0 = 0f
    private var y0 = 0f
    private var grip = -1
    private var dialog: AlertDialog? = null

    init {
        contentDescription = when {
            editing -> "Glisse les coins pour ajuster le cadre ou son centre pour le déplacer."
            cols == 1 -> "Portrait importé. Recadrer."
            else -> "Grille de la console, $rows lignes et $cols colonnes. Touche une case pour la sélectionner."
        }
        if (!editing) {
            isClickable = true
            isFocusable = true
        }
    }

    fun openCrop() {
        if (editing || dialog != null) return
        val editor = ConsoleFrame(context, photo, cols, rows, -1, RectF(area), accent, true, send)
        val popup = AlertDialog.Builder(context)
            .setTitle(if (cols == 1) "Centre le portrait" else "Aligne les cases")
            .setMessage("Glisse les coins ou déplace le cadre.")
            .setView(editor)
            .setPositiveButton("Analyser") { _, _ ->
                val r = editor.area
                val rect = JSONArray(listOf(r.left, r.top, r.width(), r.height()))
                send("share.screen.crop", rect.toString())
            }
            .setNegativeButton("Annuler", null)
            .setNeutralButton("Image entière", null)
            .setOnDismissListener { dialog = null }
            .show()
        PixelTheme.current(context)?.dialog(popup)
        popup.getButton(AlertDialog.BUTTON_NEUTRAL).setOnClickListener {
            editor.area.set(0f, 0f, 1f, 1f)
            editor.invalidate()
        }
        dialog = popup
    }

    override fun onDetachedFromWindow() {
        dialog?.dismiss()
        super.onDetachedFromWindow()
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val width = resolveSize(resources.displayMetrics.widthPixels, widthMeasureSpec)
        val inset = if (editing) density * 28 else 0f
        val ideal = (width - inset) * pixels.height() / pixels.width() + inset
        val limit = if (editing) resources.displayMetrics.heightPixels * 0.51f else 314 * density
        setMeasuredDimension(width, resolveSize(min(ideal, limit).roundToInt(), heightMeasureSpec))
    }

    override fun onDraw(canvas: Canvas) {
        val pad = if (editing) density * 14 else 2 * density
        val k = min((width - 2*pad) / pixels.width(), (height - 2*pad) / pixels.height())
        if (k <= 0f) return
        image.set(0f, 0f, k * pixels.width(), k * pixels.height())
        image.offset((width - image.width()) / 2, (height - image.height()) / 2)
        paint.color = Color.WHITE
        paint.style = Paint.Style.FILL
        canvas.drawBitmap(photo, pixels, image, paint)
        if (!editing && cols == 1) return
        frame.set(image)
        if (editing) {
            frame.set(
                image.left + area.left * image.width(), image.top + area.top * image.height(),
                image.left + area.right * image.width(), image.top + area.bottom * image.height()
            )
            paint.color = 0x7f000000
            canvas.drawRect(image.left, image.top, image.right, frame.top, paint)
            canvas.drawRect(image.left, frame.bottom, image.right, image.bottom, paint)
            canvas.drawRect(image.left, frame.top, frame.left, frame.bottom, paint)
            canvas.drawRect(frame.right, frame.top, image.right, frame.bottom, paint)
        }
        val w = frame.width() / cols
        val h = frame.height() / rows
        paint.style = Paint.Style.STROKE
        for (highlight in listOf(false, true)) {
            paint.color = if (highlight) Color.WHITE else 0x7f000000
            paint.strokeWidth = density * if (highlight) 1f else 2f
            for (i in 0..cols) {
                val x = frame.left + i * w
                canvas.drawLine(x, frame.top, x, frame.bottom, paint)
            }
            for (i in 0..rows) {
                val y = frame.top + i * h
                canvas.drawLine(frame.left, y, frame.right, y, paint)
            }
        }
        paint.color = accent
        paint.strokeWidth = density * 3
        if (candidate in 0 until cols*rows) {
            val x = frame.left + (candidate % cols) * w
            val y = frame.top + (candidate / cols) * h
            canvas.drawRect(x, y, x+w, y+h, paint)
        }
        if (editing) {
            paint.style = Paint.Style.FILL
            for (i in 0..3) {
                val x = if (i % 2 == 0) frame.left else frame.right
                val y = if (i < 2) frame.top else frame.bottom
                paint.color = Color.WHITE
                canvas.drawCircle(x,y,10*density,paint)
                paint.color = accent
                canvas.drawCircle(x,y,8*density,paint)
            }
        }
    }

    override fun performClick(): Boolean {
        super.performClick()
        if (!editing) openCrop()
        return true
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        val x = event.x
        val y = event.y
        if (!editing) {
            if (event.actionMasked == MotionEvent.ACTION_UP && image.contains(x,y)) {
                if (cols == 1) return performClick()
                val col = ((x - image.left) * cols / image.width()).toInt().coerceIn(0, cols-1)
                val row = ((y - image.top) * rows / image.height()).toInt().coerceIn(0, rows-1)
                send("share.screen.cell", (row * cols + col).toString())
            }
            return true
        }
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                x0 = x
                y0 = y
                start.set(area)
                grip = if (frame.contains(x,y)) 4 else -1
                var distance = 28*density
                for (i in 0..3) {
                    val dx = x - if (i % 2 == 0) frame.left else frame.right
                    val dy = y - if (i < 2) frame.top else frame.bottom
                    val d = hypot(dx, dy)
                    if (d < distance) { grip = i; distance = d }
                }
                if (grip < 0) return false
                parent.requestDisallowInterceptTouchEvent(true)
            }
            MotionEvent.ACTION_MOVE -> if (grip >= 0) {
                val dx = (x - x0) / image.width()
                val dy = (y - y0) / image.height()
                if (grip == 4) {
                    area.set(start)
                    area.offset(dx.coerceIn(-start.left, 1 - start.right), dy.coerceIn(-start.top, 1 - start.bottom))
                } else {
                    val w = min(start.width(), max(8f/photo.width, 0.06f))
                    val h = min(start.height(), max(8f/photo.height, 0.06f))
                    if (grip % 2 == 0) area.left = (start.left + dx).coerceIn(0f, start.right - w)
                    else area.right = (start.right + dx).coerceIn(start.left + w, 1f)
                    if (grip < 2) area.top = (start.top + dy).coerceIn(0f, start.bottom - h)
                    else area.bottom = (start.bottom + dy).coerceIn(start.top + h, 1f)
                }
                invalidate()
            }
            MotionEvent.ACTION_CANCEL, MotionEvent.ACTION_UP -> {
                if (event.actionMasked == MotionEvent.ACTION_CANCEL) { area.set(start); invalidate() }
                parent.requestDisallowInterceptTouchEvent(false)
                grip = -1
            }
        }
        return true
    }
}
