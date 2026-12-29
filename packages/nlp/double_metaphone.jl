# UPSTREAM: swipl-devel packages/nlp/double_metaphone.c @ b8570e776407
# UPSTREAM: swipl-devel packages/nlp/double_metaphone.h @ b8570e776407
# CLASS: code
# COPYRIGHT: Copyright 2000, Maurice Aubrey <maurice@hevanet.com>.
# The Perl license, as double_metaphone.c states it.
#
# S13NLP3: the foreign library double_metaphone, `double_metaphone/2,3`. All of double_metaphone.c.
# DIVERGES (the file): `META_MALLOC`, `META_REALLOC` and `META_FREE` have no Julia form (a string is a vector the GC owns).
# A `metastring`'s `str` holds no terminating NUL: a byte past the end reads as 0. `toupper` upcases ASCII only,
# as upstream under the C and the UTF-8 locales. `LONG_METAPHONE` is not defined, as in upstream's build.

# PORT: double_metaphone.h metastring
"A growable byte string (double_metaphone.h)."
mutable struct metastring
    str::Vector{UInt8}
    length::Int
    bufsize::Int
    free_string_on_destroy::Bool
end

# PORT: double_metaphone.c NewMetaString
# DIVERGES: `init_str` is a byte vector (or `nothing` for `NULL`), copied.
"A new metastring holding `init_str` (double_metaphone.c)."
function NewMetaString(init_str::Union{Nothing, AbstractVector{UInt8}})::metastring
    str = init_str === nothing ? UInt8[] : Vector{UInt8}(init_str)
    len = length(str)
    # preallocate a bit more for potential growth
    bufsize = len + 7
    sizehint!(str, bufsize)
    return metastring(str, len, bufsize, true)
end

# PORT: double_metaphone.c DestroyMetaString
# DIVERGES: empties the string only where upstream frees it; the GC owns both.
"Release `s` (double_metaphone.c)."
function DestroyMetaString(s::metastring)::Nothing
    s.free_string_on_destroy && empty!(s.str)
    return nothing
end

# PORT: double_metaphone.c IncreaseBuffer
"Make room for `chars_needed` more bytes (double_metaphone.c)."
function IncreaseBuffer(s::metastring, chars_needed::Int)::Nothing
    sizehint!(s.str, s.bufsize + chars_needed + 10)
    s.bufsize = s.bufsize + chars_needed + 10
    return nothing
end

# PORT: double_metaphone.c MakeUpper
# SYNC: 10.1.21 91e8913 (the bytes are unsigned here, so there is no mask)
"Upcase the letters of `s` as the C library's locale does (double_metaphone.c)."
function MakeUpper(s::metastring)::Nothing
    for i in eachindex(s.str)
        c = s.str[i]
        c == 0x00 && break
        s.str[i] = ccall(:toupper, Cint, (Cint,), c) % UInt8
    end
    return nothing
end

# PORT: double_metaphone.c IsVowel
"Whether the byte at `pos` (0 based) is a vowel or `Y` (double_metaphone.c)."
function IsVowel(s::metastring, pos::Int)::Bool
    (pos < 0 || pos >= s.length) && return false
    c = s.str[pos + 1]
    return c == UInt8('A') || c == UInt8('E') || c == UInt8('I') || c == UInt8('O') ||
           c == UInt8('U') || c == UInt8('Y')
end

# PORT: double_metaphone.c SlavoGermanic
"Whether `s` contains `W`, `K`, `CZ` or `WITZ` (double_metaphone.c)."
function SlavoGermanic(s::metastring)::Bool
    if findfirst(codeunits("W"), s.str) !== nothing
        return true
    elseif findfirst(codeunits("K"), s.str) !== nothing
        return true
    elseif findfirst(codeunits("CZ"), s.str) !== nothing
        return true
    elseif findfirst(codeunits("WITZ"), s.str) !== nothing
        return true
    else
        return false
    end
end

# PORT: double_metaphone.c GetAt
"The byte at `pos` (0 based), or 0 outside `s` (double_metaphone.c)."
function GetAt(s::metastring, pos::Int)::Int
    (pos < 0 || pos >= s.length) && return 0
    return Int(s.str[pos + 1])
end

# PORT: double_metaphone.c SetAt
"Set the byte at `pos` (0 based) to `c`; nothing outside `s` (double_metaphone.c)."
function SetAt(s::metastring, pos::Int, c::UInt8)::Nothing
    (pos < 0 || pos >= s.length) && return nothing
    s.str[pos + 1] = c
    return nothing
end

# PORT: double_metaphone.c StringAt
# DIVERGES: the variable arguments are a Julia vararg; `strncmp` is written out.
"""
Whether one of `tests`, a list ended by `""`, matches the first `len` bytes of `s` at `start` (0 based), as
`strncmp` does (double_metaphone.c). The caveat of upstream: `start` is 0 based.
"""
function StringAt(
    s::metastring, start::Int, len::Int, tests::Vararg{String, N}
)::Bool where {N}
    (start < 0 || start >= s.length) && return false
    for test in tests
        isempty(test) && break
        same = true
        for i in 0:(len - 1)
            a = start + i < length(s.str) ? s.str[start + i + 1] : 0x00
            b = i < ncodeunits(test) ? codeunit(test, i + 1) : 0x00
            if a != b
                same = false
                break
            end
            a == 0x00 && break
        end
        same && return true
    end
    return false
end

# PORT: double_metaphone.c MetaphAdd
"Append `new_str` to `s` (double_metaphone.c)."
function MetaphAdd(s::metastring, new_str::String)::Nothing
    add_length = ncodeunits(new_str)
    if (s.length + add_length) > (s.bufsize - 1)
        IncreaseBuffer(s, add_length)
    end
    append!(s.str, codeunits(new_str))
    s.length += add_length
    return nothing
end

# PORT: double_metaphone.c DoubleMetaphone
# DIVERGES: returns the two codes where upstream writes them through `codes`; `str` is the bytes before the first
# NUL, which the caller cuts.
"The primary and secondary Double Metaphone codes of the Latin-1 bytes `str` (double_metaphone.c)."
function DoubleMetaphone(str::Vector{UInt8})::Tuple{Vector{UInt8}, Vector{UInt8}}
    current = 0
    # we need the real length and last prior to padding
    len = length(str)
    last_ = len - 1
    original = NewMetaString(str)
    # Pad original so we can index beyond end
    MetaphAdd(original, "     ")

    primary = NewMetaString(nothing)
    secondary = NewMetaString(nothing)
    primary.free_string_on_destroy = false
    secondary.free_string_on_destroy = false

    MakeUpper(original)

    # skip these when at start of word
    if StringAt(original, 0, 2, "GN", "KN", "PN", "WR", "PS", "")
        current += 1
    end

    # Initial 'X' is pronounced 'Z' e.g. 'Xavier'
    if GetAt(original, 0) == UInt8('X')
        MetaphAdd(primary, "S")         # 'Z' maps to 'S'
        MetaphAdd(secondary, "S")
        current += 1
    end

    # main loop
    while (primary.length < 4) || (secondary.length < 4)
        current >= len && break

        c = GetAt(original, current)    # switch: upstream's `break` is `continue` here
        if c == UInt8('A') || c == UInt8('E') || c == UInt8('I') || c == UInt8('O') ||
            c == UInt8('U') || c == UInt8('Y')
            if current == 0
                # all init vowels now map to 'A'
                MetaphAdd(primary, "A")
                MetaphAdd(secondary, "A")
            end
            current += 1
        elseif c == UInt8('B')
            # "-mb", e.g", "dumb", already skipped over...
            MetaphAdd(primary, "P")
            MetaphAdd(secondary, "P")
            if GetAt(original, current + 1) == UInt8('B')
                current += 2
            else
                current += 1
            end
        elseif c == 199
            # C with thingy at the bottom
            MetaphAdd(primary, "S")
            MetaphAdd(secondary, "S")
            current += 1
        elseif c == UInt8('C')
            # various germanic
            if (current > 1) && !IsVowel(original, current - 2) &&
                StringAt(original, (current - 1), 3, "ACH", "") &&
                (
                    (GetAt(original, current + 2) != UInt8('I')) &&
                    (
                        (GetAt(original, current + 2) != UInt8('E')) ||
                        StringAt(original, (current - 2), 6, "BACHER", "MACHER",
                            "")
                    )
                )
                MetaphAdd(primary, "K")
                MetaphAdd(secondary, "K")
                current += 2
                continue
            end
            # special case 'caesar'
            if (current == 0) && StringAt(original, current, 6, "CAESAR", "")
                MetaphAdd(primary, "S")
                MetaphAdd(secondary, "S")
                current += 2
                continue
            end
            # italian 'chianti'
            if StringAt(original, current, 4, "CHIA", "")
                MetaphAdd(primary, "K")
                MetaphAdd(secondary, "K")
                current += 2
                continue
            end
            if StringAt(original, current, 2, "CH", "")
                # find 'michael'
                if (current > 0) && StringAt(original, current, 4, "CHAE", "")
                    MetaphAdd(primary, "K")
                    MetaphAdd(secondary, "X")
                    current += 2
                    continue
                end
                # greek roots e.g. 'chemistry', 'chorus'
                if (current == 0) &&
                    (
                        StringAt(original, (current + 1), 5, "HARAC", "HARIS", "") ||
                        StringAt(original, (current + 1), 3, "HOR", "HYM", "HIA", "HEM",
                            "")
                    ) && !StringAt(original, 0, 5, "CHORE", "")
                    MetaphAdd(primary, "K")
                    MetaphAdd(secondary, "K")
                    current += 2
                    continue
                end
                # germanic, greek, or otherwise 'ch' for 'kh' sound
                # 'architect but not 'arch', 'orchestra', 'orchid'
                # e.g., 'wachtler', 'wechsler', but not 'tichner'
                if (
                        StringAt(original, 0, 4, "VAN ", "VON ", "") ||
                        StringAt(original, 0, 3, "SCH", "")
                    ) ||
                    StringAt(original, (current - 2), 6, "ORCHES", "ARCHIT",
                        "ORCHID", "") ||
                    StringAt(original, (current + 2), 1, "T", "S", "") ||
                    (
                        (
                            StringAt(original, (current - 1), 1, "A", "O",
                                "U", "E", "") || (current == 0)
                        ) &&
                        StringAt(original, (current + 2), 1, "L",
                            "R", "N", "M", "B", "H", "F", "V", "W",
                            " ", "")
                    )
                    MetaphAdd(primary, "K")
                    MetaphAdd(secondary, "K")
                else
                    if current > 0
                        if StringAt(original, 0, 2, "MC", "")
                            # e.g., "McHugh"
                            MetaphAdd(primary, "K")
                            MetaphAdd(secondary, "K")
                        else
                            MetaphAdd(primary, "X")
                            MetaphAdd(secondary, "K")
                        end
                    else
                        MetaphAdd(primary, "X")
                        MetaphAdd(secondary, "X")
                    end
                end
                current += 2
                continue
            end
            # e.g, 'czerny'
            if StringAt(original, current, 2, "CZ", "") &&
                !StringAt(original, (current - 2), 4, "WICZ", "")
                MetaphAdd(primary, "S")
                MetaphAdd(secondary, "X")
                current += 2
                continue
            end
            # e.g., 'focaccia'
            if StringAt(original, (current + 1), 3, "CIA", "")
                MetaphAdd(primary, "X")
                MetaphAdd(secondary, "X")
                current += 3
                continue
            end
            # double 'C', but not if e.g. 'McClellan'
            if StringAt(original, current, 2, "CC", "") &&
                !((current == 1) && (GetAt(original, 0) == UInt8('M')))
                # 'bellocchio' but not 'bacchus'
                if StringAt(original, (current + 2), 1, "I", "E", "H", "") &&
                    !StringAt(original, (current + 2), 2, "HU", "")
                    # 'accident', 'accede' 'succeed'
                    if ((current == 1) && (GetAt(original, current - 1) == UInt8('A'))) ||
                        StringAt(original, (current - 1), 5, "UCCEE", "UCCES", "")
                        MetaphAdd(primary, "KS")
                        MetaphAdd(secondary, "KS")
                        # 'bacci', 'bertucci', other italian
                    else
                        MetaphAdd(primary, "X")
                        MetaphAdd(secondary, "X")
                    end
                    current += 3
                    continue
                else
                    # Pierce's rule
                    MetaphAdd(primary, "K")
                    MetaphAdd(secondary, "K")
                    current += 2
                    continue
                end
            end
            if StringAt(original, current, 2, "CK", "CG", "CQ", "")
                MetaphAdd(primary, "K")
                MetaphAdd(secondary, "K")
                current += 2
                continue
            end
            if StringAt(original, current, 2, "CI", "CE", "CY", "")
                # italian vs. english
                if StringAt(original, current, 3, "CIO", "CIE", "CIA", "")
                    MetaphAdd(primary, "S")
                    MetaphAdd(secondary, "X")
                else
                    MetaphAdd(primary, "S")
                    MetaphAdd(secondary, "S")
                end
                current += 2
                continue
            end
            # else
            MetaphAdd(primary, "K")
            MetaphAdd(secondary, "K")
            # name sent in 'mac caffrey', 'mac gregor
            if StringAt(original, (current + 1), 2, " C", " Q", " G", "")
                current += 3
            elseif StringAt(original, (current + 1), 1, "C", "K", "Q", "") &&
                !StringAt(original, (current + 1), 2, "CE", "CI", "")
                current += 2
            else
                current += 1
            end
        elseif c == UInt8('D')
            if StringAt(original, current, 2, "DG", "")
                if StringAt(original, (current + 2), 1, "I", "E", "Y", "")
                    # e.g. 'edge'
                    MetaphAdd(primary, "J")
                    MetaphAdd(secondary, "J")
                    current += 3
                    continue
                else
                    # e.g. 'edgar'
                    MetaphAdd(primary, "TK")
                    MetaphAdd(secondary, "TK")
                    current += 2
                    continue
                end
            end
            if StringAt(original, current, 2, "DT", "DD", "")
                MetaphAdd(primary, "T")
                MetaphAdd(secondary, "T")
                current += 2
                continue
            end
            # else
            MetaphAdd(primary, "T")
            MetaphAdd(secondary, "T")
            current += 1
        elseif c == UInt8('F')
            if GetAt(original, current + 1) == UInt8('F')
                current += 2
            else
                current += 1
            end
            MetaphAdd(primary, "F")
            MetaphAdd(secondary, "F")
        elseif c == UInt8('G')
            if GetAt(original, current + 1) == UInt8('H')
                if (current > 0) && !IsVowel(original, current - 1)
                    MetaphAdd(primary, "K")
                    MetaphAdd(secondary, "K")
                    current += 2
                    continue
                end
                if current < 3
                    # 'ghislane', ghiradelli
                    if current == 0
                        if GetAt(original, current + 2) == UInt8('I')
                            MetaphAdd(primary, "J")
                            MetaphAdd(secondary, "J")
                        else
                            MetaphAdd(primary, "K")
                            MetaphAdd(secondary, "K")
                        end
                        current += 2
                        continue
                    end
                end
                # Parker's rule (with some further refinements) - e.g., 'hugh'
                # e.g., 'bough'
                # e.g., 'broughton'
                if (
                        (current > 1) &&
                        StringAt(original, (current - 2), 1, "B", "H", "D", "")
                    ) ||
                    (
                        (current > 2) &&
                        StringAt(original, (current - 3), 1, "B", "H", "D", "")
                    ) ||
                    ((current > 3) &&
                     StringAt(original, (current - 4), 1, "B", "H", ""))
                    current += 2
                    continue
                else
                    # e.g., 'laugh', 'McLaughlin', 'cough', 'gough', 'rough', 'tough'
                    if (current > 2) && (GetAt(original, current - 1) == UInt8('U')) &&
                        StringAt(original, (current - 3), 1, "C", "G", "L", "R", "T",
                            "")
                        MetaphAdd(primary, "F")
                        MetaphAdd(secondary, "F")
                    elseif (current > 0) && GetAt(original, current - 1) != UInt8('I')
                        MetaphAdd(primary, "K")
                        MetaphAdd(secondary, "K")
                    end
                    current += 2
                    continue
                end
            end
            if GetAt(original, current + 1) == UInt8('N')
                if (current == 1) && IsVowel(original, 0) && !SlavoGermanic(original)
                    MetaphAdd(primary, "KN")
                    MetaphAdd(secondary, "N")
                    # not e.g. 'cagney'
                elseif !StringAt(original, (current + 2), 2, "EY", "") &&
                    (GetAt(original, current + 1) != UInt8('Y')) &&
                    !SlavoGermanic(original)
                    MetaphAdd(primary, "N")
                    MetaphAdd(secondary, "KN")
                else
                    MetaphAdd(primary, "KN")
                    MetaphAdd(secondary, "KN")
                end
                current += 2
                continue
            end
            # 'tagliaro'
            if StringAt(original, (current + 1), 2, "LI", "") && !SlavoGermanic(original)
                MetaphAdd(primary, "KL")
                MetaphAdd(secondary, "L")
                current += 2
                continue
            end
            # -ges-,-gep-,-gel-, -gie- at beginning
            if (current == 0) &&
                (
                (GetAt(original, current + 1) == UInt8('Y')) ||
                StringAt(original, (current + 1), 2, "ES", "EP", "EB", "EL", "EY",
                    "IB", "IL", "IN", "IE", "EI", "ER", "")
            )
                MetaphAdd(primary, "K")
                MetaphAdd(secondary, "J")
                current += 2
                continue
            end
            # -ger-,  -gy-
            if (
                    StringAt(original, (current + 1), 2, "ER", "") ||
                    (GetAt(original, current + 1) == UInt8('Y'))
                ) &&
                !StringAt(original, 0, 6, "DANGER", "RANGER", "MANGER", "") &&
                !StringAt(original, (current - 1), 1, "E", "I", "") &&
                !StringAt(original, (current - 1), 3, "RGY", "OGY", "")
                MetaphAdd(primary, "K")
                MetaphAdd(secondary, "J")
                current += 2
                continue
            end
            # italian e.g, 'biaggi'
            if StringAt(original, (current + 1), 1, "E", "I", "Y", "") ||
                StringAt(original, (current - 1), 4, "AGGI", "OGGI", "")
                # obvious germanic
                if (
                    StringAt(original, 0, 4, "VAN ", "VON ", "") ||
                    StringAt(original, 0, 3, "SCH", "")
                ) ||
                    StringAt(original, (current + 1), 2, "ET", "")
                    MetaphAdd(primary, "K")
                    MetaphAdd(secondary, "K")
                else
                    # always soft if french ending
                    if StringAt(original, (current + 1), 4, "IER ", "")
                        MetaphAdd(primary, "J")
                        MetaphAdd(secondary, "J")
                    else
                        MetaphAdd(primary, "J")
                        MetaphAdd(secondary, "K")
                    end
                end
                current += 2
                continue
            end
            if GetAt(original, current + 1) == UInt8('G')
                current += 2
            else
                current += 1
            end
            MetaphAdd(primary, "K")
            MetaphAdd(secondary, "K")
        elseif c == UInt8('H')
            # only keep if first & before vowel or btw. 2 vowels
            if ((current == 0) || IsVowel(original, current - 1)) &&
                IsVowel(original, current + 1)
                MetaphAdd(primary, "H")
                MetaphAdd(secondary, "H")
                current += 2
            else
                # also takes care of 'HH'
                current += 1
            end
        elseif c == UInt8('J')
            # obvious spanish, 'jose', 'san jacinto'
            if StringAt(original, current, 4, "JOSE", "") ||
                StringAt(original, 0, 4, "SAN ", "")
                if ((current == 0) && (GetAt(original, current + 4) == UInt8(' '))) ||
                    StringAt(original, 0, 4, "SAN ", "")
                    MetaphAdd(primary, "H")
                    MetaphAdd(secondary, "H")
                else
                    MetaphAdd(primary, "J")
                    MetaphAdd(secondary, "H")
                end
                current += 1
                continue
            end
            if (current == 0) && !StringAt(original, current, 4, "JOSE", "")
                MetaphAdd(primary, "J")
                # Yankelovich/Jankelowicz
                MetaphAdd(secondary, "A")
            else
                # spanish pron. of e.g. 'bajador'
                if IsVowel(original, current - 1) && !SlavoGermanic(original) &&
                    (
                        (GetAt(original, current + 1) == UInt8('A')) ||
                        (GetAt(original, current + 1) == UInt8('O'))
                    )
                    MetaphAdd(primary, "J")
                    MetaphAdd(secondary, "H")
                else
                    if current == last_
                        MetaphAdd(primary, "J")
                        MetaphAdd(secondary, "")
                    else
                        if !StringAt(original, (current + 1), 1, "L", "T", "K", "S", "N",
                            "M", "B", "Z", "") &&
                            !StringAt(original, (current - 1), 1, "S", "K", "L", "")
                            MetaphAdd(primary, "J")
                            MetaphAdd(secondary, "J")
                        end
                    end
                end
            end
            if GetAt(original, current + 1) == UInt8('J')
                # it could happen!
                current += 2
            else
                current += 1
            end
        elseif c == UInt8('K')
            if GetAt(original, current + 1) == UInt8('K')
                current += 2
            else
                current += 1
            end
            MetaphAdd(primary, "K")
            MetaphAdd(secondary, "K")
        elseif c == UInt8('L')
            if GetAt(original, current + 1) == UInt8('L')
                # spanish e.g. 'cabrillo', 'gallegos'
                if (
                    (current == (len - 3)) &&
                    StringAt(original, (current - 1), 4, "ILLO", "ILLA", "ALLE", "")
                ) ||
                    (
                    (
                        StringAt(original, (last_ - 1), 2, "AS", "OS", "") ||
                        StringAt(original, last_, 1, "A", "O", "")
                    ) &&
                    StringAt(original, (current - 1), 4, "ALLE", "")
                )
                    MetaphAdd(primary, "L")
                    MetaphAdd(secondary, "")
                    current += 2
                    continue
                end
                current += 2
            else
                current += 1
            end
            MetaphAdd(primary, "L")
            MetaphAdd(secondary, "L")
        elseif c == UInt8('M')
            # 'dumb','thumb'
            if (
                StringAt(original, (current - 1), 3, "UMB", "") &&
                (
                    ((current + 1) == last_) ||
                    StringAt(original, (current + 2), 2, "ER", "")
                )
            ) ||
                (GetAt(original, current + 1) == UInt8('M'))
                current += 2
            else
                current += 1
            end
            MetaphAdd(primary, "M")
            MetaphAdd(secondary, "M")
        elseif c == UInt8('N')
            if GetAt(original, current + 1) == UInt8('N')
                current += 2
            else
                current += 1
            end
            MetaphAdd(primary, "N")
            MetaphAdd(secondary, "N")
        elseif c == 209
            # N with ~
            current += 1
            MetaphAdd(primary, "N")
            MetaphAdd(secondary, "N")
        elseif c == UInt8('P')
            if GetAt(original, current + 1) == UInt8('H')
                MetaphAdd(primary, "F")
                MetaphAdd(secondary, "F")
                current += 2
                continue
            end
            # also account for "campbell", "raspberry"
            if StringAt(original, (current + 1), 1, "P", "B", "")
                current += 2
            else
                current += 1
            end
            MetaphAdd(primary, "P")
            MetaphAdd(secondary, "P")
        elseif c == UInt8('Q')
            if GetAt(original, current + 1) == UInt8('Q')
                current += 2
            else
                current += 1
            end
            MetaphAdd(primary, "K")
            MetaphAdd(secondary, "K")
        elseif c == UInt8('R')
            # french e.g. 'rogier', but exclude 'hochmeier'
            if (current == last_) && !SlavoGermanic(original) &&
                StringAt(original, (current - 2), 2, "IE", "") &&
                !StringAt(original, (current - 4), 2, "ME", "MA", "")
                MetaphAdd(primary, "")
                MetaphAdd(secondary, "R")
            else
                MetaphAdd(primary, "R")
                MetaphAdd(secondary, "R")
            end
            if GetAt(original, current + 1) == UInt8('R')
                current += 2
            else
                current += 1
            end
        elseif c == UInt8('S')
            # special cases 'island', 'isle', 'carlisle', 'carlysle'
            if StringAt(original, (current - 1), 3, "ISL", "YSL", "")
                current += 1
                continue
            end
            # special case 'sugar-'
            if (current == 0) && StringAt(original, current, 5, "SUGAR", "")
                MetaphAdd(primary, "X")
                MetaphAdd(secondary, "S")
                current += 1
                continue
            end
            if StringAt(original, current, 2, "SH", "")
                # germanic
                if StringAt(original, (current + 1), 4, "HEIM", "HOEK", "HOLM", "HOLZ", "")
                    MetaphAdd(primary, "S")
                    MetaphAdd(secondary, "S")
                else
                    MetaphAdd(primary, "X")
                    MetaphAdd(secondary, "X")
                end
                current += 2
                continue
            end
            # italian & armenian
            if StringAt(original, current, 3, "SIO", "SIA", "") ||
                StringAt(original, current, 4, "SIAN", "")
                if !SlavoGermanic(original)
                    MetaphAdd(primary, "S")
                    MetaphAdd(secondary, "X")
                else
                    MetaphAdd(primary, "S")
                    MetaphAdd(secondary, "S")
                end
                current += 3
                continue
            end
            # german & anglicisations, e.g. 'smith' match 'schmidt', 'snider' match 'schneider'
            # also, -sz- in slavic language altho in hungarian it is pronounced 's'
            if (
                (current == 0) &&
                StringAt(original, (current + 1), 1, "M", "N", "L", "W", "")
            ) ||
                StringAt(original, (current + 1), 1, "Z", "")
                MetaphAdd(primary, "S")
                MetaphAdd(secondary, "X")
                if StringAt(original, (current + 1), 1, "Z", "")
                    current += 2
                else
                    current += 1
                end
                continue
            end
            if StringAt(original, current, 2, "SC", "")
                # Schlesinger's rule
                if GetAt(original, current + 2) == UInt8('H')
                    # dutch origin, e.g. 'school', 'schooner'
                    if StringAt(original, (current + 3), 2, "OO", "ER", "EN", "UY", "ED",
                        "EM", "")
                        # 'schermerhorn', 'schenker'
                        if StringAt(original, (current + 3), 2, "ER", "EN", "")
                            MetaphAdd(primary, "X")
                            MetaphAdd(secondary, "SK")
                        else
                            MetaphAdd(primary, "SK")
                            MetaphAdd(secondary, "SK")
                        end
                        current += 3
                        continue
                    else
                        if (current == 0) && !IsVowel(original, 3) &&
                            (GetAt(original, 3) != UInt8('W'))
                            MetaphAdd(primary, "X")
                            MetaphAdd(secondary, "S")
                        else
                            MetaphAdd(primary, "X")
                            MetaphAdd(secondary, "X")
                        end
                        current += 3
                        continue
                    end
                end
                if StringAt(original, (current + 2), 1, "I", "E", "Y", "")
                    MetaphAdd(primary, "S")
                    MetaphAdd(secondary, "S")
                    current += 3
                    continue
                end
                # else
                MetaphAdd(primary, "SK")
                MetaphAdd(secondary, "SK")
                current += 3
                continue
            end
            # french e.g. 'resnais', 'artois'
            if (current == last_) && StringAt(original, (current - 2), 2, "AI", "OI", "")
                MetaphAdd(primary, "")
                MetaphAdd(secondary, "S")
            else
                MetaphAdd(primary, "S")
                MetaphAdd(secondary, "S")
            end
            if StringAt(original, (current + 1), 1, "S", "Z", "")
                current += 2
            else
                current += 1
            end
        elseif c == UInt8('T')
            if StringAt(original, current, 4, "TION", "")
                MetaphAdd(primary, "X")
                MetaphAdd(secondary, "X")
                current += 3
                continue
            end
            if StringAt(original, current, 3, "TIA", "TCH", "")
                MetaphAdd(primary, "X")
                MetaphAdd(secondary, "X")
                current += 3
                continue
            end
            if StringAt(original, current, 2, "TH", "") ||
                StringAt(original, current, 3, "TTH", "")
                # special case 'thomas', 'thames' or germanic
                if StringAt(original, (current + 2), 2, "OM", "AM", "") ||
                    StringAt(original, 0, 4, "VAN ", "VON ", "") ||
                    StringAt(original, 0, 3, "SCH", "")
                    MetaphAdd(primary, "T")
                    MetaphAdd(secondary, "T")
                else
                    MetaphAdd(primary, "0")
                    # yes, zero
                    MetaphAdd(secondary, "T")
                end
                current += 2
                continue
            end
            if StringAt(original, (current + 1), 1, "T", "D", "")
                current += 2
            else
                current += 1
            end
            MetaphAdd(primary, "T")
            MetaphAdd(secondary, "T")
        elseif c == UInt8('V')
            if GetAt(original, current + 1) == UInt8('V')
                current += 2
            else
                current += 1
            end
            MetaphAdd(primary, "F")
            MetaphAdd(secondary, "F")
        elseif c == UInt8('W')
            # can also be in middle of word
            if StringAt(original, current, 2, "WR", "")
                MetaphAdd(primary, "R")
                MetaphAdd(secondary, "R")
                current += 2
                continue
            end
            if (current == 0) &&
                (IsVowel(original, current + 1) ||
                StringAt(original, current, 2, "WH", ""))
                # Wasserman should match Vasserman
                if IsVowel(original, current + 1)
                    MetaphAdd(primary, "A")
                    MetaphAdd(secondary, "F")
                else
                    # need Uomo to match Womo
                    MetaphAdd(primary, "A")
                    MetaphAdd(secondary, "A")
                end
            end
            # Arnow should match Arnoff
            if ((current == last_) && IsVowel(original, current - 1)) ||
                StringAt(original, (current - 1), 5, "EWSKI", "EWSKY", "OWSKI", "OWSKY",
                    "") || StringAt(original, 0, 3, "SCH", "")
                MetaphAdd(primary, "")
                MetaphAdd(secondary, "F")
                current += 1
                continue
            end
            # polish e.g. 'filipowicz'
            if StringAt(original, current, 4, "WICZ", "WITZ", "")
                MetaphAdd(primary, "TS")
                MetaphAdd(secondary, "FX")
                current += 4
                continue
            end
            # else skip it
            current += 1
        elseif c == UInt8('X')
            # french e.g. breaux
            if !(
                (current == last_) &&
                (
                    StringAt(original, (current - 3), 3, "IAU", "EAU", "") ||
                    StringAt(original, (current - 2), 2, "AU", "OU", "")
                )
            )
                MetaphAdd(primary, "KS")
                MetaphAdd(secondary, "KS")
            end
            if StringAt(original, (current + 1), 1, "C", "X", "")
                current += 2
            else
                current += 1
            end
        elseif c == UInt8('Z')
            # chinese pinyin e.g. 'zhao'
            if GetAt(original, current + 1) == UInt8('H')
                MetaphAdd(primary, "J")
                MetaphAdd(secondary, "J")
                current += 2
                continue
            elseif StringAt(original, (current + 1), 2, "ZO", "ZI", "ZA", "") ||
                (
                SlavoGermanic(original) &&
                ((current > 0) && GetAt(original, current - 1) != UInt8('T'))
            )
                MetaphAdd(primary, "S")
                MetaphAdd(secondary, "TS")
            else
                MetaphAdd(primary, "S")
                MetaphAdd(secondary, "S")
            end
            if GetAt(original, current + 1) == UInt8('Z')
                current += 2
            else
                current += 1
            end
        else
            current += 1
        end
    end

    if primary.length > 4
        SetAt(primary, 4, 0x00)
    end
    if secondary.length > 4
        SetAt(secondary, 4, 0x00)
    end

    codes = (_dmeta_cstring(primary.str), _dmeta_cstring(secondary.str))

    DestroyMetaString(original)
    DestroyMetaString(primary)
    DestroyMetaString(secondary)
    return codes
end

# The C string in `s`: the bytes before its first NUL (no upstream function: what a `char *` is).
"The bytes of `s` before its first NUL."
function _dmeta_cstring(s::Vector{UInt8})::Vector{UInt8}
    n = findfirst(iszero, s)
    return n === nothing ? copy(s) : s[1:(n - 1)]
end

##################################
#       SWI-Prolog binding       #
##################################

# PORT: double_metaphone.c double_metaphone3
# DIVERGES: `sec` is 0 for no secondary code, as upstream; the engine is an argument.
"`double_metaphone(+From, -Primary, -Secondary)`; `sec` 0 asks for the primary code only (double_metaphone.c)."
function double_metaphone3(
    ld::PL_local_data{T}, from::term_t, prim::term_t, sec::term_t
)::foreign_t where {T}
    rc = FFALSE
    str = PL_get_chars(ld, from, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION))
    if str !== nothing
        result = DoubleMetaphone(_dmeta_cstring(str))
        flags = Int(PL_ATOM) | Int(REP_ISO_LATIN_1)
        if PL_unify_chars(ld, prim, flags, -1, result[1]) &&
            (sec == 0 || PL_unify_chars(ld, sec, flags, -1, result[2]))
            rc = FTRUE
        end
    end
    return rc
end

# PORT: double_metaphone.c double_metaphone2
"`double_metaphone(+From, -Primary)` (double_metaphone.c)."
function double_metaphone2(
    ld::PL_local_data{T}, from::term_t, prim::term_t
)::foreign_t where {T}
    return double_metaphone3(ld, from, prim, term_t(0))
end

# PORT: double_metaphone.c install_double_metaphone as pl_double_metaphone2_va
# (PL_register_foreign("double_metaphone", 2, double_metaphone2, 0))
# DIVERGES: varargs.
"`double_metaphone/2` as registered (double_metaphone.c)."
function pl_double_metaphone2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return double_metaphone2(ld, PL__t0, PL__t0 + 1)
end

# PORT: double_metaphone.c install_double_metaphone as pl_double_metaphone3_va
# (PL_register_foreign("double_metaphone", 3, double_metaphone3, 0))
# DIVERGES: varargs.
"`double_metaphone/3` as registered (double_metaphone.c)."
function pl_double_metaphone3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return double_metaphone3(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)
end

# PORT: double_metaphone.c install_double_metaphone as nlp_double_metaphone_extension
"double_metaphone.c's registration table."
const nlp_double_metaphone_extension = (
    PL_extension("double_metaphone", 2, pl_double_metaphone2_va, PL_FA_VARARGS),
    PL_extension("double_metaphone", 3, pl_double_metaphone3_va, PL_FA_VARARGS)
)

# PORT: double_metaphone.c install_double_metaphone
# DIVERGES: binds the predicates into `m` at `_EXT_DOUBLE_METAPHONE_FIRST + k` (src/pl-ext.jl).
"Register the predicates of double_metaphone.c in the module `m` (double_metaphone.c `install_double_metaphone`)."
function install_double_metaphone(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(nlp_double_metaphone_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_DOUBLE_METAPHONE_FIRST + k, e.flags
        )
    end
    return nothing
end
