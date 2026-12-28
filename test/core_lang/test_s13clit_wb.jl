# ORIGINAL: S13CLIT - white-box test: every path that drops a clause releases each atom literal of the clause exactly once
# (pl-proc.c `freeClause`, `unregister_atom_clause`; pl-comp.c `forAtomsInCodes`), on every term type.
#   * NO swipl ORACLE for the counts: swipl 10.1.20 answers an atom's reference count from no portable goal. The expected values are read from the
#     C: compiling a clause registers an atom once per instruction that names it, `freeClause` gives each back. The goals themselves (what
#     raises, what succeeds) were run in swipl.
#   * A count is read before and after; the atom of each row is used by no other row.
#   * UNVERIFIED on the kernel: nothing was compiled when these rows were written (edit-only step); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE - the clauses go through the term layer (a consulted file)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _cl_new()
    gd = LK.PL_global_data{_CL}()
    return gd, LK.PL_local_data{_CL}(gd)
end

"Consult `text` from the file `f` (its directives run)."
function _cl_load(gd, ld, text::String, f::String=joinpath(mktempdir(), "s13clit.pl"))
    write(f, text)
    LK.load_file!(gd, ld, f)
    return f
end

"The reference count of the atom `name`, without the flags of the word; the lookup's own reference is given back."
function _cl_refs(gd, name::String)
    w = LK._uncounted_atom_word!(gd.atoms, gd.atom_symbols, lk_sym(_CL, Symbol(name)))
    return LK.ATOM_REF_COUNT(
        @atomic LK.fetchAtomArray(gd.atoms, LK.indexAtom(w)).references
    )
end

"Clause GC that leaves nothing erased (a clause erased in the current generation is not garbage)."
function _cl_gc(gd, ld)
    @atomic gd._generation += 1
    LK.pl_garbage_collect_clauses!(gd, ld) || error("clause GC failed")
    return nothing
end

_cl_def(gd, name::Symbol) =
    LK.isCurrentProcedure(sym_key(lk_sym(_CL, name)), 1, LK.MODULE_user(gd)).definition

@testset "retract/1 then clause GC releases the clause's atom once; a second GC releases nothing" begin
    gd, ld = _cl_new()
    _cl_load(gd, ld, ":- dynamic s13_p/1.\n")
    @test _cl_refs(gd, "s13_ra") == 0
    _cl_load(gd, ld, ":- assertz(s13_p(s13_ra)).\n")
    @test _cl_refs(gd, "s13_ra") == 1
    _cl_load(gd, ld, ":- retract(s13_p(s13_ra)).\n")
    _cl_gc(gd, ld)
    @test _cl_refs(gd, "s13_ra") == 0
    _cl_gc(gd, ld)
    @test _cl_refs(gd, "s13_ra") == 0
end

@testset "double release: two clauses name the atom, one is retracted, one reference stays" begin
    gd, ld = _cl_new()
    _cl_load(
        gd, ld,
        ":- dynamic s13_d/2.\n:- assertz(s13_d(1, s13_da)).\n:- assertz(s13_d(2, s13_da)).\n"
    )
    @test _cl_refs(gd, "s13_da") == 2
    _cl_load(gd, ld, ":- retract(s13_d(1, _)).\n")
    _cl_gc(gd, ld)
    @test _cl_refs(gd, "s13_da") == 1
    _cl_gc(gd, ld)
    @test _cl_refs(gd, "s13_da") == 1
end

@testset "leak: 20 rounds of assertz, retract and clause GC leave no reference" begin
    gd, ld = _cl_new()
    _cl_load(gd, ld, ":- dynamic s13_l/1.\n")
    for _ in 1:20
        _cl_load(gd, ld, ":- assertz(s13_l(s13_la)).\n:- retract(s13_l(s13_la)).\n")
        _cl_gc(gd, ld)
    end
    @test _cl_refs(gd, "s13_la") == 0
end

@testset "erase/1 of a clause reference releases the atom" begin
    gd, ld = _cl_new()
    _cl_load(gd, ld, ":- dynamic s13_e/1.\n:- assertz(s13_e(s13_ea)).\n")
    @test _cl_refs(gd, "s13_ea") == 1
    _cl_load(gd, ld, ":- clause(s13_e(_), true, R), erase(R).\n")
    _cl_gc(gd, ld)
    @test _cl_refs(gd, "s13_ea") == 0
end

@testset "abolish/1 releases one reference per clause" begin
    gd, ld = _cl_new()
    _cl_load(
        gd, ld,
        ":- dynamic s13_b/1.\n:- assertz(s13_b(s13_ba)).\n:- assertz(s13_b(s13_ba)).\n"
    )
    @test _cl_refs(gd, "s13_ba") == 2
    _cl_load(gd, ld, ":- abolish(s13_b/1).\n")
    _cl_gc(gd, ld)
    @test _cl_refs(gd, "s13_ba") == 0
end

@testset "head and body literals: H_ATOM, B_ATOM, the unification and the comparison with a constant" begin
    gd, ld = _cl_new()
    names = ["s13_kh", "s13_kb", "s13_ku", "s13_kc"]
    _cl_load(
        gd, ld,
        ":- dynamic s13_k/1, s13_g/1.\n" *
        ":- assertz((s13_k(s13_kh) :- s13_g(s13_kb), X = s13_ku, X == s13_kc)).\n"
    )
    @test [_cl_refs(gd, n) for n in names] == [1, 1, 1, 1]
    _cl_load(gd, ld, ":- retract((s13_k(_) :- _)).\n")
    _cl_gc(gd, ld)
    @test [_cl_refs(gd, n) for n in names] == [0, 0, 0, 0]
end

@testset "reconsult: an unchanged clause keeps one reference, a removed one gives it back" begin
    gd, ld = _cl_new()
    f = _cl_load(gd, ld, "s13_r(s13_old).\n")
    @test _cl_refs(gd, "s13_old") == 1
    _cl_load(gd, ld, "s13_r(s13_old).\n", f)          # keep_clause: the new compile is freed
    _cl_gc(gd, ld)
    @test _cl_refs(gd, "s13_old") == 1
    _cl_load(gd, ld, "s13_r(s13_new).\n", f)
    _cl_gc(gd, ld)
    @test _cl_refs(gd, "s13_old") == 0
    @test _cl_refs(gd, "s13_new") == 1
end

@testset "copy_predicate_clauses/2: the copy takes its own reference and gives it back" begin
    gd, ld = _cl_new()
    _cl_load(
        gd, ld,
        ":- dynamic s13_f/1, s13_t/1.\n:- assertz(s13_f(s13_cp)).\n" *
        ":- copy_predicate_clauses(s13_f(_), s13_t(_)).\n"
    )
    @test _cl_refs(gd, "s13_cp") == 2
    _cl_load(gd, ld, ":- retract(s13_t(_)).\n")
    _cl_gc(gd, ld)
    @test _cl_refs(gd, "s13_cp") == 1
    _cl_load(gd, ld, ":- retract(s13_f(_)).\n")
    _cl_gc(gd, ld)
    @test _cl_refs(gd, "s13_cp") == 0
end

@testset "a clause that assertz/1 refuses (static predicate) leaves no reference" begin
    gd, ld = _cl_new()
    _cl_load(gd, ld, "s13_st(x0).\n")
    _cl_load(gd, ld, ":- catch(assertz(s13_st(s13_no)), _, true).\n")
    @test _cl_refs(gd, "s13_no") == 0
end

@testset "a clause refused for mixing SSU and normal clauses leaves no reference" begin
    gd, ld = _cl_new()
    _cl_load(gd, ld, "s13_ss(s13_s1) => true.\ns13_ss(s13_s2) :- true.\n")   # one permission_error
    @test _cl_refs(gd, "s13_s1") == 1
    @test _cl_refs(gd, "s13_s2") == 0
end

@testset "the clauses of a destroyed thread-local instance give their references back" begin
    gd, ld = _cl_new()
    _cl_load(gd, ld, ":- thread_local s13_tl/1.\n:- assertz(s13_tl(s13_th)).\n")
    @test _cl_refs(gd, "s13_th") == 1
    LK.destroyLocalDefinition(gd, _cl_def(gd, :s13_tl), ld.thread_info.pl_tid)
    @test _cl_refs(gd, "s13_th") == 1                         # its clauses are erased and left to clause GC (destroyDefinition)
    LK.pl_garbage_collect_clauses!(gd, ld)
    @test _cl_refs(gd, "s13_th") == 0
end

@testset "the listeners of a thread-local predicate stay when an instance goes" begin
    gd, ld = _cl_new()
    _cl_load(
        gd,
        ld,
        ":- thread_local s13_tl/1.\ns13_lis(_, _).\n" *
        ":- prolog_listen(s13_tl/1, s13_lis, [name(s13_nm)]).\n:- assertz(s13_tl(1)).\n"
    )
    def = _cl_def(gd, :s13_tl)
    tid = ld.thread_info.pl_tid
    list = def.events
    r = _cl_refs(gd, "s13_nm")
    @test list !== nothing && r >= 1
    @test LK.getProcDefinitionForThread(def, tid).events === list   # one list, the predicate's
    LK.destroyLocalDefinition(gd, def, tid, ld)
    LK.pl_garbage_collect_clauses!(gd, ld)
    @test LK.getProcDefinitionForThread(def, tid) === nothing
    @test def.events === list && length(list.callbacks) == 1 && _cl_refs(gd, "s13_nm") == r
end

"The names of the symbols of the term `t`, left to right."
function _cl_syms(t, out::Vector{String}=String[])::Vector{String}
    k = kind(t)
    if k === SYM
        push!(out, String(sym_text(t)))
    elseif k !== VAR && k !== GND
        for i in 1:nchildren(t)
            _cl_syms(child(t, i), out)
        end
    end
    return out
end

"Load `text`; the names in the formal term of each error message it raised."
function _cl_errors(gd, ld, text::String)
    f = joinpath(mktempdir(), "s13clit.pl")
    write(f, text)
    st, _, msgs = lk_load_file_messages!(gd, ld, f)
    st === :ok || error("load: $st")
    return [_cl_syms(child(m, 2)) for (sev, m) in msgs if sev === :error]
end

# swipl 10.1.20, this program: `No permission to redefine imported_procedure s13_ovm:s13_ov/1` at the last clause.
@testset "a file clause that may not overrule a strong import leaves no reference" begin
    gd, ld = _cl_new()
    errs = _cl_errors(
        gd, ld,
        ":- assertz(s13_ovm:s13_ov(m)).\n:- '\$import'(s13_ovm:s13_ov/1, strong).\n" *
        ":- dynamic s13_ok/1.\n:- assertz(s13_ok(s13_oa)).\ns13_ov(s13_oa).\n"
    )
    @test length(errs) == 1
    @test issubset(["permission_error", "redefine", "imported_procedure"], errs[1])
    @test _cl_refs(gd, "s13_oa") == 1                 # the s13_ok/1 clause's, and no other
end

# swipl 10.1.20, the same two files: `Redefined static procedure s13_x/1`, then
# `No permission to modify thread_local_procedure s13_x/1` at the clause of the second file.
@testset "a file clause whose predicate may not be redefined leaves no reference" begin
    gd, ld = _cl_new()
    _cl_load(
        gd, ld,
        ":- thread_local s13_x/1.\ns13_x(s13_ta).\n" *
        ":- dynamic s13_rk/1.\n:- assertz(s13_rk(s13_rd)).\n"
    )
    errs = _cl_errors(gd, ld, "s13_x(s13_rd).\n")
    @test length(errs) == 1
    @test issubset(["permission_error", "modify", "thread_local_procedure"], errs[1])
    @test _cl_refs(gd, "s13_rd") == 1                 # the s13_rk/1 clause's, and no other
    @test _cl_refs(gd, "s13_ta") == 1
end
