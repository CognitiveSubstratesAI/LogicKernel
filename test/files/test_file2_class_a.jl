# ORIGINAL: white-box rows of the class-A functions FILE2 ported (pl-file.c noprotocol, protocolling; pl-proc.c `$cgc_params`,
# setDynamicDefinition_unlocked); upstream tests them through Prolog (tests/core), which needs the library.
# test/files/test_file2_class_a.jl — the rows call the `_va` functions directly (they are UNREGISTERED here: the boot-image pin step
# adds their PL_extension rows; `$cgc_params` is registered in `PL_predicates_from_proc`) and read the answers through the term API.
#   * `$cgc_params/6`: every answer is swipl 10.1.20's own (the driver of the comment at each testset was run live): the defaults
#     8/0.03/1.0, the stores, the partial store when A5 is not a float (A4 stays stored), the integer accepted as a float, the
#     errors (`instantiation_error`, `type_error(integer, 1.5)`, `representation_error(int)`, `type_error(float, b)`);
#   * `protocolling/1` and `noprotocol/0`: swipl answers no/true with no protocol on (live); the rows with a protocol stream set by
#     the host (nothing in the kernel installs one: `protocol/1` is not ported) are read off pl-file.c:2102-2125 and 3759-3774;
#   * `setDynamicDefinition_unlocked!`: swipl's `permission_error(modify, static_procedure, p/1)` for a static predicate with clauses
#     while `protect_static_code` is true (live), and the plain flip when it is false.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the functions read and write terms and clause heads built on the term layer: src/pl-proc.jl, src/os/pl-file.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _F2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_f2_sym(n) = lk_sym(_F2, Symbol(n))

"A fresh booted database with its foreign frame open: `(gd, ld)`."
function _f2_engine()
    gd = LK.PL_global_data{_F2}()
    ld = LK.PL_local_data{_F2}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"The foreign context of a first call."
_f2_ctx() = LK.foreign_context{_F2}(LK.FRG_FIRST_CALL, UInt(0), nothing)

# NOTE: callers write `Any[...]`: a bare literal mixing `nothing`, an `Int` and a `Float64` is a `Vector{Union{Nothing, Float64}}`
# and turns `8` into `8.0` (a type_error(integer, 8.0) instead of the stored 8): the rows of the first run were all red for it.
"""
Call `'\$cgc_params'/6` with the arguments `args` (`nothing`: an unbound variable; an `Int` or a `Float64`: that number) and return
`(answer, [A1, A2, A3] read back)`: the three old values as `(Int, Float64, Float64)` or `nothing` for an unbound one.
"""
function _f2_cgc(ld, args::Vector)
    a = LK.PL_new_term_refs(ld, 6)
    for (i, v) in enumerate(args)
        if v === nothing
            LK.PL_put_variable(ld, a + i - 1)
        elseif v isa Int
            LK.PL_put_integer(ld, a + i - 1, v)
        elseif v isa Float64
            LK.PL_put_float(ld, a + i - 1, v)
        else
            LK.PL_put_atom(ld, a + i - 1, _f2_sym(v))
        end
    end
    rc = LK.pl_cgc_params6_va(ld, a, 6, _f2_ctx())
    return rc,
    (LK.PL_get_integer(ld, a), LK.PL_get_float(ld, a + 1), LK.PL_get_float(ld, a + 2))
end

"The pending exception's formal as `(name, first argument text or \"\")`; the exception is cleared."
function _f2_formal(ld)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    f = LK.PL_new_term_refs(ld, 2)
    @test LK._PL_get_arg(ld, 1, ex, f)                      # error(Formal, _)
    na = LK.PL_get_name_arity(ld, f)
    @test na !== nothing
    name = String(lk_name(na[1]))
    a1 = ""
    if na[2] >= 1 && LK._PL_get_arg(ld, 1, f, f + 1)
        a = LK.PL_get_atom(ld, f + 1)
        a1 = a === nothing ? lk_culprit_text(ld, f + 1) : String(lk_name(a))
    end
    LK.PL_clear_exception(ld)
    return name, a1
end

@testset "`\$cgc_params/6` (pl-proc.c:2333-2343): query and set, swipl 10.1.20's answers" begin
    gd, ld = _f2_engine()
    # the defaults of pl-setup.c:180-182, kept in the database
    @test (
        gd.clauses_cgc_space_factor,
        gd.clauses_cgc_stack_factor,
        gd.clauses_cgc_clause_factor
    ) == (8, 0.03, 1.0)
    # '$cgc_params'(S,K,C,8,0.03,1.0) -> 8, 0.03, 1.0
    @test _f2_cgc(ld, Any[nothing, nothing, nothing, 8, 0.03, 1.0]) ==
        (LK.FTRUE, (8, 0.03, 1.0))
    # '$cgc_params'(9,_,_,8,0.03,1.0) fails: A1 (8) is unified first, and the new values are not read
    @test _f2_cgc(ld, Any[9, nothing, nothing, 1, 0.5, 2.0])[1] == LK.FFALSE
    @test (
        gd.clauses_cgc_space_factor,
        gd.clauses_cgc_stack_factor,
        gd.clauses_cgc_clause_factor
    ) == (8, 0.03, 1.0)
    # '$cgc_params'(_,_,_,3,0.5,2.0) stores; the next call reads them back
    @test _f2_cgc(ld, Any[nothing, nothing, nothing, 3, 0.5, 2.0]) ==
        (LK.FTRUE, (8, 0.03, 1.0))
    @test (
        gd.clauses_cgc_space_factor,
        gd.clauses_cgc_stack_factor,
        gd.clauses_cgc_clause_factor
    ) == (3, 0.5, 2.0)
    @test _f2_cgc(ld, Any[nothing, nothing, nothing, 3, 0.5, 2.0]) ==
        (LK.FTRUE, (3, 0.5, 2.0))
    # an integer is accepted as a float (PL_get_float_ex): '$cgc_params'(_,_,_,1,2,1.0) stores 1, 2.0, 1.0
    @test _f2_cgc(ld, Any[nothing, nothing, nothing, 1, 2, 1.0])[1] == LK.FTRUE
    @test (
        gd.clauses_cgc_space_factor,
        gd.clauses_cgc_stack_factor,
        gd.clauses_cgc_clause_factor
    ) == (1, 2.0, 1.0)
    # A1 of the wrong type does not unify: '$cgc_params'(1.0,_,_,...) fails
    @test _f2_cgc(ld, Any[1.0, nothing, nothing, 8, 0.03, 1.0])[1] == LK.FFALSE
    # a matching old float: '$cgc_params'(_,2.0,_,8,0.03,1.0) succeeds, a different one ('0.04' for 2.0) fails
    @test _f2_cgc(ld, Any[nothing, 2.0, nothing, 8, 0.03, 1.0])[1] == LK.FTRUE
    @test _f2_cgc(ld, Any[nothing, 0.04, nothing, 8, 0.03, 1.0])[1] == LK.FFALSE
    @test (
        gd.clauses_cgc_space_factor,
        gd.clauses_cgc_stack_factor,
        gd.clauses_cgc_clause_factor
    ) == (8, 0.03, 1.0)
end

@testset "`\$cgc_params/6`: the errors and the partial store" begin
    gd, ld = _f2_engine()
    # '$cgc_params'(_,_,_,_,1.0,1.0): instantiation_error
    @test _f2_cgc(ld, Any[nothing, nothing, nothing, nothing, 1.0, 1.0])[1] == LK.FFALSE
    @test _f2_formal(ld)[1] == "instantiation_error"
    # '$cgc_params'(_,_,_,1.5,1.0,1.0): type_error(integer, 1.5)
    @test _f2_cgc(ld, Any[nothing, nothing, nothing, 1.5, 1.0, 1.0])[1] == LK.FFALSE
    @test _f2_formal(ld)[1] == "type_error"
    # '$cgc_params'(_,_,_,10000000000,1.0,1.0): representation_error(int(10000000000)) (an int is 32 bits)
    @test _f2_cgc(ld, Any[nothing, nothing, nothing, 10000000000, 1.0, 1.0])[1] == LK.FFALSE
    @test _f2_formal(ld) == ("representation_error", "int(10000000000)")
    @test (
        gd.clauses_cgc_space_factor,
        gd.clauses_cgc_stack_factor,
        gd.clauses_cgc_clause_factor
    ) == (8, 0.03, 1.0)
    # '$cgc_params'(_,_,_,7,b,2.0): type_error(float, b); A4 is stored already (7), A5 and A6 are not: swipl reads back 7, 0.5, 2.0
    # after a store of 0.5 and 2.0
    @test _f2_cgc(ld, Any[nothing, nothing, nothing, 3, 0.5, 2.0])[1] == LK.FTRUE
    @test _f2_cgc(ld, Any[nothing, nothing, nothing, 7, :b, 2.0])[1] == LK.FFALSE
    @test _f2_formal(ld)[1] == "type_error"
    @test (
        gd.clauses_cgc_space_factor,
        gd.clauses_cgc_stack_factor,
        gd.clauses_cgc_clause_factor
    ) == (7, 0.5, 2.0)
    # the predicate is registered where pl-proc.c registers it (PRED_DEF("$cgc_params", 6, cgc_params, 0))
    @test any(
        e -> e.arity == 6 && e.predicate_name == "\$cgc_params", LK.PL_predicates_from_proc
    )
end

@testset "noprotocol/0 and protocolling/1 with no protocol (pl-file.c:2102-2130, 3759-3774)" begin
    gd, ld = _f2_engine()
    @test ld.IO_streams[LK.SNO_PROTOCOL + 1] === nothing            # Sprotocol = NULL after initIO
    a = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_variable(ld, a)
    @test LK.pl_protocolling1_va(ld, a, 1, _f2_ctx()) == LK.FFALSE  # swipl: protocolling(_) fails
    @test LK.pl_noprotocol0_va(ld, a, 0, _f2_ctx()) == LK.FTRUE     # swipl: noprotocol succeeds
    @test LK.noprotocol(ld)
    @test LK.pl_protocolling1_va(ld, a, 1, _f2_ctx()) == LK.FFALSE
end

@testset "protocolling/1 and noprotocol/0 with a protocol stream set by the host (read off pl-file.c)" begin
    gd, ld = _f2_engine()
    dir = mktempdir()
    path = joinpath(dir, "proto.txt")
    t = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_atom(ld, t, _f2_sym(path))
    LK.PL_put_atom(ld, t + 1, _f2_sym(:write))
    LK.PL_put_nil(ld, t + 2)
    s = LK.openStream(ld, t, t + 1, t + 2)
    @test s !== nothing
    ld.IO_streams[LK.SNO_PROTOCOL + 1] = s                          # `Sprotocol = s`, as openProtocol does
    # a stream opened on a file has a file name: protocolling unifies the atom (fileNameStream)
    a = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_variable(ld, a)
    @test LK.pl_protocolling1_va(ld, a, 1, _f2_ctx()) == LK.FTRUE
    @test lk_name(LK.PL_get_atom(ld, a)) == lk_name(_f2_sym(path))
    # noprotocol closes the stream and clears Sprotocol; the stream is gone from the table afterwards
    @test LK.pl_noprotocol0_va(ld, a, 0, _f2_ctx()) == LK.FTRUE
    @test ld.IO_streams[LK.SNO_PROTOCOL + 1] === nothing
    @test s.magic == LK.SIO_CMAGIC                                  # Sclose marked it closed
    LK.PL_put_variable(ld, a)
    @test LK.pl_protocolling1_va(ld, a, 1, _f2_ctx()) == LK.FFALSE
    rm(dir; recursive=true)
end

@testset "noprotocol/0 clears Sprotocol when the stream itself stays open (FILE2-N1; pl-file.c:2119-2120)" begin
    # a stream that is closed is taken out of the standard streams by freeStream too, so the statement `Sprotocol = NULL` is seen only with a
    # stream closeStream does not close: the process's output, given the alias. swipl 10.1.20 with `set_stream(user_output, alias(protocol))`:
    # protocolling(X) gives X = user_output, noprotocol succeeds, protocolling(_) then fails and user_output still writes.
    gd, ld = _f2_engine()
    out = ld.S__iob[2]                                              # Soutput
    @test LK.isSoutputOrSerror(out)
    LK.setStandardStream(ld, LK.SNO_PROTOCOL, out)
    a = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_variable(ld, a)
    @test LK.pl_protocolling1_va(ld, a, 1, _f2_ctx()) == LK.FTRUE
    @test String(lk_name(LK.PL_get_atom(ld, a))) == "user_output"
    @test LK.pl_noprotocol0_va(ld, a, 0, _f2_ctx()) == LK.FTRUE
    @test ld.IO_streams[LK.SNO_PROTOCOL + 1] === nothing
    LK.PL_put_variable(ld, a)
    @test LK.pl_protocolling1_va(ld, a, 1, _f2_ctx()) == LK.FFALSE
    @test out.magic == LK.SIO_MAGIC && ld.IO_streams[LK.SNO_USER_OUTPUT + 1] === out     # still open, still user_output
end

@testset "setDynamicDefinition_unlocked! (pl-proc.c:3762-3783)" begin
    gd, ld = _f2_engine()
    user = LK.MODULE_user(gd)
    # a static predicate with a clause: swipl, with `protect_static_code` true, answers
    # permission_error(modify, static_procedure, p/1) to `dynamic(p/1)`
    pr = LK.lookupProcedure(_f2_sym(:f2p), 1, user)
    cl = LK.compileClause(
        gd, ld, mk_expr(_F2, _F2[_f2_sym(:f2p), lk_gnd(_F2, 1)]), nothing, pr, user
    )
    LK.assertDefinition!(gd, pr.definition, cl, LK.CL_END)
    d = pr.definition
    @test (d.flags & LK.P_DYNAMIC) == 0
    # the flag off (the default): the flip is plain, idempotent and reversible
    @test !LK.truePrologFlag(ld, LK.PLFLAG_PROTECT_STATIC_CODE)
    @test LK.setDynamicDefinition_unlocked!(gd, ld, d, true)
    @test (d.flags & (LK.P_DYNAMIC | LK.P_TRANSACT)) == (LK.P_DYNAMIC | LK.P_TRANSACT)
    @test LK.setDynamicDefinition_unlocked!(gd, ld, d, true)         # already dynamic: true, unchanged
    @test LK.setDynamicDefinition_unlocked!(gd, ld, d, false)
    @test (d.flags & (LK.P_DYNAMIC | LK.P_TRANSACT)) == 0
    @test LK.setDynamicDefinition_unlocked!(gd, ld, d, false)        # already static: true
    # the flag on: a static predicate WITH clauses is refused ...
    LK.setPrologFlagMask!(ld, LK.PLFLAG_PROTECT_STATIC_CODE)
    @test !LK.setDynamicDefinition_unlocked!(gd, ld, d, true)
    @test _f2_formal(ld) == ("permission_error", "modify")
    @test (d.flags & LK.P_DYNAMIC) == 0
    # ... but one without clauses is not (swipl: `dynamic(q/1)` succeeds on an undefined q/1) ...
    pq = LK.lookupProcedure(_f2_sym(:f2q), 1, user)
    @test LK.setDynamicDefinition_unlocked!(gd, ld, pq.definition, true)
    @test (pq.definition.flags & LK.P_DYNAMIC) != 0
    # ... and making it static again is never refused
    @test LK.setDynamicDefinition_unlocked!(gd, ld, pq.definition, false)
    @test (pq.definition.flags & LK.P_DYNAMIC) == 0
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_PROTECT_STATIC_CODE)
end
