# UPSTREAM: swipl-devel packages/windows/plregtry.c @ be0ec6148b9a
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2015, University of Amsterdam
# allow-new-artifact: packages/windows C port (Phase 1), plregtry.c
#
# THE WINDOWS REGISTRY (packages/windows/plregtry.c), S13WIN0: the predicates of library(registry). As in src/pl-nt.jl every
# Win32 call is an injected callable of the `NamedTuple` `w`, so the logic around the calls runs on any host; the callables that
# do call Windows are `PLREGTRY_WIN32` of packages/windows/plregtry_install.jl, behind `Sys.iswindows()`, with the registration.
#
# DIVERGES (the file): `ld`, `w` and the statics `st` of `APIError` are arguments; an `HKEY` is a `Ptr{Cvoid}`; the atoms and
# functors of `init_constants` are compared by name where they are used, so the function has no code; a C string is a byte vector
# (the `A` functions of the API: bytes of the ANSI code page, as upstream compiled without UNICODE).

# NOT PORTED: dlltest.c, the whole file (`pl_say_hello`, `pl_rlc_color`, `initMClock`, `mclock`, `pl_mclock`, the function that ends the
# process, and its `install`, `uninstall`), an example of a DLL with predicates that the package's CMakeLists.txt does not compile.

# ORIGINAL (S13WIN0): <winreg.h>, <winnt.h> and <winerror.h>: the numbers the file compares or passes. Not in the pin.
"A predefined registry root of <winreg.h>: `((HKEY)(ULONG_PTR)((LONG)n))`, sign extended to the pointer."
_predefined_hkey(n::UInt32)::Ptr{Cvoid} = Ptr{Cvoid}(Int(reinterpret(Int32, n)) % UInt)
const HKEY_CLASSES_ROOT = _predefined_hkey(0x80000000)
const HKEY_CURRENT_USER = _predefined_hkey(0x80000001)
const HKEY_LOCAL_MACHINE = _predefined_hkey(0x80000002)
const HKEY_USERS = _predefined_hkey(0x80000003)
const ERROR_SUCCESS = 0
const ERROR_ACCESS_DENIED = 5
const ERROR_MORE_DATA = 234
const ERROR_NO_MORE_ITEMS = 259
const REG_NONE = 0
const REG_EXPAND_SZ = 2
const REG_BINARY = 3
const REG_DWORD_LITTLE_ENDIAN = 4
const REG_DWORD_BIG_ENDIAN = 5
const REG_LINK = 6
const REG_MULTI_SZ = 7
const REG_RESOURCE_LIST = 8
const REG_QWORD = 11
const REG_QWORD_LITTLE_ENDIAN = 11
const REG_OPTION_NON_VOLATILE = UInt32(0x0)
const REG_OPTION_VOLATILE = UInt32(0x1)
const KEY_QUERY_VALUE = UInt32(0x0001)
const KEY_SET_VALUE = UInt32(0x0002)
const KEY_CREATE_SUB_KEY = UInt32(0x0004)
const KEY_ENUMERATE_SUB_KEYS = UInt32(0x0008)
const KEY_NOTIFY = UInt32(0x0010)
const KEY_CREATE_LINK = UInt32(0x0020)
const KEY_READ = UInt32(0x00020019)
const KEY_WRITE = UInt32(0x00020006)
const KEY_EXECUTE = UInt32(0x00020019)
const KEY_ALL_ACCESS = UInt32(0x000f003f)

# ORIGINAL (S13WIN0): upstream compares atoms with the `ATOM_*` statics of `init_constants`.
"Whether the atom `a` is `name`."
_reg_is(ld::PL_local_data{T}, a::T, name::Symbol) where {T} =
    sym_key(a) == sym_key(mk_sym(T, name))

# ORIGINAL (S13WIN0): a C string in a byte buffer that starts at `from`.
"The bytes of `data` from index `from` up to its first NUL byte (`strlen`)."
function _reg_cstr(data::Vector{UInt8}, from::Int=1)::Vector{UInt8}
    z = findnext(==(0x00), data, from)
    return data[from:(z === nothing ? length(data) : z - 1)]
end

# PORT: plregtry.c APIError
# DIVERGES: the statics are `st`; `FormatMessage(...)` is `w.format_message(id, lang)`, answering the bytes of the message or
# `nothing`; `LocalFree(msg)` belongs to the callable. The atom upstream keeps the text in is not made: the text is the answer.
"The message of the Windows error `id`: in English (UK), then, when no call has yet succeeded, in the neutral language (plregtry.c)."
function APIError(st::WinErrorLang, w::NamedTuple, id::Int)::Vector{UInt8}
    st.lang_initialised == 0 && (st.lang = LANGID_ENGLISH_UK)       # MAKELANGID(LANG_ENGLISH, SUBLANG_ENGLISH_UK)
    while true                                                      # again:
        msg = w.format_message(id, st.lang)
        if msg !== nothing
            st.lang_initialised = 1
            return msg
        end
        if st.lang_initialised == 0
            st.lang = LANGID_NEUTRAL_DEFAULT                        # MAKELANGID(LANG_NEUTRAL, SUBLANG_DEFAULT)
            st.lang_initialised = 1
            continue                                                # goto again
        end
        return Vector{UInt8}(codeunits("Unknown Windows error"))
    end
end

# PORT: plregtry.c api_exception
# DIVERGES: the file's (above).
"""
    api_exception(ld, st, w, err, action, key) -> false

Raise the error `err` of a registry call: `permission_error(action, key, Key)` when access is denied, else `system_error` with the
message of Windows (plregtry.c).
"""
function api_exception(
    ld::PL_local_data{T}, st::WinErrorLang, w::NamedTuple, err::Int, action::String,
    key::term_t
)::Bool where {T}
    gd = _query_gd(ld)
    except = PL_new_term_ref(ld)
    formal = PL_new_term_ref(ld)
    swi = PL_new_term_ref(ld)
    msg = nothing

    if err == ERROR_ACCESS_DENIED
        rc = PL_unify_term(
            gd, ld, formal,
            PL_FUNCTOR, PL_new_functor(ld, mk_sym(T, :permission_error), 3),
            PL_CHARS, codeunits(action),
            PL_CHARS, codeunits("key"),
            PL_TERM, key
        )
    else
        rc = PL_unify_atom_chars(ld, formal, codeunits("system_error"))
        msg = APIError(st, w, err)
    end

    if rc && msg !== nothing
        msgterm = PL_new_term_ref(ld)
        PL_put_atom_chars(ld, msgterm, msg)
        rc = PL_unify_term(
            gd, ld, swi,
            PL_FUNCTOR, PL_new_functor(ld, mk_sym(T, :context), 2),
            PL_VARIABLE,
            PL_TERM, msgterm
        )
    end

    if rc
        rc = PL_unify_term(
            gd, ld, except,
            PL_FUNCTOR, PL_new_functor(ld, mk_sym(T, :error), 2),
            PL_TERM, formal,
            PL_TERM, swi
        )
    end

    rc && return PL_raise_exception(ld, except)
    return rc
end

# PORT: plregtry.c to_key
# DIVERGES: the invalid key 0 is `C_NULL`.
"The registry key of the term `h`: a named root or the integer of an open key; `C_NULL` for anything else (plregtry.c)."
function to_key(ld::PL_local_data{T}, h::term_t)::Ptr{Cvoid} where {T}
    n = PL_get_atom(ld, h)
    if n !== nothing                                                # named key
        _reg_is(ld, n, :classes_root) && return HKEY_CLASSES_ROOT
        _reg_is(ld, n, :current_user) && return HKEY_CURRENT_USER
        _reg_is(ld, n, :local_machine) && return HKEY_LOCAL_MACHINE
        _reg_is(ld, n, :users) && return HKEY_USERS
    end

    k = PL_get_integer(ld, h)
    k === nothing || return Ptr{Cvoid}(k % UInt)                    # integer key: (HKEY)(intptr_t)k

    return C_NULL                                                   # invalid key
end

# ORIGINAL (S13WIN0): `(int)(intptr_t)rk`, the integer a key is handed to Prolog as.
"The low 32 bits of the key `rk` as a signed integer."
_hkey_int(rk::Ptr{Cvoid})::Int = Int((UInt(rk) % UInt32) % Int32)

# PORT: plregtry.c pl_reg_subkeys
# DIVERGES: `RegEnumKeyEx(k, i, kname, ...)` is `w.reg_enum_key(k, i)`, answering `(rval, kname)` (the class name and the time are
# not used upstream).
"`reg_subkeys(+Super, -Subs)`: the names of the keys below `Super` (plregtry.c)."
function pl_reg_subkeys(
    ld::PL_local_data{T}, st::WinErrorLang, w::NamedTuple, h::term_t, l::term_t
)::Bool where {T}
    k = to_key(ld, h)
    tail = PL_copy_term_ref(ld, l)
    head = PL_new_term_ref(ld)

    k == C_NULL && return false

    i = 0
    while true
        rval, kname = w.reg_enum_key(k, i)
        if rval == ERROR_SUCCESS
            if PL_unify_list(ld, tail, head, tail) && PL_unify_atom_chars(ld, head, kname)
                i += 1
                continue
            else
                return false                                        # close key?
            end
        elseif rval == ERROR_NO_MORE_ITEMS
            return PL_unify_nil(ld, tail)
        else
            return api_exception(ld, st, w, rval, "enum_subkeys", h)
        end
    end
end

# PORT: plregtry.c access_code
# DIVERGES: the file's (above).
"The access mask of the atom `name`; 0 for a name that is none (plregtry.c)."
function access_code(ld::PL_local_data{T}, name::T)::UInt32 where {T}
    _reg_is(ld, name, :all_access) && return KEY_ALL_ACCESS
    _reg_is(ld, name, :create_link) && return KEY_CREATE_LINK
    _reg_is(ld, name, :create_sub_key) && return KEY_CREATE_SUB_KEY
    _reg_is(ld, name, :enumerate_sub_keys) && return KEY_ENUMERATE_SUB_KEYS
    _reg_is(ld, name, :execute) && return KEY_EXECUTE
    _reg_is(ld, name, :notify) && return KEY_NOTIFY
    _reg_is(ld, name, :query_value) && return KEY_QUERY_VALUE
    _reg_is(ld, name, :read) && return KEY_READ
    _reg_is(ld, name, :set_value) && return KEY_SET_VALUE
    _reg_is(ld, name, :write) && return KEY_WRITE

    return UInt32(0)                                                # bad key
end

# PORT: plregtry.c get_access
# DIVERGES: the mode is the answer, `nothing` where upstream returns FALSE.
"The access mask of `access`, an atom or a list of atoms; `nothing` for any other term (plregtry.c)."
function get_access(ld::PL_local_data{T}, access::term_t)::Union{Nothing, UInt32} where {T}
    a = PL_get_atom(ld, access)
    a === nothing || return access_code(ld, a)

    tail = PL_copy_term_ref(ld, access)
    head = PL_new_term_ref(ld)
    mode = UInt32(0)
    while PL_get_list(ld, tail, head, tail)
        a = PL_get_atom(ld, head)
        a === nothing && return nothing
        mode |= access_code(ld, a)
    end
    PL_get_nil(ld, tail) || return nothing
    return mode
end

# PORT: plregtry.c pl_reg_open_key
# DIVERGES: `RegOpenKeyEx(kp, s, 0L, mode, &rk)` is `w.reg_open_key(kp, s, mode)`, answering `(rval, rk)`.
"`reg_open_key(+Parent, +Name, +Access, -Handle)`: open the key `Name` below `Parent`; fails when there is none (plregtry.c)."
function pl_reg_open_key(
    ld::PL_local_data{T}, st::WinErrorLang, w::NamedTuple, parent::term_t, name::term_t,
    access::term_t, handle::term_t
)::Bool where {T}
    kp = to_key(ld, parent)
    kp == C_NULL && return false
    s = PL_get_atom_chars(ld, name)
    s === nothing && return false
    mode = get_access(ld, access)
    mode === nothing && return false

    rval, rk = w.reg_open_key(kp, s, mode)
    rval == ERROR_SUCCESS && return PL_unify_integer(ld, handle, _hkey_int(rk))
    rval == ERROR_FILE_NOT_FOUND && return false

    return api_exception(ld, st, w, rval, "open", name)
end

# PORT: plregtry.c pl_reg_close_key
# DIVERGES: `RegCloseKey` is `w.reg_close_key(k)`.
"`reg_close_key(+Handle)`: close an open key; true for a named root and any other term (plregtry.c)."
function pl_reg_close_key(ld::PL_local_data{T}, w::NamedTuple, h::term_t)::Bool where {T}
    if PL_is_integer(ld, h)
        k = to_key(ld, h)
        k == C_NULL || w.reg_close_key(k)
    end
    return true
end

# PORT: plregtry.c pl_reg_delete_key
# DIVERGES: `RegDeleteKey(k, s)` is `w.reg_delete_key(k, s)`.
"`reg_delete_key(+ParentHandle, +Name)`: delete a key from its parent (plregtry.c)."
function pl_reg_delete_key(
    ld::PL_local_data{T}, st::WinErrorLang, w::NamedTuple, h::term_t, sub::term_t
)::Bool where {T}
    k = to_key(ld, h)
    k == C_NULL && return false
    s = PL_get_atom_chars(ld, sub)
    s === nothing && return false

    rval = w.reg_delete_key(k, s)
    rval == ERROR_SUCCESS && return true

    return api_exception(ld, st, w, rval, "delete", sub)
end

# PORT: plregtry.c pl_reg_value_names
# DIVERGES: `RegEnumValue(k, i, name, ...)` is `w.reg_enum_value(k, i)`, answering `(rval, name)`. As upstream a name that does not
# unify is passed over and the next one is asked for.
"`reg_value_names(+Handle, -Names)`: the names of the values of a key (plregtry.c)."
function pl_reg_value_names(
    ld::PL_local_data{T}, st::WinErrorLang, w::NamedTuple, h::term_t, names::term_t
)::Bool where {T}
    tail = PL_copy_term_ref(ld, names)
    head = PL_new_term_ref(ld)
    k = to_key(ld, h)
    k == C_NULL && return false

    i = 0
    while true
        rval, name = w.reg_enum_value(k, i)
        if rval == ERROR_SUCCESS
            PL_unify_list(ld, tail, head, tail) && PL_unify_atom_chars(ld, head, name)
            i += 1
        elseif rval == ERROR_NO_MORE_ITEMS
            return PL_unify_nil(ld, tail)
        else
            return api_exception(ld, st, w, rval, "names", h)
        end
    end
end

# ORIGINAL (S13WIN0): `*((DWORD *)data)` and `*((DWORD64 *)data)` on the little-endian machine Windows runs on.
"The little-endian unsigned number of the first `n` bytes of `data`."
function _reg_le(data::Vector{UInt8}, n::Int)::UInt64
    v = UInt64(0)
    for i in n:-1:1
        v = (v << 8) | data[i]
    end
    return v
end

# PORT: plregtry.c pl_reg_value
# DIVERGES: `RegQueryValueEx(k, vname, NULL, &type, data, &sizedata)` is `w.reg_query_value(k, vname, size)`, answering `(rval, type,
# data, sizedata)`: a buffer of `size` bytes and the count written, or the count needed with `ERROR_MORE_DATA`; `assert(0)` of an
# unknown type is the `FALSE` after it.
"`reg_value(+Handle, +Name, -Value)`: the value `Name` of a key, by its type (plregtry.c)."
function pl_reg_value(
    ld::PL_local_data{T}, st::WinErrorLang, w::NamedTuple, h::term_t, name::term_t,
    value::term_t
)::Bool where {T}
    k = to_key(ld, h)
    k == C_NULL && return false
    vname = PL_get_atom_chars(ld, name)
    vname === nothing && return false

    rval, type, data, sizedata = w.reg_query_value(k, vname, 1024)  # BYTE databuf[1024]
    if rval == ERROR_MORE_DATA
        rval, type, data, sizedata = w.reg_query_value(k, vname, sizedata)
    end

    rval == ERROR_SUCCESS || return api_exception(ld, st, w, rval, "write", h)

    gd = _query_gd(ld)
    if type == REG_BINARY
        head = PL_new_term_ref(ld)
        tail = PL_new_term_ref(ld)
        binary1 = PL_new_functor(ld, mk_sym(T, :binary), 1)
        PL_unify_term(gd, ld, value, PL_FUNCTOR, binary1, PL_TERM, tail) || return false
        for i in 1:sizedata
            PL_unify_list(ld, tail, head, tail) &&
            PL_unify_integer(ld, head, Int(data[i])) ||
                return false
        end
        return PL_unify_nil(ld, tail)
    elseif type == REG_DWORD_BIG_ENDIAN
        v0 = _reg_le(data, 4) % UInt32
        v =
            ((v0 >> 0) % 0x000000ff) << 24 |                        # `%`, as upstream
            ((v0 >> 8) % 0x000000ff) << 16 |
            ((v0 >> 16) % 0x000000ff) << 8 |
            ((v0 >> 24) % 0x000000ff) << 0
        return PL_unify_integer(ld, value, Int(v))
    elseif type == REG_DWORD_LITTLE_ENDIAN
        return PL_unify_integer(ld, value, Int(_reg_le(data, 4)))
    elseif type == REG_QWORD_LITTLE_ENDIAN
        return PL_unify_integer(ld, value, _reg_le(data, 8) % Int)
    elseif type == REG_EXPAND_SZ
        expand1 = PL_new_functor(ld, mk_sym(T, :expand), 1)
        return PL_unify_term(gd, ld, value, PL_FUNCTOR, expand1, PL_CHARS, _reg_cstr(data))
    elseif type == REG_LINK
        link1 = PL_new_functor(ld, mk_sym(T, :link), 1)
        return PL_unify_term(gd, ld, value, PL_FUNCTOR, link1, PL_CHARS, _reg_cstr(data))
    elseif type == REG_MULTI_SZ
        tail = PL_copy_term_ref(ld, value)
        head = PL_new_term_ref(ld)
        s = 1
        while s <= length(data) && data[s] != 0x00                  # while(*s)
            str = _reg_cstr(data, s)
            PL_unify_list(ld, tail, head, tail) && PL_unify_atom_chars(ld, head, str) ||
                return false
            s += length(str) + 1
        end
        return PL_unify_nil(ld, tail)
    elseif type == REG_NONE
        return PL_unify_atom_chars(ld, value, codeunits("<none>"))
    elseif type == REG_RESOURCE_LIST
        return PL_unify_atom_chars(ld, value, codeunits("<resource_list>"))
    elseif type == REG_SZ
        return PL_unify_atom_chars(ld, value, _reg_cstr(data))
    end

    return false                                                    # assert(0)
end

# ORIGINAL (S13WIN0): `(BYTE *)&intval`, its first `n` bytes on a little-endian machine.
"The first `n` bytes of the 64-bit integer `v`, least significant first."
_reg_bytes(v::Int, n::Int)::Vector{UInt8} = UInt8[(v >> (8 * i)) % UInt8 for i in 0:(n - 1)]

# PORT: plregtry.c pl_reg_set_value
# DIVERGES: `RegSetValueEx(k, vname, 0L, type, data, len)` is `w.reg_set_value(k, vname, type, data)`, `data` the `len` bytes; the
# labels `instantiation_error` and `domain_error` are the two returns.
"`reg_set_value(+Handle, +Name, +Value)`: set a value of a key, typed by the term `Value` (plregtry.c)."
function pl_reg_set_value(
    ld::PL_local_data{T}, st::WinErrorLang, w::NamedTuple, h::term_t, name::term_t,
    value::term_t
)::Bool where {T}
    k = to_key(ld, h)
    k == C_NULL && return false
    vname = PL_get_atom_chars(ld, name)
    vname === nothing && return false

    tt = PL_term_type(ld, value)
    if tt == PL_ATOM
        s = PL_get_atom_chars(ld, value)
        s === nothing && return PL_instantiation_error(ld, value)
        data = push!(_reg_cstr(s), 0x00)                            # len = strlen(data) + 1
        type = REG_SZ
    elseif tt == PL_STRING
        l = PL_get_string(ld, value)
        l === nothing && return PL_instantiation_error(ld, value)
        data = l
        type = REG_SZ
    elseif tt == PL_INTEGER
        intval = PL_get_int64(ld, value)
        intval === nothing && return PL_instantiation_error(ld, value)
        if intval > typemax(Cint) || intval < typemin(Cint)
            data = _reg_bytes(intval, 8)                            # sizeof(DWORD64)
            type = REG_QWORD
        else
            data = _reg_bytes(intval, 4)                            # sizeof(DWORD)
            type = REG_DWORD
        end
    elseif tt == PL_TERM
        if PL_is_functor(ld, value, mk_sym(T, :link), 1)
            type = REG_LINK
        elseif PL_is_functor(ld, value, mk_sym(T, :expand), 1)
            type = REG_EXPAND_SZ
        else                                                        # TBD: MULTI_SZ (list)
            return PL_domain_error(ld, "registry_value", value)
        end
        a = PL_new_term_ref(ld)                                     # argdata:
        PL_get_arg(ld, 1, value, a) || return PL_instantiation_error(ld, value)
        s = PL_get_atom_chars(ld, a)
        s === nothing && return PL_instantiation_error(ld, value)
        data = push!(_reg_cstr(s), 0x00)                            # len = strlen(data) + 1
    elseif tt == PL_VARIABLE
        return PL_instantiation_error(ld, value)
    else
        return PL_domain_error(ld, "registry_value", value)
    end

    rval = w.reg_set_value(k, vname, type, data)
    rval == ERROR_SUCCESS && return true

    return api_exception(ld, st, w, rval, "write", h)
end

# PORT: plregtry.c pl_reg_delete_value
# DIVERGES: `RegDeleteValue(k, vname)` is `w.reg_delete_value(k, vname)`.
"`reg_delete_value(+Handle, +Name)`: delete a value of a key (plregtry.c)."
function pl_reg_delete_value(
    ld::PL_local_data{T}, st::WinErrorLang, w::NamedTuple, h::term_t, name::term_t
)::Bool where {T}
    k = to_key(ld, h)
    k == C_NULL && return false
    vname = PL_get_atom_chars(ld, name)
    vname === nothing && return false

    rval = w.reg_delete_value(k, vname)
    rval == ERROR_SUCCESS && return true

    return api_exception(ld, st, w, rval, "delete", name)
end

# PORT: plregtry.c pl_reg_flush
# DIVERGES: `RegFlushKey(k)` is `w.reg_flush_key(k)`.
"`reg_flush(+Handle)`: write the changes of a key to disk (plregtry.c)."
function pl_reg_flush(
    ld::PL_local_data{T}, st::WinErrorLang, w::NamedTuple, h::term_t
)::Bool where {T}
    k = to_key(ld, h)
    k == C_NULL && return false

    rval = w.reg_flush_key(k)
    rval == ERROR_SUCCESS && return true

    return api_exception(ld, st, w, rval, "flush", h)
end

# PORT: plregtry.c pl_reg_create_key
# DIVERGES: `RegCreateKeyEx(k, kname, 0L, cname, ops, mode, NULL, &skey, &disp)` is `w.reg_create_key(k, kname, cname, ops, mode)`,
# answering `(rval, skey)`.
"`reg_create_key(+Handle, +Name, +Class, +Options, +Access, -Key)`: create a key, or open the one there is (plregtry.c)."
function pl_reg_create_key(
    ld::PL_local_data{T}, st::WinErrorLang, w::NamedTuple, h::term_t, name::term_t,
    class::term_t, options::term_t, access::term_t, key::term_t
)::Bool where {T}
    ops = REG_OPTION_NON_VOLATILE
    tail = PL_copy_term_ref(ld, options)
    head = PL_new_term_ref(ld)

    k = to_key(ld, h)
    k == C_NULL && return false
    kname = PL_get_atom_chars(ld, name)                             # key-name
    kname === nothing && return false
    cname = PL_get_atom_chars(ld, class)                            # class-name
    cname === nothing && return false
    mode = get_access(ld, access)
    mode === nothing && return false

    while PL_get_list(ld, tail, head, tail)
        a = PL_get_atom(ld, head)
        if a !== nothing && _reg_is(ld, a, :volatile)
            ops &= ~REG_OPTION_NON_VOLATILE
            ops |= REG_OPTION_VOLATILE
            continue
        end
        return false
    end
    PL_get_nil(ld, tail) || return false

    rval, skey = w.reg_create_key(k, kname, cname, ops, mode)
    rval == ERROR_SUCCESS && return PL_unify_integer(ld, key, _hkey_int(skey))
    return api_exception(ld, st, w, rval, "create", name)
end

# PORT: plregtry.c win_flush_filetypes
# DIVERGES: `SHChangeNotify(SHCNE_ASSOCCHANGED, SHCNF_FLUSHNOWAIT, NULL, NULL)` is `w.sh_change_notify()`.
"`win_flush_filetypes`: tell the shell that the file associations changed (plregtry.c)."
function win_flush_filetypes(w::NamedTuple)::Bool
    w.sh_change_notify()
    return true
end
