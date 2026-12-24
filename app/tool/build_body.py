"""Turns the MIT-licensed react-native-body-highlighter shapes into named muscle-head regions.
Usage: python3 tool/build_body.py <body.json>   ->  assets/body/body.json"""
import json, sys
src = json.load(open(sys.argv[1]))
R = {  # view -> slug -> region per sub-path index (None keeps the shape as plain body)
 'mf': {'neck':['neck']*3,'trapezius':['traps_upper'],'deltoids':['DF'],'chest':['CH'],'biceps':['BI'],'triceps':['triceps_long'],
        'obliques':['serratus']*4+['obliques']*4,'abs':['abs']*4,'forearm':['forearm_ext','forearm_flex','forearm_flex'],
        'adductors':['adductors','hipflexors','adductors'],'quadriceps':['quad_rf','quad_vl','quad_vm'],
        'tibialis':['tibialis'],'calves':['fibularis','calf_med']},
 'ff': {'neck':['neck']*3,'trapezius':['traps_upper'],'deltoids':['delt_side','delt_front'],'chest':['CH'],'biceps':['BI'],'triceps':['triceps_long'],
        'obliques':['serratus','serratus','obliques','serratus','obliques','serratus'],'abs':['abs']*4,
        'forearm':['forearm_flex','forearm_flex','forearm_ext','forearm_flex'],'adductors':['adductors','adductors','hipflexors'],
        'quadriceps':['quad_rf','quad_vl','quad_vm'],'tibialis':['tibialis'],'calves':['calf_med','fibularis']},
 'mb': {'neck':['neck'],'trapezius':['TR'],'deltoids':['DB'],'upper-back':['cuff','lats','cuff'],'triceps':['triceps_long','triceps_long','triceps_lat'],
        'lower-back':['obliques','erectors'],'forearm':['forearm_ext','forearm_ext','forearm_ext','forearm_flex'],'gluteal':['glute_med','glute_max'],
        'adductors':['adductors'],'hamstring':['quad_vl','ham_st','ham_bf','ham_sm'],'calves':['calf_lat','soleus','calf_med','soleus']},
 'fb': {'neck':['neck'],'trapezius':['TR'],'deltoids':['DB'],'upper-back':['cuff','lats'],'triceps':['triceps_lat','triceps_med','triceps_long'],
        'lower-back':['obliques','erectors'],'forearm':['forearm_ext','forearm_ext','forearm_ext','forearm_flex'],'gluteal':['glute_med','glute_max'],
        'adductors':['adductors','ham_sm'],'hamstring':['quad_vl','ham_bf','ham_st'],'calves':['calf_lat','soleus','calf_med','soleus']},
}
# One drawn shape, several heads: cut at fractions of the shape's own box.
# 'x' cuts from the outside of the body inwards, 'y' cuts from the top down.
SPLIT = {'CH':('y',[('chest_upper',0,.36),('chest_lower',.36,1)]), 'BI':('x',[('biceps_long',0,.5),('biceps_short',.5,1)]),
         'DF':('x',[('delt_side',0,.42),('delt_front',.42,1)]), 'DB':('x',[('delt_side',0,.4),('delt_rear',.4,1)]),
         'TR':('y',[('traps_upper',0,.24),('traps_mid',.24,.56),('traps_lower',.56,1)])}
import re
def bbox(path):
    '''Rough box from the end points of each segment. Enough to pair a left shape with its mirror image.'''
    pos, xs, ys, x, y, sx, sy, cmd = 0, [], [], 0, 0, 0, 0, ''
    num = re.compile(r'[\s,]*(-?\d*\.?\d+(?:e-?\d+)?)'); flag = re.compile(r'[\s,]*([01])'); let = re.compile(r'[\s,]*([a-zA-Z])')
    count = dict(m=2, l=2, h=1, v=1, c=6, s=4, q=4, t=2, a=7, z=0)
    while True:
        m = let.match(path, pos)
        if m: cmd, pos = m[1], m.end()
        elif not num.match(path, pos): break
        k, rel, a = cmd.lower(), cmd.islower(), []
        for i in range(count[k]):
            m = (flag if k == 'a' and i in (3, 4) else num).match(path, pos); a.append(float(m[1])); pos = m.end()
        if k == 'z': x, y = sx, sy; continue
        if k == 'h': x = a[0] + (x if rel else 0)
        elif k == 'v': y = a[0] + (y if rel else 0)
        else: x, y = a[-2] + (x if rel else 0), a[-1] + (y if rel else 0)
        if k == 'm': sx, sy, cmd = x, y, 'l' if rel else 'L'
        xs.append(x); ys.append(y)
    return min(xs), min(ys), max(xs), max(ys)

def pair(left, right, mid):
    '''For each right shape, the index of the left shape it mirrors. The source lists them in different orders.'''
    L = [bbox(d) for d in left]
    def far(b, i): m = (2 * mid - L[i][2], L[i][1], 2 * mid - L[i][0], L[i][3]); return sum(abs(p - q) for p, q in zip(b, m))
    return [min(range(len(L)), key=lambda i: far(bbox(d), i)) for d in right]

out = {}
for v, parts in src.items():
    rows = []
    boxes = [bbox(d) for sides in parts.values() for k in 'lr' for d in sides[k]]
    mid = (min(b[0] for b in boxes) + max(b[2] for b in boxes)) / 2
    for slug, sides in parts.items():
        twin = pair(sides['l'], sides['r'], mid) if sides['l'] else []
        for key in 'clr':
            for i, d in enumerate(sides[key]):
                if key == 'r' and twin: i = twin[i]
                names = R[v].get(slug)
                if names is None: rows.append(['', key, d]); continue
                name = names[min(i, len(names)-1)]
                if name in SPLIT:
                    ax, cuts = SPLIT[name]
                    for r, a, b in cuts: rows.append([r, key, d, ax, a, b])
                else: rows.append([name, key, d])
    out[v] = rows
json.dump(out, open('assets/body/body.json','w'), separators=(',',':'))
print({v: len(r) for v, r in out.items()}, sorted({x[0] for r in out.values() for x in r}))
