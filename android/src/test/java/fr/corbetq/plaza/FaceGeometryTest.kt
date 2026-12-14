package fr.corbetq.plaza

import org.junit.Assert.*
import org.junit.Test
import kotlin.math.*

class FaceGeometryTest {
    @Test fun mergeKeepsSeparatePeopleAndAveragesRollAcrossWrap() {
        val left=FaceBox(120f,100f,92f,3.12f,3f)
        val right=FaceBox(212f,92f,80f,0f,4f)
        val found=FaceBox.merge(listOf(right,left,left.copy(x=128f,roll=-3.12f,score=1f)))
        assertEquals(2,found.size)
        assertEquals(122f,found.first().x,0.001f)
        assertEquals(PI.toFloat(),abs(found.first().roll),0.03f)
        assertEquals(right,found.last())
    }

    @Test fun invalidDetectionsAreIgnored() {
        val face=FaceBox(120f,100f,92f,0f,1f)
        assertTrue(FaceBox.merge(listOf(face.copy(x=Float.NaN),face.copy(side=30f),
            face.copy(roll=Float.NaN),face.copy(score=0f))).isEmpty())
    }

    @Test fun depthCorrectionIsBoundedAndBothEyesContribute() {
        val points=FloatArray(478*3)
        points[454*3]=80f
        points[454*3+2]=60f
        points[152*3+1]=130f
        points[133*3]=20f
        points[263*3]=24f
        points[61*3]=12f
        points[61*3+2]=1000f
        val face=FaceGeometry(points)
        assertEquals(100f,face.width,0.001f)
        assertEquals(0.22f,face.eyeWidth,0.001f)
        assertEquals(12f*sqrt(2f),face.span(61,291),0.001f)
    }
}
