package fr.corbetq.plaza

/** A single in-process handoff. Late expiry of one ticket cannot erase its successor. */
internal class SingleUse<T:Any> {
    private var ticket=0L
    private var value:T?=null
    @Synchronized fun offer(item:T):Long {
        value=item
        return ++ticket
    }
    @Synchronized fun take(id:Long):T? {
        if(id!=ticket) return null
        return value.also { value=null }
    }
}
