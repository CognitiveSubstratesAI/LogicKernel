# ORIGINAL: LK-ONLY — COMP4 of pl-comp.c: the break table (`setBreak`, `clearBreak`, `clearBreakPointsClause`, `replacedBreak*`, `cleanupBreakPoints`, `free_break_symbol`, `matching_unify_break`, `'$break_at'/3`, `'$current_break'/2`). The Prolog-visible answers are swipl 10.1.20's (evidence/COMP4/probe_*.out); the table internals are written by hand from the C source (pin 18168e62).
# allow-new-artifact: COMP4b, the test of the break table of pl-comp.c (evidence/COMP4/handoff.md)
# test/core_lang/test_comp4_break_swipl.jl — what COMP4 added, checked (pin 18168e62):
#   * rows b01-b19: a PROGRAM consulted by the kernel's loader and cases `t_<id>(R)` (the driver and the layout of test_event_swipl.jl):
#     `'$break_at'/3` and `'$current_break'/2` through `clause/3` references, the errors, the unify pair, the four events (`prolog_listen(break, G)`).
#     Every answer line is swipl 10.1.20's, PINNED (evidence/COMP4/cases.tsv, one swipl process per case, 20 s limit: probe_<id>.pl, probe_<id>.out);
#     with `swipl` on PATH the live answers are compared with the pins too.
#   * the clause code: `setBreak` writes `D_BREAK` over the instruction, as swipl does; no row can see it through Prolog, the Julia testsets
#     below pin it (only the words at the set offsets change, and clearing puts them back).
#   * KNOWN DIFFERENCES: none. `retract/1` not calling `clearBreakPointsClause` was one: wired in BRK1 (`retract_clause!`, pl-proc.c:1704),
#     rows b16, b18 and b19 (swipl: the event `retract` for each break-point, the table emptied of the clause's entries) are exact now. A row whose
#     two lines differ must be listed in `_CP_DIVERGES` and the other way round; the list is empty.
#   * no row: an offset that is an OPERAND (swipl 10.1.20 ends its process on `'$break_at'(Ref, 2, true)` for `cu/1`, where 2 is the operand of
#     `b_unify_var`; the answer is undefined upstream, so nothing is pinned); the order of `'$current_break'/2` answers (swipl's is its hash
#     table's: the pins sort, the Julia testset c05 pins the kernel's insertion order and says so).
#   * the Julia-level testsets (c01-c07) take the offsets from the clause the kernel compiles, checked against swipl's `vm_list/1`
#     (evidence/COMP4/probe_layout.out), and test the functions directly: the table entry (clause, offset, saved instruction), the flag
#     `HAS_BREAKPOINTS`, the second break of `B_UNIFY_EXIT`, `clearBreakPointsClause`, `replacedBreak`, `cleanupBreakPoints`.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_sym(name::Symbol) = LK.mk_sym(_P, name)
_c(name::Symbol, args::_P...) = LK.mk_expr(_P, _P[_sym(name), args...])
_v() = LK.mk_var(_P, LK.fresh_var_keys!(1))

# a database and an engine with an open foreign frame
function _db()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

# the term as text: atoms by name, compounds `name(args)`, a variable `_`, a ground value by `repr`
function _show(t::_P)::String
    k = LK.kind(t)
    k === LK.SYM && return LK.sym_text(t)
    k === LK.VAR && return "_"
    k === LK.GND && return repr(lk_value(t))
    return _show(LK.child(t, 1)) * "(" *
           join([_show(LK.child(t, i)) for i in 2:LK.nchildren(t)], ",") * ")"
end

# the formal part of the pending exception as texts (`<other>` for a compound argument), the exception cleared; nothing: none pending
function _formal(ld)::Union{Nothing, Vector{String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
    out = String[]
    if LK.kind(f) === LK.SYM
        push!(out, LK.sym_text(f))
    else
        for i in 1:LK.nchildren(f)
            c = LK.child(f, i)
            push!(out, LK.kind(c) === LK.SYM ? LK.sym_text(c) : "<other>")
        end
    end
    LK.PL_clear_exception(ld)
    return out
end

# the formal part of the pending exception as a term (the exception cleared), nothing: none pending
function _formal_term(ld)::Union{Nothing, _P}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
    LK.PL_clear_exception(ld)
    return f
end

# the clause of `head` (and `body`) compiled into module user, a clause of a predicate of `user` (never asserted)
function _clause(gd, ld, head::_P, body::Union{Nothing, _P}=nothing)
    user = LK.MODULE_user(gd)
    proc = LK.lookupProcedure(LK.child(head, 1), LK.nchildren(head) - 1, user)
    # evidence/COMP4/program.pl declares ca/1, cu/1, cf/1 `:- dynamic`, so swipl's layout (probe_layout.out) is that of a DYNAMIC
    # predicate: pl-comp.c:2022-2027 sets ci->head_unify only for a predicate that is not P_DYNAMIC, so `X = f(Y)` stays in the body
    # (B_UNIFY_VAR .. B_UNIFY_EXIT) here. The same declaration is made on the definition the clause is compiled for.
    proc.definition.flags |= LK.P_DYNAMIC
    return LK.compileClause(gd, ld, head, body, proc, user)
end

# the three clauses of the program of the rows (evidence/COMP4/program.pl)
function _ca(gd, ld)
    x = _v()
    return _clause(
        gd, ld, _c(:comp4_ca, x), _c(Symbol(","), _c(:comp4_cb, x), _sym(:comp4_cc))
    )
end
function _cu(gd, ld)
    x = _v()
    y = _v()
    return _clause(
        gd, ld, _c(:comp4_cu, x),
        _c(Symbol(","), _c(:(=), x, _c(:f, y)), _c(:comp4_cb, y))
    )
end
_cf(gd, ld) = _clause(gd, ld, _c(:comp4_cf, _sym(:a)))

# `codes0` with `D_BREAK` at the 0-based offsets `offs`: the code of a clause with break-points there
function _broken(codes0, offs...)
    out = copy(codes0)
    for off in offs
        out[off + 1] = LK.D_BREAK
    end
    return out
end

# (offset, instruction name) of every instruction of `cl`, offsets 0-based; read through a break-point
function _layout(gd, cl)
    out = Tuple{Int, String}[]
    pc = LK.Code(cl, 1)
    while pc.pc <= length(cl.codes)
        push!(out, (pc.pc - 1, string(LK.codeTable(LK.fetchop(gd, pc)).name)))
        pc = LK.stepPC(gd, pc)
    end
    return out
end

# the arguments of `'$break_at'(Clause, Offset, Flag)` run on `cl`: FTRUE / FFALSE
function _break_at(gd, ld, cl, off::Integer, flag::Symbol)
    t0 = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_clref(gd, ld, t0, cl)
    LK.putSlotValue!(ld, t0 + 1 + 1, lk_gnd(_P, Int(off)))
    LK.putSlotValue!(ld, t0 + 2 + 1, _sym(flag))
    ctx = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    return LK.pl_break_at3_va(ld, t0, 3, ctx)
end

# the break table as (index into `cls`, offset) pairs, in the table's order
function _table(gd, cls)::Vector{Tuple{Int, Int}}
    return [
        (findfirst(c -> c === bp.clause, cls), bp.offset) for bp in gd.comp_breakpoints
    ]
end

# every answer of `'$current_break'(Clause, Offset)` as (index into `cls`, offset), through the redo idiom of test_comp3_swipl.jl; `bound`: the
# clause the first argument is given (nothing: unbound). `limit` answers at most.
function _cur_all(gd, ld, cls; bound=nothing, limit::Int=64)::Vector{Tuple{Int, Int}}
    out = Tuple{Int, Int}[]
    refs = _P[]
    for c in cls
        t = LK.PL_new_term_ref(ld)
        LK.PL_put_clref(gd, ld, t, c)
        push!(refs, lk_answer(ld, t))
    end
    ctx = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    for _ in 1:limit
        t0 = LK.PL_new_term_refs(ld, 2)
        bound === nothing || LK.PL_put_clref(gd, ld, t0, bound)
        r = LK.pl_current_break2_va(ld, t0, 2, ctx)
        r == LK.FFALSE && break
        a = lk_answer(ld, t0)
        push!(
            out,
            (findfirst(x -> lk_eq(x, a), refs), lk_value(lk_answer(ld, t0 + 1)))
        )
        (r & LK.FRG_REDO_MASK) == LK.REDO_INT || break              # FTRUE: the last answer
        ctx = LK.foreign_context{_P}(LK.FRG_REDO, UInt(r >> LK.FRG_REDO_BITS), nothing)
    end
    return out
end

@testset "COMP4 c01: the layout the offsets of the rows rest on (swipl's vm_list/1, probe_layout.out)" begin
    gd, ld = _db()
    # swipl 10.1.20: ca(X) :- cb(X), cc.   0 i_enter  1 b_var0  2 i_call  4 l_nolco  6 i_lcall  8 i_depart  10 i_exit
    @test _layout(gd, _ca(gd, ld)) == [
        (0, "I_ENTER"), (1, "B_VAR0"), (2, "I_CALL"), (4, "L_NOLCO"), (6, "I_LCALL"),
        (8, "I_DEPART"), (10, "I_EXIT")
    ]
    # swipl: cu(X) :- X = f(Y), cb(Y).   the inlined unification between b_unify_var (1) and b_unify_exit (8)
    @test _layout(gd, _cu(gd, ld)) == [
        (0, "I_ENTER"), (1, "B_UNIFY_VAR"), (3, "H_FUNCTOR"), (5, "H_FIRSTVAR"),
        (7, "H_POP"),
        (8, "B_UNIFY_EXIT"), (9, "L_NOLCO"), (11, "L_VAR"), (14, "I_LCALL"), (16, "B_VAR1"),
        (17, "I_DEPART"), (19, "I_EXIT")
    ]
    @test _layout(gd, _cf(gd, ld)) == [(0, "H_ATOM"), (2, "I_EXITFACT")]       # swipl: cf(a).  0 h_atom(a)  2 i_exitfact
    @test length(_ca(gd, ld).codes) == 11 && length(_cu(gd, ld).codes) == 20 &&
        length(_cf(gd, ld).codes) == 3
    # the registration table (pl-comp.c:9280-9281): '$break_at'/3 deterministic, '$current_break'/2 non-deterministic, neither transparent
    es = [e for e in LK.PL_predicates_from_comp if e.predicate_name == "\$break_at"]
    @test length(es) == 1 && es[1].arity == 3 && es[1].function_ === LK.pl_break_at3_va
    @test (es[1].flags & LK.PL_FA_VARARGS) != 0 &&
        (es[1].flags & LK.PL_FA_NONDETERMINISTIC) == 0
    @test (es[1].flags & LK.PL_FA_TRANSPARENT) == 0
    es = [e for e in LK.PL_predicates_from_comp if e.predicate_name == "\$current_break"]
    @test length(es) == 1 && es[1].arity == 2 && es[1].function_ === LK.pl_current_break2_va
    @test (es[1].flags & LK.PL_FA_NONDETERMINISTIC) != 0 &&
        (es[1].flags & LK.PL_FA_VARARGS) != 0
    @test (es[1].flags & LK.PL_FA_TRANSPARENT) == 0
    @test (LK.BRK_NOTSET, LK.BRK_SET, LK.BRK_EXISTS) == (0, 1, 2)
    @test LK.HAS_BREAKPOINTS == 0x0004                                       # pl-incl.h:1142
end

@testset "COMP4 c02: setBreak and clearBreak: the table, the saved instruction, the flag" begin
    gd, ld = _db()
    cl = _ca(gd, ld)
    codes0 = copy(cl.codes)
    @test isempty(gd.comp_breakpoints) && (cl.flags & LK.HAS_BREAKPOINTS) == 0
    # swipl: '$break_at'(Ref, 0, true) then '$current_break'(Ref, O) answers 0 (row b01)
    @test LK.setBreak(gd, ld, cl, 0) == LK.BRK_SET
    @test length(gd.comp_breakpoints) == 1
    bp = gd.comp_breakpoints[1]
    @test bp.clause === cl && bp.offset == 0 && bp.saved_instruction == LK.I_ENTER   # the instruction it would have replaced
    @test (cl.flags & LK.HAS_BREAKPOINTS) != 0                                  # the flag (pl-incl.h:1142) is set
    @test cl.codes == _broken(codes0, 0)                                        # *PC = encode(D_BREAK)
    # a second set at the same offset: BRK_EXISTS, no second entry (swipl: the event `exist`, row b14)
    @test LK.setBreak(gd, ld, cl, 0) == LK.BRK_EXISTS
    @test length(gd.comp_breakpoints) == 1
    # the other breakable instructions of the clause (swipl: i_call 2, i_depart 8, i_exit 10 breakable, row b02)
    @test LK.setBreak(gd, ld, cl, 10) == LK.BRK_SET
    @test LK.setBreak(gd, ld, cl, 8) == LK.BRK_SET
    @test LK.setBreak(gd, ld, cl, 2) == LK.BRK_SET
    @test [(b.offset, b.saved_instruction) for b in gd.comp_breakpoints] ==
        [(0, LK.I_ENTER), (10, LK.I_EXIT), (8, LK.I_DEPART), (2, LK.I_CALL)]
    # an instruction that cannot hold a break: swipl `permission_error(set, break, break(Ref, 1))` (rows b06), BRK_NOTSET, the table unchanged
    @test LK.setBreak(gd, ld, cl, 1) == LK.BRK_NOTSET
    @test _formal(ld) == ["permission_error", "set", "break", "<other>"]
    @test length(gd.comp_breakpoints) == 4
    # clear: the entry goes, the instruction is put back (an identical word), the flag stays (only clearBreakPointsClause resets it)
    @test LK.clearBreak(gd, ld, cl, 8)
    @test [b.offset for b in gd.comp_breakpoints] == [0, 10, 2]
    @test cl.codes == _broken(codes0, 0, 10, 2)                                 # the word at 8 alone is put back
    @test (cl.flags & LK.HAS_BREAKPOINTS) != 0
    @test LK.clearBreak(gd, ld, cl, 0) && LK.clearBreak(gd, ld, cl, 2) &&
        LK.clearBreak(gd, ld, cl, 10)
    @test isempty(gd.comp_breakpoints)
    @test _formal(ld) === nothing
    # clearing a break that is not there: swipl `existence_error(break, break(Ref, 0))` (row b04), false
    @test !LK.clearBreak(gd, ld, cl, 0)
    f = _formal_term(ld)
    @test f !== nothing && _show(LK.child(f, 1)) == "existence_error" &&
        _show(LK.child(f, 2)) == "break"
    culprit = LK.child(f, 3)
    @test _show(LK.child(culprit, 1)) == "break" && lk_value(LK.child(culprit, 3)) == 0
    tref = LK.PL_new_term_ref(ld)
    LK.PL_put_clref(gd, ld, tref, cl)
    @test lk_eq(LK.child(culprit, 2), lk_answer(ld, tref))                     # the reference of THIS clause
    # a break of another clause is not found at the same offset
    other = _cf(gd, ld)
    @test LK.setBreak(gd, ld, cl, 0) == LK.BRK_SET
    @test !LK.clearBreak(gd, ld, other, 0)
    @test _formal(ld) == ["existence_error", "break", "<other>"]
    @test length(gd.comp_breakpoints) == 1
end

@testset "COMP4 c03: the inlined unification gets two break-points (matching_unify_break)" begin
    gd, ld = _db()
    cl = _cu(gd, ld)
    codes0 = copy(cl.codes)
    # swipl: b_unify_var at 1, b_unify_exit at 8 (probe_layout.out)
    @test LK.matching_unify_break(gd, cl, 1, LK.B_UNIFY_VAR) == 8
    @test LK.matching_unify_break(gd, cl, 1, LK.B_UNIFY_FIRSTVAR) == 8
    @test LK.matching_unify_break(gd, cl, 1, LK.I_ENTER) == 0                        # any other instruction: no match
    @test LK.matching_unify_break(gd, cl, 1, LK.B_UNIFY_EXIT) == 0
    # row b09: '$break_at'(Ref, 1, true) gives [1, 8]; clearing 1 clears both
    @test LK.setBreak(gd, ld, cl, 1) == LK.BRK_SET
    @test [(b.offset, b.saved_instruction) for b in gd.comp_breakpoints] ==
        [(1, LK.B_UNIFY_VAR), (8, LK.B_UNIFY_EXIT)]
    @test cl.codes == _broken(codes0, 1, 8)
    @test (cl.flags & LK.HAS_BREAKPOINTS) != 0
    @test LK.setBreak(gd, ld, cl, 1) == LK.BRK_EXISTS                            # row b12
    @test length(gd.comp_breakpoints) == 2
    @test LK.clearBreak(gd, ld, cl, 1)
    @test isempty(gd.comp_breakpoints)
    @test cl.codes == codes0
    # row b11: clearing the END (8) removes it alone, the start stays; clearing 8 again is the existence_error
    @test LK.setBreak(gd, ld, cl, 1) == LK.BRK_SET
    @test LK.clearBreak(gd, ld, cl, 8)
    @test [b.offset for b in gd.comp_breakpoints] == [1]
    @test !LK.clearBreak(gd, ld, cl, 8)
    @test _formal(ld) == ["existence_error", "break", "<other>"]
    @test LK.clearBreak(gd, ld, cl, 1)
    @test isempty(gd.comp_breakpoints)
    # row b10: B_UNIFY_EXIT alone is not breakable (permission_error(set, break, break(Ref, 8))), and neither is an H_FUNCTOR (3)
    @test LK.setBreak(gd, ld, cl, 8) == LK.BRK_NOTSET
    @test _formal(ld) == ["permission_error", "set", "break", "<other>"]
    @test LK.setBreak(gd, ld, cl, 3) == LK.BRK_NOTSET
    @test _formal(ld) == ["permission_error", "set", "break", "<other>"]
    @test isempty(gd.comp_breakpoints)
    # I_ENTER (0) takes one entry
    @test LK.setBreak(gd, ld, cl, 0) == LK.BRK_SET && length(gd.comp_breakpoints) == 1
end

@testset "COMP4 c04: '\$break_at'/3 on the references, the errors" begin
    gd, ld = _db()
    cl = _ca(gd, ld)
    cf = _cf(gd, ld)
    n = length(cl.codes)                                                      # 11
    # row b01: set, then clear: both true
    @test _break_at(gd, ld, cl, 0, Symbol("true")) == LK.FTRUE
    @test _table(gd, [cl]) == [(1, 0)]
    @test _break_at(gd, ld, cl, 0, Symbol("false")) == LK.FTRUE
    @test isempty(gd.comp_breakpoints)
    # row b05: offset == code size is a domain_error(program_counter, 11), the last word (10) is fine
    @test _break_at(gd, ld, cl, n, Symbol("true")) == LK.FFALSE
    f = _formal_term(ld)
    @test f !== nothing && _show(LK.child(f, 1)) == "domain_error" &&
        _show(LK.child(f, 2)) == "program_counter"
    @test lk_value(LK.child(f, 3)) == n
    @test _break_at(gd, ld, cl, 99, Symbol("false")) == LK.FFALSE
    @test _formal(ld) == ["domain_error", "program_counter", "<other>"]
    @test _break_at(gd, ld, cf, 3, Symbol("true")) == LK.FFALSE                         # `cf/1` has 3 words: 3 is out
    @test _formal(ld) == ["domain_error", "program_counter", "<other>"]
    @test _break_at(gd, ld, cl, n - 1, Symbol("true")) == LK.FTRUE
    @test _table(gd, [cl]) == [(1, n - 1)]
    # row b06: not breakable (b_var0 at 1, h_atom at 0): permission_error, false; clearing what was never set: existence_error
    @test _break_at(gd, ld, cl, 1, Symbol("true")) == LK.FFALSE
    @test _formal(ld) == ["permission_error", "set", "break", "<other>"]
    @test _break_at(gd, ld, cf, 0, Symbol("true")) == LK.FFALSE
    @test _formal(ld) == ["permission_error", "set", "break", "<other>"]
    @test _break_at(gd, ld, cf, 0, Symbol("false")) == LK.FFALSE
    @test _formal(ld) == ["existence_error", "break", "<other>"]
    @test length(gd.comp_breakpoints) == 1
    # row b07: the bad flag, the bad offset (the flag is read before the offset)
    t0 = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_clref(gd, ld, t0, cl)
    ctx = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    LK.putSlotValue!(ld, t0 + 1 + 1, lk_gnd(_P, 0))
    LK.putSlotValue!(ld, t0 + 2 + 1, _sym(:maybe))
    @test LK.pl_break_at3_va(ld, t0, 3, ctx) == LK.FFALSE
    @test _formal(ld) == ["type_error", "bool", "maybe"]                         # swipl: type_error(bool, maybe); the bad offsets are rows b07
    # row b08: the reference that is none: type_error(db_reference, 1)
    LK.putSlotValue!(ld, t0 + 1, lk_gnd(_P, 1))
    LK.putSlotValue!(ld, t0 + 1 + 1, lk_gnd(_P, 0))
    @test LK.pl_break_at3_va(ld, t0, 3, ctx) == LK.FFALSE
    @test _formal(ld) == ["type_error", "db_reference", "<other>"]
    @test length(gd.comp_breakpoints) == 1                                    # none of the failures changed the table
end

@testset "COMP4 c05: '\$current_break'/2 enumerates (non-deterministic)" begin
    gd, ld = _db()
    ca = _ca(gd, ld)
    cu = _cu(gd, ld)
    cls = [ca, cu]
    # the empty table: fails (swipl: row b03, `no`)
    @test _cur_all(gd, ld, cls) == Tuple{Int, Int}[]
    # row b13: ca at 0, cu at 1 (and its end 8): the answers are those three. The ORDER is the kernel's insertion order, pinned here as the
    # kernel's answer; swipl's is its hash table's (rows b13 and the others sort), so the order is not a difference to be fixed.
    @test LK.setBreak(gd, ld, ca, 0) == LK.BRK_SET
    @test LK.setBreak(gd, ld, cu, 1) == LK.BRK_SET
    all3 = _cur_all(gd, ld, cls)
    @test all3 == [(1, 0), (2, 1), (2, 8)]                                       # every entry once: the resume index is neither one off nor lost
    @test _cur_all(gd, ld, cls; bound=ca) == [(1, 0)]                            # the clause given: its entries only
    @test _cur_all(gd, ld, cls; bound=cu) == [(2, 1), (2, 8)]
    @test length(_cur_all(gd, ld, cls; limit=2)) == 2                          # a limit cuts the walk, the answer count is the table's
    # the clearing is seen by the next walk
    @test LK.clearBreak(gd, ld, cu, 1)
    @test _cur_all(gd, ld, cls) == [(1, 0)]
    # FRG_CUTTED: succeed at once (C: freeTableEnum, succeed)
    t0 = LK.PL_new_term_refs(ld, 2)
    cut = LK.foreign_context{_P}(LK.FRG_CUTTED, UInt(0), nothing)
    @test LK.pl_current_break2_va(ld, t0, 2, cut) == LK.FTRUE
    # one entry: its answer is a retry with the next index
    t0 = LK.PL_new_term_refs(ld, 2)
    fc = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.pl_current_break2_va(ld, t0, 2, fc) == LK.PL_retry(2)             # C: PL_retry after EVERY answer, the last one too (ForeignRedoPtr)
end

@testset "COMP4 c06: clearBreakPointsClause" begin
    gd, ld = _db()
    ca = _ca(gd, ld)
    cu = _cu(gd, ld)
    # a clause with no flag: nothing happens, 0 (the table is not even read)
    @test LK.clearBreakPointsClause(gd, ld, ca) == 0
    @test LK.setBreak(gd, ld, ca, 0) == LK.BRK_SET
    @test LK.setBreak(gd, ld, cu, 1) == LK.BRK_SET
    @test LK.setBreak(gd, ld, cu, 0) == LK.BRK_SET
    @test length(gd.comp_breakpoints) == 4 && (cu.flags & LK.HAS_BREAKPOINTS) != 0
    # `cu`'s entries go (the pair too), `ca`'s stay, the flag of `cu` is reset and the call succeeds (-1 would be a listener that raised)
    @test LK.clearBreakPointsClause(gd, ld, cu) >= 0
    @test _table(gd, [ca, cu]) == [(1, 0)]
    @test (cu.flags & LK.HAS_BREAKPOINTS) == 0
    @test (ca.flags & LK.HAS_BREAKPOINTS) != 0
    @test _formal(ld) === nothing
    # the second call finds no flag: 0; a clause without a flag is left alone even when the table is not empty
    @test LK.clearBreakPointsClause(gd, ld, cu) == 0
    @test length(gd.comp_breakpoints) == 1
    @test LK.clearBreakPointsClause(gd, ld, ca) >= 0
    @test isempty(gd.comp_breakpoints) && (ca.flags & LK.HAS_BREAKPOINTS) == 0
    @test LK.clearBreakPointsClause(gd, ld, ca) == 0
end

@testset "COMP4 c07: replacedBreak, free_break_symbol, cleanupBreakPoints" begin
    gd, ld = _db()
    cl = _ca(gd, ld)
    cu = _cu(gd, ld)
    codes0 = copy(cl.codes)
    @test LK.setBreak(gd, ld, cl, 2) == LK.BRK_SET
    @test LK.setBreak(gd, ld, cu, 1) == LK.BRK_SET
    # the instruction at a break-point is the one it replaced
    @test LK.replacedBreak(gd, LK.Code(cl, 3)) == LK.I_CALL ==
        LK.replacedBreakUnlocked(gd, LK.Code(cl, 3))
    @test LK.replacedBreak(gd, LK.Code(cu, 2)) == LK.B_UNIFY_VAR
    @test LK.replacedBreak(gd, LK.Code(cu, 9)) == LK.B_UNIFY_EXIT                 # the second break of the pair
    # a position without a break-point: the instruction itself; the same offset in ANOTHER clause is not the break
    @test LK.replacedBreak(gd, LK.Code(cl, 1)) == LK.I_ENTER
    @test LK.replacedBreak(gd, LK.Code(cu, 4)) == LK.H_FUNCTOR
    @test LK.replacedBreakUnlocked(gd, LK.Code(cu, 4)) == LK.H_FUNCTOR
    # the same position as `cl`'s break (offset 2) in a clause that has none there: its own instruction, not `cl`'s saved I_CALL
    cf = _cf(gd, ld)
    @test LK.decode(LK.Code(cf, 3)) == LK.I_EXITFACT
    @test LK.replacedBreak(gd, LK.Code(cf, 3)) == LK.I_EXITFACT ==
        LK.replacedBreakUnlocked(gd, LK.Code(cf, 3))
    # pl-comp.c:9115: a D_BREAK no break-point is recorded for
    was, old, r = cf.codes[3], LK.GLOBAL_LD(), Ref(LK.code(0))
    cf.codes[3] = LK.D_BREAK
    LK.TLD_set_LD(ld)
    @test system_text(() -> (r[] = LK.replacedBreakUnlocked(gd, LK.Code(cf, 3))), ld) ==
        "system error: No saved instruction for break at 3"
    LK.TLD_set_LD(old)
    @test r[] == typemax(LK.code)
    # pl-comp.c:6179, :6956: an instruction no head and no body holds; the decompiler answers false
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, 2)
    done = Ref(true)
    undef = Int(LK.S_UNDEF)
    cf.codes[3] = LK.S_UNDEF
    @test system_text(() -> (done[] = LK.decompile!(ld, cf, t, t + 1)), ld) ==
        "system error: Illegal instruction in clause head: $undef = $undef"
    @test !done[]
    cf.codes[3] = was
    done[] = true
    was = cl.codes[3]
    cl.codes[3] = LK.S_UNDEF
    t2 = LK.PL_new_term_refs(ld, 2)                          # the refused head left `t` as comp4_cf(_) and `t + 1` as true
    @test system_text(() -> (done[] = LK.decompile!(ld, cl, t2, t2 + 1)), ld) ==
        "system error: Decompiler: unknown instruction in clause body: S_UNDEF"
    @test !done[]
    cl.codes[3] = was
    LK.PL_discard_foreign_frame(ld, fid)
    # free_break_symbol puts the saved instruction back at the offset
    bp = gd.comp_breakpoints[1]
    cl.codes[3] = LK.I_EXIT
    @test LK.free_break_symbol(bp) === nothing
    @test cl.codes[3] == LK.I_CALL
    @test cl.codes == codes0
    # cleanupBreakPoints: every saved instruction back, the table empty, twice is fine
    cl.codes[3] = LK.I_EXIT
    @test LK.cleanupBreakPoints(gd) === nothing
    @test isempty(gd.comp_breakpoints)
    @test cl.codes == codes0
    @test LK.cleanupBreakPoints(gd) === nothing
    @test isempty(gd.comp_breakpoints)
end

# ORIGINAL: the row makes the table entry and writes the word by hand, as `setBreak` does (pl-comp.c:9024 `*PC = encode(D_BREAK)`), so
# that it covers instructions `setBreak` refuses too.
# Every breakable instruction of three clauses is replaced in turn, and each reader must answer what it answered before.
@testset "COMP4 c09: the readers of clause code see through a D_BREAK (fetchop, stepPC)" begin
    gd, ld = _db()
    BP = eltype(gd.comp_breakpoints)
    planted = 0
    for cl in (_ca(gd, ld), _cu(gd, ld), _cf(gd, ld))
        codes0 = copy(cl.codes)
        n = length(codes0)
        starts = [off + 1 for (off, _) in _layout(gd, cl)]
        atoms() = (
            out=Any[];
            LK.forAtomsInCodes(w -> (push!(out, w); true), gd, LK.Code(cl, 1), n);
            out
        )
        prevs() = [LK.prevPC(gd, cl, LK.Code(cl, s)) for s in starts]
        prevpos() = [p === nothing ? 0 : p.pc for p in prevs()]
        atoms0, prev0 = atoms(), prevpos()
        @test prev0 == [0; starts[1:(end - 1)]]
        module0 = LK.clauseBodyContext(gd, cl)
        exit0 = [LK.is_last_call(gd, LK.Code(cl, s)) for s in starts]
        for (k, s) in enumerate(starts)
            empty!(gd.comp_breakpoints)
            push!(gd.comp_breakpoints, BP(cl, s - 1, codes0[s]))
            cl.codes[s] = LK.D_BREAK
            planted += 1
            PC = LK.Code(cl, s)
            @test LK.decode(PC) == LK.D_BREAK
            @test LK.fetchop(gd, PC) == codes0[s] == LK.fetchop_unlocked(gd, PC)
            @test LK.replacedBreak(gd, PC) == codes0[s]
            next = k < length(starts) ? starts[k + 1] : n + 1
            @test LK.stepPC(gd, PC).pc == next == LK.stepPC_unlocked(gd, PC).pc
            @test atoms() == atoms0
            @test prevpos() == prev0
            @test LK.clauseBodyContext(gd, cl) == module0
            @test [LK.is_last_call(gd, LK.Code(cl, q)) for q in starts] == exit0
            LK.cleanupBreakPoints(gd)
            @test cl.codes == codes0
        end
    end
    @test planted >= 8
    # the entry of ANOTHER clause at the same offset is not the one of this clause
    ca, cf = _ca(gd, ld), _cf(gd, ld)
    push!(gd.comp_breakpoints, BP(ca, 2, LK.I_CALL), BP(cf, 2, LK.I_EXITFACT))
    cf.codes[3] = LK.D_BREAK
    @test LK.fetchop(gd, LK.Code(cf, 3)) == LK.I_EXITFACT
    # a D_BREAK without an entry: sysError
    empty!(gd.comp_breakpoints)
    old = LK.GLOBAL_LD()
    LK.TLD_set_LD(ld)
    for f in (LK.fetchop, LK.fetchop_unlocked)
        r = Ref(LK.code(0))
        @test system_text(() -> (r[] = f(gd, LK.Code(cf, 3))), ld) ==
            "system error: No saved instruction for break at 3"
        @test r[] == typemax(LK.code)
    end
    LK.TLD_set_LD(old)
    cf.codes[3] = LK.I_EXITFACT
end

@testset "COMP4 c11: skipArgs, argKey, arg1Key, vm_list, skipWrapperPrefix and supervisorLength see through a D_BREAK" begin
    gd, ld = _db()
    BP = eltype(gd.comp_breakpoints)
    # swipl's vm_list(ch/5): 0 h_atom(a)  2 h_functor(f/1)  4 h_atom(b)  6 h_pop  7 h_void_n(2)  9 h_smallint(7)  11 i_exitfact
    ch = _clause(
        gd, ld, _c(:comp4_ch, _sym(:a), _c(:f, _sym(:b)), _v(), _v(), lk_gnd(_P, 7))
    )
    @test _layout(gd, ch) == [
        (0, "H_ATOM"), (2, "H_FUNCTOR"), (4, "H_ATOM"), (6, "H_POP"), (7, "H_VOID_N"),
        (9, "H_SMALLINT"), (11, "I_EXITFACT")
    ]
    function listing(cl)
        io = IOBuffer()
        LK.vm_list(gd, io, LK.Code(cl, 1), nothing)
        return String(take!(io))
    end
    function skip(cl, n)
        PC, in_hvoid = LK.skipArgs(gd, LK.Code(cl, 1), n, 0)
        return (PC.pc, in_hvoid)
    end
    skips(cl, ns) = [skip(cl, n) for n in ns]
    akeys(cl, ns) = [LK.argKey(gd, LK.Code(cl, 1), n) for n in ns]
    # the answers without a break-point: position (1-based) and voids left; the fourth argument is inside the H_VOID_N
    @test skips(ch, 1:5) == [(3, 0), (8, 0), (8, 1), (10, 0), (12, 0)]
    keys0 = akeys(ch, 0:4)
    @test keys0[1] != 0 && keys0[2] != 0 && keys0[5] != 0 && allunique(keys0[[1, 2, 5]])
    @test keys0[3] == 0 && keys0[4] == 0
    @test LK.arg1Key(gd, LK.Code(ch, 1)) == (true, keys0[1])
    @test LK.arg1Key(gd, LK.Code(ch, 3)) == (true, keys0[2])
    @test LK.arg1Key(gd, LK.Code(ch, 8)) == (false, LK.word(0))
    @test listing(ch) ==
        "0   h_atom\n2   h_functor\n4   h_atom\n6   h_pop\n7   h_void_n\n9   h_smallint\n11  i_exitfact\n"
    for cl in (ch, _ca(gd, ld), _cu(gd, ld))
        nskip = cl === ch ? (1:5) : (1:0)
        codes0 = copy(cl.codes)
        starts = [off + 1 for (off, _) in _layout(gd, cl)]
        skips0, akeys0, list0 = skips(cl, nskip), akeys(cl, nskip .- 1), listing(cl)
        first0 = LK.arg1Key(gd, LK.Code(cl, 1))
        second0 = cl === ch ? LK.arg1Key(gd, LK.Code(cl, 3)) : first0
        for s in starts
            empty!(gd.comp_breakpoints)
            push!(gd.comp_breakpoints, BP(cl, s - 1, codes0[s]))
            cl.codes[s] = LK.D_BREAK
            @test skips(cl, nskip) == skips0
            @test akeys(cl, nskip .- 1) == akeys0
            @test LK.arg1Key(gd, LK.Code(cl, 1)) == first0
            cl === ch && @test LK.arg1Key(gd, LK.Code(cl, 3)) == second0
            @test listing(cl) == list0
            cl.codes[s] = codes0[s]
        end
        empty!(gd.comp_breakpoints)
        @test cl.codes == codes0
    end
    # skipWrapperPrefix: a vector a clause owns (the break table finds an entry by its clause's vector) holding a prefix
    cf = _cf(gd, ld)
    prefix = LK.code[LK.S_LMQUAL, 7, LK.S_SSU_DET, LK.S_DET, LK.S_CALLWRAPPER, 1, 0, 0]
    cf.codes = copy(prefix)
    @test LK.skipWrapperPrefix(gd, cf.codes) == 5 == LK.skipWrapperPrefix(nothing, cf.codes)
    for s in (1, 3, 4, 5)
        empty!(gd.comp_breakpoints)
        push!(gd.comp_breakpoints, BP(cf, s - 1, prefix[s]))
        cf.codes[s] = LK.D_BREAK
        @test LK.skipWrapperPrefix(gd, cf.codes) == 5
        @test LK.skipWrapperPrefix(gd, cf.codes, 3) == 5
        @test LK.skipWrapperPrefix(nothing, cf.codes) == s       # without a database the word is read plain
        cf.codes[s] = prefix[s]
    end
    # supervisorLength: the step over the first instruction of a shared supervisor, [S_STATIC, I_EXIT]
    cd = cf.predicate.code_data
    cf.codes = cd.staticp
    @test LK.supervisorLength(gd, cd, cd.staticp) == 2
    saved = cd.staticp[1]
    empty!(gd.comp_breakpoints)
    push!(gd.comp_breakpoints, BP(cf, 0, saved))
    cd.staticp[1] = LK.D_BREAK
    @test LK.supervisorLength(gd, cd, cd.staticp) == 2
    cd.staticp[1] = saved
    empty!(gd.comp_breakpoints)
end

_cp_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
"A term as the driver's `enc/1` writes it: `V<i>` by first occurrence, atoms and functors by their codes."
function _cp_enc(t::_P, seen::Vector{UInt64}=UInt64[])::String
    k = LK.kind(t)
    if k === LK.VAR
        i = findfirst(==(LK.var_key(t)), seen)
        if i === nothing
            push!(seen, LK.var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === LK.SYM
        return LK.is_nil(t) ? "nil" : "a" * _cp_codes(LK.sym_text(t))
    elseif k === LK.GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _cp_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = LK.child(t, 1)
    return (LK.is_nil(h) ? "c[]" : "c" * _cp_codes(LK.sym_text(h))) *
           "/$(LK.nchildren(t) - 1)(" *
           join([_cp_enc(LK.child(t, i), seen) for i in 2:LK.nchildren(t)], ",") * ")"
end

# the driver of evidence/COMP4/driver.pl (test_event_swipl.jl's): the swipl side writes `enc/1` lines
const _CP_DRIVER = raw"""
enc(T) :- enc(T, [], _).
enc(V, S0, S) :- var(V), !, ( vidx(S0, V, 0, I) -> S = S0 ; length(S0, I), append(S0, [V], S) ), format("V~w", [I]).
enc(T, S, S) :- T == [], !, write(nil).
enc(T, S, S) :- atom(T), !, atom_codes(T, Cs), format("a~w", [Cs]).
enc(T, S, S) :- string(T), !, string_codes(T, Cs), format("s~w", [Cs]).
enc(T, S, S) :- integer(T), !, format("i~w", [T]).
enc(T, S, S) :- rational(T, N, D), !, format("q~wr~w", [N, D]).
enc(T, S, S) :- float(T), !, format("f~w", [T]).
enc(T, S0, S) :- compound_name_arity(T, N, A),
    ( N == [] -> write('c[]') ; atom_codes(N, Cs), format("c~w", [Cs]) ),
    format("/~w(", [A]), encargs(1, A, T, S0, S), write(')').
encargs(I, A, _, S, S) :- I > A, !.
encargs(I, A, T, S0, S) :- arg(I, T, X), enc(X, S0, S1), ( I < A -> write(',') ; true ),
    I1 is I+1, encargs(I1, A, T, S1, S).
vidx([X|_], V, I, I) :- X == V, !.
vidx([_|Xs], V, I0, I) :- I1 is I0+1, vidx(Xs, V, I1, I).
fz_pred(N) :-
    format("~w", [N]), functor(G, N, 1),
    catch(findnsols(50, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
"""

# the program of evidence/COMP4/program.pl: three dynamic predicates whose clauses the rows break at, the listener, the helpers
const _CP_PROGRAM = raw"""
:- dynamic ca/1, cu/1, cf/1, cr/1, bk_log/1.
cb(_).
cc.
ca(X) :- cb(X), cc.
cu(X) :- X = f(Y), cb(Y).
cf(a).
bk_cb(Act, _Ref, Off) :- assertz(bk_log(Act-Off)).
bk_get(L) :- findall(X, bk_log(X), L).
bk_cur(Ref, Os) :- findall(O, '$current_break'(Ref, O), L), msort(L, Os).
bk_all(N) :- findall(x, '$current_break'(_, _), L), length(L, N).
bk_one(H, Ref) :- clause(H, _, Ref).
bk_err(Ref, existence_error(T, break(R0, O)), existence_error(T, break(S, O))) :- !, bk_same(Ref, R0, S).
bk_err(Ref, permission_error(A, T, break(R0, O)), permission_error(A, T, break(S, O))) :- !, bk_same(Ref, R0, S).
bk_err(_, E, E).
bk_same(Ref, R0, S) :- ( Ref == R0 -> S = same ; S = other ).
bk_try(Ref, G, R) :-
    catch(( G -> R = true ; R = false ), error(E, _), ( bk_err(Ref, E, N), R = raised(N) )).
bk_clear :-
    prolog_unlisten(break, bk_cb),
    findall(R-O, '$current_break'(R, O), L),
    forall(member(R-O, L), catch('$break_at'(R, O, false), _, true)),
    retractall(bk_log(_)),
    retractall(cr(_)).
"""

# the cases (evidence/COMP4/cases.tsv): `t_<id>(R)` runs the goal, an `error(Formal, _)` becomes `raised(Formal)`
const _CP_CASES = [
    (
        "b01",
        raw"bk_clear, bk_one(ca(_), Ref), '$break_at'(Ref, 0, true), bk_cur(Ref, L1), '$break_at'(Ref, 0, false), bk_cur(Ref, L2), R = L1-L2"
    ),
    (
        "b02",
        raw"bk_clear, bk_one(ca(_), Ref), '$break_at'(Ref, 10, true), '$break_at'(Ref, 0, true), '$break_at'(Ref, 8, true), bk_cur(Ref, L1), '$break_at'(Ref, 8, false), bk_cur(Ref, L2), R = L1-L2"
    ),
    (
        "b03",
        raw"bk_clear, ( '$current_break'(_, _) -> R = yes ; R = no )"
    ),
    (
        "b04",
        raw"bk_clear, bk_one(ca(_), Ref), bk_try(Ref, '$break_at'(Ref, 0, false), R)"
    ),
    (
        "b05",
        raw"bk_clear, bk_one(ca(_), Ref), bk_one(cf(_), Rf), bk_try(Ref, '$break_at'(Ref, 11, true), R1), bk_try(Ref, '$break_at'(Ref, 99, false), R2), bk_try(Rf, '$break_at'(Rf, 3, true), R3), bk_try(Ref, '$break_at'(Ref, 10, true), R4), R = [R1, R2, R3, R4]"
    ),
    (
        "b06",
        raw"bk_clear, bk_one(ca(_), Ref), bk_one(cf(_), Rf), bk_try(Ref, '$break_at'(Ref, 1, true), R1), bk_try(Rf, '$break_at'(Rf, 0, true), R2), bk_try(Rf, '$break_at'(Rf, 0, false), R3), bk_all(N), R = [R1, R2, R3, N]"
    ),
    (
        "b07",
        raw"bk_clear, bk_one(ca(_), Ref), bk_try(Ref, '$break_at'(Ref, -1, true), R1), bk_try(Ref, '$break_at'(Ref, foo, true), R2), bk_try(Ref, '$break_at'(Ref, _, true), R3), bk_try(Ref, '$break_at'(Ref, 0, maybe), R4), bk_try(Ref, '$break_at'(Ref, 0, _), R5), bk_try(Ref, '$break_at'(Ref, foo, maybe), R6), R = [R1, R2, R3, R4, R5, R6]"
    ),
    (
        "b08",
        raw"bk_clear, bk_try(_, '$break_at'(foo, 0, true), R1), bk_try(_, '$break_at'(1, 0, true), R2), bk_try(_, '$break_at'(_, 0, true), R3), R = [R1, R2, R3]"
    ),
    (
        "b09",
        raw"bk_clear, bk_one(cu(_), Ref), '$break_at'(Ref, 1, true), bk_cur(Ref, L1), '$break_at'(Ref, 1, false), bk_cur(Ref, L2), R = L1-L2"
    ),
    (
        "b10",
        raw"bk_clear, bk_one(cu(_), Ref), bk_try(Ref, '$break_at'(Ref, 8, true), R1), bk_try(Ref, '$break_at'(Ref, 3, true), R2), bk_all(N), R = [R1, R2, N]"
    ),
    (
        "b11",
        raw"bk_clear, bk_one(cu(_), Ref), '$break_at'(Ref, 1, true), '$break_at'(Ref, 8, false), bk_cur(Ref, L1), bk_try(Ref, '$break_at'(Ref, 8, false), R1), '$break_at'(Ref, 1, false), bk_cur(Ref, L2), R = L1-R1-L2"
    ),
    (
        "b12",
        raw"bk_clear, bk_one(cu(_), Ref), '$break_at'(Ref, 1, true), bk_try(Ref, '$break_at'(Ref, 1, true), R1), bk_cur(Ref, L1), R = R1-L1"
    ),
    (
        "b13",
        raw"bk_clear, bk_one(ca(_), Ra), bk_one(cu(_), Ru), '$break_at'(Ra, 0, true), '$break_at'(Ru, 1, true), bk_cur(Ra, L1), bk_cur(Ru, L2), bk_all(N), findall(x, '$current_break'(_, 0), L3), R = [L1, L2, N, L3]"
    ),
    (
        "b14",
        raw"bk_clear, bk_one(ca(_), Ref), prolog_listen(break, bk_cb), '$break_at'(Ref, 0, true), '$break_at'(Ref, 0, true), '$break_at'(Ref, 0, false), bk_get(L), bk_cur(Ref, Os), R = L-Os"
    ),
    (
        "b15",
        raw"bk_clear, bk_one(cu(_), Ref), prolog_listen(break, bk_cb), '$break_at'(Ref, 1, true), bk_try(Ref, '$break_at'(Ref, 3, true), R1), '$break_at'(Ref, 1, false), bk_try(Ref, '$break_at'(Ref, 1, false), R2), bk_try(Ref, '$break_at'(Ref, 99, true), R3), bk_get(L), R = L-R1-R2-R3"
    ),
    (
        "b16",
        raw"bk_clear, assertz((cr(X) :- cb(X))), bk_one(cr(_), Ref), prolog_listen(break, bk_cb), '$break_at'(Ref, 0, true), retract((cr(_) :- cb(_))), bk_get(L), R = L"
    ),
    (
        "b17",
        raw"bk_clear, bk_one(ca(_), Ref), prolog_listen(break, bk_cb), '$break_at'(Ref, 0, true), prolog_unlisten(break, bk_cb), '$break_at'(Ref, 0, false), '$break_at'(Ref, 2, true), bk_get(L), bk_cur(Ref, Os), R = L-Os"
    ),
    (
        "b18",
        raw"bk_clear, bk_one(ca(_), Rca), assertz((cr(X) :- cb(X), cc)), bk_one(cr(_), Ref), prolog_listen(break, bk_cb), '$break_at'(Rca, 0, true), '$break_at'(Ref, 0, true), '$break_at'(Ref, 10, true), erase(Ref), bk_get(L0), msort(L0, L), bk_all(N), R = L-N"
    ),
    (
        "b19",
        raw"bk_clear, assertz(cr(1)), ( retract(cr(1)) -> R = true ; R = false )"
    )
]

# swipl 10.1.20's line per case (one process per case, evidence/COMP4/probe_<id>.out), after `ok`
const _CP_SWIPL = [
    "ok",
    "t_b01 c[116,95,98,48,49]/1(c[45]/2(c[91,124,93]/2(i0,nil),nil))",
    "t_b02 c[116,95,98,48,50]/1(c[45]/2(c[91,124,93]/2(i0,c[91,124,93]/2(i8,c[91,124,93]/2(i10,nil))),c[91,124,93]/2(i0,c[91,124,93]/2(i10,nil))))",
    "t_b03 c[116,95,98,48,51]/1(a[110,111])",
    "t_b04 c[116,95,98,48,52]/1(c[114,97,105,115,101,100]/1(c[101,120,105,115,116,101,110,99,101,95,101,114,114,111,114]/2(a[98,114,101,97,107],c[98,114,101,97,107]/2(a[115,97,109,101],i0))))",
    "t_b05 c[116,95,98,48,53]/1(c[91,124,93]/2(c[114,97,105,115,101,100]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[112,114,111,103,114,97,109,95,99,111,117,110,116,101,114],i11)),c[91,124,93]/2(c[114,97,105,115,101,100]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[112,114,111,103,114,97,109,95,99,111,117,110,116,101,114],i99)),c[91,124,93]/2(c[114,97,105,115,101,100]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[112,114,111,103,114,97,109,95,99,111,117,110,116,101,114],i3)),c[91,124,93]/2(a[116,114,117,101],nil)))))",
    "t_b06 c[116,95,98,48,54]/1(c[91,124,93]/2(c[114,97,105,115,101,100]/1(c[112,101,114,109,105,115,115,105,111,110,95,101,114,114,111,114]/3(a[115,101,116],a[98,114,101,97,107],c[98,114,101,97,107]/2(a[115,97,109,101],i1))),c[91,124,93]/2(c[114,97,105,115,101,100]/1(c[112,101,114,109,105,115,115,105,111,110,95,101,114,114,111,114]/3(a[115,101,116],a[98,114,101,97,107],c[98,114,101,97,107]/2(a[115,97,109,101],i0))),c[91,124,93]/2(c[114,97,105,115,101,100]/1(c[101,120,105,115,116,101,110,99,101,95,101,114,114,111,114]/2(a[98,114,101,97,107],c[98,114,101,97,107]/2(a[115,97,109,101],i0))),c[91,124,93]/2(i0,nil)))))",
    "t_b07 c[116,95,98,48,55]/1(c[91,124,93]/2(c[114,97,105,115,101,100]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[110,111,116,95,108,101,115,115,95,116,104,97,110,95,122,101,114,111],i-1)),c[91,124,93]/2(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[105,110,116,101,103,101,114],a[102,111,111])),c[91,124,93]/2(c[114,97,105,115,101,100]/1(a[105,110,115,116,97,110,116,105,97,116,105,111,110,95,101,114,114,111,114]),c[91,124,93]/2(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[98,111,111,108],a[109,97,121,98,101])),c[91,124,93]/2(c[114,97,105,115,101,100]/1(a[105,110,115,116,97,110,116,105,97,116,105,111,110,95,101,114,114,111,114]),c[91,124,93]/2(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[98,111,111,108],a[109,97,121,98,101])),nil)))))))",
    "t_b08 c[116,95,98,48,56]/1(c[91,124,93]/2(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[100,98,95,114,101,102,101,114,101,110,99,101],a[102,111,111])),c[91,124,93]/2(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[100,98,95,114,101,102,101,114,101,110,99,101],i1)),c[91,124,93]/2(c[114,97,105,115,101,100]/1(a[105,110,115,116,97,110,116,105,97,116,105,111,110,95,101,114,114,111,114]),nil))))",
    "t_b09 c[116,95,98,48,57]/1(c[45]/2(c[91,124,93]/2(i1,c[91,124,93]/2(i8,nil)),nil))",
    "t_b10 c[116,95,98,49,48]/1(c[91,124,93]/2(c[114,97,105,115,101,100]/1(c[112,101,114,109,105,115,115,105,111,110,95,101,114,114,111,114]/3(a[115,101,116],a[98,114,101,97,107],c[98,114,101,97,107]/2(a[115,97,109,101],i8))),c[91,124,93]/2(c[114,97,105,115,101,100]/1(c[112,101,114,109,105,115,115,105,111,110,95,101,114,114,111,114]/3(a[115,101,116],a[98,114,101,97,107],c[98,114,101,97,107]/2(a[115,97,109,101],i3))),c[91,124,93]/2(i0,nil))))",
    "t_b11 c[116,95,98,49,49]/1(c[45]/2(c[45]/2(c[91,124,93]/2(i1,nil),c[114,97,105,115,101,100]/1(c[101,120,105,115,116,101,110,99,101,95,101,114,114,111,114]/2(a[98,114,101,97,107],c[98,114,101,97,107]/2(a[115,97,109,101],i8)))),nil))",
    "t_b12 c[116,95,98,49,50]/1(c[45]/2(a[116,114,117,101],c[91,124,93]/2(i1,c[91,124,93]/2(i8,nil))))",
    "t_b13 c[116,95,98,49,51]/1(c[91,124,93]/2(c[91,124,93]/2(i0,nil),c[91,124,93]/2(c[91,124,93]/2(i1,c[91,124,93]/2(i8,nil)),c[91,124,93]/2(i3,c[91,124,93]/2(c[91,124,93]/2(a[120],nil),nil)))))",
    "t_b14 c[116,95,98,49,52]/1(c[45]/2(c[91,124,93]/2(c[45]/2(a[116,114,117,101],i0),c[91,124,93]/2(c[45]/2(a[101,120,105,115,116],i0),c[91,124,93]/2(c[45]/2(a[102,97,108,115,101],i0),nil))),nil))",
    "t_b15 c[116,95,98,49,53]/1(c[45]/2(c[45]/2(c[45]/2(c[91,124,93]/2(c[45]/2(a[116,114,117,101],i1),c[91,124,93]/2(c[45]/2(a[102,97,108,115,101],i1),nil)),c[114,97,105,115,101,100]/1(c[112,101,114,109,105,115,115,105,111,110,95,101,114,114,111,114]/3(a[115,101,116],a[98,114,101,97,107],c[98,114,101,97,107]/2(a[115,97,109,101],i3)))),c[114,97,105,115,101,100]/1(c[101,120,105,115,116,101,110,99,101,95,101,114,114,111,114]/2(a[98,114,101,97,107],c[98,114,101,97,107]/2(a[115,97,109,101],i1)))),c[114,97,105,115,101,100]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[112,114,111,103,114,97,109,95,99,111,117,110,116,101,114],i99))))",
    "t_b16 c[116,95,98,49,54]/1(c[91,124,93]/2(c[45]/2(a[116,114,117,101],i0),c[91,124,93]/2(c[45]/2(a[114,101,116,114,97,99,116],i0),nil)))",
    "t_b17 c[116,95,98,49,55]/1(c[45]/2(c[91,124,93]/2(c[45]/2(a[116,114,117,101],i0),nil),c[91,124,93]/2(i2,nil)))",
    "t_b18 c[116,95,98,49,56]/1(c[45]/2(c[91,124,93]/2(c[45]/2(a[114,101,116,114,97,99,116],i0),c[91,124,93]/2(c[45]/2(a[114,101,116,114,97,99,116],i10),c[91,124,93]/2(c[45]/2(a[116,114,117,101],i0),c[91,124,93]/2(c[45]/2(a[116,114,117,101],i0),c[91,124,93]/2(c[45]/2(a[116,114,117,101],i10),nil))))),i1))",
    "t_b19 c[116,95,98,49,57]/1(a[116,114,117,101])"
]

# the kernel's lines: swipl's, except where a KNOWN DIFFERENCE is pinned (`_CP_DIVERGES`); none since BRK1 wired retract_clause! to
# clearBreakPointsClause (b16: `[true-0, retract-0]`, b18: a retracted clause's two break-points raise `retract`, the other clause's stays)
const _CP_KERNEL = copy(_CP_SWIPL)
const _CP_DIVERGES = String[]

function _cp_file()::Tuple{String, Vector{String}}
    names = ["t_$(id)" for (id, _) in _CP_CASES]
    text =
        _CP_PROGRAM * join([
            "t_$(id)(R) :- catch(($g), error(SsuE, _), R = raised(SsuE)).\n" for
            (id, g) in _CP_CASES
        ])
    f = joinpath(mktempdir(), "break.pl")
    write(f, text)
    return f, names
end

function _cp_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _CP_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(
            pipeline(addenv(`swipl -q $f`, "LC_ALL" => "C"); stdin=devnull, stderr=devnull),
            String
        )
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

"A fresh kernel with the file consulted: `(gd, ld, first line of the driver's output)`."
function _cp_load(path::String)
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    return gd, ld, (st === :ok ? "ok" : "exc " * _cp_enc(ball::_P))
end

"The driver's line for `pred/1` (every answer, at most 50)."
function _cp_ask(gd, ld, pred::String)::String
    proc = LK.isCurrentProcedure(LK.sym_key(_sym(Symbol(pred))), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "$pred undefined"
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, LK.mk_var(_P, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    n = 0
    while (n += 1) <= 50
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            push!(
                sols,
                _cp_enc(
                    LK.mk_expr(_P, _P[_sym(Symbol(pred)), lk_answers(ld, (a:a)...)...])
                )
            )
            rc == LK.PL_S_LAST && break
        elseif rc == LK.PL_S_EXCEPTION
            push!(sols, "exception")
            break
        else
            break
        end
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return pred * join(" " .* sols)
end

@testset "COMP4 c08: '\$break_at'/3, '\$current_break'/2 and the break events as swipl's (rows b01-b19)" begin
    f, names = _cp_file()
    gd, ld, st = _cp_load(f)
    kl = [st; [_cp_ask(gd, ld, n) for n in names]]
    @test length(kl) == length(_CP_KERNEL)
    for (k, p) in zip(kl, _CP_KERNEL)
        k == p || println(stderr, "  ours  ", k, "\n  pinned ", p)
        @test k == p
    end
end

@testset "COMP4 c09: the rows are not vacuous, the known differences are exactly the listed" begin
    @test _CP_SWIPL[1] == "ok"
    @test length(_CP_SWIPL) == length(_CP_CASES) + 1 == length(_CP_KERNEL)
    differ = String[]
    for (id, _) in _CP_CASES
        s = only(filter(l -> startswith(l, "t_$id "), _CP_SWIPL))
        k = only(filter(l -> startswith(l, "t_$id "), _CP_KERNEL))
        s == k || push!(differ, id)
    end
    @test differ == _CP_DIVERGES                    # a difference cannot be silent
    nonempty(id) = !endswith(only(filter(l -> startswith(l, "t_$id "), _CP_SWIPL)), "(nil)")
    @test nonempty("b01") && nonempty("b09") && nonempty("b13")          # a break was enumerated
    @test nonempty("b14") && nonempty("b15") && nonempty("b16") && nonempty("b17") &&
        nonempty("b18")   # events were delivered
    # the event rows: set `true`, again `exist`, clear `false` (c[...] is the atom's codes: t=116 e=101 f=102 x=120)
    b14 = only(filter(l -> startswith(l, "t_b14 "), _CP_SWIPL))
    @test occursin("a[116,114,117,101],i0", b14) &&
        occursin("a[101,120,105,115,116],i0", b14) &&
        occursin("a[102,97,108,115,101],i0", b14)
    @test count(l -> occursin("c[114,97,105,115,101,100]/1", l), _CP_SWIPL) >= 8      # errors were raised
    # the event of b16 and b18 (`retract`: r=114 e=101 t=116 a=97 c=99): swipl's lines carry it, and so do the kernel's
    @test occursin(
        "a[114,101,116,114,97,99,116]",
        only(filter(l -> startswith(l, "t_b16 "), _CP_SWIPL))
    )
    @test occursin(
        "a[114,101,116,114,97,99,116]",
        only(filter(l -> startswith(l, "t_b16 "), _CP_KERNEL))
    )
    b18 = only(filter(l -> startswith(l, "t_b18 "), _CP_SWIPL))
    @test only(filter(l -> startswith(l, "t_b19 "), _CP_SWIPL)) ==
        "t_b19 c[116,95,98,49,57]/1(a[116,114,117,101])"   # a clause with no break-point retracts: `true`
    @test count("a[114,101,116,114,97,99,116]", b18) == 2 && endswith(b18, ",i1))")    # two retract events, one break-point left (ca's)
end

@testset "COMP4 c10: the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    @test length(_CP_SWIPL) == length(_CP_CASES) + 1
    if swipl === nothing
        @info "COMP4 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        f, names = _cp_file()
        @test _cp_swipl_lines(f, names) == _CP_SWIPL
    end
end
