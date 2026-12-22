package fr.corbetq.plaza

import android.graphics.Canvas
import android.view.Gravity
import android.view.View
import android.widget.FrameLayout
import android.widget.ImageButton
import android.widget.LinearLayout
import com.journeyapps.barcodescanner.CameraPreview
import com.journeyapps.barcodescanner.CaptureActivity
import com.journeyapps.barcodescanner.DecoratedBarcodeView
import kotlin.math.roundToInt

/** Keep the capture manager and the preview camera at their original
 * resolution. Draw the brackets once, in the coordinates of the decoder. */
class PixelScanner : CaptureActivity() {
    override fun initializeContent():DecoratedBarcodeView {
        val theme=PixelTheme.from(this,intent.getStringExtra("palette").orEmpty(),
            intent.getBooleanExtra("night",false)) ?: return super.initializeContent()
        val p=theme.palette
        fun dp(n:Int)=(n*resources.displayMetrics.density).roundToInt()
        val scan=DecoratedBarcodeView(this)
        val frame=theme.panel(0,PixelTheme.Part.VIEW)
        scan.viewFinder.visibility=View.GONE
        val border=object:View(this){
            override fun onDraw(canvas:Canvas) {
                val area=scan.barcodeView.framingRect ?: return
                frame.bounds=area
                frame.draw(canvas)
            }
        }
        scan.addView(border,FrameLayout.LayoutParams(-1,-1))
        scan.barcodeView.addStateListener(object:CameraPreview.StateListener {
            override fun previewSized()=border.invalidate()
            override fun previewStarted()=border.invalidate()
            override fun previewStopped()=border.invalidate()
            override fun cameraClosed()=Unit
            override fun cameraError(e:Exception)=Unit
        })
        val root=LinearLayout(this).apply {
            orientation=LinearLayout.VERTICAL
            background=theme.backdrop
        }
        val toolbar=LinearLayout(this).apply {
            gravity=Gravity.CENTER_VERTICAL
            background=theme.panel(p.primary,PixelTheme.Part.BANNER)
            setPadding(dp(6),dp(6),dp(6),dp(10))
        }
        toolbar.addView(ImageButton(this).apply {
            contentDescription="Retour"
            background=theme.panel(p.card)
            setImageDrawable(PixelIcons.drawable(theme.style,"back",p.ink,dp(22)))
            setOnClickListener{finish()}
        },dp(48),dp(48))
        val status=scan.statusView
        scan.removeView(status)
        status.textSize=16f
        PixelType.apply(status,theme.style,true)
        status.setTextColor(p.onPrimary)
        status.setPadding(dp(12),0,dp(6),0)
        toolbar.addView(status,LinearLayout.LayoutParams(0,-2,1f))
        root.addView(toolbar,-1,-2)
        root.addView(scan,LinearLayout.LayoutParams(-1,0,1f))
        androidx.core.view.WindowCompat.setDecorFitsSystemWindows(window,false)
        androidx.core.view.ViewCompat.setOnApplyWindowInsetsListener(root){v,insets ->
            val bars=insets.getInsets(androidx.core.view.WindowInsetsCompat.Type.systemBars() or
                androidx.core.view.WindowInsetsCompat.Type.displayCutout())
            v.setPadding(bars.left,bars.top,bars.right,bars.bottom)
            insets
        }
        setContentView(root)
        return scan
    }
}
