# UPSTREAM: swipl-devel packages/xpce/src/txt/syntax.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

"The changing statics of syntax.c."
mutable struct syntax_state
    SyntaxTables::HashTable        # @syntax_tables
    syntax_state() = new()
end
const S_syntax = syntax_state()

# FLAGS_SIZE(t) and CONTEXT_SIZE(t) are the sizes in bytes of the two tables of `valInt(t->size)` elements.

# PORT: syntax.c initialiseSyntaxTable
# SYNC: 11.1.0 xpce 01798d3b0
@pce function initialiseSyntaxTable(t::SyntaxTable, name::Name, def::SyntaxTable)::status
    isDefault(name) && (name = NIL)

    if notDefault(def)
        flags = def.table
        context = def.context
        @assign t sentence_end def.sentence_end
        @assign t paragraph_end def.paragraph_end
        @assign t qq_start def.qq_start
        @assign t qq_end def.qq_end
        @assign t language def.language
        @assign t line_comment def.line_comment
        if isNil(def.keywords)
            @assign t keywords NIL
        else
            @assign t keywords getCopyVector(def.keywords)
        end
        @assign t keyword_case_sensitive def.keyword_case_sensitive
    else
        flags = char_flags
        context = char_context
        @assign t sentence_end newObject(GD.ClassRegex, CtoName("[.?!]\\s"))
        @assign t paragraph_end newObject(GD.ClassRegex, CtoName("\\s*\n"))
        @assign t qq_start NIL
        @assign t qq_end NIL
        @assign t language NIL
        @assign t line_comment NIL
        @assign t keywords NIL
        @assign t keyword_case_sensitive ON
    end

    @assign t name name
    @assign t size toInt(256)

    t.table = (flags::Vector{UInt16})[1:valInt(t.size)]
    t.context = (context::Vector{UInt8})[1:valInt(t.size)]

    notNil(name) && appendHashTable(S_syntax.SyntaxTables, name, t)

    return SUCCEED
end

# PORT: syntax.c swapBytesTable
"The type flags are stored with the high byte first; nothing to do where the machine has it so."
@pce function swapBytesTable(t::SyntaxTable)::Nothing
    if ENDIAN_BOM == 0x04030201
        t.table .= bswap.(t.table)
    end
end

# PORT: syntax.c storeSyntaxTable
@pce function storeSyntaxTable(t::SyntaxTable, file::FileObj)::status
    @TRY storeSlotsObject(t, file)
    swapBytesTable(t)
    flags = collect(reinterpret(UInt8, t.table))
    Sfwrite(flags, 1, length(flags), file.fd)
    swapBytesTable(t)
    Sfwrite(t.context, 1, length(t.context), file.fd)

    return SUCCEED
end

# PORT: syntax.c loadSyntaxTable
@pce function loadSyntaxTable(t::SyntaxTable, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(t, fd, def)

    flags = zeros(UInt8, sizeof(UInt16) * valInt(t.size))
    context = zeros(UInt8, valInt(t.size))
    Sfread(flags, 1, length(flags), fd)
    Sfread(context, 1, length(context), fd)
    t.table = collect(reinterpret(UInt16, flags))
    t.context = context

    swapBytesTable(t)

    return SUCCEED
end

# PORT: syntax.c getLookupSyntaxTable
@pce function getLookupSyntaxTable(ctx::PceAny, name::Name)::Union{Nothing, SyntaxTable}
    return getMemberHashTable(S_syntax.SyntaxTables, name)
end

# PORT: syntax.c getConvertSyntaxTable
@pce function getConvertSyntaxTable(ctx::PceAny, name::Name)::Union{Nothing, SyntaxTable}
    (t = getLookupSyntaxTable(ctx, name)) !== nothing && return t

    return answerObject(GD.ClassSyntaxTable, name)
end

# PORT: syntax.c unlinkSyntaxTable
@pce function unlinkSyntaxTable(t::SyntaxTable)::status
    if t.table !== nothing
        t.table = nothing
    end
    if t.context !== nothing
        t.context = nothing
    end

    notNil(t.name) && deleteHashTable(S_syntax.SyntaxTables, t.name)

    return SUCCEED
end

# PORT: syntax.c copySyntaxTable
@pce function copySyntaxTable(t1::SyntaxTable, t2::SyntaxTable)::status
    unlinkSyntaxTable(t1)

    @assign t1 size t2.size

    t1.table = copy(t2.table)
    t1.context = copy(t2.context)

    return SUCCEED
end

# PORT: syntax.c nameToCode
@pce function nameToCode(name::Name)::UInt16
    if name == NAME_uppercaseLetter
        return UC
    elseif name == NAME_lowercaseLetter
        return LC
    elseif name == NAME_digit
        return DI
    elseif name == NAME_wordSeparator
        return WS
    elseif name == NAME_symbol
        return SY
    elseif name == NAME_openBracket
        return OB
    elseif name == NAME_closeBracket
        return CB
    elseif name == NAME_endOfLine
        return EL
    elseif name == NAME_whiteSpace
        return BL
    elseif name == NAME_stringQuote
        return QT
    elseif name == NAME_punctuation
        return PU
    elseif name == NAME_endOfString
        return EB
    elseif name == NAME_commentStart
        return CS
    elseif name == NAME_commentEnd
        return CE
    elseif name == NAME_letter
        return UC | LC
    elseif name == NAME_word
        return UC | LC | DI | WS | SY
    elseif name == NAME_layout
        return EL | BL
    else
        return 0x0000
    end
end

# PORT: syntax.c syntaxSyntaxTable
@pce function syntaxSyntaxTable(
    t::SyntaxTable, chr::PceInt, kind::Name, context::PceInt
)::status
    c = valInt(chr) + 1
    (t.table::Vector{UInt16})[c] = nameToCode(kind)
    (t.context::Vector{UInt8})[c] = isDefault(context) ? 0x00 : valInt(context) % UInt8

    if notDefault(context)
        c2 = valInt(context) + 1
        if kind == NAME_openBracket
            (t.table::Vector{UInt16})[c2] = CB
            (t.context::Vector{UInt8})[c2] = valInt(chr) % UInt8
        elseif kind == NAME_closeBracket
            (t.table::Vector{UInt16})[c2] = OB
            (t.context::Vector{UInt8})[c2] = valInt(chr) % UInt8
        elseif kind == NAME_commentStart
            (t.table::Vector{UInt16})[c2] = CS
            (t.context::Vector{UInt8})[c] = 0x01
            (t.context::Vector{UInt8})[c2] = 0x02
        elseif kind == NAME_commentEnd
            (t.table::Vector{UInt16})[c2] = CE
            (t.context::Vector{UInt8})[c] = 0x04
            (t.context::Vector{UInt8})[c2] = 0x08
        end
    end

    return SUCCEED
end

# PORT: syntax.c addSyntaxSyntaxTable
@pce function addSyntaxSyntaxTable(
    t::SyntaxTable, chr::PceInt, kind::Name, context::PceInt
)::status
    c = valInt(chr) + 1
    (t.table::Vector{UInt16})[c] |= nameToCode(kind)

    if notDefault(context)
        c2 = valInt(context) + 1
        if kind == NAME_openBracket
            (t.table::Vector{UInt16})[c2] = CB
            (t.context::Vector{UInt8})[c2] = valInt(chr) % UInt8
            (t.context::Vector{UInt8})[c] = valInt(context) % UInt8
        elseif kind == NAME_closeBracket
            (t.table::Vector{UInt16})[c2] = OB
            (t.context::Vector{UInt8})[c2] = valInt(chr) % UInt8
            (t.context::Vector{UInt8})[c] = valInt(context) % UInt8
        elseif kind == NAME_commentStart
            (t.table::Vector{UInt16})[c2] |= CS
            (t.context::Vector{UInt8})[c] |= 0x01
            (t.context::Vector{UInt8})[c2] |= 0x02
        elseif kind == NAME_commentEnd
            (t.table::Vector{UInt16})[c2] |= CE
            (t.context::Vector{UInt8})[c] |= 0x04
            (t.context::Vector{UInt8})[c2] |= 0x08
        else
            (t.context::Vector{UInt8})[c] |= valInt(context) % UInt8
        end
    end

    return SUCCEED
end

# PORT: syntax.c contextSyntaxTable
@pce function contextSyntaxTable(t::SyntaxTable, chr::PceInt, context::PceInt)::status
    (t.context::Vector{UInt8})[valInt(chr) + 1] =
        isDefault(context) ? 0x00 : valInt(context) % UInt8

    return SUCCEED
end

# PORT: syntax.c getContextSyntaxTable
@pce function getContextSyntaxTable(t::SyntaxTable, chr::PceInt)::PceInt
    if (t.context::Vector{UInt8})[valInt(chr) + 1] != 0
        return toInt((t.context::Vector{UInt8})[valInt(chr) + 1])
    end

    return nothing
end

# PORT: syntax.c getSyntaxSyntaxTable
@pce function getSyntaxSyntaxTable(t::SyntaxTable, chr::PceInt)::PceAny
    argv = PceAny[]
    code = (t.table::Vector{UInt16})[valInt(chr) + 1]

    code & UC != 0 && push!(argv, NAME_uppercaseLetter)
    code & LC != 0 && push!(argv, NAME_lowercaseLetter)
    code & DI != 0 && push!(argv, NAME_digit)
    code & WS != 0 && push!(argv, NAME_wordSeparator)
    code & SY != 0 && push!(argv, NAME_symbol)
    code & OB != 0 && push!(argv, NAME_openBracket)
    code & CB != 0 && push!(argv, NAME_closeBracket)
    code & EL != 0 && push!(argv, NAME_endOfLine)
    code & BL != 0 && push!(argv, NAME_whiteSpace)
    code & QT != 0 && push!(argv, NAME_stringQuote)
    code & PU != 0 && push!(argv, NAME_punctuation)
    code & EB != 0 && push!(argv, NAME_endOfString)
    code & CS != 0 && push!(argv, NAME_commentStart)
    code & CE != 0 && push!(argv, NAME_commentEnd)

    argc = length(argv)
    if argc == 0
        return nothing
    elseif argc == 1
        return argv[1]
    else
        return answerObjectv(GD.ClassChain, argc, argv)
    end
end

# PORT: syntax.c hasSyntaxSyntaxTable
@pce function hasSyntaxSyntaxTable(t::SyntaxTable, chr::PceInt, name::Name)::status
    tischtype(t, valInt(chr), nameToCode(name)) && return SUCCEED

    return FAIL
end

"C's `CtoName(buf)` for a `char buf[]` of these characters and a 0."
function _bufname(chars::Int...)::Name
    bytes = UInt8[]
    for c in chars
        c == 0 && break
        push!(bytes, c % UInt8)
    end
    return CtoName(String(bytes))
end

# PORT: syntax.c getCommentStartSyntax
@pce function getCommentStartSyntax(t::SyntaxTable, len::PceInt)::Union{Nothing, Name}
    if isDefault(len) || len == ONE
        for i in 0:(valInt(t.size) - 1)
            tiscommentstart(t, i) && return _bufname(i)
        end
    else
        for i1 in 0:(valInt(t.size) - 1)
            if tiscommentstart1(t, i1)
                for i2 in 0:(valInt(t.size) - 1)
                    tiscommentstart2(t, i2) && return _bufname(i1, i2)
                end
            end
        end
    end

    return nothing
end

# PORT: syntax.c getCommentEndSyntax
@pce function getCommentEndSyntax(t::SyntaxTable, len::PceInt)::Union{Nothing, Name}
    if isDefault(len) || len == ONE
        for i in 0:(valInt(t.size) - 1)
            tiscommentend(t, i) && return _bufname(i)
        end
    else
        for i1 in 0:(valInt(t.size) - 1)
            if tiscommentend1(t, i1)
                for i2 in 0:(valInt(t.size) - 1)
                    tiscommentend2(t, i2) && return _bufname(i1, i2)
                end
            end
        end
    end

    return nothing
end

# PORT: syntax.c keywordsSyntaxTable
@pce function keywordsSyntaxTable(t::SyntaxTable, keywords::PceVector)::status
    if isNil(keywords)
        @assign t keywords keywords
    else
        v2 = getCopyVector(keywords)
        cmp = newObject(GD.ClassObtain, Arg(1), NAME_compare, Arg(2))
        sendPCE(v2, NAME_sort, cmp)
        freeObject(cmp)
        @assign t keywords v2
    end

    return SUCCEED
end

# PORT: syntax.c makeClassSyntaxTable
@pce function makeClassSyntaxTable(class::Class)::status
    defineType(
        "syntax_name",
        "{uppercase_letter,lowercase_letter,digit,word_separator," *
        "symbol,open_bracket,close_bracket,end_of_line,white_space," *
        "string_quote,punctuation,end_of_string," *
        "comment_start,comment_end," *
        "letter,word,layout}"
    )

    sourceClass(class, SendFunc(makeClassSyntaxTable), @__FILE__)

    localClass(class, NAME_name, NAME_name, "name*", NAME_get, "Name of this syntax table")
    localClass(class, NAME_size, NAME_storage, "int", NAME_get, "Size of the table")
    localClass(
        class, NAME_sentenceEnd, NAME_syntax, "regex", NAME_both,
        "Regular expression for end of sentence"
    )
    localClass(
        class, NAME_paragraphEnd, NAME_syntax, "regex", NAME_both,
        "Regular expression for end of paragraph"
    )
    localClass(
        class, NAME_quasiQuotationStart, NAME_syntax, "name*", NAME_both,
        "Starts a quasi quotation"
    )
    localClass(
        class, NAME_quasiQuotationEnd, NAME_syntax, "name*", NAME_both,
        "Ends a quasi quotation"
    )
    localClass(
        class, NAME_language, NAME_syntax, "name*", NAME_both, "Enable language tweaks"
    )
    localClass(
        class, NAME_lineComment, NAME_syntax, "name*", NAME_both,
        "Possible multi-character line comment start"
    )
    localClass(
        class, NAME_keywords, NAME_syntax, "vector*", NAME_get, "Ordered set of keywords"
    )
    localClass(
        class, NAME_keywordCaseSensitive, NAME_syntax, "bool", NAME_both,
        "Whether or not to match keywords case sensitive"
    )
    localClass(class, NAME_table, NAME_storage, "alien:ushort *", NAME_none, "Type-flags")
    localClass(
        class, NAME_context, NAME_storage, "alien:char *", NAME_none, "Context information"
    )

    termClass(class, "syntax_table", 1, NAME_name)
    setLoadStoreFunctionClass(class, SendFunc(loadSyntaxTable), SendFunc(storeSyntaxTable))
    saveStyleClass(class, NAME_external)
    cloneStyleClass(class, NAME_none)

    sendMethod(
        class, NAME_initialise, DEFAULT, 2,
        "name=[name]*", "prototype=[syntax_table]",
        "Create name and default table",
        SendFunc(initialiseSyntaxTable)
    )
    sendMethod(
        class, NAME_unlink, DEFAULT, 0,
        "Free alien tables",
        SendFunc(unlinkSyntaxTable)
    )
    sendMethod(
        class, NAME_copy, NAME_copy, 1, "syntax_table",
        "Copy contents of argument table",
        SendFunc(copySyntaxTable)
    )
    sendMethod(
        class, NAME_syntax, NAME_syntax, 3,
        "character=char", "category=syntax_name", "context=[char]",
        "Modify syntax entry for char",
        SendFunc(syntaxSyntaxTable)
    )
    sendMethod(
        class, NAME_addSyntax, NAME_syntax, 3,
        "character=char", "category=syntax_name", "context=[char]",
        "Add syntax-type for char",
        SendFunc(addSyntaxSyntaxTable)
    )
    sendMethod(
        class, NAME_hasSyntax, NAME_test, 2,
        "character=char", "category=syntax_name",
        "Test if char has syntax",
        SendFunc(hasSyntaxSyntaxTable)
    )
    sendMethod(
        class, NAME_context, NAME_syntax, 2,
        "character=char", "context=char",
        "Set context for character",
        SendFunc(contextSyntaxTable)
    )
    sendMethod(
        class, NAME_keywords, NAME_syntax, 1, "vector*",
        "Set set of keywords",
        SendFunc(keywordsSyntaxTable)
    )

    getMethod(
        class, NAME_context, NAME_syntax, "context=char", 1,
        "character=char",
        "Context character for char",
        GetFunc(getContextSyntaxTable)
    )
    getMethod(
        class, NAME_syntax, NAME_syntax, "category=name|chain", 1,
        "character=char",
        "Syntax for given character",
        GetFunc(getSyntaxSyntaxTable)
    )
    getMethod(
        class, NAME_lookup, NAME_oms, "syntax_table", 1, "name",
        "Lookup in @syntax_tables",
        GetFunc(getLookupSyntaxTable)
    )
    getMethod(
        class, NAME_convert, NAME_conversion, "syntax_table", 1, "name",
        "Convert table-name into table",
        GetFunc(getConvertSyntaxTable)
    )
    getMethod(
        class, NAME_commentStart, NAME_syntax, "name", 1, "[1..2]",
        "Name holding 1- or 2 character comment-start sequence",
        GetFunc(getCommentStartSyntax)
    )
    getMethod(
        class, NAME_commentEnd, NAME_syntax, "name", 1, "[1..2]",
        "Name holding 1- or 2 character comment-end sequence",
        GetFunc(getCommentEndSyntax)
    )

    S_syntax.SyntaxTables = globalObject(NAME_syntaxTables, GD.ClassHashTable)
    GD.DefaultSyntaxTable = globalObject(NAME_defaultSyntaxTable, class, NAME_default)

    return SUCCEED
end

# ── TABLES ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: syntax.c syntax_spec_code
"Char --> syntax (for \\sC regex)."
const syntax_spec_code = UInt16[
    # regex support
    # ^@  ^A  ^B  ^C  ^D  ^E  ^F  ^G  ^H  ^I  ^J  ^K  ^L  ^M  ^N  ^O    0-15
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    # ^P  ^Q  ^R  ^S  ^T  ^U  ^V  ^W  ^X  ^Y  ^Z  ^[  ^\  ^]  ^^  ^_   16-31
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    # sp   !   "   #   $   %   &   '   (   )   *   +   ,   -   .   /   32-47
    BL | EL, 0, QT, 0, 0, 0, 0, 0, OB, CB, 0, 0, 0, SY, PU, 0,
    #  0   1   2   3   4   5   6   7   8   9   :   ;   <   =   >   ?   48-63
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, CS, 0, CE, 0,
    #  @   A   B   C   D   E   F   G   H   I   J   K   L   M   N   O   64-79
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    #  P   Q   R   S   T   U   V   W   X   Y   Z   [   \   ]   ^   _   80-95
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, WS,
    #  `   a   b   c   d   e   f   g   h   i   j   k   l   m   n   o   96-111
    0, 0, 0, 0, DI, 0, 0, 0, 0, 0, 0, 0, LC, 0, EL, 0,
    #  p   q   r   s   t   u   v   w   x   y   z   {   |   }   ~  ^?   112-127
    0, 0, 0, 0, 0, UC, 0, AN, 0, 0, 0, 0, 0, 0, 0, 0,
    # 128-255
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
]

# PORT: syntax.c XL
const XL = UC | XD
# PORT: syntax.c xl
const xl = LC | XD

# PORT: syntax.c char_flags
const char_flags = UInt16[
    # ^@  ^A  ^B  ^C  ^D  ^E  ^F  ^G  ^H  ^I  ^J  ^K  ^L  ^M  ^N  ^O    0-15
    EB, CT, CT, CT, CT, CT, CT, CT, CT, BL, EL, CT, BL, BL, CT, CT,
    # ^P  ^Q  ^R  ^S  ^T  ^U  ^V  ^W  ^X  ^Y  ^Z  ^[  ^\  ^]  ^^  ^_   16-31
    CT, CT, CT, CT, CT, CT, CT, CT, CT, CT, CT, CT, CT, CT, CT, CT,
    # sp   !   "   #   $   %   &   '   (   )   *   +   ,   -   .   /   32-47
    BL, PU, QT, PU, PU, PU, PU, QT, OB, CB, PU, PU, PU, PU, PU, PU,
    #  0   1   2   3   4   5   6   7   8   9   :   ;   <   =   >   ?   48-63
    DI, DI, DI, DI, DI, DI, DI, DI, DI, DI, PU, PU, PU, PU, PU, PU,
    #  @   A   B   C   D   E   F   G   H   I   J   K   L   M   N   O   64-79
    PU, XL, XL, XL, XL, XL, XL, UC, UC, UC, UC, UC, UC, UC, UC, UC,
    #  P   Q   R   S   T   U   V   W   X   Y   Z   [   \   ]   ^   _   80-95
    UC, UC, UC, UC, UC, UC, UC, UC, UC, UC, UC, OB, PU, CB, PU, WS,
    #  `   a   b   c   d   e   f   g   h   i   j   k   l   m   n   o   96-111
    QT, xl, xl, xl, xl, xl, xl, LC, LC, LC, LC, LC, LC, LC, LC, LC,
    #  p   q   r   s   t   u   v   w   x   y   z   {   |   }   ~  ^?   112-127
    LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, OB, PU, CB, PU, CT,
    # 128-255
    LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC,
    LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC,
    LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC,
    LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC,
    LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC,
    LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC,
    LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC,
    LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC
]

# PORT: syntax.c char_context
const char_context = UInt8[
    # ^@  ^A  ^B  ^C  ^D  ^E  ^F  ^G  ^H  ^I  ^J  ^K  ^L  ^M  ^N  ^O    0-15
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    # ^P  ^Q  ^R  ^S  ^T  ^U  ^V  ^W  ^X  ^Y  ^Z  ^[  ^\  ^]  ^^  ^_   16-31
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    # sp   !   "   #   $   %   &   '   (   )   *   +   ,   -   .   /   32-47
    0, 0, 0, 0, 0, 0, 0, 0, UInt8(')'), UInt8('('), 0, 0, 0, 0, 0, 0,
    #  0   1   2   3   4   5   6   7   8   9   :   ;   <   =   >   ?   48-63
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    #  @   A   B   C   D   E   F   G   H   I   J   K   L   M   N   O   64-79
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    #  P   Q   R   S   T   U   V   W   X   Y   Z   [   \   ]   ^   _   80-95
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, UInt8(']'), 0, UInt8('['), 0, 0,
    #  `   a   b   c   d   e   f   g   h   i   j   k   l   m   n   o   96-111
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    #  p   q   r   s   t   u   v   w   x   y   z   {   |   }   ~  ^?   112-127
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, UInt8('}'), 0, UInt8('{'), 0, 0,
    # 128-255
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
]
