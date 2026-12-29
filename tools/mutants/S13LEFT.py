# ORIGINAL: the mutant list of S13LEFT, the C functions left without a marker at 11.1.0 - no swipl-devel counterpart. NOTHING was
# run when this list was written. Each id names the testset that kills it.
#   tools/mutate.sh run tools/mutants/S13LEFT.py
TW = "test/core_lang/test_termwalk_agenda.jl"
PR = "test/library/test_s13cproc_swipl.jl"
TARGETS = [TW, PR]
W = "src/pl-termwalk.jl"
X = "src/pl-prims.jl"
P = "packages/clib/process.jl"
NX = " (KILL nextTermAgendaLRS and clearTermAgendaLRS)"
SP = " (KILL S13LEFT the error number of a file action)"


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13LEFT-1 clearCellAgendaLRS!: pop is called again for a pair that ended" + NX, W,
      "        if a.work.arg != -1\n", "        if true\n", [TW]),
    m("S13LEFT-2 clearCellAgendaLRS!: the pairs on the stack are forgotten" + NX, W,
      "        isempty(a.stack) && return nothing                  # while(", "        return nothing                  # while(", [TW]),
    m("S13LEFT-3 nextCellAgendaLRS!: pop is not called when a pair ends" + NX, X,
      "        a.pop(w.left, w.right, w.data)\n", "", [TW]),
    m("S13LEFT-4 nextCellAgendaLRS!: the ended pair is not marked" + NX, X,
      "aNodeLRS{D}(w.left, w.right, -1, w.arity, w.data)", "aNodeLRS{D}(w.left, w.right, w.arg, w.arity, w.data)", [TW]),
    m("S13LEFT-5 nextCellAgendaLRS!: the functor cell is read as the first argument" + NX, X,
      "_deref_loc(ld, w.left + 1 + w.arg)", "_deref_loc(ld, w.left + w.arg)", [TW]),
    m("S13LEFT-6 nextCellAgendaLRS!: the right argument is the left one's" + NX, X,
      "_deref_loc(ld, w.right + 1 + w.arg)", "_deref_loc(ld, w.left + 1 + w.arg)", [TW]),
    m("S13LEFT-7 _spawn_streams!: the error number of a stream is dropped" + SP, P,
      "        rc == 0 || return rc\n    end\n    done = Cint[]", "    end\n    done = Cint[]", [PR]),
    m("S13LEFT-8 do_create_process_fork: the child starts although a file action failed" + SP, P,
      "    rc = if arc != 0\n        arc\n", "    rc = if false\n        arc\n", [PR]),
]
