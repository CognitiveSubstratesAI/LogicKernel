# ORIGINAL: LK-ONLY — the atom references of the holders of pl-thread.c (S13AGCR5): aliasThread and unalias_thread, free_thread_info,
# copy_local_data, the thread class, thread_create, thread_detach, engine_create and the message queues. The changes a holder makes were
# read from swipl 10.1.20 with `'$atom_references'/2`: a queue alias 0,1,0; a thread alias 0,1,0; a thread class 0,1,0; an engine alias
# 0,1,0; prompt/2, then a thread, its join and the old prompt restored: 0,1,2,2,1 (the thread's copy stays). The counts of the handle
# symbols are read from pl-thread.c at the pin. Here an atom starts higher than in swipl (the engine's cache holds one), so each row
# compares with the count before. UNVERIFIED on the kernel: written without a Julia run.
# test/core_lang/test_s13agcr5_swipl.jl
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

function _with(f)
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    try
        return f(gd, ld)
    finally
        LK.TLD_set_LD(nothing)
    end
end

const _CTX = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)

# call the predicate `f` on the terms `args`; `(succeeded, first argument's reference)`
function _call(ld, f, args...)
    n = length(args)
    t0 = LK.PL_new_term_refs(ld, n)
    pvm = LK.PutVarMap()
    for (i, a) in enumerate(args)
        LK.putSlotValue!(ld, t0 + i, a, pvm)
    end
    return f(ld, t0, n, _CTX) == LK.FTRUE, t0
end

# the record of the atom `name` (the first lookup leaves the engine's cache reference) and a record's count
_rec(ld, name::String) = LK.atomValue(ld.atoms, LK._atom_word!(ld, _rs(name)))
_n(rec) = Int(LK.ATOM_REF_COUNT(@atomic rec.references))
_sn(gd, info) = _n(LK.atomValue(gd.atoms, info.symbol))

@testset "aliasThread counts the name and the handle's symbol; free_thread_info gives them back (pl-thread.c:1421, :2785)" begin
    _with() do gd, ld
        r = _rec(ld, "zz_al")
        before = _n(r)
        i2 = LK.alloc_thread(gd)
        @test LK.aliasThread!(ld, i2.pl_tid, _rs("thread"), _rs("zz_al"))
        @test _n(r) == before + 1
        @test i2.symbol != 0
        sym = LK.atomValue(gd.atoms, i2.symbol)
        @test _n(sym) == 1                              # lookupBlob's, which the alias keeps
        LK.free_thread_info(gd, i2)
        @test _n(r) == before
        @test _n(sym) == 0                              # unalias_thread dropped the alias's
    end
end

@testset "free_thread_info of a detached thread drops the symbol's reference too (pl-thread.c:2816)" begin
    _with() do gd, ld
        r = _rec(ld, "zz_dt")
        before = _n(r)
        i2 = LK.alloc_thread(gd)
        i2.detached = true                              # as pl_thread_create sets it, before the handle is made
        @test LK.aliasThread!(ld, i2.pl_tid, _rs("thread"), _rs("zz_dt"))
        sym = LK.atomValue(gd.atoms, i2.symbol)
        @test _n(sym) == 2                              # the alias's and that of a detached thread (create_thread_handle_)
        i2.thread_data = nothing                        # as free_prolog_thread leaves it (with data `detached` is dropped first, pl-thread.c:2797)
        LK.free_thread_info(gd, i2)
        @test _n(r) == before
        @test _n(sym) == 0
    end
end

@testset "copy_local_data counts the two prompts (pl-thread.c:2270, :2274)" begin
    _with() do gd, ld
        rc = _rec(ld, "zz_pc")
        rf = _rec(ld, "zz_pf")
        ld.prompt_current = _rs("zz_pc")
        ld.prompt_first = _rs("zz_pf")
        c, f = _n(rc), _n(rf)
        i2 = LK.alloc_thread(gd)
        LK.copy_local_data!(i2.thread_data, ld, LK.PL_thread_attr())
        @test _n(rc) == c + 1
        @test _n(rf) == f + 1
    end
end

@testset "the class of a thread record holds its atom (pl-thread.c:2879, :2824)" begin
    _with() do gd, ld
        r1 = _rec(ld, "zz_c1")
        r2 = _rec(ld, "zz_c2")
        a, b = _n(r1), _n(r2)
        i2 = LK.alloc_thread(gd)
        LK.set_thread_class(ld, i2, i2.thread_data, _rs("zz_c1"))
        @test _n(r1) == a + 1
        LK.set_thread_class(ld, i2, i2.thread_data, _rs("zz_c1"))             # the same class: nothing
        @test _n(r1) == a + 1
        LK.set_thread_class(ld, i2, i2.thread_data, _rs("zz_c2"))
        @test _n(r1) == a
        @test _n(r2) == b + 1
        LK.free_thread_info(gd, i2)
        @test _n(r2) == b
    end
end

@testset "thread_create counts alias and class until the join (pl-thread.c:2490, :2501)" begin
    _with() do gd, ld
        ra = _rec(ld, "zz_th")
        rc = _rec(ld, "zz_cl")
        a, c = _n(ra), _n(rc)
        opts = _rlist(_rf("alias", _rs("zz_th")), _rf("class", _rs("zz_cl")))
        ok, _ = _call(ld, LK.pl_thread_create3_va, _rs("true"), _rv(1), opts)
        @test ok
        @test _n(ra) == a + 1
        @test _n(rc) == c + 1
        sym = LK.atomValue(gd.atoms, gd.thread.thread_table[LK.sym_key(_rs("zz_th"))])
        @test _n(sym) == 1                              # lookupBlob's and the alias's, the creator's dropped
        ok, _ = _call(ld, LK.pl_thread_join2_va, _rs("zz_th"), _rv(2))
        @test ok
        @test _n(ra) == a
        @test _n(rc) == c
        @test _n(sym) == 0
    end
end

@testset "thread_detach takes a reference on the symbol (pl-thread.c:3014)" begin
    _with() do gd, ld
        i2 = LK.alloc_thread(gd)
        @test LK.aliasThread!(ld, i2.pl_tid, _rs("thread"), _rs("zz_de"))
        i2.status = LK.PL_THREAD_RUNNING
        n = _sn(gd, i2)
        ok, _ = _call(ld, LK.pl_thread_detach1_va, _rs("zz_de"))
        @test ok
        @test _sn(gd, i2) == n + 1
        ok, _ = _call(ld, LK.pl_thread_detach1_va, _rs("zz_de"))    # already detached: nothing
        @test ok
        @test _sn(gd, i2) == n + 1
    end
end

@testset "engine_create drops the creator's reference on the symbol (pl-thread.c:4144)" begin
    _with() do gd, ld
        r = _rec(ld, "zz_en")
        before = _n(r)
        goal = _rf("-", _rv(1), _rs("true"))
        opts = _rlist(_rf("alias", _rs("zz_en")))
        ok, h = _call(ld, LK.pl_engine_create3_va, _rv(99), goal, opts)
        @test ok
        @test _n(r) == before + 1
        info = LK.get_interactor(gd, ld, h, false).info
        sym = LK.atomValue(gd.atoms, info.symbol)
        @test _n(sym) == 1                              # the alias's alone
        ok, _ = _call(ld, LK.pl_engine_destroy1_va, _rs("zz_en"))
        @test ok
        @test _n(r) == before
        @test _n(sym) == 0
    end
end

@testset "a named queue holds its name; an anonymous one releases its blob (pl-thread.c:5614, :5616, :5815)" begin
    _with() do gd, ld
        r = _rec(ld, "zz_q")
        before = _n(r)
        t = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, t, _rs("zz_q"))
        @test LK.unlocked_message_queue_create(ld, t, 0) !== nothing
        @test _n(r) == before + 1
        ok, _ = _call(ld, LK.pl_message_queue_destroy1_va, _rs("zz_q"))
        @test ok
        @test _n(r) == before

        q = LK.unlocked_message_queue_create(ld, LK.PL_new_term_ref(ld), 0)
        @test q !== nothing
        @test _n(LK.atomValue(gd.atoms, LK.blob_handle(q.id))) == 0
    end
end
