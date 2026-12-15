package fr.corbetq.plaza

import android.content.Context
import android.graphics.*
import android.media.ExifInterface
import android.net.Uri
import org.json.JSONObject
import org.tensorflow.lite.Interpreter
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.*

/** Dependencies, input pixels, meshes and masks never leave this device. */
internal class Face2Mii(private val context: Context) {
    class Reject(val reason:String):Exception()
    private fun reject():Nothing = throw Reject("Visage peu visible. Essaie de te rapprocher ou de tourner la photo.")
    private fun buffer(count:Int)=ByteBuffer.allocateDirect(count*4).order(ByteOrder.nativeOrder())

    fun decode(uri:Uri):Bitmap {
        val resolver=context.contentResolver
        val opts=BitmapFactory.Options().apply { inJustDecodeBounds=true }
        fun load()=resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it,null,opts) }
        load()
        if (opts.outWidth<=0 || opts.outHeight<=0) throw Reject("Photo illisible. Essaie un JPEG ou un PNG.")
        opts.inSampleSize=imageSample(opts.outWidth,opts.outHeight,2048)
        val orientation=runCatching {
            resolver.openInputStream(uri)?.use { ExifInterface(it).getAttributeInt(ExifInterface.TAG_ORIENTATION,1) }
        }.getOrNull()
        opts.inJustDecodeBounds=false
        val raw=load() ?: reject()
        val transform=Matrix()
        when(orientation) {
            3,4 -> transform.postRotate(180f)
            5,6 -> transform.postRotate(90f)
            7,8 -> transform.postRotate(-90f)
        }
        if(orientation in listOf(2,4,5,7)) transform.postScale(-1f,1f)
        val image=Bitmap.createBitmap(raw,0,0,raw.width,raw.height,transform,true)
        if(image!==raw) raw.recycle()
        return image
    }

    private fun model(id:Int):Interpreter {
        val bytes=context.resources.openRawResource(id).use { it.readBytes() }
        val model=ByteBuffer.allocateDirect(bytes.size).order(ByteOrder.nativeOrder())
        model.put(bytes).rewind()
        return Interpreter(model,Interpreter.Options().setNumThreads(2))
    }

    private fun infer(ai:Interpreter,image:Bitmap,center:Boolean,alpha:Boolean=false):List<FloatArray> {
        val w=image.width
        val pixels=IntArray(w*w)
        image.getPixels(pixels,0,w,0,0,w,w)
        val input=buffer(w*w*(if(alpha) 4 else 3))
        val factor=if(center) 1f/127.5f else 1f/255f
        val bias=if(center) 1f else 0f
        for(c in pixels) {
            input.putFloat(Color.red(c)*factor-bias)
            input.putFloat(Color.green(c)*factor-bias)
            input.putFloat(Color.blue(c)*factor-bias)
            if(alpha) input.putFloat(0f) // No previous-frame mask for a still photo.
        }
        input.rewind()
        val outputs=(0 until ai.outputTensorCount).associateWith { buffer(ai.getOutputTensor(it).numElements()) }
        ai.runForMultipleInputsOutputs(arrayOf(input),outputs)
        return outputs.values.map { data ->
            data.rewind()
            FloatArray(data.capacity()/4).also { data.asFloatBuffer().get(it) }
        }
    }

    private fun crop(src:Bitmap,x:Float,y:Float,side:Float,size:Int,roll:Float=0f,gain:Float=1f):Bitmap {
        val m=Matrix().apply {
            postTranslate(-x,-y)
            postRotate(-roll*180f/PI.toFloat())
            postScale(size/side,size/side)
            postTranslate(size/2f,size/2f)
        }
        val out=Bitmap.createBitmap(size,size,Bitmap.Config.ARGB_8888)
        val paint=Paint(Paint.FILTER_BITMAP_FLAG)
        if(gain!=1f) paint.colorFilter=ColorMatrixColorFilter(ColorMatrix().apply { setScale(gain,gain,gain,1f) })
        Canvas(out).drawBitmap(src,m,paint)
        return out
    }

    private fun light(image:Bitmap):Float {
        val levels=ArrayList<Int>()
        for(y in 0 until image.height step 4) for(x in 0 until image.width step 4) {
            val c=image.getPixel(x,y)
            if(Color.alpha(c)>200) levels.add(luma(c))
        }
        if(levels.size<12) return 1f
        levels.sort()
        // Only brighten genuinely dim frames. Do not equalise individual skin tones.
        return (162f/max(1,levels[levels.size*9/10])).coerceIn(1f,3.8f)
    }

    fun detect(src:Bitmap,focus:PointF?=null):List<FaceBox> = model(R.raw.face_detector).use { ai ->
        val side=max(src.width,src.height).toFloat()
        val candidates=mutableListOf<FaceBox>()
        fun scan(cx:Float,cy:Float,area:Float) {
            val raw=crop(src,cx,cy,area,128)
            val gain=light(raw)
            val thumb=if(gain>1.1f) crop(src,cx,cy,area,128,gain=gain) else raw
            val (boxes,logits)=try { infer(ai,thumb,true) } finally {
                if(thumb!==raw) thumb.recycle()
                raw.recycle()
            }
            val scale=area/128f
            for(i in logits.indices) {
                if(logits[i]<0.35f) continue
                val j=if(i<512) i/2 else (i-512)/6
                val n=if(i<512) 16 else 8
                val o=16*i
                val x=cx+((j%n+0.5f)*128/n+boxes[o]-64)*scale
                val y=cy+((j/n+0.5f)*128/n+boxes[o+1]-64)*scale
                val size=max(boxes[o+2],boxes[o+3])*scale
                if(x !in 0f..src.width.toFloat() || y !in 0f..src.height.toFloat() || size<max(32f,area*0.075f)) continue
                val roll=atan2(boxes[o+7]-boxes[o+5],boxes[o+6]-boxes[o+4])
                val box=FaceBox(x,y,size,roll,logits[i])
                if(focus==null || box.distance(cx,cy)<0.65f) candidates+=box
            }
        }
        if(focus!=null) {
            // Centre each retry on the tap, never silently substitute the largest face.
            for(f in listOf(0.36f,0.18f,0.72f,1.3f)) {
                scan(focus.x,focus.y,side*f)
                if(candidates.isNotEmpty()) break
            }
        } else {
            scan(src.width/2f,src.height/2f,side)
            if(candidates.isEmpty()) {
                // Overlapping search windows recover small and off-centre portraits.
                for(x in listOf(0.27f,0.73f)) for(y in listOf(0.27f,0.73f))
                    scan(x*src.width,y*src.height,side*0.62f)
            }
        }
        FaceBox.merge(candidates)
    }

    fun analyze(src:Bitmap,face:FaceBox,preview:(String)->Unit):String {
        val side=face.side*1.65f
        val raw=crop(src,face.x,face.y,side,256,face.roll)
        val gain=light(raw)
        val frame=if(gain>1.12f) crop(src,face.x,face.y,side,256,face.roll,gain) else raw
        try {
            val thumb=java.io.ByteArrayOutputStream()
            raw.compress(Bitmap.CompressFormat.JPEG,82,thumb)
            val photo=android.util.Base64.encodeToString(thumb.toByteArray(),android.util.Base64.NO_WRAP)
            preview(photo)
            val (p,presence)=model(R.raw.face_landmarks_detector).use { infer(it,frame,false) }
            if(presence[0]<1f || p.size!=478*3 || !p.all { it.isFinite() }) reject()
            val geometry=FaceGeometry(p)
            if(geometry.width<65 || geometry.height<80 || geometry.yaw>0.34f ||
                geometry.eyeWidth !in 0.085f..0.38f) reject()
            val hairImage=crop(src,face.x,face.y,side*1.5f,512,face.roll,gain.coerceAtMost(2.4f))
            val hair=try { hairMask(hairImage,geometry) } finally { hairImage.recycle() }
            val measurements=org.json.JSONObject(describe(frame,geometry,hair,if(frame===raw) 1f else gain))
            return measurements.put("compare",photo).toString()
        } finally {
            if(frame!==raw) frame.recycle()
            raw.recycle()
        }
    }

    private fun luma(c:Int)=(Color.red(c)*3+Color.green(c)*6+Color.blue(c))/10
    private fun median(colors:List<Int>):Int = if(colors.isEmpty()) 0 else colors.sortedBy { luma(it) }[colors.size/2]
    private data class Hair(val color:Int,val style:String,val support:Float)

    private fun hairMask(image:Bitmap,g:FaceGeometry):Hair {
        val mask=model(R.raw.hair_segmenter).use { infer(it,image,false,true).first() }
        val colors=ArrayList<Int>()
        var left=0
        var right=0
        var crown=0
        var fringe=0
        var temples=0
        var valid=0
        // Project the aligned mesh into the wider segmentation field of view.
        val w=g.width*4/3
        val h=g.height*4/3
        val cx=256+((g.x(234)+g.x(454))*0.5f-128)*4/3
        val top=256+(g.y(10)-128)*4/3
        for(y in 0 until 512 step 3) for(x in 0 until 512 step 3) {
            val dx=(x-cx)/w
            val dy=(y-top)/h
            if(abs(dx)>0.84f || dy !in -0.5f..1.25f) continue
            val c=image.getPixel(x,y)
            if(Color.alpha(c)<200) continue
            if(dy<0.24f) valid++
            val k=2*(y*512+x)
            if(mask[k+1]-mask[k]<0.35f) continue
            if(dy<0.35f) {
                colors.add(c)
                if(dy<0) crown++
                if(dy>0 && abs(dx)>0.38f) temples++
                if(dy>0.06f && abs(dx)<0.32f) fringe++
            }
            if(dy>0.58f && abs(dx)>0.32f) {
                if(dx<0) left++ else right++
            }
        }
        val unit=w*h/9
        val tint=FaceAppearance.hairTint(colors)
        val style=when {
            max(left,right)>unit*0.085f || min(left,right)>unit*0.04f -> "long"
            valid>unit*0.55f && colors.size<unit*0.025f -> "bare"
            fringe>unit*0.06f -> "fringe"
            temples>unit*0.15f && crown>unit*0.31f -> "volume"
            crown<unit*0.125f && valid>unit*0.6f -> "short"
            crown<unit*0.27f && temples<unit*0.16f -> "crop"
            temples<unit*0.12f -> "quiff"
            else -> "classic"
        }
        val coverage=(valid/max(1f,unit*0.75f)).coerceIn(0f,1f)
        return Hair(tint,style,coverage*(if(style=="bare") 0.72f else (colors.size/max(1f,unit*0.16f)).coerceIn(0.1f,1f)))
    }

    private fun describe(image:Bitmap,g:FaceGeometry,hair:Hair,gain:Float):String {
        fun sample(cx:Float,cy:Float,r:Int=4):Int {
            val colors=ArrayList<Int>()
            for(a in -r..r) for(b in -r..r) {
                val c=image.getPixel((cx.roundToInt()+a).coerceIn(0,255),(cy.roundToInt()+b).coerceIn(0,255))
                if(Color.alpha(c)>200) colors.add(c)
            }
            return median(colors)
        }
        fun point(i:Int,r:Int=4)=sample(g.x(i),g.y(i),r)
        fun hex(c:Int)="#%06x".format(c and 0xffffff)
        val pixels=IntArray(256*256)
        image.getPixels(pixels,0,256,0,0,256,256)
        val appearance=FaceAppearance(pixels,g,gain)
        val skin=appearance.skin
        if(skin==0) reject()
        // The centre of each iris is the pupil. Sample the coloured ring instead.
        val irises=mutableListOf<Int>()
        for(i in listOf(468,473)) for(j in listOf(i+1,i+3)) {
            val c=sample(g.x(i)*0.34f+g.x(j)*0.66f,g.y(i)*0.34f+g.y(j)*0.66f,1)
            if(c!=0 && luma(c)<luma(skin)*0.86f) irises+=c
        }
        val iris=if(irises.isNotEmpty()) median(irises) else Color.rgb(67,50,45)
        val brow=median(listOf(105,334,66,296).map { point(it,2) }.filter { it!=0 })
        val hairColor=if(hair.color!=0) hair.color else brow
        val specs=appearance.glasses()
        val facialHair=appearance.facialHair(hairColor)
        return JSONObject().apply {
            val symmetry=(1f-abs(g.span(33,133)-g.span(263,362))/g.width*5f).coerceIn(0.2f,1f)
            put("lightQuality",appearance.illumination)
            put("hairQuality",hair.support)
            put("eyeQuality",symmetry)
            put("frameQuality",appearance.rimSupport)
            put("beardQuality",appearance.beardSupport)
            put("jawQuality",symmetry*appearance.illumination)
            put("temple",g.span(127,356)/g.width)
            put("chin",g.span(148,377)/g.width)
            put("skin",hex(skin))
            put("hair",hex(hairColor))
            put("hairStyle",hair.style)
            put("browColor",hex(if(brow!=0 && luma(brow)<0.75f*luma(skin)) brow else hairColor))
            put("iris",hex(iris))
            put("glasses",specs.shape!=0)
            put("frameShape",specs.shape)
            put("frameSize",specs.size)
            put("frameColor",hex(specs.color))
            put("beard",facialHair.beard)
            put("stache",facialHair.stache)
            put("beardColor",hex(facialHair.color))
            put("ratio",g.height/g.width)
            put("jaw",g.span(172,397)/g.width)
            put("eyes",g.eyeWidth)
            put("gap",g.span(133,362)/g.width)
            put("opening",g.opening)
            put("brow",g.brow)
            put("browTilt",g.browTilt)
            put("eyeTilt",g.eyeTilt)
            put("nose",g.span(98,327)/g.width)
            put("mouth",g.span(61,291)/g.width)
            put("smile",g.smile)
            put("teeth",g.mouthGap)
        }.toString()
    }
}
