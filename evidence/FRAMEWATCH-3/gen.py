import re, subprocess, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cases import CASES
ev = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "test", "core_lang", "test_event_swipl.jl")).read()
drv = ev[ev.index('const _EV_DRIVER = raw"""\n')+len('const _EV_DRIVER = raw"""\n'):]
drv = drv[:drv.index('"""')]
prog = open('prog.pl').read()
text = prog + ''.join(f"t_{i}(R) :- catch(({g}), error(SsuE, _), R = raised(SsuE)).\n" for i, g in CASES)
open('fw.pl','w').write(text)
names = ','.join(f"t_{i}" for i,_ in CASES)
path = os.path.abspath('fw.pl')
open('drv.pl','w').write(drv + f":- initialization((fz_run('{path}', [{names}]), halt)).\n")
env = dict(os.environ); env['LC_ALL']='C'
out = subprocess.run(['swipl','-q','drv.pl'], stdin=subprocess.DEVNULL, stderr=subprocess.PIPE, capture_output=False, stdout=subprocess.PIPE, env=env, text=True)
open('pins.txt','w').write(out.stdout)
open('stderr.txt','w').write(out.stderr)
print(len(out.stdout.splitlines()), 'lines; stderr bytes', len(out.stderr))
