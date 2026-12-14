package fr.corbetq.plaza

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import androidx.core.content.FileProvider
import java.io.File
import java.io.InputStream
import java.io.IOException
import java.net.URL
import java.security.MessageDigest
import javax.net.ssl.HttpsURLConnection

/** Only the stable APK on the project's release page is eligible. */
internal class Update(private val activity: Activity, private val event: (String,String) -> Unit) {
    private val dir = File(activity.cacheDir,"updates")
    private val apk = File(dir,"Plaza.apk")
    @Volatile private var canceled = false

    fun cancel() { canceled = true }

    fun fetch(version: String, digest: String, size: Int) {
        try {
            require(version.matches(Regex("""[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}""")))
            require(size in 1..MAX_SIZE && digest.matches(Regex("[a-f0-9]{64}")))
            dir.mkdirs()
            apk.delete()
            if (dir.usableSpace < size + 8L * 1024 * 1024) {
                event("failed","Espace insuffisant pour le téléchargement.")
                return
            }
            val connection = URL("https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/download/v$version/MiiPlaza-$version.apk")
                .openConnection() as HttpsURLConnection
            try {
                connection.connectTimeout = 15000
                connection.readTimeout = 30000
                connection.setRequestProperty("User-Agent","MiiPlaza-Android")
                connection.setRequestProperty("Accept-Encoding","identity")
                if (connection.responseCode != 200 || connection.url.protocol!="https") throw IOException()
                connection.inputStream.use { input ->
                    copyVerified(input,apk,size,digest) { percent ->
                        if (canceled) throw IOException()
                        event("progress",percent.toString())
                    }
                }
            } finally { connection.disconnect() }
            require(!canceled && matchesInstalledApp(version))
            apk.setReadOnly()
            event("ready","")
        } catch (_:Exception) {
            apk.delete()
            event("failed",if (canceled) "Téléchargement annulé." else "Téléchargement ou vérification de l’APK impossible.")
        }
    }

    @Suppress("DEPRECATION")
    private fun matchesInstalledApp(version:String):Boolean {
        val pm = activity.packageManager
        val current = pm.getPackageInfo(activity.packageName,PackageManager.GET_SIGNATURES)
        val candidate = pm.getPackageArchiveInfo(apk.absolutePath,PackageManager.GET_SIGNATURES) ?: return false
        val signatures = current.signatures ?: return false
        return candidate.packageName==current.packageName && candidate.versionName==version &&
            candidate.versionCode>current.versionCode && signatures.isNotEmpty() &&
            signatures.contentEquals(candidate.signatures)
    }

    fun install() {
        try {
            if (!apk.isFile) return event("failed","Télécharge à nouveau la mise à jour.")
            if (!activity.packageManager.canRequestPackageInstalls()) {
                event("permission","")
                activity.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:"+activity.packageName)))
                return
            }
            val uri = FileProvider.getUriForFile(activity,activity.packageName+".share",apk)
            activity.startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri,"application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
        } catch (_:Exception) {
            event("failed","Installation indisponible. Utilise la page GitHub.")
        }
    }

    companion object {
        const val MAX_SIZE = 256 * 1024 * 1024

        fun copyVerified(input:InputStream, file:File, size:Int, expected:String, progress:(Int)->Unit) {
            require(size in 1..MAX_SIZE)
            val hash = MessageDigest.getInstance("SHA-256")
            val buffer = ByteArray(65536)
            var total = 0
            var last = -1
            file.outputStream().use { out ->
                while (true) {
                    val count = input.read(buffer)
                    if (count < 0) break
                    total += count
                    require(total <= size)
                    hash.update(buffer,0,count)
                    out.write(buffer,0,count)
                    val percent = (total*100L/size).toInt()
                    if (percent!=last) {
                        progress(percent)
                        last=percent
                    }
                }
            }
            require(total==size && hash.digest().joinToString("") { "%02x".format(it) }==expected)
        }
    }
}
