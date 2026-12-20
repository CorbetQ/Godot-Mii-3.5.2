package fr.corbetq.plaza

import android.app.Activity
import android.app.ActivityManager
import android.content.Intent
import android.content.IntentFilter
import android.content.Context
import android.content.BroadcastReceiver
import java.io.File
import android.content.pm.ActivityInfo
import android.content.res.Configuration
import android.os.*
import android.view.*
import android.widget.Toast
import androidx.core.content.FileProvider
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import org.json.JSONObject
import java.util.concurrent.Executors

class MainActivity : Activity() {
    private lateinit var plaza:Plaza
    private lateinit var ui:Ui
    private lateinit var stage:Stage
    private lateinit var pictures:Pictures
    private lateinit var audio:Audio
    private lateinit var clip:ClipExport
    private val worker=Executors.newSingleThreadExecutor()
    private var last:JSONObject?=null
    private val ram by lazy {
        ActivityManager.MemoryInfo().also { getSystemService(ActivityManager::class.java).getMemoryInfo(it) }.totalMem
    }
    private var suspended=true
    private var capturing=false
    private val tick=Runnable { if(!suspended)dispatch("create.game.tick","") }
    private fun schedule(page:JSONObject?){
        ui.root.removeCallbacks(tick)
        val ms=page?.optLong("delay_ms",0) ?: 0L
        if(ms>0 && !suspended)ui.root.postDelayed(tick,ms.coerceAtLeast(64))
    }
    private var previous=""
    private val power by lazy { getSystemService(PowerManager::class.java) }
    private var detachThermal: (() -> Unit)? = null
    private var saving = false
    private val batteryMode = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) = refreshBudget()
    }

    // Only observe system changes while visible. The stored profile is untouched.
    private fun refreshBudget() {
        if (suspended) return
        val hot = Build.VERSION.SDK_INT >= 29 &&
            power.currentThermalStatus >= PowerManager.THERMAL_STATUS_MODERATE
        val limited = power.isPowerSaveMode || hot
        if (limited == saving) return
        saving = limited
        last?.let { showScene(it, true) }
    }

    @androidx.annotation.RequiresApi(29)
    private fun watchTemperature() {
        val listener = PowerManager.OnThermalStatusChangedListener { refreshBudget() }
        power.addThermalStatusListener(mainExecutor, listener)
        detachThermal = { power.removeThermalStatusListener(listener) }
    }

    private fun showScene(page: JSONObject, keepTime: Boolean = false) {
        val source = page.optJSONObject("scene")
        val scene = if (saving && source != null)
            JSONObject(source.toString()).put("quality", 0).put("post", false)
        else source
        stage.show(scene, page.optString("route"), keepTime)
    }
    private fun info(label:String){
        if(!isDestroyed && label.isNotBlank())Toast.makeText(this,label,Toast.LENGTH_SHORT).show()
    }

    override fun onCreate(state:Bundle?){
        super.onCreate(state)
        WindowCompat.setDecorFitsSystemWindows(window,false)
        plaza=Plaza(this,::dispatch)
        audio=Audio(this,plaza)
        pictures=Pictures(this)
        clip=ClipExport(this,pictures)
        stage=Stage(this,::info)
        ui=Ui(this,stage,::tapped)
        ui.thumbnail=pictures::thumb
        setContentView(ui.root)
        ViewCompat.setOnApplyWindowInsetsListener(ui.root){view,insets->
            val pad=insets.getInsets(WindowInsetsCompat.Type.systemBars() or
                WindowInsetsCompat.Type.displayCutout() or WindowInsetsCompat.Type.ime())
            view.setPadding(pad.left,pad.top,pad.right,pad.bottom)
            insets
        }
        ViewCompat.requestApplyInsets(ui.root)
        dispatch("","")
    }
    private fun tapped(action:String,arg:String){
        audio.feedback(action)
        when(last?.optJSONObject("settings")?.optInt("haptic",1)){
            1->ui.root.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
            2->ui.root.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
        }
        dispatch(action,arg)
    }
    private fun dispatch(action:String,arg:String){
        if(isDestroyed || isFinishing)return
        when(action){
            "info","error" -> info(arg)
            "audio_focus","music","native.musicReset" -> audio.event(action,arg)
            "native.exit" -> finish()
            "native.music" -> plaza.pick("music")
            "native.photo" -> capture()
            "native.piece" -> startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"),921)
            "native.share.guide" -> {
                val book=JSONObject(arg)
                val portrait=JSONObject().put("avatar",book.optJSONObject("avatar"))
                    .put("view","head").put("quiet",true).put("quality",1)
                pictures.save(Stage.Shot(portrait.toString(),0f),420){png->
                    if(png!=null)book.put("portrait",png)
                    runOnUiThread { if(!isDestroyed)plaza.command(JSONObject().put("action",action).put("arg",book.toString())) }
                }
            }
            "native.film" -> clip.start(arg)
            "native.bench" -> pictures.benchmark(arg) { result ->
                runOnUiThread { if(!isDestroyed && !suspended)dispatch("diag.result",result) }
            }
            "native.glb" -> worker.execute {
                val model=Bridge.glb(assets,arg)
                if(model==null || model.isEmpty())runOnUiThread{info("Modèle indisponible")}
                else plaza.deliver("Mii.glb","model/gltf-binary",android.util.Base64.encodeToString(model,android.util.Base64.NO_WRAP),"save")
            }
            else -> if(action.startsWith("native.share.")) {
                plaza.command(JSONObject().put("action",action).put("arg",arg))
            } else worker.execute {
                val input=Bridge.step(filesDir.absolutePath,action,arg,filesDir.usableSpace,ram,Bridge.frames.get())
                val page=JSONObject(input)
                runOnUiThread {
                    if(!isDestroyed && !isFinishing) {
                        last=page
                        present(page)
                        info(page.optString("toast"))
                        page.optJSONObject("effect")?.let{dispatch(it.optString("action"),it.optString("arg"))}
                    }
                }
            }
        }
    }
    private var countdown=false
    private val shutter=Runnable {
        countdown=false
        if(!suspended && previous=="photo")captureNow()
    }
    private fun capture(){
        if(capturing || countdown)return
        if(last?.optJSONObject("scene")?.optBoolean("timer")==true){
            countdown=true
            info("Photo dans 3 secondes")
            ui.root.postDelayed(shutter,3000)
        } else captureNow()
    }
    private fun captureNow(){
        if(capturing)return
        val raw=stage.shot()?:return
        val cfg=JSONObject(raw.spec)
        val shot=raw.copy(spec=cfg.put("transparent",cfg.optBoolean("alpha_export")).toString())
        capturing=true
        val size=last?.optJSONObject("settings")?.optInt("photo_size",1080)
        pictures.save(shot,if(size==2160 && ram>3L*1024*1024*1024)2160 else 1080) { encoded ->
            runOnUiThread {
                capturing=false
                if(!isDestroyed) {
                    if(encoded==null)info("Photo indisponible")
                    else plaza.deliver("Plaza-${System.currentTimeMillis()}.png","image/png",encoded,"photo")
                }
            }
        }
    }
    private fun present(page:JSONObject){
        val opts=page.optJSONObject("settings")
        val route=page.optString("route")
        if(previous.startsWith("share") && !route.startsWith("share")){
            plaza.localstop()
            plaza.cancelface()
        }
        if(route!="photo"){
            ui.root.removeCallbacks(shutter)
            countdown=false
        }
        previous=route
        val newOrientation=if(opts?.optBoolean("rotate")==true)ActivityInfo.SCREEN_ORIENTATION_FULL_USER else ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
        if(requestedOrientation!=newOrientation)requestedOrientation=newOrientation
        WindowCompat.getInsetsController(window,ui.root).apply{
            isAppearanceLightStatusBars=!page.optBoolean("dark")
            isAppearanceLightNavigationBars=!page.optBoolean("dark")
        }
        pictures.invalidate()
        ui.show(page)
        showScene(page)
        audio.show(page)
        schedule(page)
    }
    @Deprecated("Android back")
    override fun onBackPressed(){tapped("back","")}
    override fun onConfigurationChanged(c:Configuration){
        super.onConfigurationChanged(c)
        last?.let(::present)
    }
    override fun onResume(){
        super.onResume()
        suspended=false
        schedule(last)
        stage.onResume()
        val saver = IntentFilter(PowerManager.ACTION_POWER_SAVE_MODE_CHANGED)
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(batteryMode, saver, Context.RECEIVER_NOT_EXPORTED)
        else registerReceiver(batteryMode, saver)
        if (Build.VERSION.SDK_INT >= 29) watchTemperature()
        refreshBudget()
        plaza.onMainResume()
        audio.resume()
    }
    override fun onPause(){
        suspended=true
        unregisterReceiver(batteryMode)
        detachThermal?.invoke()
        detachThermal = null
        ui.root.removeCallbacks(shutter)
        countdown=false
        schedule(null)
        audio.pause()
        plaza.onMainPause()
        stage.onPause()
        clip.cancel()
        pictures.pause()
        super.onPause()
    }
    override fun onWindowFocusChanged(focus:Boolean){
        super.onWindowFocusChanged(focus)
        if(::audio.isInitialized && !suspended){
            if(focus)audio.resume() else audio.pause()
        }
    }
    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?){
        super.onActivityResult(requestCode,resultCode,data)
        if(requestCode==921){
            val uri=data?.data
            if(resultCode==RESULT_OK && uri!=null)worker.execute{
                val key=runCatching {
                    val bytes=java.io.ByteArrayOutputStream()
                    checkNotNull(contentResolver.openInputStream(uri)).use { input ->
                        val block=ByteArray(16384)
                        while(true){
                            val n=input.read(block)
                            if(n<0)break
                            require(bytes.size()+n<=5_000_000)
                            bytes.write(block,0,n)
                        }
                    }
                    val payload=bytes.toByteArray()
                    check(Bridge.validatePiece(payload))
                    val hash=java.security.MessageDigest.getInstance("SHA-256").digest(payload).joinToString(""){"%02x".format(it)}
                    val folder=File(filesDir,"pieces").apply { mkdirs() }
                    val file=File(folder,"$hash.glb")
                    if(!file.exists()){
                        require(folder.listFiles().orEmpty().sumOf{it.length()}+payload.size<=32L*1024*1024)
                        val part=File(folder,".import")
                        try { part.writeBytes(payload);check(part.renameTo(file)) } finally { part.delete() }
                    }
                    hash
                }.getOrNull()
                runOnUiThread {
                    if(key!=null)dispatch("piece",key)
                    else info("Import impossible. Vérifie le GLB (5 Mo maximum) et la place disponible pour les accessoires (32 Mio).")
                }
            }
        } else plaza.onMainActivityResult(requestCode,resultCode,data)
    }
    override fun onDestroy(){
        worker.shutdown()
        pictures.dispose()
        audio.destroy()
        plaza.onMainDestroy()
        super.onDestroy()
    }
}
class ShareProvider : FileProvider()
