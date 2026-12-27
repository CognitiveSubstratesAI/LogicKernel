# ORIGINAL: white-box rows of S13DIVFLI (src/pl-fli.jl against pl-fli.c of 10.1.20), on an unbooted database: the parts of the
# foreign interface that no Prolog goal of swipl reaches. Every expected value is read from the C function named in the
# testset (`git show 18168e629eab:src/pl-fli.c`); swipl itself cannot be asked for them.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
const _DF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_dfa(x::String) = lk_sym(_DF, Symbol(x))

"A fresh engine without a boot and its database, a foreign frame open."
function _df_engine()
    gd = LK.setupProlog(_DF)
    ld = LK.PL_local_data{_DF}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"The handle and the reason of the API error `f` raises (`<handle> (<reason>)`, the end of its message; FLI5's rows hold the whole one), or `nothing` when it returns."
function _df_err(f, ld)
    text = handle_text(f, ld)
    text === nothing && return nothing
    r = match(r"^\w+ \w+_t (\S+ \(.*\))$", text)
    return r === nothing ? "other: $text" : String(r[1])
end

"A term reference to the list of `xs`, ended by what term reference `tail` holds."
function _df_list(ld, xs, tail)
    l = LK.PL_new_term_ref(ld)
    e = LK.PL_new_term_ref(ld)
    LK.PL_put_term(ld, l, tail)
    for x in reverse(xs)
        LK.PL_put_int64(ld, e, Int64(x))
        LK.PL_cons_list(ld, l, e, l)
    end
    return l
end

@testset "PL_skip_list with a tail (pl-fli.c:2747)" begin
    _, ld = _df_engine()
    nil = LK.PL_new_term_ref(ld)
    LK.PL_put_nil(ld, nil)
    v = LK.PL_new_term_ref(ld)
    tail = LK.PL_new_term_ref(ld)
    # a proper list: the tail is []
    LK.PL_put_int64(ld, tail, 99)                           # setVar(*t2): what it held is gone
    @test LK.PL_skip_list(ld, _df_list(ld, [1, 2, 3], nil), tail) == (LK.PL_LIST, 3)
    @test LK.PL_get_nil(ld, tail)
    # a partial list: the tail reference shares its variable
    l = _df_list(ld, [1, 2], v)
    @test LK.PL_skip_list(ld, l, tail) == (LK.PL_PARTIAL_LIST, 2)
    @test LK.PL_is_variable(ld, tail)
    @test LK.PL_unify_int64(ld, tail, 7)
    @test LK.PL_skip_list(ld, l) == (LK.PL_NOT_A_LIST, 2)
    @test LK.PL_skip_list(ld, l, tail) == (LK.PL_NOT_A_LIST, 2)
    @test LK.PL_get_int64(ld, tail) == 7
    # the empty list in the reference itself
    @test LK.PL_skip_list(ld, nil, tail) == (LK.PL_LIST, 0)
    @test LK.PL_get_nil(ld, tail)
    # an unbound local variable: with a tail `*t` is a reference when it is tested (unify_ptrs of two local variables)
    u = LK.PL_new_term_ref(ld)
    @test LK.PL_skip_list(ld, u) == (LK.PL_PARTIAL_LIST, 0)
    @test LK.PL_skip_list(ld, u, tail) == (LK.PL_NOT_A_LIST, 0)
    @test LK.PL_unify_int64(ld, tail, 8)
    @test LK.PL_get_int64(ld, u) == 8
    # a tail that is no user's reference
    ld.slots[tail + 1] = LK.word(LK.builtin_atom("term_t_free"))
    @test _df_err(() -> LK.PL_skip_list_api(ld, nil, tail), ld) == "$tail (freed)"
end

"The number of string buffers in use."
_df_depth(ld) = ld.fli.string_buffers.top

@testset "PL_get_list_nchars, PL_get_list_chars and their buffer (pl-fli.c:2126, :2155)" begin
    _, ld = _df_engine()
    nil = LK.PL_new_term_ref(ld)
    LK.PL_put_nil(ld, nil)
    l = _df_list(ld, [0x68, 0x69], nil)
    for f in (LK.PL_get_list_nchars, LK.PL_get_list_chars)
        d = _df_depth(ld)
        @test f(ld, l) == UInt8[0x68, 0x69]                                 # BUF_DISCARDABLE: no entry
        @test _df_depth(ld) == d
        @test f(ld, l, UInt32(LK.BUF_MALLOC)) == UInt8[0x68, 0x69]
        @test _df_depth(ld) == d
        @test f(ld, l, UInt32(LK.BUF_STACK)) == UInt8[0x68, 0x69]           # the entry stays, the caller's mark releases it
        @test _df_depth(ld) == d + 1
        @test f(ld, l, UInt32(LK.BUF_STACK | LK.BUF_MALLOC)) == UInt8[0x68, 0x69]
        @test _df_depth(ld) == d + 1                                        # unfindBuffer
        @test f(ld, _df_list(ld, [0x100], nil), UInt32(LK.BUF_STACK)) === nothing
        @test _df_depth(ld) == d + 1
    end
end

@testset "PL_unify_float compares by value (pl-fli.c:3825)" begin
    _, ld = _df_engine()
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_float(ld, t, 1.5)
    @test LK.PL_get_float(ld, t) == 1.5
    @test LK.PL_unify_float(ld, t, 1.5)
    @test !LK.PL_unify_float(ld, t, 2.5)
    # C's ==: the zeros are equal, a NaN equals nothing
    LK.PL_put_float(ld, t, -0.0)
    @test LK.PL_unify_float(ld, t, 0.0)
    @test signbit(LK.PL_get_float(ld, t))
    LK.PL_put_float(ld, t, NaN)
    @test !LK.PL_unify_float(ld, t, NaN)
    LK.PL_put_variable(ld, t)
    @test LK.PL_unify_float(ld, t, NaN)
    @test isnan(LK.PL_get_float(ld, t))
    # isFloat(*p): an integer, an atom and a compound are none
    LK.PL_put_int64(ld, t, 1)
    @test !LK.PL_unify_float(ld, t, 1.0)
    LK.PL_put_atom(ld, t, _dfa("a"))
    @test !LK.PL_unify_float(ld, t, 1.0)
    LK.PL_cons_list(ld, t, t, t)
    @test !LK.PL_unify_float(ld, t, 1.0)
end

"A frame at `base` running the foreign predicate `df_pred/arity` of the system module, as FLI5's rows make it."
function _df_frame(gd, ld, arity::Int, base::Int)
    def = LK.lookupProcedure(_dfa("df_pred"), arity, LK.MODULE_system(gd)).definition
    def.flags |= LK.P_FOREIGN
    fr = LK.pushFrame!(ld, base)
    ld.frames[fr].predicate = def
    ld.frames[fr].parent = 0
    return fr
end

@testset "PL_clear_foreign_exception reports and drops the exception (pl-fli.c:5058)" begin
    gd, ld = _df_engine()
    out = IOBuffer()
    t = LK.PL_new_term_ref(ld)                              # in the foreign frame, below the predicate's
    LK.PL_put_atom(ld, t, _dfa("df_ball"))
    fr = _df_frame(gd, ld, 1, ld.lTop)
    ld.lTop = LK.argFrameP(ld.frames[fr].base, 1)
    old = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    for s in (LK._std_stream(ld, out, LK.SIO_OUTPUT), nothing)
        LK.PL_raise_exception(ld, t)
        @test LK.PL_exception(ld, 0) != 0
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
        ld.S__iob[LK.SNO_USER_ERROR + 1] = s
        LK.PL_clear_foreign_exception(ld, fr)
        s === nothing || LK.Sflush(s)
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
        @test LK.PL_exception(ld, 0) == 0
    end
    # one report: the engine without the stream wrote none
    text = String(take!(out))
    @test count("did not clear exception:\n\t", text) == 1
    @test startswith(text, "Thread $(LK.PL_thread_self(ld)) (")
    @test occursin("): foreign predicate ", text) && occursin("df_pred/1 did not", text)
    @test endswith(text, "df_ball\n")
end

@testset "bindForeign keeps the flags of a predicate predefined from a saved state (pl-fli.c:5121)" begin
    gd, ld = _df_engine()
    m = LK.MODULE_user(gd)
    def = LK.lookupProcedure(_dfa("df_saved"), 1, m).definition
    # no function yet: the flags the state gave stay, the registration's are added
    def.flags |= LK.P_FOREIGN | LK.P_TRANSPARENT
    LK.bindForeign!(gd, ld, m, "df_saved", 1, 1, 0x00)
    @test def.impl_foreign_function == 1 && (def.flags & LK.P_TRANSPARENT) != 0
    # a predicate that is not foreign yet: the flags are set anew
    def = LK.lookupProcedure(_dfa("df_new"), 1, m).definition
    def.flags |= LK.P_TRANSPARENT
    LK.bindForeign!(gd, ld, m, "df_new", 1, 1, 0x00)
    @test (def.flags & LK.P_TRANSPARENT) == 0 && (def.flags & LK.P_FOREIGN) != 0
end

@testset "input_on_stream asks Sfileno first (pl-fli.c:5687)" begin
    _, ld = _df_engine()
    fds = zeros(Cint, 2)
    @test ccall(:pipe, Cint, (Ptr{Cint},), fds) == 0
    # a stream that is no standard stream and has a descriptor, as a socket's: the pipe's read end
    s = LK.Sopen_string(Vector{UInt8}("abc"), 3, "r")
    @test !LK.input_on_stream(ld, s)                        # Sfileno() = -1: poll(2) skips it
    s.fileno = Int(fds[1])
    @test !LK.input_on_stream(ld, s)                        # nothing in the pipe
    @test ccall(:write, Cssize_t, (Cint, Ptr{UInt8}, Csize_t), fds[2], UInt8[0x71], 1) == 1
    @test LK.input_on_stream(ld, s)
    s.fileno = -1
    ccall(:close, Cint, (Cint,), fds[1])
    ccall(:close, Cint, (Cint,), fds[2])
end

# ── the checks of `validate_api` (pl-fli.h:137-148) in the functions upstream has in one form only ──
_df_b(s::String) = Vector{UInt8}(codeunits(s))
_df_w(s::String) = UInt32[UInt32(c) for c in s]
const _DF_TXT = UInt32(LK.CVT_ALL)

# the calls that check with `valid_term_t`: `(name, call)`, the call given the handle
const _DF_PLAIN = (
    (
        "PL_unify_wchars_diff",
        (ld, t) -> LK.PL_unify_wchars_diff(ld, t, 0, LK.PL_ATOM, 1, _df_w("a"))
    ),
    ("_PL_cvt_i_char", (ld, t) -> LK._PL_cvt_i_char(ld, t, -128, 255)),
    ("_PL_cvt_i_short", (ld, t) -> LK._PL_cvt_i_short(ld, t, -100, 100)),
    ("PL_compare_api", (ld, t) -> LK.PL_compare_api(ld, t, t)),
    ("PL_same_compound", (ld, t) -> LK.PL_same_compound(ld, t, t)),
    (
        "PL_cons_functor_v_api",
        (ld, t) -> LK.PL_cons_functor_v_api(ld, t, ld.functor_dot2, 0)
    ),
    ("PL_get_term_value", (ld, t) -> LK.PL_get_term_value(ld, t)),
    ("PL_get_atom_chars", (ld, t) -> LK.PL_get_atom_chars(ld, t)),
    ("PL_get_atom_nchars", (ld, t) -> LK.PL_get_atom_nchars(ld, t)),
    ("PL_get_string", (ld, t) -> LK.PL_get_string(ld, t)),
    ("PL_get_list_nchars", (ld, t) -> LK.PL_get_list_nchars(ld, t)),
    ("PL_get_wchars", (ld, t) -> LK.PL_get_wchars(ld, t, _DF_TXT)),
    ("PL_get_nchars", (ld, t) -> LK.PL_get_nchars(ld, t, _DF_TXT)),
    ("PL_get_text_as_atom", (ld, t) -> LK.PL_get_text_as_atom(ld, t, _DF_TXT)),
    ("PL_get_uint64", (ld, t) -> LK.PL_get_uint64(ld, t)),
    ("PL_get_uintptr", (ld, t) -> LK.PL_get_uintptr(ld, t)),
    ("PL_is_inf", (ld, t) -> LK.PL_is_inf(ld, t)),
    ("PL_get_float", (ld, t) -> LK.PL_get_float(ld, t)),
    ("PL_get_compound_name_arity_sz", (ld, t) -> LK.PL_get_compound_name_arity_sz(ld, t)),
    ("PL_get_module", (ld, t) -> LK.PL_get_module(ld, t)),
    ("PL_skip_list_api", (ld, t) -> LK.PL_skip_list_api(ld, t)),
    ("_PL_get_xpce_reference", (ld, t) -> LK._PL_get_xpce_reference(ld, t)),
    ("PL_is_blob", (ld, t) -> LK.PL_is_blob(ld, t)),
    ("PL_is_integer_api", (ld, t) -> LK.PL_is_integer_api(ld, t)),
    ("PL_is_float", (ld, t) -> LK.PL_is_float(ld, t)),
    ("PL_is_rational", (ld, t) -> LK.PL_is_rational(ld, t)),
    ("PL_is_compound", (ld, t) -> LK.PL_is_compound(ld, t)),
    ("PL_is_callable", (ld, t) -> LK.PL_is_callable(ld, t)),
    ("PL_is_pair", (ld, t) -> LK.PL_is_pair(ld, t)),
    ("PL_is_string", (ld, t) -> LK.PL_is_string(ld, t)),
    ("PL_unify_string_chars", (ld, t) -> LK.PL_unify_string_chars(ld, t, _df_b("a"))),
    ("PL_unify_string_nchars", (ld, t) -> LK.PL_unify_string_nchars(ld, t, 1, _df_b("a"))),
    ("_PL_put_xpce_reference_i", (ld, t) -> LK._PL_put_xpce_reference_i(ld, t, 1)),
    ("_PL_put_xpce_reference_a", (ld, t) -> LK._PL_put_xpce_reference_a(ld, t, _dfa("a"))),
    ("PL_unify_compound", (ld, t) -> LK.PL_unify_compound(ld, t, ld.functor_dot2)),
    ("PL_unify_atom_chars", (ld, t) -> LK.PL_unify_atom_chars(ld, t, _df_b("a"))),
    ("PL_unify_atom_nchars", (ld, t) -> LK.PL_unify_atom_nchars(ld, t, 1, _df_b("a"))),
    ("PL_unify_list_ncodes", (ld, t) -> LK.PL_unify_list_ncodes(ld, t, 1, _df_b("a"))),
    ("PL_unify_list_nchars", (ld, t) -> LK.PL_unify_list_nchars(ld, t, 1, _df_b("a"))),
    ("PL_unify_chars", (ld, t) -> LK.PL_unify_chars(ld, t, LK.PL_ATOM, 1, _df_b("a"))),
    ("PL_unify_uint64", (ld, t) -> LK.PL_unify_uint64(ld, t, UInt64(1))),
    ("_PL_get_atomic", (ld, t) -> LK._PL_get_atomic(ld, t)),
    ("_PL_put_atomic", (ld, t) -> LK._PL_put_atomic(ld, t, _dfa("a"))),
    ("PL_term_type", (ld, t) -> LK.PL_term_type(ld, t)),
    ("PL_raise_exception", (ld, t) -> LK.PL_raise_exception(ld, t)),
    ("PL_record", (ld, t) -> LK.PL_record(ld, t))
)

# the calls that check with `valid_user_term_t`: the reference is written
const _DF_USER = (
    ("PL_put_wchars", (ld, t) -> LK.PL_put_wchars(ld, t, LK.PL_ATOM, 1, _df_w("a"))),
    ("PL_put_bool", (ld, t) -> LK.PL_put_bool(ld, t, true)),
    ("PL_put_atom_chars", (ld, t) -> LK.PL_put_atom_chars(ld, t, _df_b("a"))),
    ("PL_put_atom_nchars", (ld, t) -> LK.PL_put_atom_nchars(ld, t, 1, _df_b("a"))),
    ("PL_put_string_chars", (ld, t) -> LK.PL_put_string_chars(ld, t, _df_b("a"))),
    ("PL_put_string_nchars", (ld, t) -> LK.PL_put_string_nchars(ld, t, 1, _df_b("a"))),
    ("PL_put_chars", (ld, t) -> LK.PL_put_chars(ld, t, LK.PL_ATOM, 1, _df_b("a"))),
    ("PL_put_list_ncodes", (ld, t) -> LK.PL_put_list_ncodes(ld, t, 1, _df_b("a"))),
    ("PL_put_list_nchars", (ld, t) -> LK.PL_put_list_nchars(ld, t, 1, _df_b("a"))),
    ("PL_put_uint64", (ld, t) -> LK.PL_put_uint64(ld, t, UInt64(1))),
    ("PL_put_pointer", (ld, t) -> LK.PL_put_pointer(ld, t, 1)),
    ("PL_put_float", (ld, t) -> LK.PL_put_float(ld, t, 1.0)),
    ("PL_put_functor", (ld, t) -> LK.PL_put_functor(ld, t, ld.functor_dot2)),
    ("PL_put_list", (ld, t) -> LK.PL_put_list(ld, t)),
    ("PL_put_nil_api", (ld, t) -> LK.PL_put_nil_api(ld, t)),
    ("PL_put_dict", (ld, t) -> LK.PL_put_dict(ld, t, nothing, 0, _DF[], 0))
)

# the stubs (upstream's API_STUB entries) that check their first reference with `valid_term_t`
const _DF_STUBS = (
    ("PL_unify_atom", (gd, ld, t) -> LK.PL_unify_atom_api(ld, t, _dfa("a"))),
    ("PL_unify_functor", (gd, ld, t) -> LK.PL_unify_functor_api(ld, t, _dfa("f"), 2)),
    ("PL_unify_integer", (gd, ld, t) -> LK.PL_unify_integer_api(ld, t, 1)),
    ("PL_unify_int64", (gd, ld, t) -> LK.PL_unify_int64_api(ld, t, 1)),
    ("PL_unify_pointer", (gd, ld, t) -> LK.PL_unify_pointer_api(ld, t, 1)),
    ("PL_unify_float", (gd, ld, t) -> LK.PL_unify_float_api(ld, t, 1.0)),
    ("PL_unify_bool", (gd, ld, t) -> LK.PL_unify_bool_api(ld, t, true)),
    ("PL_unify_nil", (gd, ld, t) -> LK.PL_unify_nil_api(ld, t)),
    ("PL_unify_termv", (gd, ld, t) -> LK.PL_unify_termv_api(gd, ld, t, (LK.PL_INT, 1))),
    ("PL_unify_term", (gd, ld, t) -> LK.PL_unify_term_api(gd, ld, t, LK.PL_INT, 1)),
    ("PL_unify_atomic", (gd, ld, t) -> LK.PL_unify_atomic_api(ld, t, _dfa("a"))),
    ("PL_get_blob", (gd, ld, t) -> LK.PL_get_blob_api(ld, t))
)

@testset "validate_api: a bad handle, in the one-form functions and the last stubs" begin
    gd, ld = _df_engine()
    @test LK.validateAPI(ld)                                # on, as swipl's (!GD->cmdline.optimise)
    range = "-1 (out of range)"
    t = LK.PL_new_term_refs(ld, 3)
    LK.PL_free_term_ref(ld, t + 1)                          # a middle one: freed
    freed = "$(t + 1) (freed)"
    for (name, f) in (_DF_PLAIN..., _DF_USER...)
        @test (name, _df_err(() -> f(ld, -1), ld)) == (name, range)
        @test (name, _df_err(() -> f(ld, t + 1), ld)) == (name, freed)
    end
    for (name, f) in _DF_STUBS
        @test (name, _df_err(() -> f(gd, ld, -1), ld)) == (name, range)
        @test (name, _df_err(() -> f(gd, ld, t + 1), ld)) == (name, freed)
    end
    # the flag off: nothing is checked, the freed slot is read as the atom it holds
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_VALIDATE_API)
    @test LK.PL_term_type(ld, t + 1) == LK.PL_BLOB          # a reserved symbol (pl-ressymbol.c:102), no text atom
    @test LK.PL_compare(ld, t + 1, t + 1) == 0
    @test LK.PL_put_nil(ld, t + 1)
end

@testset "validate_api: an argument of a foreign predicate is read, never written by PL_put_*" begin
    gd, ld = _df_engine()
    b = ld.lTop
    fr = _df_frame(gd, ld, 1, b)
    ld.environment_frame = fr
    a0 = LK.argFrameP(b, 0)                                 # the argument, above every foreign frame
    ld.lTop = LK.argFrameP(b, 1)                            # the frame is on the stack
    noframe = "$a0 (not in any foreign frame)"
    for (name, f) in _DF_USER
        @test (name, _df_err(() -> f(ld, a0), ld)) == (name, noframe)
    end
    LK.PL_put_atom(ld, a0, _dfa("arg"))
    @test LK.PL_term_type(ld, a0) == LK.PL_ATOM
    @test LK.PL_compare(ld, a0, a0) == 0
    @test LK.PL_get_nchars(ld, a0, _DF_TXT) == (3, _df_b("arg"))
    @test LK.PL_unify_atom_api(ld, a0, _dfa("arg"))
    ld.environment_frame = 0
    ld.nframes = 0
end

@testset "validate_api: the second handles" begin
    gd, ld = _df_engine()
    t = LK.PL_new_term_refs(ld, 4)
    LK.PL_cons_list(ld, t, t + 1, t + 2)
    bad = "-5 (out of range)"
    @test _df_err(() -> LK.PL_compare_api(ld, t, -5), ld) == bad
    @test _df_err(() -> LK.PL_same_compound(ld, t, -5), ld) == bad
    @test _df_err(() -> LK.PL_get_arg_sz(ld, 1, t, -5), ld) == bad
    @test _df_err(() -> LK.PL_get_head(ld, t, -5), ld) == bad
    @test _df_err(() -> LK.PL_get_tail(ld, t, -5), ld) == bad
    # PL_cons_list_v checks no handle since 11.1.0 (f9f5f6231: only the LD form is left); test_sync1110_fli.jl has its rows
    @test _df_err(
        () -> LK.PL_unify_wchars_diff(ld, t + 1, -5, LK.PL_CODE_LIST, 1, _df_w("a")), ld
    ) == bad
    @test _df_err(() -> LK.PL_unify_arg_api(ld, 1, t, -5), ld) == bad
    @test _df_err(() -> LK.PL_unify_list_api(ld, t, -5, t + 3), ld) == bad
    @test _df_err(() -> LK.PL_unify_list_api(ld, t, t + 3, -5), ld) == bad
    @test _df_err(() -> LK.PL_unify_list_api(ld, -5, t + 3, t + 3), ld) == bad
    @test _df_err(() -> LK.PL_unify_api(ld, t, -5), ld) == bad
    @test _df_err(() -> LK.PL_unify_api(ld, -5, t), ld) == bad
    @test _df_err(() -> LK.PL_strip_module_api(gd, ld, -5, 0, t + 3), ld) == bad
    @test _df_err(() -> LK.PL_strip_module_api(gd, ld, t, 0, -5), ld) == bad
    @test _df_err(() -> LK.PL_call(gd, ld, -5, 0), ld) == bad
    @test _df_err(() -> LK.PL_qualify(gd, ld, -5, t + 3), ld) == bad
    @test _df_err(() -> LK.PL_qualify(gd, ld, t, -5), ld) == bad
    @test _df_err(() -> LK.PL_recorded(ld, LK.PL_record(ld, t), -5), ld) == bad
    @test _df_err(() -> LK._PL_unify_xpce_reference(ld, -5, (LK.PL_INTEGER, 1)), ld) == bad
    @test _df_err(() -> LK.PL_free_blob(ld, ld.functor_dot2), ld) ==
        "$(ld.functor_dot2) (bad tag)"
    @test _df_err(() -> LK.PL_blob_data(ld, ld.functor_dot2), ld) ==
        "$(ld.functor_dot2) (bad tag)"
    name, len = LK.PL_blob_data(ld, LK._atom_word!(ld, _dfa("ab")))
    @test len == 2 && name[1:len] == _df_b("ab")            # `x->name` ends in a 0 byte
    @test _df_err(() -> LK.PL_put_dict(ld, t + 3, nothing, 1, _DF[_dfa("k")], -5), ld) ==
        bad
    # a functor handle: an atom word is none
    w = LK._atom_word!(ld, _dfa("f"))
    badf = "$w (bad tag)"
    @test _df_err(() -> LK.PL_functor_name(ld, w), ld) == badf
    @test _df_err(() -> LK.PL_functor_arity_sz(ld, w), ld) == badf
    @test _df_err(() -> LK.PL_functor_arity(ld, w), ld) == badf
    @test _df_err(() -> LK.PL_put_functor(ld, t + 3, w), ld) == badf
    @test _df_err(() -> LK.PL_cons_functor_v_api(ld, t + 3, w, t), ld) == badf
    @test _df_err(() -> LK.PL_pred(ld, w, nothing), ld) == badf
end

@testset "the last sixteen stubs answer as their LD forms" begin
    gd, ld = _df_engine()
    fresh() = LK.PL_new_term_ref(ld)
    t = fresh()
    @test LK.PL_unify_atom_api(ld, t, _dfa("a")) && !LK.PL_unify_atom_api(ld, t, _dfa("b"))
    t = fresh()
    @test LK.PL_unify_functor_api(ld, t, _dfa("f"), 2) &&
        !LK.PL_unify_functor_api(ld, t, _dfa("f"), 3)
    a = fresh()
    @test LK.PL_put_int64(ld, a, 5) && LK.PL_unify_arg_api(ld, 2, t, a) &&
        !LK.PL_unify_arg_api(ld, 3, t, a)
    @test LK.PL_get_arg_sz(ld, 2, t, a) && LK.PL_get_int64(ld, a) == 5
    t = fresh()
    @test LK.PL_unify_integer_api(ld, t, 3) && !LK.PL_unify_integer_api(ld, t, 4)
    @test LK.PL_unify_int64_api(ld, t, 3) && !LK.PL_unify_int64_api(ld, t, 4)
    @test !LK.PL_unify_pointer_api(ld, t, 3)                         # since 10.1.21 a pointer integer is not the integer 3 (0bf03c7fb)
    t = fresh()
    @test LK.PL_unify_pointer_api(ld, t, 3) && !LK.PL_unify_pointer_api(ld, t, 4)
    LK.PL_put_atom(ld, t, _dfa("a"))
    @test !LK.PL_unify_int64_api(ld, t, 3) && LK.PL_exception(ld, 0) == 0        # ex = false: no type error
    t = fresh()
    @test LK.PL_unify_float_api(ld, t, 1.5) && !LK.PL_unify_float_api(ld, t, 2.5)
    t = fresh()
    @test LK.PL_unify_bool_api(ld, t, true) && !LK.PL_unify_bool_api(ld, t, false)
    t, h, tl = fresh(), fresh(), fresh()
    @test LK.PL_unify_list_api(ld, t, h, tl)
    @test LK.PL_unify_nil_api(ld, tl) && LK.PL_skip_list(ld, t) == (LK.PL_LIST, 1)
    @test !LK.PL_unify_nil_api(ld, t)
    t = fresh()
    @test LK.PL_unify_termv_api(gd, ld, t, (LK.PL_INT, 7)) &&
        !LK.PL_unify_term_api(gd, ld, t, LK.PL_INT, 8)
    @test LK.PL_get_int64(ld, t) == 7
    t = fresh()
    @test LK.PL_unify_atomic_api(ld, t, _dfa("a")) &&
        !LK.PL_unify_atomic_api(ld, t, _dfa("b"))
    @test LK.PL_get_blob_api(ld, t)[1:2] == LK.PL_get_blob(ld, t)[1:2]
    u = fresh()
    @test LK.PL_unify_api(ld, u, t) && lk_eq(LK.PL_get_atom(ld, u), _dfa("a"))
    LK.PL_put_atom(ld, u, _dfa("b"))
    @test !LK.PL_unify_api(ld, u, t)
    @test LK.PL_strip_module_api(gd, ld, t, 0, u) == LK.PL_strip_module(gd, ld, t, 0, h)
    @test LK.PL_compare(ld, u, t) == 0
end

@testset "PL_atom_wchars and PL_quote take a string buffer (pl-fli.c:1055, :2240)" begin
    _, ld = _df_engine()
    depth() = LK.PL_mark_string_buffers(ld.fli)
    d = depth()
    # a narrow text is copied into a buffer of the string stack, a wide one is the atom's own text
    @test LK.PL_atom_wchars(ld, _dfa("ab")) == (2, UInt32[0x61, 0x62])
    @test depth() == d + 1
    @test LK.PL_atom_wchars(ld, _dfa("α")) == (1, UInt32[0x03b1])
    @test depth() == d + 1
    @test LK.PL_quote(ld, Int('\''), b"a'b") == b"'a''b'"
    @test depth() == d + 2
    LK.PL_release_string_buffers_from_mark(ld.fli, d)
    @test depth() == d
    # `*s == chr` compares a `char` with an int: a byte above 0x7f is doubled for the int its `char` is
    c = Int(0xe9 % Cchar)
    @test LK.PL_quote(ld, c, UInt8[0xe9]) == UInt8[0xe9, 0xe9, 0xe9, 0xe9]
    @test LK.PL_quote(ld, 0x1e9 % Int, UInt8[0xe9]) == UInt8[0xe9, 0xe9, 0xe9]
end

@testset "PL_is_callable: a compound named by a closure (pl-fli.c:2905, :2927)" begin
    gd, ld = _df_engine()
    proc = LK.isCurrentProcedure(sym_key(_dfa("atom_length")), 2, LK.MODULE_system(gd))
    def = proc.definition
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_closure(gd, ld, t, def, def.codes, LK.ClauseRef{_DF}[])
    name = LK._atom_word!(ld, LK.PL_get_atom(ld, t))
    @test !LK.PL_is_callable(ld, t)                             # the closure itself: no text atom
    a0 = LK.PL_new_term_refs(ld, 3)
    c = LK.PL_new_term_ref(ld)
    for n in 1:3
        @test LK.PL_cons_functor_v(ld, c, LK.lookupFunctorDef(ld.functors, name, n), a0)
        @test LK.PL_is_callable(ld, c) == (n == 2)              # c->def.functor->arity == fd->arity
    end
end

# `ensureGlobalSpace(n, …)`, `allocGlobal(n)`: with the global stack full and no growth within the limit each function is false, the
# overflow raised; the control is the same call with the default limit. The stack that overflows is the combined one: `growStacks` answers
# STACK_OVERFLOW above `stacks.limit` (pl-gc.c:5414), which f_ensureStackSpace passes on (:4733) and raiseStackOverflow takes for it.
const _DF_ROOM = (
    ("PL_cons_functor", (ld, r) -> LK.PL_cons_functor(ld, r, _df_fw(ld, "f", 1), r + 1)),
    (
        "PL_cons_functor_v",
        (ld, r) -> LK.PL_cons_functor_v(ld, r, _df_fw(ld, "f", 1), r + 1)
    ),
    ("PL_cons_list", (ld, r) -> LK.PL_cons_list(ld, r, r + 1, r + 2)),
    ("PL_cons_list_v", (ld, r) -> LK.PL_cons_list_v(ld, r, 2, r + 1)),
    ("PL_put_functor", (ld, r) -> LK.PL_put_functor(ld, r, _df_fw(ld, "f", 1))),
    ("PL_put_list", (ld, r) -> LK.PL_put_list(ld, r)),
    ("PL_put_list_ncodes", (ld, r) -> LK.PL_put_list_ncodes(ld, r, 2, b"ab")),
    ("PL_put_list_nchars", (ld, r) -> LK.PL_put_list_nchars(ld, r, 2, b"ab")),
    ("_PL_put_xpce_reference_i", (ld, r) -> LK._PL_put_xpce_reference_i(ld, r, 5)),
    ("_PL_put_xpce_reference_a", (ld, r) -> LK._PL_put_xpce_reference_a(ld, r, _dfa("a"))),
    ("PL_unify_compound", (ld, r) -> LK.PL_unify_compound(ld, r + 3, _df_fw(ld, "f", 1))),
    ("PL_unify_functor", (ld, r) -> LK.PL_unify_functor(ld, r + 3, _dfa("f"), 1)),
    ("PL_unify_list", (ld, r) -> LK.PL_unify_list(ld, r + 3, r + 1, r + 2)),
    (
        "_PL_unify_xpce_reference",
        (ld, r) -> LK._PL_unify_xpce_reference(ld, r + 3, (LK.PL_INTEGER, 5))
    )
)
_df_fw(ld, name::String, arity::Int) =
    LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _dfa(name)), arity)

@testset "the room of the global stack is asked for: $name" for (name, f) in _DF_ROOM
    for limited in (false, true)
        _, ld = _df_engine()
        r = LK.PL_new_term_refs(ld, 4)                          # r+1, r+2: atoms; r+3: unbound
        LK.PL_put_atom(ld, r + 1, _dfa("x"))
        LK.PL_put_atom(ld, r + 2, _dfa("y"))
        LK.PL_put_variable(ld, r + 3)
        _df_fw(ld, "f", 1)
        room = LK._globalMax(ld) - ld.gTop
        room > 0 && LK.allocGlobalCells!(ld, room)
        limited && (ld.stacks_limit = 1)
        @test f(ld, r) == !limited
        @test ld.outofstack === (limited ? :stack : nothing)
        @test (LK.PL_exception(ld, 0) != 0) == limited
    end
end

"`(rc, text)`: what `f()` answers and what it wrote on the error stream of `ld`."
function _df_uerr(ld, f)
    buf = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sz = Ref(0)
    s = LK.Sopenmem(buf, sz, "w")
    s.encoding = LK.ENC_UTF8
    old = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    rc = try
        f()
    finally
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
    end
    LK.Sclose(s)
    return rc, buf[] === nothing ? "" : String(copy(buf[][1:sz[]]))
end

@testset "PL_raise_exception: the pending ball again (pl-fli.c:5003)" begin
    _, ld = _df_engine()
    t = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_atom(ld, t + 1, _dfa("x"))
    @test LK.PL_cons_functor_v(ld, t, _df_fw(ld, "df_ball", 1), t + 1)
    bin = ld.exception_bin
    @test !LK.PL_raise_exception(ld, t)
    @test ld.exception_term == bin && !LK.PL_same_term(ld, t, bin)     # the ball is a copy
    # a second reference to the pending ball, and the bin itself: nothing is copied
    LK.PL_put_term(ld, t + 2, bin)
    seen = (ld.slots[bin + 1], ld.gTop)
    for ref in (t + 2, bin)
        @test !LK.PL_raise_exception(ld, ref)
        @test (ld.slots[bin + 1], ld.gTop) == seen
    end
    # another ball of the same form is one
    @test !LK.PL_raise_exception(ld, t)
    @test ld.gTop > seen[2] && LK.PL_get_name_arity(ld, bin)[2] == 1
end

@testset "PL_raise_exception: a variable is a fatal error (pl-fli.c:4995)" begin
    gd, ld = _df_engine()
    gd.halt_exit = false                                        # the seam: the process does not end
    v = LK.PL_new_term_ref(ld)
    rc, text = _df_uerr(ld, () -> LK.PL_raise_exception(ld, v))
    @test rc === false
    @test startswith(text, "[FATAL ERROR: at ") &&
        endswith(text, "\n\tCannot throw variable exception]\n")
    @test gd.halt_exited == [134]
end

# `globalizeTermRef(values+i)` before `allocGlobal(len*2+2)`: with room for the four cells of the dict alone, a value reference that holds an
# unbound variable of its own takes a fifth. Every test of the room keeps BIND_GLOBAL_SPACE cells more (pl-gc.h:125, pl-incl.h:2658).
@testset "PL_put_dict makes a variable of a reference global first (pl-fli.c:4488)" begin
    for (bound, limited, want) in
        ((true, true, true), (false, true, false), (false, false, true))
        _, ld = _df_engine()
        t = LK.PL_new_term_refs(ld, 2)
        @test LK.isVar(ld.slots[t + 2])
        bound && LK.PL_put_atom(ld, t + 1, _dfa("v"))
        LK._atom_word!(ld, _dfa("k"))
        LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop - 4 - LK.BIND_GLOBAL_SPACE)
        limited && (ld.stacks_limit = 1)
        @test LK.PL_put_dict(ld, t, nothing, 1, _DF[_dfa("k")], t + 1) == want
        @test (LK.PL_exception(ld, 0) != 0) == !want
    end
    # no room at all: the first variable fails, no dict is tried
    _, ld = _df_engine()
    t = LK.PL_new_term_refs(ld, 3)
    LK._atom_word!(ld, _dfa("k"))
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop)
    ld.stacks_limit = 1
    @test !LK.PL_put_dict(ld, t, nothing, 1, _DF[_dfa("k")], t + 1)
    @test LK.isVar(ld.slots[t + 2])                             # left as it was
end

# a plain binding is made with `hasGlobalSpace(0)` only, which is BIND_GLOBAL_SPACE free cells (pl-incl.h:2660); without it PL_unify's own route answers false, the overflow raised
@testset "PL_unify_output asks for the room of the global stack (pl-fli.c:4607)" begin
    for past in (0, 1)
        _, ld = _df_engine()
        t = LK.PL_new_term_refs(ld, 2)
        p = LK.allocGlobalCells!(ld, 1)
        LK.make_new_attvar(ld, p)
        ld.slots[t + 1] = LK.makeRefG(p)
        @test LK.PL_is_attvar(ld, t)
        LK.PL_put_atom(ld, t + 1, _dfa("a"))
        LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop - LK.BIND_GLOBAL_SPACE + past)     # just enough, or a cell less
        ld.stacks_limit = 1
        @test LK.PL_unify_output(ld, t, t + 1) == (past == 0)
        @test LK.PL_is_attvar(ld, t) == (past == 1)
    end
end

# no print_message/2 in an unbooted database: printMessagev writes the message it built (its fallback), which shows what it was
@testset "PL_print_message builds the message from its arguments (pl-fli.c:5917)" begin
    function printed(ld, f)
        n = length(ld.messages)
        rc = f()
        return rc, repr(ld.messages[(n + 1):end])
    end
    _, ld = _df_engine()
    msg(i) = (LK.PL_FUNCTOR_CHARS, _df_b("df_msg"), 1, LK.PL_INT, i)
    t = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_int64(ld, t + 1, 7)
    @test LK.PL_cons_functor_v(ld, t, _df_fw(ld, "df_msg", 1), t + 1)
    sev = _dfa("warning")
    want = printed(ld, () -> LK.PL_print_message(ld, sev, t))
    @test want[1] && length(want[2]) > 0
    @test printed(ld, () -> LK.PL_print_message(ld, sev, msg(7))) == want
    @test printed(ld, () -> LK.PL_print_message(ld, sev, (LK.PL_TERM, t))) == want
    @test printed(ld, () -> LK.PL_print_message(ld, sev, msg(8)))[2] != want[2]
end
