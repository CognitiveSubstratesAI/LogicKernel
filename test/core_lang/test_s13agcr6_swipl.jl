# ORIGINAL: the references the Prolog flags, the operators, the locales, the mutexes and the event hooks hold on an atom (S13AGCR6).
# test/core_lang/test_s13agcr6_swipl.jl
#   * test_s13agcr6_swipl.pl: each check(Id) compares the changes of '$atom_references'/2 with the lists written in the program, which
#     are swipl 10.1.20's own (with `swipl` on PATH the live run repeats them);
#   * white-box rows for what swipl does not show from Prolog here (a mutex name, an event callback registered by a C function);
#   * UNVERIFIED on the kernel: gate decides (the swipl side was run, the kernel side was not).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _R6 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _R6_PL = joinpath(@__DIR__, "test_s13agcr6_swipl.pl")
const _R6_IDS = [
    "flag_key", "prolog_flag", "push_pop", "push_absent", "operator", "locale", "listen"
]

_r6_sym(s::String) = lk_sym(_R6, Symbol(s))

"Whether `check(id)` succeeds in the database `gd`."
function _r6_check(gd, ld, id::String)::Bool
    proc = LK.isCurrentProcedure(sym_key(_r6_sym("check")), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return false
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)                            # the first reference: argument 1 of the query
    LK.PL_put_atom(ld, a, _r6_sym(id))
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    try
        rc = LK.PL_next_solution(gd, ld, qid)
        return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
end

@testset "atom references of flags, operators, locales and listeners as swipl's (test_s13agcr6_swipl.pl)" begin
    gd = LK.PL_global_data{_R6}()
    ld = LK.PL_local_data{_R6}(gd)
    st, _ = LK.load_file!(gd, ld, _R6_PL)
    @test st === :ok
    @testset "$id" for id in _R6_IDS
        @test _r6_check(gd, ld, id)
    end
    @testset "an id without a clause fails: check/1 is called with the id" begin
        @test !_r6_check(gd, ld, "no_such_id")
    end
end

const _R6_SWIPL =
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")

if _R6_SWIPL !== nothing
    @testset "the lists of test_s13agcr6_swipl.pl are still swipl's" begin
        ids = join(_R6_IDS, ",")
        goal = "consult('$_R6_PL'), forall(member(I, [$ids]), (check(I) -> writeln(ok) ; writeln(no))), halt"
        out = read(
            pipeline(`swipl -q -f none -F none -g $goal`; stdin=devnull, stderr=devnull),
            String
        )
        @test split(chomp(out), '\n') == fill("ok", length(_R6_IDS))
    end
else
    @info "S13AGCR6 DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here."
end

# the count of references of the atom `a` (the word cache of the local data holds none)
function _r6_refs(ld, a)::Int
    w = LK._atom_word!(ld, a)
    rec = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
    return Int(LK.ATOM_REF_COUNT(@atomic rec.references))
end

@testset "a named mutex holds its name until it is destroyed (pl-mutex.c)" begin
    gd = LK.PL_global_data{_R6}()
    ld = LK.PL_local_data{_R6}(gd)
    name = _r6_sym("s13agcr6_mutex")
    before = _r6_refs(ld, name)
    m = LK.mutexCreate(ld, name)
    @test _r6_refs(ld, name) == before + 1
    @test LK.try_really_destroy_mutex(ld, m)
    @test _r6_refs(ld, name) == before
end

# The C's register_event_function takes no reference on the name, free_event_callback gives one back: kept as it is.
@testset "register_event_function takes no reference on the name; freeing the callback gives one back (pl-event.c)" begin
    gd = LK.PL_global_data{_R6}()
    ld = LK.PL_local_data{_R6}(gd)
    name = _r6_sym("s13agcr6_callback")
    loc = LK.event_location{_R6}(LK.PLEV_THREAD_EXIT, nothing)
    LK.PL_register_atom(ld, name)                             # the reference the callback gives back
    before = _r6_refs(ld, name)
    f = (gd, ld, closure) -> true
    @test LK.register_event_function(
        gd, ld, loc, name, false, f, nothing, 0, LK.EV_CALLBACK_VOID
    )
    @test _r6_refs(ld, name) == before
    LK.destroy_event_list!(gd, ld, loc)
    @test _r6_refs(ld, name) == before - 1
end
