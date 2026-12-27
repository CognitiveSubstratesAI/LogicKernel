# UPSTREAM: swipl-devel packages/ltx2htm/psfile.c @ b98007b75290
# CLASS: code
# COPYRIGHT: Copyright (c)  1997-2011, University of Amsterdam
#
# S13LTX: get_ps_parameters/3, the Encapsulated PostScript reader of library(latex2html)'s foreign module `tex`.
# `install_ps` is what tex.c's `install_tex` (tex_install.jl) calls, so `use_foreign_library(foreign(tex))` binds it.

# PORT: psfile.c MAXLINE as _PS_MAXLINE
"The bytes of psfile.c's line buffer."
const _PS_MAXLINE = 10240

# PORT: psfile.c substr as _ps_substr
# DIVERGES: the search stays within the line: a line without `sub` answers false.
"Does `line` hold `sub` (psfile.c `substr`)?"
_ps_substr(line::String, sub::String)::Bool = occursin(sub, line)

# ORIGINAL (S13LTX): C `fgets` into a buffer of `_PS_MAXLINE` bytes, and the string as C reads it (to the first NUL).
"The next piece of `io`: through the newline, at most `_PS_MAXLINE - 1` bytes; `nothing` at the end of the file."
function _ps_fgets(io::IO)::Union{Nothing, String}
    eof(io) && return nothing
    buf = UInt8[]
    while length(buf) < _PS_MAXLINE - 1 && !eof(io)
        b = read(io, UInt8)
        push!(buf, b)
        b == UInt8('\n') && break
    end
    z = findfirst(==(0x00), buf)
    z === nothing || resize!(buf, z - 1)
    return String(buf)
end

# ORIGINAL (S13LTX): the `sscanf` format of psfile.c's `pl_get_ps_parameters`, `"%%%%BoundingBox: %lf %lf %lf %lf"`, as a
# pattern: each `%` and each number may follow white space; a number is what `strtod` takes, read whole.
# The bounding box line: its four numbers.
const _PS_BOUNDING_BOX = let
    ws = raw"[ \t\n\x0b\f\r]*"
    num = raw"((?>[+-]?(?i:0x(?:[0-9a-f]+(?:\.[0-9a-f]*)?|\.[0-9a-f]+)(?:p[+-]?[0-9]+)?|(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:e[+-]?[0-9]+)?|inf(?:inity)?|nan)))"
    Regex("^" * ws * "%" * ws * "%BoundingBox:" * (ws * num)^4)
end

# ORIGINAL (S13LTX): the `sscanf(...) == 4` test of psfile.c's `pl_get_ps_parameters`.
"The four numbers of a `%%BoundingBox:` line, or `nothing`."
function _ps_bounding_box(line::String)::Union{Nothing, NTuple{4, Float64}}
    m = match(_PS_BOUNDING_BOX, line)
    m === nothing && return nothing
    return ntuple(i -> parse(Float64, something(m.captures[i])), Val(4))
end

# PORT: psfile.c pl_get_ps_parameters as pl_get_ps_parameters3_va
# DIVERGES: an empty file answers as a file with no bounding box.
"`get_ps_parameters(+File, -Type, -BoundingBox)`: `eps` or `ps` of the first line, and the `bb/4` of the file."
function pl_get_ps_parameters3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    chars = PL_get_chars(ld, PL__t0, CVT_ALL)
    if chars === nothing
        PL_warning(gd, ld, "get_ps_parameters/3: invalid filename")
        return FFALSE
    end
    fname = String(copy(chars))
    fd = try
        open(fname, "r")
    catch e
        e isa SystemError || e isa ArgumentError || rethrow()
        PL_warning(gd, ld, "get_ps_parameters/3: could not open " * fname)
        return FFALSE
    end
    try
        s = _ps_fgets(fd)
        if s !== nothing
            type = _ps_substr(s, "EPSF") ? "eps" : "ps"
            PL_unify_atom_chars(ld, PL__t0 + 1, codeunits(type)) || return FFALSE
        end
        while s !== nothing
            box = _ps_bounding_box(s)
            if box !== nothing
                bb4 = PL_new_functor(ld, mk_sym(T, :bb), 4)
                ok = PL_unify_term(
                    gd, ld, PL__t0 + 2, PL_FUNCTOR, bb4, PL_FLOAT, box[1], PL_FLOAT, box[2],
                    PL_FLOAT, box[3], PL_FLOAT, box[4]
                )
                return ok ? FTRUE : FFALSE
            end
            s = _ps_fgets(fd)
        end
    finally
        close(fd)
    end
    PL_warning(gd, ld, "get_ps_parameters/3: could not find %%BoundingBox in " * fname)
    return FFALSE
end

# ORIGINAL (S13LTX): the `PL_register_foreign` call of `install_ps`, as the table src/pl-ext.jl binds.
"The predicates `install_ps` registers."
const psfile_extension = (
    PL_extension("get_ps_parameters", 3, pl_get_ps_parameters3_va, PL_FA_VARARGS),
)

# PORT: psfile.c install_ps
# DIVERGES: binds each predicate into `m` at `_EXT_PSFILE_FIRST + k` (src/pl-ext.jl).
"Register `get_ps_parameters/3` in the module `m` (psfile.c `install_ps`)."
function install_ps(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(psfile_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_PSFILE_FIRST + k, e.flags)
    end
    return nothing
end
