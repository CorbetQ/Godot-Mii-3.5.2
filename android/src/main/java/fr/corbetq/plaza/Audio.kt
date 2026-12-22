package fr.corbetq.plaza

import android.app.Activity
import android.app.AlertDialog
import android.content.Context
import android.media.*
import android.os.*
import android.util.Log
import android.widget.Toast
import org.json.JSONObject
import java.io.File
import java.io.FileInputStream
import java.nio.ByteOrder
import java.util.concurrent.Executors
import kotlin.math.*

private val musicAttributes = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_GAME)
    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build()
private const val RATE = 48000
private const val FAST = 2880000
private const val SLOW = 3840000
private const val EDIT = 4189091
private const val BLOCK = 480
private const val FILM = -2
private const val PLAZA = 4 // distinct from sharing (1–3) and editor (11–19)
private const val TAG = "PlazaAudio"

/** Android owns playback and private files. Rust only sends semantic destinations and cues. */
class Audio(
    private val activity: Activity,
    private val plaza: Plaza,
    private val trackChanged: () -> Unit = {}
) {
    private val ui = Handler(Looper.getMainLooper())
    private val player = Score(activity.applicationContext)
    private val imports = Executors.newSingleThreadExecutor()
    private val track = File(activity.filesDir, "personal.track")
    private val sounds = SoundPool.Builder().setMaxStreams(3).setAudioAttributes(
        AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_GAME)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()).build()
    private val clips = mutableMapOf<String,Int>()
    private var music = 0f
    private var effects = 0f
    private var mode = 0
    private var console = 0
    private val routing = MusicRouting()
    private var audible = false
    internal var filmSound: FilmSound? = null
    private var movie: JSONObject? = null
    private var songTitle: String? = null
    private var loadingPersonal = track.exists()
    private var resetDialog: AlertDialog? = null
    private var homeReduced = false
    private var preview = false
    private var plugged = true
    private var resumed = false
    private var stream = 0
    private var privateSong: MediaPlayer? = null
    private var lastSound = ""
    private var lastTime = 0L
    private var toneId = ""
    private var toneActive = false
    private var scoreActive = false
    private var stoppingScore = false
    private var lastPage: JSONObject? = null
    private var cue = ""
    private var closed = false
    private val flush = Runnable {
        val name = cue
        cue = ""
        if (!audible || effects <= 0f) return@Runnable
        val now = SystemClock.elapsedRealtime()
        if (now - lastTime < 58 || (name == lastSound && now - lastTime < 100)) return@Runnable
        if (name in listOf("adjust","channel","back") && lastSound in listOf("success","failure") && now-lastTime < 500) return@Runnable
        val id = clips[name] ?: return@Runnable
        if (stream != 0) sounds.stop(stream)
        if (console != 0 && name.startsWith("SAVE")) {
            toneActive = true
            stream = 0
            player.tone(if (name=="SAVE_Ab") RetroScore.SAVE_AB else RetroScore.SAVE_F, effects, console)
        } else stream = sounds.play(id, effects, effects, 1, 0, 1f)
        lastTime = now
        lastSound = name
    }

    init {
        for (name in listOf("adjust","channel","back","cancel","guide","qr","failure","success","SAVE_F","SAVE_Ab")) {
            val path = if (name.startsWith("SAVE")) "art/like_you/$name.ogg" else "art/hand/$name.wav"
            runCatching { activity.assets.openFd(path).use { clips[name] = sounds.load(it,1) } }
                .onFailure { Log.w(TAG, "Cannot load $path", it) }
        }
        if (loadingPersonal) imports.execute {
            runCatching {
                val header = track.inputStream().use { it.readNBytesCompat(1024) }
                val start = header.indexOf(10.toByte()) + 1
                require(start > 0 && track.length() <= 32L * 1024 * 1024 + 1024)
                val title = header.copyOf(start - 1).toString(Charsets.UTF_8).trim().take(96)
                install(open(track, start.toLong()), title.ifEmpty { "Ma musique" })
            }.onFailure {
                Log.w(TAG, "Cannot play personal.track", it)
                install(null, message = "Musique illisible. Reprise de Chassé-croisé.")
            }
        }
    }

    private fun FileInputStream.readNBytesCompat(size: Int): ByteArray {
        val bytes = ByteArray(size)
        return bytes.copyOf(read(bytes).coerceAtLeast(0))
    }

    private fun open(file: File, offset: Long): MediaPlayer {
        val media = MediaPlayer()
        try {
            media.setAudioAttributes(musicAttributes)
            file.inputStream().use { media.setDataSource(it.fd, offset, file.length() - offset) }
            media.prepare()
            require(media.duration > 0 && media.trackInfo.none { it.trackType == MediaPlayer.TrackInfo.MEDIA_TRACK_TYPE_VIDEO })
            media.isLooping = true
            return media
        } catch (e: Exception) {
            media.release()
            throw e
        }
    }

    fun describeTrack(page: JSONObject) {
        if (page.optString("id") != "settings.sound") return
        val items = page.optJSONArray("items") ?: return
        val title = songTitle ?: if (loadingPersonal) "Chargement…" else "Chassé-croisé"
        for (i in 0 until items.length()) {
            val item = items.optJSONObject(i) ?: continue
            if (item.optString("action") == "native.music")
                item.put("detail", "$title · MP3 ou Ogg Vorbis, 32 Mio max.")
        }
    }

    private fun install(
        song: MediaPlayer?, title: String? = null, message: String = "",
        explicit: Boolean = false, failed: MediaPlayer? = null
    ) {
        ui.post {
            if (closed || (failed != null && privateSong !== failed)) {
                song?.release()
                return@post
            }
            loadingPersonal = false
            privateSong?.release()
            privateSong = song
            songTitle = title
            song?.setOnErrorListener { player, _, _ ->
                install(null, message = "Musique illisible", failed = player)
                true
            }
            apply(explicit)
            trackChanged()
            if (message.isNotEmpty()) {
                val suffix = if (explicit && music == 0f) ". Active la musique pour l’écouter." else ""
                Toast.makeText(activity, message + suffix, Toast.LENGTH_SHORT).show()
            }
        }
    }

    private fun resetMusic() {
        fun reset() = imports.execute {
            if (!track.exists() || track.delete()) {
                install(null, message = "Musique d’origine rétablie", explicit = true)
            } else ui.post {
                if (!closed) Toast.makeText(activity, "Suppression impossible", Toast.LENGTH_SHORT).show()
            }
        }
        if (privateSong == null && !loadingPersonal && !track.exists()) {
            reset()
            return
        }
        if (resetDialog?.isShowing == true) return
        resetDialog = AlertDialog.Builder(activity)
            .setTitle("Reprendre Chassé-croisé ?")
            .setMessage("La copie du morceau dans Mii Plaza sera retirée. Le fichier d’origine restera sur ton téléphone.")
            .setNegativeButton("Annuler", null)
            .setPositiveButton("Rétablir") { _, _ -> reset() }
            .show().also { PixelTheme.current(activity)?.dialog(it) }
    }

    private fun importTrack(arg: String) {
        val source = File(activity.cacheDir, "plaza-incoming.audio")
        if (arg.substringBefore('\n') != source.path) return
        val tmp = File(activity.filesDir, "personal.track.tmp")
        try {
            require(source.length() in 32..32L*1024*1024)
            val h = source.inputStream().use { it.readNBytesCompat(4) }
            require(String(h).startsWith("ID3") || String(h) == "OggS" ||
                (h[0].toInt() == -1 && h[1].toInt() and 224 == 224))
            val title = arg.substringAfter('\n',"Ma musique").substringBeforeLast('.')
                .replace('\n',' ').replace('\r',' ').take(96).ifBlank { "Ma musique" }
            val header = (title+"\n").toByteArray()
            tmp.outputStream().use { out ->
                out.write(header)
                source.inputStream().use { it.copyTo(out,32768) }
                out.fd.sync()
            }
            val media = open(tmp,header.size.toLong())
            if (!tmp.renameTo(track)) { media.release(); error("storage") }
            install(media, title, "Musique choisie · $title", explicit = true)
        } catch (e: Exception) {
            ui.post { if (!closed) Toast.makeText(activity, "Choisis un MP3 ou un Ogg Vorbis valide.", Toast.LENGTH_SHORT).show() }
        } finally {
            source.delete()
            tmp.delete()
        }
    }

    private fun effect(name: String) {
        if (name !in clips || !audible || effects == 0f || movie != null) return
        cue = name
        ui.removeCallbacks(flush)
        ui.post(flush)
    }

    fun feedback(action: String) {
        if (!plugged) { plugged = true; apply() }
        if (lastPage?.has("tone") == true) return
        effect(when {
            action == "save" && mode >= 10 -> if (player.editorBar in 29..42) "SAVE_Ab" else "SAVE_F"
            action == "back" -> "back"
            action.endsWith("cancel") || action == "discard" -> "cancel"
            mode == 1 -> "channel"
            else -> "adjust"
        })
    }

    fun show(page: JSONObject) {
        val prefs = page.optJSONObject("settings") ?: return
        fun level(key:String) = if (prefs.optBoolean(key,true))
            prefs.optInt(key+"_level",80).coerceIn(0,100) / 100f else 0f
        console = when (prefs.optString("style")) {
            "nes" -> R.raw.retro_nes
            "snes" -> R.raw.retro_snes
            "n64" -> R.raw.retro_n64
            "gb", "gameboy" -> R.raw.retro_gb
            "vb", "virtualboy" -> R.raw.retro_vb
            else -> 0
        }
        music = level("music")
        effects = level("sounds")
        val crowd = page.optJSONObject("scene")?.optJSONObject("crowd")
        routing.place(page.optString("route"), crowd?.optInt("population", -1))
        movie = page.optJSONObject("film_audio")
        val audition = page.optJSONObject("music_preview")
        val destination = audition ?: page
        val reduced = destination.optBoolean("home_reduced")
        val next = routing.scoreMode(
            destination.optInt("share_music"), destination.optInt("editor_layer"),
            prefs.optBoolean("share_music",true), prefs.optBoolean("editor_music",true),
            audition != null
        )
        val chosen = audition != null && (!preview || mode != next || homeReduced != reduced)
        preview = audition != null
        homeReduced = reduced
        mode = next
        apply(explicit = chosen)
        if (lastPage === page) return
        lastPage = page
        effect(page.optString("cue"))
        val note = page.optInt("tone",-1)
        val key = page.optString("tone_id",note.toString())
        if (note in 0..3 && key != toneId && audible && effects > 0 && movie == null) {
            toneActive = true
            player.tone(RetroScore.GAME+note, effects, console)
        }
        toneId = key
    }

    fun event(action: String, arg: String) {
        when (action) {
            "audio_focus" -> {
                if (arg == "noisy") plugged = false else routing.focus(arg == "gain")
                apply()
            }
            "music" -> imports.execute { importTrack(arg) }
            "native.musicReset" -> resetMusic()
        }
    }

    private fun apply(explicit: Boolean = false) {
        if (closed) return
        val active = resumed && plugged && movie?.optInt("gain", 100) != 0
        val route = routing.select(active, music, mode != 0,
            privateSong != null || loadingPersonal, movie != null, explicit, homeReduced, preview,
            retro = console != 0)
        audible = route.audible
        if (route.request) plaza.audioplayback(routing.requested, route.renew)
        if (!audible || effects == 0f || movie != null) {
            ui.removeCallbacks(flush)
            if (stream != 0) {
                sounds.stop(stream)
                stream = 0
            }
            if (toneActive) {
                toneActive = false
                player.stopTone()
            }
        }

        val next = when (route.source) {
            MusicRouting.Source.FILM -> FILM
            MusicRouting.Source.SCORE -> mode
            MusicRouting.Source.PLAZA -> PLAZA
            MusicRouting.Source.HOME -> 0
            else -> -1
        }
        // Idle pages should never wake the adaptive mixer just to reset it.
        if (route.source == MusicRouting.Source.OFF) {
            if (scoreActive) player.hold(routing.population != null)
        } else if (next != -1 || scoreActive) {
            scoreActive = next != -1
            player.set(next, music, audible, movie, filmSound, console, route.reduced,
                routing.population ?: -1)
            // MediaPlayer lives on the UI looper. Cross the audio worker's
            // stop barrier before starting a personal track, never block UI.
            if (next == -1) {
                stoppingScore = true
                player.afterStop {
                    ui.post {
                        stoppingScore = false
                        apply()
                    }
                }
            }
        }
        privateSong?.let { song ->
            try {
                if (route.source == MusicRouting.Source.PERSONAL && audible && !stoppingScore) {
                    song.setVolume(music*.32f, music*.32f)
                    if (!song.isPlaying) {
                        song.start()
                        // Device regression check. No file names or paths enter the log.
                        if (Log.isLoggable(TAG, Log.DEBUG)) ui.postDelayed({
                            if (!closed && privateSong === song && runCatching { song.isPlaying }.getOrDefault(false))
                                Log.d(TAG, "personal_playing")
                        }, 450)
                    }
                } else if (song.isPlaying) song.pause()
            } catch (e: IllegalStateException) {
                Log.w(TAG, "Personal playback interrupted", e)
                install(null, message = "Musique illisible", failed = song)
            }
        }
    }

    fun pause() { resumed = false; apply() }
    fun resume() { resumed = true; apply() }
    fun destroy() {
        closed = true
        ui.removeCallbacks(flush)
        plaza.audioplayback(false)
        resetDialog?.dismiss()
        privateSong?.release()
        sounds.release()
        imports.shutdown()
        player.destroy()
    }
}


/**
 * A two-second PCM window per active stem, decoded on demand. A stem uses
 * 384 kB regardless of song length. Readers never seek or wait on the UI.
 */
private class Stem(
    context: Context, private val path: String, private val period: Int, start: Long,
    private val notes: RetroScore.Part?
) {
    // Chip parts seek directly into an event list, including mid-note. No ring or Vorbis worker.
    private val ring = ShortArray(if (notes == null) 2 * CAPACITY else 0)
    private val lock = Object()
    @Volatile private var running = true
    @Volatile private var held = false
    @Volatile private var waiting = false
    @Volatile private var requestedFrame = Long.MAX_VALUE
    private var wake: (() -> Unit)? = null
    @Volatile private var written = start
    @Volatile private var consumed = start
    @Volatile var failed = false
        private set
    var gain = 0f
    var from = 0f
    var target = 0f

    init {
        if (notes == null) Thread({
            val src = MediaExtractor()
            var codec: MediaCodec? = null
            try {
                context.assets.openFd(path).use { src.setDataSource(it.fileDescriptor,it.startOffset,it.length) }
                val format = src.getTrackFormat(0)
                require(format.getInteger(MediaFormat.KEY_SAMPLE_RATE)==RATE && format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)==2)
                if (period == HomeMix.PERIOD) {
                    HomeDecoder(format).use { decoder ->
                        var position = (start % period).toInt()
                        while (running) {
                            context.assets.open(path).use { input ->
                                decoder.decode(input, position) { pcm, count ->
                                    if (reserve()) {
                                        put(pcm, count)
                                        true
                                    } else false
                                }
                            }
                            position = 0
                        }
                    }
                    return@Thread
                }
                src.selectTrack(0)
                codec = MediaCodec.createDecoderByType(MediaFormat.MIMETYPE_AUDIO_VORBIS)
                codec.configure(format,null,null,0)
                codec.start()
                var position = (start % period).toInt()
                while (running) {
                    if (position != 0 || written > start)
                        src.seekTo(max(0,position - RATE) * 1_000_000L / RATE, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
                    decode(src,codec,position)
                    if (running) codec.flush()
                    position = 0
                }
            } catch (e: Exception) {
                if (running) {
                    Log.e(TAG,"Cannot decode $path",e)
                    failed = true
                    notifyMixer()
                }
            } finally {
                codec?.release()
                src.release()
            }
        }, "Vorbis-" + path.substringAfterLast('/')).start()
    }

    private fun reserve():Boolean {
        if (held || written - consumed > CAPACITY - 8192) {
            synchronized(lock) {
                waiting = true
                while (running && (held || written - consumed > CAPACITY / 2)) lock.wait()
                waiting = false
            }
        }
        return running
    }

    private fun put(samples:java.nio.ShortBuffer,count:Int) {
        check(count <= 8192)
        var left = count
        while (left > 0) {
            val dest = (written % CAPACITY).toInt()
            val n = min(left,CAPACITY-dest)
            samples.get(ring,dest*2,n*2)
            written += n
            left -= n
        }
        if (written >= requestedFrame) notifyMixer()
    }

    private fun decode(src:MediaExtractor, codec:MediaCodec, start:Int) {
        val info = MediaCodec.BufferInfo()
        var eof = false
        var position = -1
        val end = written + period - start
        while (running && written < end) {
            if (!reserve()) return
            if (!eof) {
                val index = codec.dequeueInputBuffer(1000)
                if (index >= 0) {
                    val size = src.readSampleData(checkNotNull(codec.getInputBuffer(index)),0)
                    eof = size < 0
                    codec.queueInputBuffer(index,0,max(0,size),if (eof) 0 else src.sampleTime,
                        if (eof) MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0)
                    if (!eof) src.advance()
                }
            }
            val index = codec.dequeueOutputBuffer(info, 2000)
            if (index < 0) continue
            if (info.size > 0) {
                val pcm = checkNotNull(codec.getOutputBuffer(index)).order(ByteOrder.nativeOrder())
                pcm.position(info.offset)
                pcm.limit(info.offset + info.size)
                val samples = pcm.asShortBuffer()
                if (position < 0) position = if (start <= RATE) 0 else
                    (info.presentationTimeUs*RATE / 1_000_000.0).roundToInt().coerceAtLeast(0)
                val count = info.size / 4
                val skip = (start-position).coerceIn(0,count)
                samples.position(skip * 2)
                position += count
                put(samples,minOf(count-skip,(end-written).toInt()))
            }
            codec.releaseOutputBuffer(index,false)
            if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                check(end-written < 4096)
                while (written < end) {
                    val dst = (written%CAPACITY).toInt()*2
                    ring[dst] = 0
                    ring[dst+1] = 0
                    written++
                }
                if (written >= requestedFrame) notifyMixer()
                return
            }
        }
    }

    // Neither the decoder nor the mixer polls while paused. The producer
    // sleeps on a full window and wakes when at least half the ring is free.
    fun hold(value:Boolean) = synchronized(lock) {
        held = value
        if (value) {
            wake = null
            requestedFrame = Long.MAX_VALUE
        } else lock.notifyAll()
    }
    fun close() = synchronized(lock) {
        running = false
        wake = null
        lock.notifyAll()
    }
    fun ready(frame:Long) = notes != null || written >= frame + BLOCK
    fun await(frame:Long, resume:()->Unit) = synchronized(lock) {
        wake = resume
        requestedFrame = frame + BLOCK
        if (failed || ready(frame)) notifyMixer()
    }
    private fun notifyMixer() = synchronized(lock) {
        wake?.invoke()
        wake = null
        requestedFrame = Long.MAX_VALUE
    }
    fun mix(out:FloatArray, frame:Long, next:Float) {
        if (notes != null) {
            if (gain != 0f || next != 0f) notes.mix(out,frame,gain,next)
            gain = next
            return
        }
        if (gain != 0f || next != 0f) {
            var pos = (frame % CAPACITY).toInt()*2
            val step = (next-gain)/BLOCK
            var g = gain
            var i = 0
            while (i < out.size) {
                out[i++] += ring[pos++]*g
                out[i++] += ring[pos++]*g
                if (pos == ring.size) pos = 0
                g += step
            }
        }
        gain = next
        advance(frame)
    }

    fun advance(frame:Long) {
        consumed = frame + BLOCK
        if (waiting && written - consumed <= CAPACITY / 2) synchronized(lock) {
            lock.notifyAll()
        }
    }

    companion object { const val CAPACITY = 2*RATE }
}

/**
 * A visit to the built-in home score. Only HD runs two Vorbis producers.
 * Both advance even with the solo muted. A chip bank catches up instantly
 * at the current frame. The reverse switch keeps the outgoing chip playing
 * until both decoders have reached the same write position.
 */
private class HomeLayer(private val context: Context, reduced:Boolean) {
    private val clock = HomeMix(reduced)
    val frame get() = clock.frame()
    val reduced get() = clock.reduced()
    private var chip: RetroScore? = null
    private var hd: Array<Stem>? = null
    private var preparing = false
    private var changed = false
    private val base = FloatArray(BLOCK*2)
    private val theme = FloatArray(BLOCK*2)
    private val pad = FloatArray(BLOCK*2)

    fun select(bank:RetroScore?, reduced:Boolean) {
        clock.target(reduced)
        if (bank != null) {
            close()
            changed = changed || chip !== bank
            chip = bank
        } else if (hd == null) {
            hd = arrayOf("base","theme").map {
                Stem(context, "audio/chasse_$it.ogg", HomeMix.PERIOD, frame, null).apply { gain = 1f }
            }.toTypedArray()
            preparing = true
        }
    }

    fun hold(held:Boolean) { hd?.forEach { it.hold(held) } }
    fun close() {
        hd?.forEach { it.close() }
        hd = null
    }

    fun render(out:ShortArray, volume:Float, wake:()->Unit):Boolean {
        val cursor = frame
        val stems = hd
        if (stems != null) {
            // Reserve 120 ms before launch. The decoder's producer continues
            // up to two seconds ahead, including across the loop boundary.
            val threshold = cursor + if (preparing) 11L*BLOCK else 0
            check(stems.none { it.failed }) { "Missing home score" }
            val waiting = stems.firstOrNull { !it.ready(threshold) }
            if (waiting == null) {
                if (chip != null) changed = true
                chip = null
                preparing = false
            } else if (chip != null) {
                stems.forEach { it.advance(cursor) }
            } else {
                waiting.await(threshold, wake)
                return false
            }
        }
        base.fill(0f)
        theme.fill(0f)
        val active = chip
        val extra = active?.part(RetroScore.HOME_PAD)
        if (active == null) {
            checkNotNull(stems)[0].mix(base, cursor, 1f)
            stems[1].mix(theme, cursor, 1f)
        } else {
            active.part(RetroScore.HOME).mix(base, cursor, 1f, 1f)
            active.part(RetroScore.HOME_LEAD).mix(theme, cursor, 1f, 1f)
            if (extra != null) {
                pad.fill(0f)
                extra.mix(pad, cursor, 1f, 1f)
            }
        }
        val l = out[out.size-2]
        val r = out.last()
        clock.mix(base, theme, if (extra == null) null else pad, out, volume)
        // Different waveforms at the same phase can jump. Interpolate from
        // the previous sample for 2 ms only when the console itself changes.
        if (changed && cursor != 0L) for (i in 0 until 96) {
            out[2*i] = (l + (out[2*i]-l)*(i+1)/96).toShort()
            out[2*i+1] = (r + (out[2*i+1]-r)*(i+1)/96).toShort()
        }
        changed = false
        return true
    }
}

/** All stem volumes run off one 48 kHz AudioTrack write cursor. */
private class Score(private val context: Context) {
    private val worker = HandlerThread("PlazaScore",Process.THREAD_PRIORITY_AUDIO).apply { start() }
    private val handler = Handler(worker.looper)
    private var output:AudioTrack? = null
    private var home:HomeLayer? = null
    private var dance:PlazaDance? = null
    private var population = -1
    private var reportStart = false
    private var ping:AudioTrack? = null
    private val tracks = mutableMapOf<Int,Stem>()
    private val layers = listOf("00_CORE","01_FACE","02_HAIR","03_EYES","04_NOSE",
        "05_MOUTH","06_ACCESSORIES","07_CLOTHES","08_BODY","09_PROFILE")
    private val hand = listOf("share_drums","share_bass","share_ensemble","share_reading")
    private var mode = -1
    private var profile = 0
    private var bank: RetroScore? = null
    private var bankId = 0

    /** All reads run on the audio worker. A damaged score falls back to native music. */
    private fun bank(id:Int):RetroScore? {
        if (bankId != id) {
            bankId = id
            bank = if (id == 0) null else try {
                RetroScore(context.resources.openRawResource(id))
            } catch (e:Exception) {
                Log.w(TAG,"Cannot load retro score $id",e)
                null
            }
        }
        return bank
    }
    private var monitorId: Int? = null
    private var volume = 0f
    private var frame = 0L
    private var slow = 0L
    private var delay = 0
    private var length = 0
    private var progress = 0
    private var gate = 0
    private val buffer = ShortArray(BLOCK*2)
    private val mix = FloatArray(BLOCK*2)
    private var playing = false
    @Volatile var editorBar = 1
        private set

    private fun open(count:Int, stereo:Boolean = true, rate:Int = RATE, streaming:Boolean = stereo): AudioTrack {
        val layout = if (stereo) AudioFormat.CHANNEL_OUT_STEREO else AudioFormat.CHANNEL_OUT_MONO
        val size = if (streaming) maxOf(count,AudioTrack.getMinBufferSize(RATE,layout,AudioFormat.ENCODING_PCM_16BIT)) else count
        return AudioTrack.Builder().setAudioAttributes(musicAttributes)
            .setAudioFormat(AudioFormat.Builder().setChannelMask(layout).setSampleRate(rate)
                .setEncoding(AudioFormat.ENCODING_PCM_16BIT).build())
            .setBufferSizeInBytes(size)
            .setTransferMode(if (streaming) AudioTrack.MODE_STREAM else AudioTrack.MODE_STATIC).build()
    }

    private fun note(f:Int,duration:Int):ShortArray = ShortArray(duration) { i ->
        val t = 2*PI*i*f/RATE
        val env = min(1.0,i/200.0) * (1.0-i.toDouble()/duration).pow(3.0)
        (5000 * env * (sin(t)+0.23*sin(2*t))).toInt().toShort()
    }

    private fun staticClip(samples:ShortArray, stereo:Boolean):AudioTrack {
        val audio = open(samples.size*2, stereo, streaming=false)
        try {
            check(audio.write(samples,0,samples.size)==samples.size)
            return audio
        } catch(e:Exception) {
            audio.release()
            throw e
        }
    }

    fun tone(id:Int,level:Float,console:Int) {
        handler.post {
            try {
                ping?.release()
                ping = null
                val score = bank(console)
                val data = score?.clip(id) ?: note(intArrayOf(262,330,392,523).getOrElse(id-RetroScore.GAME){392},RATE/4)
                ping = staticClip(data,score != null)
                ping?.setVolume(level)
                ping?.play()
            } catch(e:Exception) { Log.w(TAG,"Game cue",e) }
        }
    }

    fun stopTone() { handler.post { ping?.release(); ping=null } }

    private fun reset() {
        handler.removeCallbacks(pump)
        tracks.values.forEach { it.close() }
        tracks.clear()
        home?.close()
        home = null
        dance = null
        population = -1
        output?.release()
        output = null
        cancelRelease()
        frame = 0
        slow = 0
        playing = false
        mode = -1
        monitorId = null
        length = 0
    }

    private fun add(id:Int, gain:Float) {
        val item = tracks.getOrPut(id) {
            val notes = bank?.part(id)
            when {
                id == 3 -> Stem(context,"art/hand/share_reading.ogg",SLOW,slow,notes)
                id >= 10 -> Stem(context,"art/like_you/${layers[id-10]}.ogg",EDIT,frame,notes)
                else -> Stem(context,"art/hand/${hand[id]}.ogg",FAST,frame,notes)
            }
        }
        item.target = gain
        if (mode == -1) {
            item.gain = gain
            item.from = gain
        }
    }

    private fun transition(next:Int) {
        val editor = next >= 10
        val reading = next == 3
        val tempo = reading || mode == 3 || tracks.containsKey(3)
        if (mode >= 0) {
            if (!editor && reading && 3 !in tracks)
                slow = (((frame%FAST+3840)*4.0/3).roundToLong()-3840+SLOW)%SLOW
            if (!editor && !reading && 0 !in tracks)
                frame = (((slow%SLOW+3840)*.75).roundToLong()-3840+FAST)%FAST
            val eighth = if (editor) EDIT/384.0 else 11250.0
            delay = if (tempo) 0 else ((floor(frame/eighth)+1)*eighth-frame).roundToInt()
            length = if (editor) (2*eighth).roundToInt() else if (tempo) 7680 else if(next==2) 45000 else 22500
            progress = 0
            gate = if (reading) (5625-(frame%5625).toInt()-512).coerceIn(1,3840) else length
        }
        tracks.values.forEach { it.from = it.gain; it.target = 0f }
        if (editor) {
            add(10,1f)
            add(next,1f)
        } else if (reading) add(3,1f) else {
            add(0,1f)
            add(1,1f)
            add(2,if(next==2) 1f else 0f)
        }
        mode = next
        retire()
    }

    private fun retire() {
        // All three fast tracks, including the silent ensemble, run on the
        // same sample cursor for the entire A/B visit.
        tracks.entries.removeAll { (id,s) ->
            val keep = mode in 1..2 && id in 0..2
            (!keep && s.gain == 0f && s.target == 0f).also { if(it) s.close() }
        }
    }

    private fun schedule() {
        handler.removeCallbacks(pump)
        handler.post(pump)
    }

    private fun nextGain(id:Int, stem:Stem):Float {
        if (length==0) return stem.target
        if (progress <= delay) return stem.from
        val t = min(1f,(progress-delay).toFloat() / if (mode==3 && id==0) gate else length)
        if (mode >= 10 && id != 10)
            return sqrt((1-t)*stem.from*stem.from + t*stem.target*stem.target)
        return stem.from + t*t*(3-2*t)*(stem.target-stem.from)
    }

    private val resumeHome: () -> Unit = {
        handler.post { if (playing && mode == 0) schedule() }
    }

    private val pump: Runnable = object:Runnable {
        override fun run() {
            if (!playing || mode < 0) return
            try {
                if (mode == 0 || mode == PLAZA) {
                    val bal = dance
                    if (bal != null) bal.render(buffer,volume)
                    else if (!checkNotNull(home).render(buffer,volume,resumeHome)) return
                    val audio = checkNotNull(output)
                    check(audio.write(buffer,0,buffer.size)==buffer.size)
                    if (audio.playState != AudioTrack.PLAYSTATE_PLAYING) audio.play()
                    if (reportStart) {
                        if (bal != null) {
                            Log.d(TAG,"plaza_playing population=$population tier=${bal.tier()} requested=${bal.requested()} frame=${bal.frame()} voices=${bal.voices()} underruns=${audio.underrunCount}")
                        } else {
                            val layer = checkNotNull(home)
                            Log.d(TAG,"home_playing reduced=${layer.reduced} frame=${layer.frame} underruns=${audio.underrunCount}")
                        }
                        reportStart = false
                    }
                    handler.post(this)
                    return
                }
                if (tracks.values.any { it.failed }) error("Missing score")
                var preparing = false
                for ((id,s) in tracks) {
                    val cursor = if (id==3) slow else frame
                    if (s.ready(cursor)) continue
                    if (s.gain != 0f || length == 0) {
                        s.await(cursor) { handler.post { if (playing) schedule() } }
                        return
                    }
                    preparing = true
                }
                mix.fill(0f)
                // Continue playing the outgoing score during decoder start-up.
                // The new stem catches up to this same advancing write cursor.
                if (!preparing) progress += BLOCK
                else if (mode >= 10) {
                    // The newly decoded layer still enters on a subdivision.
                    delay -= BLOCK
                    if (delay < 0) delay += (EDIT / 384.0).roundToInt()
                }
                for ((id,s) in tracks) {
                    val cursor = if (id==3) slow else frame
                    if (!s.ready(cursor)) {
                        s.advance(cursor)
                        continue
                    }
                    val gain = when {
                        preparing && mode == 3 && id == 0 -> {
                            s.from = maxOf(0f,s.from - BLOCK.toFloat()/gate)
                            s.from
                        }
                        preparing -> s.gain
                        else -> nextGain(id,s)
                    }
                    s.mix(mix,cursor,gain)
                }
                if (length != 0 && progress >= delay+length) {
                    length = 0
                    retire()
                }
                // While the new decoder is preparing, advance its cursor
                // proportionally to tempo, preserving the midpoint mapping.
                frame += if (preparing && mode in 1..2 && tracks[0]?.gain == 0f && 3 in tracks)
                    BLOCK * 3 / 4 else BLOCK
                slow += if (preparing && mode == 3 && tracks[3]?.gain == 0f && 0 in tracks)
                    BLOCK * 4 / 3 else BLOCK
                editorBar = 1 + ((frame%EDIT)*48/EDIT).toInt()
                val gain = volume * if (mode>=10) .708f else .881f
                for (i in buffer.indices) buffer[i]=(mix[i]*gain).toInt().coerceIn(-32768,32767).toShort()
                val audio = checkNotNull(output)
                check(audio.write(buffer,0,buffer.size)==buffer.size)
                if (reportStart && length == 0) {
                    Log.d(TAG,"score_playing mode=$mode underruns=${audio.underrunCount}")
                    reportStart = false
                }
                handler.post(this)
            } catch (e:Exception) {
                Log.e(TAG,"Playback interrupted",e)
                reset()
            }
        }
    }

    /** The clip is uploaded once per preview. Shot changes never rewind it. */
    private fun monitor(data: JSONObject, sound: FilmSound?, audible: Boolean) {
        val id = data.getInt("id")
        if (mode != FILM || monitorId != id) {
            reset()
            if (!audible) return
            val pcm = sound?.pcm(data) ?: return
            if (pcm.isEmpty()) return
            output = open(pcm.size, false, FilmSound.RATE)
            check(output!!.write(pcm, 0, pcm.size) == pcm.size)
            monitorId = id
            mode = FILM
        }
        if (playing == audible) return
        if (audible) output?.play() else output?.pause()
        playing = audible
    }

    fun afterStop(done:()->Unit) { handler.post { done() } }

    // At a change of key, let the current stream ring out briefly. Keep one
    // destination, not a queue of visits. A reversal restores the same clock.
    private var destination: (() -> Unit)? = null
    private var attenuation = 0
    private val release = object : Runnable {
        override fun run() {
            val start = destination
            if (start != null && attenuation == 6) {
                start()
                return
            }
            attenuation = if (start != null) attenuation+1 else max(0,attenuation-1)
            output?.setVolume(1f - attenuation/6f)
            if (attenuation > 0) handler.postDelayed(this, 10L)
        }
    }

    private fun cancelRelease() {
        handler.removeCallbacks(release)
        destination = null
        if (attenuation > 0) output?.setVolume(1f)
        attenuation = 0
    }

    private fun submit(next: Int, audible: Boolean, start: () -> Unit) {
        handler.post {
            if (audible && playing && mode >= 0 && next >= 0 &&
                (mode == PLAZA) != (next == PLAZA) &&
                output?.playState == AudioTrack.PLAYSTATE_PLAYING) {
                if (destination == null && attenuation == 0) {
                    handler.removeCallbacks(release)
                    handler.post(release)
                }
                destination = start
            } else {
                destination = null
                start()
            }
        }
    }

    private fun suspendOutput(stillOnPlaza: Boolean) {
        if (mode == PLAZA && !stillOnPlaza) {
            // A visit may end while muted. Discard its pending tier so that
            // the next district opens at its own population immediately.
            reset()
            return
        }
        handler.removeCallbacks(pump)
        home?.hold(true)
        tracks.values.forEach { it.hold(true) }
        if (playing) output?.pause()
        cancelRelease()
        playing = false
    }

    fun hold(stillOnPlaza: Boolean) { handler.post { suspendOutput(stillOnPlaza) } }

    fun set(next:Int, level:Float, audible:Boolean, film: JSONObject?, sound: FilmSound?,
            console:Int, reduced:Boolean, residents:Int) {
        submit(next,audible) {
            try {
                if (next == FILM && film != null) {
                    monitor(film, sound, audible)
                    return@submit
                }
                if (next == -1) {
                    reset()
                    bank(0)
                    return@submit
                }
                if (!audible) {
                    suspendOutput(next == PLAZA)
                    return@submit
                }
                val sameHome = mode == 0 && next == 0
                val changed = mode != next
                val sameStyle = profile == console
                if (sameHome && playing && sameStyle && home?.reduced == reduced && volume == level) return@submit
                if (mode == PLAZA && !changed && playing && population == residents && volume == level) {
                    // A debug-only transport snapshot on a view change (e.g.
                    // Loupe). No per-frame polling and no playback command.
                    reportStart = Log.isLoggable(TAG,Log.DEBUG)
                    return@submit
                }
                if (!sameHome && (!sameStyle || mode == FILM ||
                    (mode == PLAZA) != (next == PLAZA) ||
                    (mode >= 10) != (next >= 10) || (mode == 0) != (next == 0))) reset()
                profile = console
                val score = bank(console)
                volume = level
                if (changed || !playing || sameHome) reportStart = Log.isLoggable(TAG,Log.DEBUG)
                if (next == 0) {
                    val layer = home ?: HomeLayer(context,reduced).also { home = it }
                    layer.select(score, reduced)
                    mode = 0
                } else if (next == PLAZA) {
                    val bal = dance
                    if (bal == null) {
                        dance = context.resources.openRawResource(R.raw.neighbors).use {
                            PlazaDance(it, residents)
                        }
                    } else if (population != residents) {
                        bal.setPopulation(residents)
                        reportStart = Log.isLoggable(TAG,Log.DEBUG)
                    }
                    population = residents
                    mode = PLAZA
                } else if (mode != next) transition(next)
                val unprimed = output == null && (next == 0 || next == PLAZA)
                if (output == null) output = open(BLOCK*4*9)
                if (!playing) {
                    playing = true
                    tracks.values.forEach { it.hold(false) }
                    home?.hold(false)
                    if (!unprimed) output?.play()
                    schedule()
                } else if (changed || (sameHome && !sameStyle)) {
                    // A fast switch can retire the stem whose decoder was
                    // expected to wake the mixer. Recheck the new set now.
                    schedule()
                }
                if(score!=null && Log.isLoggable(TAG,Log.DEBUG)) {
                    Log.d(TAG,"retro_playing profile=${context.resources.getResourceEntryName(console)} mode=$mode voices=${score.voices}")
                }
            } catch (e:Exception) {
                Log.e(TAG,"Cannot start score",e)
                reset()
            }
        }
    }
    fun destroy() {
        handler.post {
            reset()
            ping?.release()
            worker.quitSafely()
        }
    }
}
