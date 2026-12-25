# ORIGINAL: PROC5's gate - pl-proc.c's debug reports of the clause database (swipl-devel 18168e629eab; src/pl-proc.jl):
# listGenerations and `$list_generations`/1 (pl_list_generations), ddi_generation_name, the release forms of registerRetracted,
# reclaimRetracted, protectCRef, unprotectCRef and isProtectedCRef, and pl-util.c's generationName.
#   * NO swipl ORACLE: swipl 10.1.20 is a release build, where `$list_generations`/1 and `$check_procedure`/1 are
#     `existence_error(procedure, ...)` (queried: `catch('$list_generations'(foo/1), E, true)`), and `generationName`/`ddi_generation_name`
#     are C functions Prolog cannot call. Every expected text below is hand-written from the C at 18168e629eab: pl-util.c generationName
#     (:235-250), pl-proc.c ddi_generation_name (:2369-2400) and listGenerations (:4301-4328), with the format strings read as printf does.
#   * The report goes to `ld.messages` (one message per `Sdprintf`, `_qlf_Sdprintf!`), so the rows read the texts back; the `%p` of a
#     clause is a Julia address, so each line is compared after its `0x<hex>: ` prefix.
#   * UNVERIFIED on the kernel: nothing was compiled when these rows were written (edit-only step): every kernel answer; the gate decides.
#     The frame branch of the 3-argument listGenerations! (`environment_frame != 0`) is not driven: a frame needs a running query.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE - the clause texts go through the term layer (compileClause, the FLI for `$list_generations`)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P5 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# the database every row works in (each on names of its own): a booted kernel, one consulted file
const _P5_GD = LK.PL_global_data{_P5}()
const _P5_LD = LK.PL_local_data{_P5}(_P5_GD)
const _P5_ST = let f = joinpath(mktempdir(), "proc5.pl")
    write(f, "p5_boot(1).\n")
    first(LK.load_file!(_P5_GD, _P5_LD, f))
end

"A term reference for `term`."
function _p5_ref(ld::LK.PL_local_data{T}, term::T)::Int where {T}
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, term, LK.PutVarMap())
    return t
end
_p5_e(::Type{T}, f::Symbol, xs::T...) where {T} = mk_expr(T, T[lk_sym(T, f), xs...])
"`user:name/arity` as a predicate indicator term."
_p5_pi(::Type{T}, m::Symbol, name::Symbol, arity::Integer) where {T} =
    _p5_e(T, :(:), lk_sym(T, m), _p5_e(T, :(/), lk_sym(T, name), lk_gnd(T, Int64(arity))))
"The definition of the user procedure `name/arity`, created when missing."
_p5_def(gd::LK.PL_global_data{T}, name::Symbol, arity::Int=1) where {T} =
    LK.lookupProcedure(lk_sym(T, name), arity, LK.MODULE_user(gd)).definition
"The clause `head` (a fact) added at the end of `def`."
function _p5_add!(
    gd::LK.PL_global_data{T}, ld::LK.PL_local_data{T}, def::LK.Definition{T}, head::T
) where {T}
    proc = LK.lookupProcedure(def.name, def.arity, LK.MODULE_user(gd))
    proc.definition === def || error("the head names another predicate")
    cl = LK.compileClause(gd, ld, head, nothing, proc, LK.MODULE_user(gd))
    cl === nothing && error("compileClause refused the clause")
    LK.assertDefinition!(gd, ld, def, cl, LK.CL_END)
    return cl
end
"The text of the messages collected on `ld` since `n` of them."
_p5_texts(ld::LK.PL_local_data, n::Int) =
    String[String(sym_text(m[2])) for m in ld.messages[(n + 1):end]]
"A report line without its `0x<hex>: ` address prefix (a `%p` of upstream)."
_p5_noaddr(s::AbstractString) = replace(s, r"^0x[0-9a-f]+: " => "")

@testset "the booted database the rows work in" begin
    @test _P5_ST === :ok
    # no running query: listGenerations! reads the database's generation
    @test _P5_LD.environment_frame == 0
end

@testset "generationName (pl-util.c): GEN_MAX, GEN_INFINITE, transaction range, plain" begin
    G = LK.GEN_TRANSACTION_BASE
    S = LK.GEN_TRANSACTION_SIZE
    @test LK.generationName(LK.GEN_MAX) == "GEN_MAX"
    @test LK.generationName(LK.GEN_INFINITE) == "GEN_INFINITE"
    @test LK.generationName(UInt64(0)) == "0"
    @test LK.generationName(UInt64(42)) == "42"
    # a plain number, one below GEN_MAX
    @test LK.generationName(LK.GEN_MAX - UInt64(1)) == "9223372036854775806"
    # `gen > GEN_TRANSACTION_BASE` is strict: the base itself is `(int64_t)gen` (the signed reading of 2^63), a plain number
    @test LK.generationName(G) == "-9223372036854775808"
    # tid = (gen - BASE) / SIZE, g2 = (gen - BASE) % SIZE, written `tid@g2`
    @test LK.generationName(G + UInt64(1)) == "0@1"
    @test LK.generationName(G + S - UInt64(1)) == "0@4294967295"
    @test LK.generationName(G + S) == "1@0"
    @test LK.generationName(G + UInt64(3) * S + UInt64(7)) == "3@7"
    @test LK.generationName(LK.GEN_INFINITE - UInt64(1)) == "2147483647@4294967294"
end

@testset "ddi_generation_name (pl-proc.c): access generations of a dirty definition" begin
    gd = _P5_GD
    G = LK.GEN_TRANSACTION_BASE
    def = _p5_def(gd, :p5_ddi)
    ddi = LK.ddi_new(def)
    @test LK.ddi_generation_name(ddi) == "{}"                  # count 0
    ddi.access[1:3] .= (UInt64(5), LK.GEN_MAX, G + UInt64(2))
    ddi.count = 0x0001
    # no leading blank before the first
    @test LK.ddi_generation_name(ddi) == "{5}"
    ddi.count = 0x0003
    @test LK.ddi_generation_name(ddi) == "{5 GEN_MAX 0@2}"      # blank-separated
    # the same cells read as intervals: pairs `from-to`, the first without a blank
    ddi.flags |= LK.DDI_INTERVALS
    ddi.access[1:4] .= (UInt64(1), UInt64(9), G + UInt64(1), LK.GEN_INFINITE)
    ddi.count = 0x0002
    @test LK.ddi_generation_name(ddi) == "{1-9}"
    ddi.count = 0x0004
    @test LK.ddi_generation_name(ddi) == "{1-9 0@1-GEN_INFINITE}"
    ddi.count = 0x0000
    @test LK.ddi_generation_name(ddi) == "{}"
    # through the port's own recording: a first and a second generation, in the order they were added
    d2 = LK.ddi_new(def)
    LK.ddi_reset!(d2)
    LK.ddi_add_access_gen!(d2, UInt64(7))
    LK.ddi_add_access_gen!(d2, UInt64(3))
    @test LK.ddi_generation_name(d2) == "{7 3}"
    @test d2.count == 0x0002
    # PROC_DIRTY_GENS (10) generations, then one more: the record becomes the interval of the smallest and the largest
    d3 = LK.ddi_new(def)
    LK.ddi_reset!(d3)
    for g in 1:Int(LK.PROC_DIRTY_GENS)
        LK.ddi_add_access_gen!(d3, UInt64(g))
    end
    @test LK.ddi_generation_name(d3) == "{1 2 3 4 5 6 7 8 9 10}"
    LK.ddi_add_access_gen!(d3, UInt64(11))
    @test LK.ddi_generation_name(d3) == "{1-11}"
end

@testset "release forms: registerRetracted .. isProtectedCRef (no-ops, false)" begin
    T = _P5
    gd, ld = _P5_GD, _P5_LD
    def = _p5_def(gd, :p5_rel)
    cl = _p5_add!(gd, ld, def, _p5_e(T, :p5_rel, lk_sym(T, :a)))
    cref = def.impl_clauses.first_clause
    @test cref !== nothing && cref.clause === cl
    @test LK.registerRetracted(cl) === nothing
    @test LK.reclaimRetracted(cl) === nothing
    @test LK.protectCRef(cref) === nothing
    @test !LK.isProtectedCRef(cref)                  # `(void)0`: nothing is ever protected
    @test LK.unprotectCRef(cref) === nothing
    @test !LK.isProtectedCRef(cref)
    # none of them touches the clause
    @test def.impl_clauses.number_of_clauses == 1 && cl.flags & LK.CL_ERASED == 0
end

@testset "keyName over clause keys: <nil>, atom, functor, integer, variable" begin
    T = _P5
    gd, ld = _P5_GD, _P5_LD
    a(x) = lk_sym(T, x)
    @test LK.keyName(ld, UInt64(0)) == "<nil>"
    @test LK.keyName(ld, LK._atom_word!(ld, a(:p5_keyatom))) == "p5_keyatom"
    def = _p5_def(gd, :p5_key)
    _p5_add!(gd, ld, def, _p5_e(T, :p5_key, a(:p5_k1)))
    _p5_add!(gd, ld, def, _p5_e(T, :p5_key, _p5_e(T, :p5_kf, a(:x), a(:y))))
    _p5_add!(gd, ld, def, _p5_e(T, :p5_key, lk_gnd(T, Int64(7))))
    _p5_add!(gd, ld, def, _p5_e(T, :p5_key, mk_var(T, LK.fresh_var_keys!(1))))
    ks = UInt64[]
    cref = def.impl_clauses.first_clause
    while cref !== nothing
        push!(ks, cref.key)
        cref = cref.next
    end
    @test length(ks) == 4
    @test LK.keyName(ld, ks[1]) == "p5_k1"
    @test LK.keyName(ld, ks[2]) == "p5_kf/2"
    @test LK.keyName(ld, ks[3]) ==
        (LK._int_word_keys(T) ? "7" : "<0x" * string(ks[3]; base=16) * ">")
    @test LK.keyName(ld, ks[4]) == "<nil>"       # a variable argument: key 0
    w = UInt64(0xabc) << 8
    @test LK.keyName(ld, w) == "<0x" * string(w; base=16) * ">"
end

@testset "listGenerations!: the clause list with generations, visibility and keys" begin
    T = _P5
    gd, ld = _P5_GD, _P5_LD
    a(x) = lk_sym(T, x)
    def = _p5_def(gd, :p5_lg)
    c1 = _p5_add!(gd, ld, def, _p5_e(T, :p5_lg, a(:a)))
    c2 = _p5_add!(gd, ld, def, _p5_e(T, :p5_lg, a(:b)))
    c3 = _p5_add!(gd, ld, def, _p5_e(T, :p5_lg, a(:c)))
    g1, g2, g3 = c1.generation_created, c2.generation_created, c3.generation_created
    @test g1 < g2 < g3
    pn = "p5_lg/1"
    created(c) = lpad(LK.generationName(c.generation_created), 8)
    erased(c) = lpad(LK.generationName(c.generation_erased), 10)

    # all three live, at the generation of the last: one header, three lines, each visible
    n0 = length(ld.messages)
    @test LK.listGenerations!(gd, ld, def, g3) === nothing
    t = _p5_texts(ld, n0)
    @test length(t) == 4
    @test t[1] == "$pn has 3 clauses at generation $g3\n"
    @test all(occursin(r"^0x[0-9a-f]+: \[ ", s) for s in t[2:4])
    @test _p5_noaddr(t[2]) == "[ 1] " * created(c1) * "-" * erased(c1) * " v a\n"
    @test _p5_noaddr(t[3]) == "[ 2] " * created(c2) * "-" * erased(c2) * " v b\n"
    @test _p5_noaddr(t[4]) == "[ 3] " * created(c3) * "-" * erased(c3) * " v c\n"
    # %10s: right-justified, ten wide
    @test endswith(erased(c1), "   GEN_MAX")
    @test length(created(c1)) == 8 && length(erased(c1)) == 10

    # an older generation: the clause created later is not visible (" X ")
    n1 = length(ld.messages)
    LK.listGenerations!(gd, ld, def, g2)
    t = _p5_texts(ld, n1)
    @test t[1] == "$pn has 3 clauses at generation $g2\n"
    @test endswith(t[2], " v a\n") && endswith(t[3], " v b\n") && endswith(t[4], " X c\n")
    # the visibility is the only thing that moves
    @test endswith(_p5_noaddr(t[4]), "-" * erased(c3) * " X c\n")

    # c2 erased at the generation c3 was created: still visible before it, gone from it
    c2.flags |= LK.CL_ERASED
    c2.generation_erased = g3
    def.impl_clauses.number_of_clauses -= 0x00000001
    def.impl_clauses.erased_clauses += 1
    n2 = length(ld.messages)
    LK.listGenerations!(gd, ld, def, g2)
    t = _p5_texts(ld, n2)
    # number_of_clauses: the live count
    @test t[1] == "$pn has 2 clauses at generation $g2\n"
    @test _p5_noaddr(t[3]) ==
        "[ 2] " * created(c2) * "-" * lpad(string(g3), 10) * " erased v b\n"
    @test endswith(t[2], " v a\n") && endswith(t[4], " X c\n")
    n3 = length(ld.messages)
    LK.listGenerations!(gd, ld, def, g3)
    t = _p5_texts(ld, n3)
    @test endswith(t[2], " v a\n") && endswith(t[3], " erased X b\n")
    @test endswith(t[4], " v c\n")

    # the generation is printed as upstream's signed `long`: a transaction-range generation is negative
    n4 = length(ld.messages)
    LK.listGenerations!(gd, ld, def, LK.GEN_TRANSACTION_BASE + UInt64(5))
    t = _p5_texts(ld, n4)
    @test t[1] == "$pn has 2 clauses at generation -9223372036854775803\n"
    @test length(t) == 4

    # no generation given and no frame: the database's own generation
    n5 = length(ld.messages)
    @test LK.listGenerations!(gd, ld, def) === nothing
    t = _p5_texts(ld, n5)
    gnow = LK.global_generation(gd)
    @test t[1] == "$pn has 2 clauses at generation $gnow\n"
    @test endswith(t[2], " v a\n") && endswith(t[3], " erased X b\n")
    @test endswith(t[4], " v c\n")

    # a predicate with no clauses: the header alone
    d0 = _p5_def(gd, :p5_lg_empty)
    n6 = length(ld.messages)
    LK.listGenerations!(gd, ld, d0, g3)
    @test _p5_texts(ld, n6) == ["p5_lg_empty/1 has 0 clauses at generation $g3\n"]
end

@testset "\$list_generations/1: reports a predicate; fails on foreign, unknown" begin
    T = _P5
    gd, ld = _P5_GD, _P5_LD
    a(x) = lk_sym(T, x)
    def = _p5_def(gd, :p5_lgp)
    _p5_add!(gd, ld, def, _p5_e(T, :p5_lgp, a(:x)))
    _p5_add!(gd, ld, def, _p5_e(T, :p5_lgp, a(:y)))
    spec(m, name) = _p5_ref(ld, _p5_pi(T, m, name, 1))
    n0 = length(ld.messages)
    @test LK.pl_list_generations(ld, spec(:user, :p5_lgp)) == LK.FTRUE
    t = _p5_texts(ld, n0)
    @test length(t) == 3 && startswith(t[1], "p5_lgp/1 has 2 clauses at generation ")
    @test endswith(t[2], " v x\n") && endswith(t[3], " v y\n")
    # an unknown predicate: fails, silent (GP_FIND does not create it)
    n1 = length(ld.messages)
    @test LK.pl_list_generations(ld, spec(:user, :p5_lgp_unknown)) == LK.FFALSE
    @test length(ld.messages) == n1
    # a foreign predicate (system's `$require`/1): fails (upstream's comment: permission error), silent
    @test LK.pl_list_generations(ld, spec(:system, Symbol("\$require"))) == LK.FFALSE
    @test length(ld.messages) == n1
end
