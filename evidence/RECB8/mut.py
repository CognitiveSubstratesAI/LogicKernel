import importlib.util,sys
root='/home/shivaji1012/code/lk-scratch-recb8/'
sp=importlib.util.spec_from_file_location("R",root+"tools/mutants/RECB.py")
m=importlib.util.module_from_spec(sp); sp.loader.exec_module(m)
key=sys.argv[1]
ds=[d for d in m.MUTANTS if d['id'].split()[0]==key]
assert len(ds)==1
d=ds[0]
p=root+d['file']
s=open(p).read()
assert s.count(d['old'])==1
open(p,'w').write(s.replace(d['old'],d['new']))
print("applied",d['id'][:60])
