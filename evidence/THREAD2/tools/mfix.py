# mfix.py : drop the 2nd+ occurrence of duplicate manifest rows
import re,collections
p="/home/shivaji1012/code/lk-lane-s02/test/static_analysis_manifest.jl"
L=open(p).read().split("\n")
seen=set(); out=[]
for l in L:
    m=re.match(r"^\s*\((LK\.[\w!.]+),\s*(Tuple\{.*\}),\s*(true|false)\)",l)
    if m:
        k=(m.group(1),m.group(2))
        if k in seen: print("drop",l.strip()); continue
        seen.add(k)
    out.append(l)
open(p,"w").write("\n".join(out))
