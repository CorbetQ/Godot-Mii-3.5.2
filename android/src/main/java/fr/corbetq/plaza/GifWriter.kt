package fr.corbetq.plaza

import java.io.OutputStream

/** One indexed frame at a time. Dictionary keys pack the prefix and next byte. */
internal class GifWriter(private val output: OutputStream, private val side: Int) : AutoCloseable {
    private fun byte(v: Int) = output.write(v)
    private fun word(v: Int) { byte(v); byte(v shr 8) }
    private fun text(s: String) = output.write(s.toByteArray(Charsets.US_ASCII))
    private fun bytes(vararg values: Int) = values.forEach { byte(it) }

    init {
        text("GIF89a")
        word(side); word(side); bytes(247,0,0)
        for (c in 0..255) bytes((c shr 5)*255/7, ((c shr 2) and 7)*255/7, (c and 3)*85)
        bytes(33,255,11); text("NETSCAPE2.0"); bytes(3,1,0,0,0)
    }

    private val codes = HashMap<Int,Int>(4096)
    private val block = ByteArray(255)
    fun frame(pixels: IntArray, delay: Int) {
        require(pixels.size == side*side)
        bytes(33,249,4,4); word(delay); bytes(0,0,44)
        word(0); word(0); word(side); word(side); bytes(0,8)
        var count=0
        var pending=0
        var bits=0
        var width=9
        var next=258
        fun flush() {
            if (count==0) return
            byte(count)
            output.write(block,0,count)
            count=0
        }
        fun emit(code: Int) {
            pending=pending or (code shl bits)
            bits+=width
            while (bits>=8) {
                block[count++]=pending.toByte()
                if(count==255) flush()
                pending=pending ushr 8
                bits-=8
            }
            // The decoder creates each entry one emitted code later.
            if (next==(1 shl width) && width<12) width++
        }
        codes.clear()
        emit(256)
        var prefix=-1
        for (rgb in pixels) {
            val item=((rgb ushr 16) and 224) or ((rgb ushr 11) and 28) or ((rgb ushr 6) and 3)
            if (prefix<0) { prefix=item; continue }
            val key=(prefix shl 8) or item
            val hit=codes[key]
            if(hit!=null) { prefix=hit; continue }
            emit(prefix)
            if(next<4096) codes[key]=next++ else {
                emit(256)
                width=9
                next=258
                codes.clear()
            }
            prefix=item
        }
        emit(prefix); emit(257)
        if(bits>0) block[count++]=pending.toByte()
        flush()
        byte(0)
    }

    override fun close() { byte(59); output.close() }
}
