# UPSTREAM: swipl-devel packages/xpce/src/ker/name.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class name: texts that exist once, in a hash table of their own. The built-in names (`builtin_names`, BUILTIN_NAME) are in
# h/kernel.jl and h/names.jl. BENCHNAMES is defined (as 0) and asked for with #ifdef, so its functions are part of upstream's build.

"The changing statics of name.c."
mutable struct name_state
    buckets::Int                   # initial size
    names::Int                     # number of names
    name_table::Vector{Union{Nothing, Name}}
    builtins::Int                  # number of builtin names
    shifted::Int
    str_eq_failed::Int
end
const S_name = name_state(2048, 0, Union{Nothing, Name}[], 0, 0, 0)

# PORT: name.c nextBucketSize as nextBucketSize_name
@pce function nextBucketSize_name(n::Int)::Int
    n *= 2

    if n % 2 == 0
        n += 1
    end

    while true
        to = isqrtPCE(n)

        m = 3
        while m <= to
            n % m == 0 && break
            m += 2
        end

        m > to && return n
        n += 2
    end
end

# ── hash-table ────────────────────────────────────────────────────────────────────────

"The value of `size` bytes of `t` from `at` on: the loop of stringHashValue, with C's 32-bit arithmetic."
function _hashbytes(t::AbstractVector{charA}, at::Int, size::Int)::UInt32
    value = UInt32(0)
    shift = 5
    for i in (at + 1):(at + size)
        c = UInt32(t[i])

        c -= UInt32('a')
        value ⊻= c << shift
        shift += 3
        if shift > 24
            shift = 1
        end
    end
    return value
end

# PORT: name.c stringHashValue
"A wide text is hashed by its bytes, as C reads `s_textA` of it."
@pce function stringHashValue(s::PceString)::Int
    value = if isstrW(s)
        _hashbytes(
            reinterpret(charA, s.s_textW), s.offset * sizeof(charW),
            s.s_size * sizeof(charW)
        )
    else
        _hashbytes(s.s_textA, s.offset, s.s_size)
    end

    return Int(value % UInt32(S_name.buckets))
end

# PORT: name.c getHashValueName
@pce function getHashValueName(name::Name)::PceInt
    return toInt(stringHashValue(name.data))
end

# PORT: name.c getBucketValueName
@pce function getBucketValueName(name::Name, bucket::PceInt)::Union{Nothing, Name}
    if valInt(bucket) < S_name.buckets
        return S_name.name_table[valInt(bucket) + 1]
    end

    return nothing
end

# PORT: name.c rehashNames
@pce function rehashNames()::Nothing
    old_table = S_name.name_table

    S_name.buckets = nextBucketSize_name(S_name.buckets)
    @DEBUG NAME_name Cprintf("Rehashing names ... ")
    S_name.name_table = Vector{Union{Nothing, Name}}(nothing, S_name.buckets)

    S_name.names = 0
    for nm in old_table
        nm === nothing || insertName(nm)
    end

    @DEBUG NAME_name Cprintf("done\n")
end

# PORT: name.c insertName
@pce function insertName(name::Name)::Nothing
    if 5 * S_name.names > 3 * S_name.buckets
        rehashNames()
    end

    table = S_name.name_table
    nm = stringHashValue(name.data)
    while table[nm + 1] !== nothing
        if (nm += 1) == S_name.buckets
            nm = 0
        end
    end

    table[nm + 1] = name
    S_name.names += 1
end

# PORT: name.c deleteName
"""
Deletion algorithm from Donald E. Knuth, "The Art of Computer Programming", Volume 3 page 527.
"""
@pce function deleteName(name::Name)::Nothing
    table = S_name.name_table
    i = stringHashValue(name.data)

    while table[i + 1] !== nothing && table[i + 1] != name
        if (i += 1) == S_name.buckets
            i = 0
        end
    end
    @pceassert table[i + 1] !== nothing

    table[i + 1] = nothing             # R1
    j = i

    while true
        if (i += 1) == S_name.buckets  # R2
            i = 0
        end

        nm = table[i + 1]
        if nm === nothing              # R3
            S_name.names -= 1
            return nothing
        end

        r = stringHashValue(nm.data)
        if (i >= r && r > j) || (r > j && j > i) || (j > i && i >= r)
            continue
        end

        table[j + 1] = nm
        table[i + 1] = nothing         # R1 and to R2
        j = i
    end
end

# PORT: name.c initNamesPass1
"The built-in names are static objects: from here on `isAddress` knows them, and their texts have a length."
@pce function initNamesPass1()::Nothing
    for name in builtin_names
        allocRange(name, structsize(Name))
        str_inithdr(name.data, false)
        name.data.s_size = length(name.data.s_textA)
    end
end

# PORT: name.c initNamesPass2
@pce function initNamesPass2()::Nothing
    S_name.buckets = nextBucketSize_name(S_name.buckets)    # initialise to first valid value
    S_name.name_table = Vector{Union{Nothing, Name}}(nothing, S_name.buckets)

    for name in builtin_names
        initHeaderObj(name, GD.ClassName)
        registerName(name)
        createdObject(name, NAME_new)
    end

    S_name.builtins = length(builtin_names)

    @DEBUG_BOOT checkNames(true)
end

# ── check consistency ─────────────────────────────────────────────────────────────────

# PORT: name.c checkNames
@pce function checkNames(prt::Bool)::Nothing
    cnt = 0

    S_name.shifted = 0

    for n in 0:(S_name.buckets - 1)
        name = S_name.name_table[n + 1]

        if name !== nothing
            cnt += 1
            @pceassert isProperObject(name)
            @pceassert isName(name)    # checks F_ISNAME
            @pceassert classOfObject(name) == GD.ClassName
            @pceassert isProtectedObj(name)
            @pceassert name.data.s_text !== nothing
            @pceassert getLookupName(nothing, name) == name
        end
    end

    if prt
        Cprintf(
            "%d names in %d buckets. %d shifts\n", S_name.names, S_name.buckets,
            S_name.shifted
        )
    end

    @pceassert cnt == S_name.names
end

# ── create/convert ────────────────────────────────────────────────────────────────────

# PORT: name.c initialiseName
@pce function initialiseName(n::Name, value::CharArray)::status
    initialiseCharArray(CharArray(n), value)

    if GD.inBoot
        return registerName(n)
    else
        return qadSendv(n, NAME_register, 0, PceAny[])
    end
end

# PORT: name.c unlinkName
@pce function unlinkName(n::Name)::status
    pceAssert(0, "0", @__FILE__, @__LINE__)     # names cannot be unlinked!
    return FAIL
end

# PORT: name.c registerName
@pce function registerName(n::Name)::status
    insertName(n)
    setFlag(n, F_PROTECTED | F_ISNAME)

    return SUCCEED
end

# PORT: name.c getLookupName
@pce function getLookupName(
    class::Union{Nothing, Class}, value::CharArray
)::Union{Nothing, Name}
    hashkey = stringHashValue(value.data)

    while (name = S_name.name_table[hashkey + 1]) !== nothing
        if str_eq(name.data, value.data)
            return name
        end

        S_name.shifted += 1            # debugging
        if (hashkey += 1) == S_name.buckets
            hashkey = 0
        end
    end

    return nothing
end

# PORT: name.c getConvertName
@pce function getConvertName(ctx::PceAny, val::PceAny)::Union{Nothing, Name}
    if instanceOfObject(val, GD.ClassCharArray)
        ca = CharArray(val)

        return StringToName(ca.data)
    else
        s = toCharp(val)
        s === nothing && return nothing
        return CtoName(s)
    end
end

# PORT: name.c getModifyName
@pce function getModifyName(n::Name, n2::Name)::Union{Nothing, Name}
    if (name = getLookupName(GD.ClassName, n2)) !== nothing
        return name
    end

    return newObject(GD.ClassName, n2)
end

# PORT: name.c getCopyName
@pce function getCopyName(n::Name)::Name
    return n
end

# ── modifying names ───────────────────────────────────────────────────────────────────

# PORT: name.c isBuiltInName
"The built-in names lie one behind the other in static storage, as the elements of C's array."
@pce function isBuiltInName(n::Name)::Bool
    base = instance(builtin_names[1]).address
    return base <= instance(n).address < base + S_name.builtins * structsize(Name)
end

# PORT: name.c ValueName
@pce function ValueName(n::Name, val::CharArray)::status
    @DEBUG NAME_name Cprintf("Converting %s --> ", strName(n))

    if (existing = getLookupName(classOfObject(n), val)) !== nothing
        if existing != n
            return errorPce(n, NAME_nameAlreadyExists)
        end
        return SUCCEED
    end

    deleteName(n)
    if !isBuiltInName(n)
        str_unalloc(n.data)
    end
    str_cphdr(n.data, val.data)
    str_alloc(n.data)
    str_ncpy(n.data, 0, val.data, 0, val.data.s_size)
    insertName(n)

    @DEBUG NAME_name Cprintf("%s\n", strName(n))

    return SUCCEED
end

# PORT: name.c syntaxName
@pce function syntaxName(n::Name, casemap::Name, ws::PceInt)::status
    s = n.data
    size = s.s_size

    for i in 0:(size - 1)
        c = str_fetch(s, i)

        if iswupper(c) || c == UInt32('%') || c == UInt32('.')
            return SUCCEED
        end
    end

    str = StringObj(newObject(GD.ClassString, GD.name_procent_s, n)::instance)
    upcaseString(str)
    if notDefault(ws)
        s = str.data
        size = s.s_size

        for i in 0:(size - 1)
            if str_fetch(s, i) == GD.syntax.word_separator % uchar_t
                str_store(s, i, valInt(ws) % uchar_t)
            end
        end
    end

    @TRY ValueName(n, str)

    return doneObject(str)
end

# PORT: name.c forNamePce
@pce function forNamePce(pce::Pce, code::Code)::status
    a = Name[nm for nm in S_name.name_table if nm !== nothing]    # the table might change: copy

    for nm in a
        if !forwardCodev(code, 1, PceAny[nm])
            return FAIL
        end
    end

    return SUCCEED
end

# ── raw modifications ─────────────────────────────────────────────────────────────────

# PORT: name.c getCapitaliseName
@pce function getCapitaliseName(n::Name)::Union{Nothing, Name}
    return getCapitaliseCharArray(CharArray(n))
end

# PORT: name.c GetLabelNameName
@pce function GetLabelNameName(n::Name)::Union{Nothing, Name}
    return qadGetv(n, NAME_labelName, 0, PceAny[])
end

# PORT: name.c getDeleteSuffixName
@pce function getDeleteSuffixName(n::Name, suffix::Name)::Union{Nothing, Name}
    return getDeleteSuffixCharArray(CharArray(n), CharArray(suffix))
end

# ── C-conversions ─────────────────────────────────────────────────────────────────────

"Wide text whose characters are all < 256 as narrow text, or `nothing`: the loops at the start of StringToName."
function _canonical(s::PceString)::Union{Nothing, PceString}
    txt = @view s.s_textW[(s.offset + 1):(s.offset + s.s_size)]
    any(>(0xff), txt) && return nothing
    s2 = PceString()
    str_inithdr(s2, false)
    s2.s_size = s.s_size
    s2.s_textA = Vector{charA}(txt)
    return s2
end

# PORT: name.c StringToName
"""
Note that the encoding of a name is canonical. I.e. iff all characters are < 256, it is an ISO Latin-1 string and otherwise it
is a wide character string.
"""
@pce function StringToName(s::PceString)::Union{Nothing, Name}
    if s.s_iswide
        s2 = _canonical(s)
        s2 === nothing || (s = s2)
    end

    hashkey = stringHashValue(s)
    while (namep = S_name.name_table[hashkey + 1]) !== nothing
        if str_eq(namep.data, s)
            return namep
        else
            S_name.str_eq_failed += 1
        end
        if (hashkey += 1) == S_name.buckets
            hashkey = 0
        end
    end

    if GD.inBoot
        name = Name(alloc(structsize(Name)))
        initHeaderObj(name, GD.ClassName)

        str_cphdr(name.data, s)
        str_alloc(name.data)
        str_ncpy(name.data, 0, s, 0, s.s_size)
        registerName(name)
        createdObject(name, NAME_new)
        return name
    else
        scratch = StringToScratchCharArray(s)
        rval::PceAny = nothing

        @ServiceMode PCE_EXEC_SERVICE rval = newObject(GD.ClassName, scratch)

        doneScratchCharArray(scratch)
        return rval
    end
end

# PORT: name.c CtoKeyword
"C asks `islower` and `toupper` of the C library, with the byte as a signed `char`."
@pce function CtoKeyword(s::String)::Name
    if GD.syntax.uppercase
        buf = Vector{charA}(codeunits(s))

        for (q, b) in enumerate(buf)
            c = Cint(b % Int8)
            if (@ccall islower(c::Cint)::Cint) != 0
                buf[q] = (@ccall toupper(c::Cint)::Cint) % charA
            elseif b == UInt8('_')
                buf[q] = GD.syntax.word_separator % charA
            end
        end

        return CtoName(String(buf))
    end

    return CtoName(s)
end

# ── analysis ──────────────────────────────────────────────────────────────────────────

# PORT: name.c GetBucketsName
@pce function GetBucketsName(name::Name)::PceInt
    return toInt(S_name.buckets)
end

# PORT: name.c GetBenchName
@pce function GetBenchName(name::Name, count::PceInt)::PceInt
    cnt = valInt(count)

    S_name.str_eq_failed = 0

    while true
        for n in 0:(S_name.buckets - 1)
            if (nm = S_name.name_table[n + 1]) !== nothing
                if cnt > 0
                    cnt -= 1
                    StringToName(nm.data)
                else
                    return toInt(S_name.str_eq_failed)
                end
            end
        end
    end
end

# ── class declaration ─────────────────────────────────────────────────────────────────

# Type declarations

# PORT: name.c T_syntax as T_syntax_name
const T_syntax_name = String["{uppercase}", "char"]

# Instance Variables

# PORT: name.c var_name
const var_name = nothing

# Send Methods

# PORT: name.c send_name
const send_name = senddecl[
    SM(
        NAME_initialise, 1, "text=char_array", initialiseName,
        DEFAULT, "Create a name from name"
    ),
    SM(
        NAME_unlink, 0, nothing, unlinkName,
        DEFAULT, "Trap error"
    ),
    SM(
        NAME_equal, 1, "any", equalObject,
        NAME_compare, "Test if names represent same text"
    ),
    SM(
        NAME_Value, 1, "char_array", ValueName,
        NAME_internal, "Modify name, preserving identity"
    ),
    SM(
        NAME_syntax, 2, T_syntax_name, syntaxName,
        NAME_internal, "Upcase and map word separator"
    ),
    SM(
        NAME_register, 0, nothing, registerName,
        NAME_oms, "Register in unique table"
    )
]

# Get Methods

# PORT: name.c get_name
const get_name = getdecl[
    GM(
        NAME_copy, 0, "name", nothing, getCopyName,
        DEFAULT, "The name itself"
    ),
    GM(
        NAME_modify, 1, "name", "char_array", getModifyName,
        DEFAULT, "Lookup or create argument name"
    ),
    GM(
        NAME_convert, 1, "name", "any", getConvertName,
        NAME_conversion, "Convert `text-convertable'"
    ),
    GM(
        NAME_lookup, 1, "name", "char_array", getLookupName,
        NAME_oms, "Perform lookup in current name-table"
    ),
    GM(
        NAME_Bench, 1, "int", "int", GetBenchName,
        NAME_statistics, "Lookup text of this name <n> times"
    ),
    GM(
        NAME_Buckets, 0, "int", nothing, GetBucketsName,
        NAME_statistics, "Number of buckets in name-table"
    ),
    GM(
        NAME_bucketValue, 1, "name", "0..", getBucketValueName,
        NAME_statistics, "Name at indicated bucket"
    ),
    GM(
        NAME_hashValue, 0, "int", nothing, getHashValueName,
        NAME_statistics, "Its hash-value"
    )
]

# Resources

# PORT: name.c rc_name
const rc_name = nothing

# Class Declaration

# PORT: name.c name_termnames
const name_termnames = Name[NAME_value]

# PORT: name.c name_decls
const name_decls = ClassDecl(var_name, send_name, get_name, rc_name, 1, name_termnames)

# PORT: name.c makeClassName
@pce function makeClassName(class::Class)::status
    declareClass(class, name_decls)

    cloneStyleClass(class, NAME_none)

    return SUCCEED
end
