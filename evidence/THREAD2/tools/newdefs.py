# newdefs.py : names defined by added lines of the index/working diff vs HEAD (src/*.jl) that HEAD (or earlier in the same file) already defines
import subprocess,re,sys
W="/home/shivaji1012/code/lk-lane-s02"
def sh(*a): return subprocess.run(["git","-C",W]+list(a),capture_output=True,text=True).stdout
d=sh("diff","HEAD","-U0","--","src")
cur=None; added=[]
for l in d.splitlines():
    if l.startswith("+++ b/"): cur=l[6:]
    elif l.startswith("+") and not l.startswith("+++"):
        m=re.match(r"^\+(?:@inline\s+)?function\s+([A-Za-z_][\w!]*)",l[0:]) or re.match(r"^\+(?:@inline\s+)?([A-Za-z_][\w!]*)(?:\{[^}]*\})?\([^=]*\)(?:::[^=]+)?\s*(?:where\s+[^=]+)?=[^=]",l)
        if m: added.append((cur,m.group(1)))
        m=re.match(r"^\+const\s+([A-Za-z_][\w!]*)\s*=",l)
        if m: added.append((cur,m.group(1)))
        m=re.match(r"^\+(?:mutable\s+)?struct\s+([A-Za-z_]\w*)",l)
        if m: added.append((cur,m.group(1)))
import glob
for f,n in added:
    pat=re.compile(r"^(?:@inline\s+)?(?:function\s+|const\s+|(?:mutable\s+)?struct\s+)?"+re.escape(n)+r"\b(?:\{[^}]*\})?\s*(\(|=)",re.M)
    old=sh("show","HEAD:"+f)
    # count in HEAD tree of all src
    cnt=0
    for ff in sh("ls-tree","--name-only","HEAD","src/").split():
        if ff.endswith(".jl"):
            cnt+=len(pat.findall(sh("show","HEAD:"+ff)))
    if cnt: print("ALREADY",n,"in HEAD",cnt,"added in",f)
print("added defs:",len(added))
