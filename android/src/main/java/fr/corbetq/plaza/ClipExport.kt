package fr.corbetq.plaza

import android.app.Activity
import android.app.AlertDialog
import android.content.ClipData
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.widget.ProgressBar
import android.widget.Toast
import androidx.core.content.FileProvider
import org.json.JSONObject
import java.io.File

/**
 * Render one frame at a time at the encoder's native resolution. Only PCM
 * explicitly imported into the film is passed to the AAC encoder.
 */
internal class ClipExport(private val activity: Activity, private val pictures: Pictures) {
    val sound = FilmSound()
    @Volatile private var generation = 0
    private var dialog: AlertDialog? = null

    fun cancel() {
        generation++
        dialog?.dismiss()
        dialog = null
    }

    fun start(arg: String) {
        if (dialog != null || activity.isFinishing || activity.isDestroyed) return
        val job = runCatching { JSONObject(arg) }.getOrNull() ?: return
        val cuts = job.optJSONArray("shots") ?: return
        if (cuts.length() !in 1..3) return
        val gif = job.optString("format") == "gif"
        val extension = if (gif) ".gif" else ".mp4"
        val mime = if (gif) "image/gif" else "video/mp4"
        val token = ++generation
        val bar = ProgressBar(activity, null, android.R.attr.progressBarStyleHorizontal)
        val padding = (activity.resources.displayMetrics.density * 24).toInt()
        bar.setPadding(padding, padding, padding, padding)
        val modal = AlertDialog.Builder(activity)
            .setTitle(if (gif) "Création du GIF" else "Création de la vidéo")
            .setView(bar)
            .setNegativeButton("Annuler") { _, _ -> cancel() }
            .setOnCancelListener { cancel() }
            .show()
        PixelTheme.current(activity)?.dialog(modal)
        dialog = modal
        pictures.export {
            var output: File? = null
            val result = runCatching {
                val scenes = List(cuts.length()) { cuts.getJSONObject(it) }
                val lengths = scenes.map { it.getJSONObject("track").getInt("duration") * 15 }
                val frames = lengths.sum()
                require(lengths.all { it in 15..180 } && frames <= 180)
                val dir = File(activity.cacheDir, "share").apply { mkdirs() }
                val yesterday = System.currentTimeMillis() - 86_400_000L
                dir.listFiles()?.filter { it.name.startsWith("Plaza-video-") && it.lastModified() < yesterday }
                    ?.forEach { it.delete() }
                val file = File.createTempFile("Plaza-video-", extension, dir)
                output = file
                val movie: ClipWriter = if (gif) GifMovie(file, token) else {
                    val metadata = job.optJSONObject("film_audio")
                    val pcm = metadata?.let {
                        require(it.getInt("duration") * FilmSound.FPS == frames)
                        sound.pcm(it).also { data -> require(data.isNotEmpty()) }
                    } ?: ByteArray(0)
                    Movie(file, token, pcm)
                }
                movie.use {
                    var index = 0
                    scenes.forEachIndexed { k, scene ->
                        val spec = scene.toString()
                        repeat(lengths[k]) { local ->
                            check(generation == token)
                            val image = pictures.render(spec, movie.size, local / 15f)
                            try {
                                append(movie, index, image, scene.optString("caption"), index + 1 == frames)
                            } finally {
                                image.recycle()
                            }
                            index++
                            if (index % 3 == 0 || index == frames) {
                                val progress = index * 100 / frames
                                activity.runOnUiThread { if (generation == token) bar.progress = progress }
                            }
                        }
                    }
                }
                check(file.length() > 0)
                val uri = FileProvider.getUriForFile(activity, activity.packageName + ".share", file)
                Intent(Intent.ACTION_SEND).setType(mime).apply {
                    putExtra(Intent.EXTRA_STREAM, uri)
                    clipData = ClipData.newRawUri("Mii Plaza", uri)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
            }
            if (result.isFailure) output?.delete()
            activity.runOnUiThread {
                if (token != generation || activity.isFinishing || activity.isDestroyed) {
                    output?.delete()
                } else {
                    modal.dismiss()
                    dialog = null
                    runCatching {
                        activity.startActivity(Intent.createChooser(result.getOrThrow(), "Partager mon film"))
                    }.onFailure {
                        output?.delete()
                        Toast.makeText(activity, "Impossible d’exporter le film dans ce format.", Toast.LENGTH_LONG).show()
                    }
                }
            }
        }
    }

    private fun append(movie: ClipWriter, index: Int, source: Bitmap, caption: String, last: Boolean) {
        val bitmap = if (source.isMutable || caption.isBlank()) source
            else source.copy(Bitmap.Config.ARGB_8888, true)
        try {
            if (caption.isNotBlank()) {
                val canvas = Canvas(bitmap)
                canvas.scale(bitmap.width / 480f, bitmap.height / 480f)
                val pen = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    textAlign = Paint.Align.CENTER
                    typeface = Typeface.DEFAULT_BOLD
                    color = 0x99000000.toInt()
                    textSize = 26f
                }
                canvas.drawRect(0f, 418f, 480f, 471f, pen)
                pen.color = Color.WHITE
                if (pen.measureText(caption) > 440f) pen.textSize *= 440f / pen.measureText(caption)
                canvas.drawText(caption, 240f, 451f, pen)
            }
            movie.append(index, bitmap, last)
        } finally {
            if (bitmap !== source) bitmap.recycle()
        }
    }
}
