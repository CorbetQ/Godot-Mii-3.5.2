package fr.corbetq.plaza

import android.content.Context
import android.media.*
import android.net.Uri
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder

/** Short local mono soundtrack shared by preview, lip movement and AAC export. */
internal object FilmAudio {
    private const val RATE=44100
    private const val MAX=RATE*12*2
    private const val EOS=MediaCodec.BUFFER_FLAG_END_OF_STREAM

    fun read(context: Context, uri: Uri): ByteArray {
        require(uri.scheme=="content")
        val src=MediaExtractor()
        try {
            src.setDataSource(context,uri,null)
            val index=(0 until src.trackCount).first { src.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/")==true }
            src.selectTrack(index)
            val fmt=src.getTrackFormat(index)
            val decoder=MediaCodec.createDecoderByType(checkNotNull(fmt.getString(MediaFormat.KEY_MIME)))
            try {
                decoder.configure(fmt,null,null,0)
                decoder.start()
                var state=fmt
                val out=ByteArrayOutputStream()
                var phase=0
                transcode(decoder,{ buffer ->
                    val n=src.readSampleData(buffer,0)
                    val stamp=src.sampleTime
                    if(n>=0) src.advance()
                    n to stamp.coerceAtLeast(0)
                },{ state=it }) { buf, _ ->
                    val hz=state.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                    val channels=state.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                    require(hz in 8000..192000 && channels in 1..8)
                    val encoding=if(state.containsKey(MediaFormat.KEY_PCM_ENCODING)) state.getInteger(MediaFormat.KEY_PCM_ENCODING) else 2
                    require(encoding==2 || encoding==4)
                    buf.order(ByteOrder.LITTLE_ENDIAN)
                    while(buf.remaining()>=encoding*channels && out.size()<MAX) {
                        var sum=0
                        repeat(channels) { sum+=if(encoding==4) (buf.float.coerceIn(-1f,1f)*32767).toInt() else buf.short.toInt() }
                        val value=sum/channels
                        phase+=RATE
                        while(phase>=hz && out.size()<MAX) {
                            phase-=hz
                            out.write(value)
                            out.write(value shr 8)
                        }
                    }
                    out.size()<MAX
                }
                require(out.size()>0)
                return out.toByteArray()
            } finally { decoder.release() }
        } finally { src.release() }
    }

    class Aac(val format: MediaFormat, val packets: List<Pair<Long, ByteArray>>)
    fun compress(pcm: ByteArray): Aac {
        require(pcm.size in 2..MAX && pcm.size%2==0)
        val fmt=MediaFormat.createAudioFormat("audio/mp4a-latm",RATE,1).apply {
            setInteger(MediaFormat.KEY_AAC_PROFILE,MediaCodecInfo.CodecProfileLevel.AACObjectLC)
            setInteger(MediaFormat.KEY_BIT_RATE,96000)
        }
        val encoder=MediaCodec.createEncoderByType("audio/mp4a-latm")
        try {
            encoder.configure(fmt,null,null,MediaCodec.CONFIGURE_FLAG_ENCODE)
            encoder.start()
            var pos=0
            var format: MediaFormat?=null
            val frames=mutableListOf<Pair<Long, ByteArray>>()
            transcode(encoder,{ buf ->
                val n=minOf(2048,pcm.size-pos,buf.remaining())
                val stamp=pos*500000L/RATE
                buf.put(pcm,pos,n)
                pos+=n
                (if(n==0) -1 else n) to stamp
            },{ format=it }) { b, t ->
                if(t>=0 && t<pcm.size*500000L/RATE) frames.add(t to ByteArray(b.remaining()).also { b.get(it) })
                true
            }
            require(frames.isNotEmpty())
            return Aac(checkNotNull(format),frames)
        } finally { encoder.release() }
    }

    private fun transcode(codec: MediaCodec, input: (ByteBuffer)->Pair<Int,Long>, format: (MediaFormat)->Unit, output: (ByteBuffer,Long)->Boolean) {
        val info=MediaCodec.BufferInfo()
        var finished=false
        val deadline=System.nanoTime()+25_000_000_000L
        while(System.nanoTime()<deadline) {
            if(!finished) {
                val index=codec.dequeueInputBuffer(1500)
                if(index>=0) {
                    val (size,stamp)=input(checkNotNull(codec.getInputBuffer(index)))
                    finished=size<0
                    codec.queueInputBuffer(index,0,size.coerceAtLeast(0),stamp,if(finished) EOS else 0)
                }
            }
            val slot=codec.dequeueOutputBuffer(info,3000)
            if(slot==MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) format(codec.outputFormat)
            if(slot>=0) {
                try {
                    if(info.size>0 && info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG==0) {
                        val data=checkNotNull(codec.getOutputBuffer(slot))
                        data.position(info.offset)
                        data.limit(info.offset+info.size)
                        if (!output(data,info.presentationTimeUs)) return
                    }
                } finally { codec.releaseOutputBuffer(slot,false) }
                if(info.flags and EOS!=0) return
            }
        }
        error("Audio codec timed out")
    }
}
