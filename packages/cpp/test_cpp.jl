# UPSTREAM: swipl-devel packages/cpp/test_cpp.cpp @ 264f8d3b74d5
# UPSTREAM: swipl-devel packages/cpp/SWI-cpp2.h @ 264f8d3b74d5
# CLASS: code
# COPYRIGHT: Copyright (c)  2022-2024, SWI-Prolog Solutions b.v.
# Also (SWI-cpp2.h): Copyright (c)  2000-2024, University of Amsterdam, VU University Amsterdam, SWI-Prolog Solutions b.v.
# The foreign predicates of packages-cpp's test_cpp.cpp in Julia, over SWI-cpp2.jl, so that packages/cpp/test_cpp.pl runs.
# Upstream builds test_cpp as a test-only plugin; here it is a static extension (src/pl-load.jl), as test_ffi is.
# A body has the name the C++ macro gives it, `pl_<name>__<arity>`; it takes the argument vector and gives a `Bool` or a
# `foreign_t`; the table at the end wraps it (`NAMED_PREDICATE`).
#
# Not ported: `ensure_PlTerm_forward_declarations_are_implemented/0` and `compile_only_stream/0` ("only compiled, to check that
# implementations exist": a C++ matter), `fake_main` and `fake_main_legacy` (no caller).

# PORT: SWI-cpp2.h PL_A1 as PL_A
# DIVERGES: one function for the macros `PL_A1` ... `PL_A10` (`A1` ... `A10`).
"The argument `n` of a predicate, from 1 (SWI-cpp2.h)."
PL_A(av::PlTermv, n::Int)::term_t = av.a0_ + n - 1

# ORIGINAL (S13CPPX3): `std::wstring(L"...")`.
"The wide characters of a literal."
_cpp_w(s::String)::Vector{UInt32} = UInt32[UInt32(c) for c in s]

# ORIGINAL (S13CPPX3): `s.c_str()` read as a C string.
"The bytes of `s` before its first 0."
_cpp_c_str(s::Vector{UInt8})::Vector{UInt8} = s[1:_c_strlen(s)]

# ORIGINAL (S13CPPX3): `std::string::compare`.
"Below, at or above 0, as `a` is before, equal to or after `b`, byte by byte."
_cpp_compare(a::Vector{UInt8}, b::Vector{UInt8})::Int =
    if a == b
        0
    elseif isless(a, b)
        -1
    else
        1
    end

# ORIGINAL (S13CPPX3): the standard library's exceptions (`std::runtime_error`, `std::length_error`), which `PREDICATE_CATCH`
# meets in its last clause.
"A C++ exception that is none of the interface's."
struct cpp_std_exception <: PlExceptionBase
    what_::Vector{UInt8}
end

# ORIGINAL (S13CPPX3): `new char[n]` and `malloc(n)`.
"The address of `n` bytes from the C allocator."
_cpp_new_chars(n::UInt64)::Int = Int(UInt(Libc.malloc(n)))

# PORT: SWI-cpp2.h unify_functor as PlTerm_unify_functor
"Unify `t` with a term of the functor `f` and new arguments (SWI-cpp2.h)."
PlTerm_unify_functor(ld::PL_local_data{T}, t::term_t, f::word) where {T} =
    PlWrap(ld, PL_unify_functor(ld, t, PL_functor_name(ld, f), PL_functor_arity(ld, f)))

# ── hello, names, calls ────────────────────────────────────────

# PORT: test_cpp.cpp unwrap as pl_unwrap__1
# DIVERGES: a class around one handle is the handle ((2) of SWI-cpp2.jl): a copy and the value behind a reference to it.
"`unwrap(+T)`: the handle inside a `PlTerm` is the same by each way to it."
function pl_unwrap__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    A1_copy = Ref(PL_A(av, 1))
    return PL_A(av, 1) == A1_copy[]
end

# PORT: test_cpp.cpp hello as pl_hello__0
"`hello`: write a text through `write/1`."
function pl_hello__0(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    q = PlQuery_open(ld, "write", PlTermv(ld, (PlTerm_atom(ld, "hello hello hello"),)))
    return PlQuery_scope(ld, q) do q
        PlCheckFail(PlQuery_next_solution(ld, q))
        return true
    end
end

# PORT: test_cpp.cpp hello as pl_hello__2
"`hello(+T, -String)`: the text of `T` in each encoding, a line each."
function pl_hello__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    A1 = PL_A(av, 1)
    buffer = UInt8[]
    for s in (
        PlTerm_as_string(ld, A1),
        _cpp_c_str(PlTerm_as_string(ld, A1)),
        PlTerm_as_string(ld, A1, REP_ISO_LATIN_1),
        PlTerm_as_string(ld, A1, REP_UTF8),
        PlTerm_as_string(ld, A1, REP_MB)
    )
        append!(buffer, codeunits("Hello "), s, codeunits("\n"))
    end
    return PlTerm_unify_string(ld, PL_A(av, 2), buffer)
end

# PORT: test_cpp.cpp helloex as pl_helloex__0
"`helloex`: an unknown error."
pl_helloex__0(ld::PL_local_data{T}, av::PlTermv) where {T} =
    throw(PlUnknownError(ld, "an exception"))

# PORT: test_cpp.cpp helloex as pl_helloex__1
"`helloex(+T)`: the unknown error `T`."
pl_helloex__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    throw(PlUnknownError(ld, PL_A(av, 1)))

# PORT: test_cpp.cpp hello2 as pl_hello2__2
"`hello2(+Atom, -String)`: as `hello/2`, the first line from the atom."
function pl_hello2__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    A1 = PL_A(av, 1)
    atom_a1 = PlTerm_as_atom(ld, A1)
    buffer = UInt8[]
    for s in (
        PlAtom_as_string(ld, atom_a1),
        _cpp_c_str(PlTerm_as_string(ld, A1)),
        PlTerm_as_string(ld, A1, REP_ISO_LATIN_1),
        PlTerm_as_string(ld, A1, REP_UTF8),
        PlTerm_as_string(ld, A1, REP_MB)
    )
        append!(buffer, codeunits("Hello2 "), s, codeunits("\n"))
    end
    return PlTerm_unify_string(ld, PL_A(av, 2), buffer)
end

# PORT: test_cpp.cpp hello3 as pl_hello3__2
"`hello3(+Atom, -String)`: the atom's wide characters through `SsnprintfX`."
function pl_hello3__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    atom_a1 = PlTerm_as_atom(ld, PL_A(av, 1))
    buf = zeros(UInt8, 1024)
    w = Int32[c % Int32 for c in PlAtom_as_wstring(ld, atom_a1)]
    len = SsnprintfX(buf, length(buf), "Hello3 %Ws\n", w)
    len >= 0 &&
        return PlTerm_unify_chars(
            ld, PL_A(av, 2), PL_STRING | Int(REP_UTF8), _cpp_c_str(buf)
        )
    return false
end

# PORT: test_cpp.cpp hello4 as pl_hello4__1
"`hello4(-T)`: `hello(world)`."
function pl_hello4__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    world_termv = PlTermv(ld, (PlTerm_atom_t(ld, PlAtom(ld, "world")),))
    hello_world_compound = PlCompound(ld, "hello", world_termv)
    return PlTerm_unify_term(ld, PL_A(av, 1), hello_world_compound)
end

# PORT: test_cpp.cpp hello5 as pl_hello5__4
"`hello5(-A, -B, -C, -D)`: atoms unified by `unify_atom` and `unify_chars`."
function pl_hello5__4(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlCheckFail(PlTerm_unify_atom(ld, PL_A(av, 1), "abc"))
    PlCheckFail(PlTerm_unify_atom(ld, PL_A(av, 2), _cpp_w("世界")))
    PlCheckFail(PlTerm_unify_chars(ld, PL_A(av, 3), PL_ATOM | Int(REP_UTF8), "世界"))
    PlCheckFail(PlTerm_unify_atom(ld, PL_A(av, 4), "世界", REP_UTF8))
    return true
end

# PORT: test_cpp.cpp hello6 as pl_hello6__3
"`hello6(-A, -B, -C)`: the same atoms through `PlAtom`."
function pl_hello6__3(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlCheckFail(PlTerm_unify_atom_t(ld, PL_A(av, 1), PlAtom(ld, "abc")))
    PlCheckFail(PlTerm_unify_atom_t(ld, PL_A(av, 2), PlAtom(ld, _cpp_w("世界"))))
    PlCheckFail(PlTerm_unify_atom_t(ld, PL_A(av, 3), PlAtom(ld, "世界", REP_UTF8)))
    return true
end

# PORT: test_cpp.cpp hello7 as pl_hello7__3
"`hello7(-A, -B, -C)`: strings."
function pl_hello7__3(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlCheckFail(PlTerm_unify_string(ld, PL_A(av, 1), "abc"))
    PlCheckFail(PlTerm_unify_wstring(ld, PL_A(av, 2), _cpp_w("世界")))
    PlCheckFail(PlTerm_unify_chars(ld, PL_A(av, 3), PL_STRING | Int(REP_UTF8), "世界"))
    return true
end

# PORT: test_cpp.cpp hello8 as pl_hello8__3
"`hello8(-A, -B, -C)`: compounds with wide names and arguments."
function pl_hello8__3(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    w = _cpp_w("世界")
    a1 = PlTermv(ld, (PlTerm_atom(ld, w), PlTerm_atom(ld, "世界", REP_UTF8)))
    PlCheckFail(PlTerm_unify_term(ld, PL_A(av, 1), PlCompound(ld, "abc", a1)))
    a2 = PlTermv(ld, (PlTerm_atom(ld, "世界", REP_UTF8), PlTerm_atom(ld, "abc", REP_UTF8)))
    PlCheckFail(PlTerm_unify_term(ld, PL_A(av, 2), PlCompound(ld, w, a2)))
    a3 = PlTermv(ld, (PlTerm_atom(ld, "abc", REP_UTF8), PlTerm_atom(ld, w)))
    PlCheckFail(PlTerm_unify_term(ld, PL_A(av, 3), PlCompound(ld, "世界", a3)))
    return true
end

# PORT: test_cpp.cpp as_string as pl_as_string__2
"`as_string(+T, -String)`."
pl_as_string__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_string(ld, PL_A(av, 2), PlTerm_as_string(ld, PL_A(av, 1)))

# PORT: test_cpp.cpp as_wstring as pl_as_wstring__2
"`as_wstring(+T, -String)`."
pl_as_wstring__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_wstring(ld, PL_A(av, 2), PlTerm_as_wstring(ld, PL_A(av, 1)))

# PORT: test_cpp.cpp add as pl_add__3
"`add(+X, +Y, -Z)`: the sum of two integers."
pl_add__3(ld::PL_local_data{T}, av::PlTermv) where {T} = PlTerm_unify_integer(
    ld, PL_A(av, 3),
    PlTerm_integer_as(ld, PL_A(av, 1), Int64) + PlTerm_integer_as(ld, PL_A(av, 2), Int64)
)

# PORT: test_cpp.cpp add_num as pl_add_num__3
"`add_num(+X, +Y, -Z)`: the sum of two numbers, an integer where the float sum is one."
function pl_add_num__3(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    sum = PlTerm_as_float(ld, PL_A(av, 1)) + PlTerm_as_float(ld, PL_A(av, 2))
    isum = unsafe_trunc(Int64, sum)
    return if Float64(isum) == sum
        PlTerm_unify_integer(ld, PL_A(av, 3), isum)
    else
        PlTerm_unify_float(ld, PL_A(av, 3), sum)
    end
end

# PORT: test_cpp.cpp name_arity as pl_name_arity__1
"`name_arity(+T)`: print the name and arity of `T`."
function pl_name_arity__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    return PlStream_scope(ld, Scurout(ld)) do strm
        PlStream_printf(
            ld, strm, "name = %s, arity = %zd\n",
            PlAtom_as_string(ld, PlTerm_name(ld, PL_A(av, 1))),
            PlTerm_arity(ld, PL_A(av, 1))
        )
        return true
    end
end

# PORT: test_cpp.cpp name_arity as pl_name_arity__2
"`name_arity(+T, -String)`: the same text as a string."
function pl_name_arity__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    A1 = PL_A(av, 1)
    buffer = vcat(
        codeunits("name = "), PlAtom_as_string(ld, PlTerm_name(ld, A1)),
        codeunits(string(", arity = ", PlTerm_arity(ld, A1), "\n"))
    )
    return PlTerm_unify_string(ld, PL_A(av, 2), buffer)
end

# PORT: test_cpp.cpp name_arity as pl_name_arity__3
"`name_arity(+Term, -Name, -Arity)`."
function pl_name_arity__3(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    term = PL_A(av, 1)
    PlCheckFail(PlTerm_unify_atom_t(ld, PL_A(av, 2), PlTerm_name(ld, term)))
    PlCheckFail(PlTerm_unify_integer(ld, PL_A(av, 3), PlTerm_arity(ld, term)))
    return true
end

# PORT: test_cpp.cpp name_arity_bool as pl_name_arity_bool__3
"`name_arity_bool(+Term, -Name, -Arity)`: as `name_arity/3`, false where `Term` has none."
function pl_name_arity_bool__3(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    na = PlTerm_name_arity(ld, PL_A(av, 1))
    na === nothing && return false
    return PlTerm_unify_atom_t(ld, PL_A(av, 2), na[1]) &&
           PlTerm_unify_integer(ld, PL_A(av, 3), na[2])
end

# PORT: test_cpp.cpp list_modules as pl_list_modules__1
"`list_modules(-String)`: the modules, a line each."
function pl_list_modules__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    qav = PlTermv(ld, 1)
    return PlQuery_scope(ld, PlQuery_open(ld, "current_module", qav)) do q
        buffer = UInt8[]
        while PlWrap(ld, PlQuery_next_solution(ld, q)) != 0
            append!(buffer, PlTerm_as_string(ld, PlTermv_at(ld, qav, 0)), codeunits("\n"))
        end
        PlQuery_cut(ld, q)
        return PlTerm_unify_string(ld, PL_A(av, 1), buffer)
    end
end

# PORT: test_cpp.cpp average as pl_average__3
"`average(+Templ, :Goal, -Average)`: the mean of the integers `Templ` over the solutions of `Goal`."
function pl_average__3(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    q = PlQuery_open(ld, "call", PlTermv(ld, (PL_A(av, 2),)))
    return PlQuery_scope(ld, q) do q
        sum = 0
        n = 0
        while PlWrap(ld, PlQuery_next_solution(ld, q)) != 0
            sum += PlTerm_integer_as(ld, PL_A(av, 1), Int64)
            n += 1
        end
        PlQuery_cut(ld, q)
        return PlTerm_unify_float(ld, PL_A(av, 3), Float64(sum) / Float64(n))
    end
end

# PORT: test_cpp.cpp call_cpp as pl_call_cpp__2
"`call_cpp(+Name, ?Arg)`: call the predicate `Name/1` on `Arg`."
function pl_call_cpp__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    q = PlQuery_open(ld, PlTerm_as_string(ld, PL_A(av, 1)), PlTermv(ld, (PL_A(av, 2),)))
    return PlQuery_scope(ld, q) do q
        PlCheckFail(PlWrap(ld, PlQuery_next_solution(ld, q)))
        return true
    end
end

# PORT: test_cpp.cpp call_cut as pl_call_cut__1
"`call_cut(+Name)`: call `Name/0`, and cut the query before its scope ends."
function pl_call_cut__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    q = PlQuery_open(ld, PlTerm_as_string(ld, PL_A(av, 1)), PlTermv(ld, 0))
    return PlQuery_scope(ld, q) do q
        PlCheckFail(PlWrap(ld, PlQuery_next_solution(ld, q)))
        PlQuery_cut(ld, q)
        return true
    end
end

# PORT: test_cpp.cpp call_cpp as pl_call_cpp__1
"`call_cpp(:Goal)`."
function pl_call_cpp__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlCheckFail(PlCall(ld, PL_A(av, 1)))
    return true
end

# PORT: test_cpp.cpp call_cpp_obj as pl_call_cpp_obj__1
"`call_cpp_obj(:Goal)`."
function pl_call_cpp_obj__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    return PlTerm_call(ld, PL_A(av, 1))
end

# PORT: test_cpp.cpp call_cpp_ex as pl_call_cpp_ex__2
"`call_cpp_ex(:Goal, -Ex)`: the exception of `Goal`, or a string that says there was none."
function pl_call_cpp_ex__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    try
        PlCheckFail(PlCall(ld, PL_A(av, 1), PL_Q_CATCH_EXCEPTION))
    catch ex
        ex isa PlException{T} || rethrow()
        rc = PlTerm_unify_term(ld, PL_A(av, 2), PlException_term(ld, ex))
        PL_clear_exception(ld)
        PlException_erase(ld, ex)
        return rc
    end
    return PlTerm_unify_string(ld, PL_A(av, 2), "no exception")
end

# PORT: test_cpp.cpp atom_to_string as pl_atom_to_string__2
"`atom_to_string(+Atom, -String)`."
function pl_atom_to_string__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    a = PlTerm_as_atom(ld, PL_A(av, 1))
    PlCheckFail(PlTerm_unify_string(ld, PL_A(av, 2), PlAtom_as_string(ld, a, REP_UTF8)))
    return true
end

# PORT: test_cpp.cpp term_to_string as pl_term_to_string__2
"`term_to_string(+T, -String)`."
function pl_term_to_string__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlCheckFail(
        PlTerm_unify_string(ld, PL_A(av, 2), PlTerm_as_string(ld, PL_A(av, 1), REP_UTF8))
    )
    return true
end

# PORT: test_cpp.cpp term1 as pl_term1__1
"`term1(-T)`: `hello(world)`."
pl_term1__1(ld::PL_local_data{T}, av::PlTermv) where {T} = PlTerm_unify_term(
    ld, PL_A(av, 1),
    PlCompound(ld, "hello", PlTermv(ld, (PlTerm_atom_t(ld, PlAtom(ld, "world")),)))
)

# PORT: test_cpp.cpp term2 as pl_term2__1
"`term2(-T)`: a compound with a wide name."
pl_term2__1(ld::PL_local_data{T}, av::PlTermv) where {T} = PlTerm_unify_term(
    ld, PL_A(av, 1),
    PlCompound(ld, "世界", PlTermv(ld, (PlTerm_atom_t(ld, PlAtom(ld, "world")),)))
)

# PORT: test_cpp.cpp term3 as pl_term3__1
"`term3(-T)`: a compound with a wide argument."
pl_term3__1(ld::PL_local_data{T}, av::PlTermv) where {T} = PlTerm_unify_term(
    ld, PL_A(av, 1),
    PlCompound(
        ld, "hello", PlTermv(ld, (PlTerm_atom_t(ld, PlAtom(ld, "世界", REP_UTF8)),))
    )
)

# PORT: test_cpp.cpp term1 as pl_term1__2
"`term1(+Kind, -T)`: \"hello world\" as the kind of term `Kind` names."
function pl_term1__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    A1, A2 = PL_A(av, 1), PL_A(av, 2)
    a = PlTerm_as_atom(ld, A1)
    _sym_is(a, :atom) && return PlTerm_unify_atom(ld, A2, "hello world")
    s = PlTerm_as_string(ld, A1)
    s == codeunits("string") && return PlTerm_unify_string(ld, A2, "hello world")
    s == codeunits("code_list") &&
        return PlWrap(ld, PL_unify_list_codes(ld, A2, codeunits("hello world")))
    s == codeunits("char_list") &&
        return PlWrap(ld, PL_unify_list_chars(ld, A2, codeunits("hello world")))
    s == codeunits("term") &&
        return PlTerm_unify_term(ld, A2, PlCompound(ld, "hello(world)"))
    throw(PlDomainError(ld, "type", A1))
end

# PORT: test_cpp.cpp term2 as pl_term2__2
"`term2(+Kind, -T)`: as `term1/2`, with wide characters."
function pl_term2__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    A1, A2 = PL_A(av, 1), PL_A(av, 2)
    a = PlTerm_as_atom(ld, A1)
    _sym_is(a, :atom) && return PlTerm_unify_atom(ld, A2, "世界", REP_UTF8)
    s = PlTerm_as_string(ld, A1)
    s == codeunits("string") && return PlTerm_unify_string(ld, A2, "世界", REP_UTF8)
    s == codeunits("term") &&
        return PlTerm_unify_term(ld, A2, PlCompound(ld, "hello(世界)", REP_UTF8))
    throw(PlDomainError(ld, "type", A1))
end

# PORT: test_cpp.cpp call_chars_discard as pl_call_chars_discard__1
"`call_chars_discard(+Text)`: call the goal in `Text` and undo its bindings."
function pl_call_chars_discard__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    return PlFrame_scope(ld) do fr
        goal = PlCompound(ld, PlTerm_as_string(ld, PL_A(av, 1)))
        rval = PlTerm_call(ld, goal)
        PlFrame_discard(ld, fr)
        return rval
    end
end

# PORT: test_cpp.cpp call_chars as pl_call_chars__1
"`call_chars(+Text)`: call the goal in `Text`."
function pl_call_chars__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlTerm_must_be_atom_or_string(ld, PL_A(av, 1))
    return PlTerm_call(ld, PlCompound(ld, PlTerm_as_string(ld, PL_A(av, 1))))
end

# PORT: test_cpp.cpp can_unify as pl_can_unify__2
"`can_unify(?A, ?B)`: whether they unify, without their bindings."
function pl_can_unify__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    return PlFrame_scope(ld) do fr
        rval = PlTerm_unify_term(ld, PL_A(av, 1), PL_A(av, 2))
        PlFrame_discard(ld, fr)
        return rval
    end
end

# PORT: test_cpp.cpp can_unify_ffi as pl_can_unify_ffi__2
"`can_unify_ffi(?A, ?B)`: the same by the C interface."
function pl_can_unify_ffi__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    fid = PL_open_foreign_frame(ld)
    rval = PL_unify(ld, PL_A(av, 1), PL_A(av, 2))
    PL_discard_foreign_frame(ld, fid)
    return rval
end

# PORT: test_cpp.cpp if_then_a as pl_if_then_a__4
"`if_then_a(?A, ?B, :Then, :Else)`: `A = B -> once(Then) ; once(Else)`."
function pl_if_then_a__4(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    return PlFrame_scope(ld) do fr
        t1_t2_unified = PlTerm_unify_term(ld, PL_A(av, 1), PL_A(av, 2))
        t1_t2_unified || PlFrame_rewind(ld, fr)
        return PlCall(ld, t1_t2_unified ? PL_A(av, 3) : PL_A(av, 4)) != 0
    end
end

# PORT: test_cpp.cpp if_then_b as pl_if_then_b__4
"`if_then_b(?A, ?B, :Then, :Else)`: the same with `PlRewindOnFail`."
function pl_if_then_b__4(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    unified = PlRewindOnFail(() -> PlTerm_unify_term(ld, PL_A(av, 1), PL_A(av, 2)), ld)
    return PlCall(ld, unified ? PL_A(av, 3) : PL_A(av, 4)) != 0
end

# PORT: test_cpp.cpp if_then_ffi as pl_if_then_ffi__4
"`if_then_ffi(?A, ?B, :Then, :Else)`: the same by the C interface."
function pl_if_then_ffi__4(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    fid = PL_open_foreign_frame(ld)
    t1_t2_unified = PL_unify(ld, PL_A(av, 1), PL_A(av, 2))
    if !t1_t2_unified
        if PL_exception(ld, 0) != 0
            PL_close_foreign_frame(ld, fid)
            return false
        end
        PL_rewind_foreign_frame(ld, fid)
    end
    rc = PL_call(_query_gd(ld), ld, t1_t2_unified ? PL_A(av, 3) : PL_A(av, 4), 0)
    PL_close_foreign_frame(ld, fid)
    return rc != 0
end

# PORT: test_cpp.cpp eq1 as pl_eq1__2
"`eq1(?A, ?B)`: `A = B`."
function pl_eq1__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlCheckFail(PlTerm_unify_term(ld, PL_A(av, 1), PL_A(av, 2)))
    return true
end

# PORT: test_cpp.cpp eq2 as pl_eq2__2
"`eq2(?A, ?B)`: `A = B`."
pl_eq2__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_term(ld, PL_A(av, 1), PL_A(av, 2))

# PORT: test_cpp.cpp eq3 as pl_eq3__2
"`eq3(?A, ?B)`: `A = B`."
pl_eq3__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlWrap(ld, PL_unify(ld, PL_A(av, 1), PL_A(av, 2)))      # Plx_unify()

# PORT: test_cpp.cpp eq4 as pl_eq4__2
"`eq4(?A, ?B)`: `A = B`."
pl_eq4__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlWrap(ld, PL_unify(ld, PL_A(av, 1), PL_A(av, 2)))      # what Plx_unify() expands to

# PORT: test_cpp.cpp write_list as pl_write_list__1
"`write_list(+List)`: print the elements, a line each."
function pl_write_list__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    return PlStream_scope(ld, Scurout(ld)) do strm
        tail = PlTerm_tail(ld, PL_A(av, 1))
        e = PlTerm_var(ld)
        try
            while PlTerm_tail_next(ld, tail, e)
                PlStream_printf(ld, strm, "%s\n", PlTerm_as_string(ld, e))
            end
        catch ex
            PREDICATE_CATCH(ld, ex)
            PlStream_release(ld, strm)
            return false
        end
        return PlTerm_unify_nil(ld, tail)                   # tail.close()
    end
end

# PORT: test_cpp.cpp cappend as pl_cappend__3
"`cappend(+Xs, ?Ys, ?Zs)`: `append/3` for a complete `Xs`."
function pl_cappend__3(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    l1 = PlTerm_tail(ld, PL_A(av, 1))
    l3 = PlTerm_tail(ld, PL_A(av, 3))
    e = PlTerm_var(ld)
    while PlTerm_tail_next(ld, l1, e)
        PlCheckFail(PlTerm_tail_append(ld, l3, e))
    end
    return PlTerm_unify_term(ld, PL_A(av, 2), l3)
end

# PORT: test_cpp.cpp open_query_options
const open_query_options = PlOptionsFlag{UInt32, 6}(
    "open-query flag",
    (
        "normal" => PL_Q_NORMAL,
        "nodebug" => PL_Q_NODEBUG,
        "catch_exception" => PL_Q_CATCH_EXCEPTION,
        "pass_exception" => PL_Q_PASS_EXCEPTION,
        "allow_exception" => PL_Q_ALLOW_YIELD,
        "ext_status" => PL_Q_EXT_STATUS
    )
)

# PORT: test_cpp.cpp cpp_call_ as pl_cpp_call___3
"`cpp_call_(:Goal, +Flags, +Verbose)`: call `Goal` in a query with `Flags`, and tell what happened."
function pl_cpp_call___3(ld::PL_local_data{T}, av::PlTermv)::foreign_t where {T}
    A1 = PL_A(av, 1)
    flags = PlTerm_integer_as(ld, PL_A(av, 2), Int32) % UInt32
    verbose = PlTerm_integer_as(ld, PL_A(av, 3), Bool)
    names = PlOptionsFlag_as_string(open_query_options, flags)
    flag_str = if isempty(names)
        Vector{UInt8}("cpp_call")
    else
        vcat(codeunits("cpp_call("), names, codeunits(")"))
    end
    return PlStream_scope(ld, Scurout(ld)) do strm
        verbose && PlStream_printf(ld, strm, "%s: %s\n", flag_str, PlTerm_as_string(ld, A1))
        try
            rc = PlCall(ld, A1, flags)
            verbose && _cpp_call_report(ld, strm, A1, flags, rc)
            return reinterpret(foreign_t, rc)
        catch ex
            if ex isa PlException{T} && verbose
                if PlException_is_null(ex)
                    PlStream_printf(ld, strm, "cpp_call except is_null\n")
                else
                    PlStream_printf(
                        ld, strm, "cpp_call exception: %s\n", PlException_as_string(ld, ex)
                    )
                end
            end
            rethrow()
        end
    end
end

# ORIGINAL (S13CPPX3): the `verbose` lines of `cpp_call_/3` after the call.
"Tell the return code `rc` of the query of `goal`, and its exception."
function _cpp_call_report(
    ld::PL_local_data{T}, strm::PlStream, goal::term_t, flags::UInt32, rc::Int
)::Nothing where {T}
    if (flags & PL_Q_EXT_STATUS) != 0
        status_str = if rc == PL_S_EXCEPTION
            "exception"
        elseif rc == PL_S_FALSE
            "false"
        elseif rc == PL_S_TRUE
            "true"
        elseif rc == PL_S_LAST
            "last"
        elseif rc == PL_S_YIELD
            "yield"
        else
            "???"
        end
        PlStream_printf(ld, strm, "... after call, rc=%d: %s\n", rc, status_str)
    else
        PlStream_printf(ld, strm, "... after call, rc=%d\n", rc)
    end
    if rc != 0
        PlStream_printf(
            ld, strm, "cpp_call result: rc=%d: %s\n", rc, PlTerm_as_string(ld, goal)
        )
    else
        ex = PL_exception(ld, 0)
        if ex == 0
            PlStream_printf(ld, strm, "cpp_call failed\n")
        else
            PlStream_printf(ld, strm, "cpp_call failed: ex: %s\n", PlTerm_as_string(ld, ex))
        end
    end
    return nothing
end

# PORT: test_cpp.cpp cpp_atom_codes as pl_cpp_atom_codes__2
"`cpp_atom_codes(?Atom, ?Codes)`: `atom_codes/2`, and a line about it."
function pl_cpp_atom_codes__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    A1, A2 = PL_A(av, 1), PL_A(av, 2)
    rc = PlCall(ld, "atom_codes", PlTermv(ld, (A1, A2)))
    return PlStream_scope(ld, Scurout(ld)) do strm
        if rc == 0
            ex = PlExceptionFromQid(ld)
            if PlException_is_null(ex)
                PlStream_printf(ld, strm, "atom_codes failed\n")
            else
                PlStream_printf(
                    ld, strm, "atom_codes failed: ex: %s\n", PlException_as_string(ld, ex)
                )
            end
            throw(ex)
        end
        PlStream_printf(
            ld, strm, "atom_codes succeeded: %s -> %s\n", PlTerm_as_string(ld, A1),
            PlTerm_as_string(ld, A2)
        )
        return true
    end
end

# PORT: test_cpp.cpp square_roots as pl_square_roots__2
"`square_roots(+End, -List)`: the square roots of 0 to `End`; a large `End` ends in a resource error."
function pl_square_roots__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    end_ = PlTerm_integer_as(ld, PL_A(av, 1), Int32)
    list = PlTerm_tail(ld, PL_A(av, 2))
    for i in 0:end_
        PlCheckFail(PlTerm_tail_append(ld, list, PlTerm_float(ld, sqrt(Float64(i)))))
    end
    return PlTerm_unify_nil(ld, list)
end

# ── memory ────────────────────────────────────────

# PORT: test_cpp.cpp malloc_malloc as pl_malloc_malloc__2
"`malloc_malloc(+Size, -Ptr)`."
pl_malloc_malloc__2(ld::PL_local_data{T}, av::PlTermv) where {T} = PlTerm_unify_pointer(
    ld, PL_A(av, 2), _cpp_new_chars(PlTerm_integer_as(ld, PL_A(av, 1), UInt64))
)

# PORT: test_cpp.cpp free_malloc as pl_free_malloc__1
"`free_malloc(+Ptr)`."
function pl_free_malloc__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    Libc.free(Ptr{Cvoid}(PlTerm_as_pointer(ld, PL_A(av, 1)) % UInt))
    return true
end

# PORT: test_cpp.cpp malloc_PL_malloc as pl_malloc_PL_malloc__2
"`malloc_PL_malloc(+Size, -Ptr)`: by `PL_malloc`."
pl_malloc_PL_malloc__2(ld::PL_local_data{T}, av::PlTermv) where {T} = PlTerm_unify_pointer(
    ld, PL_A(av, 2),
    Int(UInt(PL_malloc(PlTerm_integer_as(ld, PL_A(av, 1), UInt64) % Int)))
)

# PORT: test_cpp.cpp free_PL_malloc as pl_free_PL_malloc__1
"`free_PL_malloc(+Ptr)`: by `PL_free`."
function pl_free_PL_malloc__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PL_free(Ptr{Cvoid}(PlTerm_as_pointer(ld, PL_A(av, 1)) % UInt))
    return true
end

# PORT: test_cpp.cpp malloc_new as pl_malloc_new__2
"`malloc_new(+Size, -Ptr)`: by `new char[]`, which throws without memory."
function pl_malloc_new__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    ptr = _cpp_new_chars(PlTerm_integer_as(ld, PL_A(av, 1), UInt64))
    ptr == 0 && throw(OutOfMemoryError())
    return PlTerm_unify_pointer(ld, PL_A(av, 2), ptr)
end

# PORT: test_cpp.cpp free_delete as pl_free_delete__1
"`free_delete(+Ptr)`: by `delete[]`."
pl_free_delete__1(ld::PL_local_data{T}, av::PlTermv) where {T} = pl_free_malloc__1(ld, av)

# PORT: test_cpp.cpp new_chars as pl_new_chars__2
"`new_chars(+Size, -Ptr)`: by `new char[]`."
pl_new_chars__2(ld::PL_local_data{T}, av::PlTermv) where {T} = pl_malloc_new__2(ld, av)

# PORT: test_cpp.cpp delete_chars as pl_delete_chars__1
"`delete_chars(+Ptr)`: by `delete[]`."
pl_delete_chars__1(ld::PL_local_data{T}, av::PlTermv) where {T} = pl_free_malloc__1(ld, av)

# PORT: test_cpp.cpp MyClass
# DIVERGES: the object lies in C-allocated memory and holds the characters `contents` points to.
"An object handed to Prolog by its address: `contents` is \"foo-bar\"."
struct MyClass
    contents::NTuple{7, UInt8}
end
MyClass() = MyClass(NTuple{7, UInt8}(codeunits("foo-bar")))

# PORT: test_cpp.cpp make_my_object as pl_make_my_object__1
"`make_my_object(-Ptr)`."
function pl_make_my_object__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    myobj = Ptr{MyClass}(Libc.malloc(sizeof(MyClass)))
    myobj == C_NULL && throw(OutOfMemoryError())
    unsafe_store!(myobj, MyClass())
    return PlTerm_unify_pointer(ld, PL_A(av, 1), Int(UInt(myobj)))
end

# PORT: test_cpp.cpp my_object_contents as pl_my_object_contents__2
"`my_object_contents(+Ptr, -String)`."
function pl_my_object_contents__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    myobj = unsafe_load(Ptr{MyClass}(PlTerm_as_pointer(ld, PL_A(av, 1)) % UInt))
    return PlTerm_unify_string(ld, PL_A(av, 2), UInt8[myobj.contents...])
end

# PORT: test_cpp.cpp free_my_object as pl_free_my_object__1
"`free_my_object(+Ptr)`."
pl_free_my_object__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    pl_free_malloc__1(ld, av)

# ── functors, integers, names ────────────────────────────────────────

# PORT: test_cpp.cpp make_functor as pl_make_functor__3
"`make_functor(+Name, ?X, -T)`: `T` is `Name(X)`."
function pl_make_functor__3(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    f = PlFunctor(ld, PlAtom_as_string(ld, PlTerm_as_atom(ld, PL_A(av, 1))), 1)
    A3 = PL_A(av, 3)
    return PlTerm_unify_functor(ld, A3, f) &&
           PlTerm_unify_term(ld, PlTerm_at(ld, A3, 1), PL_A(av, 2))
end

# PORT: test_cpp.cpp cpp_arg as pl_cpp_arg__3
"`cpp_arg(+N, +T, ?Arg)`: `arg/3` for a given `N`."
function pl_cpp_arg__3(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    i = PlTerm_integer_as(ld, PL_A(av, 1), UInt64)
    return PlTerm_unify_term(ld, PlTerm_at(ld, PL_A(av, 2), i), PL_A(av, 3))
end

# PORT: test_cpp.cpp make_uint64 as pl_make_uint64__2
"`make_uint64(+I, -J)`: through a `uint64_t`."
function pl_make_uint64__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlCheckFail(
        PlTerm_unify_integer(ld, PL_A(av, 2), PlTerm_integer_as(ld, PL_A(av, 1), UInt64))
    )
    return true
end

# PORT: test_cpp.cpp make_int64 as pl_make_int64__2
"`make_int64(+I, -J)`: through an `int64_t`."
function pl_make_int64__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    i = PlTerm_get_int64_ex(ld, PL_A(av, 1))
    PlCheckFail(PlTerm_unify_integer(ld, PL_A(av, 2), i))
    return true
end

# PORT: test_cpp.cpp no_gethostname
"Copy a made-up host name to `buf` of `len` bytes: 0, or -1 with `errno` set where it does not fit."
function no_gethostname(buf::Vector{UInt8}, len::Int)::Int
    hostname = codeunits("my_awesome_hostname")
    if len <= 0
        Libc.errno(Libc.ENAMETOOLONG)
        return -1
    end
    n = min(length(hostname), len)                          # strncpy()
    copyto!(buf, 1, hostname, 1, n)
    fill!(view(buf, (n + 1):len), 0x00)
    if buf[len] != 0
        Libc.errno(Libc.ENAMETOOLONG)
        return -1
    end
    return 0
end

# PORT: test_cpp.cpp hostname as pl_hostname__1
"`hostname(-Atom)`."
function pl_hostname__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    buf = Vector{UInt8}(undef, 256)
    no_gethostname(buf, length(buf)) == 0 &&
        return PlTerm_unify_atom(ld, PL_A(av, 1), _cpp_c_str(buf))
    return false
end

# PORT: test_cpp.cpp hostname2 as pl_hostname2__1
"`hostname2(-Atom)`: the same with `PlFail`."
function pl_hostname2__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    buf = Vector{UInt8}(undef, 256)
    no_gethostname(buf, length(buf)) != 0 && throw(PlFail())
    PlCheckFail(PlTerm_unify_atom(ld, PL_A(av, 1), _cpp_c_str(buf)))
    return true
end

# PORT: test_cpp.cpp eq_int64 as pl_eq_int64__2
"`eq_int64(+I, +J)`."
pl_eq_int64__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_eq_int64(ld, PL_A(av, 1), PlTerm_integer_as(ld, PL_A(av, 2), Int64))

# PORT: test_cpp.cpp lt_int64 as pl_lt_int64__2
"`lt_int64(+I, +J)`."
pl_lt_int64__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_lt_int64(ld, PL_A(av, 1), PlTerm_integer_as(ld, PL_A(av, 2), Int64))

# PORT: test_cpp.cpp get_atom_ex as pl_get_atom_ex__2
"`get_atom_ex(+A, -B)`."
pl_get_atom_ex__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_atom_t(ld, PL_A(av, 2), PlTerm_as_atom(ld, PL_A(av, 1)))

# PORT: test_cpp.cpp unify_int_set as pl_unify_int_set__1
"`unify_int_set(?I)`: `I` is 0, by each integer type."
function pl_unify_int_set__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    A1 = PL_A(av, 1)
    PlCheckFail(PlTerm_unify_integer(ld, A1, Cint(0)))
    PlCheckFail(PlTerm_unify_integer(ld, A1, Cuint(0)))
    PlCheckFail(PlTerm_unify_integer(ld, A1, Clong(0)))
    PlCheckFail(PlTerm_unify_integer(ld, A1, Culong(0)))
    PlCheckFail(PlTerm_unify_integer(ld, A1, Csize_t(0)))
    PlCheckFail(PlTerm_unify_integer(ld, A1, Int32(0)))
    PlCheckFail(PlTerm_unify_integer(ld, A1, UInt32(0)))
    PlCheckFail(PlTerm_unify_integer(ld, A1, Int64(0)))
    PlCheckFail(PlTerm_unify_integer(ld, A1, UInt64(0)))
    return true
end

# ── nil, by the C interface, the class and a checked call ────────────────────────────────────────

# PORT: test_cpp.cpp c_PL_unify_nil as pl_c_PL_unify_nil__1
pl_c_PL_unify_nil__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PL_unify_nil(ld, PL_A(av, 1))

# PORT: test_cpp.cpp cpp_unify_nil as pl_cpp_unify_nil__1
pl_cpp_unify_nil__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_nil(ld, PL_A(av, 1))

# PORT: test_cpp.cpp check_c_PL_unify_nil as pl_check_c_PL_unify_nil__1
function pl_check_c_PL_unify_nil__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlEx(ld, PL_unify_nil(ld, PL_A(av, 1)))
    return true
end

# PORT: test_cpp.cpp c_PL_unify_nil_ex as pl_c_PL_unify_nil_ex__1
pl_c_PL_unify_nil_ex__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PL_unify_nil_ex(ld, PL_A(av, 1))

# PORT: test_cpp.cpp cpp_unify_nil_ex as pl_cpp_unify_nil_ex__1
function pl_cpp_unify_nil_ex__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlEx(ld, PL_unify_nil_ex(ld, PL_A(av, 1)))              # A1.unify_nil_ex()
    return true
end

# PORT: test_cpp.cpp check_c_PL_unify_nil_ex as pl_check_c_PL_unify_nil_ex__1
function pl_check_c_PL_unify_nil_ex__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlEx(ld, PL_unify_nil_ex(ld, PL_A(av, 1)))
    return true
end

# PORT: test_cpp.cpp c_PL_get_nil as pl_c_PL_get_nil__1
pl_c_PL_get_nil__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PL_get_nil(ld, PL_A(av, 1))

# PORT: test_cpp.cpp cpp_as_nil as pl_cpp_as_nil__1
function pl_cpp_as_nil__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlTerm_as_nil(ld, PL_A(av, 1))
    return true
end

# PORT: test_cpp.cpp check_c_PL_get_nil as pl_check_c_PL_get_nil__1
function pl_check_c_PL_get_nil__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlEx(ld, PL_get_nil(ld, PL_A(av, 1)))
    return true
end

# PORT: test_cpp.cpp check_c_PL_get_nil_ex as pl_check_c_PL_get_nil_ex__1
function pl_check_c_PL_get_nil_ex__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlEx(ld, PL_get_nil_ex(ld, PL_A(av, 1)))
    return true
end

# ── range_cpp/3 ────────────────────────────────────────

# PORT: test_cpp.cpp RangeCtxt
"The state of `range_cpp/3`: the next number and the end."
struct RangeCtxt
    i::Clong
    high::Clong
end

# PORT: test_cpp.cpp range_cpp as pl_range_cpp__3
"`range_cpp(+Low, +High, -Result)`: as `range_ffialloc/3` of test_ffi."
function pl_range_cpp__3(
    ld::PL_local_data{T}, av::PlTermv, handle::control_t{T}
)::foreign_t where {T}
    return PlControl_context_unique_ptr(handle, RangeCtxt) do ctxt
        control = PL_foreign_control(handle)
        if control == FRG_FIRST_CALL
            low = PlTerm_integer_as(ld, PL_A(av, 1), Int64)
            high = PlTerm_integer_as(ld, PL_A(av, 2), Int64)
            cpp_reset_new!(ctxt, RangeCtxt(low, high))
        elseif control != FRG_REDO                          # PL_PRUNED
            return FTRUE
        end
        c = unsafe_load(ctxt.ptr)
        (c.i >= c.high || !PlTerm_unify_integer(ld, PL_A(av, 3), c.i)) && return FFALSE
        c.i + 1 >= c.high && return FTRUE                   # last result: no choice point
        unsafe_store!(ctxt.ptr, RangeCtxt(c.i + 1, c.high))
        return PL_retry_address(cpp_release!(ctxt))         # succeed with a choice point
    end
end

# ── ways to fail, ways to unify a text ────────────────────────────────────────

# PORT: test_cpp.cpp unify_zero_0 as pl_unify_zero_0__1
# DIVERGES: upstream registers it as a C function, by `PlRegister` itself; here it has the wrapper of the others.
pl_unify_zero_0__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlWrap(ld, PL_unify_integer(ld, PL_A(av, 1), 0))

# PORT: test_cpp.cpp unify_zero_1 as pl_unify_zero_1__1
function pl_unify_zero_1__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlWrap(ld, PL_unify_integer(ld, PL_A(av, 1), 0)) || return false
    return true
end

# PORT: test_cpp.cpp unify_zero_2 as pl_unify_zero_2__1
function pl_unify_zero_2__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlWrap(ld, PL_unify_integer(ld, PL_A(av, 1), 0)) || throw(PlFail())
    return true
end

# PORT: test_cpp.cpp unify_zero_3 as pl_unify_zero_3__1
function pl_unify_zero_3__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlCheckFail(PlWrap(ld, PL_unify_integer(ld, PL_A(av, 1), 0)))
    return true
end

# PORT: test_cpp.cpp unify_zero_4 as pl_unify_zero_4__1
function pl_unify_zero_4__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlCheckFail(PlTerm_unify_integer(ld, PL_A(av, 1), 0))
    return true
end

# PORT: test_cpp.cpp unify_zero_5 as pl_unify_zero_5__1
pl_unify_zero_5__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_integer(ld, PL_A(av, 1), 0)

# PORT: test_cpp.cpp unify_foo_atom_1 as pl_unify_foo_atom_1__1
pl_unify_foo_atom_1__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_chars(ld, PL_A(av, 1), PL_ATOM | Int(REP_ISO_LATIN_1), "foo")

# PORT: test_cpp.cpp unify_foo_string_1 as pl_unify_foo_string_1__1
pl_unify_foo_string_1__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_chars(ld, PL_A(av, 1), PL_STRING | Int(REP_ISO_LATIN_1), "foo")

# PORT: test_cpp.cpp unify_foo_atom_2a1 as pl_unify_foo_atom_2a1__1
function pl_unify_foo_atom_2a1__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    foo = PlAtom(ld, "foo")
    return PlTerm_unify_atom_t(ld, PL_A(av, 1), foo)
end

# PORT: test_cpp.cpp unify_foo_atom_2a2 as pl_unify_foo_atom_2a2__1
pl_unify_foo_atom_2a2__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_atom_t(ld, PL_A(av, 1), PlAtom(ld, "foo"))

# PORT: test_cpp.cpp unify_foo_atom_2b as pl_unify_foo_atom_2b__1
pl_unify_foo_atom_2b__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_atom_t(ld, PL_A(av, 1), PlAtom(ld, Vector{UInt8}("foo")))

# PORT: test_cpp.cpp unify_foo_string_2a as pl_unify_foo_string_2a__1
pl_unify_foo_string_2a__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_term(ld, PL_A(av, 1), PlTerm_string(ld, "foo"))

# PORT: test_cpp.cpp unify_foo_string_2b as pl_unify_foo_string_2b__1
pl_unify_foo_string_2b__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_term(ld, PL_A(av, 1), PlTerm_string(ld, Vector{UInt8}("foo")))

# PORT: test_cpp.cpp unify_foo_string_2c as pl_unify_foo_string_2c__1
pl_unify_foo_string_2c__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_term(ld, PL_A(av, 1), PlTerm_string(ld, "世界", REP_UTF8))

# ── writing a list of atoms ────────────────────────────────────────

# PORT: test_cpp.cpp pl_write_atoms_cpp as pl_pl_write_atoms_cpp__1
"`pl_write_atoms_cpp(+List)`: print the elements, a line each."
function pl_pl_write_atoms_cpp__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    return PlStream_scope(ld, Scurout(ld)) do strm
        tail = PL_copy_term_ref(ld, PL_A(av, 1))
        head = PlTerm_var(ld)
        while PlWrap(ld, PL_get_list_ex(ld, tail, head, tail))
            PlStream_printf(ld, strm, "%s\n", PlTerm_as_string(ld, head))
        end
        PlEx(ld, PL_get_nil_ex(ld, tail))
        return true
    end
end

# PORT: test_cpp.cpp pl_write_atoms_c as pl_pl_write_atoms_c__1
"`pl_write_atoms_c(+List)`: the same for atoms, by the C interface."
function pl_pl_write_atoms_c__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    head = PL_new_term_ref(ld)
    tail = PL_copy_term_ref(ld, PL_A(av, 1))
    rc = true
    strm = PL_acquire_stream(Scurout(ld))
    strm === nothing && return false
    while rc && PL_get_list_ex(ld, tail, head, tail)
        s = PL_get_chars(ld, head, CVT_ATOM | REP_MB | CVT_EXCEPTION)
        if s === nothing
            rc = false
        else
            Sfprintf(strm, "%s\n", s)
        end
    end
    PlEx(ld, PL_release_stream(ld, strm))
    return rc && PL_get_nil_ex(ld, tail)
end

# ── blobs: MyBlob ────────────────────────────────────────

# PORT: test_cpp.cpp MyConnection
"What a `MyBlob` holds: a name; parts of it make the operations fail, to test the handling of errors."
struct MyConnection
    name::Vector{UInt8}
    function MyConnection(_name::Vector{UInt8})
        _cpp_contains(_name, "FAIL_connection") && throw(
            cpp_std_exception(vcat(codeunits("MyConnection-fail("), _name, codeunits(")")))
        )
        return new(_name)
    end
end

# PORT: test_cpp.cpp name_contains as _cpp_contains
"Whether `substr` occurs in `name`."
_cpp_contains(name::Vector{UInt8}, substr::String)::Bool =
    findfirst(Vector{UInt8}(substr), name) !== nothing

# PORT: test_cpp.cpp open as MyConnection_open
MyConnection_open(c::MyConnection)::Bool = !_cpp_contains(c.name, "FAIL_open")

# PORT: test_cpp.cpp close as MyConnection_close
MyConnection_close(c::MyConnection)::Bool = !_cpp_contains(c.name, "FAIL_close")

# PORT: test_cpp.cpp portray as MyConnection_portray
MyConnection_portray(ld::PL_local_data{T}, c::MyConnection, strm::PlStream) where {T} =
    PlStream_printf(ld, strm, "Connection(name=%s)", c.name)

# PORT: test_cpp.cpp MyBlob
"The object of a `<my_blob>`: a connection, `nothing` once it is closed."
mutable struct MyBlob <: PlBlob
    this::Int64
    symbol_::word
    connection::Union{Nothing, MyConnection}
    const blob_name::Vector{UInt8}
end

# PORT: test_cpp.cpp my_blob
const my_blob = PL_BLOB_DEFINITION(MyBlob, "my_blob")
PlBlob_blob_t(::Type{MyBlob})::PL_blob_t = my_blob

# PORT: test_cpp.cpp MyBlob as MyBlob_new
"`new MyBlob(connection_name)`."
function MyBlob_new(ld::PL_local_data{T}, connection_name::Vector{UInt8})::MyBlob where {T}
    connection = MyConnection(connection_name)
    b = MyBlob(0, word(0), connection, connection_name)
    MyConnection_open(connection) || throw(MyBlobError(ld, b, "my_blob_open_error"))
    _cpp_contains(b.blob_name, "FAIL_new") && throw(MyBlobError(ld, b, "my_blob_fail_new"))
    return PlBlob_new!(ld, b)
end

# PORT: test_cpp.cpp ~MyBlob as PlBlob_destructor
function PlBlob_destructor(ld::PL_local_data{T}, b::MyBlob)::Nothing where {T}
    if !MyBlob_close(b)
        # the connection is gone after close(): the first name is empty
        Sdprintf(
            Serror(ld)::IOSTREAM, "***ERROR: Close MyBlob failed: (%s) (%s)\n",
            MyBlob_name(b),
            b.blob_name
        )
    end
    return nothing
end

# PORT: test_cpp.cpp name as MyBlob_name
function MyBlob_name(b::MyBlob)::Vector{UInt8}
    c = b.connection
    return c === nothing ? UInt8[] : c.name
end

# PORT: test_cpp.cpp close as MyBlob_close
"Close the connection, if there is one; false where that failed."
function MyBlob_close(b::MyBlob)::Bool
    c = b.connection
    c === nothing && return true
    rc = MyConnection_close(c)
    b.connection = nothing
    return rc
end

# PORT: test_cpp.cpp MyBlobError
"The exception `error(Error(Blob), _)`."
MyBlobError(ld::PL_local_data{T}, b::MyBlob, error::String) where {T} =
    PlGeneralError(ld, PlCompound(ld, error, PlTermv(ld, (PlBlob_symbol_term(ld, b),))))

# PORT: test_cpp.cpp compare_fields as PlBlob_compare_fields
function PlBlob_compare_fields(ld::PL_local_data{T}, a::MyBlob, b::MyBlob)::Int where {T}
    _cpp_contains(a.blob_name, "FAIL_compare") &&
        throw(MyBlobError(ld, a, "my_blob_compare_error"))
    rc = _cpp_compare(MyBlob_name(a), MyBlob_name(b))
    return if rc < 0
        -42
    elseif rc > 0
        42
    else
        0
    end                   # any negative or positive value will do
end

# PORT: test_cpp.cpp write_fields as PlBlob_write_fields
function PlBlob_write_fields(
    ld::PL_local_data{T}, b::MyBlob, s::IOSTREAM, flags::Int
)::Bool where {T}
    _cpp_contains(b.blob_name, "FAIL_write") &&
        throw(MyBlobError(ld, b, "my_blob_write_error"))
    return PlStream_scope(ld, s) do strm
        PlStream_printf(ld, strm, ",")
        return MyBlob_write_fields_only(ld, b, strm)
    end
end

# PORT: test_cpp.cpp write_fields_only as MyBlob_write_fields_only
function MyBlob_write_fields_only(
    ld::PL_local_data{T}, b::MyBlob, strm::PlStream
)::Bool where {T}
    c = b.connection
    if c === nothing
        PlStream_printf(ld, strm, "closed")
    else
        MyConnection_portray(ld, c, strm)
    end
    return true
end

# PORT: test_cpp.cpp portray as MyBlob_portray
function MyBlob_portray(ld::PL_local_data{T}, b::MyBlob, strm::PlStream)::Bool where {T}
    PlStream_printf(ld, strm, "MyBlob(")
    MyBlob_write_fields_only(ld, b, strm)
    PlStream_printf(ld, strm, ")")
    return true
end

# PORT: test_cpp.cpp create_my_blob as pl_create_my_blob__2
"`create_my_blob(+Name, -MyBlob)`."
function pl_create_my_blob__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    ref = MyBlob_new(ld, PlAtom_as_string(ld, PlTerm_as_atom(ld, PL_A(av, 1))))
    return PlTerm_unify_blob(ld, PL_A(av, 2), ref)
end

# PORT: test_cpp.cpp close_my_blob as pl_close_my_blob__1
"`close_my_blob(+MyBlob)`: close the connection, once."
function pl_close_my_blob__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    ref = PlBlobV_cast_ex(ld, MyBlob, PL_A(av, 1))
    @assert PL_compare(ld, PL_A(av, 1), PlBlob_symbol_term(ld, ref)) == 0
    MyBlob_close(ref) || throw(MyBlobError(ld, ref, "my_blob_close_error"))
    return true
end

# PORT: test_cpp.cpp portray_my_blob as pl_portray_my_blob__2
"`portray_my_blob(+Stream, +MyBlob)`."
function pl_portray_my_blob__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    ref = PlBlobV_cast_ex(ld, MyBlob, PL_A(av, 2))
    return PlStream_scope(strm -> MyBlob_portray(ld, ref, strm), ld, PL_A(av, 1), UInt32(0))
end

# ── blobs: MyFileBlob ────────────────────────────────────────

# PORT: test_cpp.cpp MyFileBlob
"The object of a `<my_file_blob>`: a C file, null once it is closed."
mutable struct MyFileBlob <: PlBlob
    this::Int64
    symbol_::word
    file_::Ptr{Cvoid}
    const mode_::Vector{UInt8}
    const flags_::Int32
    const filename_::Vector{UInt8}
    const buffer_::Vector{UInt8}        # used by read(), to avoid re-allocation
end

# PORT: test_cpp.cpp my_file_blob
const my_file_blob = PL_BLOB_DEFINITION(MyFileBlob, "my_file_blob")
PlBlob_blob_t(::Type{MyFileBlob})::PL_blob_t = my_file_blob

# PORT: test_cpp.cpp MyFileBlob_options
const MyFileBlob_options = PlOptionsFlag{Int32, 8}(
    "MyFileBlob-options",
    (
        "absolute" => Int32(PL_FILE_ABSOLUTE),
        "ospath" => Int32(PL_FILE_OSPATH),
        "search" => Int32(PL_FILE_SEARCH),
        "exist" => Int32(PL_FILE_EXIST),
        "read" => Int32(PL_FILE_READ),
        "write" => Int32(PL_FILE_WRITE),
        "execute" => Int32(PL_FILE_EXECUTE),
        "noerrors" => Int32(PL_FILE_NOERRORS)
    )
)

# PORT: test_cpp.cpp MyFileBlob as MyFileBlob_new
"`new MyFileBlob(filename, mode, flags)`: open the file."
function MyFileBlob_new(
    ld::PL_local_data{T}, filename::term_t, mode::term_t, flags::term_t
)::MyFileBlob where {T}
    mode_ = PlTerm_as_string(ld, mode)
    flags_ = PlOptionsFlag_lookup_list(ld, MyFileBlob_options, flags)
    filename_ = PlTerm_get_file_name(ld, filename, Int(flags_))
    file_ = @ccall fopen(
        String(_cpp_c_str(filename_))::Cstring, String(_cpp_c_str(mode_))::Cstring
    )::Ptr{Cvoid}
    file_ == C_NULL &&
        throw(PlExistenceError(ld, "my_file_blob_open", PlTerm_string(ld, filename_)))
    return PlBlob_new!(
        ld, MyFileBlob(0, word(0), file_, mode_, flags_, filename_, UInt8[])
    )
end

# PORT: test_cpp.cpp read as MyFileBlob_read
# DIVERGES: a negative `count` is the `std::length_error` its conversion to `size_t` ends in; a closed file gives nothing
# (`fread` of a null file is not defined).
"The next `count` bytes of the file, or what there is."
function MyFileBlob_read(b::MyFileBlob, count::Int64)::Vector{UInt8}
    count < 0 && throw(cpp_std_exception(Vector{UInt8}("vector::_M_default_append")))
    b.file_ == C_NULL && return UInt8[]
    resize!(b.buffer_, count)
    buffer = b.buffer_
    n = @ccall fread(
        buffer::Ptr{UInt8}, 1::Csize_t, count::Csize_t, b.file_::Ptr{Cvoid}
    )::Csize_t
    return buffer[1:Int(n)]
end

# PORT: test_cpp.cpp ~MyFileBlob as PlBlob_destructor
function PlBlob_destructor(ld::PL_local_data{T}, b::MyFileBlob)::Nothing where {T}
    MyFileBlob_close(b) || Sdprintf(
        Serror(ld)::IOSTREAM, "***ERROR: Close MyFileBlob failed: (%s)\n", b.filename_
    )
    return nothing
end

# PORT: test_cpp.cpp close as MyFileBlob_close
"Close the file, if it is open; false where that failed."
function MyFileBlob_close(b::MyFileBlob)::Bool
    file = b.file_
    file == C_NULL && return true
    b.file_ = C_NULL
    return (@ccall fclose(file::Ptr{Cvoid})::Cint) == 0
end

# PORT: test_cpp.cpp MyFileBlobError
"The exception `error(Error(Blob), _)`."
MyFileBlobError(ld::PL_local_data{T}, b::MyFileBlob, error::String) where {T} =
    PlGeneralError(ld, PlCompound(ld, error, PlTermv(ld, (PlBlob_symbol_term(ld, b),))))

# PORT: test_cpp.cpp compare_fields as PlBlob_compare_fields
PlBlob_compare_fields(ld::PL_local_data{T}, a::MyFileBlob, b::MyFileBlob) where {T} =
    _cpp_compare(a.filename_, b.filename_)

# PORT: test_cpp.cpp write_fields as PlBlob_write_fields
function PlBlob_write_fields(
    ld::PL_local_data{T}, b::MyFileBlob, s::IOSTREAM, flags::Int
)::Bool where {T}
    return PlStream_scope(ld, s) do strm
        PlStream_printf(ld, strm, ",")
        return MyFileBlob_write_fields_only(ld, b, strm)
    end
end

# PORT: test_cpp.cpp write_fields_only as MyFileBlob_write_fields_only
function MyFileBlob_write_fields_only(
    ld::PL_local_data{T}, b::MyFileBlob, strm::PlStream
)::Bool where {T}
    PlStream_printf(ld, strm, "%s", b.filename_)
    b.file_ == C_NULL && PlStream_printf(ld, strm, "-CLOSED")
    return true
end

# PORT: test_cpp.cpp portray as MyFileBlob_portray
function MyFileBlob_portray(
    ld::PL_local_data{T}, b::MyFileBlob, strm::PlStream
)::Bool where {T}
    PlStream_printf(ld, strm, "MyFileBlob(")
    MyFileBlob_write_fields_only(ld, b, strm)
    PlStream_printf(ld, strm, ")")
    return true
end

# PORT: test_cpp.cpp my_file_open as pl_my_file_open__4
"`my_file_open(-Blob, +Name, +Mode, +Flags)`."
pl_my_file_open__4(ld::PL_local_data{T}, av::PlTermv) where {T} = PlTerm_unify_blob(
    ld, PL_A(av, 1), MyFileBlob_new(ld, PL_A(av, 2), PL_A(av, 3), PL_A(av, 4))
)

# PORT: test_cpp.cpp my_file_close as pl_my_file_close__1
"`my_file_close(+Blob)`."
function pl_my_file_close__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    ref = PlBlobV_cast_ex(ld, MyFileBlob, PL_A(av, 1))
    MyFileBlob_close(ref) || throw(MyFileBlobError(ld, ref, "my_file_blob_close_error"))
    return true
end

# PORT: test_cpp.cpp my_file_filename_atom as pl_my_file_filename_atom__2
"`my_file_filename_atom(+Blob, -Atom)`."
pl_my_file_filename_atom__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_atom(
        ld, PL_A(av, 2), PlBlobV_cast_ex(ld, MyFileBlob, PL_A(av, 1)).filename_
    )

# PORT: test_cpp.cpp my_file_filename_string as pl_my_file_filename_string__2
"`my_file_filename_string(+Blob, -String)`."
pl_my_file_filename_string__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_string(
        ld, PL_A(av, 2), PlBlobV_cast_ex(ld, MyFileBlob, PL_A(av, 1)).filename_
    )

# PORT: test_cpp.cpp my_file_read as pl_my_file_read__3
"`my_file_read(+Blob, +Count, -String)`."
function pl_my_file_read__3(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    ref = PlBlobV_cast_ex(ld, MyFileBlob, PL_A(av, 1))
    count = PlTerm_integer_as(ld, PL_A(av, 2), Int64)
    return PlTerm_unify_string(ld, PL_A(av, 3), MyFileBlob_read(ref, count))
end

# PORT: test_cpp.cpp my_file_blob_portray as pl_my_file_blob_portray__2
"`my_file_blob_portray(+Stream, +Blob)`."
function pl_my_file_blob_portray__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    ref = PlBlobV_cast_ex(ld, MyFileBlob, PL_A(av, 2))
    return PlStream_scope(
        strm -> MyFileBlob_portray(ld, ref, strm), ld, PL_A(av, 1), UInt32(0)
    )
end

# ── blobs: a map of strings ────────────────────────────────────────

# PORT: test_cpp.cpp MapStrStr
# DIVERGES: `std::map` is a vector of pairs in the order of the keys' bytes; an iterator is the key it points to
# (`nothing`: the end), so it stays valid when other entries come and go, as `std::map`'s does.
"The object of a `<map_str_str>`: a map from strings to strings, and the number of enumerations that hold it."
mutable struct MapStrStr <: PlBlob
    this::Int64
    symbol_::word
    const refcount_lock::ReentrantLock
    refcount::Clong
    const data::Vector{Pair{Vector{UInt8}, Vector{UInt8}}}
end
MapStrStr() =
    MapStrStr(0, word(0), ReentrantLock(), 0, Pair{Vector{UInt8}, Vector{UInt8}}[])

# PORT: test_cpp.cpp map_str_str_blob
const map_str_str_blob = PL_BLOB_DEFINITION(MapStrStr, "map_str_str")
PlBlob_blob_t(::Type{MapStrStr})::PL_blob_t = map_str_str_blob

# ORIGINAL (S13CPPX3): the place of `std::map`'s tree search.
"The index of the first entry whose key is not before `key`."
function _map_str_str_index(m::MapStrStr, key::Vector{UInt8})::Int
    lo, hi = 1, length(m.data) + 1
    while lo < hi
        mid = (lo + hi) >>> 1
        if isless(m.data[mid].first, key)
            lo = mid + 1
        else
            hi = mid
        end
    end
    return lo
end

# PORT: test_cpp.cpp insert_or_assign as MapStrStr_insert_or_assign
function MapStrStr_insert_or_assign(
    m::MapStrStr, key::Vector{UInt8}, value::Vector{UInt8}
)::Nothing
    i = _map_str_str_index(m, key)
    if i <= length(m.data) && m.data[i].first == key
        m.data[i] = key => value
    else
        insert!(m.data, i, key => value)
    end
    return nothing
end

# PORT: test_cpp.cpp erase_if_present as MapStrStr_erase_if_present
function MapStrStr_erase_if_present(m::MapStrStr, key::Vector{UInt8})::Nothing
    i = _map_str_str_index(m, key)
    i <= length(m.data) && m.data[i].first == key && deleteat!(m.data, i)
    return nothing
end

# PORT: test_cpp.cpp find as MapStrStr_find
"The value of `key`, or `nothing`."
function MapStrStr_find(m::MapStrStr, key::Vector{UInt8})::Union{Nothing, Vector{UInt8}}
    i = _map_str_str_index(m, key)
    return i <= length(m.data) && m.data[i].first == key ? m.data[i].second : nothing
end

# PORT: test_cpp.cpp lower_bound as MapStrStr_lower_bound
"The first key that is not before `key`, or `nothing`; for the empty `key` this is `begin()`."
function MapStrStr_lower_bound(
    m::MapStrStr, key::Vector{UInt8}
)::Union{Nothing, Vector{UInt8}}
    i = _map_str_str_index(m, key)
    return i <= length(m.data) ? m.data[i].first : nothing
end

# PORT: test_cpp.cpp incr_ref as MapStrStr_incr_ref
function MapStrStr_incr_ref(ld::PL_local_data{T}, m::MapStrStr)::Nothing where {T}
    @lock m.refcount_lock begin
        m.refcount += 1
        PlBlob_register_ref(ld, m)
    end
    return nothing
end

# PORT: test_cpp.cpp decr_ref as MapStrStr_decr_ref
function MapStrStr_decr_ref(ld::PL_local_data{T}, m::MapStrStr)::Nothing where {T}
    @lock m.refcount_lock begin
        m.refcount -= 1
        PlBlob_unregister_ref(ld, m)
    end
    return nothing
end

# PORT: test_cpp.cpp str_starts_with
"Whether `str` begins with `prefix`."
str_starts_with(str::Vector{UInt8}, prefix::Vector{UInt8})::Bool =
    length(str) >= length(prefix) && view(str, 1:length(prefix)) == prefix

# PORT: test_cpp.cpp MapStrStrEnumState
"The state of `enum_map_str_str/4`: the map, which it holds a reference on, the next key and the prefix."
mutable struct MapStrStrEnumState
    const ref::MapStrStr
    it::Union{Nothing, Vector{UInt8}}
    const prefix::Vector{UInt8}
end

# PORT: test_cpp.cpp MapStrStrEnumState as MapStrStrEnumState_new
"`new MapStrStrEnumState(ref, prefix)`: at the first key that is not before `prefix`, with a reference on the map."
function MapStrStrEnumState_new(
    ld::PL_local_data{T}, ref::MapStrStr, prefix::Vector{UInt8}
)::MapStrStrEnumState where {T}
    state = MapStrStrEnumState(ref, MapStrStr_lower_bound(ref, prefix), prefix)
    MapStrStr_incr_ref(ld, ref)
    return state
end

# PORT: test_cpp.cpp key_starts_with_prefix as MapStrStrEnumState_key_starts_with_prefix
function MapStrStrEnumState_key_starts_with_prefix(state::MapStrStrEnumState)::Bool
    it = state.it
    return it !== nothing && str_starts_with(it, state.prefix)
end

# ORIGINAL (S13CPPX3): `state->it++`.
"Move to the key after the current one."
function _enum_state_next!(state::MapStrStrEnumState)::Nothing
    m = state.ref
    i = _map_str_str_index(m, state.it::Vector{UInt8})
    i <= length(m.data) && m.data[i].first == state.it && (i += 1)
    state.it = i <= length(m.data) ? m.data[i].first : nothing
    return nothing
end

# ── the statics ────────────────────────────────────────

# ORIGINAL (S13CPPX3): the statics of test_cpp.cpp that hold atoms and records, one set per database (`cpp_state`), and the
# states of the open choice points of `enum_map_str_str/4`, which upstream allocates with `new`.
"The statics of the plugin test_cpp in a database."
mutable struct test_cpp_statics{T} <: AbstractSfilter
    const lock_::ReentrantLock
    const map_atom_atom::AtomMap_PlAtom{T}
    const map_atom_term::AtomMap_PlTerm{T}
    const name_to_term::Vector{Tuple{String, record{T}, record{T}}}
    const int_info_static::Vector{Tuple{String, record{T}}}         # in the order of the names
    const enum_states::Dict{Int, MapStrStrEnumState}
    last_state::Int
end
test_cpp_statics{T}() where {T} = test_cpp_statics{T}(
    ReentrantLock(), AtomMap_PlAtom{T}("add", "atom_atom"),
    AtomMap_PlTerm{T}("insert", "atom_term"), Tuple{String, record{T}, record{T}}[],
    Tuple{String, record{T}}[], Dict{Int, MapStrStrEnumState}(), 0
)

"The statics of the plugin in the database of `ld`."
_test_cpp(ld::PL_local_data{T}) where {T} =
    cpp_state(_query_gd(ld), test_cpp_statics{T})::test_cpp_statics{T}

# PORT: test_cpp.cpp name_to_term as _init_name_to_term!
"Fill the static map `name_to_term`, as the plugin's load does upstream."
function _init_name_to_term!(ld::PL_local_data{T})::Nothing where {T}
    st = _test_cpp(ld)
    @lock st.lock_ begin
        isempty(st.name_to_term) || return nothing
        for (name, i, s) in (("one", 1, "eins"), ("two", 2, "zwei"))
            first_ = PlTerm_record(ld, PlTerm_integer(ld, i))
            second = PlTerm_record(ld, PlTerm_string(ld, s))
            push!(st.name_to_term, (name, first_, second))
        end
    end
    return nothing
end

# ORIGINAL (S13CPPX3): `name_to_term.find(key)`.
"The two records of `key`, or `nothing`."
function _name_to_term_find(
    ld::PL_local_data{T}, key::Vector{UInt8}
)::Union{Nothing, Tuple{record{T}, record{T}}} where {T}
    for (name, first_, second) in _test_cpp(ld).name_to_term
        codeunits(name) == key && return (first_, second)
    end
    return nothing
end

# PORT: test_cpp.cpp name_to_terms as pl_name_to_terms__3
"`name_to_terms(+Name, -Int, -String)`: two recorded terms."
function pl_name_to_terms__3(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlTerm_must_be_atom_or_string(ld, PL_A(av, 1))
    it = _name_to_term_find(ld, PlTerm_as_string(ld, PL_A(av, 1)))
    it === nothing && return false
    return PlRewindOnFail(ld) do
        PlTerm_unify_term(ld, PL_A(av, 2), PlRecord_term(ld, it[1])) &&
            PlTerm_unify_term(ld, PL_A(av, 3), PlRecord_term(ld, it[2]))
    end
end

# PORT: test_cpp.cpp name_to_terms2 as pl_name_to_terms2__3
"`name_to_terms2(+Name, -Int, -String)`: the same with a frame."
function pl_name_to_terms2__3(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlTerm_must_be_atom_or_string(ld, PL_A(av, 1))
    it = _name_to_term_find(ld, PlTerm_as_string(ld, PL_A(av, 1)))
    it === nothing && return false
    PlTerm_unify_term(ld, PL_A(av, 2), PlRecord_term(ld, it[1])) || return false
    return PlFrame_scope(ld) do fr
        PlTerm_unify_term(ld, PL_A(av, 3), PlRecord_term(ld, it[2])) && return true
        PlFrame_discard(ld, fr)
        return false
    end
end

# ── int_info/2 ────────────────────────────────────────

# PORT: test_cpp.cpp DECLS_ROW as _decls_row
"The name, size and limits of the C integer type `ty`."
_decls_row(name::String, ::Type{ty}) where {ty <: Integer} =
    (name, sizeof(ty), Int128(typemin(ty)), Int128(typemax(ty)))

# PORT: test_cpp.cpp DECLS as test_cpp_decls
const test_cpp_decls = (
    _decls_row("bool", Bool),
    _decls_row("char", Cchar),
    _decls_row("signed char", Int8),
    _decls_row("unsigned char", Cuchar),
    _decls_row("wchar_t", Cwchar_t),
    _decls_row("char16_t", UInt16),
    _decls_row("char32_t", UInt32),
    _decls_row("short", Cshort),
    _decls_row("unsigned short", Cushort),
    _decls_row("int", Cint),
    _decls_row("unsigned int", Cuint),
    _decls_row("long", Clong),
    _decls_row("unsigned long", Culong),
    _decls_row("long long", Clonglong),
    _decls_row("unsigned long long", Culonglong),
    _decls_row("size_t", Csize_t),
    _decls_row("int16_t", Int16),
    _decls_row("uint16_t", UInt16),
    _decls_row("int32_t", Int32),
    _decls_row("uint32_t", UInt32),
    _decls_row("uint64_t", UInt64),
    _decls_row("int64_t", Int64),
    _decls_row("intptr_t", Cptrdiff_t),
    _decls_row("uintptr_t", Csize_t)
)

# PORT: test_cpp.cpp IntInfoCtxt
"The state of `int_info/2`: the place in the map of the next entry, from 1; the map is `int_info_static` of the statics."
struct IntInfoCtxt
    it::Clong
end

# PORT: test_cpp.cpp IntInfoCtxt as _int_info
"The map `int_info_static` in the order of its names, filled on first use."
function _int_info(ld::PL_local_data{T})::Vector{Tuple{String, record{T}}} where {T}
    st = _test_cpp(ld)
    @lock st.lock_ begin
        isempty(st.int_info_static) || return st.int_info_static
        num =
            (v::Int128) ->
                v < 0 ? PlTerm_integer(ld, Int64(v)) : PlTerm_integer(ld, UInt64(v))
        for (name, size, x_min, x_max) in test_cpp_decls
            args = PlTermv(
                ld,
                (PlTerm_atom(ld, name), PlTerm_integer(ld, size), num(x_min), num(x_max))
            )
            push!(
                st.int_info_static,
                (name, PlTerm_record(ld, PlCompound(ld, "int_info", args)))
            )
        end
        sort!(st.int_info_static; by=first)
        return st.int_info_static
    end
end

# ORIGINAL (S13CPPX3): `ctxt->int_info->find(name)`; the map is read from the statics, so also on a call with a given name.
"The record of the integer type `name`, or `nothing`."
function _int_info_find(
    ld::PL_local_data{T}, name::Vector{UInt8}
)::Union{Nothing, record{T}} where {T}
    for (n, r) in _int_info(ld)
        codeunits(n) == name && return r
    end
    return nothing
end

# PORT: test_cpp.cpp int_info_RewindOnFail
"Unify `result` with the entry of `name`; where that fails, without its bindings."
function int_info_RewindOnFail(
    ld::PL_local_data{T}, name::Vector{UInt8}, result::term_t
)::Bool where {T}
    r = _int_info_find(ld, name)
    r === nothing && return false
    return PlRewindOnFail(() -> PlTerm_unify_term(ld, result, PlRecord_term(ld, r)), ld)
end

# PORT: test_cpp.cpp int_info_noRewind
"Unify `result` with the entry of `name`."
function int_info_noRewind(
    ld::PL_local_data{T}, name::Vector{UInt8}, result::term_t
)::Bool where {T}
    r = _int_info_find(ld, name)
    r === nothing && return false
    return PlTerm_unify_term(ld, result, PlRecord_term(ld, r))
end

# PORT: test_cpp.cpp int_info as pl_int_info__2
"`int_info(?Name, ?Info)`: `Info` is `int_info(Name, Size, Min, Max)`."
function pl_int_info__2(
    ld::PL_local_data{T}, av::PlTermv, handle::control_t{T}
)::foreign_t where {T}
    return PlControl_context_unique_ptr(handle, IntInfoCtxt) do ctxt
        control = PL_foreign_control(handle)
        control == FRG_CUTTED && return FTRUE               # PL_PRUNED: A1 is not bound
        A1, A2 = PL_A(av, 1), PL_A(av, 2)
        if control == FRG_FIRST_CALL
            PL_is_variable(ld, A1) ||
                return _cpp_rc(int_info_RewindOnFail(ld, PlTerm_as_string(ld, A1), A2))
            cpp_reset_new!(ctxt, IntInfoCtxt(1))
        end
        @assert PL_is_variable(ld, A1)
        int_info = _int_info(ld)
        it = Int(unsafe_load(ctxt.ptr).it)
        while it <= length(int_info)
            name = int_info[it][1]
            it += 1
            int_info_RewindOnFail(ld, Vector{UInt8}(name), A2) || continue
            PlTerm_unify_atom(ld, A1, name) || return FFALSE
            it > length(int_info) && return FTRUE           # last result: no choice point
            unsafe_store!(ctxt.ptr, IntInfoCtxt(it))
            return PL_retry_address(cpp_release!(ctxt))     # succeed with choice point
        end
        return FFALSE
    end
end

# PORT: test_cpp.cpp int_info2 as pl_int_info2__2
"`int_info2(?Name, ?Info)`: the same with a frame."
function pl_int_info2__2(
    ld::PL_local_data{T}, av::PlTermv, handle::control_t{T}
)::foreign_t where {T}
    return PlControl_context_unique_ptr(handle, IntInfoCtxt) do ctxt
        PlFrame_scope(ld) do fr
            control = PL_foreign_control(handle)
            control == FRG_CUTTED && return FTRUE
            A1, A2 = PL_A(av, 1), PL_A(av, 2)
            if control == FRG_FIRST_CALL
                PL_is_variable(ld, A1) ||
                    return _cpp_rc(int_info_noRewind(ld, PlTerm_as_string(ld, A1), A2))
                cpp_reset_new!(ctxt, IntInfoCtxt(1))
            end
            @assert PL_is_variable(ld, A1)
            int_info = _int_info(ld)
            it = Int(unsafe_load(ctxt.ptr).it)
            while it <= length(int_info)
                name = int_info[it][1]
                it += 1
                if int_info_noRewind(ld, Vector{UInt8}(name), A2)
                    PlTerm_unify_atom(ld, A1, name) || return FFALSE
                    it > length(int_info) && return FTRUE
                    unsafe_store!(ctxt.ptr, IntInfoCtxt(it))
                    return PL_retry_address(cpp_release!(ctxt))
                end
                PlFrame_rewind(ld, fr)
            end
            return FFALSE
        end
    end
end

# ── exceptions and options ────────────────────────────────────────

# PORT: test_cpp.cpp type_error_string as pl_type_error_string__3
"`type_error_string(+T, -String, -Term)`: a type error as text and as a term."
function pl_type_error_string__3(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    e = PlTypeError(ld, "foofoo", PL_A(av, 1))
    try
        PlCheckFail(PlTerm_unify_string(ld, PL_A(av, 2), PlException_as_string(ld, e)))
        PlCheckFail(PlTerm_unify_term(ld, PL_A(av, 3), PlException_term(ld, e)))
    finally
        PlException_erase(ld, e)
    end
    return true
end

# PORT: test_cpp.cpp w_atom_cpp_ as pl_w_atom_cpp___2
"`w_atom_cpp_(+Stream, +Atom)`: write `/Atom/Length` from the atom's wide characters."
function pl_w_atom_cpp___2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    return PlStream_scope(ld, PL_A(av, 1), SIO_OUTPUT) do strm
        sa = PlAtom_as_wstring(ld, PlTerm_as_atom(ld, PL_A(av, 2)))
        s = PlStream_check_stream(ld, strm)
        if SfprintfX(s, "/%Ws/%zd", Int32[c % Int32 for c in sa], length(sa)) < 0      # strm.printfX()
            PlStream_release(ld, strm)
            throw(PlUnknownError(ld, "Stream error"))
        end
        return true
    end
end

# PORT: test_cpp.cpp scan_options as test_cpp_scan_options
const test_cpp_scan_options = (
    PL_option_t(:quoted, OPT_BOOL),
    PL_option_t(:length, OPT_SIZE),
    PL_option_t(:callback, OPT_TERM),
    PL_option_t(:token, OPT_ATOM),
    PL_option_t(:descr, OPT_STRING)
)

# PORT: test_cpp.cpp cpp_options as pl_cpp_options__3
# DIVERGES: `OPT_ALL` is the old name of `OPT_UNKNOWN_ERROR` (SWI-Prolog.h).
"`cpp_options(+Options, +OptAll, -Result)`: scan `Options` and give `options(Quoted, Length, Callback, Token, Descr)`."
function pl_cpp_options__3(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    callback = PlTerm_var(ld)
    flags = PlTerm_integer_as(ld, PL_A(av, 2), Bool) ? OPT_UNKNOWN_ERROR : 0
    v = PlEx_value(
        ld, PL_scan_options(ld, PL_A(av, 1), flags, "cpp_options", test_cpp_scan_options)
    )
    len, cb, token, descr = v[2], v[3], v[4], v[5]
    args = PlTermv(
        ld,
        (
            PlTerm_integer(ld, Int(v[1] === true)),
            PlTerm_integer(ld, len isa Int ? len : 10),
            cb isa Int ? cb : callback,
            token isa T ? PlTerm_atom_t(ld, token) : PlTerm_var(ld),
            PlTerm_string(ld, descr isa Vector{UInt8} ? descr : UInt8[])
        )
    )
    PlCheckFail(PlTerm_unify_term(ld, PL_A(av, 3), PlCompound(ld, "options", args)))
    return true
end

# PORT: test_cpp.cpp cvt_i_bool as pl_cvt_i_bool__2
"`cvt_i_bool(+T, -I)`."
pl_cvt_i_bool__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_integer(ld, PL_A(av, 2), PlTerm_integer_as(ld, PL_A(av, 1), Bool))

# PORT: test_cpp.cpp throw_domain_cpp0 as pl_throw_domain_cpp0__1
pl_throw_domain_cpp0__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PL_domain_error(ld, "footype", PL_A(av, 1))

# PORT: test_cpp.cpp throw_domain_cpp1 as pl_throw_domain_cpp1__1
pl_throw_domain_cpp1__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    throw(PlDomainError(ld, "footype", PL_A(av, 1)))

# PORT: test_cpp.cpp throw_domain_cpp2 as pl_throw_domain_cpp2__1
function pl_throw_domain_cpp2__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlEx(ld, PL_domain_error(ld, "footype", PL_A(av, 1)))
    return false                                            # never reached
end

# PORT: test_cpp.cpp throw_domain_cpp3 as pl_throw_domain_cpp3__1
function pl_throw_domain_cpp3__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PL_domain_error(ld, "footype", PL_A(av, 1)) || throw(PlFail())
    PL_clear_exception(ld)                                  # never reached
    return true
end

# PORT: test_cpp.cpp throw_domain_cpp4 as pl_throw_domain_cpp4__1
pl_throw_domain_cpp4__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlException_plThrow(ld, PlDomainError(ld, "footype", PL_A(av, 1)))

# PORT: test_cpp.cpp throw_instantiation_error_cpp as pl_throw_instantiation_error_cpp__1
pl_throw_instantiation_error_cpp__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    throw(PlInstantiationError(ld, PL_A(av, 1)))

# PORT: test_cpp.cpp throw_uninstantiation_error_cpp as pl_throw_uninstantiation_error_cpp__1
pl_throw_uninstantiation_error_cpp__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    throw(PlUninstantiationError(ld, PL_A(av, 1)))

# PORT: test_cpp.cpp throw_representation_error_culprit_cpp as pl_throw_representation_error_culprit_cpp__2
# SYNC: 10.1.21 (packages-cpp 264f8d3)
pl_throw_representation_error_culprit_cpp__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    throw(PlRepresentationError(ld, PlTerm_as_string(ld, PL_A(av, 1)), PL_A(av, 2)))

# PORT: test_cpp.cpp throw_representation_error_cpp as pl_throw_representation_error_cpp__1
pl_throw_representation_error_cpp__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    throw(PlRepresentationError(ld, PlTerm_as_string(ld, PL_A(av, 1))))

# PORT: test_cpp.cpp throw_type_error_cpp as pl_throw_type_error_cpp__2
pl_throw_type_error_cpp__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    throw(PlTypeError(ld, PlTerm_as_string(ld, PL_A(av, 1)), PL_A(av, 2)))

# PORT: test_cpp.cpp throw_and_check_error_cpp as pl_throw_and_check_error_cpp__2
"`throw_and_check_error_cpp(+Type, +T)`: a type error, its term looked at on the way."
function pl_throw_and_check_error_cpp__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    A1, A2 = PL_A(av, 1), PL_A(av, 2)
    try
        throw(PlTypeError(ld, PlTerm_as_string(ld, A1), A2))
    catch e
        e isa PlException{T} || rethrow()
        e_t = PlException_term(ld, e)                       # error(type_error(A1, A2), _)
        PlCheckFail(_sym_is(PlTerm_name(ld, e_t), :error))
        PlCheckFail(PlTerm_arity(ld, e_t) == 2)
        e1 = PlTerm_at(ld, e_t, 1)
        PlCheckFail(_sym_is(PlTerm_name(ld, e1), :type_error))
        PlCheckFail(PlTerm_as_string(ld, PlTerm_at(ld, e1, 1)) == PlTerm_as_string(ld, A1))
        PlCheckFail(PL_compare(ld, PlTerm_at(ld, e1, 2), A2) == 0)
        rethrow()
    end
    return true
end

# PORT: test_cpp.cpp throw_domain_error_cpp as pl_throw_domain_error_cpp__2
pl_throw_domain_error_cpp__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    throw(PlDomainError(ld, PlTerm_as_string(ld, PL_A(av, 1)), PL_A(av, 2)))

# PORT: test_cpp.cpp throw_existence_error_cpp as pl_throw_existence_error_cpp__2
pl_throw_existence_error_cpp__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    throw(PlExistenceError(ld, PlTerm_as_string(ld, PL_A(av, 1)), PL_A(av, 2)))

# PORT: test_cpp.cpp throw_permission_error_cpp as pl_throw_permission_error_cpp__3
pl_throw_permission_error_cpp__3(ld::PL_local_data{T}, av::PlTermv) where {T} = throw(
    PlPermissionError(
        ld, PlTerm_as_string(ld, PL_A(av, 1)), PlTerm_as_string(ld, PL_A(av, 2)),
        PL_A(av, 3)
    )
)

# PORT: test_cpp.cpp throw_resource_error_cpp as pl_throw_resource_error_cpp__1
pl_throw_resource_error_cpp__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    throw(PlResourceError(ld, PlTerm_as_string(ld, PL_A(av, 1))))

# PORT: test_cpp.cpp ten as pl_ten__10
"`ten(-A1, ..., -A10)`: a term of each kind."
function pl_ten__10(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    PlCheckFail(PlTerm_unify_term(ld, PL_A(av, 1), PlTerm_atom_t(ld, PlAtom(ld, "one"))))
    PlCheckFail(PlTerm_unify_atom_t(ld, PL_A(av, 2), PlAtom(ld, "two")))
    PlCheckFail(PlTerm_unify_atom(ld, PL_A(av, 3), "three"))
    PlCheckFail(PlTerm_unify_integer(ld, PL_A(av, 4), 4))
    PlCheckFail(PlTerm_unify_float(ld, PL_A(av, 5), 5.0))
    PlCheckFail(PlTerm_unify_string(ld, PL_A(av, 6), "six"))
    PlCheckFail(PlTerm_unify_functor(ld, PL_A(av, 7), PlFunctor(ld, "seven", 1)))
    PlCheckFail(PlTerm_unify_string(ld, PlTerm_at(ld, PL_A(av, 7), 1), "SEVEN"))
    PlCheckFail(PlTerm_unify_nil(ld, PL_A(av, 8)))
    PlCheckFail(PlWrap(ld, PL_unify_bool(ld, PL_A(av, 9), true)))
    hd = PlTerm_var(ld)
    tl = PlTerm_var(ld)
    PlCheckFail(PlWrap(ld, PL_unify_list(ld, PL_A(av, 10), hd, tl)))
    PlCheckFail(PlTerm_unify_atom(ld, hd, "hd"))
    PlCheckFail(PlTerm_unify_nil(ld, tl))
    return true
end

# ── the atom maps ────────────────────────────────────────

# PORT: test_cpp.cpp atom_atom_find as pl_atom_atom_find__2
"`atom_atom_find(+Key, -Value)`."
function pl_atom_atom_find__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    value = AtomMap_find(ld, _test_cpp(ld).map_atom_atom, PlTerm_as_atom(ld, PL_A(av, 1)))
    return value !== nothing && PlTerm_unify_atom_t(ld, PL_A(av, 2), value)
end

# PORT: test_cpp.cpp atom_atom_add as pl_atom_atom_add__2
"`atom_atom_add(+Key, +Value)`: another value under `Key` is a permission error."
function pl_atom_atom_add__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    AtomMap_insert(
        ld, _test_cpp(ld).map_atom_atom, PlTerm_as_atom(ld, PL_A(av, 1)),
        PlTerm_as_atom(ld, PL_A(av, 2))
    )
    return true
end

# PORT: test_cpp.cpp atom_atom_erase as pl_atom_atom_erase__1
"`atom_atom_erase(+Key)`."
function pl_atom_atom_erase__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    AtomMap_erase(ld, _test_cpp(ld).map_atom_atom, PlTerm_as_atom(ld, PL_A(av, 1)))
    return true
end

# PORT: test_cpp.cpp atom_atom_size as pl_atom_atom_size__1
"`atom_atom_size(-Size)`."
pl_atom_atom_size__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_integer(ld, PL_A(av, 1), AtomMap_size(_test_cpp(ld).map_atom_atom))

# PORT: test_cpp.cpp atom_term_find as pl_atom_term_find__2
"`atom_term_find(+Key, -Value)`."
function pl_atom_term_find__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    value = AtomMap_find(ld, _test_cpp(ld).map_atom_term, PlTerm_as_atom(ld, PL_A(av, 1)))
    return value != 0 && PlTerm_unify_term(ld, PL_A(av, 2), value)
end

# PORT: test_cpp.cpp atom_term_insert as pl_atom_term_insert__2
"`atom_term_insert(+Key, +Value)`: another value under `Key` is a permission error."
function pl_atom_term_insert__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    AtomMap_insert(
        ld, _test_cpp(ld).map_atom_term, PlTerm_as_atom(ld, PL_A(av, 1)), PL_A(av, 2)
    )
    return true
end

# PORT: test_cpp.cpp atom_term_erase as pl_atom_term_erase__1
"`atom_term_erase(+Key)`."
function pl_atom_term_erase__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    AtomMap_erase(ld, _test_cpp(ld).map_atom_term, PlTerm_as_atom(ld, PL_A(av, 1)))
    return true
end

# PORT: test_cpp.cpp atom_term_size as pl_atom_term_size__1
"`atom_term_size(-Size)`."
pl_atom_term_size__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_integer(ld, PL_A(av, 1), AtomMap_size(_test_cpp(ld).map_atom_term))

# ── the map of strings: predicates ────────────────────────────────────────

# PORT: test_cpp.cpp create_map_str_str as pl_create_map_str_str__1
"`create_map_str_str(-Map)`."
pl_create_map_str_str__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_blob(ld, PL_A(av, 1), PlBlob_new!(ld, MapStrStr()))

# PORT: test_cpp.cpp insert_or_assign_map_str_str as pl_insert_or_assign_map_str_str__3
"`insert_or_assign_map_str_str(+Map, +Key, +Value)`."
function pl_insert_or_assign_map_str_str__3(
    ld::PL_local_data{T}, av::PlTermv
)::Bool where {T}
    ref = PlBlobV_cast_ex(ld, MapStrStr, PL_A(av, 1))
    MapStrStr_insert_or_assign(
        ref, PlTerm_as_string(ld, PL_A(av, 2)), PlTerm_as_string(ld, PL_A(av, 3))
    )
    return true
end

# PORT: test_cpp.cpp erase_if_present_map_str_str as pl_erase_if_present_map_str_str__2
"`erase_if_present_map_str_str(+Map, +Key)`."
function pl_erase_if_present_map_str_str__2(
    ld::PL_local_data{T}, av::PlTermv
)::Bool where {T}
    ref = PlBlobV_cast_ex(ld, MapStrStr, PL_A(av, 1))
    MapStrStr_erase_if_present(ref, PlTerm_as_string(ld, PL_A(av, 2)))
    return true
end

# PORT: test_cpp.cpp find_map_str_str as pl_find_map_str_str__3
"`find_map_str_str(+Map, +Key, -Value)`."
function pl_find_map_str_str__3(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    ref = PlBlobV_cast_ex(ld, MapStrStr, PL_A(av, 1))
    value = MapStrStr_find(ref, PlTerm_as_string(ld, PL_A(av, 2)))
    value === nothing && return false
    return PlTerm_unify_string(ld, PL_A(av, 3), value)
end

# ORIGINAL: `new`, `release()` and `context_unique_ptr` of the state of `enum_map_str_str/4`: it holds Julia objects, so the
# context of a choice point is its number in `enum_states`, not its address.
"Keep `state` for the next call: the number to find it by."
function _enum_state_release!(st::test_cpp_statics, state::MapStrStrEnumState)::Int
    @lock st.lock_ begin
        st.last_state += 1
        st.enum_states[st.last_state] = state
        return st.last_state
    end
end
"The state the last answer kept under the number `n`, which is given up."
_enum_state_acquire!(st::test_cpp_statics, n::Int)::MapStrStrEnumState =
    @lock st.lock_ pop!(st.enum_states, n)

# PORT: test_cpp.cpp enum_map_str_str as pl_enum_map_str_str__4
# DIVERGES: the states are in `test_cpp_statics.enum_states`; `~MapStrStrEnumState` (`decr_ref`) is the `finally`, which runs unless
# the state is kept for a choice point.
"`enum_map_str_str(+Map, +Prefix, -Key, -Value)`: the entries whose key begins with `Prefix`, in the order of the keys."
function pl_enum_map_str_str__4(
    ld::PL_local_data{T}, av::PlTermv, handle::control_t{T}
)::foreign_t where {T}
    st = _test_cpp(ld)
    control = PL_foreign_control(handle)
    state = Ref{Union{Nothing, MapStrStrEnumState}}(nothing)
    control == FRG_FIRST_CALL ||
        (state[] = _enum_state_acquire!(st, PL_foreign_context_address(handle)))
    try
        control == FRG_CUTTED && return FTRUE               # PL_PRUNED: A1 is not bound
        return _enum_map_str_str(ld, av, control, st, state)
    finally
        s = state[]
        s === nothing || MapStrStr_decr_ref(ld, s.ref)
    end
end

# PORT: test_cpp.cpp enum_map_str_str as _enum_map_str_str
# DIVERGES: an entry erased while a choice point stands on it is passed over (upstream's iterator is no longer valid then).
"`enum_map_str_str/4` but for its pruned call; `state` is null where the choice point has taken it."
function _enum_map_str_str(
    ld::PL_local_data{T}, av::PlTermv, control::Int, st::test_cpp_statics{T},
    state::Ref{Union{Nothing, MapStrStrEnumState}}
)::foreign_t where {T}
    ref = PlBlobV_cast_ex(ld, MapStrStr, PL_A(av, 1))
    prefix, key, value = PL_A(av, 2), PL_A(av, 3), PL_A(av, 4)
    prefix_str = PlTerm_get_nchars(ld, prefix, CVT_STRING | CVT_ATOM | REP_UTF8)
    if PL_is_ground(ld, key)
        @assert control == FRG_FIRST_CALL
        key_str = PlTerm_get_nchars(ld, key, CVT_STRING | CVT_ATOM | REP_UTF8)
        str_starts_with(key_str, prefix_str) || return FFALSE
        f = MapStrStr_find(ref, key_str)
        return _cpp_rc(f !== nothing && PlTerm_unify_string(ld, value, f))
    end
    if control == FRG_FIRST_CALL
        state[] = MapStrStrEnumState_new(ld, ref, prefix_str)
    else
        @assert control == FRG_REDO
    end
    s = state[]::MapStrStrEnumState
    return PlFrame_scope(ld) do fr
        while MapStrStrEnumState_key_starts_with_prefix(s)
            first_ = s.it::Vector{UInt8}
            second = MapStrStr_find(s.ref, first_)
            _enum_state_next!(s)                            # state->it++, in the answer and in the loop
            if second !== nothing && PlTerm_unify_string(ld, key, first_) &&
                PlTerm_unify_string(ld, value, second)
                MapStrStrEnumState_key_starts_with_prefix(s) || return FTRUE
                n = _enum_state_release!(st, s)
                state[] = nothing
                return PL_retry_address(n)
            end
            PlFrame_rewind(ld, fr)
        end
        return FFALSE
    end
end

# ── the flags of get_nchars() ────────────────────────────────────────

# PORT: test_cpp.cpp nchars_flags
const nchars_flags = PlOptionsFlag{UInt32, 22}(
    "nchars-flags",
    # compound flags are first, so, e.g. CVT_NUMBER subsumes CVT_RATIONAL, CVT_FLOAT
    (
        "xinteger" => CVT_XINTEGER,                         # must be before CVT_INTEGER, CVT_NUMBER
        "all" => CVT_ALL,
        "atomic" => CVT_ATOMIC,
        "number" => CVT_NUMBER,
        "atom" => CVT_ATOM,
        "string" => CVT_STRING,
        "integer" => CVT_INTEGER,
        "list" => CVT_LIST,
        "rational" => CVT_RATIONAL,
        "float" => CVT_FLOAT,
        "variable" => CVT_VARIABLE,
        "write" => CVT_WRITE,
        "write_canonical" => CVT_WRITE_CANONICAL,
        "writeq" => CVT_WRITEQ,
        "exception" => CVT_EXCEPTION,
        "varnofail" => CVT_VARNOFAIL,
        "stack" => UInt32(BUF_STACK),
        "malloc" => UInt32(BUF_MALLOC),
        "allow_stack" => UInt32(BUF_ALLOW_STACK),
        "utf8" => REP_UTF8,
        "mb" => REP_MB,
        "diff_list" => PL_DIFF_LIST
    )
)

# PORT: test_cpp.cpp nchars_flags_string
"The names of the bits of `flags`."
nchars_flags_string(flags::UInt32)::Vector{UInt8} =
    PlOptionsFlag_as_string(nchars_flags, flags)

# PORT: test_cpp.cpp write_option_to_flag
# DIVERGES: `std::map` as a tuple of pairs, read from the front: no name is in it twice.
const write_option_to_flag = (
    "atom" => CVT_ATOM,
    "string" => CVT_STRING,
    "list" => CVT_LIST,
    "integer" => CVT_INTEGER,
    "rational" => CVT_RATIONAL,
    "float" => CVT_FLOAT,
    "variable" => CVT_VARIABLE,
    "write" => CVT_WRITE,
    "write_canonical" => CVT_WRITE_CANONICAL,
    "writeq" => CVT_WRITEQ,
    "exception" => CVT_EXCEPTION,
    "varnofail" => CVT_VARNOFAIL,
    "stack" => UInt32(BUF_STACK),
    "malloc" => UInt32(BUF_MALLOC),
    "allow_stack" => UInt32(BUF_ALLOW_STACK),
    "utf8" => REP_UTF8,
    "mb" => REP_MB,
    "diff_list" => PL_DIFF_LIST,
    # combination flags:
    "number" => CVT_NUMBER,
    "atomic" => CVT_ATOMIC,
    "all" => CVT_ALL,
    "xinteger" => CVT_XINTEGER
)

# PORT: test_cpp.cpp nchars_flag
"The bits of the flags a list names, or-ed; an unknown name is a domain error."
function nchars_flag(ld::PL_local_data{T}, list::term_t)::UInt32 where {T}
    flags = UInt32(0)
    tail = PlTerm_tail(ld, list)
    e = PlTerm_var(ld)
    while PlTerm_tail_next(ld, tail, e)
        PlTerm_must_be_atomic(ld, e)
        name = PlTerm_as_string(ld, e)
        i = findfirst(p -> codeunits(p.first) == name, write_option_to_flag)
        i === nothing && throw(PlDomainError(ld, "write-option", e))
        flags |= write_option_to_flag[i].second
    end
    PlCheckFail(PlTerm_unify_nil(ld, tail))                 # tail.close()
    return flags
end

# PORT: test_cpp.cpp nchars_flags as pl_nchars_flags__2
"`nchars_flags(+Names, -Flags)`."
pl_nchars_flags__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_integer(ld, PL_A(av, 2), nchars_flag(ld, PL_A(av, 1)))

# PORT: test_cpp.cpp nchars_flags_string as pl_nchars_flags_string__2
"`nchars_flags_string(+Flags, -String)`."
pl_nchars_flags_string__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_string(
        ld, PL_A(av, 2), nchars_flags_string(PlTerm_integer_as(ld, PL_A(av, 1), UInt32))
    )

# PORT: test_cpp.cpp get_nchars_string as pl_get_nchars_string__4
"`get_nchars_string(+T, +Flags, -String, -FlagsString)`: the text of `T` by `Flags`, a number or a list of names."
function pl_get_nchars_string__4(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    A2 = PL_A(av, 2)
    flags = PL_is_integer(ld, A2) ? PlTerm_integer_as(ld, A2, UInt32) : nchars_flag(ld, A2)
    return PlTerm_unify_string(
        ld, PL_A(av, 3), PlTerm_get_nchars(ld, PL_A(av, 1), flags)
    ) && PlTerm_unify_string(ld, PL_A(av, 4), nchars_flags_string(flags))
end

# PORT: test_cpp.cpp hash as pl_hash__2
"`#(+T, -String)`: a predicate whose name is no C name."
pl_hash__2(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PlTerm_unify_string(ld, PL_A(av, 2), PlTerm_as_string(ld, PL_A(av, 1)))

# PORT: test_cpp.cpp malloc_free as pl_malloc_free__2
# DIVERGES: the text of `PL_get_nchars` is Julia's: only `ptr` is freed.
"`malloc_free(+T, -String)`: the text of `T` in memory of its own, with a block that is freed at the end."
function pl_malloc_free__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    ptr = PL_malloc(100)
    try
        r = PL_get_nchars(
            ld, PL_A(av, 1),
            UInt32(BUF_MALLOC) | CVT_ALL | CVT_WRITEQ | CVT_VARIABLE | REP_UTF8 |
            CVT_EXCEPTION
        )
        r === nothing && return false
        return PlTerm_unify_string(ld, PL_A(av, 2), r[2][1:r[1]])
    finally
        PL_free(ptr)
    end
end

# ── frames, blobs, scoped references, external records ────────────────────────────────────────

# PORT: test_cpp.cpp lookup_unifies
const lookup_unifies = ("item(one, 1)", "item(two, 2)", "item(three, 3)")

# PORT: test_cpp.cpp lookup_unify as pl_lookup_unify__1
"`lookup_unify(?Item)`: the first of three terms that unifies."
function pl_lookup_unify__1(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    return PlFrame_scope(ld) do fr
        for s in lookup_unifies
            PlTerm_unify_term(ld, PL_A(av, 1), PlCompound(ld, s)) && return true
            PlFrame_rewind(ld, fr)
        end
        return false
    end
end

# PORT: test_cpp.cpp free_blob as pl_free_blob__1
"`free_blob(+Blob)`: release the data of `Blob` now."
pl_free_blob__1(ld::PL_local_data{T}, av::PlTermv) where {T} =
    PL_free_blob(ld, _atom_word!(ld, PlTerm_as_atom(ld, PL_A(av, 1))))

# PORT: test_cpp.cpp unify_atom_list
"Unify `list` with the list of the atoms of `array`, by scoped term references."
function unify_atom_list(
    ld::PL_local_data{T}, array::Vector{Vector{UInt8}}, list::term_t
)::Bool where {T}
    tail = PlTermScoped_copy(ld, list)
    save_head = 0                                           # for checking that PL_free_term_ref() is called
    try
        for item in array
            head = PlTermScoped_var(ld)
            try
                save_head != 0 && save_head != head.C_ &&
                    throw(PlUnknownError(ld, "unify_atom_list head not reused"))
                save_head = head.C_
                PlCheckFail(PlWrap(ld, PL_unify_list(ld, tail.C_, head.C_, tail.C_)))
                PlCheckFail(PlTerm_unify_chars(ld, head.C_, PL_ATOM, item))
            finally
                PlTermScoped_reset(ld, head)
            end
        end
        return PlTerm_unify_nil(ld, tail.C_)
    finally
        PlTermScoped_reset(ld, tail)
    end
end

# PORT: test_cpp.cpp unify_atom_list_c
"The same by the C interface."
function unify_atom_list_c(
    ld::PL_local_data{T}, array::Vector{Vector{UInt8}}, list::term_t
)::Bool where {T}
    tail = PL_copy_term_ref(ld, list)
    tail == 0 && return false
    for item in array
        head = PL_new_term_ref(ld)
        if head == 0 || !PL_unify_list(ld, tail, head, tail) ||
            !PL_unify_chars(ld, head, PL_ATOM, -1, item)
            head == 0 || PL_free_term_ref(ld, head)
            return false
        end
        PL_free_term_ref(ld, head)
    end
    if PL_unify_nil(ld, tail)
        PL_free_term_ref(ld, tail)
        return true
    end
    PL_free_term_ref(ld, tail)
    return false
end

# ORIGINAL: the loop both predicates begin with: `array.push_back(e.as_string())` over `PlTerm_tail tail(A1)`.
"The texts of the elements of the list `l`, and what is left of it, to be closed."
function _cpp_string_array(
    ld::PL_local_data{T}, l::term_t
)::Tuple{Vector{Vector{UInt8}}, term_t} where {T}
    array = Vector{UInt8}[]
    tail = PlTerm_tail(ld, l)
    e = PlTerm_var(ld)
    while PlTerm_tail_next(ld, tail, e)
        push!(array, PlTerm_as_string(ld, e))
    end
    return (array, tail)
end

# PORT: test_cpp.cpp unify_atom_list as pl_unify_atom_list__2
"`unify_atom_list(+In, -Out)`: `Out` is the list of the atoms of the elements' texts."
function pl_unify_atom_list__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    array, tail = _cpp_string_array(ld, PL_A(av, 1))
    return PlTerm_unify_nil(ld, tail) && unify_atom_list(ld, array, PL_A(av, 2))
end

# PORT: test_cpp.cpp unify_atom_list_c as pl_unify_atom_list_c__2
# DIVERGES: no copy in C memory: a text ends at its first 0, as `strdup()` leaves it.
"`unify_atom_list_c(+In, -Out)`: the same by the C interface."
function pl_unify_atom_list_c__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    array, tail = _cpp_string_array(ld, PL_A(av, 1))
    PlTerm_unify_nil(ld, tail) || return false
    array2 = Vector{UInt8}[_cpp_c_str(a) for a in array]
    return unify_atom_list_c(ld, array2, PL_A(av, 2))
end

# ORIGINAL: `if ( failed ) throw PlUnknownError(msg)`.
_term_release_check(ld::PL_local_data{T}, failed::Bool, msg::String) where {T} =
    failed ? throw(PlUnknownError(ld, msg)) : nothing

# PORT: test_cpp.cpp term_release as pl_term_release__0
# (The second check after `t1.swap(t2)` does not hold: see `PlTermScoped_swap`. Upstream's test is blocked.)
"`term_release`: the operations of `PlTermScoped`, each with its check."
function pl_term_release__0(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    return PlStream_scope(ld, Scurout(ld)) do strm
        live = PlTermScoped[]                               # what the destructors give back, the last first
        scoped = (t::PlTermScoped) -> (push!(live, t); t)
        chk = (failed::Bool, msg::String) -> _term_release_check(ld, failed, msg)
        try
            t1 = scoped(PlTermScoped_var(ld))
            PlStream_printf(ld, strm, "term_release: t1=%zd\n", t1.C_)
            chk(t1.C_ == 0, "PlTermScoped t1 ctor didn't get a term")
            t2 = scoped(PlTermScoped_var(ld))
            chk(t2.C_ == 0, "PlTermScoped t2 ctor didn't get a term")
            chk(t1.C_ == t2.C_, "PlTermScoped t1 == t2")
            save_t1, save_t2 = t1.C_, t2.C_
            PlTermScoped_swap(t1, t2)
            chk(t1.C_ != save_t2, "PlTermScoped t1.swap(t2) 1 failed (1)")
            chk(t2.C_ != save_t1, "PlTermScoped t1.swap(t2) 1 failed (2)")
            tmp = PlTermScoped_move(ld, t1)                 # std::swap(t1, t2)
            PlTermScoped_assign(ld, t1, t2)
            PlTermScoped_assign(ld, t2, tmp)
            chk(t1.C_ != save_t1, "PlTermScoped swap(t1,t2) failed (1)")
            chk(t2.C_ != save_t2, "PlTermScoped swap(t1,t2) failed (2)")
            t3 = scoped(PlTermScoped_release(ld, t1))
            chk(t1.C_ != 0, "PlTermScoped t3(t1.release()) failed")
            chk(t3.C_ != save_t1, "PlTermScoped t3 ctor failed")
            t4 = scoped(PlTermScoped_var(ld))
            PlTermScoped_reset(ld, t4)
            chk(t4.C_ != 0, "PlTermScoped t4.reset() failed")
            PlTermScoped_reset(ld, t4, PlTermScoped_release(ld, t3).C_)
            chk(t3.C_ != 0, "PlTermScoped t4.reset(t3.release()) failed")
            chk(t4.C_ != save_t1, "PlTermScoped t4 != save_t1")
            t5 = scoped(PlTermScoped_move(ld, t4))
            chk(t4.C_ != 0, "PlTermScoped std::move(t4) failed")
            chk(t5.C_ != save_t1, "PlTermScoped t5 != save_t1")
            t6 = scoped(PlTermScoped_var(ld))
            PlTermScoped_assign(ld, t6, t5)
            chk(t5.C_ != 0, "PlTermScoped std::move(t5) failed")
            chk(t6.C_ != save_t1, "PlTermScoped t6 != save_t1")
            return true
        finally
            for t in Iterators.reverse(live)
                PlTermScoped_reset(ld, t)
            end
        end
    end
end

# PORT: test_cpp.cpp record_ext as pl_record_ext__2
"`record_ext(?T, ?External)`: the external record of `T` as a string, or `T` from such a string."
function pl_record_ext__2(ld::PL_local_data{T}, av::PlTermv)::Bool where {T}
    term, external = PL_A(av, 1), PL_A(av, 2)
    PL_is_variable(ld, external) &&
        return PlTerm_unify_string(ld, external, PlRecordExternalCopy(ld, term))
    data = PlTerm_get_nchars(ld, external, CVT_STRING | CVT_EXCEPTION)
    return PlTerm_unify_term(ld, term, PlRecordExternalCopy_term(ld, data))
end

# PORT: test_cpp.cpp record_ext2 as pl_record_ext2__2
# DIVERGES: the external copy made from the string is its bytes, and `ext.term()` the same function as `PlRecordExternalCopy::term`.
"`record_ext2(?T, ?External)`: the same through an object made from the string."
pl_record_ext2__2(ld::PL_local_data{T}, av::PlTermv) where {T} = pl_record_ext__2(ld, av)

# ── the table ────────────────────────────────────────

# ORIGINAL: upstream registers each predicate by the static `PlRegister` object its macro makes, in this order.
"The predicates of the plugin test_cpp."
const test_cpp_extension = (
    PL_extension("unwrap", 1, NAMED_PREDICATE(pl_unwrap__1), PL_FA_VARARGS),
    PL_extension("hello", 0, NAMED_PREDICATE(pl_hello__0), PL_FA_VARARGS),
    PL_extension("hello", 2, NAMED_PREDICATE(pl_hello__2), PL_FA_VARARGS),
    PL_extension("helloex", 0, NAMED_PREDICATE(pl_helloex__0), PL_FA_VARARGS),
    PL_extension("helloex", 1, NAMED_PREDICATE(pl_helloex__1), PL_FA_VARARGS),
    PL_extension("hello2", 2, NAMED_PREDICATE(pl_hello2__2), PL_FA_VARARGS),
    PL_extension("hello3", 2, NAMED_PREDICATE(pl_hello3__2), PL_FA_VARARGS),
    PL_extension("hello4", 1, NAMED_PREDICATE(pl_hello4__1), PL_FA_VARARGS),
    PL_extension("hello5", 4, NAMED_PREDICATE(pl_hello5__4), PL_FA_VARARGS),
    PL_extension("hello6", 3, NAMED_PREDICATE(pl_hello6__3), PL_FA_VARARGS),
    PL_extension("hello7", 3, NAMED_PREDICATE(pl_hello7__3), PL_FA_VARARGS),
    PL_extension("hello8", 3, NAMED_PREDICATE(pl_hello8__3), PL_FA_VARARGS),
    PL_extension("as_string", 2, NAMED_PREDICATE(pl_as_string__2), PL_FA_VARARGS),
    PL_extension("as_wstring", 2, NAMED_PREDICATE(pl_as_wstring__2), PL_FA_VARARGS),
    PL_extension("add", 3, NAMED_PREDICATE(pl_add__3), PL_FA_VARARGS),
    PL_extension("add_num", 3, NAMED_PREDICATE(pl_add_num__3), PL_FA_VARARGS),
    PL_extension("name_arity", 1, NAMED_PREDICATE(pl_name_arity__1), PL_FA_VARARGS),
    PL_extension("name_arity", 2, NAMED_PREDICATE(pl_name_arity__2), PL_FA_VARARGS),
    PL_extension("name_arity", 3, NAMED_PREDICATE(pl_name_arity__3), PL_FA_VARARGS),
    PL_extension(
        "name_arity_bool", 3, NAMED_PREDICATE(pl_name_arity_bool__3),
        PL_FA_VARARGS
    ),
    PL_extension("list_modules", 1, NAMED_PREDICATE(pl_list_modules__1), PL_FA_VARARGS),
    PL_extension("average", 3, NAMED_PREDICATE(pl_average__3), PL_FA_VARARGS),
    PL_extension("call_cpp", 2, NAMED_PREDICATE(pl_call_cpp__2), PL_FA_VARARGS),
    PL_extension("call_cut", 1, NAMED_PREDICATE(pl_call_cut__1), PL_FA_VARARGS),
    PL_extension("call_cpp", 1, NAMED_PREDICATE(pl_call_cpp__1), PL_FA_VARARGS),
    PL_extension("call_cpp_obj", 1, NAMED_PREDICATE(pl_call_cpp_obj__1), PL_FA_VARARGS),
    PL_extension("call_cpp_ex", 2, NAMED_PREDICATE(pl_call_cpp_ex__2), PL_FA_VARARGS),
    PL_extension("atom_to_string", 2, NAMED_PREDICATE(pl_atom_to_string__2), PL_FA_VARARGS),
    PL_extension("term_to_string", 2, NAMED_PREDICATE(pl_term_to_string__2), PL_FA_VARARGS),
    PL_extension("term1", 1, NAMED_PREDICATE(pl_term1__1), PL_FA_VARARGS),
    PL_extension("term2", 1, NAMED_PREDICATE(pl_term2__1), PL_FA_VARARGS),
    PL_extension("term3", 1, NAMED_PREDICATE(pl_term3__1), PL_FA_VARARGS),
    PL_extension("term1", 2, NAMED_PREDICATE(pl_term1__2), PL_FA_VARARGS),
    PL_extension("term2", 2, NAMED_PREDICATE(pl_term2__2), PL_FA_VARARGS),
    PL_extension(
        "call_chars_discard", 1, NAMED_PREDICATE(pl_call_chars_discard__1),
        PL_FA_VARARGS
    ),
    PL_extension("call_chars", 1, NAMED_PREDICATE(pl_call_chars__1), PL_FA_VARARGS),
    PL_extension("can_unify", 2, NAMED_PREDICATE(pl_can_unify__2), PL_FA_VARARGS),
    PL_extension("can_unify_ffi", 2, NAMED_PREDICATE(pl_can_unify_ffi__2), PL_FA_VARARGS),
    PL_extension("if_then_a", 4, NAMED_PREDICATE(pl_if_then_a__4), PL_FA_VARARGS),
    PL_extension("if_then_b", 4, NAMED_PREDICATE(pl_if_then_b__4), PL_FA_VARARGS),
    PL_extension("if_then_ffi", 4, NAMED_PREDICATE(pl_if_then_ffi__4), PL_FA_VARARGS),
    PL_extension("eq1", 2, NAMED_PREDICATE(pl_eq1__2), PL_FA_VARARGS),
    PL_extension("eq2", 2, NAMED_PREDICATE(pl_eq2__2), PL_FA_VARARGS),
    PL_extension("eq3", 2, NAMED_PREDICATE(pl_eq3__2), PL_FA_VARARGS),
    PL_extension("eq4", 2, NAMED_PREDICATE(pl_eq4__2), PL_FA_VARARGS),
    PL_extension("write_list", 1, NAMED_PREDICATE(pl_write_list__1), PL_FA_VARARGS),
    PL_extension("cappend", 3, NAMED_PREDICATE(pl_cappend__3), PL_FA_VARARGS),
    PL_extension("cpp_call_", 3, NAMED_PREDICATE(pl_cpp_call___3), PL_FA_VARARGS),
    PL_extension("cpp_atom_codes", 2, NAMED_PREDICATE(pl_cpp_atom_codes__2), PL_FA_VARARGS),
    PL_extension("square_roots", 2, NAMED_PREDICATE(pl_square_roots__2), PL_FA_VARARGS),
    PL_extension("malloc_malloc", 2, NAMED_PREDICATE(pl_malloc_malloc__2), PL_FA_VARARGS),
    PL_extension("free_malloc", 1, NAMED_PREDICATE(pl_free_malloc__1), PL_FA_VARARGS),
    PL_extension(
        "malloc_PL_malloc", 2, NAMED_PREDICATE(pl_malloc_PL_malloc__2),
        PL_FA_VARARGS
    ),
    PL_extension("free_PL_malloc", 1, NAMED_PREDICATE(pl_free_PL_malloc__1), PL_FA_VARARGS),
    PL_extension("malloc_new", 2, NAMED_PREDICATE(pl_malloc_new__2), PL_FA_VARARGS),
    PL_extension("free_delete", 1, NAMED_PREDICATE(pl_free_delete__1), PL_FA_VARARGS),
    PL_extension("new_chars", 2, NAMED_PREDICATE(pl_new_chars__2), PL_FA_VARARGS),
    PL_extension("delete_chars", 1, NAMED_PREDICATE(pl_delete_chars__1), PL_FA_VARARGS),
    PL_extension("make_my_object", 1, NAMED_PREDICATE(pl_make_my_object__1), PL_FA_VARARGS),
    PL_extension(
        "my_object_contents", 2, NAMED_PREDICATE(pl_my_object_contents__2),
        PL_FA_VARARGS
    ),
    PL_extension("free_my_object", 1, NAMED_PREDICATE(pl_free_my_object__1), PL_FA_VARARGS),
    PL_extension("make_functor", 3, NAMED_PREDICATE(pl_make_functor__3), PL_FA_VARARGS),
    PL_extension("cpp_arg", 3, NAMED_PREDICATE(pl_cpp_arg__3), PL_FA_VARARGS),
    PL_extension("make_uint64", 2, NAMED_PREDICATE(pl_make_uint64__2), PL_FA_VARARGS),
    PL_extension("make_int64", 2, NAMED_PREDICATE(pl_make_int64__2), PL_FA_VARARGS),
    PL_extension("hostname", 1, NAMED_PREDICATE(pl_hostname__1), PL_FA_VARARGS),
    PL_extension("hostname2", 1, NAMED_PREDICATE(pl_hostname2__1), PL_FA_VARARGS),
    PL_extension("eq_int64", 2, NAMED_PREDICATE(pl_eq_int64__2), PL_FA_VARARGS),
    PL_extension("lt_int64", 2, NAMED_PREDICATE(pl_lt_int64__2), PL_FA_VARARGS),
    PL_extension("get_atom_ex", 2, NAMED_PREDICATE(pl_get_atom_ex__2), PL_FA_VARARGS),
    PL_extension("unify_int_set", 1, NAMED_PREDICATE(pl_unify_int_set__1), PL_FA_VARARGS),
    PL_extension("c_PL_unify_nil", 1, NAMED_PREDICATE(pl_c_PL_unify_nil__1), PL_FA_VARARGS),
    PL_extension("cpp_unify_nil", 1, NAMED_PREDICATE(pl_cpp_unify_nil__1), PL_FA_VARARGS),
    PL_extension(
        "check_c_PL_unify_nil", 1, NAMED_PREDICATE(pl_check_c_PL_unify_nil__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "c_PL_unify_nil_ex", 1, NAMED_PREDICATE(pl_c_PL_unify_nil_ex__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "cpp_unify_nil_ex", 1, NAMED_PREDICATE(pl_cpp_unify_nil_ex__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "check_c_PL_unify_nil_ex", 1, NAMED_PREDICATE(pl_check_c_PL_unify_nil_ex__1),
        PL_FA_VARARGS
    ),
    PL_extension("c_PL_get_nil", 1, NAMED_PREDICATE(pl_c_PL_get_nil__1), PL_FA_VARARGS),
    PL_extension("cpp_as_nil", 1, NAMED_PREDICATE(pl_cpp_as_nil__1), PL_FA_VARARGS),
    PL_extension(
        "check_c_PL_get_nil", 1, NAMED_PREDICATE(pl_check_c_PL_get_nil__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "check_c_PL_get_nil_ex", 1, NAMED_PREDICATE(pl_check_c_PL_get_nil_ex__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "range_cpp", 3, NAMED_PREDICATE_NONDET(pl_range_cpp__3),
        PL_FA_VARARGS | PL_FA_NONDETERMINISTIC
    ),
    PL_extension("unify_zero_0", 1, NAMED_PREDICATE(pl_unify_zero_0__1), PL_FA_VARARGS),
    PL_extension("unify_zero_1", 1, NAMED_PREDICATE(pl_unify_zero_1__1), PL_FA_VARARGS),
    PL_extension("unify_zero_2", 1, NAMED_PREDICATE(pl_unify_zero_2__1), PL_FA_VARARGS),
    PL_extension("unify_zero_3", 1, NAMED_PREDICATE(pl_unify_zero_3__1), PL_FA_VARARGS),
    PL_extension("unify_zero_4", 1, NAMED_PREDICATE(pl_unify_zero_4__1), PL_FA_VARARGS),
    PL_extension("unify_zero_5", 1, NAMED_PREDICATE(pl_unify_zero_5__1), PL_FA_VARARGS),
    PL_extension(
        "unify_foo_atom_1", 1, NAMED_PREDICATE(pl_unify_foo_atom_1__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "unify_foo_string_1", 1, NAMED_PREDICATE(pl_unify_foo_string_1__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "unify_foo_atom_2a1", 1, NAMED_PREDICATE(pl_unify_foo_atom_2a1__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "unify_foo_atom_2a2", 1, NAMED_PREDICATE(pl_unify_foo_atom_2a2__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "unify_foo_atom_2b", 1, NAMED_PREDICATE(pl_unify_foo_atom_2b__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "unify_foo_string_2a", 1, NAMED_PREDICATE(pl_unify_foo_string_2a__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "unify_foo_string_2b", 1, NAMED_PREDICATE(pl_unify_foo_string_2b__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "unify_foo_string_2c", 1, NAMED_PREDICATE(pl_unify_foo_string_2c__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "pl_write_atoms_cpp", 1, NAMED_PREDICATE(pl_pl_write_atoms_cpp__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "pl_write_atoms_c", 1, NAMED_PREDICATE(pl_pl_write_atoms_c__1),
        PL_FA_VARARGS
    ),
    PL_extension("name_to_terms", 3, NAMED_PREDICATE(pl_name_to_terms__3), PL_FA_VARARGS),
    PL_extension("name_to_terms2", 3, NAMED_PREDICATE(pl_name_to_terms2__3), PL_FA_VARARGS),
    PL_extension(
        "int_info", 2, NAMED_PREDICATE_NONDET(pl_int_info__2),
        PL_FA_VARARGS | PL_FA_NONDETERMINISTIC
    ),
    PL_extension(
        "int_info2", 2, NAMED_PREDICATE_NONDET(pl_int_info2__2),
        PL_FA_VARARGS | PL_FA_NONDETERMINISTIC
    ),
    PL_extension(
        "type_error_string", 3, NAMED_PREDICATE(pl_type_error_string__3),
        PL_FA_VARARGS
    ),
    PL_extension("w_atom_cpp_", 2, NAMED_PREDICATE(pl_w_atom_cpp___2), PL_FA_VARARGS),
    PL_extension("cpp_options", 3, NAMED_PREDICATE(pl_cpp_options__3), PL_FA_VARARGS),
    PL_extension("cvt_i_bool", 2, NAMED_PREDICATE(pl_cvt_i_bool__2), PL_FA_VARARGS),
    PL_extension(
        "throw_domain_cpp0", 1, NAMED_PREDICATE(pl_throw_domain_cpp0__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_domain_cpp1", 1, NAMED_PREDICATE(pl_throw_domain_cpp1__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_domain_cpp2", 1, NAMED_PREDICATE(pl_throw_domain_cpp2__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_domain_cpp3", 1, NAMED_PREDICATE(pl_throw_domain_cpp3__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_domain_cpp4", 1, NAMED_PREDICATE(pl_throw_domain_cpp4__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_instantiation_error_cpp", 1,
        NAMED_PREDICATE(pl_throw_instantiation_error_cpp__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_uninstantiation_error_cpp", 1,
        NAMED_PREDICATE(pl_throw_uninstantiation_error_cpp__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_representation_error_culprit_cpp", 2,
        NAMED_PREDICATE(pl_throw_representation_error_culprit_cpp__2),
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_representation_error_cpp", 1,
        NAMED_PREDICATE(pl_throw_representation_error_cpp__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_type_error_cpp", 2, NAMED_PREDICATE(pl_throw_type_error_cpp__2),
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_and_check_error_cpp", 2, NAMED_PREDICATE(pl_throw_and_check_error_cpp__2),
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_domain_error_cpp", 2, NAMED_PREDICATE(pl_throw_domain_error_cpp__2),
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_existence_error_cpp", 2, NAMED_PREDICATE(pl_throw_existence_error_cpp__2),
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_permission_error_cpp", 3, NAMED_PREDICATE(pl_throw_permission_error_cpp__3),
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_resource_error_cpp", 1, NAMED_PREDICATE(pl_throw_resource_error_cpp__1),
        PL_FA_VARARGS
    ),
    PL_extension("ten", 10, NAMED_PREDICATE(pl_ten__10), PL_FA_VARARGS),
    PL_extension("create_my_blob", 2, NAMED_PREDICATE(pl_create_my_blob__2), PL_FA_VARARGS),
    PL_extension("close_my_blob", 1, NAMED_PREDICATE(pl_close_my_blob__1), PL_FA_VARARGS),
    PL_extension(
        "portray_my_blob", 2, NAMED_PREDICATE(pl_portray_my_blob__2),
        PL_FA_VARARGS
    ),
    PL_extension("my_file_open", 4, NAMED_PREDICATE(pl_my_file_open__4), PL_FA_VARARGS),
    PL_extension("my_file_close", 1, NAMED_PREDICATE(pl_my_file_close__1), PL_FA_VARARGS),
    PL_extension(
        "my_file_filename_atom", 2, NAMED_PREDICATE(pl_my_file_filename_atom__2),
        PL_FA_VARARGS
    ),
    PL_extension(
        "my_file_filename_string", 2, NAMED_PREDICATE(pl_my_file_filename_string__2),
        PL_FA_VARARGS
    ),
    PL_extension("my_file_read", 3, NAMED_PREDICATE(pl_my_file_read__3), PL_FA_VARARGS),
    PL_extension(
        "my_file_blob_portray", 2, NAMED_PREDICATE(pl_my_file_blob_portray__2),
        PL_FA_VARARGS
    ),
    PL_extension("atom_atom_find", 2, NAMED_PREDICATE(pl_atom_atom_find__2), PL_FA_VARARGS),
    PL_extension("atom_atom_add", 2, NAMED_PREDICATE(pl_atom_atom_add__2), PL_FA_VARARGS),
    PL_extension(
        "atom_atom_erase", 1, NAMED_PREDICATE(pl_atom_atom_erase__1),
        PL_FA_VARARGS
    ),
    PL_extension("atom_atom_size", 1, NAMED_PREDICATE(pl_atom_atom_size__1), PL_FA_VARARGS),
    PL_extension("atom_term_find", 2, NAMED_PREDICATE(pl_atom_term_find__2), PL_FA_VARARGS),
    PL_extension(
        "atom_term_insert", 2, NAMED_PREDICATE(pl_atom_term_insert__2),
        PL_FA_VARARGS
    ),
    PL_extension(
        "atom_term_erase", 1, NAMED_PREDICATE(pl_atom_term_erase__1),
        PL_FA_VARARGS
    ),
    PL_extension("atom_term_size", 1, NAMED_PREDICATE(pl_atom_term_size__1), PL_FA_VARARGS),
    PL_extension(
        "create_map_str_str", 1, NAMED_PREDICATE(pl_create_map_str_str__1),
        PL_FA_VARARGS
    ),
    PL_extension(
        "insert_or_assign_map_str_str", 3,
        NAMED_PREDICATE(pl_insert_or_assign_map_str_str__3),
        PL_FA_VARARGS
    ),
    PL_extension(
        "erase_if_present_map_str_str", 2,
        NAMED_PREDICATE(pl_erase_if_present_map_str_str__2),
        PL_FA_VARARGS
    ),
    PL_extension(
        "find_map_str_str", 3, NAMED_PREDICATE(pl_find_map_str_str__3),
        PL_FA_VARARGS
    ),
    PL_extension(
        "enum_map_str_str", 4, NAMED_PREDICATE_NONDET(pl_enum_map_str_str__4),
        PL_FA_VARARGS | PL_FA_NONDETERMINISTIC
    ),
    PL_extension("nchars_flags", 2, NAMED_PREDICATE(pl_nchars_flags__2), PL_FA_VARARGS),
    PL_extension(
        "nchars_flags_string", 2, NAMED_PREDICATE(pl_nchars_flags_string__2),
        PL_FA_VARARGS
    ),
    PL_extension(
        "get_nchars_string", 4, NAMED_PREDICATE(pl_get_nchars_string__4),
        PL_FA_VARARGS
    ),
    PL_extension("#", 2, NAMED_PREDICATE(pl_hash__2), PL_FA_VARARGS),
    PL_extension("malloc_free", 2, NAMED_PREDICATE(pl_malloc_free__2), PL_FA_VARARGS),
    PL_extension("lookup_unify", 1, NAMED_PREDICATE(pl_lookup_unify__1), PL_FA_VARARGS),
    PL_extension("free_blob", 1, NAMED_PREDICATE(pl_free_blob__1), PL_FA_VARARGS),
    PL_extension(
        "unify_atom_list", 2, NAMED_PREDICATE(pl_unify_atom_list__2),
        PL_FA_VARARGS
    ),
    PL_extension(
        "unify_atom_list_c", 2, NAMED_PREDICATE(pl_unify_atom_list_c__2),
        PL_FA_VARARGS
    ),
    PL_extension("term_release", 0, NAMED_PREDICATE(pl_term_release__0), PL_FA_VARARGS),
    PL_extension("record_ext", 2, NAMED_PREDICATE(pl_record_ext__2), PL_FA_VARARGS),
    PL_extension("record_ext2", 2, NAMED_PREDICATE(pl_record_ext2__2), PL_FA_VARARGS)
)

# PORT: SWI-cpp2.h PlRegister as install_test_cpp
# DIVERGES: the constructors of the plugin's statics as one function. They bind in `user` (`#define PROLOG_MODULE "user"`), not in the
# module `m` that loads the plugin, at `_EXT_TEST_CPP_FIRST + k` (src/pl-ext.jl). `unify_zero_0` is registered with no module: in the
# context of `open_shared_object/2`, whose `dlopen()` runs the constructors, which is `system` (asked of swipl: its plugin defines
# `system:unify_zero_0/1` and `user:add/3`).
"Register the predicates of test_cpp and fill its map of names."
function install_test_cpp(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(test_cpp_extension)
        module_ = e.predicate_name == "unify_zero_0" ? MODULE_system(gd) : MODULE_user(gd)
        bindForeign!(
            gd, ld, module_, e.predicate_name, e.arity, _EXT_TEST_CPP_FIRST + k, e.flags
        )
    end
    _init_name_to_term!(ld)
    return nothing
end
