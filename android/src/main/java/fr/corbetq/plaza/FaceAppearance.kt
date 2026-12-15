package fr.corbetq.plaza

import kotlin.math.*

/** Aligned 256 px portrait. All thresholds are relative to the face, not the photo. */
internal class FaceAppearance(private val pixels:IntArray,private val g:FaceGeometry,
                              private val detectorGain:Float=1f) {
    companion object {
        private fun red(c:Int)=c shr 16 and 255
        private fun green(c:Int)=c shr 8 and 255
        private fun blue(c:Int)=c and 255
        private fun rgb(r:Int,g:Int,b:Int)=(r.coerceIn(0,255) shl 16) or
            (g.coerceIn(0,255) shl 8) or b.coerceIn(0,255) or (255 shl 24)
        private fun lum(c:Int)=(red(c)*3+green(c)*6+blue(c))/10
        private fun chroma(c:Int)=maxOf(red(c),green(c),blue(c))-minOf(red(c),green(c),blue(c))
        private fun mix(c:Int,d:Int,t:Float):Int {
            fun blend(a:Int,b:Int)=(a+(b-a)*t).roundToInt()
            return rgb(blend(red(c),red(d)),blend(green(c),green(d)),blend(blue(c),blue(d)))
        }
        private fun quantile(samples:List<Int>,q:Float):Int {
            val sorted=samples.filter { it!=0 }.sortedBy { lum(it) }
            return if(sorted.isEmpty()) 0 else sorted[((sorted.size-1)*q).roundToInt()]
        }
        // Light hair looks grey or brown on the shadowed side of a portrait.
        // Look for a broad cluster of neutral highlights, not a few specular pixels.
        fun hairTint(samples:List<Int>):Int {
            val base=quantile(samples,0.52f)
            val bright=quantile(samples,0.83f)
            val highlights=samples.filter { lum(it)>165 && chroma(it)<39 }
            if(lum(base)>103 && highlights.size>samples.size*0.13f && chroma(bright)<46) {
                val silver=quantile(highlights,0.62f)
                return mix(silver,0xfffcfbf7.toInt(),0.42f)
            }
            val gold=samples.filter { lum(it)>134 && red(it)>blue(it)+32 && green(it)>blue(it)+18 && red(it)-green(it)<54 }
            if(gold.size>samples.size*0.34f) return mix(quantile(gold,0.63f),base,0.21f)
            if(chroma(base)<20 && lum(base) in 85..166 && chroma(bright)<28)
                return mix(base,bright,0.48f)
            return mix(base,bright,0.16f)
        }
    }

    private val w=g.width
    private fun pixel(x:Float,y:Float):Int {
        val i=x.roundToInt()
        val j=y.roundToInt()
        if(i !in 0..255 || j !in 0..255) return 0
        val c=pixels[256*j+i]
        return if(c ushr 24>200) c else 0
    }

    private fun patch(i:Int):Int {
        val area=ArrayList<Int>()
        for(x in -3..3) for(y in -3..3) area+=pixel(g.x(i)+x,g.y(i)+y)
        return quantile(area,0.5f)
    }
    private val left=listOf(50,101,205,187,207,36,108,109).map(::patch)
    private val right=listOf(280,330,425,411,427,266,337,338).map(::patch)
    private val samples=left+right+listOf(151,4,197).map(::patch)
    private val cheeks=samples.let { tones ->
        val usable=tones.filter { it!=0 && lum(it)<240 && red(it)+8>=blue(it) && lum(it)>18 }
        if(usable.size>=6) usable else tones
    }
    private val reference=quantile(cheeks,0.58f)
    val skin:Int
        get() {
            if(reference==0) return 0
            // Discard deep shadows, rims and glare. Prefer the lit cheek under side lighting.
            val clipped=samples.count { lum(it)>=240 }
            val lit=quantile(cheeks,0.76f)
            val a=quantile(left,0.66f)
            val b=quantile(right,0.66f)
            val imbalance=if(a!=0 && b!=0) abs(lum(a)-lum(b)) else 0
            val base=mix(reference,lit,(0.35f+imbalance/70f).coerceAtMost(1f))
            val lift=(imbalance/240f).coerceAtMost(0.26f)
            val tone=if(clipped>=3) quantile(cheeks,0.5f) else mix(base,0xffffead6.toInt(),lift)
            // A dark background can trigger detector gain even when the subject
            // is well lit. Retain the extra gain only for genuinely dim photos.
            val undo=min(detectorGain,1.38f).coerceAtLeast(1f)
            return rgb((red(tone)/undo).roundToInt(),(green(tone)/undo).roundToInt(),
                (blue(tone)/undo).roundToInt())
        }

    val illumination:Float
        get() {
            val clipped=samples.count { it==0 || lum(it)<20 || lum(it)>238 }
            val gap=abs(lum(quantile(left,0.6f))-lum(quantile(right,0.6f)))
            return (1f-clipped/19f-gap/235f).coerceIn(0.08f,1f)
        }

    private data class Rim(val arcs:Int,val bottom:Int,val side:Int,val width:Float,val tint:Int)
    data class Specs(val shape:Int=0,val size:Int=4,val color:Int=0xff252126.toInt())
    private fun rim(outer:Int,inner:Int,sign:Int,local:Int):Rim {
        val cx=(g.x(outer)+g.x(inner))/2
        val cy=(g.y(outer)+g.y(inner))/2
        val colors=ArrayList<Int>()
        var lower=0
        var edge=0
        var extent=0f
        // Search along 32 rays. Eyelids and brows alone cannot trace the lower rim.
        for(k in 0 until 32) {
            val dx=cos(k*PI/16).toFloat()*sign
            val dy=sin(k*PI/16).toFloat()
            val sy=dy*0.83f
            fun ray(t:Float)=pixel(cx+w*dx*t,cy+w*sy*t)
            var best=0
            var bestRadius=0f
            for(step in 12..28) {
                val r=step*0.01f
                val c=ray(r)
                if(c==0 || lum(c)>lum(local)*0.63f || (best!=0 && lum(c)>=lum(best))) continue
                val beyond=ray(r+0.048f)
                val before=ray(r-0.048f)
                if(before==0 || beyond==0) continue
                if(min(lum(before),lum(beyond))-lum(c)<max(12,lum(local)/7)) continue
                best=c
                bestRadius=r
            }
            if(best==0) continue
            colors+=best
            if(dy>0.52f) lower++
            if(dx*sign>0.72f) edge++
            extent+=bestRadius
        }
        return Rim(colors.size,lower,edge,extent/max(1,colors.size),quantile(colors,0.5f))
    }
    // Sunglasses can have little contrast between rim and lens. A dark patch
    // must cover most of BOTH eye regions and have a bridge between them.
    private fun tinted(outer:Int,inner:Int,local:Int):Boolean {
        val x=(g.x(outer)+g.x(inner))/2
        val y=(g.y(outer)+g.y(inner))/2
        var valid=0
        var dark=0
        for(i in -10..10) for(j in -10..10) {
            if(i*i+j*j>100) continue
            val c=pixel(x+i*w*0.0152f,y+j*w*0.0105f)
            if(c==0) continue
            valid++
            if(lum(c)<lum(local)*0.64f) dark++
        }
        return valid>260 && dark>valid*0.78f
    }

    var rimSupport=0f
        private set
    var beardSupport=0f
        private set
    fun glasses():Specs {
        val a=rim(33,133,-1,quantile(left,0.7f))
        val b=rim(263,362,1,quantile(right,0.7f))
        val cy=(g.y(33)+g.y(263)+g.y(133)+g.y(362))/4
        val cx=(g.x(133)+g.x(362))/2
        val bridge=(-20..7).any { row ->
            (-3..3).count {
                val c=pixel(cx+it*w*0.012f,cy+row*w*0.01f)
                c!=0 && lum(c)<lum(reference)*0.56f
            }>=5
        }
        val paired=a.arcs+b.arcs>=21 && min(a.arcs,b.arcs)>=6 && a.bottom+b.bottom>=6 &&
            (a.width+b.width>=0.33f || bridge)
        val thick=bridge && min(a.arcs,b.arcs)>=4 && a.arcs+b.arcs>=14 && a.bottom+b.bottom>=3
        // A partly reflected frame can still have a continuous bridge and
        // lower arcs on both sides. A dark brow by itself is insufficient.
        val reflected=bridge && min(a.bottom,b.bottom)>=2 && max(a.arcs,b.arcs)>=8 &&
            min(a.arcs,b.arcs)>=3 && a.side+b.side>=3
        rimSupport=if(paired || thick || reflected) ((a.arcs+b.arcs)/30f).coerceAtMost(1f)
            else (1f-(a.arcs+b.arcs)/20f).coerceIn(0.2f,0.94f)
        if(!paired && !thick && !reflected) {
            if(bridge && tinted(33,133,quantile(left,0.7f)) && tinted(263,362,quantile(right,0.7f)))
                return Specs(14,5)
            return Specs()
        }
        val r=(a.width+b.width)/2
        val color=mix(a.tint,b.tint,0.5f)
        return Specs(if(r>=0.185f || (bridge && a.side+b.side>6)) 5 else 9,if(r>=0.235f) 6 else 5,color)
    }

    data class FacialHair(val beard:Int,val stache:Int,val color:Int)
    private data class Coverage(val dark:Float,val light:Float,val color:Int)
    private fun coverage(top:Float,bottom:Float,half:Float,cx:Float):Coverage {
        val samples=ArrayList<Int>()
        var total=0
        var gray=0
        var dark=0
        val refLeft=quantile(left,0.54f)
        val refRight=quantile(right,0.54f)
        val cols=max(3,(w*half).roundToInt())
        for(j in ceil(top).toInt()..floor(bottom).toInt()) for(i in -cols..cols) {
            val c=pixel(cx+i,j.toFloat())
            if(c==0) continue
            val ref=if(i<0) refLeft else refRight
            if(ref==0) continue
            total++
            val neutral=chroma(c)<min(40,max(14,(chroma(ref)*0.64f).toInt()))
            if(neutral && lum(c)>lum(ref)*0.94f && lum(c)>89 && chroma(ref)>20) {
                gray++
                samples+=c
            } else if(lum(c)<lum(ref)*0.66f && chroma(c)<max(23f,chroma(ref)*0.85f)) {
                dark++
                samples+=c
            }
        }
        return Coverage(dark.toFloat()/max(1,total),gray.toFloat()/max(1,total),quantile(samples,0.5f))
    }
    fun facialHair(hairColor:Int):FacialHair {
        val lip=g.y(0)
        val nose=g.y(2)
        val chin=g.y(152)
        val base=g.y(17)
        val upper=coverage(nose+(lip-nose)*0.2f,lip-(lip-nose)*0.08f,0.20f,g.x(0))
        val lower=coverage(base+(chin-base)*0.22f,base+(chin-base)*0.85f,0.23f,(g.x(17)+g.x(152))/2)
        val bright=lum(hairColor)>164 && chroma(hairColor)<55
        val pale=lower.light>(if(bright) 0.17f else 0.44f)
        val beard=lower.dark>0.52f || (lower.dark>0.43f && upper.dark>0.39f) || pale
        val stache=upper.dark>(if(beard) 0.29f else 0.59f) ||
            upper.light>(if(bright && pale) 0.12f else 0.5f)
        val shade=if(beard) lower.color else upper.color
        val color=when {
            !beard && !stache -> hairColor
            pale || upper.light>0.5f -> mix(shade,0xfffaf7ef.toInt(),0.58f)
            else -> shade
        }
        val side1=coverage(base-0.09f*w,base+0.07f*w,0.046f,g.x(17)-0.335f*w)
        val side2=coverage(base-0.09f*w,base+0.07f*w,0.046f,g.x(17)+0.335f*w)
        val full=beard && min(side1.dark+side1.light,side2.dark+side2.light)>0.42f
        val goatee=coverage(base+0.10f*(chin-base),base+0.74f*(chin-base),0.084f,g.x(17))
        val tuft=!beard && goatee.dark>0.61f && lower.dark<0.42f
        beardSupport=if(pale) (lower.light*2).coerceAtMost(1f) else
            (abs(lower.dark-0.48f)*2f).coerceIn(0.18f,0.95f)
        return FacialHair(when {full -> 5; beard -> 3; tuft -> 1; else -> 0},
            if(stache) 2 else 0,if(tuft) goatee.color else color)
    }
}
