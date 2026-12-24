"""Generates the DELTOID logo SVGs and comparison sheet. Run: python3 build_logos.py"""
from pathlib import Path
HERE = Path(__file__).parent
OUT = HERE / "logos"
P = lambda pts: "M" + "L".join(f"{x:.1f},{y:.1f}" for x, y in pts) + "Z"
def box(x, w, y=0, h=200): return P([(x,y),(x+w,y),(x+w,y+h),(x,y+h)])
def E(x): return P([(x+a,b) for a,b in [(0,0),(126,0),(126,46),(54,46),(54,78),(114,78),(114,122),(54,122),(54,154),(126,154),(126,200),(0,200)]])
def L(x): return P([(x,0),(x+54,0),(x+54,154),(x+118,154),(x+118,200),(x,200)])
def Tt(x): return box(x,160,0,46) + box(x+53,54,40,160)
def disc(cx, r, cy=100): return f"M{cx-r},{cy}a{r},{r} 0 1 0 {2*r},0a{r},{r} 0 1 0 {-2*r},0Z"
def Dshell(x): return f"M{x},0H{x+80}a100,100 0 0 1 0,200H{x}Z"
def D(x): return Dshell(x) + f"M{x+54},48V152H{x+80}a52,52 0 0 0 0,-104Z"
def Dtri(x): return Dshell(x) + P([(x+56,46),(x+56,154),(x+142,100)])
def Otri(cx): return disc(cx,100) + P([(cx,38),(cx+54,134),(cx-54,134)])
eo = lambda d: f'<path fill-rule="evenodd" d="{d}"/>'
solid = lambda d: f'<path d="{d}"/>'

# Delta: every counter is a triangle
delta = "0 0 1142 200", eo(Dtri(0)) + solid(E(206)+L(356)+Tt(484)+box(882,54)) + eo(Otri(754)) + eo(Dtri(962))

# Raise: the T, dead centre of the word, is a person doing a lateral raise
def raiser(x):  # arm span 0..180, weights outside it
    return (solid(box(x,180,0,42) + P([(x+a,b) for a,b in [(44,36),(136,36),(122,112),(134,200),(100,200),(90,132),(80,200),(46,200),(58,112)]])) + f'<circle cx="{x+90}" cy="-38" r="29"/>'
            + "".join(f'<rect x="{x+a}" y="-26" width="26" height="94" rx="7"/>' for a in (-18,172)))
raise_ = "0 -67 1200 267", eo(D(0)) + solid(E(206)+L(356)) + raiser(504) + eo(disc(816,100)+disc(816,48)) + solid(box(942,54)) + eo(D(1020))

# Heads: the muscle itself, three heads meeting at one point
def heads(i):
    shape = "M10,62Q110,-42 210,62Q190,150 110,226Q30,150 10,62Z"
    cut = '<path d="M54,-20L100,250M166,-20L120,250" stroke="#000" stroke-width="13" fill="none"/>'
    return (f'<mask id="{i}m" maskUnits="userSpaceOnUse" x="0" y="0" width="220" height="240"><rect width="220" height="240" fill="#fff"/>{cut}</mask>'
            f'<clipPath id="{i}c"><path d="M54,-20L100,250H120L166,-20Z"/></clipPath>'
            f'<g mask="url(#{i}m)"><path d="{shape}"/><path d="{shape}" fill="{{acc}}" clip-path="url(#{i}c)"/></g>')
heads_word = "0 0 1142 480", f'<g transform="translate(461 0)">{heads("w")}</g><g transform="translate(0 280)">' + eo(D(0)) + solid(E(206)+L(356)+Tt(484)+box(882,54)) + eo(disc(754,100)+disc(754,48)) + eo(D(962)) + '</g>'

def icon(body, x, y, w, h, fill):
    s = 512*fill/max(w, h)
    return "0 0 512 512", f'<g transform="translate({256-s*(x+w/2):.2f} {256-s*(y+h/2):.2f}) scale({s:.4f})">{body}</g>'
#        bg, ink on bg, accent on bg, ink on white, accent on white
opts = {
 "delta": ("Delta", "The openings in the D and O are deltas, the symbol for change. In the D it also reads as a play button.",
           ("#FF6F4E","#2A0712","#2A0712","#2A0712","#2A0712"), delta, icon(eo(Dtri(0)),0,0,180,200,.56)),
 "raise": ("Raise", "The T is a person doing a lateral raise, the classic deltoid exercise. It sits in the exact middle of the word.",
           ("#8FD3FF","#07294D","#07294D","#07294D","#07294D"), raise_, icon(raiser(0),-18,-67,216,267,.66)),
 "heads": ("Three heads", "The muscle itself: its front, side and rear heads meeting at one point.",
           ("#4A1DB5","#FFFFFF","#FFB0E3","#4A1DB5","#E0559F"), heads_word, icon(heads("i"),10,10,200,216,.62)),
}
def svg(vb, body, ink, acc, bg=None):
    r = f'<rect width="512" height="512" fill="{bg}"/>' if bg else ""
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{vb}" role="img" aria-label="DELTOID">{r}<g fill="{ink}">{body.replace("{acc}",acc)}</g></svg>'
OUT.mkdir(exist_ok=True)
sheet = ""
for k, (n, d, (bg, ink, acc, wi, wa), word, ic) in opts.items():
    (OUT/f"{k}-wordmark.svg").write_text(svg(*word, wi, wa))
    (OUT/f"{k}-wordmark-reversed.svg").write_text(svg(*word, ink, acc))
    (OUT/f"{k}-icon.svg").write_text(svg(*ic, ink, acc, bg))
    icons = "".join(f'<img src="logos/{k}-icon.svg" alt="{n} icon at {s}px" width="{s}" height="{s}" style="border-radius:{s*.225:.0f}px">' for s in (128, 60, 29))
    sheet += f'''<section><div class="hero" style="background:{bg}"><img src="logos/{k}-wordmark-reversed.svg" alt="DELTOID, {n} direction"></div>
<div class="side"><div><h2>{n}</h2><p>{d}</p></div><div class="icons">{icons}</div><img class="mono" src="logos/{k}-wordmark.svg" alt="{n} in black"></div></section>'''
(HERE/"logo-options.html").write_text(f'''<!DOCTYPE html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>DELTOID logo options</title>
<style>*{{box-sizing:border-box;margin:0}}body{{font:17px/1.5 "Avenir Next",Avenir,"Segoe UI",sans-serif;color:#000;background:#fff}}
section{{display:grid;grid-template-columns:minmax(0,2fr) minmax(280px,1fr);min-height:460px}}
.hero{{display:grid;place-items:center;padding:48px}}.hero img{{width:min(100%,680px)}}
.side{{padding:40px;display:flex;flex-direction:column;justify-content:space-between;gap:28px}}
h2{{font-size:30px;line-height:1.2;margin-bottom:8px}}.icons{{display:flex;align-items:flex-end;gap:18px}}.mono{{width:170px;filter:brightness(0)}}
@media(max-width:760px){{section{{grid-template-columns:minmax(0,1fr)}}.hero{{min-height:260px}}}}</style>{sheet}</html>''')
