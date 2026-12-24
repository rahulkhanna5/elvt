"""Generates the ELVT logo SVGs and comparison sheet. Run: python3 build_logos.py"""
from pathlib import Path
OUT = Path(__file__).parent / "logos"
P = lambda pts: "M" + "L".join(f"{x:.1f},{y:.1f}" for x, y in pts) + "Z"
T = {"press": ("#1F2FD6", "#E3EBFF"), "incline": ("#FFB31A", "#3B0F33"), "lanes": ("#0B4A3A", "#FFB9D3")}  # bg, ink

# Press: the V is a lifter, arms locked out under a barbell
def lifter(x):
    return (f'<path d="{P([(x,0),(x+54,0),(x+100,128),(x+146,0),(x+200,0),(x+128,200),(x+72,200)])}"/>'
            f'<circle cx="{x+100}" cy="24" r="27"/>'
            f'<path d="M{x-12},-46h224v24h-224z"/>'
            f'<rect x="{x-30}" y="-72" width="24" height="76" rx="6"/><rect x="{x+206}" y="-72" width="24" height="76" rx="6"/>')
def press():
    E = P([(0,0),(136,0),(136,46),(52,46),(52,78),(124,78),(124,122),(52,122),(52,154),(136,154),(136,200),(0,200)])
    L = P([(172,0),(224,0),(224,154),(304,154),(304,200),(172,200)])
    x = 576
    t = P([(x,0),(x+164,0),(x+164,46),(x+108,46),(x+108,200),(x+56,200),(x+56,46),(x,46)])
    return "0 -72 740 272", f'<path d="{E}{L}{t}"/>' + lifter(330)

# Incline: every letter is taller than the last
def ramp(shape, x0, h): return P([(x0+x, 300 - f*h(x0+x)) for x, f in shape])
def Es(w, s): return [(0,0),(w,0),(w,.22),(s,.22),(s,.39),(w*.9,.39),(w*.9,.61),(s,.61),(s,.78),(w,.78),(w,1),(0,1)]
def incline():
    h = lambda x: 112 + .25*x
    L = [(0,0),(112,0),(112,.22),(48,.22),(48,1),(0,1)]
    V = [(0,1),(54,1),(92,.38),(130,1),(184,1),(120,0),(64,0)]
    t = [(0,1),(164,1),(164,.78),(110,.78),(110,0),(54,0),(54,.78),(0,.78)]
    d = ramp(Es(130,44),0,h)+ramp(L,156,h)+ramp(V,270,h)+ramp(t,460,h)
    top = 300-h(624)
    return f"0 {top:.0f} 624 {300-top:.0f}", f'<path d="{d}"/>'

# Lanes: parallel track lanes, bends included
def over(p):  # gaps run 2 units past open ends so no hairline shows
    for a, b in (("H156","H158"),("H140","H142"),("H330","H332"),("M552","M550")): p = p.replace(a, b)
    return p
def lanes(paths, w, vid, ws=(60,36,12)):
    p = "".join(f'<path d="{d}"/>' for d in paths)
    layers = "".join(f'<g stroke="{c}" stroke-width="{s}">{over(p) if c == '#000' else p}</g>' for s, c in zip(ws, ("#fff","#000","#fff")))
    return (f'<mask id="{vid}" maskUnits="userSpaceOnUse" x="0" y="0" width="{w}" height="240"><g fill="none" stroke-linejoin="round">{layers}</g></mask>'
            f'<rect width="{w}" height="240" mask="url(#{vid})"/>')
E_ = ["M156,30H90A60,60 0 0 0 30,90V150A60,60 0 0 0 90,210H156", "M30,120H140"]
def lanes_word():
    return "0 0 722 240", lanes(E_ + ["M214,-10V150A60,60 0 0 0 274,210H330", "M335,-30L430,205L525,-30", "M552,30H722M637,30V240"], 722, "lw")

def svg(vb, body, ink, bg=None, title="ELVT"):
    x, y, w, h = map(float, vb.split())
    r = f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{bg}"/>' if bg else ""
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{vb}" role="img" aria-label="{title}">{r}<g fill="{ink}">{body}</g></svg>'
def icon(body, x, y, w, h, fill=.62):
    s = 512*fill/max(w, h)
    return "0 0 512 512", f'<g transform="translate({256-s*(x+w/2):.2f} {256-s*(y+h/2):.2f}) scale({s:.4f})">{body}</g>'

ih = lambda x: 120 + .75*x
marks = {
 "press": (press(), icon(lifter(0), -30, -72, 260, 272, .7)),
 "incline": (incline(), icon(f'<path d="{ramp(Es(190,60),0,ih)}"/>', 0, 300-ih(190), 190, ih(190), .58)),
 "lanes": (lanes_word(), icon(lanes(E_, 156, "li"), 0, 0, 156, 240, .64)),
}
text = {
 "press": ("Press", "The V is a person locking out an overhead press. It works alone as the app icon."),
 "incline": ("Incline", "Each letter stands taller than the last, the way training loads build week by week."),
 "lanes": ("Lanes", "Letters drawn as running-track lanes, bends included. The stripes can extend into patterns."),
}
OUT.mkdir(exist_ok=True)
sheet = ""
for k, (word, ic) in marks.items():
    bg, ink = T[k]
    (OUT/f"{k}-wordmark.svg").write_text(svg(*word, ink=bg if k != "incline" else ink))
    (OUT/f"{k}-wordmark-reversed.svg").write_text(svg(*word, ink=ink if k != "incline" else bg))
    (OUT/f"{k}-icon.svg").write_text(svg(*ic, ink=ink, bg=bg))
    n, d = text[k]
    icons = "".join(f'<img src="logos/{k}-icon.svg" alt="{n} icon at {s}px" width="{s}" height="{s}" style="border-radius:{s*.225:.0f}px">' for s in (128, 60, 29))
    src = f"{k}-wordmark" + ("" if k == "incline" else "-reversed")
    sheet += f'''<section><div class="hero" style="background:{bg}"><img src="logos/{src}.svg" alt="ELVT, {n} direction"></div>
<div class="side"><div><h2>{n}</h2><p>{d}</p></div><div class="icons">{icons}</div><img class="mono" src="logos/{k}-wordmark.svg" alt="{n} in black"></div></section>'''
(OUT.parent/"logo-options.html").write_text(f'''<!DOCTYPE html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>ELVT logo options</title>
<style>*{{box-sizing:border-box;margin:0}}body{{font:17px/1.5 "Avenir Next",Avenir,"Segoe UI",sans-serif;color:#000;background:#fff}}
section{{display:grid;grid-template-columns:minmax(0,2fr) minmax(280px,1fr);min-height:460px}}
.hero{{display:grid;place-items:center;padding:48px}}.hero img{{width:min(100%,620px)}}
.side{{padding:40px;display:flex;flex-direction:column;justify-content:space-between;gap:28px}}
h2{{font-size:30px;line-height:1.2;margin-bottom:8px}}.icons{{display:flex;align-items:flex-end;gap:18px}}.mono{{width:130px;filter:brightness(0)}}
@media(max-width:760px){{section{{grid-template-columns:minmax(0,1fr)}}.hero{{min-height:260px}}}}</style>{sheet}</html>''')
