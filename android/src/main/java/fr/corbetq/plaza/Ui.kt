package fr.corbetq.plaza

import android.app.Activity
import android.app.Dialog
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.*
import android.graphics.drawable.*
import android.os.Build
import android.text.TextUtils
import android.util.Base64
import android.util.TypedValue
import android.view.*
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.inputmethod.EditorInfo
import android.widget.*
import org.json.JSONObject
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Native view layer for the pages owned by Rust. Only presentation state (scroll
 * offsets, keyboard and gestures) lives here. The GL stage stays attached while
 * the controls around it are replaced, including on orientation changes.
 */
class Ui(
    private val activity: Activity,
    stage: View,
    private val send: (String, String) -> Unit
) {
    var thumbnail: ((ImageView, JSONObject) -> Unit)? = null

    private val fonts = activity.assets
    private val bold = Typeface.createFromAsset(fonts, "art/Bold.ttf")
    private val regular = Typeface.createFromAsset(fonts, "art/Regular.ttf")
    internal var pixels: PixelTheme? = null
        private set
    private var skin: ConsoleSkin? = null
    private val actionInk get() = skin?.onPrimary ?: Color.WHITE
    private val boldFace get() = pixels?.let { PixelType.face(activity,it.style,true) } ?: bold
    private val bodyFace get() = pixels?.let { PixelType.face(activity,it.style,false) } ?: regular
    private val symbols = mutableMapOf<String, Bitmap?>()
    private val config get() = activity.resources.configuration
    private val wide get() = config.orientation == Configuration.ORIENTATION_LANDSCAPE
    private val margin get() = if (config.screenWidthDp < 350) 12 else 18
    private fun dp(value: Int) = (value * activity.resources.displayMetrics.density).roundToInt()

    private var dark = false
    private var reading = false
    private var contrast = false
    private val paper get() = skin?.paper ?: if (dark) 0xff19151e.toInt() else 0xfffff9f8.toInt()
    private val card get() = skin?.card ?: if (dark) 0xff292330.toInt() else Color.WHITE
    private val ink get() = skin?.ink ?: if (dark) 0xfffff5f8.toInt() else 0xff302134.toInt()
    private val muted get() = if (contrast) ink else skin?.muted ?: if (dark) 0xffcbbccf.toInt() else 0xff715e73.toInt()
    private val edge get() = if (contrast) muted else skin?.edge ?: if (dark) 0xff413746.toInt() else 0xffefe3e6.toInt()
    private var accent = 0xffc41048.toInt()
    private var blush = 0xffffe7ed.toInt()
    private var raspberry = 0xffcb1148.toInt()

    private fun theme(page: JSONObject) {
        dark = page.optBoolean("dark")
        reading = page.optBoolean("reading")
        contrast = page.optBoolean("contrast")
        val style = page.optJSONObject("settings")?.optString("style").orEmpty()
        if (style != pixels?.style || dark != pixels?.night) pixels=PixelTheme.from(activity,style,dark)
        skin = ConsoleSkin.find(style, dark)
        scroll.overScrollMode=if(pixels==null)View.OVER_SCROLL_IF_CONTENT_SCROLLS else View.OVER_SCROLL_NEVER
        skin?.let {
            accent = if (contrast) it.ink else it.accent
            blush = it.selected
            raspberry = it.primary
            return
        }
        val hex = page.optString("accent").trimStart('#')
        val raw = if (hex == "e41c36" || hex.length != 6) 0xffd8164e.toInt()
            else runCatching { Color.parseColor("#$hex") }.getOrDefault(0xffd8164e.toInt())
        // Darken bright custom colours enough to keep white toolbar text legible.
        raspberry = raw
        while (Color.luminance(raspberry) > if (contrast) .10f else .17f)
            raspberry = androidx.core.graphics.ColorUtils.blendARGB(raspberry, Color.BLACK, .08f)
        accent = if (dark) androidx.core.graphics.ColorUtils.blendARGB(raw, Color.WHITE, .62f)
            else androidx.core.graphics.ColorUtils.blendARGB(raspberry, Color.BLACK, .10f)
        blush = androidx.core.graphics.ColorUtils.blendARGB(card, raw, if (dark) .20f else .10f)
    }

    private fun row() = LinearLayout(activity).apply {
        gravity = Gravity.CENTER_VERTICAL
    }
    private fun column() = LinearLayout(activity).apply { orientation = LinearLayout.VERTICAL }
    private fun size(w: Int = MATCH_PARENT, h: Int = WRAP_CONTENT, weight: Float = 0f) =
        LinearLayout.LayoutParams(w, h, weight)
    private fun fill() = size(0, WRAP_CONTENT, 1f)
    private fun View.inset(x: Int, y: Int) = setPadding(dp(x), dp(y), dp(x), dp(y))

    private val base = column()
    val root: View get() = base
    private val header = row()
    private val middle = row()
    private val footer = row()
    private val grip = row()
    // The Rust page arrives asynchronously. Do not start a full-window
    // surface only to synchronously resize it to the portrait on first layout.
    private val frame = FrameLayout(activity).apply { visibility = View.GONE }
    private val panel = FrameLayout(activity)
    private val arrival = Arrival(stage)
    private val scroll = ScrollView(activity)
    private val list = column()
    private var pageId = ""
    private var panelDp = 0
    private var dialog: Dialog? = null

    init {
        base.addView(header, size())
        base.addView(middle, size(MATCH_PARENT, 0, 1f))
        base.addView(grip, size())
        base.addView(footer, size())
        middle.addView(frame)
        middle.addView(scroll)
        frame.addView(panel)
        panel.addView(stage, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        panel.addView(arrival, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        scroll.isVerticalScrollBarEnabled = false
        scroll.addView(list, FrameLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT, Gravity.CENTER_HORIZONTAL))
    }

    private fun shape(color: Int, radius: Int, stroke: Int? = null, line: Int = 1):Drawable =
        pixels?.panel(color,when {
            line>1 -> PixelTheme.Part.ACTIVE
            stroke==null && radius>0 -> PixelTheme.Part.CHIP
            else -> PixelTheme.Part.TILE
        },stroke ?: edge) ?: GradientDrawable().apply {
            val palette = skin
            cornerRadius = dp(minOf(radius, palette?.radius ?: radius)).toFloat()
            if (palette?.gloss == true && color == card && stroke != null) {
                val shade = androidx.core.graphics.ColorUtils.blendARGB(card, edge, .16f)
                orientation = GradientDrawable.Orientation.TOP_BOTTOM
                colors = intArrayOf(card, card, shade)
            } else setColor(color)
            if (stroke != null) setStroke(dp(if (palette?.pixel == true) maxOf(line, 2) else line), stroke)
        }

    private fun berry(radius: Int): Drawable {
        val palette = skin
        if (palette != null && !palette.gloss) {
            return shape(raspberry, radius, if (palette.pixel) ink else null)
        }
        val shade = androidx.core.graphics.ColorUtils.blendARGB(raspberry, Color.BLACK, .09f)
        if (palette != null) {
            return GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(raspberry, raspberry, shade, raspberry)).apply {
                cornerRadius = dp(minOf(radius,palette.radius)).toFloat()
                setStroke(dp(1), edge)
            }
        }
        return GradientDrawable(GradientDrawable.Orientation.TL_BR,
            intArrayOf(raspberry, shade)).apply { cornerRadius = dp(radius).toFloat() }
    }

    private fun ripple(view: View, surface: Drawable, light: Boolean = false) {
        val shade = if (light) 0x40ffffff else (accent and 0xffffff) or 0x24000000
        view.background = if(pixels!=null) surface else RippleDrawable(ColorStateList.valueOf(shade), surface, null)
        view.isFocusable = true
    }

    private fun label(value: String, sp: Int, color: Int = ink, heavy: Boolean = true) =
        TextView(activity).apply {
            text = value
            textSize = if (reading) sp * 1.16f else sp.toFloat()
            setTextColor(color)
            typeface = if (heavy) boldFace else bodyFace
            pixels?.let { PixelType.apply(this,it.style,heavy) }
            includeFontPadding = false
            gravity = Gravity.CENTER_VERTICAL or Gravity.START
            textDirection = View.TEXT_DIRECTION_FIRST_STRONG
            hyphenationFrequency = android.text.Layout.HYPHENATION_FREQUENCY_NONE
        }

    private fun TextView.limit(lines: Int) {
        maxLines = lines
        ellipsize = TextUtils.TruncateAt.END
    }

    private fun icon(name: String, px: Int, color: Int) = ImageView(activity).apply {
        val sprite=pixels?.let { PixelIcons.drawable(it.style,name,color,dp(px)) }
        if(sprite!=null){
            scaleType=ImageView.ScaleType.FIT_XY
            setImageDrawable(sprite)
        }else{
            val bitmap = symbols.getOrPut(name) {
                runCatching { fonts.open("art/rouge/$name.png").use { BitmapFactory.decodeStream(it) } }.getOrNull()
            }
            setImageBitmap(bitmap)
            setColorFilter(color, PorterDuff.Mode.SRC_IN)
        }
        layoutParams = size(dp(px), dp(px))
        importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
    }

    private fun chipIcon(name: String, side: Int, fill: Int = blush, tint: Int = accent) =
        icon(name, side, tint).apply {
            if(pixels!=null)inset(1,1)
            else {
                background = shape(fill, side / 2)
                inset(side / 5, side / 5)
            }
        }

    // Optical stroke weights match the filled 48-unit monochrome icon set.
    private fun mark(check: Boolean, color: Int, back: Boolean = false): View =
        if(pixels!=null)icon(if(check)"check" else if(back)"back" else "next",20,color)
        else object : View(activity) {
            private val pen = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                this.color = color
                style = Paint.Style.STROKE
                strokeCap = Paint.Cap.ROUND
                strokeJoin = Paint.Join.ROUND
                strokeWidth = if (back) 2.8f else 2.3f
            }
            private val line = Path().apply {
                if (check) {
                    moveTo(5f, 12f); lineTo(10f, 17f); lineTo(19f, 7f)
                } else {
                    moveTo(9f, 5f); lineTo(16f, 12f); lineTo(9f, 19f)
                }
            }
            override fun onDraw(canvas: Canvas) {
                canvas.scale(width / 24f, height / 24f)
                if (back) canvas.rotate(180f, 12f, 12f)
                canvas.drawPath(line, pen)
            }
        }

    private fun View.click(label: String, callback: () -> Unit) {
        if (label.isNotBlank()) contentDescription = label
        isFocusable = true
        importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_YES
        setOnClickListener { callback() }
    }

    private fun emit(data: JSONObject, value: String = data.optString("arg")) {
        val action = data.optString("action")
        if (action.isNotEmpty()) send(action, value)
    }

    private fun top(page: JSONObject) {
        header.removeAllViews()
        // The title bar is the console's primary surface. Clear it when
        // returning to Satin so reused views never retain a previous skin.
        header.background = pixels?.panel(raspberry,PixelTheme.Part.BANNER) ?: if (skin != null) berry(0) else null
        header.inset(margin, if (wide) 4 else if(pixels!=null) 9 else 7)
        val back = page.optBoolean("back", true)
        val home = pageId == "home"
        if (back) {
            val control = FrameLayout(activity)
            ripple(control, shape(card, 24, edge))
            control.addView(mark(false, ink, true), FrameLayout.LayoutParams(dp(24), dp(24), Gravity.CENTER))
            control.click("Retour") { send("back", "") }
            header.addView(control, size(dp(48), dp(48)))
        } else {
            header.addView(icon("brand", 44, actionInk).apply {
                if(pixels==null) {
                    background = berry(15)
                    inset(6, 6)
                }
            })
        }
        val copy = column()
        val title = label(page.optString("title"), if (wide) 21 else if (home) 26 else 23,
            if (skin != null) actionInk else ink)
        title.limit(2)
        if (Build.VERSION.SDK_INT >= 28) title.isAccessibilityHeading = true
        copy.addView(title)
        val subtitle = page.optString("subtitle")
        val split = if (home) subtitle.split('•', '·', limit = 2) else listOf(subtitle)
        if (split.first().isNotBlank()) copy.addView(label(split.first().trim(), 13, if (skin != null) actionInk else muted, false).apply { limit(2) })
        header.addView(copy, fill().apply { marginStart = dp(12) })
        if (split.size == 2) {
            val badge = row()
            badge.background = shape(card, 20, edge)
            badge.inset(12, 8)
            badge.addView(icon("star", 20, skin?.accent ?: 0xffe89000.toInt()))
            val count = split.last().trim()
            badge.addView(label(count.substringBefore(" "), 15), size(WRAP_CONTENT).apply { marginStart = dp(6) })
            badge.contentDescription = count
            header.addView(badge, size(WRAP_CONTENT))
        }
    }

    private var expanded = false
    private fun navigation(active: String, collapsible:Boolean) {
        grip.removeAllViews()
        if (!collapsible || active.isEmpty()) expanded=false
        grip.visibility=if(collapsible && active.isNotEmpty()) View.VISIBLE else View.GONE
        if(grip.visibility==View.VISIBLE){
            grip.gravity=Gravity.CENTER
            val handle = row()
            handle.gravity=Gravity.CENTER
            if(pixels!=null)handle.addView(icon(if(expanded)"down" else "up",20,accent))
            else handle.addView(View(activity).apply { background=shape(accent,3) },size(dp(34),dp(4)))
            handle.addView(label(if(expanded) "Replier" else "Navigation",13,ink),size(WRAP_CONTENT).apply{marginStart=dp(12)})
            grip.addView(handle,size(dp(166),dp(42)))
            grip.minimumHeight=dp(48)
            ripple(grip,shape(card,0))
            grip.click(if(expanded) "Replier la navigation" else "Afficher la navigation") {
                expanded=!expanded
                navigation(active,true)
            }
        }
        footer.removeAllViews()
        footer.visibility = if (active.isEmpty() || (collapsible && !expanded)) View.GONE else View.VISIBLE
        if (active.isEmpty()) return
        footer.background=pixels?.panel(card,PixelTheme.Part.RAIL) ?: ColorDrawable(card)
        footer.elevation = if (skin?.pixel == true) 0f else dp(5).toFloat()
        footer.inset(4, if (wide) 3 else 5)
        if(pixels!=null)footer.setPadding(dp(3),dp(8),dp(3),dp(4))
        val entries = listOf(
            Triple("home", "home", "Accueil"), Triple("library", "library", "Bibliothèque"),
            Triple("new", "plus", "Créer"), Triple("share", "share", "Partage"),
            Triple("settings", "settings", "Réglages")
        )
        for ((key, symbol, name) in entries) {
            val current = active == key
            val tone = if (current) accent else muted
            val item = if (wide && config.screenWidthDp >= 720) row() else column()
            val horizontal = item.orientation == LinearLayout.HORIZONTAL
            item.gravity = Gravity.CENTER
            item.minimumHeight = dp(if (wide) 48 else 58)
            item.isSelected = current
            ripple(item, shape(if (current) blush else Color.TRANSPARENT, 18,
                if (current && skin != null) accent else null, if(current && pixels!=null)2 else 1))
            val icon = icon(symbol, if (key == "new") 30 else 24,
                if (key == "new") if (dark || skin != null) accent else raspberry else tone)
            item.addView(icon)
            val text = label(name, 12, tone)
            text.gravity = Gravity.CENTER
            text.limit(1)
            text.setAutoSizeTextTypeUniformWithConfiguration(9, 12, 1, TypedValue.COMPLEX_UNIT_SP)
            item.addView(text, size(if (horizontal) WRAP_CONTENT else MATCH_PARENT).apply {
                if (horizontal) marginStart = dp(5) else topMargin = dp(3)
            })
            item.click(name) { send("go", key) }
            footer.addView(item, size(0, WRAP_CONTENT, if (key == "library") 1.24f else 1f))
        }
    }

    /** Keep the scene fixed above the controls, or to their left in landscape. */
    private fun scene(page: JSONObject) {
        val spec = page.optJSONObject("scene")
        val split = wide && spec != null
        middle.orientation = if (split) LinearLayout.HORIZONTAL else LinearLayout.VERTICAL
        frame.visibility = if (spec == null) View.GONE else View.VISIBLE
        scroll.layoutParams = if (split) size(0, MATCH_PARENT, 1.16f) else size(MATCH_PARENT, MATCH_PARENT)
        panelDp = min(if (split) (config.screenWidthDp * .53).toInt() else config.screenWidthDp, 720) - 2*margin
        list.layoutParams = FrameLayout.LayoutParams(
            if (!split && config.screenWidthDp > 720) dp(720) else MATCH_PARENT,
            WRAP_CONTENT, Gravity.CENTER_HORIZONTAL
        )
        list.inset(margin, if (pageId == "home") 8 else 10)
        arrival.show(page)
        if (spec == null) return

        val hero = page.optJSONObject("hero")
        // Keep the action below the avatar's shoes. Reserve four shortcut
        // rows on compact phones, including when a draft is available.
        val extra = if (hero == null) 0 else 48
        val room = (config.screenHeightDp - 260 - extra - if (page.has("nav")) 68 else 0).coerceAtLeast(116)
        val draft = if (page.items().firstOrNull()?.optString("action") == "resume") 65 else 0
        val maxHeight = if (pageId == "home") (config.screenHeightDp - 536 - draft).coerceAtLeast(156) else room
        val height = spec.optInt("height", 260).coerceIn(116, min(room, maxHeight))
        frame.layoutParams = if (split) size(0, MATCH_PARENT, 1f).apply {
            marginStart = dp(margin)
            bottomMargin = dp(12)
        } else size(MATCH_PARENT, dp(height + extra)).apply {
            marginStart = dp(margin)
            marginEnd = dp(margin)
        }
        panel.layoutParams = FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT).apply {
            bottomMargin = dp(extra)
        }
        if (frame.childCount > 1) frame.removeViews(1, frame.childCount - 1)
        if (panel.childCount > 2) panel.removeViews(2, panel.childCount - 2)
        panel.background = shape(blush, 26)
        // Mask the SurfaceView corners even on platforms where the compositor
        // does not support clipToOutline on a separate GL surface.
        val theme=pixels
        if(theme!=null) {
            panel.addView(View(activity).apply { background=theme.panel(0,PixelTheme.Part.VIEW) },
                FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        }else panel.addView(object : View(activity) {
            private val path = Path()
            private val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = paper }
            override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
                val r = dp(26).toFloat()
                path.reset()
                path.fillType = Path.FillType.EVEN_ODD
                path.addRect(0f, 0f, w.toFloat(), h.toFloat(), Path.Direction.CW)
                path.addRoundRect(0f, 0f, w.toFloat(), h.toFloat(), r, r, Path.Direction.CW)
            }
            override fun onDraw(canvas: Canvas) = canvas.drawPath(path, paint)
        }, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        val caption = studioCaption(spec)
        if (caption.isNotBlank()) {
            val vertical = if (spec.optBoolean("caption_top")) Gravity.TOP else Gravity.BOTTOM
            val text = label(caption, if (spec.optBoolean("caption_large")) 22 else 17, if(theme!=null) ink else Color.WHITE)
            text.gravity = Gravity.CENTER
            text.inset(14, 7)
            text.limit(2)
            text.background = if(theme!=null)shape(card,14,edge) else shape(0x99000000.toInt(), 14)
            panel.addView(text, FrameLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT, vertical or Gravity.CENTER_HORIZONTAL).apply {
                setMargins(dp(12), dp(12), dp(12), dp(12))
            })
        }
        if (hero != null) {
            val edit = button(hero, Mode.HERO)
            edit.elevation = if(theme==null) dp(4).toFloat() else 0f
            frame.addView(edit, FrameLayout.LayoutParams(WRAP_CONTENT, dp(48), Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL).apply {
                setMargins(dp(14), 0, dp(14), dp(4))
            })
        }
    }

    private enum class Mode { FULL, CELL, ROW, TAB, HERO }

    private fun portrait(data: JSONObject, side: Int): ImageView {
        val view = ImageView(activity)
        view.scaleType = ImageView.ScaleType.FIT_CENTER
        view.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        view.layoutParams = size(if (side == 0) MATCH_PARENT else dp(side), dp(if (side == 0) 96 else side))
        thumbnail?.invoke(view, data) ?: run {
            val fallback = icon("face", 42, accent)
            view.setImageDrawable(fallback.drawable)
            view.setColorFilter(accent)
        }
        return view
    }

    private fun button(data: JSONObject, mode: Mode, columns: Int = 1): View {
        val primary = data.optBoolean("primary")
        val selected = data.optBoolean("selected")
        val caption = data.optString("label")
        val detail = data.optString("detail")
        val symbol = data.optString("icon")
        val avatar = data.has("avatar")
        val enabled = data.optBoolean("enabled", true) && !data.optBoolean("disabled")
        val narrow = (panelDp - 10 * (columns - 1)) / columns < 145
        val tab = mode == Mode.TAB
        val hero = mode == Mode.HERO
        val single = mode == Mode.FULL
        val shortcut = pageId == "home" && mode == Mode.CELL && !avatar
        val vertical = mode == Mode.CELL && !shortcut && (avatar || narrow || symbol.isNotEmpty()) ||
            (mode == Mode.ROW && narrow && symbol.isNotEmpty())
        val compact = tab || mode == Mode.ROW || hero
        val item = if (vertical) column() else row()
        val center = vertical || compact || primary || (mode == Mode.CELL && symbol.isEmpty())
        item.gravity = if (center) Gravity.CENTER else Gravity.CENTER_VERTICAL
        val radius = if (tab || hero) 26 else 18
        val surface = when {
            primary -> berry(radius)
            selected -> shape(blush, radius, accent, 2)
            else -> shape(card, radius, edge)
        }
        val textColor = if (primary) actionInk else if (selected) accent else ink
        if (enabled && data.optString("action").isNotBlank()) {
            ripple(item, surface, primary)
            item.click(listOf(caption, detail).filter { it.isNotBlank() }.joinToString(", ")) { emit(data) }
        } else item.background = surface
        item.isSelected = selected
        item.isEnabled = enabled
        if (!enabled) item.alpha = 0.48f
        val hPad = when {
            hero -> 22
            tab -> if (panelDp < 350) 10 else 14
            shortcut -> if (narrow) 7 else 9
            vertical || narrow -> 7
            mode == Mode.CELL -> 11
            else -> 14
        }
        item.minimumHeight = dp(when {
            pageId == "games.1" && mode == Mode.CELL -> 135
            shortcut || (pageId == "home" && single) -> 55
            tab || compact -> 48
            primary -> 54
            mode == Mode.CELL && symbol.isEmpty() && !avatar -> 54
            mode == Mode.CELL -> 69
            else -> 62
        })
        item.inset(hPad, if (tab || hero || avatar || pageId == "home") 7 else 10)
        if (mode == Mode.ROW && caption in listOf("‹","›")) {
            val previous = caption == "‹"
            item.contentDescription = if (previous) "Précédent" else "Suivant"
            item.addView(mark(false, textColor, previous), size(dp(21), dp(21)))
            return item
        }
        if(pixels!=null && caption in listOf("↶","↷","−","+","←","→","↑","↓") && symbol.isEmpty() && detail.isEmpty() && !avatar) {
            val name=when(caption){"←"->"back";"→"->"next";"↑"->"up";"↓"->"down";else->caption}
            item.gravity=Gravity.CENTER
            item.addView(icon(name,22,textColor))
            return item
        }
        val graphic = when {
            avatar -> portrait(data, if (vertical) 0 else 48)
            symbol.isEmpty() -> null
            primary -> icon(symbol, 22, actionInk)
            compact -> icon(symbol, 21, if (selected) accent else muted)
            shortcut -> chipIcon(symbol, if (narrow) 28 else if (panelDp <= 330) 32 else 36)
            else -> chipIcon(symbol, if (narrow) 34 else 38)
        }
        if (graphic != null) item.addView(graphic)
        if (caption.isNotEmpty() || detail.isNotEmpty()) {
            val copy = column()
            val title = label(caption, when {
                hero -> 17
                tab || narrow -> 14
                mode == Mode.CELL -> 15
                else -> 16
            }, textColor)
            title.limit(if (hero || tab || shortcut) 1 else 3)
            if (shortcut || hero || (mode == Mode.ROW && narrow && !reading)) {
                val max = if (hero) 17 else if (shortcut && !narrow) 15 else 14
                title.setAutoSizeTextTypeUniformWithConfiguration(
                    if (hero) 13 else 11, max, 1, TypedValue.COMPLEX_UNIT_SP)
            }
            if (center) title.gravity = Gravity.CENTER
            copy.addView(title)
            if (detail.isNotEmpty()) {
                val info = label(detail, 13, if (primary) actionInk else if (selected && skin != null) accent else muted, false)
                if (center) info.gravity = Gravity.CENTER
                copy.addView(info, size().apply { topMargin = dp(2) })
            }
            val lp = if (center) size(WRAP_CONTENT) else fill()
            if (graphic != null) {
                if (vertical) lp.topMargin = dp(5)
                else lp.marginStart = dp(if (shortcut) 5 else if (tab || mode == Mode.CELL) 7 else 10)
            }
            item.addView(copy, lp)
        }
        if (single && !primary && item.isClickable) {
            item.addView(mark(selected, if (selected) accent else muted),
                size(dp(18), dp(18)).apply { marginStart = dp(8) })
        }
        return item
    }

    private fun swatch(data: JSONObject, pixel: Boolean = false): View {
        val color = runCatching { Color.parseColor(data.optString("color")) }.getOrDefault(Color.TRANSPARENT)
        val chosen = data.optBoolean("selected")
        val tile = FrameLayout(activity)
        tile.minimumHeight = dp(if (pixel) panelDp / 12 else 48)
        tile.isSelected = chosen
        tile.click(data.optString("label", data.optString("color"))) { emit(data) }
        if (pixel) {
            // This colour belongs to the design, independent of the UI theme.
            ripple(tile, ColorDrawable(color))
            return tile
        }
        val dot = FrameLayout(activity)
        val border=if(chosen) accent else edge
        val paint=if(pixels==null)shape(color,24,border,if(chosen)3 else 1)
            else GradientDrawable().apply{setColor(color);setStroke(dp(if(chosen)3 else 1),border)}
        ripple(dot,paint)
        dot.isFocusable = false
        dot.isDuplicateParentStateEnabled = true
        val tint = if (Color.alpha(color) == 0 || Color.luminance(color) > 0.38) Color.BLACK else Color.WHITE
        if (Color.alpha(color) == 0) {
            dot.background = shape(Color.WHITE, 24, if (chosen) accent else edge)
            dot.addView(label("∕", 27, raspberry).apply { gravity = Gravity.CENTER })
        }
        if (chosen) {
            val check = mark(true, tint)
            dot.addView(check, FrameLayout.LayoutParams(dp(24), dp(24), Gravity.CENTER))
        }
        tile.addView(dot, FrameLayout.LayoutParams(dp(42), dp(42), Gravity.CENTER))
        return tile
    }

    private fun JSONObject.items(): List<JSONObject> {
        val array = optJSONArray("items") ?: return emptyList()
        return (0 until array.length()).mapNotNull { array.optJSONObject(it) }
    }

    private fun grid(data: JSONObject, rowOnly: Boolean): View {
        val entries = data.items()
        val grid = column()
        if (entries.isEmpty()) return grid
        val colors = entries.all { it.optString("type") == "swatch" }
        val gap = if (colors) 0 else 8
        val requested = if (rowOnly) entries.size else data.optInt("columns", 2)
        val pixel = colors && requested == 12 && entries.size == 144
        val columns = if (pixel) 12 else
            requested.coerceIn(1, (panelDp / if (colors) 48 else 78).coerceAtLeast(1))
        entries.chunked(columns).forEachIndexed { index, cells ->
            val line = row()
            for (i in 0 until columns) {
                val cell = cells.getOrNull(i)
                val view = when {
                    cell == null -> Space(activity)
                    cell.optString("type") == "swatch" -> swatch(cell, pixel)
                    else -> button(cell, if (rowOnly) Mode.ROW else Mode.CELL, columns)
                }
                line.addView(view, size(0, MATCH_PARENT, 1f).apply {
                    if (i > 0) marginStart = dp(gap)
                })
            }
            grid.addView(line, size().apply { if (index > 0) topMargin = dp(gap) })
        }
        return grid
    }

    private fun tabs(data: JSONObject): View {
        val rail = HorizontalScrollView(activity)
        rail.isHorizontalScrollBarEnabled = false
        val line = row()
        var active: View? = null
        data.items().forEachIndexed { index, entry ->
            val item = button(entry, Mode.TAB)
            if (entry.optBoolean("selected")) active = item
            line.addView(item, size(WRAP_CONTENT, MATCH_PARENT).apply { if (index > 0) marginStart = dp(7) })
        }
        rail.addView(line)
        active?.let { chosen ->
            rail.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ ->
                rail.scrollTo(chosen.left - (rail.width - chosen.width) / 2, 0)
            }
        }
        return rail
    }

    private fun slider(data: JSONObject): View {
        val box = column()
        box.background = shape(card, 18, edge)
        box.inset(14, 8)
        val title = row()
        val field = data.optString("label")
        val min = data.optInt("min", 0)
        val max = data.optInt("max", 100).coerceAtLeast(min)
        val value = data.optInt("value", min).coerceIn(min, max)
        title.addView(label(field, 16), fill())
        val counter = label(value.toString(), 14, accent)
        counter.inset(10, 4)
        counter.background = shape(blush, 12)
        title.addView(counter, size(WRAP_CONTENT))
        box.addView(title)
        val slider = SeekBar(activity)
        slider.contentDescription = field
        slider.min = min
        slider.max = max
        slider.progress = value
        slider.thumbTintList = ColorStateList.valueOf(accent)
        slider.progressTintList = ColorStateList.valueOf(accent)
        slider.progressBackgroundTintList = ColorStateList.valueOf(edge)
        pixels?.progress(slider)
        // A state commit can rebuild the controls. Keep the gesture on the
        // original thumb, and commit its final value only when released.
        slider.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            private var dragging = false
            override fun onStartTrackingTouch(bar: SeekBar) { dragging = true }
            override fun onProgressChanged(bar: SeekBar, progress: Int, user: Boolean) {
                counter.text = progress.toString()
                if (user && !dragging) emit(data, progress.toString())
            }
            override fun onStopTrackingTouch(bar: SeekBar) {
                dragging = false
                if (bar.progress != value) emit(data, bar.progress.toString())
            }
        })
        box.addView(slider, size(MATCH_PARENT, dp(48)))
        return box
    }

    private fun toggle(data: JSONObject): View {
        val control = Switch(activity)
        control.typeface = boldFace
        control.text = data.optString("label")
        control.textSize = 16f
        control.setTextColor(ink)
        control.isChecked = data.optBoolean("value")
        control.switchPadding = dp(10)
        control.minimumHeight = dp(58)
        control.inset(15, 9)
        val states = arrayOf(intArrayOf(android.R.attr.state_checked), intArrayOf())
        control.trackTintList = ColorStateList(states, intArrayOf(accent, muted))
        control.thumbTintList = ColorStateList.valueOf(card)
        pixels?.let {
            if(reading)control.textSize=18f
            PixelType.apply(control,it.style,true)
            it.toggle(control)
        }
        ripple(control, shape(card, 18, edge))
        control.setOnCheckedChangeListener { _, checked -> emit(data, checked.toString()) }
        return control
    }

    private fun input(data: JSONObject): View {
        val title = data.optString("label")
        val value = data.optString("value")
        val line = row()
        ripple(line, shape(card, 18, edge))
        line.inset(15, 10)
        val copy = column()
        val search = data.optString("action").substringAfterLast('.') == "search"
        line.minimumHeight = dp(50)
        if (search && value.isBlank()) copy.addView(label(title, 16, muted, false))
        else {
            copy.addView(label(title, 13, muted, false))
            copy.addView(label(value.ifBlank { "Saisir…" }, 16).apply { limit(2) })
        }
        line.addView(copy, fill())
        line.addView(icon(data.optString("icon", if (search) "search" else "editor"), 24, accent))
        line.click("$title, $value") {
            val popup = Dialog(activity)
            popup.requestWindowFeature(Window.FEATURE_NO_TITLE)
            val layout = column()
            layout.background = shape(card, 24)
            layout.inset(20, 20)
            layout.addView(label(title, 20))
            val field = EditText(activity)
            field.typeface = bodyFace
            field.textSize = 18f
            pixels?.let { PixelType.apply(field,it.style,false) }
            field.contentDescription = title
            field.setTextColor(ink)
            field.setSingleLine()
            field.imeOptions = EditorInfo.IME_ACTION_DONE
            field.setText(value)
            field.setSelectAllOnFocus(true)
            field.inset(12, 13)
            field.background = shape(paper, 14, accent)
            layout.addView(field, size().apply { topMargin = dp(15) })
            val controls = row()
            fun submit() {
                if (!popup.isShowing) return
                popup.dismiss()
                emit(data, field.text.toString())
            }
            field.setOnEditorActionListener { _, action, _ ->
                if (action == EditorInfo.IME_ACTION_DONE) { submit(); true } else false
            }
            val cancel = label("Annuler", 15)
            cancel.gravity = Gravity.CENTER
            ripple(cancel, shape(paper, 16))
            cancel.click("Annuler") { popup.dismiss() }
            controls.addView(cancel, size(0, dp(48), 1f))
            val done = label("Valider", 15, actionInk)
            done.gravity = Gravity.CENTER
            ripple(done, berry(16), true)
            done.click("Valider") { submit() }
            controls.addView(done, size(0, dp(48), 1f).apply { marginStart = dp(10) })
            layout.addView(controls, size().apply { topMargin = dp(15) })
            popup.setContentView(layout)
            popup.window?.apply {
                setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
                setLayout(dp((config.screenWidthDp - 36).coerceIn(220, 450)), WRAP_CONTENT)
                setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_STATE_ALWAYS_VISIBLE)
            }
            popup.setOnDismissListener { if (dialog === popup) dialog = null }
            dialog = popup
            field.requestFocus()
            popup.show()
        }
        return line
    }

    // Keep only the visible invitation, also while a countdown refreshes.
    private var qrKey: String? = null
    private var qrTile: Bitmap? = null

    private fun qrImage(modules: Bitmap): View {
        fun panel(large: Boolean, action: () -> Unit): View {
            val instruction = if (large) "Fermer le code QR" else "Agrandir le code QR"
            return LinearLayout(activity).apply {
                orientation = LinearLayout.VERTICAL
                background = if(pixels!=null)shape(card,0,edge) else shape(Color.WHITE, if (large) 0 else 20)
                if (Build.VERSION.SDK_INT >= 29) isForceDarkAllowed = false
                inset(8, 8)
                addView(QrView(activity, modules, dp(360)),
                    if (large) size(MATCH_PARENT, 0, 1f) else size())
                addView(label(instruction, 15, if(pixels!=null) ink else Color.rgb(23, 35, 50)).apply {
                    gravity = Gravity.CENTER
                    minHeight = dp(44)
                }, size())
                click(instruction, action)
            }
        }
        return panel(false) {
            val popup = Dialog(activity, android.R.style.Theme_Black_NoTitleBar)
            popup.setContentView(panel(true) { popup.dismiss() }, ViewGroup.LayoutParams(MATCH_PARENT, MATCH_PARENT))
            popup.setOnDismissListener { if (dialog === popup) dialog = null }
            dialog = popup
            popup.show()
        }
    }

    private fun image(data: JSONObject): View {
        if (data.has("book")) {
            val picture = runCatching { Handbook.illustration(activity, data.getString("book")) }
                .getOrNull() ?: return label("Illustration indisponible", 16, muted)
            val title = data.optString("label")
            return ImageView(activity).apply {
                setImageBitmap(picture)
                adjustViewBounds = true
                maxHeight = dp(276)
                background = shape(card, 20, edge)
                inset(8, 8)
                click("Agrandir l’illustration · $title") {
                    val popup = Dialog(activity, android.R.style.Theme_Black_NoTitleBar)
                    val enlarged = ImageView(activity).apply {
                        setImageBitmap(picture)
                        scaleType = ImageView.ScaleType.FIT_CENTER
                        click("Fermer l’illustration · $title") { popup.dismiss() }
                    }
                    popup.setContentView(enlarged, ViewGroup.LayoutParams(MATCH_PARENT, MATCH_PARENT))
                    popup.setOnDismissListener { if (dialog === popup) dialog = null }
                    dialog = popup
                    popup.show()
                }
            }
        }
        val qr = data.optBoolean("qr")
        if (qr) qrTile?.let { return qrImage(it) }
        val bitmap = runCatching {
            val encoded = data.optString("base64").substringAfter("base64,")
            val bytes = Base64.decode(encoded, Base64.DEFAULT)
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
            check(bounds.outWidth > 0 && bounds.outHeight > 0)
            bounds.inJustDecodeBounds = false
            while (maxOf(bounds.outWidth, bounds.outHeight) / bounds.inSampleSize.coerceAtLeast(1) > 1600)
                bounds.inSampleSize = 2 * bounds.inSampleSize.coerceAtLeast(1)
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        }.getOrNull() ?: return label("Image indisponible", 16, muted)
        if (qr) {
            val modules = QrView.compact(bitmap)
            if (modules !== bitmap) bitmap.recycle()
            qrTile = modules
            return qrImage(modules)
        }
        val view = ImageView(activity)
        view.setImageDrawable(BitmapDrawable(activity.resources, bitmap).apply { isFilterBitmap = false })
        view.adjustViewBounds = true
        view.maxHeight = dp(360)
        view.background = shape(if(pixels==null) Color.WHITE else card, 20, edge)
        view.inset(14, 14)
        view.contentDescription = data.optString("label")
        return view
    }

    private fun build(data: JSONObject): View? = when (data.optString("type")) {
        "section" -> label(data.optString("label"), 20).apply {
            if (Build.VERSION.SDK_INT >= 28) isAccessibilityHeading = true
            pixels?.let { theme ->
                textSize=if(reading)21f else 18f
                setCompoundDrawablesWithIntrinsicBounds(theme.panel(accent,PixelTheme.Part.POINTER),null,null,null)
                compoundDrawablePadding=dp(6)
            }
        }
        "text" -> label(data.optString("label"), 15, muted, false).apply {
            setLineSpacing(dp(2).toFloat(), 1f)
        }
        "grid" -> grid(data, false)
        "row" -> grid(data, true)
        "tabs" -> tabs(data)
        "swatch" -> swatch(data)
        "slider" -> slider(data)
        "toggle" -> toggle(data)
        "input" -> input(data)
        "image" -> image(data)
        "console_capture" -> column().apply {
            val frame = ConsoleFrame(activity, data, accent, send)
            addView(frame, size())
            val crop = button(JSONObject().put("label", "Recadrer").put("action", "crop"), Mode.FULL)
            crop.setOnClickListener { frame.openCrop() }
            addView(crop, size().apply { topMargin = dp(8) })
        }
        "button" -> button(data, Mode.FULL)
        else -> null
    }

    fun show(page: JSONObject) {
        val nextId = page.optString("id")
        val same = pageId == nextId
        if (!same) {
            dialog?.dismiss()
            scroll.scrollTo(0, 0)
        }
        pageId = nextId
        theme(page)
        base.background=pixels?.backdrop ?: ColorDrawable(paper)
        top(page)
        scene(page)
        if(!same) expanded=false
        navigation(page.optString("nav"),page.optJSONObject("settings")?.optBoolean("collapse")==true)
        list.removeAllViews()
        val entries = page.items()
        val activeQr = entries.firstOrNull { it.optBoolean("qr") }?.optString("base64")
        if (activeQr != qrKey) {
            // Close even on the same route if an invitation expires or changes.
            if (qrKey != null) dialog?.dismiss()
            qrKey = activeQr
            qrTile = null
        }
        for (entry in entries) {
            val child = build(entry) ?: continue
            list.addView(child, size().apply {
                if (list.childCount > 0) topMargin = dp(if (entry.optString("type") == "section") 17 else 9)
            })
        }
        if (pixels!=null) {
            list.animate().cancel()
            list.alpha=1f
            list.translationY=0f
        }
        if (!same) {
            if (Build.VERSION.SDK_INT >= 28) header.accessibilityPaneTitle = page.optString("title")
            if (pixels==null && page.optJSONObject("settings")?.optBoolean("motion",true) != false) {
                list.alpha = 0f
                list.translationY = dp(5).toFloat()
                list.animate().alpha(1f).translationY(0f).setDuration(150).start()
            }
        }
    }
}
