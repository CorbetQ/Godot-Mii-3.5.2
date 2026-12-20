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
import android.widget.ImageView
import org.json.JSONObject
import java.nio.ByteBuffer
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
    external fun stop()
    val frames = AtomicLong()
}

/** EGL is driven by invalidations. Only an explicit animation schedules its next frame. */
internal class Stage(context:Context, private val error:(String)->Unit) : GLSurfaceView(context), GLSurfaceView.Renderer {
    data class Shot(val spec:String, val time:Float)
    private data class Frame(val spec:String,val started:Long,val duration:Double,val loop:Boolean)
    @Volatile private var frame:Frame?=null
    private var scene=""
    private var angle=0f
    private var press=0f
    private var base=0f
    private var moving=false
    private var cap=960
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
        requestRender()
    }
    override fun onSizeChanged(w:Int,h:Int,ow:Int,oh:Int){
        super.onSizeChanged(w,h,ow,oh)
        resize(w,h)
    }
    private fun resize(w:Int,h:Int){
        if(w<=0||h<=0) return
        val scale=min(1f,cap.toFloat()/max(w,h))
        holder.setFixedSize(max(1,(w*scale).roundToInt()),max(1,(h*scale).roundToInt()))
    }
    private var key=""
    fun show(cfg:JSONObject?,route:String,keepTime:Boolean=false){
        val input=cfg?.toString().orEmpty()
        if(scene==input && route==key)return
        removeCallbacks(next)
        if(route!=key || (scene.isNotEmpty() && cfg!=null && JSONObject(scene).optDouble("yaw",0.0)!=cfg.optDouble("yaw",0.0)))angle=0f
        key=route
        scene=input
        if(cfg==null){frame=null;return}
        val limit=when(cfg.optInt("quality",1)){0->640;1->960;else->1536}
        if(cap!=limit){cap=limit;resize(width,height)}
        val track=cfg.optJSONObject("track")
        val start = if (keepTime) frame?.started else null
        frame=Frame(input,start ?: SystemClock.uptimeMillis(),track?.optDouble("duration",0.0)?:0.0,track?.optBoolean("loop")?:false)
        if(angle!=0f) updateView() else requestRender()
    }
    override fun onSurfaceCreated(gl:GL10?,config:EGLConfig?){
        val err=Bridge.start()
        ready=err.isEmpty()
        if(!ready)post { error(err) }
    }
    override fun onSurfaceChanged(gl:GL10?,width:Int,height:Int){w=width;h=height}
    fun shot():Shot?=frame?.let{Shot(it.spec,max(0L,SystemClock.uptimeMillis()-it.started)/1000f)}
    override fun onDrawFrame(gl:GL10?){
        val f=frame
        if(f==null || !ready || w<=0 || h<=0) {
            glClearColor(1f,0.96f,0.95f,1f);glClear(GL_COLOR_BUFFER_BIT)
            return
        }
        val now=SystemClock.uptimeMillis()
        val elapsed=max(0L,now-f.started)/1000f
        if(Bridge.frame(context.assets,f.spec,w,h,elapsed)==0){
            post { error("Le rendu 3D a échoué") }
            return
        }
        Bridge.frames.incrementAndGet()
        if(f.duration>0 && (f.loop || elapsed<f.duration) && f===frame){
            removeCallbacks(next)
            postDelayed(next,max(16L,83L-(SystemClock.uptimeMillis()-now)))
        }
    }
    override fun onPause(){
        suspended=SystemClock.uptimeMillis()
        removeCallbacks(next)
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
        check(Bridge.frame(context.assets,scene,n,n,time)==1)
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
    fun thumb(target:ImageView,button:JSONObject){
        val avatar=button.optJSONObject("avatar")?:return
        val token=generation
        val scene=JSONObject().put("avatar",avatar).put("view",button.optString("view","head"))
            .put("yaw",button.optDouble("yaw",0.0)).put("zoom",button.optDouble("zoom",1.0))
            .put("quality",1).put("quiet",true).put("post",false).toString()
        val bmp=cache.get(scene)
        if(bmp!=null){target.setImageBitmap(bmp);return}
        // The views are populated before the first layout. Queue the request on
        // the worker immediately and publish the result on the main looper.
        handler.post {
            if(token!=generation)return@post
            runCatching {
                val bitmap=cache.get(scene)?:render(scene,160,0f).also{cache.put(scene,it)}
                main.post { if(token==generation)target.setImageBitmap(bitmap) }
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
                val label=JSONObject(shot.spec).optString("caption")
                if(label.isNotBlank()){
                    val paint=Paint(Paint.ANTI_ALIAS_FLAG).apply{
                        textAlign=Paint.Align.CENTER;typeface=Typeface.DEFAULT_BOLD;textSize=n*.055f
                    }
                    val canvas=Canvas(bitmap)
                    paint.color=0x99000000.toInt()
                    canvas.drawRect(0f,n*.87f,n.toFloat(),n*.98f,paint)
                    paint.color=Color.WHITE
                    if(paint.measureText(label)>n*.92f)paint.textSize*=n*.92f/paint.measureText(label)
                    canvas.drawText(label,n*.5f,n*.94f,paint)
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
