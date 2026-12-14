package fr.corbetq.plaza

import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * Offline Mii Maker payload reader. Accepts one complete unfragmented data
 * segment, with or without the PRNN and decoded UDS headers. No radio access.
 * Layout adapted from finthetechguy/miidrop (MIT, res/raw/miidrop_license.txt).
 */
internal object MiiMakerData {
    private val llc = byteArrayOf(0xaa.toByte(),0xaa.toByte(),3,0,0,0,0x87.toByte(),0x6d)
    private val prnn = "PRNN".toByteArray()
    private val cfpb = "CFPB".toByteArray()
    private const val SEGMENT = 512
    private const val FRAME = 1464
    private const val UDS = 22

    fun recognizes(data: ByteArray) = when (data.size) {
        SEGMENT -> data.copyOfRange(4,8).contentEquals(cfpb)
        FRAME -> data.copyOf(4).contentEquals(prnn)
        FRAME + UDS -> data.copyOf(8).contentEquals(llc)
        else -> false
    }

    fun decode(data: ByteArray): ByteArray {
        require(recognizes(data))
        val b = ByteBuffer.wrap(data)
        val start = if (data.size == FRAME + UDS) {
            require(b.getShort(8).toInt() == FRAME + 14 && b.getShort(12).toInt() == FRAME + 10)
            require(b.getShort(14).toInt() in 1..2) // bulk channel, not control or status
            UDS
        } else 0
        b.order(ByteOrder.LITTLE_ENDIAN)
        val record = if (data.size == SEGMENT) 0 else {
            require(data.copyOfRange(start,start+4).contentEquals(prnn))
            require(b.getShort(start+14).toInt() == 0 && b.getInt(start+16) == SEGMENT)
            start + 24
        }
        require(b.getInt(record) in listOf(0xa0,0xf0))
        require(data.copyOfRange(record+4,record+8).contentEquals(cfpb))
        val count = b.getShort(record+24).toInt()
        require(count in 1..((SEGMENT-28)/Legacy.BASE_SIZE))
        val slot = (0 until count).firstOrNull { data[record+8].toInt() and (1 shl it) != 0 }
            ?: throw IllegalArgumentException("Empty Mii container")
        val offset = record + 28 + slot*Legacy.BASE_SIZE
        return Legacy.decode(data.copyOfRange(offset,offset+Legacy.BASE_SIZE))
    }
}
