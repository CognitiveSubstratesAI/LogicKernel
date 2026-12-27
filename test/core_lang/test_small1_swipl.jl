# ORIGINAL: SMALL1's gate: `set_system_IO/3` and its helpers (src/os/pl-file.jl), `$check_stacks/1` (src/pl-gc.jl) and `globalIndirectFromCode` (src/pl-alloc.jl), swipl-devel 18168e629eab.
# test/core_lang/test_small1_swipl.jl — the three names, each against swipl 10.1.20 or the C at the pin.
#   * set_system_IO/3: the nine goals whose answers swipl 10.1.20 gives (errors of the three arguments, the standard triple, the two cases where the error stream is a copy
#     of the output) run on BOTH sides through ONE driver (`_rswipl` / `_rlines`, rules_common.jl). The descriptor moves (`dup2`) cannot be shown on a pipe and must never
#     move the test process's own descriptors 0, 1 and 2: `_set_system_IO` takes the dup2 as an argument and a recorder stands in for `_c_dup2`; the expected calls are the
#     C at the pin (pl-file.c:6225-6259): `if (in != Sinput) dup2(fd_in, 0)`, `if (out != Soutput) dup2(fd_out, 1)`, `if (error != Serror) dup2(fd_error, 2)`, in that order.
#     NEVER call `pl_set_system_IO3_va` with a triple that moves a descriptor (user_error as Out): it runs the real dup2.
#     A memory stream has no descriptor (the kernel's streams hold no OS descriptor, FILENO1): `domain_error(file_stream, S)`; swipl moves its descriptor (>= 3) onto 0/1/2
#     for a file stream, so a file stream is NOT in the differential (it is a known difference: the kernel raises the domain error).
#   * `$check_stacks/1`: swipl 10.1.20 has none (existence_error(procedure, '$check_stacks'/1): the predicate is in the O_DEBUG/O_MAINTENANCE block, pl-gc.c:5937-5939), so the
#     function is read from the C (pl-gc.c:4288-4301): the label text `[thread N] Checking stacks [Label] ...` before the check and ` (done)\n` after it, for a text atom only.
#   * globalIndirectFromCode (pl-alloc.c:1051-1058): the literal at the operand position and the position after it; the box is on the global stack, a small integer has none.
# UNVERIFIED on the kernel: gate decides (nothing was run when this file was written).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "rules_common.jl"))

"A database whose three user streams are buffers (as `_tw_db` of test_top1b_wrap_swipl.jl): `(db, (ui, uo, ue))`; the streams carry the standard-stream flags."
function _ss_db()
    db = _RDB()
    ld = db.ld
    ui = LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer())
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, IOBuffer())
    ue = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, IOBuffer())
    return db, (ui, uo, ue)
end

"Three term references holding the atoms `a1`, `a2`, `a3`: the first of them."
function _ss_refs(ld, a1::String, a2::String, a3::String)::Int
    t = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_atom(ld, t, _rs(a1))
    LK.PL_put_atom(ld, t + 1, _rs(a2))
    LK.PL_put_atom(ld, t + 2, _rs(a3))
    return t
end

"The pending exception of `ld` as `write_canonical/1` writes it, \"\" where there is none; the exception is cleared."
function _ss_ball(ld)::String
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return ""
    s = _rcanonical(lk_answer(ld, ex))
    LK.PL_clear_exception(ld)
    return s
end

"Whether the pending exception is `error(domain_error(file_stream, <a blob>), _)`, and clear it: a memory stream has no alias, so
the culprit is the stream blob, which the canonical writer of this file's rows cannot write (a blob has no name)."
function _ss_file_stream_ball(ld)::Bool
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return false
    ball = lk_answer(ld, ex)
    LK.PL_clear_exception(ld)
    formal = child(ball, 2)
    return lk_name(child(ball, 1)) === :error &&
           lk_name(child(formal, 1)) === :domain_error &&
           lk_name(child(formal, 2)) === :file_stream && LK.is_blob(child(formal, 3))
end

"A recorder for the dup2 seam: `(log, dup2)`; the calls are `(old, new)` pairs and none touches a descriptor."
function _ss_recorder()
    log = Tuple{Int, Int}[]
    return log, (old, new) -> (push!(log, (Int(old), Int(new))); 0)
end

"A write-only memory stream (no descriptor)."
_ss_mem() = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(nothing), nothing, "w")

# swipl 10.1.20, asked 2026-12-11 (the same nine goals, one `r/1` driver on both sides)
@testset "set_system_IO/3: the answers of swipl 10.1.20 on the kernel (pl-file.c:6225-6259)" begin
    # UNVERIFIED on the kernel: gate decides
    db, _ = _ss_db()
    ui, uo, ue = _rs("user_input"), _rs("user_output"), _rs("user_error")
    foo = _rs("foo")
    goals = _R[
        _rf("set_system_IO", foo, uo, ue),                      # existence_error(stream, foo) on A1
        _rf("set_system_IO", ui, uo, foo),                      # ... on A3
        _rf("set_system_IO", ui, foo, ue),                      # ... on A2
        _rf("set_system_IO", _rv(1), uo, ue),                   # instantiation_error
        _rf("set_system_IO", uo, uo, ue),                       # permission_error(read, stream, user_output)
        _rf("set_system_IO", ui, ui, ue),                       # permission_error(write, stream, user_input)
        _rf("set_system_IO", ui, uo, uo),                       # domain_error(file_stream, user_output): the copy has no descriptor
        _rf("set_system_IO", ui, ue, ue),                       # domain_error(file_stream, user_error)
        _rf("set_system_IO", ui, uo, ue)                        # true: the standard triple, no descriptor moves
    ]
    ours = _rlines(db, goals)
    @test length(ours) == 2 * length(goals)
    @test count(==("end"), ours) == length(goals)
    @test ours[end - 1] == "set_system_IO(user_input,user_output,user_error) det"
    @test count(startswith("exception("), ours) == length(goals) - 1
    if _R_SWIPL
        @test ours == _rswipl(Tuple{_R, Union{Nothing, _R}}[], goals)
    elseif _R_SWIPL_REQUIRED
        @test false
    end
end

@testset "set_system_IO/3: the descriptor moves, with a recorder for dup2 (pl-file.c:6247-6256)" begin
    # UNVERIFIED on the kernel: gate decides
    # the standard triple: every stream is its own process stream, no dup2
    db, _ = _ss_db()
    ld = db.ld
    t = _ss_refs(ld, "user_input", "user_output", "user_error")
    log, rec = _ss_recorder()
    @test LK._set_system_IO(ld, t, t + 1, t + 2, rec) === true
    @test isempty(log)
    @test _ss_ball(ld) == ""
    # Out and Error swapped: stdout is moved first (dup2(2, 1)), then stderr (dup2(1, 2)), in upstream's order
    db, _ = _ss_db()
    ld = db.ld
    t = _ss_refs(ld, "user_input", "user_error", "user_output")
    log, rec = _ss_recorder()
    @test LK._set_system_IO(ld, t, t + 1, t + 2, rec) === true
    @test log == [(2, 1), (1, 2)]
    # (user_input, user_error, user_error): Out == Error makes the copy, whose descriptor is -1: the domain error, and the three descriptors
    # are read BEFORE the first dup2 (no call although Out is user_error, not user_output)
    db, _ = _ss_db()
    ld = db.ld
    t = _ss_refs(ld, "user_input", "user_error", "user_error")
    log, rec = _ss_recorder()
    @test LK._set_system_IO(ld, t, t + 1, t + 2, rec) === false
    @test isempty(log)
    @test occursin("domain_error(file_stream,user_error)", _ss_ball(ld))
end

@testset "set_system_IO/3: the three checks read before a descriptor moves; the copy and a memory stream have none (pl-file.c:6215-6223, 6240-6246)" begin
    # UNVERIFIED on the kernel: gate decides
    # the error stream is the copy `getIOStreams` makes for Out == Error: no descriptor, the domain error on A3 and no dup2
    db, _ = _ss_db()
    ld = db.ld
    t = _ss_refs(ld, "user_input", "user_output", "user_output")
    log, rec = _ss_recorder()
    @test LK._set_system_IO(ld, t, t + 1, t + 2, rec) === false
    @test occursin("domain_error(file_stream,user_output)", _ss_ball(ld))
    @test isempty(log)
    # an output memory stream as Out: false, domain_error(file_stream, S), no dup2 (swipl: open_null_stream(S) gives the same error)
    for pos in (2, 3)
        db, _ = _ss_db()
        ld = db.ld
        s = _ss_mem()
        t = _ss_refs(ld, "user_input", "user_output", "user_error")
        LK.PL_put_variable(ld, t + pos - 1)
        @test LK.PL_unify_stream(ld, t + pos - 1, s)
        log, rec = _ss_recorder()
        @test LK._set_system_IO(ld, t, t + 1, t + 2, rec) === false
        @test _ss_file_stream_ball(ld)                        # pl-file.c:6215-6223
        @test isempty(log)
    end
    # an unknown stream is the lookup's error: false, existence_error, no dup2
    db, _ = _ss_db()
    ld = db.ld
    t = _ss_refs(ld, "foo", "user_output", "user_error")
    log, rec = _ss_recorder()
    @test LK._set_system_IO(ld, t, t + 1, t + 2, rec) === false
    @test occursin("existence_error(stream,foo)", _ss_ball(ld))
    @test isempty(log)
end

@testset "sys_io_stream, _sys_fileno, _is_Soutput, _is_Serror: the descriptor of a stream (pl-file.c:6215-6223)" begin
    # UNVERIFIED on the kernel: gate decides
    db, (ui, uo, ue) = _ss_db()
    ld = db.ld
    @test LK._sys_fileno(ld, ui) == 0
    @test LK._sys_fileno(ld, uo) == 1
    @test LK._sys_fileno(ld, ue) == 2
    @test LK._is_Soutput(ld, uo) && !LK._is_Soutput(ld, ue) && !LK._is_Soutput(ld, ui)
    @test LK._is_Serror(ld, ue) && !LK._is_Serror(ld, uo) && !LK._is_Serror(ld, ui)
    # a stream with no descriptor: a memory stream, and the copy `getIOStreams` makes (it keeps SIO_STATIC and SIO_NBUF: only its function set tells it)
    m = _ss_mem()
    @test LK._sys_fileno(ld, m) == -1
    cp = LK.Snew(uo, uo.flags & ~LK.WRAP_CLEAR_FLAGS, LK.Sstderrfunctions)
    cp.flags |= LK.SIO_NBUF
    @test (cp.flags & LK.SIO_STATIC) != 0
    @test LK._sys_fileno(ld, cp) == -1
    @test !LK._is_Serror(ld, cp) && !LK._is_Soutput(ld, cp)
    # sys_io_stream: the descriptor where there is one
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_atom(ld, t, _rs("user_output"))
    @test LK.sys_io_stream(ld, uo, true, t) == 1
    @test LK.sys_io_stream(ld, uo, false, t) == 1
    @test LK.sys_io_stream(ld, ue, false, t) == 2
    @test LK.sys_io_stream(ld, ui, false, t) == 0
    @test _ss_ball(ld) == ""
    # none and not the reference: -1 and domain_error(file_stream, T) (the culprit is T)
    @test LK.sys_io_stream(ld, m, false, t) == -1
    @test occursin("domain_error(file_stream,user_output)", _ss_ball(ld))
    # none and the reference: `s != ref` is false, the answer is -1 and NO error
    @test LK.sys_io_stream(ld, m, true, t) == -1
    @test _ss_ball(ld) == ""
end

"Run `f()` with `user_error` on a memory stream; the text written to it."
function _ss_err(f, ld)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    old = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    try
        f()
    finally
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
    end
    LK.Sflush(s)
    b = bufp[]
    out = (b === nothing || sizep[] == 0) ? "" : String(b[1:sizep[]])
    LK.Sclose(s)
    return out
end

@testset "\$check_stacks/1: the label around the check, always true; not registered (pl-gc.c:4288-4301, 5937-5939)" begin
    # UNVERIFIED on the kernel: gate decides
    db = _RDB()
    ld = db.ld
    gd = db.gd
    ctx = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, 1)
    tv = LK.PL_new_term_refs(ld, 1)                             # holds the heap (its slot is tv + 1)
    # a text atom: the label is printed before and ` (done)\n` after (Sdprintf: user_error)
    LK.PL_put_atom(ld, t, _rs("lbl"))
    out = _ss_err(() -> @test(LK.pl_dcheck_stacks1_va(ld, t, 1, ctx) == LK.FTRUE), ld)
    @test out == "[thread 1] Checking stacks [lbl] ... (done)\n"
    # a heap with a compound and a variable is checked too and passes
    LK.putSlotValue!(ld, tv + 1, _rf("f", _rs("a"), _rv(1), _rg("s")), LK.PutVarMap())
    LK.PL_put_atom(ld, t, _rs("again"))
    out = _ss_err(() -> @test(LK.pl_dcheck_stacks1_va(ld, t, 1, ctx) == LK.FTRUE), ld)
    @test out == "[thread 1] Checking stacks [again] ... (done)\n"
    # no label for a variable, `[]` (a reserved symbol: not PL_BLOB_TEXT, pl-ressymbol.c:54-56), or a string: the check runs, nothing is written
    LK.PL_put_variable(ld, t)
    out = _ss_err(() -> @test(LK.pl_dcheck_stacks1_va(ld, t, 1, ctx) == LK.FTRUE), ld)
    @test out == ""
    LK.PL_put_nil(ld, t)
    out = _ss_err(() -> @test(LK.pl_dcheck_stacks1_va(ld, t, 1, ctx) == LK.FTRUE), ld)
    @test out == ""
    LK.putSlotValue!(ld, tv + 1, _rg("str"), LK.PutVarMap())
    LK.PL_put_term(ld, t, tv)
    out = _ss_err(() -> @test(LK.pl_dcheck_stacks1_va(ld, t, 1, ctx) == LK.FTRUE), ld)
    @test out == ""
    # a broken invariant is the thrown StackInvariantError: the label is printed, ` (done)` is not
    ld2 = _RDB().ld
    LK.PL_open_foreign_frame(ld2)
    t2 = LK.PL_new_term_refs(ld2, 1)
    tv2 = LK.PL_new_term_refs(ld2, 1)
    LK.putSlotValue!(ld2, tv2 + 1, _rf("f", _rs("a"), _rv(1)), LK.PutVarMap())
    a = [p for p in 1:(ld2.gTop) if LK.isFunctor(ld2.gstack[p])][1] + 1
    ld2.gstack[a] = LK.makeRefG(ld2.gTop + 5)                   # a reference beyond gTop (test_gc_checker.jl)
    LK.PL_put_atom(ld2, t2, _rs("bad"))
    thrown = false
    out = _ss_err(ld2) do
        try
            LK.pl_dcheck_stacks1_va(ld2, t2, 1, ctx)
        catch e
            thrown = e isa LK.StackInvariantError
        end
    end
    @test thrown
    @test out == "[thread 1] Checking stacks [bad] ..."
    # swipl 10.1.20 has no `$check_stacks/1` and neither has the kernel's system module
    @test LK.isCurrentProcedure(
        LK.sym_key(_rs("\$check_stacks")), 1, LK.MODULE_system(gd)
    ) === nothing
    @test !any(e -> e.predicate_name == "\$check_stacks", LK.PL_predicates_from_gc)
end

@testset "globalIndirectFromCode: the literal at the operand, the position after it (pl-alloc.c:1051-1058)" begin
    # UNVERIFIED on the kernel: gate decides
    db = _RDB()
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    PCl = _R[_rg(2.5), _rg("s"), _rg(Int64(7))]
    PCc = LK.code[2, 1, 3, 2]
    # the operand at PC = 1 names literal 2: the string; the position after is 2
    g0 = ld.gTop
    w, pc = LK.globalIndirectFromCode(ld, PCc, PCl, 1)
    @test pc == 2
    @test ld.gTop > g0                                          # the box is on the global stack
    @test lk_value(LK._value_term(ld, w)) == "s"
    # PC = 2 names literal 1: the float; PC = 4 the string again; each moves PC by one
    w, pc = LK.globalIndirectFromCode(ld, PCc, PCl, 2)
    @test pc == 3
    @test lk_value(LK._value_term(ld, w)) === 2.5
    w, pc = LK.globalIndirectFromCode(ld, PCc, PCl, 4)
    @test pc == 5
    @test lk_value(LK._value_term(ld, w)) == "s"
    # a small integer is its tagged word: no box, the stack does not grow
    g1 = ld.gTop
    w, pc = LK.globalIndirectFromCode(ld, PCc, PCl, 3)
    @test pc == 4
    @test ld.gTop == g1
    @test LK.isTaggedIntW(w)
    @test LK.valInt(w) == 7
end
