import subprocess,re,sys
W="/home/shivaji1012/code/lk-lane-s02"
p=sys.argv[1]
s=open(W+"/"+p).read()
# markers by name after resolving? list marker->count in the file (conflict markers included)
from collections import Counter
c=Counter(re.findall(r"^# PORT: (.*)$",s,re.M))
print([k for k,v in c.items() if v>1])
print([(m.start(),m.group(0)[:7]) for m in re.finditer(r"^(<<<<<<<|=======|>>>>>>>)",s,re.M)])
