# ORIGINAL: S13WIN0's rows — packages/windows/plregtry.c (7b6759776199), the registry predicates of library(registry). The Win32
# calls are stand-ins (a `NamedTuple` over a Dict of keys), so the C's logic runs on any host. swipl on Linux has no such plugin
# (packages/windows/CMakeLists.txt builds it for WIN32 only) and cannot be asked: the expected values are the C's, hand-written,
# and each testset names the function it follows. The numbers of <winreg.h> and <winerror.h> are written as literals.
# Mutation-tested by tools/mutants/S13WIN0.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — packages/windows/plregtry.jl, included by src/LogicKernel.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

_wr_b(s::String) = Vector{UInt8}(codeunits(s))
# what a `const char *` of PL_get_atom_chars names: the atom's bytes up to the 0 byte that follows the text
_wr_cs(b::Vector{UInt8}) = b[1:(something(findfirst(==(0x00), b), length(b) + 1) - 1)]
_wr_never(name::String) = (args...) -> error("$name must not be called")
const _WR_HKCU = Ptr{Cvoid}(typemax(UInt) - UInt(0x7ffffffe))              # (HKEY)(ULONG_PTR)((LONG)0x80000001), 64 bits

# every callable of the seam, refused unless given; `format_message` answers a text that names its arguments
function _wr_w(; kw...)
    names = (
        :format_message, :reg_enum_key, :reg_open_key, :reg_close_key, :reg_delete_key,
        :reg_enum_value,
        :reg_query_value, :reg_set_value, :reg_delete_value, :reg_flush_key,
        :reg_create_key,
        :sh_change_notify
    )
    d = Dict{Symbol, Any}(n => _wr_never(String(n)) for n in names)
    d[:format_message] = (id, lang) -> _wr_b("msg $id $lang")
    for (k, v) in kw
        haskey(d, k) || error("no callable $k")
        d[k] = v
    end
    return NamedTuple{names}(Tuple(d[n] for n in names))
end
_wr_atom(ld, s::String) = (t=LK.PL_new_term_ref(ld); LK.PL_put_atom(ld, t, _rs(s)); t)
_wr_int(ld, i::Int) = (t=LK.PL_new_term_ref(ld); LK.PL_unify_integer(ld, t, i); t)
function _wr_atoms(ld, xs::String...)
    t = LK.PL_new_term_ref(ld)
    tail = LK.PL_copy_term_ref(ld, t)
    head = LK.PL_new_term_ref(ld)
    for x in xs
        LK.PL_unify_list(ld, tail, head, tail)
        LK.PL_unify_atom(ld, head, _rs(x))
    end
    LK.PL_unify_nil(ld, tail)
    return t
end
_wr_new(ld) = LK.PL_new_term_ref(ld)
_wr_text(ld, t) = _rcanonical(lk_answer(ld, t))
# the pending exception as text, and cleared (nothing: none)
function _wr_ball(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    s = _rcanonical(lk_answer(ld, ex))
    LK.PL_clear_exception(ld)
    return s
end

@testset "to_key: the four roots, an integer key, anything else" begin
    ld = _RDB().ld
    root(n) = Ptr{Cvoid}(typemax(UInt) - UInt(0x7fffffff) + UInt(n))
    @test LK.to_key(ld, _wr_atom(ld, "classes_root")) == root(0)
    @test LK.to_key(ld, _wr_atom(ld, "current_user")) == root(1) == _WR_HKCU
    @test LK.to_key(ld, _wr_atom(ld, "local_machine")) == root(2)
    @test LK.to_key(ld, _wr_atom(ld, "users")) == root(3)
    @test LK.to_key(ld, _wr_int(ld, 1234)) == Ptr{Cvoid}(1234)
    @test LK.to_key(ld, _wr_int(ld, -2)) == Ptr{Cvoid}(typemax(UInt) - 1)      # sign extended
    @test LK.to_key(ld, _wr_atom(ld, "nobody")) == C_NULL
    @test LK.to_key(ld, _wr_new(ld)) == C_NULL
    # the integer a key is handed out as: its low 32 bits, signed
    @test LK._hkey_int(Ptr{Cvoid}(0x0000_0001_8000_0002 % UInt)) == -2147483646
    @test LK._hkey_int(Ptr{Cvoid}(77)) == 77
end

@testset "APIError: English first, the neutral language once" begin
    L = Any[]
    w = _wr_w(
        format_message=(id, lang) ->
            (push!(L, (id, lang)); lang == 0x0400 ? _wr_b("neutral") : nothing)
    )
    st = LK.WinErrorLang()
    @test LK.APIError(st, w, 7) == _wr_b("neutral")
    @test L == [(7, 0x0809), (7, 0x0400)]
    @test LK.APIError(st, w, 8) == _wr_b("neutral") && L[3:end] == [(8, 0x0400)]
    # a text found settles the language: the neutral one is not asked for a later error without a text (REG-E2)
    L = Any[]
    w = _wr_w(
        format_message=(id, lang) ->
            (push!(L, (id, lang)); id == 7 || lang == 0x0400 ? _wr_b("text") : nothing)
    )
    st = LK.WinErrorLang()
    @test LK.APIError(st, w, 7) == _wr_b("text") && st.lang_initialised == 1
    @test LK.APIError(st, w, 8) == _wr_b("Unknown Windows error")
    @test L == [(7, 0x0809), (8, 0x0809)]
    # no text in either: the fixed answer; a later error asks the neutral language only
    st = LK.WinErrorLang()
    n = Ref(0)
    w = _wr_w(format_message=(id, lang) -> (n[] += 1; nothing))
    @test LK.APIError(st, w, 7) == _wr_b("Unknown Windows error") && n[] == 2
    @test LK.APIError(st, w, 7) == _wr_b("Unknown Windows error") && n[] == 3
end

@testset "reg_subkeys: the names in order, the error of the call" begin
    ld = _RDB().ld
    st = LK.WinErrorLang()
    keys = ["alpha", "beta"]
    L = Any[]
    enum = (k, i) -> (push!(L, (k, i)); i < 2 ? (0, _wr_b(keys[i + 1])) : (259, UInt8[]))
    v = _wr_new(ld)
    @test LK.pl_reg_subkeys(
        ld, st, _wr_w(reg_enum_key=enum), _wr_atom(ld, "current_user"), v
    )
    @test _wr_text(ld, v) == "[alpha,beta]"
    @test L == [(_WR_HKCU, 0), (_WR_HKCU, 1), (_WR_HKCU, 2)]
    # a list that is too short fails at the end of the keys, one that differs at once
    @test !LK.pl_reg_subkeys(
        ld,
        st,
        _wr_w(reg_enum_key=enum),
        _wr_atom(ld, "users"),
        _wr_atoms(ld, "alpha", "beta", "c")
    )
    empty!(L)
    @test !LK.pl_reg_subkeys(
        ld, st, _wr_w(reg_enum_key=enum), _wr_atom(ld, "users"), _wr_atoms(ld, "zz")
    )
    @test length(L) == 1
    # no key: false, no call
    @test !LK.pl_reg_subkeys(ld, st, _wr_w(), _wr_atom(ld, "nobody"), _wr_new(ld))
    @test _wr_ball(ld) === nothing
    # access denied, and another error with the message of Windows
    w = _wr_w(reg_enum_key=(k, i) -> (5, UInt8[]))
    @test !LK.pl_reg_subkeys(ld, st, w, _wr_atom(ld, "users"), _wr_new(ld))
    @test startswith(_wr_ball(ld), "error(permission_error(enum_subkeys,key,users),")
    w = _wr_w(reg_enum_key=(k, i) -> (6, UInt8[]))
    @test !LK.pl_reg_subkeys(ld, st, w, _wr_atom(ld, "users"), _wr_new(ld))
    b = _wr_ball(ld)
    @test startswith(b, "error(system_error,context(") && endswith(b, ",'msg 6 2057'))")
end

@testset "get_access: an atom, a list, neither" begin
    ld = _RDB().ld
    @test LK.get_access(ld, _wr_atom(ld, "read")) === 0x00020019
    @test LK.get_access(ld, _wr_atom(ld, "write")) === 0x00020006
    @test LK.get_access(ld, _wr_atom(ld, "execute")) === 0x00020019
    @test LK.get_access(ld, _wr_atom(ld, "all_access")) === 0x000f003f
    @test LK.get_access(ld, _wr_atom(ld, "bad")) === 0x00000000
    names = (
        "query_value",
        "set_value",
        "create_sub_key",
        "enumerate_sub_keys",
        "notify",
        "create_link"
    )
    for (i, n) in enumerate(names)
        @test LK.get_access(ld, _wr_atom(ld, n)) === UInt32(1) << (i - 1)
    end
    @test LK.get_access(ld, _wr_atoms(ld, names...)) === 0x0000003f
    @test LK.get_access(ld, _wr_int(ld, 1)) === nothing
    @test LK.get_access(ld, _wr_new(ld)) === nothing
end

@testset "reg_open_key, reg_close_key, reg_delete_key, reg_flush, reg_delete_value" begin
    ld = _RDB().ld
    st = LK.WinErrorLang()
    L = Any[]
    w = _wr_w(
        reg_open_key=(k, s, m) ->
            (push!(L, (k, _wr_cs(s), m)); (0, Ptr{Cvoid}(0xffff_ffff_0000_0010 % UInt)))
    )
    v = _wr_new(ld)
    cu, sub, rd = _wr_atom(ld, "current_user"),
    _wr_atom(ld, "Software"),
    _wr_atom(ld, "read")
    @test LK.pl_reg_open_key(ld, st, w, cu, sub, rd, v)
    @test L == [(_WR_HKCU, _wr_b("Software"), 0x00020019)] && _wr_text(ld, v) == "16"
    @test !LK.pl_reg_open_key(
        ld, st, _wr_w(reg_open_key=(k, s, m) -> (2, C_NULL)), cu, sub, rd, _wr_new(ld)
    )
    @test _wr_ball(ld) === nothing                                      # ERROR_FILE_NOT_FOUND only fails
    @test !LK.pl_reg_open_key(
        ld, st, _wr_w(reg_open_key=(k, s, m) -> (5, C_NULL)), cu, sub, rd, _wr_new(ld)
    )
    @test startswith(_wr_ball(ld), "error(permission_error(open,key,'Software'),")
    @test !LK.pl_reg_open_key(ld, st, _wr_w(), cu, _wr_int(ld, 1), rd, _wr_new(ld))

    closed = Ptr{Cvoid}[]
    w = _wr_w(reg_close_key=k -> (push!(closed, k); 0))
    @test LK.pl_reg_close_key(ld, w, _wr_int(ld, 16)) && LK.pl_reg_close_key(ld, w, cu)
    @test LK.pl_reg_close_key(ld, w, _wr_int(ld, 0)) &&
        LK.pl_reg_close_key(ld, w, _wr_new(ld))
    @test closed == [Ptr{Cvoid}(16)]                                    # a root is not closed

    for (f, call, action) in (
        (LK.pl_reg_delete_key, :reg_delete_key, "delete"),
        (LK.pl_reg_delete_value, :reg_delete_value, "delete")
    )
        got = Any[]
        w = _wr_w(; (call => ((k, s) -> (push!(got, (k, _wr_cs(s))); 0)),)...)
        @test f(ld, st, w, cu, sub) && got == [(_WR_HKCU, _wr_b("Software"))]
        w = _wr_w(; (call => ((k, s) -> 5),)...)
        @test !f(ld, st, w, cu, sub)
        @test startswith(_wr_ball(ld), "error(permission_error($action,key,'Software'),")
        @test !f(ld, st, _wr_w(), _wr_new(ld), sub) && !f(ld, st, _wr_w(), cu, _wr_new(ld))
    end
    @test LK.pl_reg_flush(ld, st, _wr_w(reg_flush_key=k -> 0), cu)
    @test !LK.pl_reg_flush(ld, st, _wr_w(reg_flush_key=k -> 5), cu)
    @test startswith(_wr_ball(ld), "error(permission_error(flush,key,current_user),")
    @test !LK.pl_reg_flush(ld, st, _wr_w(), _wr_new(ld))
end

@testset "reg_value_names: a name that does not unify is passed over" begin
    ld = _RDB().ld
    st = LK.WinErrorLang()
    names = ["a", "b"]
    enum = (k, i) -> i < 2 ? (0, _wr_b(names[i + 1])) : (259, UInt8[])
    v = _wr_new(ld)
    @test LK.pl_reg_value_names(
        ld, st, _wr_w(reg_enum_value=enum), _wr_atom(ld, "users"), v
    )
    @test _wr_text(ld, v) == "[a,b]"
    @test LK.pl_reg_value_names(
        ld, st, _wr_w(reg_enum_value=enum), _wr_atom(ld, "users"), _wr_atoms(ld, "a", "x")
    )
    @test !LK.pl_reg_value_names(
        ld,
        st,
        _wr_w(reg_enum_value=(k, i) -> (5, UInt8[])),
        _wr_atom(ld, "users"),
        _wr_new(ld)
    )
    @test startswith(_wr_ball(ld), "error(permission_error(names,key,users),")
end

@testset "reg_value: every type of the registry" begin
    ld = _RDB().ld
    st = LK.WinErrorLang()
    function val(type::Int, data::Vector{UInt8}, n::Int=length(data))
        v = _wr_new(ld)
        room = [data; zeros(UInt8, 1024 - length(data))]
        w = _wr_w(reg_query_value=(k, s, size) -> (0, type, room, n))
        ok = LK.pl_reg_value(ld, st, w, _wr_atom(ld, "users"), _wr_atom(ld, "v"), v)
        return ok ? _wr_text(ld, v) : false
    end
    @test val(3, UInt8[1, 255, 0], 3) == "binary([1,255,0])"
    @test val(4, UInt8[0x01, 0x02, 0x00, 0xff]) == "4278190593"         # DWORD, unsigned
    @test val(5, UInt8[0x01, 0x02, 0x03, 0x04]) == "168363780"          # each part is `% 0xff`, as plregtry.c has it: 10, 9, 7, 4
    @test val(11, fill(0xff, 8)) == "-1"                                # QWORD as an int64
    @test val(2, _wr_b("%TEMP%\0x")) == "expand('%TEMP%')"
    @test val(6, _wr_b("to\0")) == "link(to)"
    @test val(7, _wr_b("a\0bc\0\0")) == "[a,bc]" && val(7, UInt8[0, 0]) == "[]"
    @test val(0, UInt8[]) == "'<none>'"
    @test val(8, UInt8[]) == "'<resource_list>'"
    @test val(1, _wr_b("text\0junk")) == "text"
    @test val(99, UInt8[1]) === false && _wr_ball(ld) === nothing
    # more data than the first buffer: asked again with the size the call named
    asked = Int[]
    w = _wr_w(
        reg_query_value=(k, s, size) -> begin
            push!(asked, size)
            if size < 2000
                (234, 1, zeros(UInt8, size), 2000)
            else
                (0, 1, [fill(UInt8('x'), 1999); 0x00], 2000)
            end
        end
    )
    v = _wr_new(ld)
    @test LK.pl_reg_value(ld, st, w, _wr_atom(ld, "users"), _wr_atom(ld, "v"), v)
    @test asked == [1024, 2000] && _wr_text(ld, v) == "x"^1999
    # the error names the handle, with the action upstream writes
    w = _wr_w(reg_query_value=(k, s, size) -> (5, 0, UInt8[], 0))
    @test !LK.pl_reg_value(ld, st, w, _wr_atom(ld, "users"), _wr_atom(ld, "v"), _wr_new(ld))
    @test startswith(_wr_ball(ld), "error(permission_error(write,key,users),")
end

@testset "reg_set_value: the type follows the term" begin
    ld = _RDB().ld
    st = LK.WinErrorLang()
    got = Any[]
    w = _wr_w(reg_set_value=(k, s, type, data) -> (push!(got, (type, data)); 0))
    set(t) = LK.pl_reg_set_value(ld, st, w, _wr_atom(ld, "users"), _wr_atom(ld, "v"), t)
    one(f, t) = (c=LK.PL_new_term_ref(ld); LK.PL_unify_functor(ld, c, _rs(f), 1);
        a=LK.PL_new_term_ref(ld); LK.PL_get_arg(ld, 1, c, a); LK.PL_unify(ld, a, t); c)
    @test set(_wr_atom(ld, "ab")) && got[end] == (1, _wr_b("ab\0"))
    s = _wr_new(ld)
    LK.PL_unify_chars(ld, s, LK.PL_STRING, -1, codeunits("ab"))
    @test set(s) && got[end] == (1, _wr_b("ab"))                        # a string: no NUL
    @test set(_wr_int(ld, 258)) && got[end] == (4, UInt8[2, 1, 0, 0])
    @test set(_wr_int(ld, -1)) && got[end] == (4, fill(0xff, 4))
    @test set(_wr_int(ld, 2147483648)) && got[end] == (11, UInt8[0, 0, 0, 0x80, 0, 0, 0, 0])
    @test set(_wr_int(ld, 2147483647)) && got[end] == (4, UInt8[0xff, 0xff, 0xff, 0x7f])
    @test set(_wr_int(ld, -2147483649)) && got[end][1] == 11
    @test set(one("link", _wr_atom(ld, "to"))) && got[end] == (6, _wr_b("to\0"))
    @test set(one("expand", _wr_atom(ld, "%X%"))) && got[end] == (2, _wr_b("%X%\0"))
    n = length(got)
    @test !set(one("link", _wr_int(ld, 1))) &&
        startswith(_wr_ball(ld), "error(instantiation_error,")
    @test !set(one("other", _wr_atom(ld, "a"))) &&
        startswith(_wr_ball(ld), "error(domain_error(registry_value,other(a)),")
    @test !set(_wr_new(ld)) && startswith(_wr_ball(ld), "error(instantiation_error,")
    @test !set(_wr_atoms(ld, "a")) &&
        startswith(_wr_ball(ld), "error(domain_error(registry_value,[a]),")
    @test length(got) == n                                              # none of them reached Windows
    w5 = _wr_w(reg_set_value=(k, s, type, data) -> 5)
    @test !LK.pl_reg_set_value(
        ld, st, w5, _wr_atom(ld, "users"), _wr_atom(ld, "v"), _wr_int(ld, 1)
    )
    @test startswith(_wr_ball(ld), "error(permission_error(write,key,users),")
end

@testset "reg_create_key: the options, the access, the answer" begin
    ld = _RDB().ld
    st = LK.WinErrorLang()
    got = Any[]
    w = _wr_w(
        reg_create_key=(k, n, c, ops, mode) ->
            (push!(got, (k, _wr_cs(n), _wr_cs(c), ops, mode)); (0, Ptr{Cvoid}(99)))
    )
    cu, name, class = _wr_atom(ld, "current_user"), _wr_atom(ld, "New"), _wr_atom(ld, "")
    v = _wr_new(ld)
    @test LK.pl_reg_create_key(
        ld, st, w, cu, name, class, _wr_atoms(ld), _wr_atom(ld, "read"), v
    )
    @test got[end] == (_WR_HKCU, _wr_b("New"), UInt8[], 0x00000000, 0x00020019) &&
        _wr_text(ld, v) == "99"
    @test LK.pl_reg_create_key(
        ld,
        st,
        w,
        cu,
        name,
        class,
        _wr_atoms(ld, "volatile"),
        _wr_atom(ld, "read"),
        _wr_new(ld)
    )
    @test got[end][4] === 0x00000001
    n = length(got)
    @test !LK.pl_reg_create_key(
        ld,
        st,
        w,
        cu,
        name,
        class,
        _wr_atoms(ld, "other"),
        _wr_atom(ld, "read"),
        _wr_new(ld)
    )
    @test !LK.pl_reg_create_key(
        ld, st, w, cu, name, class, _wr_new(ld), _wr_atom(ld, "read"), _wr_new(ld)
    )
    @test !LK.pl_reg_create_key(
        ld, st, w, cu, name, class, _wr_atoms(ld), _wr_int(ld, 1), _wr_new(ld)
    )
    @test length(got) == n && _wr_ball(ld) === nothing
    w = _wr_w(reg_create_key=(k, n, c, ops, mode) -> (5, C_NULL))
    @test !LK.pl_reg_create_key(
        ld, st, w, cu, name, class, _wr_atoms(ld), _wr_atom(ld, "read"), _wr_new(ld)
    )
    @test startswith(_wr_ball(ld), "error(permission_error(create,key,'New'),")
end

@testset "win_flush_filetypes, and the extension of a system that is not Windows" begin
    n = Ref(0)
    @test LK.win_flush_filetypes(_wr_w(sh_change_notify=() -> (n[] += 1; nothing))) &&
        n[] == 1
    @test length(LK.plregtry_extension) == (Sys.iswindows() ? 11 : 0)
    @test any(x -> x[1] == "plregtry", LK.static_extensions) == Sys.iswindows()
end

@testset "win32.jl: the buffer readers" begin
    @test LK._win32_z(_wr_b("ab")) == UInt8[0x61, 0x62, 0x00]
    @test LK._win32_z(UInt16[0x61]) == UInt16[0x61, 0x00]
    @test LK._win32_text(UInt8[0x61, 0x62, 0x00, 0x63], 4) == _wr_b("ab")
    @test LK._win32_text(UInt16[0x61, 0x62, 0x63], 2) == UInt16[0x61, 0x62]
    @test LK._win32_text(UInt16[0x61, 0x62], 9) == UInt16[0x61, 0x62]
    @test LK._win32_w("a\U1F600") == UInt16[0x61, 0xd83d, 0xde00]
end
