# ORIGINAL: S13ALBUF: `ALERT_BUFFER` is set where a string buffer is pushed (pl-buffer.c:229) and the frame's buffers go at its exit
# and on backtracking into it (pl-vmi.c:2186, :6839).
# test/core_lang/test_s13albuf.jl. Written UNRUN (an edit-only lane): the first run is the queue's.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
# The expected values are read from the C at the pin (18168e62: src/os/pl-buffer.c:215-250 and :299-312, src/pl-vmi.c:2185-2190 and
# :6838-6843, src/pl-wam.c:244): a C internal of the foreign interface that no Prolog predicate reaches, so swipl cannot answer them.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

_ab_bit(ld) = (@atomic ld.alerted) & LK.ALERT_BUFFER

"Open `name/0`, run `f()` while the query is current and not yet run, then take its answers and cut it."
function _ab_query(db::_RDB, name::Symbol, f)::Bool
    gd, ld = db.gd, db.ld
    fid = LK.PL_open_foreign_frame(ld)
    args = LK.PL_new_term_refs(ld, 0)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS,
        _rproc(db, _rs(name)),
        args
    )
    f()
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_cut_query(ld, qid)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

@testset "a pushed string buffer sets ALERT_BUFFER; a release leaves it (pl-buffer.c findBuffer)" begin
    ld = _RDB_unbooted().ld
    LK.updateAlerted(ld)
    @test _ab_bit(ld) == 0
    LK.findBuffer(ld, LK.BUF_DISCARDABLE)                   # the discardable buffer is no string buffer
    @test _ab_bit(ld) == 0 && ld.fli.string_buffers.top == 0
    before = @atomic ld.alerted
    LK.findBuffer(ld, LK.BUF_STACK)
    @test (@atomic ld.alerted) == before | LK.ALERT_BUFFER  # the other bits stand
    @test LK.currentBuffer(ld.fli.string_buffers).frame == 0    # no environment frame
    LK.PL_release_string_buffers_from_mark(ld.fli, 0)
    @test ld.fli.string_buffers.top == 0 && _ab_bit(ld) != 0    # the release does not touch LD->alerted
    LK.updateAlerted(ld)                                    # recomputed from the empty stack (pl-wam.c:244)
    @test _ab_bit(ld) == 0
    LK.buffer_string(ld, Vector{UInt8}("x"), LK.BUF_STACK)  # buffer_string goes through findBuffer
    @test _ab_bit(ld) != 0 && ld.fli.string_buffers.top == 1
end

@testset "a buffer of the running frame goes at its exit, one of no frame stays (pl-vmi.c i_exit_alerted)" begin
    db = _RDB_unbooted()
    ld = db.ld
    _radd!(db, _rs(:ab_fact))
    @test _ab_query(
        db,
        :ab_fact,
        () -> begin
            @test ld.environment_frame != 0
            LK.findBuffer(ld, LK.BUF_STACK)
            @test LK.currentBuffer(ld.fli.string_buffers).frame ==
                ld.frames[ld.environment_frame].base
            @test _ab_bit(ld) != 0
        end
    )
    @test ld.fli.string_buffers.top == 0
    @test _ab_bit(ld) == 0
    LK.findBuffer(ld, LK.BUF_STACK)                         # taken outside any query: frame 0
    @test _ab_bit(ld) != 0
    @test _ab_query(db, :ab_fact, () -> nothing)
    @test ld.fli.string_buffers.top == 1                    # below every frame of the query
    @test _ab_bit(ld) == 0                                  # the exit cleared the bit all the same
end

@testset "backtracking into a frame releases its buffers (pl-vmi.c b_failed)" begin
    db = _RDB_unbooted()
    ld = db.ld
    _radd!(db, _rs(:ab_back), _rs(:fail))
    _radd!(db, _rs(:ab_back), _rs(:fail))
    @test !_ab_query(db, :ab_back, () -> begin
        LK.findBuffer(ld, LK.BUF_STACK)
        @test _ab_bit(ld) != 0
    end)
    @test ld.fli.string_buffers.top == 0
    @test _ab_bit(ld) == 0
end
