# res.py FILE CHOICE...  : resolve conflict hunks in order; choice h=HEAD t=THEIRS b=both(head then theirs)
import re,sys
p=sys.argv[1]; ch=sys.argv[2:]
s=open(p).read()
it=iter(ch)
def f(m):
    c=next(it)
    return {"h":m.group(1),"t":m.group(2),"b":m.group(1)+m.group(2)}[c]
n=len(re.findall(r"<<<<<<< [^\n]*\n.*?=======\n.*?>>>>>>> [^\n]*\n",s,re.S))
assert n==len(ch),(n,len(ch))
s=re.sub(r"<<<<<<< [^\n]*\n(.*?)=======\n(.*?)>>>>>>> [^\n]*\n",f,s,flags=re.S)
open(p,"w").write(s)
