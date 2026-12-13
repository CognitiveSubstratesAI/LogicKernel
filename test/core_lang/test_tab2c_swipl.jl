# ORIGINAL: rows for the TAB2C piece of pl-tabling.c at 18168e62 (10.1.20 has the same text at these lines): the two dependency
# errors of the incremental dependency graph, `idg_dependency_error` and `idg_dependency_error_dyncall` (pl-tabling.c:8115-8151),
# and the two places that raise them, `idg_add_child` (:8213-8214) and `trie_for_dynamic_predicate` (:8449-8462).
#   * Oracle: swipl 10.1.20. A shared incremental table `ti_p/1` over a private incremental table `ti_r/1` raises
#     `error(dependency_error(shared(user:ti_p(_)),private(user:ti_r(_))),_)` (evidence/TAB2C/probe_shared_private2.out; with
#     swipl on PATH the rows compare with that program live). The kernel has no shared table, so the rows call the function
#     with two PRIVATE tables made by hand (`get_answer_table`, `idg_new`), the term is the same: the tables' variants.
#   * `idg_dependency_error_dyncall` has no oracle: swipl 10.1.20 raised nothing for a shared incremental table calling a
#     thread-local incremental dynamic predicate (evidence/TAB2C/probe_shared_dyncall.out, two ways of calling), so the expected
#     term is written by hand from the C text (outer functor `idg_dependency_error/2`, `shared/1`, `private/1`), see the DIVERGES
#     of the Julia function.
#   * The raise sites are reached with a flag set by hand: `TRIE_ISSHARED` on a table, `P_THREAD_LOCAL` on a definition. On this
#     build no table is shared, so the sites end in a named refusal (`NotPortedError`, step TH1) after the error was built: the
#     refusal of `variant_table(shared)` tells "the error branch was taken" from the refusal of the site itself ("what").
#   * UNVERIFIED (nothing was compiled or run when these rows were written): every kernel answer; the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the rows build variants through the term layer (`putSlotValue!`) and read the raised term
# through the FLI (`_PL_get_arg`, `PL_get_name_arity`)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TA = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tas(x) = lk_sym(_TA, Symbol(x))
const _TAN = LK.idg_node{_TA}

# the kernel's program: two private incremental tables, `ti_p/1` over `ti_r/1` over the incremental dynamic `ti_d/1`
const _TA_PROGRAM = raw"""
:- table ti_p/1 as incremental.
:- table ti_r/1 as incremental.
:- dynamic([ti_d/1], [incremental(true)]).
ti_d(1).
ti_r(X) :- ti_d(X).
ti_p(X) :- ti_r(X).
"""

# swipl's program: the same with `ti_p/1` shared; it prints the raised formal as `write_term(.., [quoted(true), numbervars(true)])`
const _TA_SWIPL_PROGRAM = raw"""
:- table ti_p/1 as (shared, incremental).
:- table ti_r/1 as incremental.
ti_p(X) :- ti_r(X).
ti_r(1).
t :- catch(ti_p(_), error(E, _), true),
     ( nonvar(E) -> T = error(E, _), numbervars(T, 0, _, [singletons(true)]),
       write_term(T, [quoted(true), numbervars(true)]), nl ; write(none), nl ).
:- initialization((t, halt)).
"""

# swipl 10.1.20, evidence/TAB2C/probe_shared_private2.out (2026-12-11)
const _TA_PIN = "error(dependency_error(shared(user:ti_p(_)),private(user:ti_r(_))),_)"

"A database with `_TA_PROGRAM` loaded: `(gd, ld, definition of ti_p/1, definition of ti_r/1, definition of ti_d/1)`."
function _ta_db()
    f = joinpath(mktempdir(), "tab2c.pl")
    write(f, _TA_PROGRAM)
    gd = LK.PL_global_data{_TA}()
    ld = LK.PL_local_data{_TA}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @assert st === :ok
    def(n) = begin
        proc = LK.isCurrentProcedure(sym_key(_tas(n)), 1, LK.MODULE_user(gd))
        @assert proc !== nothing
        proc.definition
    end
    return gd, ld, def("ti_p"), def("ti_r"), def("ti_d")
end

"The variant `user:Name(Arg)`: `Arg` an integer, or a variable for `nothing`."
function _ta_variant(name::String, arg::Union{Nothing, Int}=nothing)
    a = arg === nothing ? mk_var(_TA, LK.fresh_var_keys!(1)) : lk_gnd(_TA, arg)
    return mk_expr(_TA, _TA[_tas(":"), _tas("user"), mk_expr(_TA, _TA[_tas(name), a])])
end

"A term reference holding the variant `user:Name(Arg)`."
function _ta_put(ld, name::String, arg::Union{Nothing, Int}=nothing)
    t = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, t + 1, _ta_variant(name, arg), LK.PutVarMap())
    return t
end

"The complete private answer table of `user:Name(_)` of the definition `def`, with its IDG node."
function _ta_table!(ld, def, name::String)
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, 2)
    LK.putSlotValue!(ld, t + 1, _ta_variant(name), LK.PutVarMap())
    atrie = LK.get_answer_table(ld, def, t, t + 1, Int(LK.AT_CREATE))
    @assert atrie !== nothing
    atrie.flags |= LK.TRIE_COMPLETE
    LK.PL_close_foreign_frame(ld, fid)
    n = LK.idg_new(ld, atrie)::_TAN
    atrie.IDG = n
    return atrie, n
end

"The term `t` as text: variables `_`, `Module:Goal` infix, everything else `name(arg,..)` (the form of `write_term(.., [quoted(true)])` for these terms)."
function _ta_text(ld, t::LK.term_t)::String
    LK.PL_is_variable(ld, t) && return "_"
    n = LK.PL_get_integer(ld, t)
    n === nothing || return string(n)
    na = LK.PL_get_name_arity(ld, t)
    na === nothing && return "?"
    name = String(lk_name(na[1]))
    na[2] == 0 && return name
    parts = String[]
    for i in 1:na[2]
        a = LK.PL_new_term_refs(ld, 1)
        @assert LK._PL_get_arg(ld, i, t, a)
        push!(parts, _ta_text(ld, a))
    end
    name == ":" && na[2] == 2 && return parts[1] * ":" * parts[2]
    return name * "(" * join(parts, ",") * ")"
end

"Run `f()`, then the pending exception as text (`none` if there is none), cleared; `(f's answer, text)`."
function _ta_raised(ld, f)
    ok = f()
    ex = LK.PL_exception(ld, 0)
    txt = ex == 0 ? "none" : _ta_text(ld, ex)
    ex == 0 || LK.PL_clear_exception(ld)
    return ok, txt
end

"`f()` and the `NotPortedError` it throws (`nothing` if none)."
function _ta_refused(f)
    try
        f()
        return nothing
    catch e
        e isa LK.NotPortedError || rethrow()
        return e
    end
end

@testset "ta01: idg_dependency_error raises error(dependency_error(shared(Parent), private(Child)), _) from the two variants (pl-tabling.c:8115-8134)" begin
    gd, ld, dp, dr, dd = _ta_db()
    ap, np = _ta_table!(ld, dp, "ti_p")
    ar, nr = _ta_table!(ld, dr, "ti_r")
    @test (ap.flags & LK.TRIE_ISSHARED) == 0 && (ar.flags & LK.TRIE_ISSHARED) == 0

    ok, txt = _ta_raised(ld, () -> LK.idg_dependency_error(ld, np, nr))
    @test !ok                                                  # PL_raise_exception answers false
    @test txt == _TA_PIN                                       # swipl 10.1.20

    # must-fail side: the arguments swapped name the other table first (the text is not a constant)
    ok2, txt2 = _ta_raised(ld, () -> LK.idg_dependency_error(ld, nr, np))
    @test !ok2
    @test txt2 == "error(dependency_error(shared(user:ti_r(_)),private(user:ti_p(_))),_)"
    @test txt2 != txt
end

@testset "ta02: the same term as swipl 10.1.20 raises for a shared table over a private one (live)" begin
    # The live comparison needs swipl on PATH; the kernel side is asserted against the pinned term either way, so a
    # run without swipl still asserts (the inert-testset guard refuses a leaf of skips only).
    if Sys.which("swipl") !== nothing
        out = mktempdir() do d
            f = joinpath(d, "tab2c_swipl.pl")
            write(f, _TA_SWIPL_PROGRAM)
            read(
                pipeline(
                    addenv(`swipl -q $f`, "LC_ALL" => "C"); stdin=devnull, stderr=devnull
                ),
                String
            )
        end
        @test chomp(out) == _TA_PIN
    end

    gd, ld, dp, dr, dd = _ta_db()
    np = _ta_table!(ld, dp, "ti_p")[2]
    nr = _ta_table!(ld, dr, "ti_r")[2]
    @test _ta_raised(ld, () -> LK.idg_dependency_error(ld, np, nr))[2] == _TA_PIN
end

@testset "ta03: idg_dependency_error_dyncall raises error(idg_dependency_error(shared(Parent), private(Call)), _) (pl-tabling.c:8136-8151)" begin
    gd, ld, dp, dr, dd = _ta_db()
    ap, np = _ta_table!(ld, dp, "ti_p")

    # no oracle (see the file head): written from the C text with the arity-1 `shared`/`private` of the sibling error
    call = _ta_put(ld, "ti_d", 2)
    ok, txt = _ta_raised(ld, () -> LK.idg_dependency_error_dyncall(ld, np, call))
    @test !ok
    @test txt == "error(idg_dependency_error(shared(user:ti_p(_)),private(user:ti_d(2))),_)"

    # the parent is the first argument and the call the second: another call, another parent
    ar, nr = _ta_table!(ld, dr, "ti_r")
    call3 = _ta_put(ld, "ti_d", 3)
    ok3, txt3 = _ta_raised(ld, () -> LK.idg_dependency_error_dyncall(ld, nr, call3))
    @test !ok3
    @test txt3 ==
        "error(idg_dependency_error(shared(user:ti_r(_)),private(user:ti_d(3))),_)"
    @test txt3 != txt
end

@testset "ta04: idg_add_child makes the edge of two private tables; a shared parent over a private child raises the dependency error, any other shared edge is refused by name (pl-tabling.c:8213-8223)" begin
    gd, ld, dp, dr, dd = _ta_db()
    ap, np = _ta_table!(ld, dp, "ti_p")
    ar, nr = _ta_table!(ld, dr, "ti_r")

    # control: both private, the edge child -> parent in both halves, no error
    @test LK.idg_add_child(ld, np, nr, 0, 0)
    @test LK.PL_exception(ld, 0) == 0
    @test LK.idg_set_size(nr.affected) == 1 && LK.idg_set_size(np.dependent) == 1

    # a shared parent with a private child: the error is built (the build ends in variant_table(shared): TH1)
    ap.flags |= LK.TRIE_ISSHARED
    e = _ta_refused(() -> LK.idg_add_child(ld, np, nr, 0, 0))
    ap.flags &= ~LK.TRIE_ISSHARED
    @test e isa LK.NotPortedError
    @test occursin("variant_table", e.what) && e.step == "TH1"

    # a private parent with a shared child: no error, the edge of the site's own refusal
    ar.flags |= LK.TRIE_ISSHARED
    e = _ta_refused(() -> LK.idg_add_child(ld, np, nr, 0, 0))
    ar.flags &= ~LK.TRIE_ISSHARED
    @test e isa LK.NotPortedError
    @test occursin("idg_add_child", e.what) && e.step == "TH1"

    # both shared: no error either
    ap.flags |= LK.TRIE_ISSHARED
    ar.flags |= LK.TRIE_ISSHARED
    e = _ta_refused(() -> LK.idg_add_child(ld, np, nr, 0, 0))
    ap.flags &= ~LK.TRIE_ISSHARED
    ar.flags &= ~LK.TRIE_ISSHARED
    @test e isa LK.NotPortedError
    @test occursin("idg_add_child", e.what) && e.step == "TH1"
    @test (ap.flags | ar.flags) & LK.TRIE_ISSHARED == 0       # the rows restored the flags
end

@testset "ta05: trie_for_dynamic_predicate of a shared table raises the dyncall error for a thread-local callee, else it is refused by name (pl-tabling.c:8438-8462)" begin
    gd, ld, dp, dr, dd = _ta_db()
    ap, np = _ta_table!(ld, dp, "ti_p")
    variant = _ta_put(ld, "ti_d", 1)

    # a shared current table, a callee that is not thread-local: the site's own refusal
    ap.flags |= LK.TRIE_ISSHARED
    e1 = _ta_refused(() -> LK.trie_for_dynamic_predicate(ld, dd, ap, variant))
    e2 = _ta_refused(() -> LK.trie_for_dynamic_predicate(ld, nothing, ap, variant))
    ap.flags &= ~LK.TRIE_ISSHARED
    @test e1 isa LK.NotPortedError && occursin("trie_for_dynamic_predicate", e1.what)
    @test e2 isa LK.NotPortedError && occursin("trie_for_dynamic_predicate", e2.what)

    # the callee thread-local, given as the definition or found through the variant: the error is built first
    dd.flags |= LK.P_THREAD_LOCAL
    ap.flags |= LK.TRIE_ISSHARED
    e3 = _ta_refused(() -> LK.trie_for_dynamic_predicate(ld, dd, ap, variant))
    e4 = _ta_refused(() -> LK.trie_for_dynamic_predicate(ld, nothing, ap, variant))
    ap.flags &= ~LK.TRIE_ISSHARED
    dd.flags &= ~LK.P_THREAD_LOCAL
    @test e3 isa LK.NotPortedError && occursin("variant_table", e3.what)
    @test e4 isa LK.NotPortedError && occursin("variant_table", e4.what)

    # a private current table is untouched by either flag: the IDG node of the dynamic call, no refusal
    dd.flags |= LK.P_THREAD_LOCAL
    atrie = LK.trie_for_dynamic_predicate(ld, dd, ap, variant)
    dd.flags &= ~LK.P_THREAD_LOCAL
    @test atrie isa LK.trie{_TA}
    @test atrie.IDG isa _TAN && atrie.worklist == LK.WL_DYNAMIC
    @test (ap.flags & LK.TRIE_ISSHARED) == 0 && (dd.flags & LK.P_THREAD_LOCAL) == 0    # the rows restored the flags
end
