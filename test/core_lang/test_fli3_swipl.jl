# ORIGINAL: white-box rows of FLI3 (src/pl-fli.jl): the API stubs `<name>_api` of pl-fli.c (PL_free_term_ref and the 16 stubs of the
# pieces S1 and S2) over the gate of FLI2 (pl-fli.h `validateAPI`, `valid_term_t`, `valid_user_term_t`, `valid_functor_t`)
# on an unbooted database — no swipl-devel counterpart for a C call.
# test/core_lang/test_fli3_swipl.jl — what swipl 10.1.20 can answer is asked of it: the getter values of the tables below were read
# from the pin build (libswipl 18168e62, `PL_initialise` then each `PL_get_*` on a term made by `PL_put_*`, run 2026-12-11 through
# python ctypes, every `restype` set to c_bool). A stub is its LD form once the gate has run, so each row asks two things: the
# stub returns what its LD form returns on the same handle, and the value is the one swipl answered. A bad handle ends the
# process through `PL_api_error` in swipl; so does the kernel, here behind the halt seam, and the
# rows read the message (the three texts of `valid_term_t`, FLI2's and NEXT10's rows hold the
# wording of each check). Where a row differs from swipl on purpose the kernel's answer is pinned and swipl's written beside it.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
const _F3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_f3a(x::String) = lk_sym(_F3, Symbol(x))

"A fresh engine without a boot and its database, a foreign frame open."
function _f3_engine()
    gd = LK.setupProlog(_F3)
    ld = LK.PL_local_data{_F3}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

# every error these rows ask for is `PL_api_error` (pl-fli.c `api_error`, pl-init.c `vsysError("API", …)`): the text after its prefix
"The text of the API error `f` ends the process with (`handle_text`, test/fatal_seam.jl), or `nothing` when it returns."
_f3_err(f, ld) = handle_text(f, ld)

# the three messages of `valid_term_t` (pl-fli.c), for the handle `t`
_f3_range(t) = "invalid term_t $t (out of range)"
_f3_freed(t) = "invalid term_t $t (freed)"
_f3_noframe(t) = "invalid term_t $t (not in any foreign frame)"

"A frame at `base` running the foreign predicate `name/arity` of the system module."
function _f3_frame(gd, ld, name::String, arity::Int, base::Int)
    def = LK.lookupProcedure(_f3a(name), arity, LK.MODULE_system(gd)).definition
    def.flags |= LK.P_FOREIGN
    fr = LK.pushFrame!(ld, base)
    ld.frames[fr].predicate = def
    ld.frames[fr].parent = 0
    return fr
end

const _F3_ON = (ld) -> LK.setPrologFlagMask!(ld, LK.PLFLAG_VALIDATE_API)
const _F3_OFF = (ld) -> LK.clearPrologFlagMask!(ld, LK.PLFLAG_VALIDATE_API)

"Equality of two answers: `nothing`, a tuple element by element, a number by `===`, a term by `lk_eq`."
function _f3_eq(a, b)::Bool
    (a === nothing || b === nothing) && return a === b
    a isa Tuple && return b isa Tuple && length(a) == length(b) &&
           all(_f3_eq(x, y) for (x, y) in zip(a, b))
    (a isa Number || b isa Number) && return a === b
    return lk_eq(a, b)
end

"A new term reference holding the atom `x`."
function _f3_atom(ld, x::String)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_atom(ld, t, _f3a(x))
    return t
end

"A new term reference holding the integer `i`."
function _f3_int(ld, i::Int)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_int64(ld, t, i)
    return t
end

"The functor word of `name/arity`."
_f3_fd(ld, name::String, arity::Int) =
    LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _f3a(name)), arity)

"A new term reference holding `name(args...)` over the term references `args`."
function _f3_cmp(ld, name::String, args::Int...)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_cons_functor(ld, t, _f3_fd(ld, name, length(args)), args...)
    return t
end

"A new term reference holding the list `[h]`."
function _f3_list1(ld, h::Int)
    nil = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_nil(ld, nil)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_cons_list(ld, t, h, nil)
    return t
end

"The name (text) and arity of the term reference `t`, or `nothing`."
function _f3_na(ld, t::Int)
    na = LK.PL_get_name_arity(ld, t)
    na === nothing && return nothing
    return (String(lk_name(na[1])), na[2])
end

# the eight single-handle getters of the value table, the LD form and its stub, in the order of the rows' tuples
const _F3_LD = (LK.PL_get_bool, LK.PL_get_stdbool, LK.PL_get_integer, LK.PL_get_long,
    LK.PL_get_int64, LK.PL_get_uint64_ex, LK.PL_get_intptr, LK.PL_get_pointer)
const _F3_API = (LK.PL_get_bool_api, LK.PL_get_stdbool_api, LK.PL_get_integer_api,
    LK.PL_get_long_api,
    LK.PL_get_int64_api, LK.PL_get_uint64_ex_api, LK.PL_get_intptr_api,
    LK.PL_get_pointer_api)
const _F3_NAMES = (
    "bool", "stdbool", "integer", "long", "int64", "uint64_ex", "intptr", "pointer"
)
# every stub that takes one handle and checks it as a term reference: the ten getters, copy and reset (free checks a user handle)
const _F3_ONE = (
    "PL_get_bool_api" => LK.PL_get_bool_api, "PL_get_stdbool_api" => LK.PL_get_stdbool_api,
    "PL_get_atom_api" => LK.PL_get_atom_api, "PL_get_integer_api" => LK.PL_get_integer_api,
    "PL_get_long_api" => LK.PL_get_long_api, "PL_get_int64_api" => LK.PL_get_int64_api,
    "PL_get_uint64_ex_api" => LK.PL_get_uint64_ex_api,
    "PL_get_intptr_api" => LK.PL_get_intptr_api,
    "PL_get_pointer_api" => LK.PL_get_pointer_api,
    "PL_get_name_arity_sz_api" => LK.PL_get_name_arity_sz_api,
    "PL_copy_term_ref_api" => LK.PL_copy_term_ref_api,
    "PL_reset_term_refs_api" => LK.PL_reset_term_refs_api,
    "PL_free_term_ref_api" => LK.PL_free_term_ref_api
)

@testset "FLI3 getter stubs: the value of swipl 10.1.20 and of the LD form" begin
    gd, ld = _f3_engine()
    _F3_ON(ld)
    n = nothing
    S = :skip       # a cell the row leaves out: swipl answers in a form the kernel does not take
    U(x) = UInt64(x)
    # (label, handle, (bool, stdbool, integer, long, int64, uint64_ex, intptr, pointer)); `nothing` is "the call fails"; uint64_ex
    # raises when it fails (type_error, domain_error or instantiation_error), the other getters never do
    h_true = _f3_atom(ld, "true")
    h_on = _f3_atom(ld, "on")
    h_false = _f3_atom(ld, "false")
    h_off = _f3_atom(ld, "off")
    h_foo = _f3_atom(ld, "foo")
    h_var = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_variable(ld, h_var)
    h_flt = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_float(ld, h_flt, 1.5)
    h_nil = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_nil(ld, h_nil)
    h_a = _f3_atom(ld, "a")
    h_b = _f3_atom(ld, "b")
    h_fab = _f3_cmp(ld, "f", h_a, h_b)
    h_la = _f3_list1(ld, h_a)
    rows = [
        ("true", h_true, (true, true, n, n, n, n, n, n)),
        ("on", h_on, (true, true, n, n, n, n, n, n)),
        ("false", h_false, (false, false, n, n, n, n, n, n)),
        ("off", h_off, (false, false, n, n, n, n, n, n)),
        ("1", _f3_int(ld, 1), (true, true, 1, 1, 1, U(1), 1, 1)),
        # swipl 10.1.20: PL_get_pointer(0) is FALSE; the kernel's PL_get_pointer is PL_get_int64 and answers 0 (a known difference,
        # pinned below, the cell is left out here)
        ("0", _f3_int(ld, 0), (false, false, 0, 0, 0, U(0), 0, S)),
        ("2", _f3_int(ld, 2), (n, n, 2, 2, 2, U(2), 2, 2)),
        ("5", _f3_int(ld, 5), (n, n, 5, 5, 5, U(5), 5, 5)),
        ("-5", _f3_int(ld, -5), (n, n, -5, -5, -5, n, -5, S)),
        (
            "2147483647",
            _f3_int(ld, 2147483647),
            (
                n,
                n,
                2147483647,
                2147483647,
                2147483647,
                U(2147483647),
                2147483647,
                2147483647
            )
        ),
        (
            "2147483648",
            _f3_int(ld, 2147483648),
            (n, n, n, 2147483648, 2147483648, U(2147483648), 2147483648, 2147483648)
        ),
        (
            "-2147483649",
            _f3_int(ld, -2147483649),
            (n, n, n, -2147483649, -2147483649, n, -2147483649, S)
        ),
        (
            "typemax(Int64)",
            _f3_int(ld, typemax(Int64)),
            (
                n,
                n,
                n,
                typemax(Int64),
                typemax(Int64),
                U(typemax(Int64)),
                typemax(Int64),
                typemax(Int64)
            )
        ),
        (
            "typemin(Int64)",
            _f3_int(ld, typemin(Int64)),
            (n, n, n, typemin(Int64), typemin(Int64), n, typemin(Int64), S)
        ),
        ("foo", h_foo, (n, n, n, n, n, n, n, n)),
        ("X", h_var, (n, n, n, n, n, n, n, n)),
        ("1.5", h_flt, (n, n, n, n, n, n, n, n)),
        ("f(a,b)", h_fab, (n, n, n, n, n, n, n, n)),
        ("[]", h_nil, (n, n, n, n, n, n, n, n)),
        ("[a]", h_la, (n, n, n, n, n, n, n, n))
    ]
    for (label, h, want) in rows
        for i in 1:8
            got = _F3_API[i](ld, h)
            raised = ld.exception_term != 0
            LK.PL_clear_exception(ld)
            ref = _F3_LD[i](ld, h)
            LK.PL_clear_exception(ld)
            @test _f3_eq(got, ref)                                  # the stub is its LD form
            want[i] === S || @test got === want[i]                  # and swipl's value
            if i == 6                                               # PL_get_uint64_ex raises exactly when it fails
                @test raised == (want[6] === nothing)
            else
                @test !raised                                       # the other getters raise nothing
            end
        end
    end
    # PL_get_pointer(0): the kernel answers 0 (an address of 0 is a valid int64 to PL_get_int64); swipl 10.1.20 answers false
    @test LK.PL_get_pointer_api(ld, rows[6][2]) === 0
    # the signed rows' pointer cells: the kernel reads the int64, swipl the two's complement of the address; stub == LD form
    for k in (9, 12, 14)
        @test LK.PL_get_pointer_api(ld, rows[k][2]) === LK.PL_get_pointer(ld, rows[k][2])
    end
    # PL_get_atom: foo and [] are atoms; a number, a variable, a compound, a list cell are not
    for (h, isatom) in
        ((h_foo, true), (h_nil, true), (h_true, true), (_f3_int(ld, 5), false),
        (h_var, false),
        (h_flt, false), (h_fab, false), (h_la, false))
        got = LK.PL_get_atom_api(ld, h)
        @test _f3_eq(got, LK.PL_get_atom(ld, h))
        @test (got !== nothing) == isatom
    end
    @test lk_eq(LK.PL_get_atom_api(ld, h_foo), _f3a("foo"))
    # PL_get_name_arity_sz: foo -> (foo,0), f(a,b) -> (f,2), foo(1) -> (foo,1), [a] -> ('[|]',2); a number, a variable, [] and a float fail
    h_foo1 = _f3_cmp(ld, "foo", _f3_int(ld, 1))
    for (h, want) in
        ((h_foo, ("foo", 0)), (h_fab, ("f", 2)), (h_foo1, ("foo", 1)), (h_la, ("[|]", 2)),
        (_f3_int(ld, 5), nothing), (h_var, nothing), (h_nil, nothing), (h_flt, nothing))
        got = LK.PL_get_name_arity_sz_api(ld, h)
        @test _f3_eq(got, LK.PL_get_name_arity(ld, h))
        if got === nothing
            (@test want === nothing)
        else
            (@test (String(lk_name(got[1])), got[2]) == want)
        end
    end
end

@testset "FLI3 a bad handle: the gate of every one-handle stub" begin
    gd, ld = _f3_engine()
    t = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_atom(ld, t, _f3a("x1"))
    LK.PL_put_atom(ld, t + 1, _f3a("x2"))
    LK.PL_put_atom(ld, t + 2, _f3a("x3"))
    LK.PL_free_term_ref(ld, t + 1)                       # a middle handle: freed, its slot holds term_t_free
    @test ld.slots[t + 2] == LK.builtin_atom("term_t_free")
    p = ld.lTop                                          # above the frame's last reference
    top0 = ld.lTop
    _F3_ON(ld)
    for (name, f) in _F3_ONE
        @test _f3_err(() -> f(ld, -1), ld) == _f3_range(-1)
        @test _f3_err(() -> f(ld, t + 1), ld) == _f3_freed(t + 1)
        @test _f3_err(() -> f(ld, p), ld) == _f3_range(p)
        @test ld.lTop == top0                            # a bad handle edits nothing
    end
    # the good handles pass the gate (each result is the LD form's, the getters rows above)
    for (name, f) in _F3_ONE
        name in (
            "PL_copy_term_ref_api",
            "PL_reset_term_refs_api",
            "PL_free_term_ref_api",
            "PL_get_uint64_ex_api"
        ) && continue
        @test _f3_err(() -> f(ld, t), ld) === nothing
    end
    # the gate closed: a freed handle is no error; swipl 10.1.20 (validate_api false): PL_get_atom of a freed handle returns true
    # (the slot holds the atom term_t_free)
    _F3_OFF(ld)
    for (name, f) in _F3_ONE
        name in (
            "PL_copy_term_ref_api",
            "PL_reset_term_refs_api",
            "PL_free_term_ref_api",
            "PL_get_uint64_ex_api"
        ) && continue
        @test _f3_err(() -> f(ld, t + 1), ld) === nothing
    end
    @test LK.PL_get_atom_api(ld, t + 1) !== nothing
    @test _f3_eq(LK.PL_get_atom_api(ld, t + 1), LK.PL_get_atom(ld, t + 1))
end

@testset "FLI3 PL_free_term_ref and PL_free_term_ref_api (pl-fli.c:517-557)" begin
    gd, ld = _f3_engine()
    f = ld.fliframes[ld.fli_context]
    @test f.no_free_before == -1
    base = f.base + LK.SIZEOF_FLIFRAME
    t = LK.PL_new_term_refs(ld, 3)
    for k in 0:2
        LK.PL_put_atom(ld, t + k, _f3a("fr$(k)"))
    end
    s0 = f.size
    @test ld.lTop == t + 3
    _F3_ON(ld)
    # the top handle: lTop and the frame's size drop, nothing is marked
    @test LK.PL_free_term_ref_api(ld, t + 2) === nothing
    @test ld.lTop == t + 2
    @test f.size == s0 - 1
    @test f.no_free_before == -1
    # a handle below the top: marked freed, lTop and size stay, the smallest freed index is kept
    @test LK.PL_free_term_ref_api(ld, t) === nothing
    @test ld.slots[t + 1] == LK.builtin_atom("term_t_free")
    @test ld.lTop == t + 2
    @test f.size == s0 - 1
    @test f.no_free_before == t - base
    # a freed handle is bad (checked as a user handle: a freed one first), and a failed call leaves the frame as it was
    @test _f3_err(() -> LK.PL_free_term_ref_api(ld, t), ld) == _f3_freed(t)
    @test _f3_err(() -> LK.PL_free_term_ref_api(ld, -1), ld) ==
        _f3_range(-1)
    @test _f3_err(() -> LK.PL_free_term_ref_api(ld, ld.lTop), ld) ==
        _f3_range(ld.lTop)
    @test ld.lTop == t + 2 && f.size == s0 - 1 && f.no_free_before == t - base
    # the gate closed: a freed middle handle is freed again with no check
    _F3_OFF(ld)
    @test _f3_err(() -> LK.PL_free_term_ref_api(ld, t), ld) === nothing
    @test ld.slots[t + 1] == LK.builtin_atom("term_t_free")
    # no_free_before keeps the SMALLER index: a higher handle freed after a lower one leaves it ...
    _F3_ON(ld)
    LK.PL_open_foreign_frame(ld)
    f2 = ld.fliframes[ld.fli_context]
    b2 = f2.base + LK.SIZEOF_FLIFRAME
    u = LK.PL_new_term_refs(ld, 4)
    @test f2.no_free_before == -1
    LK.PL_free_term_ref_api(ld, u + 1)
    @test f2.no_free_before == u + 1 - b2
    LK.PL_free_term_ref_api(ld, u + 2)
    @test f2.no_free_before == u + 1 - b2
    # ... and a lower handle freed after a higher one lowers it
    LK.PL_free_term_ref_api(ld, u)
    @test f2.no_free_before == u - b2
    @test ld.lTop == u + 4 && f2.size == 4
    # in a new frame, the higher handle first
    LK.PL_open_foreign_frame(ld)
    f3 = ld.fliframes[ld.fli_context]
    b3 = f3.base + LK.SIZEOF_FLIFRAME
    w = LK.PL_new_term_refs(ld, 4)
    LK.PL_free_term_ref_api(ld, w + 2)
    @test f3.no_free_before == w + 2 - b3
    LK.PL_free_term_ref_api(ld, w + 1)
    @test f3.no_free_before == w + 1 - b3
    # the LD form frees what the stub frees (the same handle in the same state)
    LK.PL_free_term_ref(ld, w + 3)
    @test ld.lTop == w + 3 && f3.size == 3
end

@testset "FLI3 PL_reset_term_refs_api and PL_copy_term_ref_api (pl-fli.c:639-650)" begin
    gd, ld = _f3_engine()
    f = ld.fliframes[ld.fli_context]
    base = f.base + LK.SIZEOF_FLIFRAME
    t = LK.PL_new_term_refs(ld, 4)
    for k in 0:3
        LK.PL_put_atom(ld, t + k, _f3a("rs$(k)"))
    end
    _F3_ON(ld)
    # copy: a new handle at the old lTop, reading as the original does, the frame one larger
    top0 = ld.lTop
    s0 = f.size
    c = LK.PL_copy_term_ref_api(ld, t + 1)
    @test c == top0
    @test ld.lTop == top0 + 1
    @test f.size == s0 + 1
    @test lk_eq(LK.PL_get_atom(ld, c), _f3a("rs1"))
    @test _f3_err(() -> LK.PL_copy_term_ref_api(ld, -1), ld) ==
        _f3_range(-1)
    @test ld.lTop == top0 + 1
    # reset: lTop is the handle afterwards, the size follows; a bad one leaves both
    @test LK.PL_reset_term_refs_api(ld, t + 2) === nothing
    @test ld.lTop == t + 2
    @test f.size == t + 2 - base
    @test _f3_err(() -> LK.PL_reset_term_refs_api(ld, -1), ld) ==
        _f3_range(-1)
    @test ld.lTop == t + 2 && f.size == t + 2 - base
    # the gate closed: the LD form's own work with no check
    _F3_OFF(ld)
    @test LK.PL_reset_term_refs_api(ld, t + 1) === nothing
    @test ld.lTop == t + 1
    @test f.size == t + 1 - base
    c2 = LK.PL_copy_term_ref_api(ld, t)
    @test c2 == t + 1
    @test lk_eq(LK.PL_get_atom(ld, c2), _f3a("rs0"))
end

@testset "FLI3 PL_new_functor_sz_api (pl-fli.c:753-757)" begin
    gd, ld = _f3_engine()
    a = _f3a("f3_fn")
    f2 = LK.PL_new_functor_sz_api(ld, a, 2)
    @test f2 === LK.PL_new_functor_sz(ld, a, 2)
    @test lk_eq(LK.PL_functor_name(ld, f2), a)
    @test LK.PL_functor_arity_sz(ld, f2) == 2
    f0 = LK.PL_new_functor_sz_api(ld, a, 0)
    @test f0 !== f2
    @test LK.PL_functor_arity_sz(ld, f0) == 0
    # the gate is not read: the call is the same with validate_api on and off
    _F3_ON(ld)
    @test LK.PL_new_functor_sz_api(ld, a, 2) === f2
    _F3_OFF(ld)
    @test LK.PL_new_functor_sz_api(ld, a, 2) === f2
    # the functor table is built first when it is not (pl-fli.c: `if ( !GD->initialised ) initFunctors()`): a table released by
    # cleanupFunctors is rebuilt by the stub, which then makes the functor
    gd2, ld2 = _f3_engine()
    LK.cleanupFunctors(ld2.functors)
    @test ld2.functors.table.buckets == 0
    g = LK.PL_new_functor_sz_api(ld2, a, 3)
    @test ld2.functors.table.buckets != 0
    @test lk_eq(LK.PL_functor_name(ld2, g), a)
    @test LK.PL_functor_arity_sz(ld2, g) == 3
end

@testset "FLI3 PL_cons_functor_api (pl-fli.c:1511-1522)" begin
    gd, ld = _f3_engine()
    x = _f3_atom(ld, "cx")
    y = _f3_atom(ld, "cy")
    h = LK.PL_new_term_refs(ld, 1)
    fd0 = _f3_fd(ld, "g", 0)
    fd1 = _f3_fd(ld, "g", 1)
    fd2 = _f3_fd(ld, "g", 2)
    _F3_ON(ld)
    # a good call builds what the LD form builds, arity 0, 1 and 2
    @test LK.PL_cons_functor_api(ld, h, fd0) === true
    @test _f3_na(ld, h) == ("g", 0)
    @test LK.PL_cons_functor_api(ld, h, fd1, x) === true
    @test _f3_na(ld, h) == ("g", 1)
    @test LK.PL_cons_functor_api(ld, h, fd2, x, y) === true
    @test _f3_na(ld, h) == ("g", 2)
    r = LK.PL_new_term_refs(ld, 1)
    LK.PL_cons_functor(ld, r, fd2, x, y)
    @test _f3_na(ld, r) == ("g", 2)
    ar = LK.PL_new_term_refs(ld, 1)
    for (i, want) in ((1, "cx"), (2, "cy"))
        @test LK._PL_get_arg(ld, i, h, ar)
        @test lk_eq(LK.PL_get_atom(ld, ar), _f3a(want))
    end
    # the order of the checks: h first, then fd; a bad h with a good fd says h, a good h with a bad fd says fd, both bad says h
    atomword = LK._atom_word!(ld, _f3a("cx"))
    @test _f3_err(() -> LK.PL_cons_functor_api(ld, -1, fd1, x), ld) ==
        _f3_range(-1)
    @test _f3_err(() -> LK.PL_cons_functor_api(ld, h, atomword, x), ld) ==
        "invalid functor_t $(atomword) (bad tag)"
    @test _f3_err(() -> LK.PL_cons_functor_api(ld, -1, atomword, x), ld) ==
        _f3_range(-1)
    p = ld.lTop
    @test _f3_err(() -> LK.PL_cons_functor_api(ld, p, atomword, x), ld) ==
        _f3_range(p)
    # the gate closed: a freed h is built into without a check
    LK.PL_free_term_ref(ld, x)                           # y and h lie above x: x becomes a freed middle handle
    fh = x
    @test ld.slots[fh + 1] == LK.builtin_atom("term_t_free")
    @test _f3_err(() -> LK.PL_cons_functor_api(ld, fh, fd1, y), ld) ==
        _f3_freed(fh)
    _F3_OFF(ld)
    @test LK.PL_cons_functor_api(ld, fh, fd1, y) === true
    @test _f3_na(ld, fh) == ("g", 1)
end

@testset "FLI3 PL_cons_list_api (pl-fli.c:1574-1580)" begin
    gd, ld = _f3_engine()
    hd = _f3_atom(ld, "lh")
    tl = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_nil(ld, tl)
    l = LK.PL_new_term_refs(ld, 1)
    _F3_ON(ld)
    @test LK.PL_cons_list_api(ld, l, hd, tl) === true
    @test _f3_na(ld, l) == ("[|]", 2)
    h2 = LK.PL_new_term_refs(ld, 1)
    t2 = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_get_list(ld, l, h2, t2)
    @test lk_eq(LK.PL_get_atom(ld, h2), _f3a("lh"))
    @test lk_eq(LK.PL_get_atom(ld, t2), LK.mk_nil(_F3))
    # the order of the checks: l, then head, then tail; the message names the first bad one
    @test _f3_err(() -> LK.PL_cons_list_api(ld, -1, -2, -3), ld) ==
        _f3_range(-1)
    @test _f3_err(() -> LK.PL_cons_list_api(ld, l, -2, -3), ld) ==
        _f3_range(-2)
    @test _f3_err(() -> LK.PL_cons_list_api(ld, l, hd, -3), ld) ==
        _f3_range(-3)
    @test _f3_err(() -> LK.PL_cons_list_api(ld, -1, hd, tl), ld) ==
        _f3_range(-1)
    @test _f3_err(() -> LK.PL_cons_list_api(ld, l, -2, tl), ld) ==
        _f3_range(-2)
    # a freed head is bad with the gate open and used as it is with the gate closed
    LK.PL_free_term_ref(ld, hd)                          # hd is below tl: a freed middle handle
    @test _f3_err(() -> LK.PL_cons_list_api(ld, l, hd, tl), ld) ==
        _f3_freed(hd)
    _F3_OFF(ld)
    @test LK.PL_cons_list_api(ld, l, hd, tl) === true
    @test _f3_na(ld, l) == ("[|]", 2)
end

@testset "FLI3 a foreign predicate's argument is a term_t, no user term_t" begin
    gd, ld = _f3_engine()
    t = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, t, _f3a("ax"))
    LK.PL_put_atom(ld, t + 1, _f3a("ay"))
    # pl-fli.c `in_foreign_argv` walks the parent frames until one is below the reference (`if ( (Word)fr < p ) break`,
    # pl-incl.h parentFrame): the fake frame needs a parent below `t`, one with no predicate
    pfr = LK.pushFrame!(ld, t - 1)
    ld.frames[pfr].predicate = nothing
    ld.frames[pfr].parent = 0
    b = ld.lTop
    fr = _f3_frame(gd, ld, "f3_fa", 2, b)
    ld.frames[fr].parent = pfr
    ld.environment_frame = fr
    a0 = LK.argFrameP(b, 0)
    ld.lTop = LK.argFrameP(b, 2)                         # the frame is on the stack
    LK.PL_put_int64(ld, a0, 5)
    _F3_ON(ld)
    # every plain check passes the handle, and each getter answers as its LD form does (5: integer-valued getters read 5)
    for (name, f) in _F3_ONE
        name in
        ("PL_copy_term_ref_api", "PL_reset_term_refs_api", "PL_free_term_ref_api") &&
            continue
        @test _f3_err(() -> f(ld, a0), ld) === nothing
    end
    for i in 1:8
        @test _f3_eq(_F3_API[i](ld, a0), _F3_LD[i](ld, a0))
    end
    @test LK.PL_get_integer_api(ld, a0) == 5
    # PL_free_term_ref checks a USER handle: the argument is none
    @test _f3_err(() -> LK.PL_free_term_ref_api(ld, a0), ld) ==
        _f3_noframe(a0)
    # PL_reset_term_refs checks a plain handle: the argument passes, and the top is lowered to it
    size0 = ld.fliframes[ld.fli_context].size
    @test LK.PL_reset_term_refs_api(ld, a0) === nothing
    @test ld.lTop == a0
    ld.lTop = LK.argFrameP(b, 2)
    ld.fliframes[ld.fli_context].size = size0
    # PL_copy_term_ref checks a plain handle
    top0 = ld.lTop
    c = LK.PL_copy_term_ref_api(ld, a0)
    @test c == top0
    @test LK.PL_get_integer(ld, c) == 5
    # PL_cons_functor and PL_cons_list check h and l as plain handles: an argument is built into
    fd2 = _f3_fd(ld, "h", 2)
    @test LK.PL_cons_functor_api(ld, a0, fd2, t, t + 1) === true
    @test _f3_na(ld, a0) == ("h", 2)
    @test LK.PL_cons_list_api(ld, a0, t, t + 1) === true
    @test _f3_na(ld, a0) == ("[|]", 2)
    ld.environment_frame = 0
    ld.nframes = 0
end
