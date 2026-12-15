package fr.corbetq.plaza

import androidx.core.content.FileProvider
import org.godotengine.godot.GodotActivity

class MainActivity : GodotActivity() {
    // Consume this flag before the renderer starts. A driver crash cannot
    // prevent the next launch using the regular compatibility renderer.
    private val trial by lazy {
        val prefs=getSharedPreferences("renderer", MODE_PRIVATE)
        prefs.getBoolean("once",false) && prefs.edit().remove("once").commit()
    }
    override fun getCommandLine(): MutableList<String> = super.getCommandLine().toMutableList().apply {
        if (trial) addAll(listOf("--rendering-method","mobile","--rendering-driver","vulkan"))
    }
}
class ShareProvider : FileProvider()
