# UPSTREAM: swipl-devel packages/clib/crypt.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2014, University of Amsterdam, VU Amsterdam
#
# S13CCRY: the foreign half of library(crypt): `crypt/2`, registered by `install_crypt` when
# `use_foreign_library(foreign(crypt))` runs. The `\$1\$` form is md5passwd.c (packages/clib/md5passwd.jl); every
# other salt goes to the system's `crypt(3)`.
#
# DIVERGES (named once here, cited by the functions):
#   (1) `crypt(3)` is reached through `dlopen` of libcrypt at the call; where the library cannot be opened the call goes
#       to bsd-crypt.c (packages/clib/bsd-crypt.jl), which upstream chooses when it is built;
#   (2) varargs registration on the static-extension route (see files.jl (2), (5));
#   (3) C strings are byte vectors cut at their first NUL.

# PORT: crypt.c crypt_mutex
# The lock around `crypt(3)`, which writes a static buffer (crypt.c `LOCK`/`UNLOCK`).
const crypt_mutex = ReentrantLock()

# ORIGINAL (S13CCRY): a C string ends at its first NUL.
"The bytes of `s` before its first NUL."
function crypt_cstring(s::Vector{UInt8})::Vector{UInt8}
    n = findfirst(==(0x00), s)
    return n === nothing ? s : s[1:(n - 1)]
end

# ORIGINAL (S13PLAT8): CMakeLists.txt:9-17: on macOS `crypt` is in the C library (HAVE_CRYPT), Windows has none.
"The libraries `crypt(3)` is looked up in, in order, on macOS (`darwin`), Windows (`win`) or Linux."
crypt_libraries(darwin::Bool=Sys.isapple(), win::Bool=Sys.iswindows())::Vector{String} =
    if win
        String[]
    elseif darwin
        ["libc.dylib"]
    else
        ["libcrypt.so.1", "libcrypt.so.2"]
    end
const CRYPT_LIBRARIES = Tuple(crypt_libraries())

# ORIGINAL (S13CCRY): (1), the call of `crypt(3)`; `nothing` is its NULL.
"`crypt(pw, salt)` of the system's libcrypt, or `nothing`; of bsd-crypt.c where libcrypt cannot be opened."
function system_crypt(
    ld::PL_local_data{T}, pw::Vector{UInt8}, salt::Vector{UInt8}
)::Union{Nothing, Vector{UInt8}} where {T}
    handle = Ptr{Cvoid}(C_NULL)
    for name in CRYPT_LIBRARIES
        handle = PL_dlopen(name, RTLD_NOW)
        handle == C_NULL || break
    end
    fn = handle == C_NULL ? C_NULL : PL_dlsym(handle, "crypt")
    fn == C_NULL && return bsd_crypt(pw, salt)                  # CMakeLists.txt: `CRYPT_SOURCE bsd-crypt.c`
    k = String(copy(pw))
    s = String(copy(salt))
    p = ccall(fn, Ptr{UInt8}, (Cstring, Cstring), k, s)         # extern char *crypt(const char *key, const char *setting)
    result = p == C_NULL ? nothing : Vector{UInt8}(unsafe_string(p))
    PL_dlclose(handle)
    return result
end

# ORIGINAL: `random_salt`'s static variable `seeded`; the process's, as rand(3) is.
# Whether `random_salt` seeded rand(3) (a comment: a docstring would keep a second binding to the value).
const random_salt_seeded = Ref{Bool}(false)

# PORT: crypt.c random_salt
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: the characters are appended to `salt`.
"Append `n` random characters of the salt alphabet to `salt`; called with `crypt_mutex` held (crypt.c)."
function random_salt(salt::Vector{UInt8}, n::Int)::Nothing
    alphabet = codeunits("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789./")
    n = min(n, 64)                                              # sizeof(bytes)
    bytes = Vector{UInt8}(undef, n)
    done = ccall((:getentropy, LIBC), Cint, (Ptr{UInt8}, Csize_t), bytes, n) == 0
    if !done
        fd = ccall((:open, LIBC), Cint, (Cstring, Cint), "/dev/urandom", 0)    # O_RDONLY
        if fd >= 0
            done =
                ccall((:read, LIBC), Cssize_t, (Cint, Ptr{UInt8}, Csize_t), fd, bytes, n) ==
                n
            ccall((:close, LIBC), Cint, (Cint,), fd)
        end
    end
    if !done
        if !random_salt_seeded[]
            now = ccall((:time, LIBC), Clong, (Ptr{Cvoid},), C_NULL)
            seed = pointer_from_objref(random_salt_seeded)      # &seeded
            ccall((:srand, LIBC), Cvoid, (Cuint,), (now % Cuint) ⊻ (UInt(seed) % Cuint))
            random_salt_seeded[] = true
        end
        for i in 1:n
            bytes[i] = ccall((:rand, LIBC), Cint, ()) % UInt8
        end
    end
    for b in bytes
        push!(salt, alphabet[Int(b & 0x3f) + 1])
    end
    return nothing
end

# PORT: crypt.c pl_crypt as pl_crypt2_va
# SYNC: 10.1.21 (packages-clib 5ff56f1)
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
                s2 = @lock crypt_mutex md5_crypt(pw, e[4:(p - 1)])
                return s2 == e ? FTRUE : FFALSE
            end
            return FFALSE
        end
        length(e) < 2 && return FFALSE
        s2 = @lock crypt_mutex system_crypt(ld, pw, e)          # pass the entire hash as setting
        return s2 !== nothing && s2 == e ? FTRUE : FFALSE
    end

    tail = PL_copy_term_ref(ld, encrypted)
    head = PL_new_term_ref(ld)
    salt = UInt8[]
    slen = 2
    flags = PL_CODE_LIST
    while length(salt) < 63 && PL_get_list(ld, tail, head, tail)    # sizeof(salt)-1
        i = PL_get_integer(ld, head)
        if i !== nothing && 0 <= i <= 255
            push!(salt, i % UInt8)
        else
            t = PL_get_atom_chars(ld, head)
            if t !== nothing && !isempty(t) && (length(t) == 1 || t[2] == 0x00)    # t[1] == '\0'
                push!(salt, t[1])
                flags = PL_CHAR_LIST
            else
                pl_error(ld, CLIB_ERR_ARGTYPE, 2, head, "character"; pred="crypt", arity=2)
                return FFALSE
            end
        end
    end

    length(salt) >= 3 && view(salt, 1:3) == md5magic && (slen = 3 + 8)

    s2 = @lock crypt_mutex begin              # no closure: `salt` and `slen` are assigned more than once
        length(salt) < slen && random_salt(salt, slen - length(salt))
        salt = crypt_cstring(salt)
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

# PORT: crypt.c install_crypt as clib_crypt_extension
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
