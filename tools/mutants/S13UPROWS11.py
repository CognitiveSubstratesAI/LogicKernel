# ORIGINAL: S13UPROWS11's mutant list. Each id names the testset that kills it. NOTHING was run when this list was written.
CR = "test/db/test_clause_ref_swipl.jl"
TARGETS = [CR]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # CR, the rows on `foreignLocalClause`: the action of the error is `access`
    m("CLREF-foreign-local-other-action", "src/pl-dbref.jl",
      'ERR_PERMISSION, mk_sym(T, :access), mk_sym(T, :thread_local_clause),\n    ref',
      'ERR_PERMISSION, mk_sym(T, :call), mk_sym(T, :thread_local_clause),\n    ref', [CR]),
]
