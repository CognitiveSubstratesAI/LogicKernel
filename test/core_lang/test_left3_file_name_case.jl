# ORIGINAL: LK-ONLY — LEFT3 of pl-prologflag.c: setFileNameCaseHandlingName and setFileNameCaseHandling (src/os/pl-prologflag.jl).
# allow-new-artifact: LEFT3, the test of the two pl-prologflag.c setters the INIT2b piece wrote (evidence/LEFT3/handoff.md)
# test/core_lang/test_left3_file_name_case.jl — what LEFT3 added, checked on the code (pin 18168e62):
#   * `setFileNameCaseHandlingName(name)` (pl-prologflag.c:641-660): `case_sensitive` sets PLFLAG_FILE_CASE and
#     PLFLAG_FILE_CASE_PRESERVING; `case_preserving` sets PLFLAG_FILE_CASE_PRESERVING and clears PLFLAG_FILE_CASE;
#     `case_insensitive` clears both; any other name answers false and writes nothing.
#   * `setFileNameCaseHandling(a)` (c:662-673): the name of the atom goes to the function above; a false answer is
#     `PL_error(NULL, 0, NULL, ERR_DOMAIN, ATOM_file_name_case_handling, value)` with `value` holding the atom.
#   * `set_flag_value` (c:1407-1408) calls it for the key `file_name_case_handling`. The flag is FF_READONLY (c:2546), so
#     Prolog never reaches the setter: the test reaches it through `set_prolog_flag(gd, ld, key, value, FF_FORCE)`
#     (`check_flag_write_access` lets FF_FORCE through) and checks that without FF_FORCE the flag is refused.
# Expected values are written by hand from the C text: swipl cannot be asked (read-only flag, no `-D` after start).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_sym(name::Symbol) = LK.mk_sym(_P, name)

function _db()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    return gd, ld
end

"The two file-name case bits of the engine's mask: (case, preserving)."
_bits(ld) =
    (
        LK.truePrologFlag(ld, LK.PLFLAG_FILE_CASE),
        LK.truePrologFlag(ld, LK.PLFLAG_FILE_CASE_PRESERVING)
    )

"Put the two bits to `(c, p)` through the mask writers."
function _put_bits!(ld, c::Bool, p::Bool)
    if c
        LK.setPrologFlagMask!(ld, LK.PLFLAG_FILE_CASE)
    else
        LK.clearPrologFlagMask!(ld, LK.PLFLAG_FILE_CASE)
    end
    if p
        LK.setPrologFlagMask!(ld, LK.PLFLAG_FILE_CASE_PRESERVING)
    else
        LK.clearPrologFlagMask!(ld, LK.PLFLAG_FILE_CASE_PRESERVING)
    end
    return nothing
end

"The mask with the two file-name case bits cleared: what the setters must leave alone."
_rest(ld) =
    ld.prolog_flag_mask & ~(
        LK.prologFlagMask(LK.PLFLAG_FILE_CASE) |
        LK.prologFlagMask(LK.PLFLAG_FILE_CASE_PRESERVING)
    )

"A term reference holding the atom `a`."
function _ref(ld, a)
    r = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_atom(ld, r, a)
    return r
end

"The term as text: atoms by name, compounds `f(a,b)`."
function _enc(t)::String
    k = kind(t)
    k === SYM && return sym_text(t)
    k === GND && return string(lk_value(t))
    return _enc(child(t, 1)) * "(" *
           join([_enc(child(t, i)) for i in 2:nchildren(t)], ",") * ")"
end

"The formal part of the error pending in `ld` as text (`none` when nothing is pending); the exception is cleared."
function _error(ld)::String
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return "none"
    t = lk_answer(ld, ex)
    LK.PL_clear_exception(ld)
    return _enc(child(t, 2))                                    # error(Formal, Context)
end

# the three names, each with the bits (case, preserving) it leaves: c:641-660
const _NAMES = [
    ("case_sensitive", (true, true)),
    ("case_preserving", (false, true)),
    ("case_insensitive", (false, false))
]
const _BEFORE = [(c, p) for c in (false, true) for p in (false, true)]

@testset "l01 setFileNameCaseHandlingName: each name from each of the four starting states" begin
    gd, ld = _db()
    for (name, want) in _NAMES, (c, p) in _BEFORE
        _put_bits!(ld, c, p)
        rest = _rest(ld)
        @test LK.setFileNameCaseHandlingName(ld, name) === true
        @test _bits(ld) == want
        @test _rest(ld) == rest                                 # no other bit moves
    end
end

@testset "l02 setFileNameCaseHandlingName: another name answers false and writes nothing" begin
    gd, ld = _db()
    for name in (
        "",
        "case",
        "Case_Sensitive",
        "case_sensitive ",
        "case_insensitive_",
        "sensitive",
        "true"
    )
        for (c, p) in _BEFORE
            _put_bits!(ld, c, p)
            mask = ld.prolog_flag_mask
            @test LK.setFileNameCaseHandlingName(ld, name) === false
            @test ld.prolog_flag_mask == mask
        end
    end
end

@testset "l03 setFileNameCaseHandling: the atom's name reaches the name setter" begin
    gd, ld = _db()
    for (name, want) in _NAMES, (c, p) in _BEFORE
        _put_bits!(ld, c, p)
        rest = _rest(ld)
        @test LK.setFileNameCaseHandling(ld, _sym(Symbol(name))) === true
        @test _bits(ld) == want
        @test _rest(ld) == rest
        @test LK.PL_exception(ld, 0) == 0                       # no error on the good path
    end
end

@testset "l04 setFileNameCaseHandling: another atom is domain_error(file_name_case_handling, A), mask kept" begin
    gd, ld = _db()
    for name in (:foo, :case_sensitiv, :Case_Preserving, :insensitive)
        for (c, p) in _BEFORE
            _put_bits!(ld, c, p)
            mask = ld.prolog_flag_mask
            @test LK.setFileNameCaseHandling(ld, _sym(name)) === false
            @test _error(ld) == "domain_error(file_name_case_handling,$(name))"
            @test ld.prolog_flag_mask == mask
        end
    end
end

@testset "l05 set_prolog_flag with FF_FORCE reaches the setter; without it the read-only flag is refused" begin
    gd, ld = _db()
    key = _ref(ld, _sym(:file_name_case_handling))
    k = _sym(:file_name_case_handling)
    for (name, want) in _NAMES
        _put_bits!(ld, true, true)
        v = _ref(ld, _sym(Symbol(name)))
        @test LK.set_prolog_flag(gd, ld, key, v, LK.FF_FORCE) === true
        @test _bits(ld) == want                                 # the setter ran
        @test sym_text(LK.current_prolog_flag_atom(gd, k)) == String(name)   # and the value is stored (atoms compare by text: the alt types forbid ==)
    end

    # an atom the setter refuses: the error is the setter's, the stored value and the bits stay
    _put_bits!(ld, false, true)
    v = _ref(ld, _sym(:case_insensitive))
    @test LK.set_prolog_flag(gd, ld, key, v, LK.FF_FORCE) === true
    bad = _ref(ld, _sym(:nonsense))
    @test LK.set_prolog_flag(gd, ld, key, bad, LK.FF_FORCE) === false
    @test _error(ld) == "domain_error(file_name_case_handling,nonsense)"
    @test sym_text(LK.current_prolog_flag_atom(gd, k)) == "case_insensitive"
    @test _bits(ld) == (false, false)

    # no FF_FORCE: permission_error(modify, flag, file_name_case_handling) before any setter runs
    _put_bits!(ld, true, true)
    v2 = _ref(ld, _sym(:case_insensitive))
    @test LK.set_prolog_flag(gd, ld, key, v2, UInt32(0)) === false
    @test _error(ld) == "permission_error(modify,flag,file_name_case_handling)"
    @test _bits(ld) == (true, true)
end
