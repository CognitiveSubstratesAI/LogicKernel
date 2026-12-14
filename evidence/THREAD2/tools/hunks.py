import re,sys
p=sys.argv[1]
s=open(p).read()
ms=list(re.finditer(r"<<<<<<< [^\n]*\n(.*?)=======\n(.*?)>>>>>>> [^\n]*\n",s,re.S))
for i,m in enumerate(ms):
    a,b=m.group(1),m.group(2)
    print("=== HUNK",i,"line",s[:m.start()].count("\n")+1,"head",len(a),"theirs",len(b))
    if len(a)+len(b)<int(sys.argv[2]) if len(sys.argv)>2 else 1200:
        print("-- HEAD\n"+a+"-- THEIRS\n"+b)
