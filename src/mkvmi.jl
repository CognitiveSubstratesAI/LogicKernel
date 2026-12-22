# UPSTREAM: swipl-devel src/mkvmi.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2008-2022, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# MKVMI (mkvmi.c), TOOLS2: the build-time program that reads the VMI/VMH table of the VM source and writes the
# generated metadata header. This file holds its string and file helpers: the five scanners over one table line
# (`skip_ws`, `skip_id`, `skip_flags`, `skip_over`, `my_strndup`), the lower-casing copy the header's `VMLCASE_`
# lines use (`mystrlwr`), the growing text the VM signature is hashed from (`add_synopsis`) and the line-by-line
# file comparison that decides whether the header is rewritten (`mkvmi_cmp_file`). PLAT8 adds the rest of the file: the table
# reader (`load_vmis`), the header writer (`emit_vmi_hdr`), `update_file` (as `mkvmi_update_file`) and `main` (as
# `mkvmi_main`), over one value (`mkvmi_state`) that holds the file-scope variables.
#
# A C STRING is a NUL-terminated `Vector{UInt8}` and a C pointer into it a 1-based `Int` index (`*s` is `buf[s]`,
# `s + 1` is `s + 1`), as in src/pl-dwim.jl; the C NULL pointer is `nothing`, so `skip_ws(NULL)` is
# `skip_ws(buf, nothing)` and answers `nothing`, as C answers NULL. `char` is signed in C: every comparison here is
# against an ASCII value, for which a signed and an unsigned byte agree, and the `ctype` macros are those of the
# C locale (mkvmi.c never calls `setlocale`).
#
# THE GLOBALS (DIVERGES): mkvmi.c keeps `synopsis`, `syn_size` and `syn_allocated` in file-scope variables; the
# kernel refuses module-level mutable state (tools/lint_globals.jl), so they are the fields of one value
# (`mkvmi_synopsis`) that `add_synopsis!` takes as its first argument. The buffer is a `Vector{UInt8}` that
# `resize!` grows, where C calls `malloc` and `realloc`.
#
# THE REST OF THE GLOBALS (DIVERGES, PLAT14): `program`, `verbose`, `vmi_list`, `vmi_count`, `vmh_count` and the
# synopsis are the fields of one `mkvmi_state`, which `load_vmis`, `mkvmi_update_file` and `emit_vmi_hdr` take as
# their first argument and `mkvmi_main` builds. `vmi_list` is a `Vector` that grows: C's `vmi vmi_list[MAX_VMI]`
# (1000 entries) is written past its end by a table with more than 1000 lines of VMI or VMH. `vmi_file` and
# `vmi_hdr` are `const` strings. `PATH_MAX` is the kernel's (src/os/pl-files.jl): mkvmi.c's own definition (1024) is
# the fallback `#ifndef PATH_MAX` takes when the platform has none.
#
# THE PROCESS CALLS (DIVERGES, PLAT14): `fprintf(stderr, ...)` is a call of `err(text)` and `exit(1)` a call of
# `exit_fn(code)`; the defaults (`_mkvmi_err`, `_mkvmi_exit`) print to `stderr` and exit the process. A test passes
# recording functions: after an `exit_fn` that returns, `load_vmis` answers -1 (C's `exit` does not return).
# `remove` and `rename` answer 0 or -1 as the libc calls do (`_c_remove`, `_c_rename`). The files are those of the
# current directory, as in C: `vmi.tmp` and `vmi-metadata.h`. An open of `vmi.tmp`
# that fails throws a `SystemError`. `char name[100]` of `emit_vmi_hdr` is a 100-byte buffer: a name of 100
# bytes or more is a `BoundsError` of `mystrlwr` here.

# ORIGINAL (TOOLS2): mkvmi.c's three file-scope variables `synopsis`, `syn_size` and `syn_allocated` as one value.
"""
    mkvmi_synopsis

The text the VM signature is hashed from: `synopsis` is the buffer (`syn_allocated` bytes once it has been
allocated), `syn_size` the bytes written so far (mkvmi.c's three globals of those names). Build it with
`mkvmi_synopsis()`: no buffer yet, as C's NULL `synopsis` with zero `syn_size` and `syn_allocated`.
"""
mutable struct mkvmi_synopsis
    synopsis::Vector{UInt8}
    syn_size::Int
    syn_allocated::Int
end

# ORIGINAL (TOOLS2): the empty synopsis (`char *synopsis; size_t syn_size = 0; size_t syn_allocated = 0;`).
"The empty synopsis: no buffer, `syn_size` and `syn_allocated` zero (mkvmi.c)."
function mkvmi_synopsis()::mkvmi_synopsis
    return mkvmi_synopsis(UInt8[], 0, 0)
end

# ORIGINAL (TOOLS2): libc's `strncpy(to, from, n)` over C strings and their indexes: copies `from` up to its NUL or
# `n` bytes, then pads `to` with NULs up to `n` bytes.
"Copy at most `n` bytes of the C string `from` (from index `fi`) into `to` from index `ti`, NUL-padded (`strncpy`)."
function _strncpy!(
    to::Vector{UInt8}, ti::Int, from::Vector{UInt8}, fi::Int, n::Int
)::Nothing
    copied = 0
    while copied < n && from[fi + copied] != 0x00
        to[ti + copied] = from[fi + copied]
        copied += 1
    end
    while copied < n
        to[ti + copied] = 0x00
        copied += 1
    end
    return nothing
end

# PORT: mkvmi.c add_synopsis as add_synopsis!
# DIVERGES: C doubles `syn_allocated` once; the kernel grows the buffer to what the write needs. A table line holds at most 1023 bytes
# (`load_vmis`'s `fgets`), so the doubled buffer always suffices there and the two agree on every input the
# program meets.
"""
    add_synopsis!(syn, s, i, len)

Append the `len` bytes of the C string `s` from index `i` to `syn`, then an `&` (mkvmi.c): the pieces of the VM
signature are `&`-separated. The first call allocates 1024 bytes, a call that does not fit doubles the buffer.
"""
function add_synopsis!(syn::mkvmi_synopsis, s::Vector{UInt8}, i::Int, len::Int)::Nothing
    if syn.syn_size + len + 1 > syn.syn_allocated
        if syn.syn_allocated == 0
            syn.syn_allocated = 1024
            resize!(syn.synopsis, syn.syn_allocated)
            syn.syn_size = 0
        else
            syn.syn_allocated *= 2
            resize!(syn.synopsis, syn.syn_allocated)
        end
    end
    if length(syn.synopsis) < syn.syn_size + len + 1    # the entry does not fit
        resize!(syn.synopsis, syn.syn_size + len + 1)
    end

    _strncpy!(syn.synopsis, syn.syn_size + 1, s, i, len)
    syn.syn_size += len
    syn.syn_size += 1
    syn.synopsis[syn.syn_size] = UInt8('&')
    return nothing
end

# PORT: mkvmi.c skip_ws
"""
    skip_ws(buf, s) -> Union{Nothing, Int}

The index of the first byte of the C string `buf` from `s` that is not a space or a tab, `nothing` when there is
none (mkvmi.c); `nothing` for a `nothing` `s`.
"""
function skip_ws(buf::Vector{UInt8}, s::Union{Nothing, Int})::Union{Nothing, Int}
    if s !== nothing
        i = s
        while buf[i] != 0x00
            if buf[i] != UInt8(' ') && buf[i] != UInt8('\t')
                return i
            end
            i += 1
        end
    end

    return nothing
end

# PORT: mkvmi.c skip_id
"""
    skip_id(buf, s, allow_lower) -> Union{Nothing, Int}

The index of the first byte of the C string `buf` from `s` that is not part of an identifier: `_`, an upper case
letter, a digit and, when `allow_lower`, a lower case letter (mkvmi.c). `nothing` when the string ends first, or for
a `nothing` `s`. (C's `int allow_lower` is a `Bool`.)
"""
function skip_id(
    buf::Vector{UInt8}, s::Union{Nothing, Int}, allow_lower::Bool
)::Union{Nothing, Int}
    if s !== nothing
        i = s
        while buf[i] != 0x00
            c = buf[i]
            if c == UInt8('_') ||
                (c >= UInt8('A') && c <= UInt8('Z')) ||
                (c >= UInt8('a') && c <= UInt8('z') && allow_lower) ||
                (c >= UInt8('0') && c <= UInt8('9'))
                i += 1
                continue
            end

            return i
        end
    end

    return nothing
end

# PORT: mkvmi.c skip_flags
"""
    skip_flags(buf, s) -> Union{Nothing, Int}

The index of the first byte of the C string `buf` from `s` that is not part of a flag expression: `_`, `|`, `+`, an
upper case letter or a digit (mkvmi.c). `nothing` when the string ends first, or for a `nothing` `s`.
"""
function skip_flags(buf::Vector{UInt8}, s::Union{Nothing, Int})::Union{Nothing, Int}
    if s !== nothing
        i = s
        while buf[i] != 0x00
            c = buf[i]
            if c == UInt8('_') ||
                c == UInt8('|') ||
                c == UInt8('+') ||
                (c >= UInt8('A') && c <= UInt8('Z')) ||
                (c >= UInt8('0') && c <= UInt8('9'))
                i += 1
                continue
            end

            return i
        end
    end

    return nothing
end

# PORT: mkvmi.c skip_over
"""
    skip_over(buf, s, c) -> Union{Nothing, Int}

The index just after the first byte `c` of the C string `buf` from `s` (mkvmi.c), `nothing` when there is none, or
for a `nothing` `s`.
"""
function skip_over(
    buf::Vector{UInt8}, s::Union{Nothing, Int}, c::UInt8
)::Union{Nothing, Int}
    if s !== nothing
        i = s
        while buf[i] != 0x00
            if buf[i] == c
                return i + 1
            end
            i += 1
        end
    end

    return nothing
end

# PORT: mkvmi.c my_strndup
"""
    my_strndup(in, i, len) -> Vector{UInt8}

A fresh C string of `len` bytes copied from the C string `in` at index `i`, NUL-terminated (`len + 1` bytes): a
NUL inside the first `len` bytes of `in` ends the copy and the rest is NULs, as `strncpy` does (mkvmi.c).
"""
function my_strndup(in::Vector{UInt8}, i::Int, len::Int)::Vector{UInt8}
    s = zeros(UInt8, len + 1)

    if len != 0
        _strncpy!(s, 1, in, i, len)
    end
    s[len + 1] = 0x00

    return s
end

# ORIGINAL (TOOLS2): libc's `tolower` in the C locale, on one byte.
"`tolower(c)` in the C locale: `A`-`Z` become `a`-`z`, every other byte is unchanged."
function _c_tolower(c::UInt8)::UInt8
    if c >= UInt8('A') && c <= UInt8('Z')
        return c + 0x20
    end

    return c
end

# PORT: mkvmi.c mystrlwr
"""
    mystrlwr(to, from, i) -> Vector{UInt8}

Write the C string `from` (from index `i`) into the buffer `to`, lower-cased, with its NUL, and answer `to`
(mkvmi.c). `to` must hold the string and its NUL; a short one is a `BoundsError`.
"""
function mystrlwr(to::Vector{UInt8}, from::Vector{UInt8}, i::Int)::Vector{UInt8}
    s = 1
    while from[i] != 0x00
        to[s] = _c_tolower(from[i])
        s += 1
        i += 1
    end
    to[s] = 0x00

    return to
end

# ORIGINAL (TOOLS2): libc's `fopen(path, "r")` — the stream, or `nothing` when the file cannot be opened.
"`fopen(path, \"r\")`: the open stream, `nothing` when the open fails."
function _fopen_r(path::String)::Union{Nothing, IOStream}
    try
        return open(path, "r")
    catch
        return nothing
    end
end

# ORIGINAL (TOOLS2): libc's `fgets(buf, n, fd)`: at most `n - 1` bytes, ending after a newline; `nothing` (NULL)
# when the stream is at its end and nothing was read.
"`fgets(buf, n, fd)`: the bytes read (at most `n - 1`, to and with a newline), `nothing` at the end of the stream."
function _fgets(io::IO, n::Int)::Union{Nothing, Vector{UInt8}}
    out = UInt8[]
    while length(out) < n - 1 && !eof(io)
        b = read(io, UInt8)
        push!(out, b)
        if b == UInt8('\n')
            break
        end
    end

    return isempty(out) ? nothing : out
end

# ORIGINAL (TOOLS2): `strcmp(a, b) == 0` over two `fgets` results: C strings, so a NUL ends the text compared.
"Whether the two byte vectors are equal as C strings: up to their first NUL (`strcmp(a, b) == 0`)."
function _c_streq(a::Vector{UInt8}, b::Vector{UInt8})::Bool
    na = findfirst(==(0x00), a)
    nb = findfirst(==(0x00), b)
    ta = na === nothing ? a : a[1:(na - 1)]
    tb = nb === nothing ? b : b[1:(nb - 1)]

    return ta == tb
end

# PORT: mkvmi.c cmp_file as mkvmi_cmp_file
# DIVERGES: the name is `mkvmi_cmp_file`: defatom.c has a function of the same name and signature (src/defatom.jl).
"""
    mkvmi_cmp_file(from, to) -> Int

Compare the two files the way mkvmi.c does, in chunks of at most 1023 bytes ending at a newline (`fgets` of a
1024-byte buffer): 0 when they hold the same text, -1 when they differ or either cannot be opened. Both are
regular files here: a directory is no file mkvmi compares.
"""
function mkvmi_cmp_file(from::String, to::String)::Int
    f1 = _fopen_r(from)
    f2 = _fopen_r(to)
    rc = -1

    if f1 !== nothing && f2 !== nothing
        differs = false
        while true
            l1 = _fgets(f1, 1024)
            if l1 === nothing
                break
            end
            l2 = _fgets(f2, 1024)
            if l2 === nothing || !_c_streq(l1, l2)
                differs = true
                break
            end
        end
        if !differs && _fgets(f2, 1024) === nothing
            rc = 0
        end
    end

    if f1 !== nothing
        close(f1)
    end
    if f2 !== nothing
        close(f2)
    end

    return rc
end


# ORIGINAL (PLAT14): mkvmi.c's `const char *vmi_file = "pl-vmi.c"`: the table the program reads.
"The name of the VM source file `mkvmi` reads its table from (mkvmi.c `vmi_file`)."
const vmi_file = "pl-vmi.c"

# ORIGINAL (PLAT14): mkvmi.c's `const char *vmi_hdr = "vmi-metadata.h"`: the header the program writes.
"The name of the header `mkvmi` writes (mkvmi.c `vmi_hdr`)."
const vmi_hdr = "vmi-metadata.h"

# ORIGINAL (PLAT14): mkvmi.c's `vmi` struct, one VMI( or VMH( line of the table.
"""
    mkvmi_vmi

One table entry (mkvmi.c's `vmi`): `name`, `flags` (`nothing` for a VMH), `argc`, `args`, `argn` (`nothing` for a
VMI) and `is_vmh`.
"""
struct mkvmi_vmi
    name::String
    flags::Union{Nothing, String}
    argc::String
    args::String
    argn::Union{Nothing, String}
    is_vmh::Bool
end

# ORIGINAL (PLAT14): mkvmi.c's file-scope variables `program`, `verbose`, `vmi_list`, `vmi_count`, `vmh_count` and the
# synopsis, as one value.
"""
    mkvmi_state

What mkvmi.c keeps in file-scope variables: `program` (`argv[0]`), `verbose`, the table `vmi_list`, the two counts
and the signature text `syn`. Build it with `mkvmi_state(program, verbose)`: an empty table, as the C program starts.
"""
mutable struct mkvmi_state
    program::String
    verbose::Bool
    vmi_list::Vector{mkvmi_vmi}
    vmi_count::Int
    vmh_count::Int
    syn::mkvmi_synopsis
end

# ORIGINAL (PLAT14): the initial values of mkvmi.c's file-scope variables (`vmi_count = 0`, `vmh_count = 0`, no synopsis).
"The initial state of a run: no table entries, no synopsis (mkvmi.c's file-scope initial values)."
function mkvmi_state(program::String, verbose::Bool)::mkvmi_state
    return mkvmi_state(program, verbose, mkvmi_vmi[], 0, 0, mkvmi_synopsis())
end

# ORIGINAL (PLAT14): the text of a C string held in a byte vector (up to its first NUL).
"The text of the C string `b`: its bytes up to the first NUL (all of them when there is none)."
function _cs_text(b::Vector{UInt8})::String
    n = findfirst(==(0x00), b)

    return String(b[1:(n === nothing ? length(b) : n - 1)])
end

# ORIGINAL (PLAT14): libc's `strncmp(buf, lit, length(lit)) == 0` for a NUL-terminated `buf`: a mismatch is found at the
# NUL at the latest, so no byte past it is read.
"Whether the C string `buf` starts with `lit` (`strncmp(buf, lit, n) == 0`, `n` the length of `lit`)."
function _c_has_prefix(buf::Vector{UInt8}, lit::String)::Bool
    for (k, c) in enumerate(codeunits(lit))
        if buf[k] != c
            return false
        end
    end

    return true
end

# ORIGINAL (PLAT14): libc's `remove(path)`: `unlink` for a file, `rmdir` for a directory; 0, or -1 when it fails.
"`remove(path)`: delete the file (or empty directory) `path`; 0, or -1 when that fails."
function _c_remove(path::String)::Int
    try
        if isdir(path) && !islink(path)
            Base.Filesystem.rmdir(path)
        else
            Base.Filesystem.unlink(path)
        end
    catch
        return -1
    end

    return 0
end

# ORIGINAL (PLAT14): libc's `rename(from, to)`: replaces `to`; 0, or -1 when it fails.
"`rename(from, to)`: move `from` onto `to`, replacing it; 0, or -1 when that fails."
function _c_rename(from::String, to::String)::Int
    try
        Base.Filesystem.rename(from, to)
    catch
        return -1
    end

    return 0
end

# ORIGINAL (PLAT14): libc's `snprintf(buf, size, "%s", text)`: at most `size - 1` bytes of `text`.
"The text `snprintf` leaves in a buffer of `size` bytes: at most `size - 1` bytes of `text` (and its NUL)."
function _snprintf_trunc(text::String, size::Int)::String
    if ncodeunits(text) <= size - 1
        return text
    end

    return String(codeunits(text)[1:(size - 1)])
end

# ORIGINAL (PLAT14): the default `err` of `load_vmis`, `mkvmi_update_file` and `mkvmi_main`: `fprintf(stderr, ...)`.
"The default `err`: print `text` to `stderr` (mkvmi.c's `fprintf(stderr, ...)`)."
function _mkvmi_err(text::String)::Nothing
    print(stderr, text)

    return nothing
end

# ORIGINAL (PLAT14): the default `exit_fn` of `load_vmis` and `mkvmi_main`: libc's `exit`.
"The default `exit_fn`: end the process with `code` (libc's `exit`)."
function _mkvmi_exit(code::Int)::Nothing
    exit(code)
end

# PORT: mkvmi.c load_vmis
# DIVERGES: the table is a growing `Vector` held in the state (C: `vmi_list[MAX_VMI]`, 1000 entries, no bound test);
# `fprintf(stderr, ...)` and `exit(1)` are calls of `err` and `exit_fn`, and an `exit_fn` that returns makes the
# function answer -1 where C's `exit` never returns. Every other step follows the C line by line.
"""
    load_vmis(st, file, err, exit_fn) -> Int

Read the table of VMI( and VMH( lines of `file` into `st` (mkvmi.c): 0 when the file opens, -1 when it does not.
Each line (read in chunks of at most 1023 bytes, as `fgets` does, each chunk one line for the count) that starts
with `VMI(` or `VMH(` is cut into name, flags (VMI only), argument count, argument types and (VMH only) argument
names; a line that does not close its parentheses is `Syntax error at FILE:LINE` on `err`, then `exit_fn(1)`.
Only VMI lines go into the signature text.
"""
function load_vmis(st::mkvmi_state, file::String, err, exit_fn)::Int
    fd = _fopen_r(file)

    if fd !== nothing
        line = 0

        while (l = _fgets(fd, 1024)) !== nothing
            buf = push!(l, 0x00)
            line += 1

            if _c_has_prefix(buf, "VMI(") || _c_has_prefix(buf, "VMH(")
                is_vmh = buf[3] == UInt8('H')
                s1 = skip_ws(buf, 5)
                e1 = skip_id(buf, s1, is_vmh)
                s2 = is_vmh ? nothing : skip_ws(buf, skip_over(buf, e1, UInt8(',')))
                e2 = is_vmh ? nothing : skip_flags(buf, s2)
                s3 = skip_ws(buf, skip_over(buf, is_vmh ? e1 : e2, UInt8(',')))
                e3 = skip_flags(buf, s3)
                s4 = skip_over(
                    buf, skip_ws(buf, skip_over(buf, e3, UInt8(','))), UInt8('(')
                )
                e4 = skip_over(buf, s4, UInt8(')'))
                s5 = if is_vmh
                    skip_over(buf, skip_ws(buf, skip_over(buf, e4, UInt8(','))), UInt8('('))
                else
                    nothing
                end
                e5 = is_vmh ? skip_over(buf, s5, UInt8(')')) : nothing

                if e4 === nothing || (is_vmh && e5 === nothing)
                    err("Syntax error at " * file * ":" * string(line) * "\n")
                    exit_fn(1)
                    close(fd)

                    return -1
                end

                e4 -= 1                       # backspace over )
                if e5 !== nothing
                    e5 -= 1                   # `e5 -= is_vmh`: e5 is set only for a VMH
                end

                name = _cs_text(my_strndup(buf, s1::Int, e1::Int - s1::Int))
                flags =
                    is_vmh ? nothing : _cs_text(my_strndup(buf, s2::Int, e2::Int - s2::Int))
                argc = _cs_text(my_strndup(buf, s3::Int, e3::Int - s3::Int))
                args = _cs_text(my_strndup(buf, s4::Int, e4 - s4::Int))
                argn =
                    is_vmh ? _cs_text(my_strndup(buf, s5::Int, e5::Int - s5::Int)) : nothing
                push!(st.vmi_list, mkvmi_vmi(name, flags, argc, args, argn, is_vmh))

                if !is_vmh                    # VMH pseudo-instructions aren't part of signature
                    add_synopsis!(st.syn, buf, s1::Int, e1::Int - s1::Int)
                    add_synopsis!(st.syn, buf, s3::Int, e3::Int - s3::Int)
                    add_synopsis!(st.syn, buf, s4::Int, e4 - s4::Int)
                end

                st.vmi_count += 1
                st.vmh_count += is_vmh ? 1 : 0
            end
        end

        close(fd)

        return 0
    end

    return -1
end

# PORT: mkvmi.c update_file as mkvmi_update_file
# DIVERGES: `verbose` is read from the state and `fprintf(stderr, ...)` is a call of `err`. The name is `mkvmi_update_file`:
# defatom.c has a function of the same name (`defatom_update_file`).
"""
    mkvmi_update_file(st, from, to, err) -> Int

Replace `to` by `from` only when the two differ (mkvmi.c `update_file`): equal (by `mkvmi_cmp_file`) removes `from` and
answers its `remove` result, with `TAB TO: no change` on `err` when `st.verbose`; otherwise removes `to`, says
`TAB TO: updated` (a tab, the name, the text) and answers the `rename` of `from` onto `to`. 0 is success, -1 a failed libc call.
"""
function mkvmi_update_file(st::mkvmi_state, from::String, to::String, err)::Int
    if mkvmi_cmp_file(from, to) == 0
        if st.verbose
            err("\t" * to * ": no change\n")
        end

        return _c_remove(from)
    else
        _c_remove(to)
        if st.verbose
            err("\t" * to * ": updated\n")
        end

        return _c_rename(from, to)
    end
end

# PORT: mkvmi.c emit_vmi_hdr
# DIVERGES: the state holds the table and the program name (C: file-scope variables); `err` stands for `stderr`. The
# `fopen` of `vmi.tmp` is not tested in C; a failed open here throws. The `PRINT_LIST` macro is a loop over the two
# (macro name, is-VMH) pairs.
"""
    emit_vmi_hdr(st, to, err) -> Int

Write the metadata header for the table in `st` to `vmi.tmp` and move it onto `to` with `mkvmi_update_file`
(mkvmi.c): the comment block, the `_IN_PL_VMI_H` guard, `VM_SIGNATURE` (the MurmurHash2 of the signature text with
seed 0x12345678, in lower case hex), the two `FOREACH_*_CALL` lists and the per-entry `#define` lines. Answers the
result of the update: 0, or -1.
"""
function emit_vmi_hdr(st::mkvmi_state, to::String, err)::Int
    tmp = "vmi.tmp"
    out = open(tmp, "w")

    print(out, "/*  File: ", to, "\n\n")
    print(out, "    This file provides a set of defines describing the virtual machine\n")
    print(
        out, "    instructions and their arguments. These are used by other source files\n"
    )
    print(
        out,
        "    to define various attributes and structures. See pl-vmi.h for more details.\n"
    )
    print(out, "\n")
    print(
        out,
        "    Note: this file is generated by ",
        st.program,
        " from ",
        vmi_file,
        ".  DO NOT EDIT"
    )
    print(out, "\n")
    print(out, "*/\n\n")

    print(out, "#ifndef _IN_PL_VMI_H\n")
    print(out, "#error \"Do not include <", to, "> directly! Include \\\"pl-vmi.h\\\"\"\n")
    print(out, "#endif\n\n")

    sig = MurmurHashAligned2(st.syn.synopsis, st.syn.syn_size, 0x12345678)
    print(out, "#define VM_SIGNATURE 0x", string(sig; base=16), "\n")

    for (macro_name, want_vmh) in (("FOREACH_VMI_CALL", false), ("FOREACH_VMH_CALL", true))   # PRINT_LIST
        written = 0
        print(out, "#define ", macro_name, "(sep,f,...)")
        for i in 1:st.vmi_count
            if st.vmi_list[i].is_vmh == want_vmh
                print(
                    out,
                    written > 0 ? " sep()" : "",
                    " f(",
                    st.vmi_list[i].name,
                    ", ## __VA_ARGS__)"
                )
                written += 1
            end
        end
        print(out, "\n")
    end

    print(out, "/* Instruction data */\n\n")

    for i in 1:st.vmi_count
        name = zeros(UInt8, 100)              # char name[100]
        v = st.vmi_list[i]
        cname = push!(Vector{UInt8}(codeunits(v.name)), 0x00)
        print(
            out,
            "#define VMLCASE_",
            v.name,
            "     ",
            _cs_text(mystrlwr(name, cname, 1)),
            "\n"
        )

        if v.is_vmh
            print(
                out,
                "#define VMHDECL_",
                v.name,
                "     ",
                v.name,
                ", ",
                v.argc,
                ", (",
                v.args,
                "), (",
                v.argn::String,
                ")\n"
            )
            print(out, "#define VMHARGNAMES_", v.name, " ", v.argn::String, "\n")
        else
            print(
                out,
                "#define VMIDECL_",
                v.name,
                "     ",
                v.name,
                ", ",
                v.flags::String,
                ", ",
                v.argc,
                ", (",
                v.args,
                ")\n"
            )
            print(out, "#define VMIFLAGS_", v.name, "    ", v.flags::String, "\n")
        end

        print(
            out, "#define VM", v.is_vmh ? 'H' : 'I', "ARGCOUNT_", v.name, " ", v.argc, "\n"
        )
        print(
            out,
            "#define VM",
            v.is_vmh ? 'H' : 'I',
            "ARGTYPES_",
            v.name,
            " ",
            v.args,
            "\n\n"
        )
    end

    close(out)

    return mkvmi_update_file(st, tmp, to, err)
end

# PORT: mkvmi.c main as mkvmi_main
# DIVERGES: `argv` is the vector of strings with the program name first (C: `argc`, `argv`); `err` and `exit_fn` stand
# for `stderr` and `exit`; the answer is the exit code. Of the `load_vmis` result, C ignores it and so does this.
"""
    mkvmi_main(argv, err, exit_fn) -> Int

The program (mkvmi.c `main`): `argv[1]` is the program name; an optional `-v` turns the progress lines on; one more
argument is the directory of `pl-vmi.c` (the path is cut to `PATH_MAX - 1` bytes as `snprintf` does), none means the
current directory. Loads the table, says `Found N VMs and M helpers` when verbose, writes `vmi-metadata.h` in the
current directory and answers 0 when that worked, 1 when it did not.
"""
function mkvmi_main(argv::Vector{String}, err, exit_fn)::Int
    st = mkvmi_state(argv[1], false)
    args = argv[2:end]                        # argc--; argv++

    if length(args) >= 1 && args[1] == "-v"
        args = args[2:end]
        st.verbose = true
    end

    buf = if length(args) >= 1
        _snprintf_trunc(args[1] * "/" * vmi_file, PATH_MAX)
    else
        _snprintf_trunc(vmi_file, PATH_MAX)
    end

    load_vmis(st, buf, err, exit_fn)
    if st.verbose
        err(
            "Found " * string(st.vmi_count - st.vmh_count) * " VMs and " *
            string(st.vmh_count) * " helpers\n"
        )
    end

    if emit_vmi_hdr(st, vmi_hdr, err) == 0
        return 0
    else
        return 1
    end
end

# ORIGINAL (PLAT14): the entry point with the process's own `stderr` and `exit`.
"`mkvmi_main(argv)`: the program with `err` printing to `stderr` and `exit_fn` ending the process."
function mkvmi_main(argv::Vector{String})::Int
    return mkvmi_main(argv, _mkvmi_err, _mkvmi_exit)
end
