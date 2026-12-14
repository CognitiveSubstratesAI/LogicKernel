# defdup.py : duplicate definitions (same exact header line) and duplicate names in src/*.jl (working tree)
import re,glob,collections
hdr=collections.defaultdict(list); names=collections.defaultdict(list); consts=collections.defaultdict(list)
for f in sorted(glob.glob("/home/shivaji1012/code/lk-lane-s02/src/*.jl")):
    for i,l in enumerate(open(f),1):
        m=re.match(r"^(?:@inline\s+)?function\s+([A-Za-z_][\w!]*)\s*(\(.*?)\s*$",l)
        if m: hdr[(m.group(1),re.sub(r"\s+"," ",m.group(2)))].append((f.split("/")[-1],i))
        m=re.match(r"^(?:@inline\s+)?([A-Za-z_][\w!]*)(\{[^=]*\})?\(([^=]*)\)(::[^=]+)?(\s+where\s+[^=]+)?\s*=[^=]",l)
        if m and not l.startswith("const"): hdr[(m.group(1),re.sub(r"\s+"," ",m.group(3)))].append((f.split("/")[-1],i))
        m=re.match(r"^const\s+([A-Za-z_][\w!]*)\s*=",l)
        if m: consts[m.group(1)].append((f.split("/")[-1],i))
for k,v in hdr.items():
    if len(v)>1: print("DUPHDR",k,v)
for k,v in consts.items():
    if len(v)>1: print("DUPCONST",k,v)
