import re,sys,json
src=open('pl-fli.c',errors='ignore').read().split('\n')
# preprocessor stack
stack=[]; cond=[None]*len(src)
for i,l in enumerate(src):
    m=re.match(r'^\s*#\s*(if|ifdef|ifndef|elif|else|endif)\b(.*)',l)
    if m:
        k,rest=m.groups()
        if k in('if','ifdef','ifndef'): stack.append((k+' '+rest.strip()))
        elif k in ('elif','else'):
            if stack: stack[-1]=stack[-1]+' / '+k+' '+rest.strip()
        elif k=='endif':
            if stack: stack.pop()
    cond[i]=' && '.join(stack)
# comment mask: track /* */ at line level
incom=False; code=[]
for l in src:
    out='';j=0
    while j<len(l):
        if incom:
            e=l.find('*/',j)
            if e<0: j=len(l)
            else: incom=False;j=e+2
        else:
            s=l.find('/*',j)
            if s<0: out+=l[j:];j=len(l)
            else: out+=l[j:s]; incom=True; j=s+2
    code.append(out)
res=[]
for i,l in enumerate(code):
    if l.startswith('{') and not incom:
        # walk back
        k=i-1; hdr=[]
        while k>=0:
            t=code[k]
            if t.strip()=='' : 
                if hdr: break
                k-=1; continue
            if t.rstrip().endswith(';') or t.startswith('}') or t.startswith('#') : break
            hdr.insert(0,(k,t)); k-=1
        if not hdr: continue
        h=' '.join(t for _,t in hdr)
        if 'PRED_IMPL' in h:
            m=re.search(r'PRED_IMPL\(\s*"([^"]*)"\s*,\s*(\w+)\s*,\s*(\w+)',h)
            res.append(('PRED',m.group(1)+'/'+m.group(2) if m else h, hdr[0][0]+1, m.group(3) if m else '',cond[hdr[0][0]]))
            continue
        m=re.match(r'^\s*\((\w+)\)\s*\(',hdr[-1][1]) if hdr else None
        if hdr[0][1].startswith('API_STUB'):
            n=re.search(r'\((\w+)\)\s*\(',h.split(')',1)[1]) 
            res.append(('STUB',n.group(1) if n else h,hdr[0][0]+1,'',cond[hdr[0][0]]));continue
        if re.match(r'^\s*(struct|typedef|enum|union)\b',h) and '(' not in h: continue
        m=re.search(r'\(\s*(\w+)\s*\)\s*\(',h) or re.search(r'(\w+)\s*\(',h)
        if not m: continue
        # skip if header is e.g. 'else' etc
        name=m.group(1)
        if name in('if','while','for','switch'): continue
        res.append(('FUNC',name,hdr[0][0]+1,'',cond[hdr[0][0]]))
for i,l in enumerate(src):
    if l.startswith('API_STUB'):
        m=re.search(r'\((\w+)\)\s*\(',src[i+1])
        res.append(('STUBDEF',m.group(1),i+2,'',cond[i]))
res.sort(key=lambda r:r[2])
json.dump(res,open('cdefs.json','w'))
for r in res: print(*r,sep='\t')
print(len(res),file=sys.stderr)
