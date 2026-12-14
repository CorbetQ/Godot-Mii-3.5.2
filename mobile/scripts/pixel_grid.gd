extends Control
# One drag is a single undo step, even across a fast swipe.
signal stroke_started
signal painted(art)
const N=preload("res://scripts/outfit.gd").SIDE
var brush="1"
var mirror=false
var inks=[]
var pixels=""
var last=Vector2i(-1,-1)
var drawing=false
var filling=false

func setup(outfit,base):
	inks=[base]
	for id in 4: inks.append(Color(outfit["ink"+str(id+1)]))
	pixels=outfit.art if outfit.art!="" else "0".repeat(N*N)
	mouse_default_cursor_shape=CURSOR_CROSS
	queue_redraw()

func _draw():
	var step=size.x/N
	for i in N*N:
		draw_rect(Rect2((i%N)*step,int(i/N)*step,step+0.3,step+0.3),inks[int(pixels[i])])
	for i in N+1:
		var s=i*step
		var c=Color("dfedfba0") if i%6==0 else Color("94b5cb73")
		draw_line(Vector2(s,0),Vector2(s,size.y),c)
		draw_line(Vector2(0,s),Vector2(size.x,s),c)

func fill(start):
	var original=pixels[start]
	if original==brush: return
	var cells=[start]
	while cells:
		var at=cells.pop_back()
		if pixels[at]!=original: continue
		pixels[at]=brush
		if at%N>0: cells.append(at-1)
		if at%N<N-1: cells.append(at+1)
		if at>=N: cells.append(at-N)
		if at<N*(N-1): cells.append(at+N)

func plot(point):
	var p=Vector2i((point*N/size.x).floor())
	if p.x<0 or p.x>=N or p.y<0 or p.y>=N:
		last=Vector2i(-1,-1)
		return
	if filling:
		if last.x>=0: return
		last=p
		fill(p.y*N+p.x)
		if mirror: fill(p.y*N+N-1-p.x)
		queue_redraw()
		painted.emit("" if pixels=="0".repeat(N*N) else pixels)
		return
	if p==last: return
	if last.x<0: last=p
	var distance=max(1,abs(p.x-last.x),abs(p.y-last.y))
	for i in range(1,distance+1):
		var cell=Vector2i(Vector2(last).lerp(Vector2(p),float(i)/distance).round())
		pixels[cell.y*N+cell.x]=brush
		if mirror: pixels[cell.y*N+N-1-cell.x]=brush
	last=p
	queue_redraw()
	painted.emit("" if pixels=="0".repeat(N*N) else pixels)

func _gui_input(event):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		drawing=event.pressed
		last=Vector2i(-1,-1)
		if drawing:
			stroke_started.emit()
			plot(event.position)
		accept_event()
	if event is InputEventMouseMotion and drawing and not filling and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		plot(event.position)
		accept_event()
