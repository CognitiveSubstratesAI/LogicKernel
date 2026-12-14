import re,sys
OPEN_ANY={"abstract","primitive","module","baremodule","function","macro","struct","begin","let","try","do","quote"}
OPEN_P={"if","for","while"}
def tokens(src):
    """yield (kind,text,line,col0) with strings/comments removed"""
    i=0;n=len(src);line=1;linestart=True
    out=[]
    def prevword(j):
        return j>0 and (src[j-1].isalnum() or src[j-1] in "_!)]}'.")
    while i<n:
        c=src[i]
        if c=="\n": line+=1;i+=1;continue
        if c=="#":
            if src.startswith("#=",i):
                d=1;i+=2
                while i<n and d:
                    if src.startswith("#=",i): d+=1;i+=2
                    elif src.startswith("=#",i): d-=1;i+=2
                    else:
                        if src[i]=="\n": line+=1
                        i+=1
            else:
                while i<n and src[i]!="\n": i+=1
            continue
        if c=='"':
            if src.startswith('"""',i):
                j=i+3
                while j<n and not src.startswith('"""',j):
                    if src[j]=="\\": j+=1
                    if j<n and src[j]=="\n": line+=1
                    j+=1
                i=j+3
            else:
                j=i+1
                while j<n and src[j]!='"':
                    if src[j]=="\\": j+=1
                    if j<n and src[j]=="\n": line+=1
                    j+=1
                i=j+1
            out.append(("str","",line,False));continue
        if c=="`":
            j=src.find("`",i+1); line+=src[i:j].count("\n"); i=j+1; continue
        if c=="'" and not prevword(i):
            m=re.match(r"'(\\.[^']*|[^'\\])'",src[i:i+12])
            if m: i+=len(m.group(0)); out.append(("str","",line,False)); continue
        if c.isalpha() or c=="_":
            j=i
            while j<n and (src[j].isalnum() or src[j] in "_!"): j+=1
            w=src[i:j]
            col0 = (i==0 or src[i-1]=="\n")
            dotted = i>0 and src[i-1]=="."
            sym = i>0 and src[i-1]==":" and not (i>1 and src[i-2]==":")
            out.append(("w" if not (dotted or sym) else "x",w,line,col0)); i=j; continue
        if c.isdigit():
            j=i
            while j<n and (src[j].isalnum() or src[j] in "_."): j+=1
            i=j; continue
        if c in "([{": out.append(("o",c,line,False))
        elif c in ")]}": out.append(("c",c,line,False))
        i+=1
    return out
def scan(path):
    src=open(path).read()
    toks=tokens(src)
    hits=[];stack=[]
    prev_col0_line=None
    for idx,(k,t,ln,col0) in enumerate(toks):
        if k=="w" and col0 and t in ("function","macro","struct") or (k=="w" and col0 and t=="mutable"):
            if stack:
                real=[s for s in stack if s[0]=="k" and s[1] not in ("module","baremodule")]
                if real: hits.append(("unclosed before col-0 definition at line %d"%ln,"opened at lines "+",".join(str(s[2]) for s in real)))
                stack=[s for s in stack if s[1] in ("module","baremodule")]
        if k=="o": stack.append(("p",t,ln)); continue
        if k=="c":
            while stack and stack[-1][0]!="p": stack.pop()  # tolerate
            if stack: stack.pop()
            continue
        if k!="w": continue
        top=stack[-1][0] if stack else None
        if t=="mutable": continue
        if t in ("abstract","primitive") and not (idx+1<len(toks) and toks[idx+1][1]=="type"): continue
        if t in OPEN_ANY:
            if t=="begin" and top=="p": continue
            if t=="struct" and idx>0 and toks[idx-1][1]=="mutable": pass
            stack.append(("k",t,ln))
        elif t in OPEN_P:
            if top=="p": continue
            stack.append(("k",t,ln))
        elif t=="end":
            if top=="p": continue
            if not stack: hits.append(("extra end at line %d"%ln,""))
            else: stack.pop()
    if any(s[0]=="k" for s in stack): hits.append(("unclosed at end of file","opened at lines "+",".join(str(s[2]) for s in stack if s[0]=="k")))
    return hits
if __name__=="__main__":
    tot=0
    for p in sys.argv[1:]:
        for h in scan(p):
            print(p,*h); tot+=1
    print("hits",tot)
