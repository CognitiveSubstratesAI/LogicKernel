# ORIGINAL: white-box rows of the `O_VALIDATE_API` handle checks of pl-fli.c (PORT-NEXT10: `in_foreign_argv`,
# `in_query_arguments`, `check_term_t`, `check_user_term_t`, `check_functor_t`, `check_atom_t`, `check_dict_key`; src/pl-fli.jl)
# on an unbooted database — no swipl-devel counterpart.
# test/core_lang/test_fli_next10_swipl.jl — swipl cannot be asked for a C call of its foreign interface, so the expected
# values are written from pl-fli.c:140-247 at 18168e629eab (a comment per row names the C line's logic). A bad handle ends the
# process through `PL_api_error` upstream; so does the kernel, here behind the halt seam, and the
# rows read the message. Frames and queries the rows need are made by hand (`pushFrame!`, `pushQuery!`) above the foreign
# frame's top, never allocated through the engine, and unmade at the end of their testset.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
const _CF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_cfa(x::String) = lk_sym(_CF, Symbol(x))

"A fresh engine without a boot and its database, a foreign frame open."
function _n10_engine()
    gd = LK.setupProlog(_CF)
    ld = LK.PL_local_data{_CF}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"The API error for a bad `kind` handle `v` (pl-fli.c:188-238)."
_m(kind, v, why) = "invalid $(kind) $(v) ($(why))"
_e(f, ld, v) = handle_text(() -> f(ld, v), ld)
const _NOFR = "not in any foreign frame"
const _NOATOM = "no valid atom at this index"
const _NOFUN = "no valid functor at this index"
const _OOR, _BAD = "out of range", "bad tag"

"A frame at `base` running the predicate `name/arity` of the system module (P_FOREIGN or not)."
function _n10_frame(gd, ld, name::String, arity::Int, base::Int; foreign::Bool=true)
    def = LK.lookupProcedure(_cfa(name), arity, LK.MODULE_system(gd)).definition
    foreign ? (def.flags |= LK.P_FOREIGN) : (def.flags &= ~LK.P_FOREIGN)
    fr = LK.pushFrame!(ld, base)
    ld.frames[fr].predicate = def
    ld.frames[fr].parent = 0
    return fr
end

@testset "NEXT10 check_term_t / check_user_term_t (pl-fli.c:184-214)" begin
    gd, ld = _n10_engine()
    t = LK.PL_new_term_refs(ld, 1)
    # a reference of the open foreign frame passes both (in_foreign_frame)
    @test _e(LK.check_term_t, ld, t) === nothing
    @test _e(LK.check_user_term_t, ld, t) === nothing
    @test LK.check_term_t(ld, t) === nothing
    @test LK.check_user_term_t(ld, t) === nothing

    # !onStack(local, p): below 0, at lTop and beyond (pl-incl.h:2592; the bound is `<`, not `<=`)
    top = ld.lTop
    for bad in (-1, top, top + 5)
        @test _e(LK.check_term_t, ld, bad) == _m("term_t", bad, _OOR)
        @test _e(LK.check_user_term_t, ld, bad) == _m("term_t", bad, _OOR)
    end
    # the last position below the top is on the stack: the reference `t`
    @test top - 1 == t
    # the bound is the top, not the stack's max: `trim_stack` lowers the max below the top when there is no room left
    # (pl-setup.c: `room > 0 && room < reduce`), and a reference stays good then
    max0 = ld.lMax
    ld.lMax = t
    @test _e(LK.check_term_t, ld, t) === nothing
    @test _e(LK.check_user_term_t, ld, t) === nothing
    ld.lMax = max0
    # position 0 is on the stack too
    @test _e(LK.check_term_t, ld, 0) == _m("term_t", 0, _NOFR)

    # *p == ATOM_term_t_free: a freed reference
    saved = ld.slots[t + 1]
    ld.slots[t + 1] = LK.builtin_atom("term_t_free")
    @test _e(LK.check_term_t, ld, t) == _m("term_t", t, "freed")
    @test _e(LK.check_user_term_t, ld, t) == _m("term_t", t, "freed")
    ld.slots[t + 1] = saved
    @test LK.check_term_t(ld, t) === nothing

    # a position just above the frame's last reference is not on the stack; the next reference puts it there
    p = ld.lTop
    @test _e(LK.check_term_t, ld, p) == _m("term_t", p, _OOR)
    @test _e(LK.check_user_term_t, ld, p) == _m("term_t", p, _OOR)
    t2 = LK.PL_new_term_refs(ld, 1)
    @test t2 == p
    @test LK.check_term_t(ld, p) === nothing
    @test LK.check_user_term_t(ld, p) === nothing
    # the position just below the first reference (the frame's own record) is in no frame
    @test _e(LK.check_term_t, ld, t - 1) == _m("term_t", t - 1, _NOFR)

    # check_term_t also takes a foreign predicate's argument, check_user_term_t does not (only in_foreign_frame)
    b = ld.lTop
    fr = _n10_frame(gd, ld, "n10_fa", 2, b)
    ld.environment_frame = fr
    a0, a1 = LK.argFrameP(b, 0), LK.argFrameP(b, 1)
    ld.lTop = a1 + 1                                        # the frame is on the stack
    @test LK.check_term_t(ld, a0) === nothing
    @test LK.check_term_t(ld, a1) === nothing
    @test _e(LK.check_user_term_t, ld, a0) == _m("term_t", a0, _NOFR)
    @test _e(LK.check_term_t, ld, a1 + 1) == _m("term_t", a1 + 1, _OOR)
    ld.environment_frame = 0
    ld.nframes = 0
end

@testset "NEXT10 in_foreign_argv (pl-fli.c:140-153)" begin
    gd, ld = _n10_engine()
    b = ld.lTop
    a0, a1, a2 = LK.argFrameP(b, 0), LK.argFrameP(b, 1), LK.argFrameP(b, 2)
    # no frame at all
    @test !LK.in_foreign_argv(ld, a0)
    fr = _n10_frame(gd, ld, "n10_fa", 2, b)
    ld.environment_frame = fr
    @test LK.in_foreign_argv(ld, a0)                       # p >= argFrameP(fr, 0)
    @test LK.in_foreign_argv(ld, a1)
    @test !LK.in_foreign_argv(ld, a2)                      # p < argFrameP(fr, arity): the end is exclusive
    @test !LK.in_foreign_argv(ld, a0 - 1)                  # below the arguments, above the frame: (Word)fr < p stops
    # a Prolog predicate's arguments are not a foreign predicate's
    ld.nframes = 0
    fr = _n10_frame(gd, ld, "n10_pa", 2, b; foreign=false)
    ld.environment_frame = fr
    @test !LK.in_foreign_argv(ld, a0)
    @test !LK.in_foreign_argv(ld, a1)
    ld.environment_frame = 0
    ld.nframes = 0
end

@testset "NEXT10 in_query_arguments (pl-fli.c:170-182)" begin
    gd, ld = _n10_engine()
    b = ld.lTop
    a0, a1, a2 = LK.argFrameP(b, 0), LK.argFrameP(b, 1), LK.argFrameP(b, 2)
    @test !LK.in_query_arguments(ld, a1)                   # no query
    fr = _n10_frame(gd, ld, "n10_qa", 2, b)
    qi = LK.pushQuery!(ld, b - 20)
    ld.queries[qi].frame = fr
    ld.queries[qi].parent = 0
    ld.query = qi
    # as pl-fli.c:174: `p > argFrameP(fr, 0)` — the FIRST argument is not counted, the later ones are
    @test !LK.in_query_arguments(ld, a0)
    @test LK.in_query_arguments(ld, a1)
    @test !LK.in_query_arguments(ld, a2)                   # p < argFrameP(fr, arity)
    @test !LK.in_query_arguments(ld, b)
    # the check_term_t path through a query's argument
    ld.lTop = a2                                            # the frame is on the stack
    @test LK.check_term_t(ld, a1) === nothing
    @test _e(LK.check_term_t, ld, a0) == _m("term_t", a0, _NOFR)
    ld.query = 0
    ld.nqueries = 0
    ld.nframes = 0
end

@testset "NEXT10 check_functor_t (pl-fli.c:216-227)" begin
    gd, ld = _n10_engine()
    f = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _cfa("n10f")), 2)
    @test LK.check_functor_t(ld, f) === nothing
    # an atom word has the wrong tag
    aw = LK._atom_word!(ld, _cfa("n10f"))
    @test _e(LK.check_functor_t, ld, aw) == _m("functor_t", aw, _BAD)
    @test _e(LK.check_functor_t, ld, UInt64(0)) == _m("functor_t", 0, _BAD)
    # index > highest is out of range; index == highest passes the range test and is a hole (the test is `>`)
    mk(i) = (UInt64(i) << (LK.LMASK_BITS + LK.F_ARITY_BITS)) | (LK.TAG_ATOM | LK.STG_GLOBAL)
    high = ld.functors.highest
    @test _e(LK.check_functor_t, ld, mk(high + 1)) == _m("functor_t", mk(high + 1), _OOR)
    @test _e(LK.check_functor_t, ld, mk(high)) ==
        _m("functor_t", mk(high), _NOFUN)
    @test _e(LK.check_functor_t, ld, mk(0)) ==
        _m("functor_t", mk(0), _NOFUN)
    # a functor record without VALID_F
    fd = LK.fetchFunctorArray(ld.functors, LK.indexFunctor(f))
    fd.flags &= ~LK.VALID_F
    @test _e(LK.check_functor_t, ld, f) == _m("functor_t", f, _NOFUN)
    fd.flags |= LK.VALID_F
    @test LK.check_functor_t(ld, f) === nothing
end

@testset "NEXT10 check_atom_t / check_dict_key (pl-fli.c:229-247)" begin
    gd, ld = _n10_engine()
    a = LK._atom_word!(ld, _cfa("n10atom"))
    @test LK.check_atom_t(ld, a) === nothing
    # a functor word and a tagged integer have the wrong tag
    f = LK.lookupFunctorDef(ld.functors, a, 1)
    @test _e(LK.check_atom_t, ld, f) == _m("atom_t", f, _BAD)
    ti = (UInt64(5) << LK.LMASK_BITS) | LK.TAG_INTEGER | LK.STG_INLINE
    @test _e(LK.check_atom_t, ld, ti) == _m("atom_t", ti, _BAD)
    # index > highest is out of range; index == highest passes the range test and is no valid atom (the test is `>`)
    high = @atomic ld.atoms.highest
    out = LK.MK_ATOM(UInt64(high + 1))
    @test _e(LK.check_atom_t, ld, out) == _m("atom_t", out, _OOR)
    at = LK.MK_ATOM(UInt64(high))
    @test _e(LK.check_atom_t, ld, at) == _m("atom_t", at, _NOATOM)
    # the reference word: a valid atom passes; one neither valid nor pre-destroy fails; pre-destroy passes
    x = LK.atomValue(ld.atoms, a)
    r = @atomic x.references
    @test LK.ATOM_IS_VALID(r)
    @atomic x.references = UInt32(0)
    @test _e(LK.check_atom_t, ld, a) == _m("atom_t", a, _NOATOM)
    @atomic x.references = LK.ATOM_DESTROY_REFERENCE                                    # destroy alone is not pre-destroy
    @test _e(LK.check_atom_t, ld, a) == _m("atom_t", a, _NOATOM)
    @atomic x.references = LK.ATOM_RESERVED_REFERENCE                                   # reserved alone is not either
    @test _e(LK.check_atom_t, ld, a) == _m("atom_t", a, _NOATOM)
    @atomic x.references = LK.ATOM_DESTROY_REFERENCE | LK.ATOM_RESERVED_REFERENCE      # ATOM_PRE_DESTROY_REFERENCE
    @test LK.check_atom_t(ld, a) === nothing
    @atomic x.references = r
    @test LK.check_atom_t(ld, a) === nothing

    # check_dict_key: as pl-fli.c:243-247, the check is made when the key IS a tagged integer (and so fails: the
    # integer is no atom); an atom word is not checked at all, not even an out-of-range one
    @test _e(LK.check_dict_key, ld, ti) == _m("atom_t", ti, _BAD)
    @test LK.check_dict_key(ld, a) === nothing
    @test LK.check_dict_key(ld, out) === nothing
end
