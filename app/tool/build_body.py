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
out = {}
for v, parts in src.items():
    rows = []
    for slug, sides in parts.items():
        for key in 'clr':
            for i, d in enumerate(sides[key]):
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
