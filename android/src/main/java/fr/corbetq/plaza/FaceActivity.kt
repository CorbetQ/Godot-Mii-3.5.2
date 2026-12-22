package fr.corbetq.plaza

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.*
import android.os.Bundle
import android.view.*
import android.widget.*
import android.graphics.drawable.GradientDrawable
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.core.*
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import java.util.concurrent.Executors
import kotlin.math.*

/** Return only an opaque ticket through Binder. The selected pixels stay in this process. */
class FaceActivity : ComponentActivity() {
    internal data class Selection(val image:Bitmap,val face:FaceBox)
    companion object {
        internal val selections = SingleUse<Selection>()
    }

    private val worker=Executors.newSingleThreadExecutor()
    private val engine by lazy { Face2Mii(applicationContext) }
    private val main by lazy { ContextCompat.getMainExecutor(this) }
    private val pixels by lazy { PixelTheme.from(this,intent.getStringExtra("palette").orEmpty(),intent.getBooleanExtra("night",false)) }
    private val accentColor by lazy { pixels?.palette?.primary ?: intent.getIntExtra("accent",Color.rgb(228,24,53)) }
    private val console by lazy { intent.getIntExtra("console",0) }
    private val navy by lazy { pixels?.palette?.paper ?: when(console) { 8 -> Color.BLACK; 9 -> Color.rgb(36,37,38); else -> Color.rgb(23,26,34) } }
    private val mint by lazy { pixels?.palette?.accent ?: if(console==8) Color.RED else Color.rgb(64,245,206) }
    private lateinit var preview:PreviewView
    private lateinit var frame:PortraitView
    private lateinit var hint:TextView
    private lateinit var primary:Button
    private lateinit var secondary:Button
    private lateinit var tools:Button
    private lateinit var loading:ProgressBar
    private var provider:ProcessCameraProvider?=null
    private var shutter:ImageCapture?=null
    private var front=true
    private var fromCamera=false
    private var busy=false
    private var revision=0

    private val permission=registerForActivityResult(ActivityResultContracts.RequestPermission()) { allowed ->
        if(allowed) openCamera() else noCamera("Caméra non autorisée. Autorise-la dans Android ou utilise la galerie.")
    }
    private val picker=registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
        choosing=false
        val uri=result.data?.data
        if(result.resultCode==Activity.RESULT_OK && uri!=null) {
            job("Ouverture de la photo…",{ engine.decode(uri) }) {
                fromCamera=false
                showPhoto(it)
            }
        } else if(frame.photo==null && shutter==null) finish()
    }
    private fun gallery() {
        try {
            choosing=true
            picker.launch(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type="image/*"
                putExtra(Intent.EXTRA_LOCAL_ONLY,true)
            })
        } catch (_:Exception) {
            choosing=false
            failed("Aucun sélecteur d’images disponible.")
        }
    }

    private fun dp(value:Int)=(value*resources.displayMetrics.density).roundToInt()
    private fun label(textValue:String,sp:Float)=TextView(this).apply {
        text=textValue
        textSize=sp
        gravity=Gravity.CENTER
        setTextColor(pixels?.palette?.ink ?: if(console==8) Color.RED else Color.WHITE)
        pixels?.let { PixelType.apply(this,it.style,false) }
    }
    private fun button(title:String,accent:Boolean=false,action:()->Unit)=Button(this).apply {
        this.text=title
        textSize=16f
        isAllCaps=false
        gravity=Gravity.CENTER
        setTextColor(if(console==8) Color.RED else Color.WHITE)
        setTypeface(null,Typeface.BOLD)
        setPadding(dp(6),0,dp(6),0)
        background=GradientDrawable().apply {
            cornerRadius=dp(when(console) { 1,2,3,8 -> 2; 4,9 -> 6; else -> 16 }).toFloat()
            setColor(if(accent) accentColor else androidx.core.graphics.ColorUtils.blendARGB(navy,accentColor,.42f))
        }
        pixels?.let {
            PixelType.apply(this,it.style,true)
            isAllCaps=false
            setTextColor(if(accent)it.palette.onPrimary else it.palette.ink)
            background=it.panel(if(accent)it.palette.primary else it.palette.card)
            stateListAnimator=null
            minHeight=dp(48)
        }
        setOnClickListener { if(!busy) action() }
    }

    override fun onCreate(savedInstanceState:Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window,false)
        val root=LinearLayout(this).apply {
            orientation=LinearLayout.VERTICAL
            setBackgroundColor(navy)
        }
        ViewCompat.setOnApplyWindowInsetsListener(root) { v,insets ->
            val bars=insets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout())
            v.setPadding(bars.left,bars.top,bars.right,bars.bottom)
            insets
        }
        val header=FrameLayout(this).apply { setBackgroundColor(accentColor) }
        pixels?.let { theme ->
            val light=Color.luminance(navy)>.3f
            WindowCompat.getInsetsController(window,root).apply {
                isAppearanceLightStatusBars=light
                isAppearanceLightNavigationBars=light
            }
            header.background=theme.panel(accentColor,PixelTheme.Part.BANNER)
        }
        header.addView(label("Face2Mii",21f).apply {
            setTypeface(null,Typeface.BOLD)
            pixels?.let { PixelType.apply(this,it.style,true); setTextColor(it.palette.onPrimary) }
        })
        val back=button("‹",true){ finish() }.apply {
            contentDescription="Retour"
            textSize=31f
            pixels?.let {
                text=""
                val pad=dp(14)
                setPadding(pad,pad,pad,pad)
                background=android.graphics.drawable.InsetDrawable(
                    PixelIcons.drawable(it.style,"back",it.palette.onPrimary,dp(22)),pad)
            }
            setOnClickListener { finish() }
        }
        header.addView(back,FrameLayout.LayoutParams(dp(54),dp(54),Gravity.START or Gravity.CENTER_VERTICAL))
        root.addView(header,-1,dp(58))
        val stage=FrameLayout(this).apply { setBackgroundColor(Color.BLACK) }
        preview=PreviewView(this).apply {
            implementationMode=PreviewView.ImplementationMode.COMPATIBLE
            scaleType=PreviewView.ScaleType.FILL_CENTER
        }
        stage.addView(preview)
        frame=PortraitView()
        stage.addView(frame)
        loading=ProgressBar(this).apply { visibility=View.GONE }
        stage.addView(loading,FrameLayout.LayoutParams(dp(54),dp(54),Gravity.CENTER))
        root.addView(stage,LinearLayout.LayoutParams(-1,0,1f))
        hint=label("",15f).apply { setPadding(dp(13),dp(6),dp(13),dp(6)); minHeight=dp(61) }
        root.addView(hint,-1,-2)
        val row=LinearLayout(this).apply { setPadding(dp(14),0,dp(14),0) }
        secondary=button("Galerie") { if(frame.photo!=null && fromCamera) openCamera() else gallery() }
        tools=button("Retourner") {
            val src=frame.photo
            if(src==null) {
                front=!front
                startPreview()
            } else job("Rotation…",{
                Bitmap.createBitmap(src,0,0,src.width,src.height,Matrix().apply { postRotate(90f) },true)
            },::showPhoto)
        }
        row.addView(secondary,LinearLayout.LayoutParams(0,dp(48),1f))
        row.addView(tools,LinearLayout.LayoutParams(0,dp(48),1f).apply { marginStart=dp(10) })
        root.addView(row,-1,-2)
        primary=button("Prendre la photo",true) {
            val src=frame.photo
            if(src==null) capture()
            else {
                val face=frame.selected ?: return@button
                val ticket=selections.offer(Selection(src,face))
                // Drop an unclaimed selection if the caller disappears before delivery.
                android.os.Handler(mainLooper).postDelayed({ selections.take(ticket) },30_000)
                frame.clear()
                setResult(Activity.RESULT_OK,Intent().putExtra("selection",ticket))
                finish()
            }
        }
        root.addView(primary,LinearLayout.LayoutParams(-1,dp(54)).apply { setMargins(dp(14),dp(10),dp(14),0) })
        root.addView(label("Hors ligne   •   Aucune photo enregistrée",13f),-1,dp(38))
        setContentView(root)
        state("Préparation…",true)
        if(savedInstanceState==null || !savedInstanceState.getBoolean("picker")) {
            if(intent.getBooleanExtra("camera",false)) openCamera() else gallery()
        }
    }

    private var choosing=false
    override fun onSaveInstanceState(outState:Bundle) {
        outState.putBoolean("picker",choosing)
        super.onSaveInstanceState(outState)
    }

    private fun state(message:String,running:Boolean=false) {
        busy=running
        hint.text=message
        loading.visibility=if(running) View.VISIBLE else View.GONE
        secondary.isEnabled=!running
        tools.isEnabled=!running
        primary.isEnabled=!running && (if(frame.photo==null) shutter!=null else frame.selected!=null)
        for(b in listOf(primary,tools,secondary)) b.alpha=if(b.isEnabled) 1f else 0.53f
    }

    private fun failed(text:String) {
        if(frame.photo==null && shutter==null) noCamera(text) else state(text)
    }

    private fun alive(token:Int)=token==revision && !isDestroyed && !isFinishing

    private fun <T> job(message:String,work:()->T,done:(T)->Unit) {
        val token=++revision
        state(message,true)
        worker.execute {
            try {
                val value=work()
                main.execute { if(alive(token)) done(value) }
            } catch(e:Exception) {
                val text=(e as? Face2Mii.Reject)?.reason ?: "Lecture impossible. Essaie une autre photo."
                main.execute { if(alive(token)) failed(text) }
            } catch(_:LinkageError) {
                main.execute { if(alive(token)) failed("Analyse indisponible sur cet appareil.") }
            }
        }
    }

    private fun openCamera() {
        if(checkSelfPermission(Manifest.permission.CAMERA)!=PackageManager.PERMISSION_GRANTED) {
            permission.launch(Manifest.permission.CAMERA)
            return
        }
        state("Ouverture de la caméra…",true)
        val token=++revision
        val future=ProcessCameraProvider.getInstance(this)
        future.addListener({
            if(!alive(token)) return@addListener
            try {
                provider=future.get()
                preview.visibility=View.VISIBLE
                preview.post { if(alive(token)) startPreview() }
            } catch(_:Exception) { noCamera("Caméra indisponible. Tu peux choisir une photo.") }
        },main)
    }

    private fun noCamera(text:String) {
        shutter=null
        provider?.unbindAll()
        preview.visibility=View.GONE
        tools.visibility=View.GONE
        primary.visibility=View.GONE
        secondary.text="Choisir dans la galerie"
        fromCamera=false
        state(text)
    }

    @Suppress("DEPRECATION")
    private fun startPreview() {
        val camera=provider ?: return
        camera.unbindAll()
        frame.clear()
        state("Ouverture de la caméra…",true)
        try {
            val selfie=CameraSelector.DEFAULT_FRONT_CAMERA
            val rear=CameraSelector.DEFAULT_BACK_CAMERA
            val hasFront=camera.hasCamera(selfie)
            val hasBack=camera.hasCamera(rear)
            if(!hasFront && !hasBack) return noCamera("Aucune caméra disponible.")
            front=hasFront && (front || !hasBack)
            val selector=if(front) selfie else rear
            val view=Preview.Builder().build()
            view.setSurfaceProvider(preview.surfaceProvider)
            val snap=ImageCapture.Builder().setTargetResolution(android.util.Size(960,1280))
                .setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY).build()
            val group=UseCaseGroup.Builder().addUseCase(view).addUseCase(snap)
            preview.viewPort?.let { group.setViewPort(it) }
            camera.bindToLifecycle(this,selector,group.build())
            shutter=snap
            frame.invalidate()
            primary.visibility=View.VISIBLE
            primary.text="Prendre la photo"
            secondary.text="Galerie"
            tools.visibility=if(hasFront && hasBack) View.VISIBLE else View.GONE
            tools.text=if(front) "Caméra arrière" else "Caméra avant"
            state("Place ton visage dans le cadre et regarde l’objectif.")
        } catch(_:Exception) { noCamera("Impossible d’ouvrir la caméra. Essaie la galerie.") }
    }

    private fun capture() {
        val snap=shutter ?: return
        state("Prise de vue…",true)
        val token=++revision
        val mirror=front
        snap.takePicture(worker,object:ImageCapture.OnImageCapturedCallback() {
            override fun onCaptureSuccess(image:ImageProxy) {
                try {
                    val raw=image.toBitmap()
                    val bounds=image.cropRect
                    val transform=Matrix().apply {
                        postRotate(image.imageInfo.rotationDegrees.toFloat())
                        if(mirror) postScale(-1f,1f)
                    }
                    val src=Bitmap.createBitmap(raw,bounds.left,bounds.top,bounds.width(),bounds.height(),transform,true)
                    if(src!==raw) raw.recycle()
                    main.execute { if(alive(token)) { fromCamera=true; showPhoto(src) } }
                } catch(_:Exception) {
                    main.execute { if(alive(token)) state("Photo illisible. Reprends la prise de vue.") }
                } finally { image.close() }
            }
            override fun onError(exception:ImageCaptureException) {
                main.execute { if(alive(token)) state("Prise de vue impossible. Réessaie ou ouvre la galerie.") }
            }
        })
    }

    private fun showPhoto(image:Bitmap) {
        provider?.unbindAll()
        shutter=null
        preview.visibility=View.GONE
        frame.clear()
        frame.photo=image
        frame.invalidate()
        secondary.text=if(fromCamera) "Reprendre" else "Autre photo"
        tools.visibility=View.VISIBLE
        tools.text="Tourner 90°"
        primary.visibility=View.VISIBLE
        primary.text="Créer mon Mii"
        job("Recherche des visages…",{ engine.detect(image) }) { found ->
            frame.boxes=found
            frame.selected=found.singleOrNull()
            frame.invalidate()
            state(when(found.size) {
                0 -> "Touche le centre du visage pour le rechercher, ou tourne la photo."
                1 -> "Visage sélectionné. Touche un autre visage pour changer."
                else -> "Plusieurs visages. Touche celui à transformer en Mii."
            })
        }
    }

    private fun select(x:Float,y:Float) {
        val image=frame.photo ?: return
        val hit=frame.boxes.minByOrNull { it.distance(x,y) }
        if(hit!=null && hit.distance(x,y)<0.63f) {
            frame.selected=hit
            frame.invalidate()
            state("Visage sélectionné. Tu peux créer ton Mii.")
            return
        }
        frame.selected=null
        frame.invalidate()
        job("Recherche autour de ton doigt…",{ engine.detect(image,PointF(x,y)) }) { found ->
            found.minByOrNull { it.distance(x,y) }?.let { picked ->
                frame.boxes=FaceBox.merge(frame.boxes+picked)
                frame.selected=frame.boxes.minByOrNull { it.distance(picked.x,picked.y) }
                    ?.takeIf { it.distance(picked.x,picked.y)<0.42f }
            }
            frame.invalidate()
            state(if(frame.selected!=null) "Visage sélectionné. Tu peux créer ton Mii."
                  else "Aucun visage trouvé ici. Touche le nez ou rapproche-toi.")
        }
    }

    private inner class PortraitView:View(this@FaceActivity) {
        var photo:Bitmap?=null
        var boxes=listOf<FaceBox>()
        var selected:FaceBox?=null
        private val paint=Paint(Paint.FILTER_BITMAP_FLAG or Paint.ANTI_ALIAS_FLAG)
        private val target=RectF()
        private val guide=pixels?.panel(0,PixelTheme.Part.VIEW)
        fun clear() { photo=null; boxes=emptyList(); selected=null; invalidate() }
        override fun onDraw(canvas:Canvas) {
            val src=photo
            if(src==null) {
                if(shutter==null) return
                val radius=min(width*0.37f,height*0.34f)
                paint.style=Paint.Style.STROKE
                paint.strokeWidth=dp(2).toFloat()
                paint.color=Color.argb(195,255,255,255)
                guide?.let {
                    val r=radius.roundToInt()
                    it.setBounds(width/2-r,height/2-5*r/4,width/2+r,height/2+5*r/4)
                    it.draw(canvas)
                    return
                }
                canvas.drawOval(width/2f-radius,height/2f-radius*1.25f,width/2f+radius,height/2f+radius*1.25f,paint)
                return
            }
            val scale=min(width.toFloat()/src.width,height.toFloat()/src.height)
            val x=(width-src.width*scale)*0.5f
            val y=(height-src.height*scale)*0.5f
            target.set(x,y,width-x,height-y)
            paint.style=Paint.Style.FILL
            paint.color=Color.WHITE
            canvas.drawBitmap(src,null,target,paint)
            paint.style=Paint.Style.STROKE
            for(face in boxes) {
                val cx=x+face.x*scale
                val cy=y+face.y*scale
                val radius=face.side*scale*0.61f
                val rect=RectF(cx-radius,cy-radius,cx+radius,cy+radius)
                if(pixels!=null) {
                    paint.isAntiAlias=false
                    paint.strokeWidth=dp(if(face==selected)5 else 2).toFloat()
                    paint.color=if(face==selected) mint else pixels!!.palette.card
                    canvas.drawRect(rect,paint)
                    continue
                }
                paint.color=Color.argb(145,0,0,0)
                paint.strokeWidth=dp(5).toFloat()
                canvas.drawRoundRect(rect,dp(14).toFloat(),dp(14).toFloat(),paint)
                paint.color=if(face==selected) mint else Color.WHITE
                paint.strokeWidth=dp(if(face==selected) 4 else 2).toFloat()
                canvas.drawRoundRect(rect,dp(14).toFloat(),dp(14).toFloat(),paint)
            }
        }
        override fun onTouchEvent(event:MotionEvent):Boolean {
            if(photo==null || busy || !target.contains(event.x,event.y)) return false
            if(event.action==MotionEvent.ACTION_UP) {
                val src=photo ?: return false
                select((event.x-target.left)*src.width/target.width(),(event.y-target.top)*src.height/target.height())
                performClick()
            }
            return true
        }
        override fun performClick():Boolean { super.performClick(); return true }
    }

    override fun onDestroy() {
        revision++
        provider?.unbindAll()
        worker.shutdown()
        super.onDestroy()
    }
}
