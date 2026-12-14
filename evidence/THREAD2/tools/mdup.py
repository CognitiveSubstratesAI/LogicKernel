import re,collections
s=open("/home/shivaji1012/code/lk-lane-s02/test/static_analysis_manifest.jl").read()
rows=re.findall(r"^\s*\((LK\.[\w!.]+),\s*(Tuple\{.*\}),\s*(true|false)\)",s,re.M)
c=collections.Counter((a,b) for a,b,_ in rows)
print([k for k,v in c.items() if v>1])
