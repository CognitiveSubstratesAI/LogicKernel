import subprocess,re,pickle,threading,collections,json,sys
D="/tmp/claude-1000/s/999818198650/scratchpad/fli1/"
names={r[1] for r in json.load(open(D+"cdefs.json"))}
def git(*a,inp=None): return subprocess.run(["git",*a],input=inp,capture_output=True,text=True,errors="ignore").stdout
refs=git("for-each-ref","--format=%(refname)").split()
out=git("cat-file","--batch-check",inp="\n".join(r+":src" for r in refs)+"\n").split("\n")
tree_refs=collections.defaultdict(list)
for r,l in zip(refs,out):
    p=l.split()
    if len(p)>=2 and p[1]=="tree": tree_refs[p[0]].append(r)
tree_files={}
allb=set()
for tr in tree_refs:
    fs={}
    for l in git("ls-tree","-r",tr).split("\n"):
        if l.endswith(".jl"):
            sha=l.split()[2]; path=l.split("\t",1)[1]; fs[path]=sha; allb.add(sha)
    tree_files[tr]=fs
allb=sorted(allb)
pat=re.compile(r'^# PORT: (\S+) (\S+)(?: as (\S+))?',re.M)
defpat=re.compile(r'^[ \t]*(?:@inline[ \t]+|@noinline[ \t]+)?(?:function[ \t]+|const[ \t]+)([A-Za-z_]\w*!?)[ \t]*(?:\(|=|\{)',re.M)
p=subprocess.Popen(["git","cat-file","--batch"],stdin=subprocess.PIPE,stdout=subprocess.PIPE)
threading.Thread(target=lambda:(p.stdin.write(("\n".join(allb)+"\n").encode()),p.stdin.close())).start()
bm={};bd={}
for b in allb:
    h=p.stdout.readline().split(); n=int(h[2]); data=p.stdout.read(n); p.stdout.read(1)
    t=data.decode("utf8","ignore")
    m=[x for x in pat.findall(t) if x[1] in names or (x[2] and x[2] in names)]
    if m: bm[b]=m
    dd=[x for x in defpat.findall(t) if x in names]
    if dd: bd[b]=dd
mk=collections.defaultdict(lambda:collections.defaultdict(set)); df=collections.defaultdict(lambda:collections.defaultdict(set))
for tr,fs in tree_files.items():
    for path,b in fs.items():
        for cf,n,a in bm.get(b,[]):
            for r in tree_refs[tr]: mk[n][(cf,a,path)].add(r)
            if a in names:
                for r in tree_refs[tr]: mk[a][(cf,"alias-of:"+n,path)].add(r)
        for n in bd.get(b,[]):
            for r in tree_refs[tr]: df[n][path].add(r)
pickle.dump(({k:{kk:sorted(vv) for kk,vv in v.items()} for k,v in mk.items()},{k:{kk:sorted(vv) for kk,vv in v.items()} for k,v in df.items()}),open(D+"refs2.pkl","wb"))
print("done",len(mk),len(df))
