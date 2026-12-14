package fr.corbetq.plaza

import kotlin.math.*

/** Coordinates refer to the oriented image, never to the letterboxed preview. */
internal data class FaceBox(val x:Float,val y:Float,val side:Float,val roll:Float,val score:Float) {
    fun distance(px:Float,py:Float)=hypot(px-x,py-y)/side

    companion object {
        // Blend the neighbouring BlazeFace anchors instead of letting one noisy
        // anchor decide the rotation of the crop. Roll is measured in radians.
        fun merge(boxes:List<FaceBox>):List<FaceBox> {
            val remaining=boxes.filter {
                it.score.isFinite() && it.score>0 && it.side.isFinite() && it.side>=32 &&
                    it.x.isFinite() && it.y.isFinite() && it.roll.isFinite()
            }
                .sortedByDescending { it.score }.toMutableList()
            val found=mutableListOf<FaceBox>()
            while(remaining.isNotEmpty() && found.size<12) {
                val peak=remaining.removeAt(0)
                val nearby=remaining.filter { peak.distance(it.x,it.y)<0.42f && it.side/peak.side in 0.55f..1.8f }
                remaining.removeAll(nearby.toSet())
                val group=nearby+peak
                val weight=group.sumOf { it.score.toDouble() }
                fun avg(value:(FaceBox)->Float)=(group.sumOf { (it.score*value(it)).toDouble() }/weight).toFloat()
                found+=FaceBox(avg { it.x },avg { it.y },avg { it.side },
                    atan2(avg { sin(it.roll) },avg { cos(it.roll) }),peak.score)
            }
            return found.sortedBy { it.x }
        }
    }
}

/** Mesh depth uses the same scale as X. Correct foreshortening for modest yaw. */
internal class FaceGeometry(private val mesh:FloatArray) {
    fun x(i:Int)=mesh[3*i]
    fun y(i:Int)=mesh[3*i+1]
    fun span(i:Int,j:Int):Float {
        val plane=hypot(x(i)-x(j),y(i)-y(j))
        val depth=(mesh[3*i+2]-mesh[3*j+2]).coerceIn(-plane,plane)
        return hypot(plane,depth)
    }
    val width=span(234,454)
    val height=span(10,152)
    val yaw=abs(x(1)-(x(234)+x(454))/2)/width
    val eyeWidth=(span(33,133)+span(362,263))/(2*width)
    val opening=(abs(y(159)-y(145))+abs(y(386)-y(374)))/(2*width)
    val brow=(abs(y(105)-y(159))+abs(y(334)-y(386)))/(2*height)
    val browTilt=((y(107)-y(70))+(y(336)-y(300)))/(2*width)
    val eyeTilt=((y(133)-y(33))+(y(362)-y(263)))/(2*width)
    val smile=(y(13)-(y(61)+y(291))/2)/height
    val mouthGap=abs(y(13)-y(14))/height
}
