package fr.corbetq.plaza

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ValueAnimator
import android.graphics.*
import android.util.Base64
import android.view.View
import android.view.animation.LinearInterpolator
import org.json.JSONObject
import kotlin.math.*

/** A single short overlay on the existing GL stage. Waiting for inference
 * holds the last pose with no clock. Page controls stay usable throughout. */
internal class Arrival(private val actor: View) : View(actor.context) {
    private val ink = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    private val rect = RectF()
    private var palette: ConsoleSkin?=null
    private val colors = intArrayOf(0xffffb721.toInt(),0xffef3d56.toInt(),0xff09c7c1.toInt(),0xff9375ff.toInt())
    private var clock: ValueAnimator? = null
    private var photo: Bitmap? = null
    private var route = ""
    private var result = ""
    private var t = 0f
    private var qr = false

    init {
        visibility = GONE
        contentDescription = "Passer l’animation"
        setOnClickListener { clear() }
    }

    fun show(page: JSONObject) {
        palette = ConsoleSkin.find(page.optJSONObject("settings")?.optString("style").orEmpty(),page.optBoolean("dark"))?.takeIf{it.pixel}
        ink.isAntiAlias=palette==null
        val event = page.remove("arrival") as? JSONObject
        val next = page.optString("route")
        if (next != route) clear()
        if (!page.has("scene") || page.optJSONObject("settings")?.optBoolean("motion",true) == false ||
            !ValueAnimator.areAnimatorsEnabled()) return clear()
        val kind = event?.optString("kind") ?: return
        if (kind == "face_busy" || kind == "qr") {
            clear()
            route = next
            qr = kind == "qr"
            photo = runCatching {
                if (qr) context.assets.open("art/rouge/qr.png").use { BitmapFactory.decodeStream(it) }
                else Base64.decode(event.getString("photo"),Base64.NO_WRAP)
                    .let { BitmapFactory.decodeByteArray(it,0,it.size) }
            }.getOrNull()
            visibility = VISIBLE
            animatePart(0f, if (qr) 1.24f else 1.34f)
        } else if (kind == "face_cancel") clear()
        else if (route == next && !qr && kind in listOf("face_ready","face_error")) {
            result = kind
            if (clock == null) animatePart(1.34f, 2.03f)
        }
    }

    private fun clear() {
        clock?.removeAllListeners()
        clock?.cancel()
        clock = null
        if (route.isNotEmpty()) {
            actor.scaleX = 1f
            actor.scaleY = 1f
            actor.translationY = 0f
            actor.translationX = 0f
        }
        route = ""
        result = ""
        photo = null
        visibility = GONE
    }

    override fun onDetachedFromWindow() {
        clear()
        super.onDetachedFromWindow()
    }

    private fun animatePart(from: Float, to: Float) {
        val a = ValueAnimator.ofFloat(from,to)
        clock = a
        a.duration = ((to-from)*1000).roundToLong()
        a.interpolator = LinearInterpolator()
        a.addUpdateListener {
            t = it.animatedValue as Float
            val h = height.toFloat()
            val pop = smooth(.18f,.76f)
            val p = progress(.16f,.92f)
            val jump = 4*p*(1-p)
            val wobble = if (qr) 0f else sin(t*23f)*smooth(.35f,.7f)*(1-smooth(1.3f,1.55f))
            actor.scaleX = if (qr) pop*(1-.18f*jump) else 1f
            actor.scaleY = actor.scaleX
            actor.translationX = wobble*h*.034f
            actor.translationY = if (qr) h*(.25f*(1-pop)-.14f*jump) else h*.02f*abs(wobble)
            invalidate()
        }
        a.addListener(object: AnimatorListenerAdapter() {
            override fun onAnimationEnd(animation: Animator) {
                clock = null
                if (qr || from > 0) clear()
                else if (result.isNotEmpty()) animatePart(to,2.03f)
            }
        })
        a.start()
    }

    private fun progress(a: Float,b: Float) = ((t-a)/(b-a)).coerceIn(0f,1f)
    private fun smooth(a: Float,b: Float): Float {
        val u = progress(a,b)
        return u*u*(3-2*u)
    }

    override fun onDraw(canvas: Canvas) {
        val size = min(height,width).toFloat()
        canvas.translate(width*.5f, height*.46f)
        val failed = result == "face_error"
        val release = smooth(1.34f,1.94f)
        val side = size * if (qr) .37f*(1-smooth(.2f,.58f)) else .77f*(1-release*.35f)
        canvas.save()
        if (qr) canvas.translate(0f,size*(.21f+.23f*smooth(.17f,.58f)))
        else {
            val land = progress(0f,.43f)
            val shake = sin(t*23f)*smooth(.4f,.55f)*(1-release)
            val y = if (failed) release*release*1.35f else -release*1.45f
            canvas.translate(shake*size*.03f,size*(land*land-1+y))
            canvas.rotate(shake*6f+release*(if (failed) -22f else 57f))
        }
        if (side > 1f) {
            val r = side*.5f
            rect.set(-r,-r,r,r)
            val corner=if(palette==null)side*.1f else 0f
            ink.color = palette?.edge ?: 0xff31476c.toInt()
            canvas.drawRoundRect(-r,-r,r,r+side*.07f,corner,corner,ink)
            ink.color = palette?.card ?: if (qr) 0xff172d49.toInt() else Color.WHITE
            canvas.drawRoundRect(rect,corner,corner,ink)
            rect.inset(side*.07f,side*.07f)
            photo?.let { canvas.drawBitmap(it,null,rect,ink) }
            if (qr) {
                ink.color = palette?.accent ?: 0xff00c8b3.toInt()
                val y = rect.top+rect.height()*smooth(0f,.37f)
                canvas.drawRect(rect.left,y-3,rect.right,y+3,ink)
            }
        }
        canvas.restore()
        val burst = if (qr) progress(.78f,1.24f) else progress(1.46f,2.03f)
        if (burst <= 0f || burst >= 1f) return
        if (failed) {
            ink.color = palette?.accent ?: 0xff45baf3.toInt()
            canvas.drawCircle(size*.28f,size*(burst*.31f-.12f),size*.03f*sin(burst*PI.toFloat()),ink)
        } else for (i in 0..21) {
            val a = i * 2.4f
            val radius = size*(.22f+burst*(.18f+.04f*(i%5)))
            val b = size*.019f*sin(burst*PI.toFloat())
            ink.color = palette?.let{ if(i%2==0)it.accent else it.primary } ?: colors[i%colors.size]
            canvas.save()
            canvas.translate(radius*cos(a),radius*sin(a)+size*.15f*burst*burst)
            canvas.rotate(220*burst+i*34f)
            canvas.drawRoundRect(-b,-b*1.6f,b,b*1.6f,b*.45f,b*.45f,ink)
            canvas.restore()
        }
    }
}
