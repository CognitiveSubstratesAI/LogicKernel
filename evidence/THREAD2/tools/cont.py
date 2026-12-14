import subprocess,sys,os
sys.path.insert(0,"/tmp/claude-1000/s/999818198650/scratchpad/keep/THREAD2/tools")
import drv
sha=sys.argv[1]
r=drv.g("add","-A","--","src","test","tools","docs"); 
r=subprocess.run(["env","GIT_EDITOR=true","git","-C",drv.W,"cherry-pick","--continue"],capture_output=True,text=True)
print(r.returncode,r.stdout[-200:],r.stderr[-300:])
open(drv.S+"m.txt","w").write(drv.msg(sha))
r=drv.g("commit","--amend","-F",drv.S+"m.txt","--quiet"); print("amend",r.returncode,r.stderr[-200:])
print(drv.g("rev-parse","--short","HEAD").stdout.strip())
