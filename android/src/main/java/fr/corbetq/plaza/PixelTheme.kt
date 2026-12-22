package fr.corbetq.plaza

import android.app.AlertDialog
import android.content.Context
import android.graphics.*
import android.graphics.drawable.*
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.*
import kotlin.math.min
import kotlin.math.roundToInt

/** Native widgets keep their hit boxes, semantics and text. Only their paint
 * is snapped to an integer grid. No full-window scaling or animation timer. */
internal class PixelTheme private constructor(
    val style: String, val palette: ConsoleSkin, val night: Boolean, private val density: Float
) {
    companion object {
        fun from(context: Context, style: String, dark: Boolean): PixelTheme? {
            val skin = ConsoleSkin.find(style, dark)?.takeIf { it.pixel } ?: return null
            return PixelTheme(style,skin,dark,context.resources.displayMetrics.density)
        }
        fun current(context: Context) = (context as? MainActivity)?.pixels
    }
    private fun dp(v:Int) = (v * density).roundToInt()
    private val unit = dp(2).coerceAtLeast(1)
    private val snes = style == "snes"
    private val nes = style == "nes"
    private val gb = style == "gb"
    private val vb = style == "vb"
    private val n64 = style == "n64"
    private val high = when(style) {
        "nes" -> if (night) 0xff4c9aec.toInt() else 0xffa8ccec.toInt()
        "gb" -> 0xff93ae3b.toInt()
        "vb" -> 0xffff0000.toInt()
        "snes" -> if (night) 0xff9484c5.toInt() else 0xffffffff.toInt()
        else -> 0xff6384c5.toInt()
    }
    private val low = when(style) {
        "nes" -> if(night) 0xff000000.toInt() else 0xff4c9aec.toInt()
        "gb" -> 0xff3e6334.toInt()
        "vb" -> 0xff550000.toInt()
        "snes" -> if(night) 0xff211942.toInt() else 0xffb5a5de.toInt()
        else -> 0xff081942.toInt()
    }
    private val jewel = when(style) {
        "nes" -> 0xffecdc78.toInt()
        "vb" -> palette.ink
        "gb" -> palette.ink
        else -> 0xffffce31.toInt()
    }

    /** Small repeating motifs leave a quiet area behind paragraphs. */
    val backdrop: Drawable by lazy {
        val n = if (gb) 8 else 24
        val tile = Bitmap.createBitmap(n*unit,n*unit,Bitmap.Config.ARGB_8888)
        val canvas = Canvas(tile)
        val brush = Paint(0)
        tile.eraseColor(palette.paper)
        fun cell(x:Int,y:Int,c:Int,w:Int=1,h:Int=1) {
            brush.color = c
            canvas.drawRect((x*unit).toFloat(),(y*unit).toFloat(),
                ((x+w)*unit).toFloat(),((y+h)*unit).toFloat(),brush)
        }
        when {
            gb -> { val dot=if(night)low else palette.card;cell(1,1,dot);cell(5,5,dot) }
            vb -> { cell(0,0,low,3);cell(1,1,low);cell(12,13,low) }
            nes -> {
                cell(2,1,low);cell(1,2,low,3);cell(2,3,low)
                cell(15,14,if(night) high else palette.card,2)
            }
            snes -> {
                val c=if(night)palette.card else 0xffcec5ef.toInt()
                for(i in 0..5){cell(i,6-i,c);cell(12+i,18-i,c)}
                cell(12,1,c,2,2)
            }
            else -> {
                val c=0xff192952.toInt()
                for(i in 0..11)cell(i,11-i,c,2,2)
                cell(17,17,c,2,2)
            }
        }
        PaintDrawable().apply {
            paint.shader = BitmapShader(tile,Shader.TileMode.REPEAT,Shader.TileMode.REPEAT)
            paint.isAntiAlias=false
            paint.isFilterBitmap=false
        }
    }

    enum class Part { TILE, ACTIVE, BANNER, RAIL, VIEW, CHIP, POINTER, TRACK, BAR, KNOB }
    fun panel(fill:Int, part:Part=Part.TILE, line:Int=palette.edge):Drawable =
        Frame(part,fill,line)

    /** Stepped corners and hard edges are drawn in device pixels. In
     * particular, a non-integral display density must never soften the ink. */
    private inner class Frame(val part:Part,val fill:Int,val line:Int): Drawable() {
        private val pen=Paint(0)
        private var opacity=255
        private var down=false
        private var focused=false
        private var on=false
        override fun isStateful()=true
        override fun onStateChange(state:IntArray):Boolean {
            val d=android.R.attr.state_pressed in state
            val f=android.R.attr.state_focused in state
            val c=android.R.attr.state_checked in state
            if(d==down && f==focused && c==on)return false
            down=d;focused=f;on=c
            invalidateSelf()
            return true
        }
        override fun getIntrinsicWidth()=when(part){
            Part.KNOB->dp(22)
            Part.TRACK->dp(46)
            Part.POINTER->dp(12)
            else->-1
        }
        override fun getIntrinsicHeight()=when(part){
            Part.KNOB->dp(22)
            Part.TRACK->dp(24)
            Part.POINTER->dp(12)
            Part.BAR->dp(10)
            else->-1
        }
        override fun setAlpha(a:Int){opacity=a;invalidateSelf()}
        override fun setColorFilter(cf:ColorFilter?){pen.colorFilter=cf;invalidateSelf()}
        @Deprecated("Android") override fun getOpacity()=PixelFormat.TRANSLUCENT

        override fun draw(canvas:Canvas){
            val w=bounds.width();val h=bounds.height()
            if(w<=0||h<=0)return
            val u=min(unit,min(w,h)/6).coerceAtLeast(1)
            val s=palette
            val active=part==Part.ACTIVE||down||focused
            val primary=fill==s.primary && (part==Part.TILE || part==Part.BANNER)
            val edge=when{
                active && vb->s.ink
                active && n64->s.accent
                active && gb->s.ink
                active && snes->if(night)s.accent else s.primary
                active && nes->if(night)s.accent else s.primary
                else->line
            }
            fun block(x:Int,y:Int,r:Int,b:Int,c:Int){
                if(x>=r||y>=b)return
                pen.color=c
                if(opacity!=255)pen.alpha=Color.alpha(c)*opacity/255
                canvas.drawRect(x.toFloat(),y.toFloat(),r.toFloat(),b.toFloat(),pen)
            }
            fun bevel(inset:Int,cut:Int,c:Int) {
                val k=min(cut,(min(w,h)/2-inset).coerceAtLeast(0))
                block(inset,inset+k,w-inset,h-inset-k,c)
                var n=0
                while(n<k){
                    block(inset+k-n,inset+n,w-inset-k+n,inset+n+u,c)
                    block(inset+k-n,h-inset-n-u,w-inset-k+n,h-inset-n,c)
                    n+=u
                }
            }
            val saved=canvas.save()
            canvas.translate(bounds.left.toFloat(),bounds.top.toFloat())
            when(part){
                Part.BANNER, Part.RAIL -> {
                    val top=part==Part.BANNER
                    val y=if(top)h-3*u else 0
                    block(0,0,w,h,fill)
                    block(0,y,w,y+3*u,s.edge)
                    block(0,y+u,w,y+2*u,if(vb||gb)s.ink else jewel)
                    if(!gb){
                        val interval=when{nes->4; snes->8; vb->12; else->6}
                        var x=0
                        while(x<w) {
                            block(x,y+u,x+2*u,y+2*u,if(vb)s.paper else if(snes)high else s.edge)
                            x+=u*interval
                        }
                    }
                }
                Part.VIEW -> {
                    // This is an overlay above a SurfaceView. Leave the entire
                    // interior untouched, including transparent backgrounds.
                    val c=if(vb)high else s.edge
                    block(0,0,w,u,c);block(0,h-u,w,h,c)
                    block(0,0,u,h,c);block(w-u,0,w,h,c)
                    for(x in intArrayOf(0,w-4*u))for(y in intArrayOf(0,h-4*u)){
                        block(x,y,x+4*u,y+4*u,c)
                        block(x+u,y+u,x+3*u,y+3*u,if(vb)low else if(gb)s.card else jewel)
                    }
                }
                Part.POINTER -> {
                    val cy=h/2
                    for(i in 0..3)block(u+i*u,cy-(4-i)*u,u+(i+1)*u,cy+(4-i)*u,fill)
                }
                Part.TRACK,Part.BAR -> {
                    val k=if(part==Part.BAR)((h-dp(10))/2).coerceAtLeast(0) else 0
                    block(0,k,w,h-k,edge)
                    block(u,k+u,w-u,h-k-u,if(on) s.ink else fill)
                }
                Part.KNOB -> {
                    bevel(0,2*u,if(vb)s.ink else s.edge)
                    bevel(u,u,if(vb)low else if(on)s.card else fill)
                    val x=w/2
                    val c=if(vb || on) s.ink else s.onPrimary
                    block(x-u,3*u,x+u,h-3*u,c)
                }
                Part.CHIP -> {
                    val k=if(vb||snes||n64)2*u else u
                    bevel(0,k,if(vb)s.edge else fill)
                    if(vb)bevel(u,k-u,s.card)
                }
                else -> {
                    if(fill!=Color.TRANSPARENT || active){
                        val cut=when{vb->4; snes||n64->3;gb->1;else->0}*u
                        val stroke=if(active && h>=dp(36))2*u else u
                        bevel(0,cut,edge)
                        val face=if(fill==Color.TRANSPARENT)s.card else fill
                        bevel(stroke,(cut-stroke).coerceAtLeast(0),face)
                        val a=cut+stroke+u
                        val top=if(down)low else if(primary)when{gb||vb->s.onPrimary;else->jewel} else high
                        val shade=if(down)high else if(primary) s.edge else low
                        if(vb){
                            block(a,stroke,w-a,stroke+u,low)
                            block(a,h-stroke-u,w-a,h-stroke,low)
                            if(!primary){
                                block(stroke,h/2-u,stroke+u,h/2+u,s.ink)
                                block(w-stroke-u,h/2-u,w-stroke,h/2+u,s.ink)
                            }
                        }else if(gb){
                            if(active || primary || down) {
                                block(a,h-stroke-u,w-a,h-stroke,if(primary)s.onPrimary else s.ink)
                            }else{
                                block(2*u,h-2*u,w-u,h-u,low)
                                block(w-2*u,2*u,w-u,h-u,low)
                            }
                        }else{
                            block(a,stroke,w-a,stroke+u,top)
                            block(stroke,a,stroke+u,h-a,top)
                            block(a,h-stroke-u,w-a,h-stroke,shade)
                            block(w-stroke-u,a,w-stroke,h-a,shade)
                            if(snes || n64){
                                block(a+u,stroke+u,w-a-u,stroke+2*u,if(primary)top else high)
                                block(a+u,h-stroke-2*u,w-a-u,h-stroke-u,shade)
                            }
                        }
                    }
                }
            }
            canvas.restoreToCount(saved)
        }
    }

    fun progress(bar:ProgressBar){
        val s=palette
        val fill=ClipDrawable(panel(s.ink,Part.BAR,s.edge),Gravity.START,ClipDrawable.HORIZONTAL)
        bar.progressTintList=null
        bar.progressBackgroundTintList=null
        bar.progressDrawable=LayerDrawable(arrayOf(panel(s.paper,Part.BAR),fill)).apply{
            setId(0,android.R.id.background)
            setId(1,android.R.id.progress)
        }
        if(bar is SeekBar){
            bar.thumbTintList=null
            bar.thumb=panel(s.primary,Part.KNOB)
            bar.splitTrack=false
            bar.thumbOffset=dp(11)
        }
    }
    fun toggle(control:Switch){
        control.trackTintList=null
        control.thumbTintList=null
        control.trackDrawable=panel(palette.paper,Part.TRACK)
        control.thumbDrawable=panel(palette.primary,Part.KNOB)
        control.switchMinWidth=dp(46)
        control.showText=false
    }
    fun dialog(popup:AlertDialog) {
        popup.window?.apply {
            setBackgroundDrawable(panel(palette.card))
            fun visit(v:View) {
                when(v) {
                    is Button -> {
                        v.isAllCaps=false
                        PixelType.apply(v,style,true)
                        v.setTextColor(palette.ink)
                        v.background=panel(palette.card)
                        v.setPadding(dp(10),dp(6),dp(10),dp(6))
                    }
                    is TextView -> {
                        PixelType.apply(v,style,v.id!=android.R.id.message)
                        v.setTextColor(palette.ink)
                    }
                    is ProgressBar -> progress(v)
                    is ViewGroup -> for(i in 0 until v.childCount)visit(v.getChildAt(i))
                }
            }
            visit(decorView)
        }
    }
}
