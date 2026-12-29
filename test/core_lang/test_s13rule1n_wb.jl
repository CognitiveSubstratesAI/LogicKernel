# ORIGINAL: S13RULE1N — notes whose reason was no reason, written as the C has them; on every term type.
#   * pl-trace.c choice_type_atom :2795: the open choice point of a foreign predicate is `foreign`, also when the predicate has a wrapper
#   * pl-trace.c pl_spy :2393, pl_nospy :2414: a spy point on a thread-local predicate is on the calling thread's instance
#   * pl-comp.c unify_definition :8296-8306: the module of a definition that lost its module reads `<garbage_collected>`; read from the C
#     (swipl 11.1.0 keeps the module while a clause reference is held, so no program shows it)
# The values are swipl 11.1.0's for the program below. NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — src/pl-comp.jl, src/pl-trace.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"A new database that ends no process, with the clauses of `text` in `user`."
function _n1_db(text::String)
    db = _RDB()
    db.ld.GD = db.gd
    LK.TLD_set_LD(db.ld)
    for c in split(text, "\n"; keepempty=false)
        @test _n1_call(db, "assertz(($c))")
    end
    return db
end

"Whether the goal `text` succeeds in the database `db`."
function _n1_call(db::_RDB, text::String)::Bool
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) ||
        error("read failed: $text")
    rc = LK.callProlog(db.gd, ld, db.user.index, t, LK.PL_Q_CATCH_EXCEPTION)
    LK.PL_close_foreign_frame(ld, fid)
    return rc
end

@testset "the type of a wrapped foreign predicate's choice point (pl-trace.c:2795)" begin
    db = _n1_db(
        """
n1top(T) :- prolog_current_choice(C), prolog_choice_attribute(C, type, T)
n1plain(L) :- findall(X-T, (between(1,3,X), n1top(T)), L)
n1wrap(L) :- findall(X-T, (between(1,3,X), (X == 1 -> wrap_predicate(system:between(_,_,_), n1w, W, W) ; true), n1top(T)), L)
"""
    )
    want = "[1-foreign,2-foreign,3-jump]"
    @test _n1_call(db, "n1plain(L), L == $want")
    @test _n1_call(db, "n1wrap(L), L == $want")         # wrapped while its choice point is open
    @test _n1_call(db, "n1plain(L), L == $want")        # called through the wrapper
end

@testset "a spy point on a thread-local predicate (pl-trace.c:2393, :2414)" begin
    db = _n1_db("n1unused")
    gd, ld = db.gd, db.ld
    @test _n1_call(db, "thread_local(n1tl/1), assertz(n1tl(1))")
    proc = LK.isCurrentProcedure(LK.sym_key(_rs(:n1tl)), 1, db.user)
    @test proc !== nothing
    mine = LK.getProcDefinition(gd, ld, proc)
    @test mine !== proc.definition
    @test _n1_call(db, "system:'\$spy'(user:n1tl(_))")
    @test (mine.flags & LK.SPY_ME) != 0                  # swipl: the debugger stops at n1tl/1 in this thread only
    @test (proc.definition.flags & LK.SPY_ME) == 0
    @test _n1_call(db, "\\+ predicate_property(n1tl(_), spy)")    # swipl reads the shared definition here
    @test _n1_call(db, "system:'\$nospy'(user:n1tl(_))")
    @test (mine.flags & LK.SPY_ME) == 0
    @test _n1_call(db, "nodebug")
end

@testset "a definition without module (pl-comp.c:8296-8306)" begin
    db = _n1_db("n1gone(1)")
    gd, ld = db.gd, db.ld
    def = LK.isCurrentProcedure(LK.sym_key(_rs(:n1gone)), 1, db.user).definition
    function modname(text)
        t = LK.PL_new_term_ref(ld)
        LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) ||
            error("read failed: $text")
        rc = LK.unify_definition(gd, ld, db.user, t, def, 0, 0)
        a = LK.PL_new_term_ref(ld)
        LK._PL_get_arg(ld, 1, t, a)
        return (rc, LK.sym_text(LK.PL_get_atom(ld, a)))
    end
    @test modname("M:n1gone(_)") == (true, "user")
    @test modname("n1other:n1gone(_)")[1] == false
    m = def.module_
    def.module_ = 0
    try
        @test modname("M:n1gone(_)") == (true, "<garbage_collected>")
        @test modname("n1other:n1gone(_)") == (true, "n1other")     # the unification's answer is not read
        @test modname("M:n1more(_)")[1] == false
    finally
        def.module_ = m
    end
end
