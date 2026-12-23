# UPSTREAM: swipl-devel packages/clib/crypt.c @ 1bf95202fc6b
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2014, University of Amsterdam, VU Amsterdam
#
# S13CCRY: the foreign half of library(crypt): `crypt/2`, registered by `install_crypt` when
# `use_foreign_library(foreign(crypt))` runs. The `\$1\$` form is md5passwd.c (packages/clib/md5passwd.jl); every
# other salt goes to the system's `crypt(3)`.
#
# DIVERGES (named once here, cited by the functions):
#   (1) `crypt(3)` is reached through `dlopen` of libcrypt at the call; where the library cannot be opened the call is
#       refused by name (upstream links it);
#   (2) varargs registration on the static-extension route (see files.jl (2), (5));
#   (3) C strings are byte vectors cut at their first NUL.

# PORT: crypt.c crypt_mutex
"The lock around `crypt(3)`, which writes a static buffer (crypt.c `LOCK`/`UNLOCK`)."
const crypt_mutex = ReentrantLock()

# ORIGINAL (S13CCRY): a C string ends at its first NUL.
"The bytes of `s` before its first NUL."
function crypt_cstring(s::Vector{UInt8})::Vector{UInt8}
    n = findfirst(==(0x00), s)
    return n === nothing ? s : s[1:(n - 1)]
end

# ORIGINAL (S13CCRY): (1), the call of the system's `crypt(3)`; `nothing` is its NULL.
"`crypt(pw, salt)` of the system's libcrypt, or `nothing`; refused when libcrypt cannot be opened."
function system_crypt(
    ld::PL_local_data{T}, pw::Vector{UInt8}, salt::Vector{UInt8}
)::Union{Nothing, Vector{UInt8}} where {T}
    handle = PL_dlopen("libcrypt.so.1", 2)                      # RTLD_NOW
    handle == C_NULL && (handle = PL_dlopen("libcrypt.so.2", 2))
    fn = handle == C_NULL ? C_NULL : PL_dlsym(handle, "crypt")
    fn == C_NULL && throw(
        NotPortedError{T}(
            mk_sym(T, :crypt), "crypt/2 (crypt.c pl_crypt)",
            "S13CCRY: the system's libcrypt cannot be opened"
        )
    )
    k = String(copy(pw))
    s = String(copy(salt))
    p = ccall(fn, Ptr{UInt8}, (Cstring, Cstring), k, s)         # extern char *crypt(const char *key, const char *setting)
    result = p == C_NULL ? nothing : Vector{UInt8}(unsafe_string(p))
    PL_dlclose(handle)
    return result
end

# PORT: crypt.c pl_crypt as pl_crypt2_va
# (PL_register_foreign("crypt", 2, pl_crypt, 0))
# DIVERGES: (2), (3). The empty atom is not a character.
"`crypt(+Passwd, ?Encrypted)`: verify `Encrypted` against `Passwd`, or complete it from its salt (crypt.c)."
function pl_crypt2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    passwd = PL__t0
    encrypted = PL__t0 + 1
    flags_text = UInt32(CVT_ATOM | CVT_STRING | CVT_LIST)

    r = PL_get_chars(ld, passwd, flags_text)
    if r === nothing
        pl_error(ld, CLIB_ERR_ARGTYPE, 1, passwd, "text"; pred="crypt", arity=2)
        return FFALSE
    end
    pw = crypt_cstring(r)
    md5magic = UInt8[0x24, 0x31, 0x24]                          # "$1$"

    r = PL_get_chars(ld, encrypted, flags_text)
    if r !== nothing
        e = crypt_cstring(r)
        if length(e) >= 3 && view(e, 1:3) == md5magic           # MD5 Hash
            p = findnext(==(UInt8('$')), e, 4)
            if p !== nothing && p - 4 < 64                      # sizeof(salt)
                return md5_crypt(pw, e[4:(p - 1)]) == e ? FTRUE : FFALSE
            end
            Sdprintf(Serror(ld)::IOSTREAM, "No salt???\n")
            return FFALSE
        end
        salt = e[1:min(2, length(e))]
        s2 = @lock crypt_mutex system_crypt(ld, pw, salt)
        return s2 !== nothing && s2 == e ? FTRUE : FFALSE
    end

    tail = PL_copy_term_ref(ld, encrypted)
    head = new_term_ref(ld)
    salt = UInt8[]
    slen = 2
    flags = PL_CODE_LIST
    while length(salt) < 63 && PL_get_list(ld, tail, head, tail)    # sizeof(salt)-1
        i = PL_get_integer(ld, head)
        if i !== nothing && 0 <= i <= 255
            push!(salt, i % UInt8)
        else
            t = PL_get_atom_chars(ld, head)
            if t !== nothing && length(crypt_cstring(t)) == 1
                push!(salt, t[1])
                flags = PL_CHAR_LIST
            else
                pl_error(ld, CLIB_ERR_ARGTYPE, 2, head, "character"; pred="crypt", arity=2)
                return FFALSE
            end
        end
    end

    length(salt) >= 3 && view(salt, 1:3) == md5magic && (slen = 3 + 8)

    while length(salt) < slen
        rnd = ccall(:rand, Cint, ())                            # rand()
        c = Int('a') + trunc(Int, 26.0 * rnd / (2147483647 + 1.0))  # RAND_MAX
        (ccall(:rand, Cint, ()) & 0x1) != 0 && (c += Int('A') - Int('a'))
        push!(salt, c % UInt8)
    end
    salt = crypt_cstring(salt)

    s2 = @lock crypt_mutex begin              # no closure: `salt` and `slen` are assigned more than once
        if slen > 2 && length(salt) >= 3 && view(salt, 1:3) == md5magic
            md5_crypt(pw, salt)
        else
            system_crypt(ld, pw, salt)
        end
    end
    if s2 === nothing
        PL_domain_error(ld, "salt", encrypted)
        return FFALSE
    end
    return if PL_unify_chars(ld, encrypted, flags | Int(REP_ISO_LATIN_1), -1, s2)
        FTRUE
    else
        FFALSE
    end
end

# PORT: crypt.c install_crypt
# (PL_register_foreign("crypt", 2, pl_crypt, 0))
"crypt.c's registration table (`install_crypt`'s `PL_register_foreign` calls)."
const clib_crypt_extension = (PL_extension("crypt", 2, pl_crypt2_va, PL_FA_VARARGS),)

# PORT: crypt.c install_crypt
# DIVERGES: (2) binds each predicate into `m` at `_EXT_CRYPT_FIRST + k` (src/pl-ext.jl).
"Register the predicates of library(crypt) in the module `m` (crypt.c `install_crypt`)."
function install_crypt(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_crypt_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_CRYPT_FIRST + k, e.flags)
    end
    return nothing
end
