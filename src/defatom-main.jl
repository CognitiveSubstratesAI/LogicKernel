# UPSTREAM: swipl-devel src/defatom.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2008-2018, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# allow-new-artifact: a port of the pin's src/defatom.c `update_file` and `main`, read from the pin (git show 18168e62) for this file
#
# THE ATOM TABLE GENERATOR (defatom.c), PLAT14: `main` reads `ATOMS` (lines `A<id> "<text>"` and `F<id> <arity>`) and
# writes `pl-atom.ih`, `pl-atom.ic`, `pl-funct.ih` and `pl-funct.ic` through four `*.tmp` files, each moved onto its target
# by `update_file` only when the text differs. `cmp_file` (the line-by-line comparison) is another piece of the same
# C file (src/defatom.jl); the two functions here take the comparison as an argument `cmp`, and the entry point without
# one passes it that `cmp_file`.
#
# A C STRING is a NUL-terminated `Vector{UInt8}`, as in src/mkvmi.jl, and `sscanf` is written out for the two formats
# the program uses (`_sscanf_atom`, `_sscanf_functor`), byte by byte in the C locale: `isspace` is space and
# `\t \n \v \f \r`, a `%s` skips white space and takes a run of the other bytes, `%[^"]` takes at least one byte that
# is not a quote (white space and newlines included) and skips nothing.
#
# DIVERGES (PLAT14): the file-scope `verbose` is an argument. `stderr` is the argument `err` and `argv` the vector of
# strings with the program name first. The files are those of the current directory, as in C. A file that does
# not open throws a `SystemError` here.
# `char buf[256]` is read with `fgets`, 255 bytes a chunk: a longer line is several chunks, each counted as a line
# and dispatched on its own first byte, as C does. `PATH_MAX` is the kernel's (src/os/pl-files.jl).

# ORIGINAL (PLAT14): libc's `isspace` in the C locale, on one byte.
"`isspace(c)` in the C locale: space, tab, newline, vertical tab, form feed and carriage return."
function _c_isspace(c::UInt8)::Bool
    return c == 0x20 || (c >= 0x09 && c <= 0x0d)
end

# ORIGINAL (PLAT14): the `%s` conversion of `sscanf`: leading white space is skipped, then a run of bytes that are not white space.
"""
    _sscanf_word(buf, i) -> (Int, Vector{UInt8})

`%s` over the C string `buf` from index `i`: the index after the word and the word; the word is empty when the string
ends first (`sscanf` then has an input failure).
"""
function _sscanf_word(buf::Vector{UInt8}, i::Int)::Tuple{Int, Vector{UInt8}}
    while buf[i] != 0x00 && _c_isspace(buf[i])
        i += 1
    end
    j = i
    while buf[j] != 0x00 && !_c_isspace(buf[j])
        j += 1
    end

    return (j, buf[i:(j - 1)])
end

# ORIGINAL (PLAT14): `sscanf(buf, "A%s \"%[^\"]\"", id, str)` of defatom.c main, whose result is the number of conversions stored.
"""
    _sscanf_atom(buf) -> (Int, Vector{UInt8}, Vector{UInt8})

`sscanf(buf, "A%s \\"%[^\\"]\\"", id, str)` over the C string `buf` (its first byte is the `A`): the count of conversions
stored (0, 1 or 2) and the two strings. The count is 2 as soon as `%[^"]` has taken one byte: the closing quote of the
format is not tested, so a text without one is accepted up to the end of the buffer.
"""
function _sscanf_atom(buf::Vector{UInt8})::Tuple{Int, Vector{UInt8}, Vector{UInt8}}
    none = UInt8[]
    (i, id) = _sscanf_word(buf, 2)                # A%s
    if isempty(id)
        return (0, none, none)
    end
    while buf[i] != 0x00 && _c_isspace(buf[i])    # the blank of the format: any white space, also none
        i += 1
    end
    if buf[i] != UInt8('"')                       # the opening quote
        return (1, id, none)
    end
    i += 1
    j = i                                         # %[^"]: at least one byte
    while buf[j] != 0x00 && buf[j] != UInt8('"')
        j += 1
    end
    if j == i
        return (1, id, none)
    end

    return (2, id, buf[i:(j - 1)])
end

# ORIGINAL (PLAT14): `sscanf(buf, "F%s%d", id, &arity)` of defatom.c main.
"""
    _sscanf_functor(buf) -> (Int, Vector{UInt8}, Int32)

`sscanf(buf, "F%s%d", id, &arity)` over the C string `buf` (its first byte is the `F`): the count of conversions stored
(0, 1 or 2), the word and the number. `%d` skips white space, takes an optional sign and at least one decimal digit; a
number outside the `long` range saturates (`strtol`) and the `int` that is stored is its low 32 bits.
"""
function _sscanf_functor(buf::Vector{UInt8})::Tuple{Int, Vector{UInt8}, Int32}
    (i, id) = _sscanf_word(buf, 2)                # F%s
    if isempty(id)
        return (0, id, Int32(0))
    end
    while buf[i] != 0x00 && _c_isspace(buf[i])    # %d skips white space
        i += 1
    end
    neg = false
    if buf[i] == UInt8('+') || buf[i] == UInt8('-')
        neg = buf[i] == UInt8('-')
        i += 1
    end
    if !(buf[i] >= UInt8('0') && buf[i] <= UInt8('9'))
        return (1, id, Int32(0))
    end
    mag = UInt128(0)
    while buf[i] >= UInt8('0') && buf[i] <= UInt8('9')
        mag = min(mag * 10 + UInt128(buf[i] - UInt8('0')), UInt128(1) << 64)
        i += 1
    end
    lim = UInt128(1) << 63
    v = if neg
        mag >= lim ? typemin(Int64) : -Int64(mag)
    else
        mag >= lim ? typemax(Int64) : Int64(mag)
    end

    return (2, id, v % Int32)
end

# ORIGINAL (PLAT14): `printf`'s `%-12s`: the text padded with blanks on the right to 12 bytes.
"`%-12s`: `s` followed by blanks up to 12 bytes (a longer text stays whole)."
function _ljust12(s::String)::String
    return s * " "^max(0, 12 - ncodeunits(s))
end

# PORT: defatom.c update_file as defatom_update_file
# DIVERGES: `verbose` is an argument, `fprintf(stderr, ...)` a call of `err`, and `cmp_file` the argument `cmp` (the
# comparison is another piece of defatom.c). The name is `defatom_update_file`: mkvmi.c has a function of the same name.
"""
    defatom_update_file(verbose, from, to, cmp, err) -> Int

Replace `to` by `from` only when `cmp(from, to)` is not 0 (defatom.c `update_file`): equal removes `from`, with
the line `TAB TO: no change` (the C text) on `err` when verbose; otherwise removes `to`, says `TAB TO: updated` and renames `from` onto `to`.
The answer is the `remove` or `rename` result: 0, or -1.
"""
function defatom_update_file(verbose::Bool, from::String, to::String, cmp, err)::Int
    if cmp(from, to) == 0
        if verbose
            err("\t" * to * ": no change\n")
        end

        return _c_remove(from)
    else
        _c_remove(to)
        if verbose
            err("\t" * to * ": updated\n")
        end

        return _c_rename(from, to)
    end
end

# PORT: defatom.c main as defatom_main
# DIVERGES: see the header: `argv` is the vector of strings (program name first), `err` stands for `stderr`, the
# comparison is the argument `cmp`, a file that does not open throws, and the answer is the exit code.
"""
    defatom_main(argv, err, cmp) -> Int

The program (defatom.c `main`): an optional `-v` turns the progress lines on; exactly one more argument is the directory
of `ATOMS`, any other number means `ATOMS` in the current directory. Writes `pl-atom.ih` (`#define ATOM_ID MK_ATOM(n)`
with the number counting from 1 for the empty atom), `pl-atom.ic` (`ATOM("text"),`), `pl-funct.ih`
(`#define FUNCTOR_IDARITY MK_FUNCTOR(n, arity)`) and `pl-funct.ic` (`FUNCTOR(ATOM_ID, arity),`) through the four `.tmp`
files; lines starting with `#`, CR or LF are skipped, every other line that does not start with `A` or `F` too, and a
line of either kind that does not scan is `ERROR: ATOMS:LINE: syntax error` on `err`. With no error the four files
are updated, an error of that step counting as one. Answers 1 when there was an error, else 0.
"""
function defatom_main(argv::Vector{String}, err, cmp)::Int
    atom = 1
    functor = 1
    line = 0
    errors = 0
    verbose = false
    args = argv[2:end]                            # argc--; argv++

    if length(args) >= 1 && args[1] == "-v"
        args = args[2:end]
        verbose = true
    end

    atom_defs = if length(args) == 1
        _snprintf_trunc(args[1] * "/" * "ATOMS", PATH_MAX)
    else
        _snprintf_trunc("ATOMS", PATH_MAX)
    end

    aic = open("pl-atom.ic.tmp", "w")
    aih = open("pl-atom.ih.tmp", "w")
    fic = open("pl-funct.ic.tmp", "w")
    fih = open("pl-funct.ih.tmp", "w")

    print(aih, "#define ATOM_ MK_ATOM(", atom, ")\n")
    atom += 1
    print(aic, "ATOM(\"\"),\n")

    fd = open(atom_defs, "r")
    while (l = _fgets(fd, 256)) !== nothing
        buf = push!(l, 0x00)
        line += 1

        c = buf[1]
        if c == UInt8('#')
            continue
        elseif c == UInt8('A')
            (n, id, str) = _sscanf_atom(buf)

            if n == 2
                print(aih, "#define ATOM_", _ljust12(String(id)), " MK_ATOM(", atom, ")\n")
                atom += 1
                print(aic, "ATOM(\"", String(str), "\"),\n")
            else
                err("ERROR: ATOMS:" * string(line) * ": syntax error\n")
                errors += 1
            end

            continue
        elseif c == UInt8('F')
            (n, id, arity) = _sscanf_functor(buf)

            if n == 2
                name = String(copy(id)) * string(arity)
                print(
                    fih,
                    "#define FUNCTOR_",
                    _ljust12(name),
                    " MK_FUNCTOR(",
                    functor,
                    ", ",
                    arity,
                    ")\n"
                )
                functor += 1
                print(fic, "FUNCTOR(ATOM_", String(id), ", ", arity, "),\n")
            else
                err("ERROR: ATOMS:" * string(line) * ": syntax error\n")
                errors += 1
            end

            continue
        elseif c == UInt8('\r') || c == UInt8('\n')
            continue
        end
    end

    close(fd)
    close(aic)
    close(aih)
    close(fic)
    close(fih)

    if errors == 0
        errors += defatom_update_file(verbose, "pl-atom.ic.tmp", "pl-atom.ic", cmp, err)
        errors += defatom_update_file(verbose, "pl-atom.ih.tmp", "pl-atom.ih", cmp, err)
        errors += defatom_update_file(verbose, "pl-funct.ic.tmp", "pl-funct.ic", cmp, err)
        errors += defatom_update_file(verbose, "pl-funct.ih.tmp", "pl-funct.ih", cmp, err)
    end

    return errors != 0 ? 1 : 0
end

# ORIGINAL (PLAT14): the entry point with defatom.c's `cmp_file` (src/defatom.jl) and the process's `stderr`.
"`defatom_main(argv)`: the program with `cmp_file` as the comparison and `err` printing to `stderr`."
function defatom_main(argv::Vector{String})::Int
    return defatom_main(argv, _mkvmi_err, cmp_file)
end
