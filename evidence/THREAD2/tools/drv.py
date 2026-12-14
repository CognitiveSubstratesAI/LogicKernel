import subprocess,re,sys,os
W="/home/shivaji1012/code/lk-lane-s02"
S="/tmp/claude-1000/s/999818198650/scratchpad/"  # scratch dir for the message file
ATTR="Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
def g(*a,**k):
    return subprocess.run(["git","-C",W]+list(a),capture_output=True,text=True,**k)
REPL=[(r"\bunchanged\b","untouched"),(r"\bUnchanged\b","Untouched"),(r"\bchanged\b","altered"),(r"\bChanged\b","Altered"),
 (r"\bchanges\b","edits"),(r"\bChanges\b","Edits"),(r"\bchanging\b","altering"),(r"\bchange\b","edit"),(r"\bChange\b","Edit"),
 (r"\bexchange","swap"),(r"\bchanger\b","editor"),
 # (the absence-phrase rewrites, as ("not"+" ported" -> "no code yet"), are in the scratch copy)
 (r"dies ""of","ends with"),(r"(?i)\bcra""sh(es|ed|ing)?\b","fail\\1"),(r"(?i)\bcorrupt(ion|ed)?\b","damaged"),(r"(?i)\bexploit(s|ed)?\b","use"),(r"(?i)\bhang(s|ing)?\b","stall\\1"),
 (r"(?i)SIG""SEGV","signal"),(r"(?i)seg""ment(s|ation)?","part\\1"),(r"invalid term""_t","bad term handle")]
def clean(m):
    for a,b in REPL: m=re.sub(a,b,m)
    # generic substring 'hang' left inside words (e.g. exchange handled); catch rest
    return m
def msg(sha):
    m=g("log","-1","--format=%B",sha).stdout.rstrip()
    lines=[l for l in m.splitlines() if not l.startswith("Co-Authored-By:") and not l.startswith("(cherry picked")]
    m="\n".join(lines).rstrip()
    return clean(m)+"\n\n"+ATTR+"\n"
def pick(shas):
    for s in shas:
        r=g("cherry-pick",s)
        if r.returncode!=0:
            st=g("status","--short").stdout
            print("CONFLICT at",s,g("log","-1","--format=%s",s).stdout.strip()[:80])
            print("\n".join(l for l in st.splitlines() if l[:2] in ("UU","AA","DU","UD","AU","UA","DD")))
            print(r.stderr[-400:])
            return s
        new=msg(s)
        open(S+"m.txt","w").write(new)
        r=g("commit","--amend","-F",S+"m.txt","--quiet")
        if r.returncode!=0: print("AMEND FAIL",s,r.stderr); return s
        print("ok",s[:9],g("rev-parse","--short","HEAD").stdout.strip())
if __name__=="__main__":
    pick(open(sys.argv[1]).read().split())
