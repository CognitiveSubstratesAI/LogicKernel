# ORIGINAL: COMP-P1's gate — clauseBodyContext (pl-comp.c:5634 at swipl-devel 18168e629eab) read by '$get_clause_attribute'(Ref, module, M) (pl-proc.c:4001); no swipl-devel test file asks it.
# test/core_lang/test_comp_p1_swipl.jl — the module a clause's body runs in: the module operand of the clause's first `I_CONTEXT` when it
# carries `CL_BODY_CONTEXT` (MOD3a's compileClause sets both for a rule whose context differs from its predicate's module, and for every rule of
# a `P_MFCONTEXT` predicate), else the predicate's module. EVERY expected value is swipl 10.1.20's own answer (the pin build), recorded by the
# probes evidence/COMPP1/probe_bc01_12.pl (rows bc01-bc12, run exactly as below: `assertz(M:C, R)` from user, the declarations through
# '$set_predicate_attribute'/3, clause/3 called from user) and evidence/COMPP1/probe_bc13_16.pl (bc13-bc16), 2026-12-11; the rows bc01-bc12
# also match evidence/COMPPLAN1/probe_body_context.pl. The white-box testset reads clauseBodyContext itself (no swipl counterpart).
using Test, LogicKernel

const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}, Bool})
_tls(x) = lk_sym(_TL, Symbol(x))
_f(name, args...) = mk_expr(_TL, _TL[_tls(name), args...])
_v() = mk_var(_TL, LK.fresh_var_keys!(1))
_i(n) = lk_gnd(_TL, n)
_q(m, t) = _f(":", _tls(m), t)                  # m:t
_r(h, b) = _f(":-", h, b)                       # (h :- b)

# copied from test/db/test_nth_clause_swipl.jl (`kcall`): call the system predicate `name` on `args`: `(status, answers)`; status `:true`,
# `:false` or `:exception` (the ball is the answer). The query's context is `user` (PL_open_query with no module, pl-wam.c).
function kcall(gd::LK.PL_global_data{T}, ld, name::String, args::Vector{T}) where {T}
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(T, Symbol(name))), length(args), LK.MODULE_system(gd)
    )
    @assert proc !== nothing "no system predicate $name/$(length(args))"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, length(args))
    pvm = LK.PutVarMap()
    for (i, x) in enumerate(args)
        LK.putSlotValue!(ld, a + i, x, pvm)
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    status = :false
    ans = T[]
    rc = LK.PL_next_solution(gd, ld, qid)
    if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        status = :true
        ans = lk_answers(ld, [a + i - 1 for i in 1:length(args)]...)
    elseif rc == LK.PL_S_EXCEPTION
        status = :exception
        ans = T[lk_answer(ld, LK.PL_exception(ld, qid))]
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return status, ans
end

# the text swipl's writeq prints for the terms of these rows (atoms without quotes, small integers, `:` right-nested, a variable `_`)
function _txt(t::_TL)::String
    k = kind(t)
    k === VAR && return "_"
    k === SYM && return sym_text(t)
    k === GND && return string(lk_value(t))
    n = nchildren(t)
    name = sym_text(child(t, 1))
    n == 3 && name == ":" && return _txt(child(t, 2)) * ":" * _txt(child(t, 3))
    return name * "(" * join([_txt(child(t, i)) for i in 2:n], ",") * ")"
end

# ---- (id, the module the clause is asserted in (assertz(M:C, R); "user": assertz(C, R)), clause, swipl's module(M), swipl's clause/3 body)
const _BC = [
    (
        "bc01",
        "user",
        _r(_q("m2", _f("i", _i(1))), _q("m3", _tls("foo"))),
        "user",
        "user:m3:foo"
    ),  # a rule asserted from user into m2
    ("bc02", "user", _q("m2", _r(_f("i", _i(2)), _tls("foo"))), "m2", "m2:foo"),       # the whole clause qualified; i/1 has P_MFCONTEXT
    ("bc03", "user", _q("m2", _f("k", _i(1))), "m2", "true"),                          # a fact: the predicate's module
    ("bc04", "user", _r(_q("m2", _f("i", _i(4))), _tls("foo")), "user", "user:foo"),
    ("bc05", "m2", _r(_f("j", _i(1)), _tls("bar")), "m2", "bar"),                       # context == predicate module: no I_CONTEXT
    (
        "bc06",
        "user",
        _r(_q("m2", _f("j", _i(2))), _q("m2", _tls("bar"))),
        "user",
        "user:m2:bar"
    ),
    (
        "bc07",
        "user",
        _r(_q("m2", _f("j", _i(3))), _q("user", _tls("bar"))),
        "user",
        "user:bar"
    ),
    ("bc08", "user", _r(_q("mm", _f("p", _i(1))), _tls("true")), "mm", "true"),       # multifile mm:p/1, a unit clause
    ("bc09", "user", _r(_q("mm", _f("p", _i(2))), _tls("foo")), "user", "user:foo"),  # multifile: always a context
    ("bc10", "mm", _r(_f("p", _i(3)), _tls("foo")), "mm", "mm:foo"),
    (
        "bc11",
        "user",
        _r(_q("m5", _f("p5", _i(1))), _q("m5", _tls("z"))),
        "user",
        "user:m5:z"
    ),  # sets P_MFCONTEXT on m5:p5/1 ...
    ("bc12", "m5", _r(_f("p5", _i(2)), _tls("z")), "m5", "m5:z")                     # ... so this rule from m5 is a context clause too
]

# the database the rows build, in the rows' order (bc11 then bc12 share p5/1; bc02 follows bc01 on i/1): the references by id
function _bc_db()
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    pi_ = _q("mm", _f("/", _tls("p"), _i(1)))
    @assert kcall(
        gd, ld, "\$set_predicate_attribute", _TL[pi_, _tls("multifile"), _tls("true")]
    )[1] === :true
    @assert kcall(
        gd, ld, "\$set_predicate_attribute", _TL[pi_, _tls("dynamic"), _tls("true")]
    )[1] === :true
    refs = Dict{String, _TL}()
    for (id, in_, c, _, _) in _BC
        st, ans = kcall(gd, ld, "assertz", _TL[in_ == "user" ? c : _q(in_, c), _v()])
        @assert st === :true "$id: assertz $st"
        refs[id] = ans[2]
    end
    return gd, ld, refs
end

attr(gd, ld, ref, a, v=_v()) = kcall(gd, ld, "\$get_clause_attribute", _TL[ref, _tls(a), v])

@testset "clauseBodyContext: '\$get_clause_attribute'(R, module, M) and clause/3's body == swipl 10.1.20 (bc01-bc12)" begin
    @test length(_BC) == 12 && allunique(first.(_BC))
    gd, ld, refs = _bc_db()
    for (id, _, _, mod, body) in _BC
        st, a = attr(gd, ld, refs[id], "module")
        @test (id, st, st === :true ? _txt(a[3]) : "") == (id, :true, mod)
        st, a = kcall(gd, ld, "clause", _TL[_v(), _v(), refs[id]])
        @test (id, st, st === :true ? _txt(a[2]) : "") == (id, :true, body)
    end
end

@testset "clauseBodyContext: an erased clause, a non-reference, a bound value, nth_clause (bc13-bc16, swipl 10.1.20)" begin
    gd, ld, _ = _bc_db()
    # bc13: an erased context clause still answers its body context (swipl: b13(user))
    st, a = kcall(
        gd, ld, "assertz", _TL[_r(_q("m2", _f("i", _i(13))), _q("m3", _tls("foo"))), _v()]
    )
    @test st === :true
    r13 = a[2]
    @test kcall(gd, ld, "erase", _TL[r13])[1] === :true
    st, a = attr(gd, ld, r13, "module")
    @test st === :true && _txt(a[3]) == "user"
    # bc14: a non-reference first argument: type_error(db_reference, foo)
    st, a = attr(gd, ld, _tls("foo"), "module")
    @test st === :exception && _txt(child(a[1], 2)) == "type_error(db_reference,foo)"
    # bc15: a bound value: the predicate's module fails, the body context succeeds (swipl: b15(no,yes))
    st, a = kcall(
        gd, ld, "assertz", _TL[_r(_q("m2", _f("i", _i(15))), _q("m3", _tls("foo"))), _v()]
    )
    r15 = a[2]
    @test attr(gd, ld, r15, "module", _tls("m2"))[1] === :false
    @test attr(gd, ld, r15, "module", _tls("user"))[1] === :true
    # bc16: nth_clause over m2:n/1, a context rule then a fact: clause/3's head and body and the module of each
    @test kcall(
        gd, ld, "assertz", _TL[_r(_q("m2", _f("n", _i(16))), _q("m3", _tls("foo")))]
    )[1] === :true
    @test kcall(gd, ld, "assertz", _TL[_q("m2", _f("n", _i(17)))])[1] === :true
    for (n, head, body, mod) in
        ((1, "m2:n(16)", "user:m3:foo", "user"), (2, "m2:n(17)", "true", "m2"))
        st, a = kcall(gd, ld, "nth_clause", _TL[_q("m2", _f("n", _v())), _i(n), _v()])
        @test st === :true
        ref = a[3]
        st, c = kcall(gd, ld, "clause", _TL[_v(), _v(), ref])
        @test (n, st, _txt(c[1]), _txt(c[2])) == (n, :true, head, body)
        st, m = attr(gd, ld, ref, "module")
        @test (n, st, _txt(m[3])) == (n, :true, mod)
    end
end

# white-box: the function itself, both branches, and the C's assert(0) (no swipl counterpart: swipl cannot be asked for its flags)
@testset "clauseBodyContext: the I_CONTEXT operand under CL_BODY_CONTEXT, else the predicate's module" begin
    gd, ld, refs = _bc_db()
    cl(id) = LK.clause_clref(gd, refs[id])
    user = LK.MODULE_user(gd).index
    modname(i) = sym_text(gd.modules[i].atom)
    c1, c3, c5, c12 = cl("bc01"), cl("bc03"), cl("bc05"), cl("bc12")
    # the rows reach both branches: a flagged rule (its I_CONTEXT follows the head code: the walk steps), an unflagged rule, a fact
    @test (c1.flags & LK.CL_BODY_CONTEXT) != 0 && c1.codes[1] != LK.I_CONTEXT
    @test (c5.flags & LK.CL_BODY_CONTEXT) == 0 && (c3.flags & LK.CL_BODY_CONTEXT) == 0
    @test LK.clauseBodyContext(gd, c1) == user && modname(c1.predicate.module_) == "m2"
    @test LK.clauseBodyContext(gd, c5) == c5.predicate.module_ &&
        modname(LK.clauseBodyContext(gd, c5)) == "m2"
    @test modname(LK.clauseBodyContext(gd, c3)) == "m2"
    # bc12: flagged, and its I_CONTEXT names the predicate's own module m5
    @test (c12.flags & LK.CL_BODY_CONTEXT) != 0 &&
        modname(LK.clauseBodyContext(gd, c12)) == "m5"
    # the flag decides: without it the flagged rule answers its predicate's module
    f1 = c1.flags
    c1.flags = f1 & ~LK.CL_BODY_CONTEXT
    @test modname(LK.clauseBodyContext(gd, c1)) == "m2"
    c1.flags = f1
    @test LK.clauseBodyContext(gd, c1) == user
    # the flag on a clause with no I_CONTEXT (a fact: I_EXITFACT comes first) is upstream's assert(0): an error here
    f3 = c3.flags
    c3.flags = f3 | LK.CL_BODY_CONTEXT
    @test_throws ErrorException LK.clauseBodyContext(gd, c3)
    c3.flags = f3
    @test modname(LK.clauseBodyContext(gd, c3)) == "m2"
    # ... and on a rule with no I_CONTEXT (bc05: its body ends in I_EXIT): the same error, not a walk past the code
    f5 = c5.flags
    c5.flags = f5 | LK.CL_BODY_CONTEXT
    @test_throws ErrorException LK.clauseBodyContext(gd, c5)
    c5.flags = f5
    @test LK.clauseBodyContext(gd, c5) == c5.predicate.module_
end
