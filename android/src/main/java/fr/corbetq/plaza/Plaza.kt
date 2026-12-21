package fr.corbetq.plaza

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.content.ContentValues
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.util.Base64
import androidx.core.content.FileProvider
import com.google.zxing.*
import com.google.zxing.integration.android.IntentIntegrator
import com.google.zxing.qrcode.QRCodeWriter
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

/** Android I/O services. Rust owns navigation, import validation and user decisions. */
class Plaza(host: Activity, private val event: (String, String) -> Unit) {
    @Volatile private var activity: Activity? = host
    private fun runOnUiThread(block: () -> Unit) {
        activity?.runOnUiThread { if (activity != null) block() }
    }

    private val ui = android.os.Handler(android.os.Looper.getMainLooper())

    private fun send(kind:String, str:String="") {
        // Always enqueue so callbacks cannot reenter an in-progress state update.
        val action = when(kind) {
            "info", "error", "audio_focus", "music" -> kind
            else -> "share.event.$kind"
        }
        ui.post { if (activity != null) event(action, str) }
    }

    /** Effect dispatcher. The action is assigned by the Rust reducer, never by
     * an incoming QR or an imported file. Only Android owns file descriptors. */
    fun command(effect: JSONObject) {
        val arg = effect.optString("arg")
        safe {
            when (effect.getString("action").removePrefix("native.share.")) {
                "pick" -> pick(arg)
                "pass" -> {
                    val req = JSONObject(arg)
                    plazapass(req.optString("code"), req.getString("card"))
                }
                "pass.stop" -> stoppass()
                "backup" -> exportbackup(File(checkNotNull(activity).filesDir, "plaza.json").path)
                "local" -> {
                    val req = JSONObject(arg)
                    localstart(req.getInt("id"), req.optString("payload"), req.optString("invitation"))
                }
                "stop" -> { localstop(); cancelface() }
                "peer" -> localchoose(arg)
                "reply" -> localreply(arg)
                "file" -> {
                    val req = JSONObject(arg)
                    deliver(req.getString("name"), req.getString("mime"), req.getString("data"), req.getString("op"))
                }
                "qr" -> worker.execute { safe {
                    val req = JSONObject(arg)
                    val png = when(req.getString("target")) {
                        "switch", "ver3" -> inspectqr(req.getString("base"), req.optString("expanded")).substringBefore(':')
                        else -> makeqr(req.getString("text"))
                    }
                    send("qr", req.getInt("id").toString() + ":" + png)
                } }
                "inspect" -> worker.execute { safe {
                    val req = JSONObject(arg)
                    val record = inspectqr(req.getString("base"), req.getString("expanded"))
                    send("snapshot", req.getInt("id").toString() + ":" + record)
                } }
                "check" -> worker.execute { checkRelease() }
                "fetch" -> {
                    val req = JSONObject(arg)
                    fetchupdate(req.getString("version"), req.getString("digest"), req.getInt("size"))
                }
                "cancel" -> cancelupdate()
                "install" -> installupdate()
                "guide" -> worker.execute { safe {
                    val bytes = Guide.print(JSONObject(arg))
                    deliver("Fiche-Mii.pdf", "application/pdf", encode(bytes), "save")
                } }
                else -> send("error", "Opération non reconnue")
            }
        }
    }

    private fun checkRelease() {
        val url = java.net.URL("https://api.github.com/repos/CorbetQ/Godot-Mii-3.5.2/releases/latest")
        try {
            val http = url.openConnection() as javax.net.ssl.HttpsURLConnection
            try {
                http.connectTimeout = 12_000
                http.readTimeout = 16_000
                http.instanceFollowRedirects = false
                http.setRequestProperty("Accept", "application/vnd.github+json")
                http.setRequestProperty("User-Agent", "MiiPlaza-Android")
                require(http.responseCode == 200)
                val data = http.inputStream.use { input ->
                    val buffer = ByteArray(8192)
                    val out = ByteArrayOutputStream()
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        require(out.size() + count <= 1024 * 1024)
                        out.write(buffer,0,count)
                    }
                    out.toString("UTF-8")
                }
                send("release",data)
            } finally { http.disconnect() }
        } catch (_:Exception) {
            send("update_failed","Vérification indisponible. Réessaie plus tard.")
        }
    }

    private val worker = Executors.newSingleThreadExecutor()
    private var update: Update? = null

    private var cameraAccent = android.graphics.Color.rgb(228,24,53)
    private var cameraStyle = 0

    fun cameratheme(accent: String, style: Int) {
        cameraAccent = android.graphics.Color.parseColor(accent)
        cameraStyle = style
    }

    // Use the private save volume and exclude blocks reserved by Android.
    fun storagefree(): String {
        val root = activity?.filesDir ?: return "-1"
        return try {
            android.os.StatFs(root.absolutePath).availableBytes.toString()
        } catch (_: IllegalArgumentException) {
            "-1"
        } catch (_: SecurityException) {
            "-1"
        }
    }

    fun powersaver(): Boolean = activity?.getSystemService(android.os.PowerManager::class.java)?.isPowerSaveMode==true


    fun fetchupdate(version:String, digest:String, size:Int) {
        val a = activity ?: return
        val task = Update(a) { state, detail -> send("update_"+state,detail) }
        update = task
        worker.execute { task.fetch(version,digest,size) }
    }

    fun cancelupdate() { update?.cancel() }

    fun installupdate() {
        runOnUiThread { update?.install() }
    }

    @Volatile private var local: NearbySession? = null

    fun localstop() {
        val old = local
        local = null
        old?.close()
    }

    // Owned by the activity thread. Never restart playback just because a cable was removed.
    private var resumed = false
    private var wantsMusic = false
    private var owner: Context? = null
    private var request: AudioFocusRequest? = null
    private val unplug = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY) send("audio_focus", "noisy")
        }
    }

    fun audioplayback(enabled: Boolean, renew: Boolean = false) {
        activity?.runOnUiThread {
            wantsMusic = enabled
            updateFocus(renew)
        }
    }

    private fun updateFocus(renew: Boolean = false) {
        val ctx = owner ?: activity ?: return
        val audio = ctx.getSystemService(AudioManager::class.java) ?: return
        if (!resumed || !wantsMusic || renew) {
            owner?.unregisterReceiver(unplug)
            owner = null
            val previous = request
            request = null
            if (previous != null) audio.abandonAudioFocusRequest(previous)
            if (!resumed || !wantsMusic) return
        }
        if (owner != null) return
        val filter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        if (Build.VERSION.SDK_INT >= 33) {
            ctx.registerReceiver(unplug, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            ctx.registerReceiver(unplug, filter)
        }
        owner = ctx
        lateinit var focus: AudioFocusRequest
        fun notifyFocus(granted: Boolean) {
            // A delayed callback from the previous source (e.g. the file
            // picker) must not silence an already granted replacement.
            ui.post {
                if (activity != null && owner != null && request === focus)
                    event("audio_focus", if (granted) "gain" else "lost")
            }
        }
        focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
            .setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
            .setWillPauseWhenDucked(true)
            .setAcceptsDelayedFocusGain(true)
            .setOnAudioFocusChangeListener { notifyFocus(it > 0) }.build()
        request = focus
        notifyFocus(audio.requestAudioFocus(focus) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED)
    }

    fun onMainResume() {
        resumed = true
        updateFocus()
    }

    fun onMainPause() {
        resumed = false
        updateFocus()
        if (local != null || pass != null) {
            stoppass()
            localstop()
            send("pause")
        }
    }

    fun onMainDestroy() {
        resumed = false
        updateFocus()
        localstop()
        stoppass()
        cancelface()
        cancelupdate()
        worker.execute { movie?.close() }
        worker.shutdown()
        activity = null
    }

    fun localstart(id: Int, payload: String, invitation: String) {
        localstop()
        val app = activity?.applicationContext ?: return send("extra_local_wifi", "$id:")
        lateinit var task: NearbySession
        task = NearbySession(app, payload) { kind, value ->
            if (task === local) {
                if (kind in setOf("refused","wifi","saved","duplicate","lost","timeout")) local = null
                send("extra_local_$kind", "$id:$value")
            }
        }
        local = task
        task.start(invitation)
    }

    fun localchoose(name: String) { local?.choose(name) }

    fun localreply(reply: String) { local?.reply(reply) }

    @Volatile private var pass: PlazaPass? = null
    fun stoppass() {
        val old = pass
        pass = null
        old?.close()
    }

    fun plazapass(code: String, card: String) {
        stoppass()
        val task = PlazaPass()
        pass = task
        Thread {
            try {
                val result = if (code.isEmpty()) {
                    val cm = checkNotNull(activity).getSystemService(android.net.ConnectivityManager::class.java)
                    val network = checkNotNull(cm.activeNetwork)
                    require(cm.getNetworkCapabilities(network)?.hasTransport(android.net.NetworkCapabilities.TRANSPORT_WIFI) == true)
                    val address = checkNotNull(cm.getLinkProperties(network)).linkAddresses.map { it.address }
                        .filterIsInstance<java.net.Inet4Address>().first { it.isSiteLocalAddress }
                    task.host(address, card) { if (task === pass) send("extra_invite", it) }
                } else task.join(code,card)
                if (task === pass) send("extra_card", result)
            } catch (_:Exception) {
                if (task === pass) send("extra_offline")
            } finally { task.close() }
        }.start()
    }

    private var movie: ClipWriter? = null
    private var gifNext=false
    private var soundNext=ByteArray(0)

    fun movieoptions(gif: Boolean, pcm: String) {
        worker.execute {
            gifNext=gif
            soundNext=if(gif || pcm.isEmpty()) ByteArray(0) else Base64.decode(pcm, Base64.NO_WRAP)
        }
    }

    fun filmsound(record: Boolean) {
        val a=activity ?: return
        a.runOnUiThread {
            try {
                val request=if(record) Intent(MediaStore.Audio.Media.RECORD_SOUND_ACTION)
                    else Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        type="audio/*"
                        addCategory(Intent.CATEGORY_OPENABLE)
                    }
                a.startActivityForResult(request,if(record) 809 else 808)
            } catch(_: Exception) { send("info","Dictaphone indisponible. Importe un enregistrement.") }
        }
    }

    fun cancelmovie(token: Int) {
        worker.execute { movie?.takeIf { it.token == token }?.let {
            it.close()
            it.file.delete()
            movie = null
        } }
    }

    fun movieframe(token: Int, index: Int, frame: String, last: Boolean) {
        worker.execute {
            try {
                if (index == 0) {
                    movie?.close()
                    val dir=checkNotNull(activity).cacheDir
                    val sound=soundNext
                    soundNext=ByteArray(0)
                    movie=if(gifNext) GifMovie(File(dir,"plaza-film.gif"),token)
                        else Movie(File(dir,"plaza-film.mp4"),token,sound)
                    gifNext=false
                }
                val session = checkNotNull(movie)
                require(session.token == token)
                session.append(index, Base64.decode(frame, Base64.DEFAULT), last)
                if (last) {
                    session.close()
                    val bytes = session.file.readBytes()
                    session.file.delete()
                    movie = null
                    if(session is GifMovie) deliver("Plaza-film.gif","image/gif",encode(bytes),"save")
                    else deliver("Plaza-film.mp4", "video/mp4", encode(bytes), "save")
                    send("extra_movie", token.toString())
                } else send("extra_next", token.toString())
            } catch (_: Exception) {
                cancelmovie(token)
                send("extra_failed", token.toString())
            }
        }
    }

    private var mode = ""
    private var output = ByteArray(0)
    private var library: File? = null

    fun backupbudget(): String {
        // A missing Activity or a blocked system service must not invalidate
        // StatFs. Use 64-bit values all the way to the decimal JNI string.
        val total = runCatching {
            val info = android.app.ActivityManager.MemoryInfo()
            activity?.getSystemService(android.app.ActivityManager::class.java)?.getMemoryInfo(info)
            info.totalMem
        }.getOrDefault(0L)
        if (total > 0) return (total / 64).toString()
        val physical = runCatching {
            val pages = android.system.Os.sysconf(android.system.OsConstants._SC_PHYS_PAGES)
            val pageSize = android.system.Os.sysconf(android.system.OsConstants._SC_PAGESIZE)
            if (pages > 0 && pageSize > 0) pages * pageSize else 0L
        }.getOrDefault(0L)
        // The VM limit is per app, much smaller than the physical RAM.
        return (if (physical > 0) physical / 64 else Runtime.getRuntime().maxMemory() / 4).toString()
    }

    fun exportbackup(path:String) {
        val a=activity ?: return
        runOnUiThread { safe {
            val file=File(path).canonicalFile
            require(file.name=="plaza.json" && file.isFile &&
                file.toPath().startsWith(a.filesDir.canonicalFile.toPath()))
            library=file
            a.startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).setType("application/json")
                .addCategory(Intent.CATEGORY_OPENABLE).putExtra(Intent.EXTRA_TITLE,"Plaza-sauvegarde.json"),810)
        } }
    }
    private fun encode(bytes:ByteArray) = Base64.encodeToString(bytes, Base64.NO_WRAP)
    private fun safe(block:()->Unit) {
        try { block() } catch (e:Exception) { send("error", "Opération impossible ou données invalides") }
    }

    private val faceRevision=java.util.concurrent.atomic.AtomicLong()

    fun cancelface() { faceRevision.incrementAndGet() }

    // Run after returning to the editor. Drop callbacks from a previous portrait on Back.
    private fun createPortrait(ticket:Long) {
        val selected=FaceActivity.selections.take(ticket)
        val context=activity?.applicationContext
        if(selected==null || context==null) {
            send("face_error","Photo expirée. Sélectionne-la à nouveau.")
            return
        }
        val revision=faceRevision.incrementAndGet()
        fun deliverFace(kind:String,value:String) {
            if(faceRevision.get()==revision) send(kind,value)
        }
        worker.execute {
            try {
                if(faceRevision.get()!=revision) return@execute
                val result=Face2Mii(context).analyze(selected.image,selected.face) {
                    deliverFace("face_busy",it)
                }
                deliverFace("face_ready",result)
            } catch(e:Exception) {
                deliverFace("face_error",(e as? Face2Mii.Reject)?.reason
                    ?: "Création impossible. Essaie une autre photo.")
            } catch(_:LinkageError) {
                deliverFace("face_error","Analyse indisponible sur cet appareil.")
            } finally {
                selected.image.recycle()
            }
        }
    }

    fun pick(type: String) {
        val a = activity ?: return
        if(type=="face" || type=="selfie") {
            cancelface()
            runOnUiThread {
                try {
                    a.startActivityForResult(Intent(a,FaceActivity::class.java)
                        .putExtra("accent",cameraAccent).putExtra("console",cameraStyle)
                        .putExtra("camera",type=="selfie"),807)
                } catch (_:Exception) {
                    send("face_error","Ouverture impossible. Réessaie depuis Face2Mii.")
                }
            }
            return
        }
        mode = type
        runOnUiThread { safe {
            if (type=="camera" || type=="nearby") {
                IntentIntegrator(a).setDesiredBarcodeFormats(IntentIntegrator.QR_CODE)
                    .setPrompt("Place le QR dans le cadre").setBeepEnabled(false)
                    .setOrientationLocked(false).initiateScan()
            } else {
                a.startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    this.type = when (type) {
                        "image", "extra_fabric", "extra_screen" -> "image/*"
                        "music" -> "audio/*"
                        else -> "*/*"
                    }
                    if (type=="music") putExtra(Intent.EXTRA_MIME_TYPES,
                        arrayOf("audio/mpeg","audio/mp3","audio/ogg","application/ogg","audio/vorbis"))
                }, when(type) { "music" -> 806; else -> 804 })
            }
        } }
    }

    fun deliver(name:String, mime:String, payload:String, operation:String) {
        val a = activity ?: return
        require(name.matches(Regex("[a-zA-Z0-9._-]+")) && !name.startsWith("."))
        worker.execute { safe {
            val bytes=Base64.decode(payload, Base64.DEFAULT)
            if (operation=="photo" && Build.VERSION.SDK_INT>=29) {
                val values=ContentValues().apply {
                    put(MediaStore.Images.Media.DISPLAY_NAME,name)
                    put(MediaStore.Images.Media.MIME_TYPE,mime)
                    put(MediaStore.Images.Media.RELATIVE_PATH,"Pictures/Mii Plaza")
                    put(MediaStore.Images.Media.IS_PENDING,1)
                }
                val resolver=a.contentResolver
                val uri=checkNotNull(resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI,values))
                try {
                    checkNotNull(resolver.openOutputStream(uri)).use { it.write(bytes) }
                    values.clear()
                    values.put(MediaStore.Images.Media.IS_PENDING,0)
                    resolver.update(uri,values,null,null)
                    send("info","Photo dans la galerie")
                } catch(e:Exception) { resolver.delete(uri,null,null); throw e }
            } else if (operation=="share") {
                val dir=File(a.cacheDir,"share").apply { mkdirs() }
                val file=File(dir,name)
                file.writeBytes(bytes)
                val uri=FileProvider.getUriForFile(a,a.packageName+".share",file)
                val share=Intent(Intent.ACTION_SEND).setType(mime)
                    .putExtra(Intent.EXTRA_STREAM,uri).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                runOnUiThread { safe { a.startActivity(Intent.createChooser(share,"Partager")) } }
            } else {
                output=bytes
                runOnUiThread { safe {
                    a.startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).setType(mime)
                        .addCategory(Intent.CATEGORY_OPENABLE).putExtra(Intent.EXTRA_TITLE,name),805)
                } }
            }
        } }
    }

    fun makeqr(text:String):String {
        if (text.startsWith(AnimationQr.PREFIX)) {
            return try { qrPng(AnimationQr.matrix(text)) } catch (_: Exception) { "" }
        }
        return try { qrPng(QRCodeWriter().encode(text,BarcodeFormat.QR_CODE,760,760)) }
            catch (_: com.google.zxing.WriterException) { "" }
    }

    fun inspectqr(base:String, expanded:String):String = try {
        val snapshot = Legacy.inspect(Base64.decode(base,Base64.DEFAULT),
            if (expanded.isEmpty()) null else Base64.decode(expanded,Base64.DEFAULT))
        // The encoded record is still inspectable if rendering fails.
        val png = try { qrPng(Legacy.render(snapshot.first())) } catch (_: Exception) { "" }
        png + ":" + snapshot.joinToString(":") { encode(it) }
    } catch (_:Exception) {
        ""
    }

    private fun qrPng(bits:com.google.zxing.common.BitMatrix):String {
        val px=IntArray(bits.width*bits.height) { if(bits[it%bits.width,it/bits.width]) 0xff172332.toInt() else -1 }
        val image=Bitmap.createBitmap(px,bits.width,bits.height,Bitmap.Config.ARGB_8888)
        return ByteArrayOutputStream().use { image.compress(Bitmap.CompressFormat.PNG,100,it); image.recycle(); encode(it.toByteArray()) }
    }

    private fun qr(text:String, data:ByteArray?) {
        when {
            text.startsWith(AnimationQr.PREFIX) -> send("extra_animation",text)
            text.startsWith("LOOK1:") -> send("extra_look",text)
            text.startsWith("PASS1:") -> send("extra_pair",text)
            text.startsWith("MP1:") -> send("code",text)
            data!=null && (data.size==Legacy.BASE_SIZE || data.size==Legacy.SWITCH_SIZE) -> {
                val switch2=data.size==Legacy.SWITCH_SIZE
                try {
                    send(if (switch2) "switch2" else "ver3",encode(Legacy.decode(data)))
                } catch (_:IllegalArgumentException) {
                    send("error",if (switch2) "QR Switch 2 invalide ou incompatible" else "QR Mii invalide")
                }
            }
            else -> send("error","QR non reconnu")
        }
    }

    private fun readImage(bytes:ByteArray) {
        val opts=BitmapFactory.Options().apply { inJustDecodeBounds=true }
        BitmapFactory.decodeByteArray(bytes,0,bytes.size,opts)
        opts.inSampleSize=imageSample(opts.outWidth,opts.outHeight,2200)
        opts.inJustDecodeBounds=false
        val b=checkNotNull(BitmapFactory.decodeByteArray(bytes,0,bytes.size,opts))
        val w=b.width
        val h=b.height
        val pixels=IntArray(w*h)
        b.getPixels(pixels,0,w,0,0,w,h)
        b.recycle()
        val src=RGBLuminanceSource(w,h,pixels)
        val result=try {
            AnimationQr.scan(src)
        } catch (e: ReaderException) {
            // Recover dense, directly shared PNGs without a camera perspective.
            if (w == h) AnimationQr.scan(src, true)
            else if (w > h) AnimationQr.scan(src.crop(w*2/5,0,w-w*2/5,h))
            else throw e
        }
        val chunks=result.resultMetadata?.get(ResultMetadataType.BYTE_SEGMENTS) as? List<*>
        qr(result.text,chunks?.firstOrNull() as? ByteArray)
    }

    fun onMainActivityResult(requestCode:Int,resultCode:Int,data:Intent?) {
        if(requestCode==808 || requestCode==809) {
            if(resultCode!=Activity.RESULT_OK) return
            val app=activity?.applicationContext ?: return
            worker.execute {
                try {
                    val pcm=FilmAudio.read(app, checkNotNull(data?.data))
                    send(if(requestCode==809) "extra_voice" else "extra_sound",encode(pcm))
                } catch(_: Exception) { send("info","Audio illisible. Essaie un fichier MP3 ou M4A.") }
            }
            return
        }
        if(requestCode==807) {
            if(resultCode==Activity.RESULT_OK) createPortrait(data?.getLongExtra("selection",0L) ?: 0L)
            else send("face_cancel")
            return
        }
        if(resultCode!=Activity.RESULT_OK || data==null) {
            if (requestCode==IntentIntegrator.REQUEST_CODE && mode=="nearby") send("extra_scan_local")
            else if (requestCode==IntentIntegrator.REQUEST_CODE || requestCode==804) send("audio_cancel")
            if(requestCode==805) output=ByteArray(0)
            if(requestCode==810) library=null
            return
        }
        val resolver=activity?.contentResolver ?: return
        val operation=mode
        worker.execute { safe {
            when(requestCode) {
                810 -> {
                    val file=checkNotNull(library)
                    library=null
                    file.inputStream().use { input ->
                        checkNotNull(resolver.openOutputStream(checkNotNull(data.data),"wt")).use { out ->
                            input.copyTo(out,32768)
                        }
                    }
                    send("info","Sauvegarde enregistrée")
                }
                806 -> {
                    // Avoid sending large audio buffers through JNI. Only the picker
                    // can grant access to this URI, and the cache copy is temporary.
                    val uri=checkNotNull(data.data)
                    val title=resolver.query(uri,arrayOf(OpenableColumns.DISPLAY_NAME),null,null,null)?.use {
                        if (it.moveToFirst()) it.getString(0) else null
                    } ?: "Ma musique"
                    val tmp=File(checkNotNull(activity).cacheDir,"plaza-incoming.audio")
                    try {
                        checkNotNull(resolver.openInputStream(uri)).use { input ->
                            tmp.outputStream().use { out ->
                                val buf=ByteArray(32768)
                                var total=0L
                                while (true) {
                                    val count=input.read(buf)
                                    if (count<0) break
                                    total+=count
                                    if (total>32L*1024*1024) {
                                        tmp.delete()
                                        send("error","Musique trop volumineuse · 32 Mio maximum")
                                        return@safe
                                    }
                                    out.write(buf,0,count)
                                }
                            }
                        }
                        send("music",tmp.absolutePath+"\n"+title.take(128))
                    } catch (e:Exception) {
                        tmp.delete()
                        throw e
                    }
                }
                805 -> {
                    val bytes=output
                    output=ByteArray(0)
                    require(bytes.isNotEmpty())
                    checkNotNull(resolver.openOutputStream(checkNotNull(data.data),"wt")).use { it.write(bytes) }
                    send("info","Fichier enregistré")
                }
                804 -> checkNotNull(resolver.openInputStream(checkNotNull(data.data))).use { input ->
                    if (operation=="backup") {
                        // Keep the document out of the Java heap and the JNI event payload.
                        val file=File(checkNotNull(activity).filesDir,"plaza-incoming.json")
                        val limit=backupbudget().toLong()
                        try {
                            var size=0L
                            val chunk=ByteArray(32768)
                            file.outputStream().use { out ->
                                while (true) {
                                    val n=input.read(chunk)
                                    if (n<0) break
                                    size+=n
                                    if (size>limit) break
                                    out.write(chunk,0,n)
                                }
                            }
                            if (size<=0 || size>limit) {
                                file.delete()
                                send("error","Sauvegarde vide ou trop grande pour cet appareil")
                            } else {
                                send("backup_ready")
                            }
                        } catch (e:Exception) {
                            file.delete()
                            throw e
                        }
                        return@safe
                    }
                    val cap=when(operation) {
                        "inspect_file" -> 16384
                        "inspect_json" -> 1024*1024
                        "image","extra_fabric","extra_screen" -> 20_000_000
                        else -> 5_000_000
                    }
                    val buf=ByteArray(32768)
                    val bytes=ByteArrayOutputStream()
                    while(true) {
                        val n=input.read(buf)
                        if(n<0) break
                        if (operation=="inspect_json" && bytes.size()+n>cap) {
                            send("error","Fichier JSON trop volumineux · 1 Mio maximum")
                            return@safe
                        }
                        require(bytes.size()+n<=cap)
                        bytes.write(buf,0,n)
                    }
                    val raw=bytes.toByteArray()
                    when {
                        operation=="image" -> readImage(raw)
                        operation in setOf("extra_fabric","extra_screen") -> {
                            val opts=BitmapFactory.Options().apply { inJustDecodeBounds=true }
                            BitmapFactory.decodeByteArray(raw,0,raw.size,opts)
                            opts.inSampleSize=imageSample(opts.outWidth,opts.outHeight,1024)
                            opts.inJustDecodeBounds=false
                            val b=checkNotNull(BitmapFactory.decodeByteArray(raw,0,raw.size,opts))
                            try {
                                if (operation == "extra_fabric") {
                                    send(operation, encode(ClothTile.rgba(b)))
                                } else {
                                    val png = ByteArrayOutputStream()
                                    b.compress(Bitmap.CompressFormat.PNG, 100, png)
                                    send(operation, encode(png.toByteArray()))
                                }
                            } finally {
                                b.recycle()
                            }
                        }
                        operation=="avatar" && MiiMakerData.recognizes(raw) -> {
                            try { send("uds",encode(MiiMakerData.decode(raw))) }
                            catch (_:IllegalArgumentException) { send("error","Données Mii Maker invalides") }
                        }
                        else -> send(operation,encode(raw))
                    }
                }
                IntentIntegrator.REQUEST_CODE -> {
                    val text = data.getStringExtra("SCAN_RESULT").orEmpty()
                    if (operation == "nearby") send("extra_scan_local", text.take(49))
                    else qr(text, data.getByteArrayExtra("SCAN_RESULT_BYTE_SEGMENTS_0"))
                }
            }
        } }
    }
}
