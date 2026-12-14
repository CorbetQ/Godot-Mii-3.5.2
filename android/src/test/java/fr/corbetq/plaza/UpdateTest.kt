package fr.corbetq.plaza

import java.io.File
import org.junit.Assert.*
import org.junit.Test

class UpdateTest {
    private val digest = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    @Test fun streamAndCheck() {
        val dest=File.createTempFile("update",".tmp")
        val steps=mutableListOf<Int>()
        try {
            Update.copyVerified("abc".byteInputStream(),dest,3,digest) { steps.add(it) }
            assertEquals("abc",dest.readText())
            assertEquals(100,steps.last())
            for (bad in listOf("ab","abcd","abcx","abd","")) {
                assertThrows(IllegalArgumentException::class.java) {
                    Update.copyVerified(bad.byteInputStream(),dest,3,digest) {}
                }
            }
            assertThrows(IllegalArgumentException::class.java) {
                Update.copyVerified("abc".byteInputStream(),dest,Update.MAX_SIZE+1,digest) {}
            }
        } finally { dest.delete() }
    }
}
