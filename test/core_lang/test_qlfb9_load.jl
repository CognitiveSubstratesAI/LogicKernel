# ORIGINAL: white-box rows of the stateful half of pl-qlf.c that QLFB9 ported in src/pl-qlf.jl: qlfLoad (pl-qlf.c:3935-3977), `$qlf_load/2`
# (4273-4312), addClauseWic, addDirectiveWic and importWic with an explicit state (3220-3272), and the NULL-state branches of `$qlf_current_source/1`
# (4152-4163) and `$qlf_dependency/1` (4202-4218). No swipl-devel counterpart for a static C function of pl-qlf.c, so a row calls the Julia function.
# TWO kinds of row: (1) the ROUND TRIP: a module part (or a source-file part) is SAVED by the QLFB8 writers (`qlfOpen`, `qlfStartModule`, `importWic`,
# `addClauseWic`, `addDirectiveWic`, `qlfEndPart`, `qlfClose`) in one database and LOADED by `qlfLoad` / `$qlf_load/2` / `loadWicFd` in another; what the loaded
# database answers is compared with what the saving database answers, through ONE extractor (`_rcall`), both sides non-empty; (2) EXACT BYTES of the three
# writers, composed from the writers they call (`openPredicateWic`, `saveWicClause`, `saveQlfTerm`, `saveXRProc`) in a fresh state, so the ids agree.
# UNVERIFIED on the kernel: the gate decides (nothing in this file was run when written); an expected value that is a guess is marked "GUESS".
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "rules_common.jl"))        # `_R`, `_rs`, `_rg`, `_rv`, `_rf`, `_RDB`, `_rcall`, `_rconj`

# ── helpers (the QLFB8 ones of test_qlfb_save2.jl, renamed: a test file is its own module) ───────────────────────────────────────────

"What `f(w)` answers and the bytes it wrote to a memory stream."
function _q9_fd(f)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    r = f(w)
    LK.Sclose(w)
    return (r, sizep[] == 0 ? UInt8[] : bufp[][1:sizep[]])
end

"What `f(state)` answers and the bytes it wrote; `state` is a writer's state (XR administration started) on a memory stream."
function _q9_run(f)
    return _q9_fd() do w
        st = LK.wic_state{_R}()
        st.wicFd = w
        LK.initXR(st)
        f(st)
    end
end

_q9_bytes(f) = _q9_fd(f)[2]
_q9_i64(n::Integer) = _q9_bytes(w -> LK.qlfPutInt64(Int64(n), w))
_q9_in(bytes::Vector{UInt8}) = LK.Sopen_string(copy(bytes), length(bytes), "r")
_q9_atom(s) = LK.mk_sym(_R, Symbol(s))
_q9_text(w) = String(LK.sym_text(w))

"The definition of the procedure `name/ar` of `user`."
_q9_defof(db, name, ar) = LK.lookupProcedure(_q9_atom(name), ar, db.user).definition

"A fresh term reference holding the term `t` (`putSlotValue!` takes the slot, the reference plus one)."
function _q9_put(ld, t::_R)::Int
    r = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, r + 1, t, LK.PutVarMap())
    return r
end

"A booted database whose `user:qd_ran/1` is dynamic (the loaded directive asserts into it)."
function _q9_db()
    db = _RDB()
    LK.setDynamicDefinition!(LK.lookupProcedure(_rs(:qd_ran), 1, db.user).definition, true)
    return db
end

"The `qd_ran(N)` facts the directives asserted, as canonical texts, sorted."
_q9_ran(db) = sort!([t for (t, _) in _rcall(db, _rf("qd_ran", _rv(1)))])

"A state of `_R` reading the file `path` with the QLF stream opened `rb`."
function _q9_reader(path::String)
    st = LK.wic_state{_R}()
    fd, _ = LK.Sopen_file(path, "rb")
    fd === nothing && error("cannot open $path")
    st.wicFd = fd
    return st
end

const _Q9_WEAK = _q9_atom("weak")

"""
Save the module `qm9` as a state file at `path`: `qlfOpen`, `qlfStartModule` (exports `qm9/1`), an `importWic` of `qimp9:qi9/2` (weak), three clauses
through `addClauseWic` (`qm9(1).`, `qm9(2).`, `qm9r(X, f(X)) :- qm9(X).`), the directive `assertz(user:qd_ran(7))`, `qlfEndPart`, `qlfClose`.
"""
function _q9_save_module(db, path::String)
    gd, ld = db.gd, db.ld
    m = LK.lookupModule(gd, _q9_atom("qm9"))
    # a module with a source file: qlfStartModule writes `F` and the line; with no file it writes `-` and loadPart leaves `*module` NULL (pl-qlf.c:2047-2085)
    sf = LK.lookupSourceFile(gd, _q9_atom("/q9/qm9.pl"), true)
    sf.isfile = true
    sf.system = false
    sf.mtime = 2.5
    m.file = sf.index
    m.line_no = 3
    LK.exportProcedure(m, LK.lookupProcedure(_q9_atom("qm9"), 1, m))
    ld.modules_source = m.index
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, _q9_atom(path))
    st = LK.qlfOpen(ld, t)
    st === nothing && error("qlfOpen failed for $path")
    file = _q9_atom("/q9/qm9.pl")
    X = _rv(1)
    @test LK.qlfStartModule(ld, st, m)
    imp = LK.lookupProcedure(_q9_atom("qi9"), 2, LK.lookupModule(gd, _q9_atom("qimp9")))
    @test LK.importWic(ld, st, imp, _Q9_WEAK)
    @test LK.addClauseWic(gd, ld, st, _q9_put(ld, _rf("qm9", _rg(1))), file)
    @test LK.addClauseWic(gd, ld, st, _q9_put(ld, _rf("qm9", _rg(2))), file)
    @test LK.addClauseWic(
        gd, ld, st, _q9_put(ld, _rf(":-", _rf("qm9r", X, _rf("f", X)), _rf("qm9", X))), file
    )
    @test LK.addDirectiveWic(
        ld, st, _q9_put(ld, _rf("assertz", _rf(":", _rs("user"), _rf("qd_ran", _rg(7)))))
    )
    @test LK.qlfEndPart(st)
    @test LK.qlfClose(ld, st)
    ld.modules_source = db.user.index
    # `addClauseWic` asserts each clause into the saving database as well as writing it (pl-qlf.c:3220-3248), so that side already answers
    return m
end

"The goals `qm9(X)` and `qm9r(X, Y)`, called in the module `qm9` (`_q9_call`)."
_q9_goals() = (_rf("qm9", _rv(1)), _rf("qm9r", _rv(1), _rv(2)))

"Every answer of `g` called in the module `qm9` of `db` (the database's `user` slot of `_rcall` is the module it resolves in)."
_q9_call(db, g) = _rcall(
    _RDB(db.gd, db.ld, LK.lookupModule(db.gd, _q9_atom("qm9"))), g
)

"What the loaded module must be: its name, class, one export, the weak import of `qimp9:qi9/2`, the answers of the saving database's, the directive run."
function _q9_check_loaded(wdb, rdb, ref, wm)
    gd2 = rdb.gd
    m2 = ref[]
    @test m2 !== nothing
    m2 === nothing && return nothing
    @test _q9_text(m2.atom) == "qm9" && _q9_text(m2.class) == _q9_text(wm.class)
    @test length(m2.public_) == 1                             # the export of qm9/1 (GUESS: public_ holds one entry per export)
    qi =
        LK.lookupProcedure(_q9_atom("qi9"), 2, LK.lookupModule(gd2, _q9_atom("qimp9"))).definition
    key = (qi.functor_name, qi.arity)
    @test haskey(m2.procedures, key) && m2.procedures[key].definition === qi
    @test m2.procedures[key].flags == Int(LK.PROC_WEAK)
    for g in _q9_goals()
        want = _q9_call(wdb, g)
        @test length(want) == 2                                # both sides non-empty: two facts, two rule answers
        @test _q9_call(rdb, g) == want
    end
    @test _q9_ran(rdb) == ["qd_ran(7)"]
    @test rdb.ld.modules_source == rdb.user.index              # restored at the end of the part
    return nothing
end

# ── the round trip through qlfLoad ───────────────────────────────────────────────────────────────────────────────────────────────────

@testset "qlfLoad (pl-qlf.c:3935-3977): a module part saved by the QLFB8 writers loads into another database, an unnamed stream" begin
    mktempdir() do d
        path = joinpath(d, "m9.qlf")
        wdb = _RDB()
        wm = _q9_save_module(wdb, path)
        @test filesize(path) > 0
        rdb = _q9_db()
        rdb.ld.modules_source = rdb.user.index
        st = _q9_reader(path)
        ref = Ref{Union{Nothing, LK.module_t{_R}}}(nothing)
        @test LK.qlfLoad(rdb.ld, st, ref)
        @test st.wicFile === nothing                                 # GUESS: an unnamed stream (no `setFileNameStream`) leaves the name NULL
        @test st.saved_version == 72                                 # the version of the header, read by qlfIsCompatible
        @test st.XR === nothing && st.load_state === nothing         # popXrIdTable and popPathTranslation gave back the tables below (both start NULL)
        _q9_check_loaded(wdb, rdb, ref, wm)
    end
end

@testset "qlfLoad: a stream with a file name (`setFileNameStream`) records it; a file moved since it was saved still loads" begin
    mktempdir() do d
        path = joinpath(d, "m9n.qlf")
        wdb = _RDB()
        wm = _q9_save_module(wdb, path)
        # the file at its own name
        rdb = _q9_db()
        rdb.ld.modules_source = rdb.user.index
        st = _q9_reader(path)
        @test LK.setFileNameStream(rdb.gd, st.wicFd, _q9_atom(path))
        ref = Ref{Union{Nothing, LK.module_t{_R}}}(nothing)
        @test LK.qlfLoad(rdb.ld, st, ref)
        @test st.wicFile == path                                     # `store_string(PL_mb_text(file))`
        _q9_check_loaded(wdb, rdb, ref, wm)
        # the file copied elsewhere: the path it was saved under differs from the one it loads from (`has_moved`), the load goes on
        path2 = joinpath(d, "moved", "m9n2.qlf")
        mkpath(dirname(path2))
        cp(path, path2)
        rdb2 = _q9_db()
        rdb2.ld.modules_source = rdb2.user.index
        st2 = _q9_reader(path2)
        @test LK.setFileNameStream(rdb2.gd, st2.wicFd, _q9_atom(path2))
        ref2 = Ref{Union{Nothing, LK.module_t{_R}}}(nothing)
        @test LK.qlfLoad(rdb2.ld, st2, ref2)
        @test st2.wicFile == path2
        _q9_check_loaded(wdb, rdb2, ref2, wm)
    end
end

@testset "qlfLoad: the magic is checked (a state file is not a QLF file), and the wide-character warning is collected" begin
    mktempdir() do d
        # a file that is not QLF: false, an exception, nothing loaded
        bad = joinpath(d, "bad9.qlf")
        write(bad, codeunits("not a qlf file\n"))
        rdb = _q9_db()
        rdb.ld.modules_source = rdb.user.index
        st = _q9_reader(bad)
        ref = Ref{Union{Nothing, LK.module_t{_R}}}(nothing)
        @test !LK.qlfLoad(rdb.ld, st, ref)
        @test LK.PL_exception(rdb.ld, 0) != 0
        LK.PL_clear_exception(rdb.ld)
        @test ref[] === nothing
        # the header of a STATE file (the other magic) is refused by qlfLoad, as the header of a QLF file is by loadWicFd
        wdb = _RDB()
        wdb.gd.defaults_home = "/q9/home"
        _, hdr = _q9_fd() do w
            s = LK.wic_state{_R}()
            s.wicFd = w
            LK.writeWicHeader(wdb.ld, s)
        end
        sfile = joinpath(d, "state9.qlf")
        write(sfile, hdr)
        st = _q9_reader(sfile)
        @test !LK.qlfLoad(rdb.ld, st, ref)
        LK.PL_clear_exception(rdb.ld)
        # the wide-character count: a warning in the collected messages, only when it is not 0
        path = joinpath(d, "w9.qlf")
        _q9_save_module(wdb, path)
        for (n, expect) in ((0, false), (3, true))
            rdb = _q9_db()
            rdb.ld.modules_source = rdb.user.index
            st = _q9_reader(path)
            st.invalid_wide_chars = n
            ref = Ref{Union{Nothing, LK.module_t{_R}}}(nothing)
            @test LK.qlfLoad(rdb.ld, st, ref)
            seen = any(rdb.ld.messages) do (k, m)
                k === :error && kind(m) === SYM &&
                    occursin(
                        "3 wide characters could not be represented as UCS-2", _q9_text(m)
                    )
            end
            @test seen == expect
        end
    end
end

# ── a state file read by loadWicFd, saved with the explicit-state addClauseWic / addDirectiveWic / importWic ───────────────────────────

@testset "loadWicFd round trip: the header, a predicate, a directive and an import saved with an explicit state load into another database" begin
    wdb = _RDB()
    wdb.gd.defaults_home = "/q9/home"
    ld = wdb.ld
    ld.modules_source = wdb.user.index
    file = _q9_atom("/q9/w.pl")
    imp = LK.lookupProcedure(
        _q9_atom("qiw9"), 1, LK.lookupModule(wdb.gd, _q9_atom("qimpw9"))
    )
    r, bytes = _q9_fd() do w
        st = LK.wic_state{_R}()
        st.wicFd = w
        @test LK.writeWicHeader(ld, st)
        @test LK.addClauseWic(wdb.gd, ld, st, _q9_put(ld, _rf("qw9", _rg(1))), file)
        @test LK.addClauseWic(wdb.gd, ld, st, _q9_put(ld, _rf("qw9", _rg(2))), file)
        @test LK.addDirectiveWic(
            ld,
            st,
            _q9_put(ld, _rf("assertz", _rf(":", _rs("user"), _rf("qd_ran", _rg(8)))))
        )
        @test LK.importWic(ld, st, imp, _q9_atom("strong"))
        LK.closePredicateWic(st)
        true
    end
    @test r && length(bytes) > 0
    rdb = _q9_db()
    rdb.gd.defaults_home = "/q9/home"                                # no path translation
    rdb.ld.modules_source = rdb.user.index
    st = LK.wic_state{_R}()
    st.wicFd = _q9_in(bytes)
    st.wicFile = "q9.qlf"
    LK.pushXrIdTable(st)
    @test LK.loadWicFd(rdb.ld, st)
    g = _rf("qw9", _rv(1))
    want = _rcall(wdb, g)
    @test length(want) == 2
    @test _rcall(rdb, g) == want
    @test _q9_ran(rdb) == ["qd_ran(8)"]
    qiw =
        LK.lookupProcedure(_q9_atom("qiw9"), 1, LK.lookupModule(rdb.gd, _q9_atom("qimpw9"))).definition
    @test rdb.user.procedures[(qiw.functor_name, qiw.arity)].definition === qiw     # the strong import landed in the source module `user`
end

# ── `$qlf_load/2` (pl-qlf.c:4273-4312) ───────────────────────────────────────────────────────────────────────────────────────────────

@testset "\$qlf_load/2: the module's name for a module part, 0 for a source-file part, the stream's encoding and the source module restored, false and an exception for a non-QLF stream" begin
    mktempdir() do d
        ctx = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
        # a module part
        path = joinpath(d, "ql9.qlf")
        wdb = _RDB()
        wm = _q9_save_module(wdb, path)
        rdb = _q9_db()
        ld = rdb.ld
        ld.modules_source = rdb.user.index
        s, _ = LK.Sopen_file(path, "rb")
        s.encoding = LK.ENC_UTF8
        a = LK.PL_new_term_refs(ld, 2)
        @test LK.unify_stream_ref(ld, a, s)
        LK.PL_put_variable(ld, a + 1)
        @test LK.pl_qlf_load2_va(ld, a, 2, ctx) == LK.FTRUE
        mod = LK.PL_get_atom(ld, a + 1)
        @test mod !== nothing && _q9_text(mod) == "qm9"
        @test s.encoding == LK.ENC_UTF8                              # `fd.encoding = ENC_OCTET` restored
        @test ld.modules_source == rdb.user.index                    # `LD->modules.source = oldsrc`
        @test _q9_call(rdb, _q9_goals()[1]) == _q9_call(wdb, _q9_goals()[1])
        @test length(_q9_call(rdb, _q9_goals()[1])) == 2
        LK.Sclose(s)

        # a source-file part: the answer is the integer 0 and the clauses are in the source module
        spath = joinpath(d, "qs9.qlf")
        ld1 = wdb.ld
        ld1.modules_source = wdb.user.index
        t = LK.PL_new_term_ref(ld1)
        LK.PL_put_atom(ld1, t, _q9_atom(spath))
        st = LK.qlfOpen(ld1, t)
        sf = LK.lookupSourceFile(wdb.gd, _q9_atom("/q9/plain.pl"), true)
        sf.isfile = true
        sf.system = false
        sf.mtime = 2.5
        @test LK.qlfStartFile(st, sf)
        @test LK.addClauseWic(
            wdb.gd, ld1, st, _q9_put(ld1, _rf("qf9", _rg(3))), _q9_atom("/q9/plain.pl")
        )
        @test LK.qlfEndPart(st)
        @test LK.qlfClose(ld1, st)
        rdb2 = _q9_db()
        ld2 = rdb2.ld
        ld2.modules_source = rdb2.user.index
        s2, _ = LK.Sopen_file(spath, "rb")
        a2 = LK.PL_new_term_refs(ld2, 2)
        @test LK.unify_stream_ref(ld2, a2, s2)
        LK.PL_put_variable(ld2, a2 + 1)
        @test LK.pl_qlf_load2_va(ld2, a2, 2, ctx) == LK.FTRUE
        @test LK.PL_get_integer(ld2, a2 + 1) == 0
        g = _rf("qf9", _rv(1))
        @test length(_rcall(rdb2, g)) == 1 && _rcall(rdb2, g) == _rcall(wdb, g)
        LK.Sclose(s2)

        # not a QLF file: false, the exception left pending, encoding and source module restored all the same
        bad = joinpath(d, "bad9.qlf")
        write(bad, codeunits("not a qlf file\n"))
        rdb3 = _q9_db()
        ld3 = rdb3.ld
        ld3.modules_source = rdb3.user.index
        s3, _ = LK.Sopen_file(bad, "rb")
        s3.encoding = LK.ENC_UTF8
        a3 = LK.PL_new_term_refs(ld3, 2)
        @test LK.unify_stream_ref(ld3, a3, s3)
        LK.PL_put_variable(ld3, a3 + 1)
        @test LK.pl_qlf_load2_va(ld3, a3, 2, ctx) == LK.FFALSE
        @test LK.PL_exception(ld3, 0) != 0
        LK.PL_clear_exception(ld3)
        @test s3.encoding == LK.ENC_UTF8 && ld3.modules_source == rdb3.user.index
        LK.Sclose(s3)

        # an argument that is no stream: false (SH_ERRORS raises)
        a4 = LK.PL_new_term_refs(ld3, 2)
        LK.PL_put_integer(ld3, a4, 5)
        LK.PL_put_variable(ld3, a4 + 1)
        @test LK.pl_qlf_load2_va(ld3, a4, 2, ctx) == LK.FFALSE
        LK.PL_clear_exception(ld3)
    end
end

# ── exact bytes of the three writers (pl-qlf.c:3220-3272) ──────────────────────────────────────────────────────────────────────────

@testset "addClauseWic with a state (pl-qlf.c:3222-3238): the clause is asserted, the predicate opened with the class development, the clause saved; a failing term writes nothing" begin
    db = _RDB()
    ld = db.ld
    ld.modules_source = db.user.index
    file = _q9_atom("/q9/ex.pl")
    t = _q9_put(ld, _rf("qe9", _rg(5)))
    def = nothing
    r, bytes = _q9_run() do st
        rr = LK.addClauseWic(db.gd, ld, st, t, file)
        def = _q9_defof(db, "qe9", 1)
        @test st.currentPred === def                                  # openPredicateWic made it the open predicate
        rr
    end
    @test r === true
    cl = def.impl_clauses.first_clause.clause
    @test cl !== nothing
    _, expect = _q9_run() do st
        LK.openPredicateWic(ld, st, def, _q9_atom("development"))
        LK.saveWicClause(ld, st, cl)
        nothing
    end
    @test length(expect) > 0 && bytes[1] == UInt8('P')
    @test bytes == expect
    # the `Nothing` method stays: it asserts and writes nothing
    t2 = _q9_put(ld, _rf("qe9", _rg(6)))
    @test LK.addClauseWic(db.gd, ld, nothing, t2, file) === true
    @test length(_rcall(db, _rf("qe9", _rv(1)))) == 2
    # a term that cannot be asserted (an integer): false, "Failed to compile: " collected, the exception cleared by hand, nothing written
    bad = _q9_put(ld, _rg(5))
    r, bytes = _q9_run(st -> LK.addClauseWic(db.gd, ld, st, bad, file))
    @test r === false && isempty(bytes)
    LK.PL_clear_exception(ld)
    @test any(
        ((k, m),) ->
            k === :error && kind(m) === SYM &&
            startswith(_q9_text(m), "Failed to compile: "),
        ld.messages
    )
end

@testset "addDirectiveWic with a state (pl-qlf.c:3241-3250): the open predicate closed, `D`, the line, the term" begin
    db = _RDB()
    ld = db.ld
    ld.modules_source = db.user.index
    ld.read_source.position.lineno = 42
    dt = _q9_put(ld, _rf("assertz", _rf("qd9", _rg(1))))
    _, tbytes = _q9_run(st -> LK.saveQlfTerm(ld, st, dt))
    @test length(tbytes) > 0
    r, bytes = _q9_run(st -> LK.addDirectiveWic(ld, st, dt))
    @test r === true
    @test bytes == vcat(UInt8['D'], _q9_i64(42), tbytes)
    # the line is the read position's
    ld.read_source.position.lineno = 7
    _, bytes = _q9_run(st -> LK.addDirectiveWic(ld, st, dt))
    @test bytes == vcat(UInt8['D'], _q9_i64(7), tbytes)
    # an open predicate is closed first
    def = _q9_defof(db, "qp9", 0)
    _, pre = _q9_run(st -> LK.openPredicateWic(ld, st, def, _q9_atom("development")))
    r, bytes = _q9_run() do st
        LK.openPredicateWic(ld, st, def, _q9_atom("development"))
        rr = LK.addDirectiveWic(ld, st, dt)
        @test st.currentPred === nothing
        rr
    end
    @test r === true && length(pre) > 0
    @test bytes[1:(length(pre) + 1)] == vcat(pre, UInt8['X']) &&
        bytes[length(pre) + 2] == UInt8('D')
    # the `Nothing` method stays
    @test LK.addDirectiveWic(nothing, dt) === true
end

@testset "importWic (pl-qlf.c:3256-3272): the open predicate closed, `I`, the procedure, the strength's flag; an unknown strength is an assertion" begin
    db = _RDB()
    ld = db.ld
    ld.modules_source = db.user.index
    qm = LK.lookupModule(db.gd, _q9_atom("qimp9b"))
    proc = LK.lookupProcedure(_q9_atom("qi9b"), 2, qm)
    _, pb = _q9_run(st -> LK.saveXRProc(ld, st, proc))
    @test length(pb) > 0
    r, bytes = _q9_run(st -> LK.importWic(ld, st, proc, _q9_atom("weak")))
    @test r === true
    @test bytes == vcat(UInt8['I'], pb, _q9_i64(Int(LK.PROC_WEAK)))
    @test Int(LK.PROC_WEAK) != 0                                     # the two strengths differ
    r, bytes = _q9_run(st -> LK.importWic(ld, st, proc, _q9_atom("strong")))
    @test bytes == vcat(UInt8['I'], pb, _q9_i64(0))
    # an open predicate is closed first
    def = _q9_defof(db, "qp9b", 0)
    _, pre = _q9_run(st -> LK.openPredicateWic(ld, st, def, _q9_atom("development")))
    r, bytes = _q9_run() do st
        LK.openPredicateWic(ld, st, def, _q9_atom("development"))
        rr = LK.importWic(ld, st, proc, _q9_atom("weak"))
        @test st.currentPred === nothing
        rr
    end
    @test bytes[1:(length(pre) + 2)] == vcat(pre, UInt8['X', 'I'])
    # a strength that is neither weak nor strong: `assert(flags >= 0)`
    @test_throws AssertionError _q9_run(
        st -> LK.importWic(ld, st, proc, _q9_atom("sloppy"))
    )
end

# ── the predicates with no state: `$qlf_current_source/1`, `$qlf_dependency/1`; the two refused by name ───────────────────────────────

@testset "\$qlf_current_source/1 and \$qlf_dependency/1 take their NULL-state branch (they fail); \$qlf_open/1 and \$open_wic/2 raise NotPortedError by name" begin
    db = _RDB()
    ld = db.ld
    ctx = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    a = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_variable(ld, a)
    @test LK.pl_qlf_current_source1_va(ld, a, 1, ctx) == LK.FFALSE
    @test LK.PL_exception(ld, 0) == 0
    # $qlf_dependency: the atom is checked (`PL_get_atom_ex`), then the predicate fails; a variable is an instantiation_error
    LK.PL_put_atom(ld, a, _q9_atom("foo"))
    @test LK.pl_qlf_dependency1_va(ld, a, 1, ctx) == LK.FFALSE
    @test LK.PL_exception(ld, 0) == 0
    LK.PL_put_integer(ld, a, 5)
    @test LK.pl_qlf_dependency1_va(ld, a, 1, ctx) == LK.FFALSE
    @test LK.PL_exception(ld, 0) != 0                                  # type_error(atom, 5)
    LK.PL_clear_exception(ld)
    LK.PL_put_variable(ld, a)
    @test LK.pl_qlf_dependency1_va(ld, a, 1, ctx) == LK.FFALSE
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    # the two refused by name: the indicator is in the message
    e1 = try
        LK.pl_qlf_open1_va(ld, a, 1, ctx)
        nothing
    catch e
        e
    end
    @test e1 isa LK.NotPortedError{_R} && occursin("qlf_open/1", sprint(showerror, e1))
    e2 = try
        LK.pl_open_wic2_va(ld, a, 2, ctx)
        nothing
    catch e
        e
    end
    @test e2 isa LK.NotPortedError{_R} && occursin("open_wic/2", sprint(showerror, e2))
end
