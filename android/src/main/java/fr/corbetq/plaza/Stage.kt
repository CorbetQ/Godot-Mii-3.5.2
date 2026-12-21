package fr.corbetq.plaza

import android.content.Context
import android.content.res.AssetManager
import android.graphics.*
import android.opengl.EGL14.*
import android.opengl.GLES30.*
import android.opengl.GLSurfaceView
import android.os.*
import android.util.LruCache
import android.view.MotionEvent
import android.view.ScaleGestureDetector
import android.view.ViewConfiguration
import android.widget.ImageView
import org.json.JSONObject
import java.nio.ByteBuffer
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicLong
import javax.microedition.khronos.egl.EGLConfig
import javax.microedition.khronos.opengles.GL10
import kotlin.math.*

internal object Bridge {
    init { System.loadLibrary("plaza") }
    external fun step(path:String, event:String, arg:String, free:Long, ram:Long, frames:Long):String
    external fun validatePiece(bytes:ByteArray):Boolean
    external fun glb(assets:AssetManager,spec:String):ByteArray?
    external fun start():String
    external fun frame(assets:AssetManager, scene:String, width:Int, height:Int, time:Float):Int
    external fun hit(x:Float,y:Float):Int
    external fun stop()
    val frames = AtomicLong()
}

/** EGL is driven by invalidations. Only an explicit animation schedules its next frame. */
private fun pixelArt(style:String?)=when(style){
    "nes","snes","n64","gb","gameboy","vb","virtualboy" -> true
    else -> false
}

internal class Stage(context:Context, private val error:(String)->Unit, private val action:(String,String)->Unit) : GLSurfaceView(context), GLSurfaceView.Renderer {
    data class Shot(val spec:String, val time:Float)
    private data class Frame(val spec:String,val started:Long,val duration:Double,val loop:Boolean,
        val crowd:Boolean,val live:Boolean,val transitionUntil:Long,val interval:Long,val budget:FrameBudget)
    private var rendered:String?=null
    private var pressY=0f
    private val slop=ViewConfiguration.get(context).scaledTouchSlop
    private var pinching=false
    private var factor=1f
    private val scaling=ScaleGestureDetector(context, object:ScaleGestureDetector.SimpleOnScaleGestureListener(){
        override fun onScaleBegin(detector:ScaleGestureDetector):Boolean {
            pinching=true
            return true
        }
        override fun onScale(detector:ScaleGestureDetector):Boolean {
            factor=(factor*detector.scaleFactor).coerceIn(.3f,4f)
            return true
        }
    })
    private fun crowdGesture(e:MotionEvent) {
        if(width<1 || height<1)return
        if(e.actionMasked==MotionEvent.ACTION_DOWN){
            press=e.x
            pressY=e.y
            factor=1f
            pinching=false
        }
        scaling.onTouchEvent(e)
        if(e.actionMasked==MotionEvent.ACTION_POINTER_DOWN)pinching=true
        if(e.actionMasked!=MotionEvent.ACTION_UP)return
        val x=e.x/width
        val y=e.y/height
        if(pinching) {
            if(abs(1f-factor)>.025f)action("create.life.zoom",factor.toString())
        } else if(hypot(press-e.x,pressY-e.y)>slop){
            action("create.life.pan","${(press-e.x)/width},${(pressY-e.y)/height}")
        } else {
            val current=frame
            queueEvent {
                if(ready && frame===current) {
                    val id=Bridge.hit(x,y)
                    post { if(id>=0 && frame===current && suspended<0)action("create.life.focus",id.toString()) }
                }
            }
        }
    }
    @Volatile private var frame:Frame?=null
    private var scene=""
    private var angle=0f
    private var press=0f
    private var base=0f
    private var moving=false
    private var cap=960
    private var budget=FrameBudget(60,false)
    private var lastGesture=0L
    private val rotation=Runnable { if(suspended<0 && frame!=null && isShown) requestRender() }
    private var ready=false
    private var w=0
    private var h=0
    private var suspended=-1L
    private val next = Runnable { if (suspended<0 && frame!=null && isShown) requestRender() }
    init {
        setEGLContextClientVersion(3)
        setEGLConfigChooser(8,8,8,8,24,0)
        preserveEGLContextOnPause=true
        setRenderer(this)
        renderMode=RENDERMODE_WHEN_DIRTY
        setOnTouchListener { _,e ->
            if(frame?.crowd==true){crowdGesture(e);return@setOnTouchListener true}
            when(e.actionMasked) {
                MotionEvent.ACTION_DOWN -> { press=e.x; base=angle; moving=true }
                MotionEvent.ACTION_MOVE -> if (moving && width>0) {
                    angle=(base+(e.x-press)*210f/width)%360f
                    updateView()
                }
                MotionEvent.ACTION_CANCEL,MotionEvent.ACTION_UP -> moving=false
            }
            true
        }
    }
    private fun updateView() {
        val old=frame ?: return
        val cfg=JSONObject(scene)
        cfg.put("yaw",cfg.optDouble("yaw",0.0)+angle)
        frame=old.copy(spec=cfg.toString())
        val now=SystemClock.uptimeMillis()
        removeCallbacks(rotation)
        if(now>=lastGesture+budget.gestureInterval){
            lastGesture=now
            requestRender()
        }else postDelayed(rotation,lastGesture+budget.gestureInterval-now)
    }
    // SurfaceView waits for the GL thread on resize. Keep that transaction
    // short even if the driver must compile a shader on its first draw.
    @Volatile private var settled = false
    private val endLayout = Runnable {
        settled=true
        if(suspended<0 && frame!=null && isShown)requestRender()
    }
    private val awaitLayout = Runnable { postOnAnimation(endLayout) }
    override fun onSizeChanged(w:Int,h:Int,ow:Int,oh:Int){
        settled=false
        removeCallbacks(endLayout)
        removeCallbacks(awaitLayout)
        super.onSizeChanged(w,h,ow,oh)
        resize(w,h)
        postOnAnimation(awaitLayout)
    }
    private fun resize(w:Int,h:Int){
        if(w<=0||h<=0) return
        val scale=min(1f,cap.toFloat()/max(w,h))*budget.percent/100f
        if(scale>=1f) holder.setSizeFromLayout()
        else holder.setFixedSize(max(1,(w*scale).roundToInt()),max(1,(h*scale).roundToInt()))
    }
    private var key=""
    fun show(cfg:JSONObject?,route:String,keepTime:Boolean=false){
        val input=cfg?.toString().orEmpty()
        if(scene==input && route==key)return
        removeCallbacks(next)
        removeCallbacks(rotation)
        val switched=route!=key
        if(route!=key || (scene.isNotEmpty() && cfg!=null && JSONObject(scene).optDouble("yaw",0.0)!=cfg.optDouble("yaw",0.0)))angle=0f
        key=route
        scene=input
        if(cfg==null){frame=null;return}
        // The native renderer already uses a tiny frame. Let it copy the
        // final cells directly, without resampling in SurfaceFlinger.
        val pixel=pixelArt(cfg.optString("style"))
        val limit=if(pixel)Int.MAX_VALUE else when(cfg.optInt("quality",1)){0->640;1->960;else->1536}
        val fps=if(cfg.optBoolean("saving"))30 else when(cfg.optInt("limit",1)){0->30;2->120;else->60}
        val canScale=!pixel && cfg.optBoolean("adaptive",true) && (
                cfg.optJSONObject("crowd")?.optBoolean("live")==true || cfg.optJSONObject("track")!=null)
        if(switched || cap!=limit || budget.fps!=fps || budget.adaptive!=canScale) {
            budget=FrameBudget(fps,canScale)
            cap=limit
            resize(width,height)
        }
        val track=cfg.optJSONObject("track")
        val crowd=cfg.optJSONObject("crowd")
        val previous=frame
        val now=SystemClock.uptimeMillis()
        val start=if(keepTime || (crowd!=null && previous?.crowd==true))previous?.started else null
        val interval=Budget.interval(cfg.optInt("quality",1),cfg.optBoolean("saving"),crowd!=null)
        frame=Frame(input,start ?: now,track?.optDouble("duration",0.0)?:0.0,track?.optBoolean("loop")?:false,
            crowd!=null,crowd?.optBoolean("live")==true,if(crowd!=null) now+580 else 0L,interval,budget)
        if(angle!=0f) updateView() else requestRender()
    }
    // GLSurfaceView may block Android layout until its first swap.
    // Present the surface before any driver compilation. On a slow GPU this
    // lets the title and controls appear independently of the portrait.
    private var pendingStart = true
    override fun onSurfaceCreated(gl:GL10?,config:EGLConfig?){
        rendered=null
        pendingStart=true
        ready=false
    }
    override fun onSurfaceChanged(gl:GL10?,width:Int,height:Int){w=width;h=height}
    fun shot():Shot?=frame?.let{Shot(it.spec,max(0L,SystemClock.uptimeMillis()-it.started)/1000f)}
    override fun onDrawFrame(gl:GL10?){
        if(!settled){
            glClearColor(.94f,.96f,.99f,1f)
            glClear(GL_COLOR_BUFFER_BIT)
            return
        }
        if(pendingStart && frame!=null && w>0 && h>0){
            pendingStart=false
            val err=Bridge.start()
            ready=err.isEmpty()
            if(!ready)post { error(err) }
        }
        val f=frame
        if(f==null || !ready || w<=0 || h<=0) {
            glClearColor(1f,0.96f,0.95f,1f);glClear(GL_COLOR_BUFFER_BIT)
            return
        }
        val now=SystemClock.uptimeMillis()
        val elapsed=max(0L,now-f.started)/1000f
        val result=Bridge.frame(context.assets,if(rendered===f.spec) "" else f.spec,w,h,elapsed)
        if(result==0){
            rendered=null
            post { error("Le rendu 3D a échoué") }
            return
        }
        rendered=f.spec
        Bridge.frames.incrementAndGet()
        if(f===frame && Budget.nextFrame(result==2,f.live,now<f.transitionUntil,f.duration,f.loop,elapsed)){
            removeCallbacks(next)
            val interval=if(now<f.transitionUntil && f.interval<100L) 40L else f.interval
            val cost=SystemClock.uptimeMillis()-now
            if (result==1 && now>=f.transitionUntil && f.budget.sample(cost, interval)) {
                post { if(frame?.budget===f.budget && suspended<0) resize(width,height) }
            }
            postDelayed(next,max(8L,interval-cost))
        }
    }
    override fun onPause(){
        suspended=SystemClock.uptimeMillis()
        removeCallbacks(next)
        removeCallbacks(rotation)
        super.onPause()
    }
    override fun onResume(){
        if(suspended>=0) frame=frame?.let{it.copy(started=it.started+(SystemClock.uptimeMillis()-suspended))}
        suspended=-1L
        super.onResume()
        if (frame != null) requestRender()
    }
}

/** Separate, short-lived, offscreen GLES context. No continuous image generation. */
internal class Pictures(private val context:Context) {
    private val thread=HandlerThread("Portraits",Process.THREAD_PRIORITY_BACKGROUND).apply {start()}
    private val handler=Handler(thread.looper)
    private val cache=object:LruCache<String,Bitmap>(6*1024*1024){
        override fun sizeOf(key:String,value:Bitmap)=value.byteCount
    }
    // Only the portrait worker reads or writes these regenerable thumbnails.
    @Volatile var diskEnabled = true
    private val portraits = File(context.cacheDir, "portraits-301")
    fun clearCache(done:()->Unit) {
        handler.post {
            cache.evictAll()
            portraits.deleteRecursively()
            done()
        }
    }
    private fun portrait(scene:String):Bitmap {
        cache.get(scene)?.let { return it }
        val file = if (diskEnabled && !scene.contains("\"model\"")) {
            val digest = MessageDigest.getInstance("SHA-256").digest(scene.toByteArray())
            File(portraits, android.util.Base64.encodeToString(digest, android.util.Base64.URL_SAFE or android.util.Base64.NO_WRAP or android.util.Base64.NO_PADDING) + ".png")
        } else null
        if (file != null && file.isFile) {
            BitmapFactory.decodeFile(file.path)?.takeIf{it.width==160 && it.height==160}?.let {
                cache.put(scene,it)
                return it
            }
        }
        val bitmap = render(scene,160,0f)
        cache.put(scene,bitmap)
        if(file != null && diskEnabled) runCatching {
            portraits.mkdirs()
            val temp=File(portraits, "writing.tmp")
            try {
                temp.outputStream().buffered().use { check(bitmap.compress(Bitmap.CompressFormat.PNG,100,it)) }
                if (diskEnabled && temp.renameTo(file)) {
                    val files = portraits.listFiles() ?: emptyArray()
                    if(files.size>128) files.sortedByDescending {it.lastModified()}.drop(112).forEach {it.delete()}
                }
            } finally { temp.delete() }
        }
        return bitmap
    }
    private var display=EGL_NO_DISPLAY
    private var gl=EGL_NO_CONTEXT
    private var buf=EGL_NO_SURFACE
    private var size=0
    @Volatile private var generation=0L
    private fun close(){
        if(display!=EGL_NO_DISPLAY){
            if(eglGetCurrentContext()==gl && gl!=EGL_NO_CONTEXT)Bridge.stop()
            eglMakeCurrent(display,EGL_NO_SURFACE,EGL_NO_SURFACE,EGL_NO_CONTEXT)
            if(buf!=EGL_NO_SURFACE)eglDestroySurface(display,buf)
            if(gl!=EGL_NO_CONTEXT)eglDestroyContext(display,gl)
            eglTerminate(display)
        }
        display=EGL_NO_DISPLAY; gl=EGL_NO_CONTEXT;buf=EGL_NO_SURFACE;size=0
    }
    private val cleanup=Runnable { close() }
    private fun ensure(n:Int) {
        if(size==n)return
        close()
        display=eglGetDisplay(EGL_DEFAULT_DISPLAY)
        check(eglInitialize(display,null,0,null,0))
        val flags=intArrayOf(EGL_SURFACE_TYPE,EGL_PBUFFER_BIT,EGL_RENDERABLE_TYPE,64,
            EGL_RED_SIZE,8,EGL_GREEN_SIZE,8,EGL_BLUE_SIZE,8,EGL_ALPHA_SIZE,8,EGL_DEPTH_SIZE,24,EGL_NONE)
        val configs=arrayOfNulls<android.opengl.EGLConfig>(1)
        val count=IntArray(1)
        check(eglChooseConfig(display,flags,0,configs,0,1,count,0) && count[0]>0)
        gl=eglCreateContext(display,configs[0],EGL_NO_CONTEXT,intArrayOf(EGL_CONTEXT_CLIENT_VERSION,3,EGL_NONE),0)
        buf=eglCreatePbufferSurface(display,configs[0],intArrayOf(EGL_WIDTH,n,EGL_HEIGHT,n,EGL_NONE),0)
        check(eglMakeCurrent(display,buf,buf,gl))
        val err=Bridge.start()
        check(err.isEmpty()){err}
        size=n
    }
    fun export(task:()->Unit){handler.post { try { task() } finally { close() } }}
    fun render(scene:String,n:Int,time:Float):Bitmap {
        handler.removeCallbacks(cleanup)
        try {
            return readFrame(scene,n,time)
        } finally {
            handler.postDelayed(cleanup,3500L)
        }
    }
    private fun readFrame(scene:String,n:Int,time:Float):Bitmap {
        ensure(n)
        // Inspect only errors from this draw, independently of capability probes.
        for(i in 0..7) if(glGetError()==GL_NO_ERROR)break
        var status=Bridge.frame(context.assets,scene,n,n,time)
        // The plaza atlas is built incrementally. Never export a partial frame.
        var left=512
        while(status==2 && left-- > 0) status=Bridge.frame(context.assets,"",n,n,time)
        check(status==1)
        Bridge.frames.incrementAndGet()
        val bytes=ByteBuffer.allocateDirect(n*n*4)
        val drawError = glGetError()
        if(drawError!=GL_NO_ERROR)android.util.Log.w("Portrait","GLES draw error $drawError")
        glReadPixels(0,0,n,n,GL_RGBA,GL_UNSIGNED_BYTE,bytes)
        val readError = glGetError()
        check(readError==GL_NO_ERROR){"GLES read error $readError"}
        bytes.rewind()
        val raw=Bitmap.createBitmap(n,n,Bitmap.Config.ARGB_8888)
        raw.copyPixelsFromBuffer(bytes)
        val out=Bitmap.createBitmap(raw,0,0,n,n,Matrix().apply{setScale(1f,-1f)},false)
        raw.recycle()
        return out
    }
    fun invalidate(){generation++}
    fun thumb(target:ImageView,button:JSONObject,settings:JSONObject?,limited:Boolean){
        val avatar=button.optJSONObject("avatar")?:return
        val token=generation
        val scene=JSONObject().put("avatar",avatar).put("view",button.optString("view","head"))
            .put("yaw",button.optDouble("yaw",0.0)).put("zoom",button.optDouble("zoom",1.0))
            .put("quality", if(limited || settings?.optInt("quality",1)==0) 0 else 1)
            .put("quiet",true).put("style",settings?.optString("style","satin") ?: "satin")
            .put("light",settings?.optString("light","studio") ?: "studio")
            .put("region",settings?.optInt("region",0) ?: 0)
            .put("display_mode",settings?.optInt("display_mode",0) ?: 0)
            .put("retro_scale",settings?.optInt("retro_scale",1) ?: 1)
            .put("post",settings?.optBoolean("post",true) != false)
            .put("fxaa",settings?.optBoolean("fxaa",true) != false)
            .put("vignette",false)
            .put("ink_width",settings?.optInt("ink_width",100) ?: 100)
            .put("vibrance",settings?.optInt("vibrance",65) ?: 65)
            .put("exposure",(settings?.optInt("exposure",100) ?: 100)/100.0)
            .toString()
        val pixel=pixelArt(settings?.optString("style"))
        fun showPortrait(bitmap:Bitmap){
            if(pixel)target.setImageDrawable(android.graphics.drawable.BitmapDrawable(target.resources,bitmap).apply{
                isFilterBitmap=false
                setDither(false)
            }) else target.setImageBitmap(bitmap)
        }
        val bmp=cache.get(scene)
        if(bmp!=null){showPortrait(bmp);return}
        // The views are populated before the first layout. Queue the request on
        // the worker immediately and publish the result on the main looper.
        handler.post {
            if(token!=generation)return@post
            runCatching {
                val bitmap=portrait(scene)
                main.post { if(token==generation)showPortrait(bitmap) }
            }.onFailure {android.util.Log.w("Portrait","Rendu hors écran",it)}
        }
    }
    private val main=Handler(Looper.getMainLooper())
    @Volatile private var testing=false
    fun benchmark(avatar:String,result:(String)->Unit){
        if(testing)return
        testing=true
        val token=generation
        handler.post {
            try{
                ensure(640)
                val cfg=JSONObject().put("avatar",JSONObject(avatar)).put("view","body")
                val medians=mutableListOf<Long>()
                for(quality in 0..2) {
                    cfg.put("quality",quality)
                    val times=mutableListOf<Long>()
                    for(i in 0..3) {
                        if(token!=generation)return@post
                        val spec=cfg.put("yaw",i*14-21).toString()
                        val start=System.nanoTime()
                        check(Bridge.frame(context.assets,spec,640,640,0f)==1)
                        glFinish()
                        Bridge.frames.incrementAndGet()
                        // First frame warms shaders, geometry and render targets.
                        if(i!=0)times.add(System.nanoTime()-start)
                    }
                    medians.add(times.sorted()[1])
                }
                val mode=when{
                    medians[2]<=20_000_000L->"Élevé"
                    medians[1]<=32_000_000L->"Normal"
                    else->"Éco"
                }
                result("Profil conseillé · $mode\n"+medians.mapIndexed{i,t->
                    listOf("Éco","Normal","Élevé")[i]+" %.1f ms".format(t/1000000.0)
                }.joinToString("   "))
            }catch(_:Exception){result("Mesure graphique indisponible")}
            finally { testing=false; close() }
        }
    }
    fun save(shot:Stage.Shot,n:Int,callback:(String?)->Unit){
        handler.post {
            val result=runCatching {
                val bitmap=render(shot.spec,n,shot.time)
                val spec = JSONObject(shot.spec)
                val label = studioCaption(spec)
                if (label.isNotBlank()) {
                    val top = if (spec.optBoolean("caption_top")) .02f else .87f
                    val paint=Paint(Paint.ANTI_ALIAS_FLAG).apply{
                        textAlign=Paint.Align.CENTER;typeface=Typeface.DEFAULT_BOLD;textSize=n*(if (spec.optBoolean("caption_large")) .074f else .055f)
                    }
                    val canvas=Canvas(bitmap)
                    paint.color=0x99000000.toInt()
                    canvas.drawRect(0f, n*top, n.toFloat(), n*(top+.11f), paint)
                    paint.color=Color.WHITE
                    if(paint.measureText(label)>n*.92f)paint.textSize*=n*.92f/paint.measureText(label)
                    canvas.drawText(label, n*.5f, n*(top+.055f) - (paint.ascent()+paint.descent())*.5f, paint)
                }
                val bytes=java.io.ByteArrayOutputStream()
                check(bitmap.compress(Bitmap.CompressFormat.PNG,100,bytes))
                bitmap.recycle()
                android.util.Base64.encodeToString(bytes.toByteArray(),android.util.Base64.NO_WRAP)
            }.getOrNull()
            close()
            callback(result)
        }
    }
    fun pause(){invalidate();handler.post(cleanup)}
    fun dispose(){pause();thread.quitSafely()}
}

internal fun studioCaption(spec: JSONObject): String {
    val label = spec.optString("caption")
    return if (spec.optBoolean("stars")) "★   $label   ★" else label
}
