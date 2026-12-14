extends "res://scripts/diorama.gd"
# Apartment built in the same scene coordinates as the studio.
var style
var trophies

func booth():
	var wall=["ffcfac","a9dfd9","d5c7f7","a0c9f8"][style[0]]
	var wood=["ab6552","e69a5e","927674","5b5876"][style[1]]
	var seat=["e74759","429fee","fa9b40","44be97"][style[2]]
	box(Vector3(0,1.9,-2.36),Vector3(6,4,0.12),wall)
	for x in 22: box(Vector3(-2.31+x*0.22,1.8,-2.29),Vector3(0.06,4,0.02),Color(wall).lightened(0.22))
	for i in 17: box(Vector3(0,-0.09,-2.3+0.32*i),Vector3(6,0.18,0.315),Color(wood).lightened((i%3)*0.04))
	box(Vector3(0,0.1,-2.2),Vector3(5,0.2,0.15),"fff4e2")
	box(Vector3(0,1.9,-2.18),Vector3(1.47,1.31,0.15),"fff8e6")
	box(Vector3(0,1.9,-2.08),Vector3(1.32,1.16,0.04),"78d2f3")
	ball(Vector3(0.39,2.18,-2.04),Vector3.ONE*0.16,"ffdf65")
	for i in [-1,1]:
		ball(Vector3(i*0.33,1.48,-2.03),Vector3(0.32,0.16,0.03),"78c571")
		box(Vector3(0,1.9,-1.99),Vector3(1.36,0.044,0.04) if i==1 else Vector3(0.044,1.16,0.04),"fff8e6")
	disc(Vector3(0,0.012,0.05),1.25,0.02,seat)
	for r in [1.12,1.17]: ring(Vector3(0,0.03,0.05),r,0.012,"ffefcd")
	for x in [-1.46,1.46]:
		if x>0 and style[3]==0:
			disc(Vector3(x,0.05,-1),0.29,0.1,wood)
			rod(Vector3(x,0,-1),Vector3(x,1.43,-1),0.04,"fff1c8")
			disc(Vector3(x,1.54,-1),0.37,0.44,"ffdb82")
		elif x>0 and style[3]==1:
			disc(Vector3(x,0.29,-1),0.32,0.58,"fff8e6")
			for i in 6: ball(Vector3(x+sin(i)*0.19,0.82+i*0.09,-1),Vector3(0.18,0.38,0.18),"56ae70",sin(i)*0.65)
		else:
			for i in [-1,1]:
				rod(Vector3(x+i*0.29,0,-1),Vector3(x+i*0.29,0.38,-1),0.06,wood)
				ball(Vector3(x+i*0.41,0.57,-1),Vector3(0.12,0.23,0.39),seat)
			ball(Vector3(x,0.74,-1.33),Vector3(0.49,0.49,0.21),seat)
			ball(Vector3(x,0.42,-1),Vector3(0.51,0.19,0.46),seat)
			ball(Vector3(x,0.78,-1.06),Vector3(0.27,0.23,0.14),"fff1cf",0.24)
	box(Vector3(-1.45,1.64,-2.04),Vector3(1.16,0.08,0.44),wood)
	for n in trophies:
		var at=Vector3(-1.82+n*0.37,1.73,-1.95)
		disc(at,0.126,0.1,"503b4a")
		rod(at,at+UP*0.29,0.04,"ffbf21")
		ball(at+UP*0.29,Vector3(0.15,0.16,0.15),["d88f5c","dce7ff","ffcb32"][n])
