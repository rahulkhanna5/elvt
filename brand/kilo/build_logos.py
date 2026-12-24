"""Generates the KILO logo SVGs and comparison sheet. Run: python3 build_logos.py"""
from pathlib import Path
HERE = Path(__file__).parent
OUT = HERE / "logos"
P = lambda pts: "M" + "L".join(f"{x:.1f},{y:.1f}" for x, y in pts) + "Z"
K = [(0,0),(54,0),(54,78),(112,0),(178,0),(104,96),(182,200),(114,200),(68,136),(54,154),(54,200),(0,200)]
def kpath(x=0, y=0, s=1): return P([(x+a*s, y+b*s) for a, b in K])
def box(x, w, y=0, h=200): return P([(x,y),(x+w,y),(x+w,y+h),(x,y+h)])
def ell(x, s, w, t): return P([(x,0),(x+s,0),(x+s,200-t),(x+w,200-t),(x+w,200),(x,200)])

# Plate: the K is the spokes of a grip plate, the O is a bare plate
def plate(cid):
    return (f'<clipPath id="{cid}"><circle cx="110" cy="100" r="100"/></clipPath>'
            '<g fill="none" stroke="{ink}"><circle cx="110" cy="100" r="94" stroke-width="32"/>'
            f'<g clip-path="url(#{cid})" stroke-width="40"><path d="M80,-10V210M84,114L190,-6M112,82L190,214"/></g></g>')
plate_word = "0 -10 666 220", plate("pw") + f'<path d="{box(248,46)}{ell(322,46,112,44)}"/><circle cx="556" cy="100" r="85" fill="none" stroke="{{ink}}" stroke-width="50"/>'

# Kettlebell: the O grows a handle
def bell(x, inner):
    return (f'<path d="M{x-50},60L{x-38},-38Q{x-34},-60 {x-12},-60H{x+12}Q{x+34},-60 {x+38},-38L{x+50},60" fill="none" stroke="{{ink}}" stroke-width="28"/>'
            f'<path fill-rule="evenodd" d="M{x-44},200A98,98 0 1 1 {x+44},200Z{inner}"/>')
hole = "M546,112a36,36 0 1 0 -72,0a36,36 0 1 0 72,0Z"
bell_word = "0 -74 608 274", f'<path d="{kpath()}{box(202,54)}{ell(280,54,122,46)}"/>' + bell(510, hole)

# Stack: the K's stem is a weight stack with the pin set
def stack():
    slabs = "".join(box(24, 66, i*41.6, 33.6) for i in (0,1,2,4))
    return (f'<path d="{slabs}{P([(100,100),(162,0),(232,0),(168,100),(232,200),(162,200)])}"/>'
            f'<path fill="{{acc}}" d="{box(24,66,124.8,33.6)}{box(0,26,135.6,12)}"/>')
stack_word = "0 0 676 200", stack() + f'<path d="{box(254,58)}{ell(338,58,126,46)}"/><circle cx="574" cy="100" r="73" fill="none" stroke="{{ink}}" stroke-width="54"/>'

def icon(body, x, y, w, h, fill):
    s = 512*fill/max(w, h)
    return "0 0 512 512", f'<g transform="translate({256-s*(x+w/2):.2f} {256-s*(y+h/2):.2f}) scale({s:.4f})">{body}</g>'
#        bg, ink on bg, accent on bg, ink on white, accent on white
opts = {
 "plate": ("Plate", "The K forms the spokes of a grip plate, and the O is a plate seen face on.",
           ("#D31F2E","#FFFFFF","#FFFFFF","#D31F2E","#D31F2E"), plate_word, icon(plate("pi"),0,-10,220,220,.68)),
 "kettlebell": ("Kettlebell", "The O grows a handle. The app icon is the same bell with a K cut into it.",
           ("#CBBBFF","#2A1266","#2A1266","#2A1266","#2A1266"), bell_word, icon(bell(100, kpath(57,63,.5)),2,-74,196,274,.7)),
 "stack": ("Stack", "The K's stem is a gym weight stack, with the pin marking the weight you chose.",
           ("#0F3B57","#F3F7F8","#FFC629","#0F3B57","#E0A100"), stack_word, icon(stack(),0,0,232,200,.6)),
}
def svg(vb, body, ink, acc, bg=None):
    r = f'<rect width="512" height="512" fill="{bg}"/>' if bg else ""
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{vb}" role="img" aria-label="KILO">{r}<g fill="{ink}">{body.replace("{ink}",ink).replace("{acc}",acc)}</g></svg>'
OUT.mkdir(exist_ok=True)
sheet = ""
for k, (n, d, (bg, ink, acc, wi, wa), word, ic) in opts.items():
    (OUT/f"{k}-wordmark.svg").write_text(svg(*word, wi, wa))
    (OUT/f"{k}-wordmark-reversed.svg").write_text(svg(*word, ink, acc))
    (OUT/f"{k}-icon.svg").write_text(svg(*ic, ink, acc, bg))
    icons = "".join(f'<img src="logos/{k}-icon.svg" alt="{n} icon at {s}px" width="{s}" height="{s}" style="border-radius:{s*.225:.0f}px">' for s in (128, 60, 29))
    sheet += f'''<section><div class="hero" style="background:{bg}"><img src="logos/{k}-wordmark-reversed.svg" alt="KILO, {n} direction"></div>
<div class="side"><div><h2>{n}</h2><p>{d}</p></div><div class="icons">{icons}</div><img class="mono" src="logos/{k}-wordmark.svg" alt="{n} in black"></div></section>'''
(HERE/"logo-options.html").write_text(f'''<!DOCTYPE html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>KILO logo options</title>
<style>*{{box-sizing:border-box;margin:0}}body{{font:17px/1.5 "Avenir Next",Avenir,"Segoe UI",sans-serif;color:#000;background:#fff}}
section{{display:grid;grid-template-columns:minmax(0,2fr) minmax(280px,1fr);min-height:460px}}
.hero{{display:grid;place-items:center;padding:48px}}.hero img{{width:min(100%,620px)}}
.side{{padding:40px;display:flex;flex-direction:column;justify-content:space-between;gap:28px}}
h2{{font-size:30px;line-height:1.2;margin-bottom:8px}}.icons{{display:flex;align-items:flex-end;gap:18px}}.mono{{width:130px;filter:brightness(0)}}
@media(max-width:760px){{section{{grid-template-columns:minmax(0,1fr)}}.hero{{min-height:260px}}}}</style>{sheet}</html>''')
