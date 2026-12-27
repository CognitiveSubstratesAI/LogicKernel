"""Mutants of S13GCT4 (the wait for a clause index another thread fills, the one wrapped supervisor per closure).

No row for a plain read-modify-write in place of `ATOMIC_ADD`, `ATOMIC_OR` and `ATOMIC_AND`: a lost update needs two threads that meet, so
no run kills it for certain (the counting testset of the test is the check of the results).
"""

T = "test/core_lang/test_s13gct4_swipl.jl"
N = "test/core_lang/test_s13mut15.jl"     # nothing loaded: under these two faults a program's first index waits for ever
TARGETS = [T, N]
I = "src/pl-index.jl"
S = "src/pl-supervisor.jl"

_CATCH = '''    catch
        if ci.incomplete
            ci.invalid = true
            completed_index!(gd, ci)
            deleteIndex!(ctx.predicate, clist, ci, gd)
        end
        rethrow()
'''
_DONE = '''        ci.incomplete = false
        notify(ts.index_cond)                           # pthread_cond_broadcast()
'''

MUTANTS = [
    dict(id="S13GCT4-W1 wait_for_index! does not wait (KILL the waiter wakes row)", file=I, targets=[T],
         old='''        if ci.incomplete
            wait(ts.index_cond)
''',
         new='''        if false
            wait(ts.index_cond)
'''),
    dict(id="S13GCT4-W2 wait_for_index! waits for a complete index (KILL the complete index row)", file=I, targets=[N],
         old='''        if ci.incomplete
            wait(ts.index_cond)
''',
         new='''        if true
            wait(ts.index_cond)
'''),
    dict(id="S13GCT4-C1 completed_index! wakes nobody (KILL the waiter wakes row)", file=I, targets=[T],
         old=_DONE, new=_DONE.replace("notify(ts.index_cond)", "nothing")),
    dict(id="S13GCT4-C2 completed_index! leaves the index incomplete (KILL the waiter wakes row)", file=I, targets=[N],
         old=_DONE, new=_DONE.replace("ci.incomplete = false", "nothing")),
    dict(id="S13GCT4-F1 a filling that throws wakes nobody (KILL the error row)", file=I, targets=[T],
         old=_CATCH, new=_CATCH.replace("            completed_index!(gd, ci)\n", "")),
    dict(id="S13GCT4-F2 a filling that throws leaves the index valid (KILL the error row)", file=I, targets=[T],
         old=_CATCH, new=_CATCH.replace("            ci.invalid = true\n", "")),
    dict(id="S13GCT4-F3 a filling that throws leaves the index in the list (KILL the error row)", file=I, targets=[T],
         old=_CATCH, new=_CATCH.replace("            deleteIndex!(ctx.predicate, clist, ci, gd)\n", "")),
    dict(id="S13GCT4-S1 a wrapped supervisor is made again at every call (KILL the one closure row)", file=S, targets=[T],
         old="        if codes[1] == S_VIRGIN\n            codes, crefs = createSupervisor(gd, c.predicate)\n",
         new="        if true\n            codes, crefs = createSupervisor(gd, c.predicate)\n"),
]
