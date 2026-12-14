extends Control
# A short, local accent. No input interception, timers or particles survive navigation.
var clock=0.0
var hearts=false
var radius=88.0
var shape=PackedVector2Array()

func begin(parent,at,span,heart):
	parent.add_child(self)
	mouse_filter=MOUSE_FILTER_IGNORE
	position=at
	hearts=heart
	radius=span
	if hearts:
		for i in 48:
			var a=i*TAU/48
			shape.append(Vector2(pow(sin(a),3),(-13*cos(a)+5*cos(2*a)+2*cos(3*a)+cos(4*a))/16))
	else:
		for i in 10: shape.append(Vector2.UP.rotated(i*PI/5)*(0.5 if i%2 else 1.0))

func _process(dt):
	clock+=dt
	if clock>1.17: queue_free()
	else: queue_redraw()

func _draw():
	for i in 8:
		var t=clampf((clock-0.053*(i%4))/0.97,0,1)
		if t<=0 or t>=1: continue
		var drift=Vector2(1 if i%2 else -1,0).rotated((i/2-1.6)*0.63)
		var center=drift*radius*(0.62+0.54*(1-pow(1-t,2)))
		center.y+=radius*(-0.55*t if hearts else 0.41*t*t-0.42*t)
		var scale_px=(8+i%4)*sin(pow(t,0.64)*PI)
		draw_set_transform(center,drift.x*(t-0.5)*(0.8 if hearts else 2.2),Vector2.ONE*scale_px)
		draw_colored_polygon(shape,Color(["ff4160","fb7198"][i%2] if hearts else ["ffad25","ffd54c"][i%2]))
