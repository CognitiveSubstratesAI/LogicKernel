# portcheck.py: (b) every `# PORT:` line added over origin/main is directly followed by a definition (after comment lines and docstrings)
# whose line holds the Julia name (`as X`, else the C name); (b2) each (C file, C name) added once.
import re,subprocess,sys,collections
W="/home/shivaji1012/code/lk-lane-s02"
files=subprocess.run(["git","-C",W,"diff","--name-only","--diff-filter=AM","origin/main","HEAD","--","src"],capture_output=True,text=True).stdout.split()
defre=re.compile(r'^(?:@\w+\s+)*(?:function|const|struct|mutable struct|abstract type|macro|@enum|primitive type)\b|^[A-Za-z_][\w!]*(?:\{[^}]*\})?\(.*\)(?:\s*where.*)?\s*=|^[A-Za-z_][\w!]*\s*(?:::[^=]+)?=[^=]|^@\w+')
res=collections.defaultdict(list);seen=collections.Counter();bad=[];n=0
for f in files:
    L=open(W+"/"+f).read().split("\n")
    # lines of origin/main for this file, to tell added markers
    old=subprocess.run(["git","-C",W,"show","origin/main:"+f],capture_output=True,text=True).stdout.split("\n")
    oldset=collections.Counter(l for l in old if l.startswith("# PORT:"))
    cur=collections.Counter()
    for i,l in enumerate(L):
        if not l.startswith("# PORT:"): continue
        cur[l]+=1
        if cur[l]<=oldset[l]: continue
        n+=1
        m=re.match(r"# PORT: (\S+) (\S+)(?: as (\S+))?",l)
        if not m: bad.append((f,i+1,"unparsed",l[:60]));continue
        cf,cn,jn=m.groups(); seen[(cf,cn)]+=1
        j=i+1
        while j<len(L):
            s=L[j]
            if s.startswith("#") or s.strip()=="" : j+=1;continue
            if s.startswith('"'):
                if s.startswith('"""') and not (len(s)>5 and s.rstrip().endswith('"""')):
                    j+=1
                    while j<len(L) and '"""' not in L[j]: j+=1
                j+=1;continue
            break
        d=L[j] if j<len(L) else ""
        names=[jn] if jn else [cn.lstrip("$")]
        nm=(jn or cn.lstrip("$")).rstrip(",")
        if not defre.match(d) or nm not in d:
            # the next marker may directly follow (a group of markers over one definition)
            bad.append((f,i+1,cn,d[:70]))
print("added markers",n,"distinct",len(seen),"names added more than once:",[(k,v) for k,v in seen.items() if v>1])
print("not followed by a definition of its name:",len(bad))
for b in bad: print("  ",*b)
