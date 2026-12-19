"""Draws the Starling marks. Run: python3 gen.py  -> *.svg next to this file."""
INK,TEAL,VIOLET,CREAM,GOLD="#11131C","#2FB5A0","#7459D9","#F4EBD3","#F2B632"
R="M256 44C268 84 288 108 294 152C346 176 424 210 482 286C414 268 352 278 308 322C302 360 308 400 326 452L256 424Z"
L="M256 44C244 84 224 108 218 152C166 176 88 210 30 286C98 268 160 278 204 322C210 360 204 400 186 452L256 424Z"
BEAK="M256 44C264 71 275 91 283 112L256 124L229 112C237 91 248 71 256 44Z"
def spark(x,y,r):
    k=r*.22
    return f"M{x} {y-r}L{x+k:.1f} {y-k:.1f}L{x+r} {y}L{x+k:.1f} {y+k:.1f}L{x} {y+r}L{x-k:.1f} {y+k:.1f}L{x-r} {y}L{x-k:.1f} {y-k:.1f}Z"
SP=" ".join(spark(*s) for s in [(256,186,20),(222,236,15),(292,240,15),(256,288,17),(330,218,12),(180,220,12),(236,346,11),(280,352,11)])
def svg(body,vb="0 0 512 512"): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{vb}">{body}</svg>\n'
def flight(l,r,beak,sp,rot=0):
    b=f'<path fill="{l}" d="{L}"/><path fill="{r}" d="{R}"/>'
    if beak: b+=f'<path fill="{beak}" d="{BEAK}"/>'
    if sp: b+=f'<path fill="{sp}" d="{SP}"/>'
    return f'<g transform="rotate({rot} 256 256)">{b}</g>'
w=lambda n,s:open(n,"w").write(s)
w("mark.svg",svg(flight(TEAL,VIOLET,GOLD,CREAM,32)))
w("mark-simple.svg",svg(flight(TEAL,VIOLET,GOLD,None,32)))
w("mark-mono.svg",svg(flight("currentColor","currentColor",None,None,32)))
# B: perched, in profile
body="M398 150C380 108 330 92 290 112C250 130 236 168 208 206C164 262 112 318 60 420L150 378C196 396 262 384 306 340C352 296 366 238 368 186Z"
w("perched.svg",svg(f'<path fill="{VIOLET}" d="{body}"/><path fill="{TEAL}" d="M208 206C164 262 112 318 60 420L150 366C226 350 282 292 290 214C268 196 236 188 208 206Z"/><path fill="{GOLD}" d="M392 138L476 164L370 190Z"/><circle cx="336" cy="146" r="11" fill="{INK}"/><path fill="{CREAM}" d="{spark(318,232,15)} {spark(330,288,12)} {spark(272,330,13)} {spark(246,244,13)} {spark(212,288,11)} {spark(290,176,10)}"/>'))
# C: murmuration, a flock that makes a star
import math
pts=[]
for a in range(4):
    for i,(d,s) in enumerate([(62,.22),(124,.17),(182,.125),(226,.085)]):
        t=math.radians(a*90+ (0,7,11,13)[i])
        pts.append((256+d*math.sin(t),256-d*math.cos(t),s,a*90+(0,7,11,13)[i],a))
fl="".join(f'<g transform="translate({x:.1f} {y:.1f}) rotate({r+78}) scale({s}) translate(-256 -256)"><path fill="{(TEAL,VIOLET,TEAL,VIOLET)[a]}" d="{L} {R}"/></g>' for x,y,s,r,a in pts)
w("murmuration.svg",svg(fl))
