# mutcheck.py [files...] : mutant files the branch adds over origin/main: rows, <=256, unique ids, new != old, old exactly once in its file
import runpy,subprocess,sys,collections
W="/home/shivaji1012/code/lk-lane-s02"
files=sys.argv[1:] or subprocess.run(["git","-C",W,"diff","--name-only","--diff-filter=AM","origin/main","HEAD","--","tools/mutants"],capture_output=True,text=True).stdout.split()
tot=0;bad=0
for f in files:
    f=f if f.startswith("tools/") else "tools/mutants/"+f
    ms=runpy.run_path(W+"/"+f)["MUTANTS"]; tot+=len(ms)
    ids=collections.Counter(m["id"].split()[0] for m in ms)
    probs=[]
    if len(ms)>256: probs.append("rows>256")
    for i,c in ids.items():
        if c>1: probs.append("dup id "+i)
    cache={}
    for m in ms:
        if m["new"]==m["old"]: probs.append("new==old "+m["id"])
        p=W+"/"+m["file"]
        t=cache.setdefault(p,open(p).read())
        n=t.count(m["old"])
        if n!=1: probs.append("old x%d: %s"%(n,m["id"]))
    print(f,len(ms),"OK" if not probs else probs)
    bad+=len(probs)
print("total rows",tot,"problems",bad)
