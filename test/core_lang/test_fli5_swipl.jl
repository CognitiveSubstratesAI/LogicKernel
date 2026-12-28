# ORIGINAL: white-box rows of FLI6 (src/pl-fli.jl): the API stubs `<name>_api` of pl-fli.c, the rest of piece S4 and PL_put_term of S5
# (PL_is_functor, PL_is_atomic, PL_is_number, PL_put_variable, PL_put_atom, PL_put_int64, PL_put_integer, PL_put_term) over the gate
# of FLI2 (pl-fli.h `validateAPI`, `valid_term_t`, `valid_user_term_t`, `valid_atom_t`) on an unbooted database — no swipl-devel
# counterpart for a C call.
# test/core_lang/test_fli5_swipl.jl — what swipl 10.1.20 can answer is asked of it: the values of the tables below were read from
# the pin build (libswipl 18168e62, `PL_initialise`, a term made by `PL_put_*` / `PL_cons_*`, then each function, run 2026-12-11
# through python ctypes, every `restype` set to c_bool). A stub is its LD form once the gate has run, so each row asks two things:
# the stub returns what its LD form returns on the same handle, and the value is the one swipl answered. A bad handle ends the
# process through `PL_api_error` in swipl; so does the kernel, here behind the halt seam, and the rows
# read the message (the three texts of `valid_term_t`, "invalid atom_t N (bad tag|out of range)";
# FLI2's, FLI3's and NEXT10's rows hold the wording of each check). The functor word `f` of `PL_is_functor` is NOT checked by
# upstream's stub (pl-fli.c:2937): a word that is no functor answers false here (the guard of `PL_is_functor_api`); swipl's own
# answer for such a word was not asked (it compares the word with the functor word of the term, so false as well).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
const _F5 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_f5a(x::String) = lk_sym(_F5, Symbol(x))

"A fresh engine without a boot and its database, a foreign frame open."
function _f5_engine()
    gd = LK.setupProlog(_F5)
    ld = LK.PL_local_data{_F5}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

# every error these rows ask for is `PL_api_error` (pl-init.c `vsysError("API", …)`): the text after its prefix
"The text of the API error `f` ends the process with (`handle_text`, test/fatal_seam.jl), or `nothing` when it returns."
_f5_err(f, ld) = handle_text(f, ld)

# the three messages of `valid_term_t` (pl-fli.c), for the handle `t`
_f5_range(t) = "invalid term_t $t (out of range)"
_f5_freed(t) = "invalid term_t $t (freed)"
_f5_noframe(t) = "invalid term_t $t (not in any foreign frame)"

"A frame at `base` running the foreign predicate `name/arity` of the system module."
function _f5_frame(gd, ld, name::String, arity::Int, base::Int)
    def = LK.lookupProcedure(_f5a(name), arity, LK.MODULE_system(gd)).definition
    def.flags |= LK.P_FOREIGN
    fr = LK.pushFrame!(ld, base)
    ld.frames[fr].predicate = def
    ld.frames[fr].parent = 0
    return fr
end

const _F5_ON = (ld) -> LK.setPrologFlagMask!(ld, LK.PLFLAG_VALIDATE_API)
const _F5_OFF = (ld) -> LK.clearPrologFlagMask!(ld, LK.PLFLAG_VALIDATE_API)

"A new term reference holding the atom `x`."
function _f5_atom(ld, x::String)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_atom(ld, t, _f5a(x))
    return t
end

"A new term reference holding `[]`."
function _f5_nil(ld)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_nil(ld, t)
    return t
end

"A new term reference holding a fresh variable."
function _f5_var(ld)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_variable(ld, t)
    return t
end

"A new term reference holding the integer `i`."
function _f5_int(ld, i::Int)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_int64(ld, t, i)
    return t
end

"The functor word of `name/arity`."
_f5_fd(ld, name::String, arity::Int) =
    LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _f5a(name)), arity)

"A new term reference holding `name(args...)` over the term references `args`."
function _f5_cmp(ld, name::String, args::Int...)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_cons_functor(ld, t, _f5_fd(ld, name, length(args)), args...)
    return t
end

"A new term reference holding the list `[h]`."
function _f5_list1(ld, h::Int)
    nil = _f5_nil(ld)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_cons_list(ld, t, h, nil)
    return t
end

"The terms of the tables, as `(label, handle)` rows, in swipl's order of the python script."
function _f5_terms(ld)
    h_a = _f5_atom(ld, "a")
    h_b = _f5_atom(ld, "b")
    h_flt = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_float(ld, h_flt, 1.5)
    return [
        ("foo", _f5_atom(ld, "foo")),
        ("[]", _f5_nil(ld)),
        ("X", _f5_var(ld)),
        ("1", _f5_int(ld, 1)),
        ("1.5", h_flt),
        ("max", _f5_int(ld, typemax(Int))),
        ("f(a,b)", _f5_cmp(ld, "f", h_a, h_b)),
        ("[a]", _f5_list1(ld, h_a)),
        ("g(a)", _f5_cmp(ld, "g", h_a))
    ]
end

# every stub that checks its first handle as a term reference; each takes (ld, handle, a valid user's handle, a functor word)
const _F5_ONE = (
    "PL_is_functor_api" => (ld, h, x, fd) -> LK.PL_is_functor_api(ld, h, fd),
    "PL_is_atomic_api" => (ld, h, x, fd) -> LK.PL_is_atomic_api(ld, h),
    "PL_is_number_api" => (ld, h, x, fd) -> LK.PL_is_number_api(ld, h),
    "PL_put_int64_api" => (ld, h, x, fd) -> LK.PL_put_int64_api(ld, h, 3),
    "PL_put_integer_api" => (ld, h, x, fd) -> LK.PL_put_integer_api(ld, h, 3),
    "PL_put_term_api(t2)" => (ld, h, x, fd) -> LK.PL_put_term_api(ld, x, h)
)

@testset "FLI5 PL_is_atomic_api and PL_is_number_api: the value of swipl 10.1.20 and of the LD form" begin
    gd, ld = _f5_engine()
    rows = _f5_terms(ld)
    T, F = true, false
    # swipl 10.1.20 (label: PL_is_atomic, PL_is_number); pl-fli.c:2977 (isAtomic), 2986 (PL_is_number)
    want = Dict(
        "foo" => (T, F), "[]" => (T, F), "X" => (F, F), "1" => (T, T), "1.5" => (T, T),
        "max" => (T, T),
        "f(a,b)" => (F, F), "[a]" => (F, F), "g(a)" => (F, F)
    )
    _F5_ON(ld)
    for (label, h) in rows
        @test LK.PL_is_atomic_api(ld, h) === want[label][1]
        @test LK.PL_is_atomic_api(ld, h) === LK.PL_is_atomic(ld, h)
        @test LK.PL_is_number_api(ld, h) === want[label][2]
        @test LK.PL_is_number_api(ld, h) === LK.PL_is_number(ld, h)
    end
    # the gate closed: the same answers (a stub is its LD form)
    _F5_OFF(ld)
    for (label, h) in rows
        @test LK.PL_is_atomic_api(ld, h) === want[label][1]
        @test LK.PL_is_number_api(ld, h) === want[label][2]
    end
end

@testset "FLI5 PL_is_functor_api (pl-fli.c:2937-2946)" begin
    gd, ld = _f5_engine()
    rows = _f5_terms(ld)
    fds = [
        ("foo/0", _f5_fd(ld, "foo", 0)), ("f/2", _f5_fd(ld, "f", 2)),
        ("f/1", _f5_fd(ld, "f", 1)),
        ("g/1", _f5_fd(ld, "g", 1)), ("'[|]'/2", _f5_fd(ld, "[|]", 2)),
        ("a/0", _f5_fd(ld, "a", 0))
    ]
    # swipl 10.1.20, the row of each term over (foo/0, f/2, f/1, g/1, '[|]'/2, a/0): only a compound with that functor is true,
    # an atom is no `name/0` (hasFunctor needs isTerm(w))
    want = Dict(
        "foo" => (0, 0, 0, 0, 0, 0), "[]" => (0, 0, 0, 0, 0, 0), "X" => (0, 0, 0, 0, 0, 0),
        "1" => (0, 0, 0, 0, 0, 0),
        "1.5" => (0, 0, 0, 0, 0, 0), "max" => (0, 0, 0, 0, 0, 0),
        "f(a,b)" => (0, 1, 0, 0, 0, 0),
        "[a]" => (0, 0, 0, 0, 1, 0), "g(a)" => (0, 0, 0, 1, 0, 0)
    )
    _F5_ON(ld)
    for (label, h) in rows
        for (i, (fname, fd)) in enumerate(fds)
            got = LK.PL_is_functor_api(ld, h, fd)
            @test got === (want[label][i] == 1)
        end
    end
    # the most recent functor (its index is the table's highest) is found, and a compound built over it is true
    h_a = _f5_atom(ld, "a")
    h_b = _f5_atom(ld, "b")
    ld.functors.free = nothing      # else it takes the index of a functor the collector took at the start-up (create_functor)
    fd_new = _f5_fd(ld, "newest_f5", 2)
    h_new = LK.PL_new_term_refs(ld, 1)
    LK.PL_cons_functor(ld, h_new, fd_new, h_a, h_b)
    # `highest` is the highest index + 1
    @test LK.indexFunctor(fd_new) == ld.functors.highest - 1
    @test LK.PL_is_functor_api(ld, h_new, fd_new) === true
    # a word that is no functor answers false (upstream compares the word and does not check it): the atom word of `f`, the
    # word 0, f/2's own index and arity bits under an atom's tag, a functor tag with index 0, and one with an index beyond the
    # table (same arity bits as f/2)
    h_f = rows[7][2]
    f2 = fds[2][2]
    shift = LK.LMASK_BITS + LK.F_ARITY_BITS
    fz = UInt64(LK.TAG_ATOM | LK.STG_GLOBAL) | (UInt64(2) << LK.LMASK_BITS)         # tag of a functor, index 0, arity 2
    fbig = f2 + (UInt64(ld.functors.highest + 5 - LK.indexFunctor(f2)) << shift)
    fa = f2 & ~LK.STG_MASK                                   # f/2's index and arity bits under the tag of an atom
    @test LK.isAtomW(fa) && !LK.isFunctor(fa)
    for bad in (LK._atom_word!(ld, _f5a("f")), UInt64(0), fa, fz, fbig)
        @test LK.PL_is_functor_api(ld, h_f, bad) === false
    end
    @test LK.indexFunctor(fbig) > ld.functors.highest
    # the order: `t` is checked, `f` is not, with the gate open
    @test _f5_err(() -> LK.PL_is_functor_api(ld, -1, f2), ld) ==
        _f5_range(-1)
    @test _f5_err(() -> LK.PL_is_functor_api(ld, -1, fbig), ld) ==
        _f5_range(-1)
    @test _f5_err(() -> LK.PL_is_functor_api(ld, h_f, fbig), ld) === nothing
    # the gate closed: a freed handle is read as its slot holds (the atom term_t_free), with no error
    _F5_OFF(ld)
    h_x = _f5_atom(ld, "x")
    _f5_atom(ld, "above")                                    # h_x is below the top
    LK.PL_free_term_ref(ld, h_x)
    @test _f5_err(() -> LK.PL_is_functor_api(ld, h_x, f2), ld) === nothing
    @test LK.PL_is_functor_api(ld, h_x, f2) === LK.PL_is_functor(ld, h_x, _f5a("f"), 2)
    @test LK.PL_is_functor_api(ld, h_f, f2) === true
end

@testset "FLI5 PL_put_variable_api (pl-fli.c:3034-3039)" begin
    gd, ld = _f5_engine()
    h_foo = _f5_atom(ld, "foo")
    h_one = _f5_int(ld, 1)
    _F5_ON(ld)
    # swipl 10.1.20: a handle that held an atom or an integer is a variable after PL_put_variable
    @test LK.PL_is_atom(ld, h_foo)
    @test LK.PL_put_variable_api(ld, h_foo) === true
    @test LK.PL_is_variable(ld, h_foo)
    @test !LK.PL_is_atom(ld, h_foo)
    @test LK.PL_put_variable_api(ld, h_one) === true
    @test LK.PL_is_variable(ld, h_one)
    # `t` is the user's handle: out of range, freed and a handle above the frame's top are refused, with the message
    t3 = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_atom(ld, t3, _f5a("p1"))
    LK.PL_put_atom(ld, t3 + 1, _f5a("p2"))
    LK.PL_put_atom(ld, t3 + 2, _f5a("p3"))
    LK.PL_free_term_ref(ld, t3 + 1)                          # a middle handle: freed
    p = ld.lTop
    @test _f5_err(() -> LK.PL_put_variable_api(ld, -1), ld) ==
        _f5_range(-1)
    @test _f5_err(() -> LK.PL_put_variable_api(ld, t3 + 1), ld) ==
        _f5_freed(t3 + 1)
    @test _f5_err(() -> LK.PL_put_variable_api(ld, p), ld) ==
        _f5_range(p)
    @test LK.PL_is_atom(ld, t3 + 2)                          # a refused call edits nothing
    # the gate closed: no check, the freed handle is written
    _F5_OFF(ld)
    @test LK.PL_put_variable_api(ld, t3 + 1) === true
    @test LK.PL_is_variable(ld, t3 + 1)
end

@testset "FLI5 PL_put_atom_api (pl-fli.c:3043-3049)" begin
    gd, ld = _f5_engine()
    t = LK.PL_new_term_refs(ld, 2)
    w_zz = LK._atom_word!(ld, _f5a("zz"))
    _F5_ON(ld)
    # swipl 10.1.20: PL_put_atom then PL_get_atom gives the same atom, and PL_is_atom is true
    @test LK.PL_put_atom_api(ld, t, w_zz) === true
    @test lk_eq(LK.PL_get_atom(ld, t), _f5a("zz"))
    @test LK.PL_is_atom(ld, t)
    @test LK.PL_put_atom(ld, t + 1, _f5a("zz")) === true
    @test ld.slots[t + 1] == ld.slots[t + 2]                 # the stub put what the LD form put
    # the checks, in upstream's order: t (the user's handle), then the atom
    badw = UInt64(0)                                         # tag of a variable: no atom
    outw = LK.MK_ATOM(UInt64((@atomic ld.atoms.highest) + 100))        # an atom tag with an index beyond the table
    @test _f5_err(() -> LK.PL_put_atom_api(ld, -1, w_zz), ld) ==
        _f5_range(-1)
    @test _f5_err(() -> LK.PL_put_atom_api(ld, t, badw), ld) ==
        "invalid atom_t $(badw) (bad tag)"
    @test _f5_err(() -> LK.PL_put_atom_api(ld, t, outw), ld) ==
        "invalid atom_t $(outw) (out of range)"
    @test _f5_err(() -> LK.PL_put_atom_api(ld, -1, badw), ld) ==
        _f5_range(-1)
    @test lk_eq(LK.PL_get_atom(ld, t), _f5a("zz"))           # a refused call edits nothing
    # a freed handle is refused as the user's handle
    t3 = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, t3, _f5a("p1"))
    LK.PL_put_atom(ld, t3 + 1, _f5a("p2"))
    LK.PL_free_term_ref(ld, t3)                              # below the top: freed
    @test _f5_err(() -> LK.PL_put_atom_api(ld, t3, w_zz), ld) == _f5_freed(t3)
    # the gate closed: no check at all, the word is stored as it is (the last row: the slot is restored after)
    _F5_OFF(ld)
    @test LK.PL_put_atom_api(ld, t3, w_zz) === true
    @test lk_eq(LK.PL_get_atom(ld, t3), _f5a("zz"))
    @test _f5_err(() -> LK.PL_put_atom_api(ld, t, badw), ld) === nothing
    @test ld.slots[t + 1] == badw
    LK.PL_put_atom(ld, t, _f5a("zz"))
end

@testset "FLI5 PL_put_int64_api and PL_put_integer_api (pl-fli.c:3237, 3256)" begin
    gd, ld = _f5_engine()
    _F5_ON(ld)
    # swipl 10.1.20: PL_put_int64 / PL_put_integer return true and PL_get_int64 reads the value back, which is a number and atomic
    for i in (0, -1, 1 << 40, 1 << 62, typemax(Int), typemin(Int))
        t = LK.PL_new_term_refs(ld, 2)
        @test LK.PL_put_int64_api(ld, t, i) === true
        @test LK.PL_get_int64(ld, t) == i
        @test LK.PL_is_number(ld, t) && LK.PL_is_atomic(ld, t)
        @test LK.PL_put_integer_api(ld, t + 1, i) === true
        @test LK.PL_get_int64(ld, t + 1) == i
        @test LK.PL_is_number(ld, t + 1) && LK.PL_is_atomic(ld, t + 1)
    end
    # `t` is checked as a plain handle, not as the user's: a handle above the frame's top and a freed one are refused
    t3 = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_atom(ld, t3, _f5a("p1"))
    LK.PL_put_atom(ld, t3 + 1, _f5a("p2"))
    LK.PL_put_atom(ld, t3 + 2, _f5a("p3"))
    LK.PL_free_term_ref(ld, t3 + 1)
    p = ld.lTop
    for f in (LK.PL_put_int64_api, LK.PL_put_integer_api)
        @test _f5_err(() -> f(ld, -1, 5), ld) == _f5_range(-1)
        @test _f5_err(() -> f(ld, t3 + 1, 5), ld) == _f5_freed(t3 + 1)
        @test _f5_err(() -> f(ld, p, 5), ld) == _f5_range(p)
        @test lk_eq(LK.PL_get_atom(ld, t3 + 2), _f5a("p3"))   # a refused call edits nothing
    end
    # the gate closed: the freed handle takes the integer
    _F5_OFF(ld)
    @test LK.PL_put_int64_api(ld, t3 + 1, 9) === true
    @test LK.PL_get_int64(ld, t3 + 1) == 9
    @test LK.PL_put_integer_api(ld, t3 + 1, 10) === true
    @test LK.PL_get_int64(ld, t3 + 1) == 10
end

@testset "FLI5 PL_put_term_api (pl-fli.c:3362-3368)" begin
    gd, ld = _f5_engine()
    rows = _f5_terms(ld)
    f2 = _f5a("f")
    _F5_ON(ld)
    # swipl 10.1.20 (label: PL_is_variable, PL_is_atom, PL_is_list, PL_is_number, PL_is_functor f/2) of the copy
    want = Dict(
        "foo" => (0, 1, 0, 0, 0), "[]" => (0, 0, 1, 0, 0), "X" => (1, 0, 0, 0, 0),
        "1" => (0, 0, 0, 1, 0),
        "1.5" => (0, 0, 0, 1, 0), "max" => (0, 0, 0, 1, 0), "f(a,b)" => (0, 0, 0, 0, 1),
        "[a]" => (0, 0, 1, 0, 0),
        "g(a)" => (0, 0, 0, 0, 0)
    )
    for (label, h) in rows
        t1 = LK.PL_new_term_refs(ld, 2)
        @test LK.PL_put_term_api(ld, t1, h) === true
        @test LK.PL_put_term(ld, t1 + 1, h) === true
        got = (
            LK.PL_is_variable(ld, t1), LK.PL_is_atom(ld, t1), LK.PL_is_list(ld, t1),
            LK.PL_is_number(ld, t1),
            LK.PL_is_functor(ld, t1, f2, 2)
        )
        @test got == map(==(1), want[label])
        @test ld.slots[t1 + 1] == ld.slots[t1 + 2]            # the stub put what the LD form put
    end
    # the checks, in upstream's order: t1 (the user's handle), then t2 (a term reference)
    h = rows[1][2]
    @test _f5_err(() -> LK.PL_put_term_api(ld, -1, -2), ld) ==
        _f5_range(-1)
    @test _f5_err(() -> LK.PL_put_term_api(ld, h, -2), ld) == _f5_range(-2)
    @test _f5_err(() -> LK.PL_put_term_api(ld, -1, h), ld) == _f5_range(-1)
    # a freed t1 or t2: refused with the gate open, used as it is with the gate closed
    t2 = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, t2, _f5a("gone"))
    LK.PL_put_atom(ld, t2 + 1, _f5a("keep"))
    LK.PL_free_term_ref(ld, t2)                              # below the top: freed
    @test _f5_err(() -> LK.PL_put_term_api(ld, t2, h), ld) == _f5_freed(t2)
    @test _f5_err(() -> LK.PL_put_term_api(ld, t2 + 1, t2), ld) ==
        _f5_freed(t2)
    @test lk_eq(LK.PL_get_atom(ld, t2 + 1), _f5a("keep"))     # a refused call edits nothing
    _F5_OFF(ld)
    @test LK.PL_put_term_api(ld, t2, h) === true
    @test lk_eq(LK.PL_get_atom(ld, t2), _f5a("foo"))
end

@testset "FLI5 a bad handle: the gate of every stub that checks its first handle" begin
    gd, ld = _f5_engine()
    t = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_atom(ld, t, _f5a("x1"))
    LK.PL_put_atom(ld, t + 1, _f5a("x2"))
    LK.PL_put_atom(ld, t + 2, _f5a("x3"))
    LK.PL_free_term_ref(ld, t + 1)                           # a middle handle: freed, its slot holds term_t_free
    @test ld.slots[t + 2] == LK.builtin_atom("term_t_free")
    x = LK.PL_new_term_refs(ld, 1)                           # a user's handle for the closures
    LK.PL_put_atom(ld, x, _f5a("ux"))
    fd = _f5_fd(ld, "f", 2)
    p = ld.lTop                                              # above the frame's last reference
    top0 = ld.lTop
    _F5_ON(ld)
    for (name, f) in _F5_ONE
        @test _f5_err(() -> f(ld, -1, x, fd), ld) == _f5_range(-1)
        @test _f5_err(() -> f(ld, t + 1, x, fd), ld) == _f5_freed(t + 1)
        @test _f5_err(() -> f(ld, p, x, fd), ld) ==
            _f5_range(p)
        @test ld.lTop == top0                                # a bad handle edits nothing
    end
    # the good handles pass the gate
    for (name, f) in _F5_ONE
        @test _f5_err(() -> f(ld, t, x, fd), ld) === nothing
    end
    # the gate closed: a freed handle is no error (the slot holds the atom term_t_free, a text atom)
    _F5_OFF(ld)
    @test LK.PL_is_atomic_api(ld, t + 1) === LK.PL_is_atomic(ld, t + 1)
    @test LK.PL_is_number_api(ld, t + 1) === false
    # the put functions of the list write into the slot, so they come last
    for (name, f) in _F5_ONE
        @test _f5_err(() -> f(ld, t + 1, x, fd), ld) === nothing
    end
end

@testset "FLI5 a foreign predicate's argument is a term_t, no user term_t" begin
    gd, ld = _f5_engine()
    t = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, t, _f5a("ax"))
    LK.PL_put_atom(ld, t + 1, _f5a("ay"))
    fd = _f5_fd(ld, "f", 2)
    w_ab = LK._atom_word!(ld, _f5a("ab"))
    b = ld.lTop
    fr = _f5_frame(gd, ld, "f5_fa", 2, b)
    ld.environment_frame = fr
    a0 = LK.argFrameP(b, 0)
    ld.lTop = LK.argFrameP(b, 2)                             # the frame is on the stack
    LK.PL_put_int64(ld, a0, 5)
    _F5_ON(ld)
    # every plain check passes the argument, and each stub answers as its LD form does
    for (name, f) in _F5_ONE
        @test _f5_err(() -> f(ld, a0, t, fd), ld) === nothing
    end
    @test LK.PL_is_atomic_api(ld, a0) === true
    @test LK.PL_is_number_api(ld, a0) === true
    @test LK.PL_is_functor_api(ld, a0, fd) === false
    # PL_put_variable, PL_put_atom (its `t`) and PL_put_term (its `t1`) check the user's handle: an argument is none
    @test _f5_err(() -> LK.PL_put_variable_api(ld, a0), ld) ==
        _f5_noframe(a0)
    @test _f5_err(() -> LK.PL_put_atom_api(ld, a0, w_ab), ld) ==
        _f5_noframe(a0)
    @test _f5_err(() -> LK.PL_put_term_api(ld, a0, t), ld) ==
        _f5_noframe(a0)
    # PL_put_int64 and PL_put_integer check a plain handle (upstream's valid_term_t): an argument is written
    @test LK.PL_put_int64_api(ld, a0, 7) === true
    @test LK.PL_get_int64(ld, a0) == 7
    @test LK.PL_put_integer_api(ld, a0, 8) === true
    @test LK.PL_get_int64(ld, a0) == 8
    # PL_put_term's `t2` is a plain handle: an argument is read
    @test LK.PL_put_term_api(ld, t, a0) === true
    @test LK.PL_get_int64(ld, t) == 8
    ld.environment_frame = 0
    ld.nframes = 0
end
