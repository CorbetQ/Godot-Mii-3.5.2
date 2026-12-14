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

/** Only editable proportions and colour swatches leave this CPU pipeline. */
internal class Face2Mii(private val context: Context) {
    class Reject(val reason:String):Exception()
    private fun reject():Nothing = throw Reject("Choisis un portrait net, de face et bien éclairé.")
    private fun buffer(count:Int)=ByteBuffer.allocateDirect(count*4).order(ByteOrder.nativeOrder())

    fun read(uri:Uri):String {
        val resolver=context.contentResolver
        val opts=BitmapFactory.Options().apply { inJustDecodeBounds=true }
        fun decode()=resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it,null,opts) }
        decode()
        if (opts.outWidth<=0 || opts.outHeight<=0) reject()
        while(max(opts.outWidth,opts.outHeight)/opts.inSampleSize>1536) opts.inSampleSize*=2
        val orientation=runCatching {
            resolver.openInputStream(uri)?.use { ExifInterface(it).getAttributeInt(ExifInterface.TAG_ORIENTATION,1) }
        }.getOrNull()
        opts.inJustDecodeBounds=false
        val raw=decode() ?: reject()
        val transform=Matrix()
        when(orientation) {
            3,4 -> transform.postRotate(180f)
            5,6 -> transform.postRotate(90f)
            7,8 -> transform.postRotate(-90f)
        }
        if(orientation in listOf(2,4,5,7)) transform.postScale(-1f,1f)
        val image=Bitmap.createBitmap(raw,0,0,raw.width,raw.height,transform,true)
        if(image!==raw) raw.recycle()
        return try { analyze(image) } finally { image.recycle() }
    }

    private fun infer(id:Int,image:Bitmap,center:Boolean):List<FloatArray> {
        val bytes=context.resources.openRawResource(id).use { it.readBytes() }
        val model=ByteBuffer.allocateDirect(bytes.size).order(ByteOrder.nativeOrder())
        model.put(bytes).rewind()
        val w=image.width
        val pixels=IntArray(w*w)
        image.getPixels(pixels,0,w,0,0,w,w)
        val input=buffer(w*w*3)
        val factor=if(center) 1f/127.5f else 1f/255f
        val bias=if(center) 1f else 0f
        for(c in pixels) {
            input.putFloat(Color.red(c)*factor-bias)
            input.putFloat(Color.green(c)*factor-bias)
            input.putFloat(Color.blue(c)*factor-bias)
        }
        input.rewind()
        Interpreter(model,Interpreter.Options().setNumThreads(2)).use { ai ->
            val outputs=(0 until ai.outputTensorCount).associateWith { buffer(ai.getOutputTensor(it).numElements()) }
            ai.runForMultipleInputsOutputs(arrayOf(input),outputs)
            return outputs.values.map { data ->
                data.rewind()
                FloatArray(data.capacity()/4).also { data.asFloatBuffer().get(it) }
            }
        }
    }

    private fun warp(src:Bitmap,size:Int,m:Matrix):Bitmap {
        val out=Bitmap.createBitmap(size,size,Bitmap.Config.ARGB_8888)
        Canvas(out).drawBitmap(src,m,Paint(Paint.FILTER_BITMAP_FLAG))
        return out
    }

    fun analyze(src:Bitmap):String {
        val side=max(src.width,src.height)
        val scale=128f/side
        val m=Matrix().apply {
            postTranslate(-src.width/2f,-src.height/2f)
            postScale(scale,scale)
            postTranslate(64f,64f)
        }
        val thumb=warp(src,128,m)
        val (boxes,logits)=try { infer(R.raw.face_detector,thumb,true) } finally { thumb.recycle() }
        // BlazeFace short range: 2 anchors at stride 8 and 6 at stride 16.
        fun box(i:Int):FloatArray {
            val j=if(i<512) i/2 else (i-512)/6
            val n=if(i<512) 16 else 8
            return floatArrayOf((j%n+0.5f)*128/n+boxes[16*i],(j/n+0.5f)*128/n+boxes[16*i+1],
                max(boxes[16*i+2],boxes[16*i+3]))
        }
        val i=logits.indices.maxBy { logits[it] }
        if(logits[i]<0.45f) reject()
        val (x,y,width)=box(i)
        if(width<15f) throw Reject("Le visage est trop loin. Recadre la photo.")
        for(j in logits.indices) if (logits[j]>0.75f) {
            val b=box(j)
            if(hypot(b[0]-x,b[1]-y)>0.55f*max(width,b[2]))
                throw Reject("Plusieurs visages. Choisis une photo individuelle.")
        }
        val roll=atan2(boxes[16*i+7]-boxes[16*i+5],boxes[16*i+6]-boxes[16*i+4])
        val zoom=256f/(1.65f*width)
        m.postTranslate(-x,-y)
        m.postRotate(-roll*180f/PI.toFloat())
        m.postScale(zoom,zoom)
        m.postTranslate(128f,128f)
        val crop=warp(src,256,m)
        return try {
            val (p,presence)=infer(R.raw.face_landmarks_detector,crop,false)
            if(presence[0]<1f || p.size!=478*3 || !p.all { it.isFinite() }) reject()
            describe(crop,p)
        } finally { crop.recycle() }
    }

    private fun describe(image:Bitmap,p:FloatArray):String {
        fun x(i:Int)=p[3*i]
        fun y(i:Int)=p[3*i+1]
        fun dist(i:Int,j:Int)=hypot(x(i)-x(j),y(i)-y(j))
        val width=dist(234,454)
        val height=dist(10,152)
        if(width<65 || height<80 || abs(x(1)-(x(234)+x(454))/2)>width*0.21f) reject()
        fun sample(cx:Float,cy:Float,r:Int=4):Int {
            val colors=ArrayList<Int>()
            for(a in -r..r) for(b in -r..r) {
                val c=image.getPixel((cx.roundToInt()+a).coerceIn(0,255),(cy.roundToInt()+b).coerceIn(0,255))
                if(Color.alpha(c)>200) colors.add(c)
            }
            if(colors.isEmpty()) return 0
            return colors.sortedBy { Color.red(it)*3+Color.green(it)*6+Color.blue(it) }[colors.size/2]
        }
        fun blend(a:Int,b:Int)=Color.rgb((Color.red(a)+Color.red(b))/2,(Color.green(a)+Color.green(b))/2,(Color.blue(a)+Color.blue(b))/2)
        fun diff(a:Int,b:Int)=abs(Color.red(a)-Color.red(b))+abs(Color.green(a)-Color.green(b))+abs(Color.blue(a)-Color.blue(b))
        fun hex(c:Int)="#%06x".format(c and 0xffffff)
        val skin=blend(sample(x(50),y(50)),sample(x(280),y(280)))
        val hair=sample(x(10),y(10)-height*0.07f,7)
        val left=sample(x(234)-width*0.06f,y(4)+height*0.17f)
        val right=sample(x(454)+width*0.06f,y(4)+height*0.17f)
        val longHair=hair!=0 && diff(left,hair)<95 && diff(right,hair)<95 && diff(skin,hair)>75
        val iris=blend(sample(x(468),y(468),2),sample(x(473),y(473),2))
        return JSONObject().apply {
            put("skin",hex(skin))
            put("hair",hex(if(hair!=0 && diff(skin,hair)>55) hair else sample(x(105),y(105),2)))
            put("iris",hex(iris))
            put("longHair",longHair)
            put("ratio",height/width)
            put("jaw",dist(172,397)/width)
            put("eyes",dist(33,133)/width)
            put("gap",dist(133,362)/width)
            put("opening",(dist(159,145)+dist(386,374))/(2*width))
            put("brow",dist(105,159)/height)
            put("nose",dist(98,327)/width)
            put("mouth",dist(61,291)/width)
            put("smile",(y(13)-(y(61)+y(291))/2)/height)
            put("teeth",dist(13,14)/height)
        }.toString()
    }
}
