# UPSTREAM: swipl-devel packages/ltx2htm/tex.c @ b98007b75290
# CLASS: code
# COPYRIGHT: Copyright (c)  1997-2023, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/ltx2htm/tex.c C port (Phase 1), lines 1-850: the input stack, the character classes and the
# command and environment tables; the file is at the pin
#
# S13TEX1: the reader of tex.c (`openInputFile` to `getCommand`), `error` and `warn`, and the five predicates of the
# tables. The records and statics are tex_types.jl. `install_tex` (tex_install.jl) registers them.
#
# DIVERGES (file-wide):
#   1. The functions take `ld`; the statics are `GD.tex` (tex_types.jl, header 1).
#   2. Unlike upstream, a byte of 128 or more is always classified as its unsigned value (LC).
#   3. Reading past the end of a string answers 0 (the NUL); a command line is read up to its first NUL.

# ORIGINAL (S13TEX1): C's `EOF`.
const _TEX_EOF = -1

# ORIGINAL (S13TEX1): the statics of the database `ld` belongs to.
@inline _tex(ld::PL_local_data)::tex_statics = _query_gd(ld).tex

		 #*******************************
		 #*   CHARACTER CLASSIFICATION  *
		 #*******************************

# PORT: tex.c EF as _TEX_EF
const _TEX_EF = 0x00             # end-of-file
# PORT: tex.c SP as _TEX_SP
const _TEX_SP = 0x01             # space
# PORT: tex.c SC as _TEX_SC
const _TEX_SC = 0x02             # start line comment (%)
# PORT: tex.c BG as _TEX_BG
const _TEX_BG = 0x03             # begin group ({)
# PORT: tex.c EG as _TEX_EG
const _TEX_EG = 0x04             # end group (})
# PORT: tex.c MM as _TEX_MM
const _TEX_MM = 0x05             # math-mode delimiter ($)
# PORT: tex.c TD as _TEX_TD
const _TEX_TD = 0x06             # Table delimiter (&)
# PORT: tex.c NB as _TEX_NB
const _TEX_NB = 0x07             # Non-breaking space (~)
# PORT: tex.c CM as _TEX_CM
const _TEX_CM = 0x08             # command (\)
# PORT: tex.c PU as _TEX_PU
const _TEX_PU = 0x09             # punctuation
# PORT: tex.c DI as _TEX_DI
const _TEX_DI = 0x0a             # digit
# PORT: tex.c BQ as _TEX_BQ
const _TEX_BQ = 0x0b             # back quote (`)
# PORT: tex.c SQ as _TEX_SQ
const _TEX_SQ = 0x0c             # single quote (')
# PORT: tex.c LC as _TEX_LC
const _TEX_LC = 0x0d             # lower-case letter
# PORT: tex.c UC as _TEX_UC
const _TEX_UC = 0x0e             # uppercase letter

# PORT: tex.c char_type as _TEX_CHAR_TYPE
# Entry `c + 2` is the class of the byte `c`; the first entry is EOF's.
const _TEX_CHAR_TYPE = let
    EF, SP, SC, BG, EG, MM, TD, NB, CM, PU, DI, BQ, SQ, LC, UC =
        _TEX_EF, _TEX_SP, _TEX_SC, _TEX_BG, _TEX_EG, _TEX_MM, _TEX_TD, _TEX_NB, _TEX_CM,
        _TEX_PU, _TEX_DI, _TEX_BQ, _TEX_SQ, _TEX_LC, _TEX_UC
    UInt8[
        #= EOF =# EF,
        EF, SP, SP, SP, SP, SP, SP, SP, SP, SP, SP, SP, SP, SP, SP, SP,   # 0-15
        SP, SP, SP, SP, SP, SP, SP, SP, SP, SP, SP, SP, SP, SP, SP, SP,   # 16-31
        SP, PU, PU, PU, MM, SC, TD, SQ, PU, PU, PU, PU, PU, PU, PU, PU,   # 32-47
        DI, DI, DI, DI, DI, DI, DI, DI, DI, DI, PU, PU, PU, PU, PU, PU,   # 48-63
        PU, UC, UC, UC, UC, UC, UC, UC, UC, UC, UC, UC, UC, UC, UC, UC,   # 64-79
        UC, UC, UC, UC, UC, UC, UC, UC, UC, UC, UC, PU, CM, PU, PU, UC,   # 80-95
        BQ, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC,   # 96-111
        LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, BG, PU, EG, NB, SP,   # 112-127
        fill(LC, 128)...                                                  # 128-255
    ]
end

# PORT: tex.c CharType as _tex_CharType
@inline _tex_CharType(c::Int)::UInt8 = _TEX_CHAR_TYPE[c + 2]
# PORT: tex.c isspace as _tex_isspace
@inline _tex_isspace(c::Int)::Bool = _tex_CharType(c) == _TEX_SP
# PORT: tex.c isdigit as _tex_isdigit
@inline _tex_isdigit(c::Int)::Bool = _tex_CharType(c) == _TEX_DI
# PORT: tex.c isalnum as _tex_isalnum
@inline _tex_isalnum(c::Int)::Bool = _tex_CharType(c) >= _TEX_LC
# PORT: tex.c wbreak as _tex_wbreak
@inline _tex_wbreak(c::Int)::Bool = _tex_CharType(c) <= _TEX_CM   # breaks a word
# PORT: tex.c isbegingroup as _tex_isbegingroup
@inline _tex_isbegingroup(c::Int)::Bool = _tex_CharType(c) == _TEX_BG
# PORT: tex.c iscommand as _tex_iscommand
@inline _tex_iscommand(c::Int)::Bool = _tex_CharType(c) == _TEX_CM

# ORIGINAL (S13TEX1): `line[i]` of a C string, the NUL at and beyond its end (file header, 3).
@inline _tex_at(line::Vector{UInt8}, i::Int)::Int = i <= length(line) ? Int(line[i]) : 0

# ORIGINAL (S13TEX1): the bytes of a C string: up to the first NUL.
function _tex_cstr(s::Vector{UInt8})::Vector{UInt8}
    z = findfirst(==(TEX_EOS), s)
    return z === nothing ? s : s[1:(z - 1)]
end

		 #*******************************
		 #*            INPUT            *
		 #*******************************

# PORT: tex.c openInputFile as _tex_openInputFile
# A directory opens and reads as an empty file (C `fopen`, then `getc` fails).
"Open `name` and make it the current input; `nothing` when it cannot be opened."
function _tex_openInputFile(ld::PL_local_data, name::String)::Union{Nothing, input}
    tx = _tex(ld)
    bytes = try
        isdir(name) ? UInt8[] : read(name)
    catch e
        e isa SystemError || e isa ArgumentError || e isa Base.IOError || rethrow()
        return nothing
    end
    i = input(TEX_INPUT_FILE, 1, name, tx.curin, bytes, 0)
    tx.curin = i
    return i
end

# PORT: tex.c openInputString as _tex_openInputString
function _tex_openInputString(ld::PL_local_data, str::String)::input
    tx = _tex(ld)
    i = input(TEX_INPUT_STRING, 1, str, tx.curin, Vector{UInt8}(codeunits(str)), 0)
    tx.curin = i
    return i
end

# PORT: tex.c closeInput as _tex_closeInput
function _tex_closeInput(ld::PL_local_data, i::input)::Nothing
    _tex(ld).curin = i.parent
    return nothing
end

# PORT: tex.c texfile as _tex_texfile
"The name of the current input: that of the nearest file."
function _tex_texfile(ld::PL_local_data)::String
    curin = _tex(ld).curin
    if curin !== nothing
        i = curin
        while i !== nothing && i.type == TEX_INPUT_STRING
            i = i.parent
        end
        i !== nothing && i.type == TEX_INPUT_FILE && return i.name
        return curin.name
    end
    return "no input"
end

# PORT: tex.c texline as _tex_texline
"The line number in the nearest file; -1 without an input."
function _tex_texline(ld::PL_local_data)::Int
    curin = _tex(ld).curin
    if curin !== nothing
        i = curin
        offset = 0
        while i !== nothing && i.type == TEX_INPUT_STRING
            offset += i.lineno - 1
            i = i.parent
        end
        i !== nothing && i.type == TEX_INPUT_FILE && return i.lineno + offset
        return curin.lineno
    end
    return -1
end

# PORT: tex.c mygetc as _tex_mygetc
# A string ends at its first NUL; bytes of 128 and more are opaque UTF-8 lead and continuation bytes.
"The next byte of `fd`, or `_TEX_EOF`."
function _tex_mygetc(fd::input)::Int
    c = _TEX_EOF
    if fd.pos < length(fd.stream)
        c = Int(fd.stream[fd.pos + 1])
        if fd.type == TEX_INPUT_STRING && c == 0
            c = _TEX_EOF
        else
            fd.pos += 1
        end
    end
    c == Int('\n') && (fd.lineno += 1)
    return c
end

# PORT: tex.c myungetc as _tex_myungetc
# The caller gives back the byte it read last, so stepping back is the push.
function _tex_myungetc(c::Int, fd::input)::Nothing
    c != _TEX_EOF && (fd.pos -= 1)
    c == Int('\n') && (fd.lineno -= 1)
    return nothing
end

# PORT: tex.c myfgets as _tex_myfgets
"A line of at most `size - 1` bytes, through its newline; `nothing` at the end."
function _tex_myfgets(size::Int, fd::input)::Union{Nothing, Vector{UInt8}}
    s = UInt8[]
    while true
        c = _tex_mygetc(fd)
        if c == _TEX_EOF
            isempty(s) && return nothing
            return s
        elseif c == Int('\n')
            push!(s, UInt8(c))
            return s
        end
        push!(s, UInt8(c))
        length(s) >= size - 1 && return s
    end
end

		 #*******************************
		 #*           STRINGS           *
		 #*******************************

# PORT: tex.c stringHashValue as _tex_stringHashValue
# `char` is signed: a byte of 128 or more enters sign-extended.
function _tex_stringHashValue(t::Vector{UInt8}, buckets::Int)::Int
    value = UInt32(0)
    shift = UInt32(5)
    for b in t
        b == TEX_EOS && break
        c = reinterpret(UInt32, Int32(reinterpret(Int8, b)))
        c -= UInt32('a')
        value ⊻= c << (shift & 0xf)
        shift ⊻= c
    end
    return Int((value ⊻ (value >> 16)) % UInt32(buckets))
end

# PORT: tex.c save_string as _tex_save_string
_tex_save_string(s::AbstractVector{UInt8})::String = String(Vector{UInt8}(s))

		 #*******************************
		 #*      COMMAND REGISTRY       *
		 #*******************************

# PORT: tex.c lookupCommand as _tex_lookupCommand
# DIVERGES: unlike upstream, the fallback of a white space name to " " is not taken for " " itself: an undeclared " "
# is NULL.
function _tex_lookupCommand(ld::PL_local_data, name::Vector{UInt8})::Union{Nothing, cmd_descr}
    v = _tex_stringHashValue(name, TEX_CMD_HASH_SIZE)
    c = _tex(ld).cmd_table[v + 1]
    while c !== nothing
        codeunits(c.name) == name && return c
        c = c.next
    end
    if length(name) == 1 && _tex_isspace(Int(name[1])) && name[1] != UInt8(' ')
        return _tex_lookupCommand(ld, UInt8[UInt8(' ')])
    end
    return nothing
end

# PORT: tex.c newCommand as _tex_newCommand
# A command declared before keeps its lines and function.
function _tex_newCommand(ld::PL_local_data, name::Vector{UInt8})::cmd_descr
    table = _tex(ld).cmd_table
    v = _tex_stringHashValue(name, TEX_CMD_HASH_SIZE)
    c = table[v + 1]
    while c !== nothing
        if codeunits(c.name) == name
            c.flags = 0
            c.arg_count = 0
            c.arguments = cmd_arg[]
            return c
        end
        c = c.next
    end
    c = cmd_descr(
        _tex_save_string(name), 0, cmd_arg[], 0, 0, 0, TEXF_NONE, nothing, table[v + 1]
    )
    table[v + 1] = c
    return c
end

# PORT: tex.c lookupEnvironment as _tex_lookupEnvironment
function _tex_lookupEnvironment(
    ld::PL_local_data, name::Vector{UInt8}
)::Union{Nothing, env_descr}
    v = _tex_stringHashValue(name, TEX_ENV_HASH_SIZE)
    e = _tex(ld).env_table[v + 1]
    while e !== nothing
        codeunits(e.name) == name && return e
        e = e.next
    end
    return nothing
end

# PORT: tex.c newEnvironment as _tex_newEnvironment
function _tex_newEnvironment(ld::PL_local_data, name::Vector{UInt8})::env_descr
    table = _tex(ld).env_table
    v = _tex_stringHashValue(name, TEX_ENV_HASH_SIZE)
    e = table[v + 1]
    while e !== nothing
        if codeunits(e.name) == name
            e.flags = 0
            e.arg_count = 0
            e.arguments = cmd_arg[]
            return e
        end
        e = e.next
    end
    e = env_descr(_tex_save_string(name), 0, cmd_arg[], 0, TEXF_NONE, nothing, table[v + 1])
    table[v + 1] = e
    return e
end

# PORT: tex.c skipBanks as _tex_skipBanks
# The macro advances a pointer; here it answers the advanced position.
function _tex_skipBanks(line::Vector{UInt8}, s::Int)::Int
    while _tex_isspace(_tex_at(line, s))
        s += 1
    end
    return s
end

		 #*******************************
		 #*            ERRORS           *
		 #*******************************

# PORT: tex.c error as _tex_error
# DIVERGES: `exit(1)` is `throw(tex_exit(1))` (tex_types.jl).
"Print the fatal error `eno` on the error stream and throw `tex_exit`."
function _tex_error(ld::PL_local_data, eno::Int, file::String, line::Int)::Union{}
    err = Serror(ld)::IOSTREAM
    Sdprintf(err, "[TeX tokeniser: %s:%d: %s]\n", file, line, TEX_ERROR_STRINGS[eno + 1])
    if eno == TEX_ERR_RUNAWAY_ARGUMENT || eno == TEX_ERR_RUNAWAY_MATH
        arg = codeunits(_tex(ld).texarg)
        Sdprintf(err, "Start: \"%s\"\n", String(arg[1:min(length(arg), 49)]))
    end
    throw(tex_exit(1))
end

# PORT: tex.c warn as _tex_warn
function _tex_warn(ld::PL_local_data, eno::Int, file::String, line::Int)::Nothing
    Sdprintf(
        Serror(ld)::IOSTREAM, "WARNING: %s:%d: %s\n", file, line, TEX_ERROR_STRINGS[eno + 1]
    )
    return nothing
end

		 #*******************************
		 #*      COMMAND SPECS          *
		 #*******************************

# PORT: tex.c active_list as _TEX_ACTIVE_LIST
# The NULL entry that ends the C array is the end of the tuple.
const _TEX_ACTIVE_LIST = (
    active("verb", TEXF_CMD_VERB),
    active("begin", TEXF_CMD_BEGIN),
    active("end", TEXF_CMD_END),
    active("item", TEXF_CMD_NORMAL),
    active("prolog", TEXF_CMD_PROLOG),
    active("verbatim", TEXF_ENV_VERBATIM),
    active("list", TEXF_ENV_NORMAL),
    active("float", TEXF_ENV_NORMAL)
)

# PORT: tex.c lookupFunction as _tex_lookupFunction
"The code of the function `name`; a name that is none is the fatal error `ERR_UNDEF_FUNCTION`."
function _tex_lookupFunction(ld::PL_local_data, name::String)::Int
    for a in _TEX_ACTIVE_LIST
        name == a.name && return a._function
    end
    _tex_error(ld, TEX_ERR_UNDEF_FUNCTION, _tex_texfile(ld), _tex_texline(ld))
end

# PORT: tex.c parseArgSpec as _tex_parseArgSpec
# DIVERGES: `char **line` is the position `s` in `line`, answered with the count; unlike upstream,
# `args` has no limit of MAXCMDARGS entries.
function _tex_parseArgSpec(
    ld::PL_local_data, fname::String, lineno::Int, line::Vector{UInt8}, s::Int,
    args::Vector{cmd_arg}
)::Tuple{Int, Int}
    nargs = 0
    s = _tex_skipBanks(line, s)
    while true
        c = _tex_at(line, s)
        if c == Int('[') || c == Int('{')
            arg = cmd_arg(0)
            close = c == Int('[') ? Int(']') : Int('}')
            if _tex_at(line, s + 2) != close
                _tex_warn(ld, TEX_ERR_BAD_ARG_SPEC, fname, lineno)
                return (-1, s)
            end
            c == Int('[') && (arg.flags |= TEX_CA_OPTIONAL)
            t = _tex_at(line, s + 1)
            if t == Int('+')
                arg.flags |= TEX_CA_TEXT
            elseif t == Int('d')
                arg.flags |= TEX_CA_DIM
            elseif t != Int('-')
                _tex_warn(ld, TEX_ERR_BAD_ARG_SPEC, fname, lineno)
                return (-1, s)
            end
            push!(args, arg)
            nargs += 1
            s += 3
        else
            return (nargs, _tex_skipBanks(line, s))
        end
    end
end

# PORT: tex.c parseFuncSpec as _tex_parseFuncSpec
# Answers the code, the position and the name; without `=` it answers `TEXF_NONE`, the position given and no name.
# DIVERGES: unlike upstream, the name has no limit of MAXFUNC bytes.
function _tex_parseFuncSpec(
    ld::PL_local_data, line::Vector{UInt8}, pos::Int
)::Tuple{Int, Int, Union{Nothing, String}}
    s = _tex_skipBanks(line, pos)
    _tex_at(line, s) != Int('=') && return (TEXF_NONE, pos, nothing)
    s += 1
    b = UInt8[]
    while _tex_isalnum(_tex_at(line, s))
        push!(b, line[s])
        s += 1
    end
    s = _tex_skipBanks(line, s)
    fname = _tex_save_string(b)
    return (_tex_lookupFunction(ld, fname), s, fname)
end

# PORT: tex.c parseEnvSpec as _tex_parseEnvSpec
# `s` is the position of the `{`.
function _tex_parseEnvSpec(
    ld::PL_local_data, fname::String, lineno::Int, line::Vector{UInt8}, s::Int
)::Bool
    s += 1
    f = s
    while _tex_isalnum(_tex_at(line, s))
        s += 1
    end
    e = _tex_newEnvironment(ld, line[f:(s - 1)])
    if _tex_at(line, s) == Int('*')             # \begin{figure*}
        e.flags |= TEX_CMD_MODIFY
        s += 1
    end
    s = _tex_skipBanks(line, s)
    if _tex_at(line, s) != Int('}')             # check for }
        _tex_warn(ld, TEX_ERR_BAD_ENV_SPEC, fname, lineno)
        return false
    end
    s += 1
    args = cmd_arg[]
    e.arg_count, s = _tex_parseArgSpec(ld, fname, lineno, line, s, args)
    e.arg_count < 0 && return false
    e.arguments = args
    if _tex_at(line, s) == Int('=')             # =function
        e._function, s, e.fname = _tex_parseFuncSpec(ld, line, s)
        s = _tex_skipBanks(line, s)
    end
    if _tex_at(line, s) != 0 && _tex_at(line, s) != Int('%')
        _tex_warn(ld, TEX_ERR_BAD_COMMAND_SPEC, fname, lineno)
        return false
    end
    return true
end

# PORT: tex.c parseCommandSpec as _tex_parseCommandSpec
function _tex_parseCommandSpec(
    ld::PL_local_data, fname::String, lineno::Int, line::Vector{UInt8}
)::Bool
    s = 1
    while _tex_isspace(_tex_at(line, s))
        s += 1
    end
    c0 = _tex_at(line, s)
    (c0 == Int('%') || c0 == 0) && return true  # comment-line
    if c0 == Int('{')                           # environment
        return _tex_parseEnvSpec(ld, fname, lineno, line, s)
    elseif c0 == Int('\\')                      # normal command
        s += 1
        f = s
        if _tex_isalnum(_tex_at(line, s))
            while _tex_isalnum(_tex_at(line, s))
                s += 1
            end
        else
            s += 1
        end
        c = _tex_newCommand(ld, _tex_cstr(line[f:min(s - 1, length(line))]))
        s = _tex_skipBanks(line, s)             # spaces after command
        if _tex_at(line, s) == Int('*')         # modified
            c.flags |= TEX_CMD_MODIFY
            s += 1
        end
        args = cmd_arg[]
        c.arg_count, s = _tex_parseArgSpec(ld, fname, lineno, line, s, args)
        c.arg_count < 0 && return false
        c.arguments = args
        if _tex_at(line, s) == Int('=')         # associate function
            c._function, s, c.fname = _tex_parseFuncSpec(ld, line, s)
        end
        if _tex_isdigit(_tex_at(line, s))       # pre-lines
            c.pre_lines = _tex_at(line, s) - Int('0')
            s = _tex_skipBanks(line, s + 1)
        elseif _tex_at(line, s) == Int('%')
            c.pre_lines = TEX_PRE_COMMENT       # %\n
            s = _tex_skipBanks(line, s + 1)
        end
        if _tex_isdigit(_tex_at(line, s))       # post-lines
            c.post_lines = _tex_at(line, s) - Int('0')
            s = _tex_skipBanks(line, s + 1)
        end
        if _tex_at(line, s) != 0 && _tex_at(line, s) != Int('%')
            _tex_warn(ld, TEX_ERR_BAD_COMMAND_SPEC, fname, lineno)
            return false
        end
        return true
    end
    _tex_warn(ld, TEX_ERR_BAD_COMMAND_SPEC, fname, lineno)
    return false
end

# PORT: tex.c parseCmdSpecs as _tex_parseCmdSpecs
# The input is closed also when a line throws `tex_exit` (upstream's process has ended then).
"Declare the commands and environments of the file `fname`; `false` when it cannot be opened."
function _tex_parseCmdSpecs(ld::PL_local_data, fname::String)::Bool
    fd = _tex_openInputFile(ld, fname)
    if fd === nothing
        _tex_warn(ld, TEX_ERR_NOCMD_SPECS, fname, 0)
        return false
    end
    try
        l = 0
        while true
            line = _tex_myfgets(TEX_MAXCMD, fd)
            line === nothing && break
            l += 1
            _tex_parseCommandSpec(ld, fname, l, _tex_cstr(line))
        end
    finally
        _tex_closeInput(ld, fd)
    end
    return true
end

		 #*******************************
		 #*        PARSING STUFF        *
		 #*******************************

# PORT: tex.c getCommand as _tex_getCommand
# Answers the name in place of filling `buf`; at the end of the input it is the byte 0xff (upstream stores `(char)EOF`).
"The name of the command after a `\\`: letters, or one other byte; at most `size - 2` letters."
function _tex_getCommand(ld::PL_local_data, fd::input, size::Int)::String
    buf = UInt8[]
    size -= 1                                   # room for EOS
    c = _tex_mygetc(fd)
    if _tex_isalnum(c)                          # \blabla
        while true
            size -= 1
            size <= 0 &&
                _tex_error(ld, TEX_ERR_CMD_TOO_LONG, _tex_texfile(ld), _tex_texline(ld))
            push!(buf, UInt8(c))
            c = _tex_mygetc(fd)
            _tex_isalnum(c) || break
        end
        _tex_myungetc(c, fd)
    else                                        # \"
        push!(buf, c % UInt8)
    end
    return String(buf)
end

		 #*******************************
		 #*    PROLOG CONNECTION        *
		 #*******************************

# PORT: tex.c pl_tex_command_property as pl_tex_command_property3_va
"`tex_command_property(+Name, -PreLines, -PostLines)`."
function pl_tex_command_property3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    cname = PL_get_atom_chars(ld, PL__t0)
    if cname !== nothing
        cmd = _tex_lookupCommand(ld, _tex_cstr(cname))
        if cmd !== nothing &&
            PL_unify_integer(ld, PL__t0 + 1, cmd.pre_lines) &&
            PL_unify_integer(ld, PL__t0 + 2, cmd.post_lines)
            return FTRUE
        end
    end
    return FFALSE
end

# PORT: tex.c pl_tex_read_commands as pl_tex_read_commands1_va
"`tex_read_commands(+File)`: declare the commands of `File`."
function pl_tex_read_commands1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    name = PL_get_chars(ld, PL__t0, CVT_ALL)
    if name !== nothing && _tex_parseCmdSpecs(ld, String(copy(_tex_cstr(name))))
        return FTRUE
    end
    return FFALSE
end

# PORT: tex.c pl_tex_declare as pl_tex_declare1_va
"`tex_declare(+Spec)`: declare one command or environment."
function pl_tex_declare1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = PL_get_chars(ld, PL__t0, CVT_ALL)
    if s !== nothing &&
        _tex_parseCommandSpec(ld, "tex_declare/1", 0, Vector{UInt8}(_tex_cstr(s)))
        return FTRUE
    end
    return FFALSE
end

# PORT: tex.c pl_tex_environment_function as pl_tex_environment_function2_va
"`tex_environment_function(+Environment, -Function)`."
function pl_tex_environment_function2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = PL_get_atom_chars(ld, PL__t0)
    if s !== nothing
        e = _tex_lookupEnvironment(ld, _tex_cstr(s))
        if e !== nothing
            fname = e.fname
            fname === nothing && return FFALSE
            ok = PL_unify_atom_chars(ld, PL__t0 + 1, codeunits(fname))
            return ok ? FTRUE : FFALSE
        end
    end
    return FFALSE
end

# PORT: tex.c pl_tex_command_function as pl_tex_command_function2_va
"`tex_command_function(+Command, -Function)`."
function pl_tex_command_function2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = PL_get_atom_chars(ld, PL__t0)
    if s !== nothing
        c = _tex_lookupCommand(ld, _tex_cstr(s))
        if c !== nothing
            fname = c.fname
            fname === nothing && return FFALSE
            ok = PL_unify_atom_chars(ld, PL__t0 + 1, codeunits(fname))
            return ok ? FTRUE : FFALSE
        end
    end
    return FFALSE
end
