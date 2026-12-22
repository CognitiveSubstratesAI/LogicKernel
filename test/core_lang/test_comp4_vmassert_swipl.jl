# ORIGINAL: LK-ONLY — COMP4 of pl-comp.c: `'$vm_assert'/3` with `vm_compile` and `vm_compile_instruction`. The Prolog-visible answers (the instruction layout of the asserted clause, the call of it, the replacement by reference) are swipl 10.1.20's (evidence/COMP4/probe_vmassert.out, probe_vmassert2.out); the operand words are the kernel's and are read through the layout, never raw.
# allow-new-artifact: COMP4d, the test of '$vm_assert'/3 of pl-comp.c (evidence/COMP4/handoff.md)
# test/core_lang/test_comp4_vmassert_swipl.jl — what COMP4c added, checked (pin 18168e62):
#   * c01: the registration row (flags TRANSPARENT + VARARGS, deterministic).
#   * c02-c04: a fact, a rule and variable operands asserted from an instruction list: the layout (offset, instruction name) is swipl's
#     `vm_list/1` of the same list; the code words equal the kernel's own compile of the same fact (atom operand, procedure table); UNIT_CLAUSE
#     is set by `i_exitfact` alone; `prolog_vars`/`variables` are raised by a variable operand.
#   * c05: the replacement by clause reference: a new reference, the old clause erased, the NEW clause at the old one's place (swipl:
#     `[x,q,z]`), the line number copied; a dynamic predicate without a reference appends (swipl: `[x,q,z,w]`).
#   * c06: the errors, with a LIVE clause reference as the first argument (a predicate indicator leaves the `type_error(db_reference, PI)` of
#     `PL_get_clref` pending, here as in swipl 10.1.20: its own row): `existence_error(vmi, T)` for an unknown name, `type_error(vmi, T)` for a
#     non-instruction, `type_error(list, T)` for a list that does not end in `[]`; nothing is asserted or replaced. An operand for an
#     instruction without operands is no error: the clause is replaced.
#   * c07: the pinned lines are swipl's (live, when swipl is on PATH).
#   * NOT TESTED (named): the static predicate with clauses (`GP_DEFINE` refuses it: no way here to make a static predicate without the loader).
# Written without a run (COMP4d is edit-only): the first run is the gate's.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_sym(name::Symbol) = LK.mk_sym(_P, name)
_c(name::Symbol, args::_P...) = LK.mk_expr(_P, _P[_sym(name), args...])
_i(n::Integer) = lk_gnd(_P, Int(n))

# a database and an engine with an open foreign frame
function _db()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

# the formal part of the pending exception as texts (`<other>` for a compound or a number), the exception cleared; nothing: none pending
function _formal(ld)::Union{Nothing, Vector{String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
    out = String[]
    for i in 1:LK.nchildren(f)
        c = LK.child(f, i)
        push!(out, LK.kind(c) === LK.SYM ? LK.sym_text(c) : "<other>")
    end
    LK.PL_clear_exception(ld)
    return out
end

# the list `[items...]` ending in `tail` (default `[]`)
function _list(items::Vector{_P}, tail::_P=LK.mk_nil(_P))
    t = tail
    for x in reverse(items)
        t = LK.mk_expr(_P, _P[_sym(Symbol("[|]")), x, t])
    end
    return t
end

_pi(name::Symbol, n::Int) = _c(Symbol("/"), _sym(name), _i(n))

# (offset, instruction name) of every instruction of `cl`, offsets 0-based
function _layout(cl)
    out = Tuple{Int, String}[]
    pc = LK.Code(cl, 1)
    while pc.pc <= length(cl.codes)
        push!(out, (pc.pc - 1, string(LK.codeTable(LK.decode(pc)).name)))
        pc = LK.stepPC(pc)
    end
    return out
end

# `'$vm_assert'(First, Body, Ref)`: (the result, the clause of Ref or nothing); `first` a term or a clause
function _vm_assert(gd, ld, first, body::_P)
    t0 = LK.PL_new_term_refs(ld, 3)
    if first isa _P
        LK.putSlotValue!(ld, t0 + 1, first)
    else
        LK.PL_put_clref(gd, ld, t0, first)
    end
    LK.putSlotValue!(ld, t0 + 2, body)
    ctx = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    rc = LK.pl_vm_assert3_va(ld, t0, 3, ctx)
    rc == LK.FFALSE && return rc, nothing
    r, c = LK.PL_get_clref(gd, ld, t0 + 2)
    return rc, (r == 1 ? c : nothing)
end

# the definition of `name/arity` in module user
function _def(gd, name::Symbol, arity::Int)
    user = LK.MODULE_user(gd)
    return LK.lookupProcedure(_sym(name), arity, user).definition
end

# every clause of the definition's chain, erased ones included, in the chain's order
function _chain(def)
    out = Any[]
    cr = def.impl_clauses.first_clause
    while cr !== nothing
        cr.clause === nothing || push!(out, cr.clause)
        cr = cr.next
    end
    return out
end

# the clauses of the chain that are not erased (the first one of the chain must be live: the reference generation)
function _live(def)
    ch = _chain(def)
    isempty(ch) && return ch
    return [c for c in ch if c.generation_erased == ch[1].generation_erased]
end

# the kernel's own compile of the fact `name(a)` (a clause of user, never asserted)
function _fact(gd, ld, name::Symbol, a::Symbol)
    user = LK.MODULE_user(gd)
    head = _c(name, _sym(a))
    proc = LK.lookupProcedure(_sym(name), 1, user)
    return LK.compileClause(gd, ld, head, nothing, proc, user)
end

_fact_body(a::Symbol) = _list(_P[_c(:h_atom, _sym(a)), _sym(:i_exitfact)])

@testset "COMP4 c01: the registration row" begin
    es = [e for e in LK.PL_predicates_from_comp if e.predicate_name == "\$vm_assert"]
    @test length(es) == 1 && es[1].arity == 3 && es[1].function_ === LK.pl_vm_assert3_va
    @test (es[1].flags & LK.PL_FA_VARARGS) != 0 && (es[1].flags & LK.PL_FA_TRANSPARENT) != 0
    @test (es[1].flags & LK.PL_FA_NONDETERMINISTIC) == 0
    # the lookup: a lower-case name finds its opcode, an unknown one nothing
    @test LK.lookup_vmi(_P, _sym(:i_exitfact)) == LK.I_EXITFACT
    @test LK.lookup_vmi(_P, _sym(:nonesuch)) === nothing
end

@testset "COMP4 c02: a fact (swipl probe_vmassert.out row a)" begin
    gd, ld = _db()
    rc, cl = _vm_assert(gd, ld, _pi(:vmf, 1), _fact_body(:a))
    @test rc == LK.FTRUE && cl !== nothing
    # a predicate indicator first: `PL_get_clref` leaves its error pending at return, though the predicate succeeds
    # (swipl 10.1.20 warns "did not clear exception" with exactly this error)
    @test _formal(ld) == ["type_error", "db_reference", "<other>"]
    cl === nothing && return nothing
    @test _layout(cl) == [(0, "H_ATOM"), (2, "I_EXITFACT")]        # swipl: 0 h_atom(a)  2 i_exitfact
    ref = _fact(gd, ld, :vmf, :a)
    @test cl.codes == ref.codes                                     # the kernel's compile of vmf(a): the same words
    @test (cl.flags & LK.UNIT_CLAUSE) != 0                          # i_exitfact: a unit clause
    @test cl.variables == 1 && cl.prolog_vars == 1                  # the arity, no variable operand
    def = _def(gd, :vmf, 1)
    @test length(_live(def)) == 1 && _live(def)[1] === cl
    @test def.arity == 1
end

@testset "COMP4 c03: a rule with a procedure operand (swipl row b)" begin
    gd, ld = _db()
    body = _list(_P[_sym(:i_enter), _c(:i_depart, _pi(:vmcc, 0)), _sym(:i_exit)])
    rc, cl = _vm_assert(gd, ld, _pi(:vmr, 0), body)
    @test rc == LK.FTRUE && cl !== nothing
    cl === nothing && return nothing
    # swipl: 0 i_enter  1 i_depart(cc/0)  3 i_exit
    @test _layout(cl) == [(0, "I_ENTER"), (1, "I_DEPART"), (3, "I_EXIT")]
    @test (cl.flags & LK.UNIT_CLAUSE) == 0                          # only i_exitfact sets it
    @test length(cl.procedures) == 1                                # the call operand is an index into the procedure table
    @test cl.procedures[1] === LK.lookupProcedure(_sym(:vmcc), 0, LK.MODULE_user(gd))
    @test cl.variables == 0 && cl.prolog_vars == 0
end

@testset "COMP4 c04: variable operands raise the variable counts (swipl probe_vmassert2.out)" begin
    gd, ld = _db()
    # swipl: 0 h_firstvar(0)  2 h_var(0)  4 i_exitfact, and vmw(1, 1) succeeds, vmw(1, 2) fails
    body = _list(_P[_c(:h_firstvar, _i(0)), _c(:h_var, _i(0)), _sym(:i_exitfact)])
    rc, cl = _vm_assert(gd, ld, _pi(:vmw, 2), body)
    @test rc == LK.FTRUE && cl !== nothing
    cl === nothing && return nothing
    @test _layout(cl) == [(0, "H_FIRSTVAR"), (2, "H_VAR"), (4, "I_EXITFACT")]
    @test cl.variables == 2 && cl.prolog_vars == 2                  # the arity covers variable 0
    # variable 3 on a unary predicate: `var 3 requires 4 vars` (C: pl-comp.c, `vn++`), both counts grow
    rc, cl = _vm_assert(
        gd, ld, _pi(:vmv, 1), _list(_P[_c(:h_var, _i(3)), _sym(:i_exitfact)])
    )
    @test rc == LK.FTRUE && cl !== nothing
    cl === nothing && return nothing
    @test cl.variables == 4 && cl.prolog_vars == 4
    # a negative variable number is not a size
    rc, cl = _vm_assert(
        gd, ld, _pi(:vmv, 1), _list(_P[_c(:h_var, _i(-1)), _sym(:i_exitfact)])
    )
    @test rc == LK.FFALSE && _formal(ld) !== nothing
end

@testset "COMP4 c05: the replacement by clause reference keeps the place (swipl rows c and d)" begin
    gd, ld = _db()
    cls = Any[]
    for a in (:x, :y, :z)
        rc, cl = _vm_assert(gd, ld, _pi(:vmd, 1), _fact_body(a))
        @test rc == LK.FTRUE && cl !== nothing
        push!(cls, cl)
    end
    any(isnothing, cls) && return nothing
    def = _def(gd, :vmd, 1)
    @test _live(def) == cls
    cls[2].line_no = UInt32(42)
    gen = cls[2].generation_erased
    rc, new = _vm_assert(gd, ld, cls[2], _fact_body(:q))
    @test rc == LK.FTRUE && new !== nothing
    new === nothing && return nothing
    @test new !== cls[2]                                           # swipl: c_other
    @test cls[2].generation_erased != gen                          # swipl: c_old_erased
    @test _live(def) == [cls[1], new, cls[3]]                      # swipl: [x,q,z], the new clause where the old one was
    @test new.codes == _fact(gd, ld, :vmd, :q).codes
    @test new.line_no == UInt32(42)                                # copied from the replaced clause
    # without a reference: appended (swipl: [x,q,z,w])
    rc, w = _vm_assert(gd, ld, _pi(:vmd, 1), _fact_body(:w))
    @test rc == LK.FTRUE && w !== nothing
    @test _live(def) == [cls[1], new, cls[3], w]
end

@testset "COMP4 c06: the errors (a live clause reference first; a predicate indicator gives type_error(db_reference, PI))" begin
    gd, ld = _db()
    rc, live = _vm_assert(gd, ld, _pi(:vmx, 1), _fact_body(:a))
    @test rc == LK.FTRUE && live !== nothing
    live === nothing && return nothing
    LK.PL_clear_exception(ld)
    rc, _ = _vm_assert(gd, ld, live, _list(_P[_c(:foo, _i(1))]))
    @test rc == LK.FFALSE
    @test _formal(ld) == ["existence_error", "vmi", "<other>"]
    rc, _ = _vm_assert(gd, ld, live, _list(_P[_sym(:nonesuch)]))
    @test rc == LK.FFALSE
    @test _formal(ld) == ["existence_error", "vmi", "nonesuch"]
    rc, _ = _vm_assert(gd, ld, live, _list(_P[_i(3)]))
    @test rc == LK.FFALSE
    @test _formal(ld) == ["type_error", "vmi", "<other>"]
    # a list that does not end in []
    rc, _ = _vm_assert(gd, ld, live, _list(_P[_sym(:i_enter)], _sym(:foo)))
    @test rc == LK.FFALSE
    @test _formal(ld) == ["type_error", "list", "foo"]
    # a literal operand of the wrong kind
    rc, _ = _vm_assert(gd, ld, live, _list(_P[_c(:h_float, _c(:f, _i(1)))]))
    @test rc == LK.FFALSE
    @test _formal(ld) == ["type_error", "float", "<other>"]
    # nothing was asserted or replaced by any of them
    @test _live(_def(gd, :vmx, 1)) == [live]
    # a predicate indicator: the error PL_get_clref raised is the one that stays (swipl 10.1.20)
    rc, _ = _vm_assert(gd, ld, _pi(:vmx, 1), _list(_P[_sym(:nonesuch)]))
    @test rc == LK.FFALSE
    @test _formal(ld) == ["type_error", "db_reference", "<other>"]
    # an operand for an instruction that takes none is accepted and ignored (swipl 10.1.20: `true`, `vm_list` shows
    # `0 i_enter  1 i_exitfact`); the clause is replaced and, with a live reference, nothing is left pending
    rc, new = _vm_assert(gd, ld, live, _list(_P[_c(:i_enter, _i(1)), _sym(:i_exitfact)]))
    @test rc == LK.FTRUE && new !== nothing
    @test _formal(ld) === nothing
    new === nothing && return nothing
    @test _layout(new) == [(0, "I_ENTER"), (1, "I_EXITFACT")]
    @test _live(_def(gd, :vmx, 1)) == [new]
end

# the swipl side: the probe of evidence/COMP4/probe_vmassert.pl
const _VM_PROBE = raw"""
% swipl 10.1.20: '$vm_assert'/3 round trips (COMP4d); run: swipl -q -g halt probe_vmassert.pl (one process, success paths only:
% every error of '$vm_assert'/3 in 10.1.20 is the type_error(db_reference, PI) that PL_get_clref leaves pending, see row e)
:- dynamic vmd/1.
cc.
show(Tag, G) :- ( catch(G, error(E, _), (format("~w raised ~q~n", [Tag, E]), fail)) -> true ; format("~w failed~n", [Tag]) ).
% a: a fact; its code is the compiled fact's
:- show(a, ('$vm_assert'(vmf/1, [h_atom(a), i_exitfact], R), vm_list(R), (vmf(a) -> writeln(a_call_a_yes) ; writeln(a_call_a_no)), (vmf(b) -> writeln(a_call_b_yes) ; writeln(a_call_b_no)))).
vmg(a).
:- show(a2, (clause(vmg(_), true, R), vm_list(R))).
% b: a rule, the layout of `vmr :- cc`
:- show(b, ('$vm_assert'(vmr/0, [i_enter, i_depart(cc/0), i_exit], R), vm_list(R), (vmr -> writeln(b_call_yes) ; writeln(b_call_no)))).
vms :- cc.
:- show(b2, (clause(vms, _, R), vm_list(R))).
% c: replacing by reference keeps the position, erases the old clause
:- assertz(vmd(x)), assertz(vmd(y)), assertz(vmd(z)).
:- show(c, (clause(vmd(y), true, R), '$vm_assert'(R, [h_atom(q), i_exitfact], R2), (R == R2 -> writeln(c_same) ; writeln(c_other)), (catch(clause(_, _, R), _, fail) -> writeln(c_old_alive) ; writeln(c_old_erased)), findall(X, vmd(X), L), writeln(L))).
% d: appended at the end of a dynamic predicate
:- show(d, ('$vm_assert'(vmd/1, [h_atom(w), i_exitfact], _), findall(X, vmd(X), L), writeln(L))).
% e: a variable operand (a fact `vmv(_)`) and its call
:- show(e, ('$vm_assert'(vmv/1, [h_void, i_exitfact], R), vm_list(R), (vmv(zz) -> writeln(e_call_yes) ; writeln(e_call_no)))).
"""

# swipl 10.1.20's lines of the probe, the layout lines normalised (label and spacing dropped)
const _VM_PINS = [
    "0 h_atom(a)", "2 i_exitfact", "a_call_a_yes", "a_call_b_no",
    "0 h_atom(a)", "2 i_exitfact",
    "0 i_enter", "1 i_depart(cc/0)", "3 i_exit", "b_call_yes",
    "0 i_enter", "1 l_nolco('L1')", "3 i_lcall(cc/0)", "5 i_depart(cc/0)", "7 i_exit",
    "c_other", "c_old_erased", "[x,q,z]", "[x,q,z,w]",
    "0 i_exitfact", "e_call_yes"
]

function _vm_swipl_lines()::Vector{String}
    mktempdir() do dir
        f = joinpath(dir, "probe.pl")
        write(f, _VM_PROBE)
        out = read(pipeline(`swipl -q -g halt $f`; stderr=devnull), String)
        keep = String[]
        for l in split(out, '\n')
            s = strip(replace(l, r"^L\d+:" => ""))
            (
                occursin(r"^\d+ \S", replace(s, r"\s+" => " ")) ||
                occursin(r"^([a-e]_|\[)", s)
            ) || continue
            push!(keep, replace(s, r"\s+" => " "))
        end
        return keep
    end
end

@testset "COMP4 c07: the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    @test length(_VM_PINS) == 21
    if swipl === nothing
        @info "COMP4 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        @test _vm_swipl_lines() == _VM_PINS
    end
end
