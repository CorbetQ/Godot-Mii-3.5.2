package fr.corbetq.plaza

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File

/** Single worker, one in-flight frame. Never holds a sequence of uncompressed frames. */
internal interface ClipWriter: AutoCloseable {
    val file: File
    val token: Int
    val size: Int
    fun append(frame: Int, bitmap: Bitmap, last: Boolean)

    // Compatibility for the older frame-by-frame Android bridge. Native exports
    // skip this path and use rendered pixels directly.
    fun append(frame: Int, jpeg: ByteArray, last: Boolean) {
        val options = BitmapFactory.Options().apply { inSampleSize = 480 / size }
        val bitmap = requireNotNull(BitmapFactory.decodeByteArray(jpeg, 0, jpeg.size, options))
        try { append(frame, bitmap, last) } finally { bitmap.recycle() }
    }
}

internal class GifMovie(override val file: File, override val token: Int): ClipWriter {
    override val size = 240
    private val writer = GifWriter(file.outputStream().buffered(), size)
    private val rgb = IntArray(size * size)
    private var next = 0

    override fun append(frame: Int, bitmap: Bitmap, last: Boolean) {
        require(frame == next++ && frame in 0 until 180)
        require(bitmap.width == size && bitmap.height == size)
        bitmap.getPixels(rgb, 0, size, 0, 0, size, size)
        writer.frame(rgb, if (frame % 3 == 1) 6 else 7)
    }
    override fun close() = writer.close()
}

internal class Movie(override val file: File, override val token: Int, pcm: ByteArray) : ClipWriter {
    private val audio=if(pcm.isEmpty()) null else FilmAudio.compress(pcm)
    private var soundTrack=-1
    private var soundPacket=0
    private val audioInfo=MediaCodec.BufferInfo()

    private fun soundUntil(writer: MediaMuxer, stamp: Long) {
        val packets=audio?.packets ?: return
        while(soundPacket<packets.size && packets[soundPacket].first<=stamp) {
            val (time,bytes)=packets[soundPacket++]
            audioInfo.set(0,bytes.size,time,MediaCodec.BUFFER_FLAG_KEY_FRAME)
            writer.writeSampleData(soundTrack, java.nio.ByteBuffer.wrap(bytes), audioInfo)
        }
    }

    private val codec = MediaCodec.createEncoderByType("video/avc")
    private var mux: MediaMuxer? = null
    private var track = -1
    private var next = 0
    override val size = 480
    private val info = MediaCodec.BufferInfo()
    private val rgb = IntArray(size * size)

    override fun append(frame: Int, bitmap: Bitmap, last: Boolean) {
        require(frame == next++ && frame in 0 until 180)
        require(if (last) (frame + 1) % 15 == 0 else frame < 179)
        if (frame == 0) {
            val format = MediaFormat.createVideoFormat("video/avc", size, size).apply {
                setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
                setInteger(MediaFormat.KEY_BIT_RATE, 2_500_000)
                setInteger(MediaFormat.KEY_FRAME_RATE, 15)
                setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
            }
            codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            codec.start()
            mux = MediaMuxer(file.path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        }
        require(bitmap.width == size && bitmap.height == size)
        bitmap.getPixels(rgb, 0, size, 0, 0, size, size)
        val index = input()
        val planes = checkNotNull(codec.getInputImage(index)).planes
        for (plane in 0..2) {
            val channel = planes[plane]
            val step = if (plane == 0) 1 else 2
            val data = channel.buffer
            val offset = data.position()
            for (y in 0 until size step step) {
                var pos = offset + y / step * channel.rowStride
                for (x in 0 until size step step) {
                    val pixel = rgb[y * size + x]
                    val r = (pixel shr 16) and 255
                    val g = (pixel shr 8) and 255
                    val b = pixel and 255
                    val component = when (plane) {
                        0 -> 16 + ((66*r + 129*g + 25*b + 128) shr 8)
                        1 -> 128 + ((-38*r - 74*g + 112*b + 128) shr 8)
                        else -> 128 + ((112*r - 94*g - 18*b + 128) shr 8)
                    }
                    data.put(pos, component.toByte())
                    pos += channel.pixelStride
                }
            }
        }
        codec.queueInputBuffer(index, 0, size * size * 3 / 2, frame * 1_000_000L / 15, 0)
        drain(false)
        if (last) {
            codec.queueInputBuffer(input(), 0, 0, (frame + 1) * 1_000_000L / 15, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
            drain(true)
            soundUntil(checkNotNull(mux),Long.MAX_VALUE)
            checkNotNull(mux).stop()
        }
    }

    private fun input(): Int {
        repeat(50) {
            val index = codec.dequeueInputBuffer(20_000)
            if (index >= 0) return index
            drain(false)
        }
        error("Encoder stalled")
    }

    private fun drain(finishing: Boolean) {
        val writer = checkNotNull(mux)
        repeat(200) {
            val index = codec.dequeueOutputBuffer(info, if (finishing) 20_000 else 0)
            when {
                index == MediaCodec.INFO_TRY_AGAIN_LATER -> if (!finishing) return
                index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    track = writer.addTrack(codec.outputFormat)
                    if(audio!=null) soundTrack=writer.addTrack(audio.format)
                    writer.start()
                }
                index >= 0 -> {
                    if (info.size > 0 && info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0) {
                        soundUntil(writer, info.presentationTimeUs)
                        writer.writeSampleData(track, checkNotNull(codec.getOutputBuffer(index)), info)
                    }
                    codec.releaseOutputBuffer(index, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
                }
            }
        }
        error("Encoder timed out")
    }

    override fun close() {
        runCatching { codec.release() }
        runCatching { mux?.release() }
    }
}
