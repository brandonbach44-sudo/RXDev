import numpy as np
from sim3 import tier_probs
from gems import GEMS
PRIZED = {"Glacier Pearl","Paraiba Tourmaline","Ghostlight","Benitoite","Emberheart","Grandidierite",
          "Stormglass","Frostmoon Pearl","Aurora Prism","Leviathan Pearl",
          "Imperial Topaz","Abyss Pearl","Prism Quartz","Spinel","Zircon"}
rng=np.random.default_rng(11)
def gem_probs(cave, L, w):
    p=tier_probs(cave,L); out={}
    for name,tier,c in GEMS:
        if c!=cave+1: continue
        sib=[g for g in GEMS if g[2]==c and g[1]==tier]
        weights={g[0]:(w if g[0] in PRIZED else 1.0) for g in sib}
        out[name]=p.get(tier,0)*weights[name]/sum(weights.values())
    return out
def comp(cave,L,w,trials=3000):
    ps=np.array(list(gem_probs(cave,L,w).values()))
    t=rng.geometric(ps,size=(trials,len(ps))).max(axis=1)/1600
    return np.median(t)
if __name__=='__main__':
  arrival=[1.0,1.1,1.2,1.4,1.6,2.2,3.8,5.7,9.3,14.5,23.7,39.1]
  for w in [1.0,0.2,0.1]:
    print('prized weight',w, ' '.join(f"C{c+1}:{comp(c,arrival[c],w):.1f}h" for c in range(12)))
