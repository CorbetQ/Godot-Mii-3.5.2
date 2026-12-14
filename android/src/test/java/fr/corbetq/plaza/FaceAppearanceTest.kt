package fr.corbetq.plaza

import org.junit.Assert.*
import org.junit.Test
import kotlin.math.*

class FaceAppearanceTest {
    private val pixels=IntArray(256*256) { if(it%256<128) 0xff805143.toInt() else 0xffdba58c.toInt() }
    private val black=0xff15131a.toInt()
    private val silver=0xffdedbd8.toInt()
    private val mesh=FloatArray(478*3)
    init {
        fun point(i:Int,x:Int,y:Int) {
            mesh[i*3]=x.toFloat()
            mesh[i*3+1]=y.toFloat()
        }
        point(234,48,100)
        point(454,208,100)
        point(10,128,26)
        point(152,128,226)
        point(33,74,98)
        point(133,108,98)
        point(362,148,98)
        point(263,182,98)
        point(0,128,166)
        point(2,128,144)
        point(17,128,182)
        for(i in listOf(50,101,205,187,207,36,108,109)) point(i,78,135)
        for(i in listOf(280,330,425,411,427,266,337,338)) point(i,178,135)
        for(i in listOf(151,4,197)) point(i,124,70)
    }
    private fun face()=FaceAppearance(pixels,FaceGeometry(mesh))
    private fun fill(x:IntRange,y:IntRange,col:Int) {
        for(j in y) for(i in x) pixels[j*256+i]=col
    }

    @Test fun sideLightingAndBrowsAloneDoNotProduceAccessories() {
        fill(57..110,70..76,black)
        fill(146..199,70..76,black)
        val a=face()
        assertTrue((a.skin shr 16 and 255)>200)
        assertEquals(0,a.glasses().shape)
        assertEquals(0,a.facialHair(silver).beard)
        assertEquals(0,a.facialHair(silver).stache)
    }

    @Test fun displacedBridgeAndReflectionsStillLeavePairedArcs() {
        for(cx in listOf(91,165)) for(y in 62..138) for(x in cx-39..cx+39) {
            val r=hypot((x-cx)/33f,(y-101)/28f)
            if(r in 0.91f..1.07f) pixels[y*256+x]=black
        }
        fill(120..136,80..85,black)
        fill(174..188,73..91,0xfffcfafa.toInt())
        val glasses=face().glasses()
        assertEquals(5,glasses.shape)
        assertEquals(black,glasses.color)
    }

    @Test fun distinguishLightAndDarkFacialHairFromSkin() {
        for(color in listOf(silver,black)) {
            fill(94..162,148..161,color)
            fill(90..166,189..218,color)
            val beard=face().facialHair(color)
            assertEquals(3,beard.beard)
            assertEquals(2,beard.stache)
        }
    }

    @Test fun tintedLensesNeedBothEyesAndABridge() {
        fill(57..125,75..118,black)
        fill(117..137,88..95,black)
        assertEquals(0,face().glasses().shape)
        fill(131..199,75..118,black)
        assertEquals(14,face().glasses().shape)
    }

    @Test fun detectorBrightnessDoesNotWashOutThePortrait() {
        val boosted=FaceAppearance(pixels,FaceGeometry(mesh),1.38f)
        val dim=FaceAppearance(pixels,FaceGeometry(mesh),3.7f)
        assertTrue((boosted.skin shr 16 and 255)<(face().skin shr 16 and 255))
        assertEquals(boosted.skin,dim.skin)
    }

    @Test fun neutralHighlightsNeedCoverage() {
        val shade=0xff998985.toInt()
        assertTrue((FaceAppearance.hairTint(List(75){shade}+List(25){silver}) and 255)>207)
        assertTrue((FaceAppearance.hairTint(List(99){black}+silver) and 255)<50)
    }
}
