# ORIGINAL: S13S1104A2 - the Prolog flags of swipl-devel 11.0.4 (V11.0.4, b610936f1): the cache of lookupFlag(), getters and setters (d05ef95f5), the copy on write of
# global flags (8f911f8a6).
# test_s13s1104a2_swipl.pl is consulted by the kernel; every row is a test the upstream commit brought (named there) and its answer in
# test_s13s1104a2_swipl.out is what that test asks for. Asked of 11.0.4: the same (no live comparison).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _FB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_fbs(x) = lk_sym(_FB, Symbol(x))

# the single answer of `name/1` of `user`, as text
function _fb_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_fbs(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_FB, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    out = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        t = only(lk_answers(ld, (a:a)...))
        kind(t) === SYM ? sym_text(t) : "not an atom"
    elseif rc == LK.PL_S_EXCEPTION
        "exception"
    else
        "failed"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

# WHITE BOX (no predicate shows the cache): pl-prologflag.c lookupFlag, FLAG_CACHE_INVALIDATE, V11.0.4 :1172-1222
@testset "lookupFlag caches in the calling engine; a new or deleted flag makes the caches stale" begin
    gd = LK.PL_global_data{_FB}()
    ld = LK.PL_local_data{_FB}(gd)
    c = ld.prolog_flag_cache
    w = LK._atom_word!(ld, _fbs("zz_fb"))
    i = (LK.indexAtom(w) & (LK.FLAG_CACHE_SIZE - 1)) + 1

    @test LK.lookupFlag(gd, w, ld) === nothing                      # a failed lookup is cached too
    @test c.name[i] == w && c.flag[i] === nothing
    @test c.generation == gd.prolog_flag.generation[]
    LK.setPrologFlag(gd, "zz_fb", LK.FT_INTEGER, 1)
    @test c.generation != gd.prolog_flag.generation[]
    f = LK.lookupFlag(gd, w, ld)
    @test f !== nothing && f.i == 1 && c.flag[i] === f
    @test LK.lookupFlag(gd, w, ld) === f

    c.flag[i] = nothing                                             # a hit is answered from the cache, both tables only
    @test LK.lookupFlag(gd, w, ld) === nothing
    @test LK.lookupFlag(gd, w, ld, LK.FF_GLOBAL) === f
    LK.FLAG_CACHE_INVALIDATE(gd)
    @test LK.lookupFlag(gd, w, ld) === f
    @test LK.deletePrologFlag!(gd, w) && LK.lookupFlag(gd, w, ld) === nothing
end

# WHITE BOX: pl-prologflag.c special_flags, find_special_flag, run_flag_setter, V11.0.4 :1822-1957
@testset "the special handling is attached when a flag is made; a setter runs for its own type only" begin
    gd = LK.PL_global_data{_FB}()
    ld = LK.PL_local_data{_FB}(gd)
    special(name) = LK.current_prolog_flag(gd, name, ld).special
    @test special("bounded") === nothing
    s = special("stack_limit")
    @test (s.name, s.type) == ("stack_limit", LK.FT_INTEGER)
    @test LK.flag_getters[s.get] === LK.fget_stack_limit
    @test LK.flag_setters[s.set] === LK.fset_stack_limit
    @test special("system_thread_id").set == 0 && special("occurs_check").get == 0
    @test special("max_table_subgoal_size") == LK.restraint_flag
    @test special("max_rational_size") == LK.arith_flag
    @test special("ci_min_speedup") == LK.ci_flag_special
    @test allunique(s.name for s in LK.special_flags)

    # `string_stack_tripwire` made as an atom flag: the integer setter leaves it alone
    m = LK.MODULE_user(gd)
    k = _fbs("string_stack_tripwire")
    val = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, val, _fbs("foo"))
    f = LK.prolog_flag{_FB}(LK.FT_ATOM, _fbs("bar"))
    f.special = LK.find_special_flag(k)
    before = ld.fli.string_buffers.tripwire = 7
    @test f.special !== nothing && LK.set_flag_value(gd, ld, f, m, k, val)
    @test sym_text(f.a) == "foo" && ld.fli.string_buffers.tripwire == before
end

# WHITE BOX: pl-prologflag.c THREAD SAFETY, set_prolog_flag_unlocked, setPrologFlag, V11.0.4 :2076-2148, :2219-2317
@testset "once a second thread was made a global flag is changed in a copy that replaces it (swipl-devel 8f911f8a6)" begin
    gd = LK.PL_global_data{_FB}()
    ld = LK.PL_local_data{_FB}(gd)
    tab = gd.prolog_flag
    key, val = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    word(name) = LK._atom_word!(ld, _fbs(name))
    get_flag(name) = LK._prolog_flag_table_get(gd, word(name))
    function set_global(name, v)
        LK.PL_put_atom(ld, key, _fbs(name))
        LK.PL_put_atom(ld, val, _fbs(v))
        return LK.set_prolog_flag(gd, ld, key, val, LK.FF_GLOBAL | LK.FT_FROM_VALUE)
    end

    @test set_global("zz_fb", "one")
    f = get_flag("zz_fb")
    @test set_global("zz_fb", "two") && get_flag("zz_fb") === f      # one thread: in place
    @test isempty(tab.retired)

    gd.statistics_threads_created = 2
    nslots = length(tab.entries)
    @test set_global("zz_fb", "three")
    g = get_flag("zz_fb")
    @test g !== f && sym_text(f.a) == "two" && sym_text(g.a) == "three"
    @test collect(tab.retired) == [f] && length(tab.entries) == nslots
    @test count(x -> x === g, tab.entries) == 1 && !any(x -> x === f, tab.entries)
    @test LK.lookupFlag(gd, word("zz_fb"), ld) === g && ld.prolog_flag_table === nothing

    # a value the setter refuses: the flag and the table stay
    o = get_flag("occurs_check")
    @test !set_global("occurs_check", "zz_bad") && get_flag("occurs_check") === o
    LK.PL_clear_exception(ld)
    @test length(tab.retired) == 1

    # setPrologFlag from the host
    LK.setPrologFlag(gd, "zz_fb", LK.FT_ATOM, "four")
    h = get_flag("zz_fb")
    @test h !== g && sym_text(g.a) == "three" && sym_text(h.a) == "four"
    @test collect(tab.retired) == [f, g]

    of(names...) = LK.oneof_t{_FB}(_FB[_fbs(n) for n in names], 1)
    @test LK.oneof_equal(of("a", "b"), of("a", "b")) &&
        !LK.oneof_equal(of("a", "b"), of("a", "c"))
    @test !LK.oneof_equal(of("a"), of("a", "b")) && !LK.oneof_equal(of("a"), nothing)

    gd.statistics_threads_created = 1
    LK.cleanupPrologFlags!(gd, ld)
    @test isempty(tab.retired) && (f.flags & LK.FT_MASK) == LK.FT_INTEGER   # clean_prolog_flag
end

@testset "the rows of the flag commits of 11.0.4, through a program" begin
    gd = LK.PL_global_data{_FB}()
    ld = LK.PL_local_data{_FB}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13s1104a2_swipl.pl"))
    @test st === :ok
    expected = readlines(joinpath(@__DIR__, "test_s13s1104a2_swipl.out"))
    @test !isempty(expected)
    for line in expected
        name, answer = split(line, ' '; limit=2)
        @test "$name $(_fb_row(gd, ld, String(name)))" == "$name $answer"
    end
end
