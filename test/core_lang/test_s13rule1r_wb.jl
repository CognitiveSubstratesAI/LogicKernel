# ORIGINAL: S13RULE1R — notes whose reason was no reason, written as the C has them; on every term type.
#   * pl-comp.c decompile_head :6853: the head of a goal clause reads `$call`; read from the C (no program gets the reference of one)
#   * pl-cont.c push_continuation :565: the frame of a continuation starts without a profiler node; its record is a reused one
# The room asked in `argument(N)` of prolog_frame_attribute/3 (pl-trace.c:2578) has its row, g56, in test_g1gc_safe_points.jl.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — src/pl-comp.jl, src/pl-cont.jl, src/pl-trace.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"A new database that ends no process, with the clauses of `text` in `user`."
function _r1_db(text::String)
    db = _RDB()
    db.ld.GD = db.gd
    LK.TLD_set_LD(db.ld)
    for c in split(text, "\n"; keepempty=false)
        @test _r1_call(db, "assertz(($c))")
    end
    return db
end

"Whether the goal `text` succeeds in the database `db`."
function _r1_call(db::_RDB, text::String)::Bool
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) ||
        error("read failed: $text")
    rc = LK.callProlog(db.gd, ld, db.user.index, t, LK.PL_Q_CATCH_EXCEPTION)
    LK.PL_close_foreign_frame(ld, fid)
    return rc
end

@testset "the head of a goal clause (pl-comp.c:6853)" begin
    db = _r1_db("r1goal(1) :- r1body")
    ld = db.ld
    def = LK.isCurrentProcedure(LK.sym_key(_rs(:r1goal)), 1, db.user).definition
    cl = def.impl_clauses.first_clause.clause
    function sides()
        h = LK.PL_new_term_ref(ld)
        b = LK.PL_new_term_ref(ld)
        @test LK.decompile!(ld, cl, h, b)
        return (h, LK.sym_text(LK.PL_get_atom(ld, b)))
    end
    h, b = sides()
    @test LK.PL_is_compound(ld, h) && b == "r1body"
    fl = cl.flags
    cl.flags = fl | LK.GOAL_CLAUSE
    try
        h, b = sides()
        @test LK.sym_text(LK.PL_get_atom(ld, h)) == "\$call" && b == "r1body"
    finally
        cl.flags = fl
    end
end

@testset "the frame of a continuation has no profiler node (pl-cont.c push_continuation)" begin
    db = _r1_db("""
    r1k :- shift(r1b), r1after(X), X == 1
    r1after(1)
    """)
    ld = db.ld
    @test _r1_call(db, "reset(r1k, r1b, C), nb_setval(r1c, C)")
    def = LK.isCurrentProcedure(LK.sym_key(_rs(:r1k)), 0, db.user).definition
    other = LK.isCurrentProcedure(LK.sym_key(_rs(:r1after)), 1, db.user).definition
    for n in (ld.nframes + 1):length(ld.frames)
        f = ld.frames[n]
        f.prof_node = 12345                                 # what a profiled run left in the record
        isdefined(f, :predicate) && f.predicate === def && (f.predicate = other)
    end
    @test _r1_call(db, "nb_getval(r1c, C), call(C)")
    recs = [n for n in (ld.nframes + 1):length(ld.frames) if ld.frames[n].predicate === def]
    @test length(recs) == 1                                 # the continuation's frame, dropped but not reused yet
    @test all(n -> ld.frames[n].prof_node == 0, recs)
end
