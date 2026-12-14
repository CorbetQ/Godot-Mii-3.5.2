package fr.corbetq.plaza

import android.app.Activity
import android.content.ContentValues
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import android.provider.MediaStore
import android.util.Base64
import androidx.core.content.FileProvider
import com.google.zxing.*
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.integration.android.IntentIntegrator
import com.google.zxing.qrcode.QRCodeReader
import com.google.zxing.qrcode.QRCodeWriter
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.*
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors
import java.util.zip.ZipInputStream
import java.util.zip.ZipOutputStream
import java.util.zip.ZipEntry

class Plaza(godot: Godot): GodotPlugin(godot) {
    private val worker = Executors.newSingleThreadExecutor()
    private var mode = ""
    private var output = ByteArray(0)
    override fun getPluginName() = "Plaza"
    override fun getPluginSignals() = setOf(SignalInfo("received", String::class.java, String::class.java))
    private fun send(kind:String, str:String="") = emitSignal("received", kind, str)
    private fun encode(bytes:ByteArray) = Base64.encodeToString(bytes, Base64.NO_WRAP)
    private fun safe(block:()->Unit) {
        try { block() } catch (e:Exception) { send("error", "Opération impossible ou données invalides") }
    }

    @UsedByGodot
    fun pick(type: String) {
        val a = activity ?: return
        mode = type
        runOnUiThread { safe {
            if (type=="camera") {
                IntentIntegrator(a).setDesiredBarcodeFormats(IntentIntegrator.QR_CODE)
                    .setPrompt("Place le QR dans le cadre").setBeepEnabled(false)
                    .setOrientationLocked(false).initiateScan()
            } else {
                a.startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    this.type = if (type=="image") "image/*" else "*/*"
                }, 804)
            }
        } }
    }

    @UsedByGodot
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
                val uri=FileProvider.getUriForFile(a,"fr.corbetq.plaza.share",file)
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

    @UsedByGodot
    fun makeqr(text:String):String {
        val bits=QRCodeWriter().encode(text,BarcodeFormat.QR_CODE,760,760)
        val px=IntArray(bits.width*bits.height) { if(bits[it%bits.width,it/bits.width]) 0xff172332.toInt() else -1 }
        val image=Bitmap.createBitmap(px,bits.width,bits.height,Bitmap.Config.ARGB_8888)
        return ByteArrayOutputStream().use { image.compress(Bitmap.CompressFormat.PNG,100,it); image.recycle(); encode(it.toByteArray()) }
    }

    private fun qr(text:String, data:ByteArray?) {
        when {
            text.startsWith("MP1:") -> send("code",text)
            data!=null && data.size==112 -> send("avatar",encode(Legacy.decode(data)))
            else -> send("error","QR non reconnu")
        }
    }

    private fun readImage(bytes:ByteArray) {
        val opts=BitmapFactory.Options().apply { inJustDecodeBounds=true }
        BitmapFactory.decodeByteArray(bytes,0,bytes.size,opts)
        while (maxOf(opts.outWidth,opts.outHeight)/opts.inSampleSize>2200) opts.inSampleSize*=2
        opts.inJustDecodeBounds=false
        val b=checkNotNull(BitmapFactory.decodeByteArray(bytes,0,bytes.size,opts))
        val w=b.width
        val h=b.height
        val pixels=IntArray(w*h)
        b.getPixels(pixels,0,w,0,0,w,h)
        b.recycle()
        val src=BinaryBitmap(HybridBinarizer(RGBLuminanceSource(w,h,pixels)))
        val result=QRCodeReader().decode(src,mapOf(DecodeHintType.TRY_HARDER to true))
        val chunks=result.resultMetadata?.get(ResultMetadataType.BYTE_SEGMENTS) as? List<*>
        qr(result.text,chunks?.firstOrNull() as? ByteArray)
    }

    private fun pack(data:java.io.InputStream) {
        val file=File(checkNotNull(activity).filesDir,"incoming.zip")
        var count=0
        var total=0L
        val names=mutableSetOf<String>()
        ZipInputStream(data.buffered()).use { input ->
            ZipOutputStream(file.outputStream().buffered()).use { out ->
                val buffer=ByteArray(32768)
                while(true) {
                    val entry=input.nextEntry ?: break
                    require(++count<25000)
                    val name=entry.name.substringAfterLast('/')
                    val accept=name.matches(Regex("[A-Za-z0-9_]+[.](glb|png)")) &&
                        entry.name.contains("AFLResHigh_2_3_") && names.add(name)
                    if(accept) out.putNextEntry(ZipEntry(name))
                    var size=0
                    while(true) {
                        val n=input.read(buffer)
                        if(n<0) break
                        total+=n
                        size+=n
                        require(total<450_000_000L && size<40_000_000)
                        if(accept) out.write(buffer,0,n)
                    }
                    if(accept) out.closeEntry()
                }
            }
        }
        send("pack",file.absolutePath)
    }

    override fun onMainActivityResult(requestCode:Int,resultCode:Int,data:Intent?) {
        if(resultCode!=Activity.RESULT_OK || data==null) return
        val resolver=activity?.contentResolver ?: return
        val operation=mode
        worker.execute { safe {
            when(requestCode) {
                805 -> {
                    checkNotNull(resolver.openOutputStream(checkNotNull(data.data))).use { it.write(output) }
                    output=ByteArray(0)
                    send("info","Fichier enregistré")
                }
                804 -> checkNotNull(resolver.openInputStream(checkNotNull(data.data))).use { input ->
                    if(operation=="pack") pack(input)
                    else {
                        val cap=if(operation=="image") 20_000_000 else 5_000_000
                        val buf=ByteArray(32768)
                        val bytes=ByteArrayOutputStream()
                        while(true) {
                            val n=input.read(buf)
                            if(n<0) break
                            require(bytes.size()+n<=cap)
                            bytes.write(buf,0,n)
                        }
                        if(operation=="image") readImage(bytes.toByteArray())
                        else send(operation,encode(bytes.toByteArray()))
                    }
                }
                IntentIntegrator.REQUEST_CODE -> qr(data.getStringExtra("SCAN_RESULT") ?: "",data.getByteArrayExtra("SCAN_RESULT_BYTE_SEGMENTS_0"))
            }
        } }
    }
}
