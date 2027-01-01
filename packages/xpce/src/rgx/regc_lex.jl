# UPSTREAM: swipl-devel packages/xpce/src/rgx/regc_lex.c @ 5d3ebfc0075c
# UPSTREAM: swipl-devel packages/xpce/src/rgx/regcustom.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c) 1998, 1999 Henry Spencer.  All rights reserved.
#
# S13XPRGX: the lexical analyzer: the next token of a regular expression, with its value in `v.nextvalue`. The whole
# notice is upstream's file COPYRIGHT in this directory.
#
# `v.now` and `v.stop` are indices into `v.string`; `stop` is one past the last character, as in C.

# PORT: regcustom.h iscalnum
# functions operating on chr: those of the C library, as upstream
iscalnum(c::Int)::Bool = ccall(:iswalnum, Cint, (Cuint,), c % Cuint) != 0
# PORT: regcustom.h iscalpha
iscalpha(c::Int)::Bool = ccall(:iswalpha, Cint, (Cuint,), c % Cuint) != 0
# PORT: regcustom.h iscdigit
iscdigit(c::Int)::Bool = ccall(:iswdigit, Cint, (Cuint,), c % Cuint) != 0
# PORT: regcustom.h iscspace
iscspace(c::Int)::Bool = ccall(:iswspace, Cint, (Cuint,), c % Cuint) != 0

# ORIGINAL: C's `*p` for a pointer into the regular expression; a C string has a 0 after its end.
CHRAT(v::vars, p::Int)::Int = p <= length(v.string) ? Int(v.string[p]) : 0

# ORIGINAL: C's array initializers of CHR(...): the characters of `s`.
CHRS(::Type{C}, s::String) where {C} = C[CHR(c) for c in s]

# scanning macros (know about v)

# PORT: regc_lex.c ATEOS
ATEOS(v::vars)::Bool = v.now >= v.stop
# PORT: regc_lex.c HAVE
HAVE(v::vars, n::Int)::Bool = v.stop - v.now >= n
# PORT: regc_lex.c NEXT1
NEXT1(v::vars, c::Char)::Bool = !ATEOS(v) && CHRAT(v, v.now) == CHR(c)
# PORT: regc_lex.c NEXT2
NEXT2(v::vars, a::Char, b::Char)::Bool =
    HAVE(v, 2) && CHRAT(v, v.now) == CHR(a) && CHRAT(v, v.now + 1) == CHR(b)
# PORT: regc_lex.c NEXT3
NEXT3(v::vars, a::Char, b::Char, c::Char)::Bool =
    HAVE(v, 3) && NEXT2(v, a, b) && CHRAT(v, v.now + 2) == CHR(c)
# PORT: regc_lex.c SET
function SET(v::vars, c::Char)::Nothing
    v.nexttype = c
    return nothing
end
# PORT: regc_lex.c SETV
function SETV(v::vars, c::Char, n::Int)::Nothing
    v.nexttype = c
    v.nextvalue = n
    return nothing
end
# PORT: regc_lex.c RET
"Used as `return RET(v, c)`: the token `c`; the value of the last token stays (regc_lex.c)."
function RET(v::vars, c::Char)::Bool
    SET(v, c)
    return true
end
# PORT: regc_lex.c RETV
"Used as `return RETV(v, c, n)`: the token `c` with the value `n` (regc_lex.c)."
function RETV(v::vars, c::Char, n::Int)::Bool
    SETV(v, c, n)
    return true
end
# PORT: regc_lex.c FAILW
"Used as `return FAILW(v, e)`: the error `e` (regc_lex.c)."
function FAILW(v::vars, e::Int)::Bool
    ERR(v, e)                                       # ERR does SET(EOS)
    return false
end
# PORT: regc_lex.c LASTTYPE
LASTTYPE(v::vars, t::Char)::Bool = v.lasttype == t

# PORT: regc_lex.c L_ERE
# lexical contexts, one constant per #define
const L_ERE = 1                                     # mainline ERE/ARE
const L_BRE = 2                                     # mainline BRE
const L_Q = 3                                       # REG_QUOTE
const L_EBND = 4                                    # ERE/ARE bound
const L_BBND = 5                                    # BRE bound
const L_BRACK = 6                                   # brackets
const L_CEL = 7                                     # collating element
const L_ECL = 8                                     # equivalence class
const L_CCL = 9                                     # character class
# PORT: regc_lex.c INTOCON
function INTOCON(v::vars, c::Int)::Nothing
    v.lexcon = c
    return nothing
end
# PORT: regc_lex.c INCON
INCON(v::vars, con::Int)::Bool = v.lexcon == con

# PORT: regc_lex.c lexstart
"Set up lexical stuff, scan leading options (regc_lex.c)."
function lexstart(v::vars)::Nothing
    prefixes(v)                                     # may turn on new type bits etc.
    ISERR(v) && return nothing

    if v.cflags & REG_QUOTE != 0
        INTOCON(v, L_Q)
    elseif v.cflags & REG_EXTENDED != 0
        INTOCON(v, L_ERE)
    else
        INTOCON(v, L_BRE)
    end

    v.nexttype = EMPTY                              # remember we were at the start
    next(v)                                         # set up the first token
    return nothing
end

# PORT: regc_lex.c prefixes
"Implement various special prefixes (regc_lex.c)."
function prefixes(v::vars)::Nothing
    # literal string doesn't get any of this stuff
    v.cflags & REG_QUOTE == 0 || return nothing

    # initial "***" gets special things
    if HAVE(v, 4) && NEXT3(v, '*', '*', '*')
        c = CHRAT(v, v.now + 3)
        if c == CHR('?')                            # "***?" error, msg shows version
            ERR(v, REG_BADPAT)
            return nothing                          # proceed no further
        elseif c == CHR('=')                        # "***=" shifts to literal string
            NOTE(v, REG_UNONPOSIX)
            v.cflags |= REG_QUOTE
            v.cflags &= ~Int(REG_ADVANCED | REG_EXPANDED | REG_NEWLINE)
            v.now += 4
            return nothing                          # and there can be no more prefixes
        elseif c == CHR(':')                        # "***:" shifts to AREs
            NOTE(v, REG_UNONPOSIX)
            v.cflags |= REG_ADVANCED
            v.now += 4
        else                                        # otherwise *** is just an error
            ERR(v, REG_BADRPT)
            return nothing
        end
    end

    # BREs and EREs don't get embedded options
    v.cflags & REG_ADVANCED == REG_ADVANCED || return nothing

    # embedded options (AREs only)
    if HAVE(v, 3) && NEXT2(v, '(', '?') && iscalpha(CHRAT(v, v.now + 2))
        NOTE(v, REG_UNONPOSIX)
        v.now += 2
        while !ATEOS(v) && iscalpha(CHRAT(v, v.now))
            c = CHRAT(v, v.now)
            if c == CHR('b')                        # BREs (but why???)
                v.cflags &= ~Int(REG_ADVANCED | REG_QUOTE)
            elseif c == CHR('c')                    # case sensitive
                v.cflags &= ~Int(REG_ICASE)
            elseif c == CHR('e')                    # plain EREs
                v.cflags |= REG_EXTENDED
                v.cflags &= ~Int(REG_ADVF | REG_QUOTE)
            elseif c == CHR('i')                    # case insensitive
                v.cflags |= REG_ICASE
            elseif c == CHR('m') || c == CHR('n')   # m: Perloid synonym for n; n: \n affects ^ $ . [^
                v.cflags |= REG_NEWLINE
            elseif c == CHR('p')                    # ~Perl, \n affects . [^
                v.cflags |= REG_NLSTOP
                v.cflags &= ~Int(REG_NLANCH)
            elseif c == CHR('q')                    # literal string
                v.cflags |= REG_QUOTE
                v.cflags &= ~Int(REG_ADVANCED)
            elseif c == CHR('s')                    # single line, \n ordinary
                v.cflags &= ~Int(REG_NEWLINE)
            elseif c == CHR('t')                    # tight syntax
                v.cflags &= ~Int(REG_EXPANDED)
            elseif c == CHR('w')                    # weird, \n affects ^ $ only
                v.cflags &= ~Int(REG_NLSTOP)
                v.cflags |= REG_NLANCH
            elseif c == CHR('x')                    # expanded syntax
                v.cflags |= REG_EXPANDED
            else
                ERR(v, REG_BADOPT)
                return nothing
            end
            v.now += 1
        end
        if !NEXT1(v, ')')
            ERR(v, REG_BADOPT)
            return nothing
        end
        v.now += 1
        v.cflags & REG_QUOTE == 0 || (v.cflags &= ~Int(REG_EXPANDED | REG_NEWLINE))
    end
    return nothing
end

# PORT: regc_lex.c lexnest
"""
"Call a subroutine", interpolating the string `chrs` at the lexical level. Note, this is not a very general facility.
There are a number of implicit assumptions about what sorts of strings can be subroutines (regc_lex.c).
"""
function lexnest(v::vars{C}, chrs::Vector{C})::Nothing where {C}
    v.savestring = v.string                         # only one level of nesting
    v.savenow = v.now
    v.savestop = v.stop
    v.string = chrs
    v.now = 1
    v.stop = length(chrs) + 1
    return nothing
end

# string constants to interpolate as expansions of things like \d

# PORT: regc_lex.c backd
backd(::Type{C}) where {C} = CHRS(C, "[[:digit:]]")             # \d
# PORT: regc_lex.c backD
backD(::Type{C}) where {C} = CHRS(C, "[^[:digit:]]")            # \D
# PORT: regc_lex.c brbackd
brbackd(::Type{C}) where {C} = CHRS(C, "[:digit:]")             # \d within brackets
# PORT: regc_lex.c backs
backs(::Type{C}) where {C} = CHRS(C, "[[:space:]]")             # \s
# PORT: regc_lex.c backS
backS(::Type{C}) where {C} = CHRS(C, "[^[:space:]]")            # \S
# PORT: regc_lex.c brbacks
brbacks(::Type{C}) where {C} = CHRS(C, "[:space:]")             # \s within brackets
# PORT: regc_lex.c backw
backw(::Type{C}) where {C} = CHRS(C, "[[:alnum:]_]")            # \w
# PORT: regc_lex.c backW
backW(::Type{C}) where {C} = CHRS(C, "[^[:alnum:]_]")           # \W
# PORT: regc_lex.c brbackw
brbackw(::Type{C}) where {C} = CHRS(C, "[:alnum:]_")            # \w within brackets

# PORT: regc_lex.c lexword
"""
Interpolate a bracket expression for word characters. Possibly ought to inquire whether there is a "word" character
class (regc_lex.c).
"""
function lexword(v::vars{C})::Nothing where {C}
    lexnest(v, backw(C))
    return nothing
end

# PORT: regc_lex.c next
"Get the next token; false on failure (regc_lex.c)."
function next(v::vars{C})::Bool where {C}
    # errors yield an infinite sequence of failures
    ISERR(v) && return false                        # the error has set nexttype to EOS

    # remember flavor of last token
    v.lasttype = v.nexttype

    # if we're nested and we've hit end, return to outer level
    if v.savenow != 0 && ATEOS(v)
        v.string = v.savestring
        v.now = v.savenow
        v.stop = v.savestop
        v.savenow = 0
        v.savestop = 0
    end

    # skip white space etc. if appropriate (not in literal or [])
    if v.cflags & REG_EXPANDED != 0
        (INCON(v, L_ERE) || INCON(v, L_BRE) || INCON(v, L_EBND) || INCON(v, L_BBND)) &&
            skip(v)
    end

    # handle EOS, depending on context
    if ATEOS(v)
        (INCON(v, L_ERE) || INCON(v, L_BRE) || INCON(v, L_Q)) && return RET(v, EOS)
        (INCON(v, L_EBND) || INCON(v, L_BBND)) && return FAILW(v, REG_EBRACE)
        return FAILW(v, REG_EBRACK)                 # L_BRACK, L_CEL, L_ECL, L_CCL
    end

    # okay, time to actually get a character
    c = CHRAT(v, v.now)
    v.now += 1

    # deal with the easy contexts, punt EREs to code below
    if INCON(v, L_BRE)                              # punt BREs to separate function
        return brenext(v, c)
    elseif INCON(v, L_Q)                            # literal strings are easy
        return RETV(v, PLAIN, c)
    elseif INCON(v, L_BBND) || INCON(v, L_EBND)     # bounds are fairly simple
        if CHR('0') <= c <= CHR('9')
            return RETV(v, DIGIT, DIGITVAL(c))
        elseif c == CHR(',')
            return RET(v, ',')
        elseif c == CHR('}')                        # ERE bound ends with }
            INCON(v, L_EBND) || return FAILW(v, REG_BADBR)
            INTOCON(v, L_ERE)
            if v.cflags & REG_ADVF != 0 && NEXT1(v, '?')
                v.now += 1
                NOTE(v, REG_UNONPOSIX)
                return RETV(v, '}', 0)
            end
            return RETV(v, '}', 1)
        elseif c == CHR('\\')                       # BRE bound ends with \}
            (INCON(v, L_BBND) && NEXT1(v, '}')) || return FAILW(v, REG_BADBR)
            v.now += 1
            INTOCON(v, L_BRE)
            return RET(v, '}')
        end
        return FAILW(v, REG_BADBR)
    elseif INCON(v, L_BRACK)                        # brackets are not too hard
        if c == CHR(']')
            LASTTYPE(v, '[') && return RETV(v, PLAIN, c)
            INTOCON(v, v.cflags & REG_EXTENDED != 0 ? L_ERE : L_BRE)
            return RET(v, ']')
        elseif c == CHR('\\')
            NOTE(v, REG_UBBS)
            v.cflags & REG_ADVF == 0 && return RETV(v, PLAIN, c)
            NOTE(v, REG_UNONPOSIX)
            ATEOS(v) && return FAILW(v, REG_EESCAPE)
            lexescape(v)
            # not all escapes okay here
            v.nexttype == PLAIN && return true
            if v.nexttype == CCLASS
                if v.nextvalue == Int('d')
                    lexnest(v, brbackd(C))
                elseif v.nextvalue == Int('s')
                    lexnest(v, brbacks(C))
                elseif v.nextvalue == Int('w')
                    lexnest(v, brbackw(C))
                else
                    return FAILW(v, REG_EESCAPE)
                end
                # lexnest done, back up and try again
                v.nexttype = v.lasttype
                return next(v)
            end
            # not one of the acceptable escapes
            return FAILW(v, REG_EESCAPE)
        elseif c == CHR('-')
            (LASTTYPE(v, '[') || NEXT1(v, ']')) && return RETV(v, PLAIN, c)
            return RETV(v, RANGE, c)
        elseif c == CHR('[')
            ATEOS(v) && return FAILW(v, REG_EBRACK)
            c2 = CHRAT(v, v.now)
            v.now += 1
            if c2 == CHR('.')
                INTOCON(v, L_CEL)
                # might or might not be locale-specific
                return RET(v, COLLEL)
            elseif c2 == CHR('=')
                INTOCON(v, L_ECL)
                NOTE(v, REG_ULOCALE)
                return RET(v, ECLASS)
            elseif c2 == CHR(':')
                INTOCON(v, L_CCL)
                NOTE(v, REG_ULOCALE)
                return RET(v, CCLASS)
            end
            v.now -= 1                              # oops
            return RETV(v, PLAIN, c)
        end
        return RETV(v, PLAIN, c)
    elseif INCON(v, L_CEL)                          # collating elements are easy
        if c == CHR('.') && NEXT1(v, ']')
            v.now += 1
            INTOCON(v, L_BRACK)
            return RETV(v, END, Int('.'))
        end
        return RETV(v, PLAIN, c)
    elseif INCON(v, L_ECL)                          # ditto equivalence classes
        if c == CHR('=') && NEXT1(v, ']')
            v.now += 1
            INTOCON(v, L_BRACK)
            return RETV(v, END, Int('='))
        end
        return RETV(v, PLAIN, c)
    elseif INCON(v, L_CCL)                          # ditto character classes
        if c == CHR(':') && NEXT1(v, ']')
            v.now += 1
            INTOCON(v, L_BRACK)
            return RETV(v, END, Int(':'))
        end
        return RETV(v, PLAIN, c)
    end

    # that got rid of everything except EREs and AREs

    # deal with EREs and AREs, except for backslashes
    if c == CHR('|')
        return RET(v, '|')
    elseif c == CHR('*') || c == CHR('+') || c == CHR('?')
        # three cases in C, alike but for the character
        if v.cflags & REG_ADVF != 0 && NEXT1(v, '?')
            v.now += 1
            NOTE(v, REG_UNONPOSIX)
            return RETV(v, Char(c), 0)
        end
        return RETV(v, Char(c), 1)
    elseif c == CHR('{')                            # bounds start or plain character
        v.cflags & REG_EXPANDED == 0 || skip(v)
        if ATEOS(v) || !iscdigit(CHRAT(v, v.now))
            NOTE(v, REG_UBRACES)
            NOTE(v, REG_UUNSPEC)
            return RETV(v, PLAIN, c)
        end
        NOTE(v, REG_UBOUNDS)
        INTOCON(v, L_EBND)
        return RET(v, '{')
    elseif c == CHR('(')                            # parenthesis, or advanced extension
        if v.cflags & REG_ADVF != 0 && NEXT1(v, '?')
            NOTE(v, REG_UNONPOSIX)
            v.now += 1
            c2 = CHRAT(v, v.now)
            v.now += 1
            if c2 == CHR(':')                       # non-capturing paren
                return RETV(v, '(', 0)
            elseif c2 == CHR('#')                   # comment
                while !ATEOS(v) && CHRAT(v, v.now) != CHR(')')
                    v.now += 1
                end
                ATEOS(v) || (v.now += 1)
                return next(v)
            elseif c2 == CHR('=')                   # positive lookahead
                NOTE(v, REG_ULOOKAHEAD)
                return RETV(v, LACON, 1)
            elseif c2 == CHR('!')                   # negative lookahead
                NOTE(v, REG_ULOOKAHEAD)
                return RETV(v, LACON, 0)
            end
            return FAILW(v, REG_BADRPT)
        end
        v.cflags & REG_NOSUB == 0 || return RETV(v, '(', 0)     # all parens non-capturing
        return RETV(v, '(', 1)
    elseif c == CHR(')')
        LASTTYPE(v, '(') && NOTE(v, REG_UUNSPEC)
        return RETV(v, ')', c)
    elseif c == CHR('[')                            # easy except for [[:<:]] and [[:>:]]
        return _lexbracket(v)
    elseif c == CHR('.')
        return RET(v, '.')
    elseif c == CHR('^')
        return RET(v, '^')
    elseif c == CHR('$')
        return RET(v, '$')
    elseif c == CHR('\\')                           # mostly punt backslashes to code below
        ATEOS(v) && return FAILW(v, REG_EESCAPE)
    else                                            # ordinary character
        return RETV(v, PLAIN, c)
    end

    # ERE/ARE backslash handling; backslash already eaten
    if v.cflags & REG_ADVF == 0                     # only AREs have non-trivial escapes
        c = CHRAT(v, v.now)
        if iscalnum(c)
            NOTE(v, REG_UBSALNUM)
            NOTE(v, REG_UUNSPEC)
        end
        v.now += 1
        return RETV(v, PLAIN, c)
    end
    lexescape(v)
    ISERR(v) && return FAILW(v, REG_EESCAPE)
    if v.nexttype == CCLASS                         # fudge at lexical level
        if v.nextvalue == Int('d')
            lexnest(v, backd(C))
        elseif v.nextvalue == Int('D')
            lexnest(v, backD(C))
        elseif v.nextvalue == Int('s')
            lexnest(v, backs(C))
        elseif v.nextvalue == Int('S')
            lexnest(v, backS(C))
        elseif v.nextvalue == Int('w')
            lexnest(v, backw(C))
        elseif v.nextvalue == Int('W')
            lexnest(v, backW(C))
        else
            return FAILW(v, REG_ASSERT)
        end
        # lexnest done, back up and try again
        v.nexttype = v.lasttype
        return next(v)
    end
    # otherwise, lexescape has already done the work
    return !ISERR(v)
end

# ORIGINAL: the `case CHR('[')` that `next` and `brenext` have word for word alike.
"The token of a `[` outside brackets: `[[:<:]]`, `[[:>:]]`, or the start of a bracket expression."
function _lexbracket(v::vars)::Bool
    p = v.now
    if HAVE(v, 6) &&
        CHRAT(v, p) == CHR('[') &&
        CHRAT(v, p + 1) == CHR(':') &&
        (CHRAT(v, p + 2) == CHR('<') || CHRAT(v, p + 2) == CHR('>')) &&
        CHRAT(v, p + 3) == CHR(':') &&
        CHRAT(v, p + 4) == CHR(']') &&
        CHRAT(v, p + 5) == CHR(']')
        c = CHRAT(v, p + 2)
        v.now += 6
        NOTE(v, REG_UNONPOSIX)
        return RET(v, c == CHR('<') ? '<' : '>')
    end
    INTOCON(v, L_BRACK)
    if NEXT1(v, '^')
        v.now += 1
        return RETV(v, '[', 0)
    end
    return RETV(v, '[', 1)
end

# PORT: regc_lex.c lexescape
"""
Parse an ARE backslash escape (backslash already eaten). Note slightly nonstandard use of the CCLASS type code
(regc_lex.c).
"""
function lexescape(v::vars{C})::Bool where {C}
    c = CHRAT(v, v.now)
    v.now += 1
    iscalnum(c) || return RETV(v, PLAIN, c)
    NOTE(v, REG_UNONPOSIX)
    if c == CHR('a')
        return RETV(v, PLAIN, chrnamed(v, CHRS(C, "alert"), CHR('\a')))
    elseif c == CHR('A')
        return RETV(v, SBEGIN, 0)
    elseif c == CHR('b')
        return RETV(v, PLAIN, CHR('\b'))
    elseif c == CHR('B')
        return RETV(v, PLAIN, CHR('\\'))
    elseif c == CHR('c')
        NOTE(v, REG_UUNPORT)
        ATEOS(v) && return FAILW(v, REG_EESCAPE)
        c = CHRAT(v, v.now) & 0o37
        v.now += 1
        return RETV(v, PLAIN, c)
    elseif c == CHR('d')
        NOTE(v, REG_ULOCALE)
        return RETV(v, CCLASS, Int('d'))
    elseif c == CHR('D')
        NOTE(v, REG_ULOCALE)
        return RETV(v, CCLASS, Int('D'))
    elseif c == CHR('e')
        NOTE(v, REG_UUNPORT)
        return RETV(v, PLAIN, chrnamed(v, CHRS(C, "ESC"), CHR('\e')))
    elseif c == CHR('f')
        return RETV(v, PLAIN, CHR('\f'))
    elseif c == CHR('m')
        return RET(v, '<')
    elseif c == CHR('M')
        return RET(v, '>')
    elseif c == CHR('n')
        return RETV(v, PLAIN, CHR('\n'))
    elseif c == CHR('r')
        return RETV(v, PLAIN, CHR('\r'))
    elseif c == CHR('s')
        NOTE(v, REG_ULOCALE)
        return RETV(v, CCLASS, Int('s'))
    elseif c == CHR('S')
        NOTE(v, REG_ULOCALE)
        return RETV(v, CCLASS, Int('S'))
    elseif c == CHR('t')
        return RETV(v, PLAIN, CHR('\t'))
    elseif c == CHR('u')
        c = lexdigits(v, 16, 4, 4)
        (ISERR(v) || c < CHR_MIN(C) || c > CHR_MAX(C)) && return FAILW(v, REG_EESCAPE)
        return RETV(v, PLAIN, c)
    elseif c == CHR('U')
        c = lexdigits(v, 16, 8, 8)
        (ISERR(v) || c < CHR_MIN(C) || c > CHR_MAX(C)) && return FAILW(v, REG_EESCAPE)
        return RETV(v, PLAIN, c)
    elseif c == CHR('v')
        return RETV(v, PLAIN, CHR('\v'))
    elseif c == CHR('w')
        NOTE(v, REG_ULOCALE)
        return RETV(v, CCLASS, Int('w'))
    elseif c == CHR('W')
        NOTE(v, REG_ULOCALE)
        return RETV(v, CCLASS, Int('W'))
    elseif c == CHR('x')
        NOTE(v, REG_UUNPORT)
        c = lexdigits(v, 16, 1, 255)                # REs >255 long outside spec
        (ISERR(v) || c < CHR_MIN(C) || c > CHR_MAX(C)) && return FAILW(v, REG_EESCAPE)
        return RETV(v, PLAIN, c)
    elseif c == CHR('y')
        NOTE(v, REG_ULOCALE)
        return RETV(v, WBDRY, 0)
    elseif c == CHR('Y')
        NOTE(v, REG_ULOCALE)
        return RETV(v, NWBDRY, 0)
    elseif c == CHR('Z')
        return RETV(v, SEND, 0)
    elseif CHR('0') <= c <= CHR('9')
        if c != CHR('0')
            save = v.now
            v.now -= 1                              # put first digit back
            c = lexdigits(v, 10, 1, 255)            # REs >255 long outside spec
            ISERR(v) && return FAILW(v, REG_EESCAPE)
            # ugly heuristic (first test is "exactly 1 digit?")
            if v.now - save == 0 || c <= v.nsubexp
                NOTE(v, REG_UBACKREF)
                return RETV(v, BACKREF, c)
            end
            # oops, doesn't look like it's a backref after all...
            v.now = save
            # and fall through into octal number
        end
        NOTE(v, REG_UUNPORT)
        v.now -= 1                                  # put first digit back
        c = lexdigits(v, 8, 1, 3)
        ISERR(v) && return FAILW(v, REG_EESCAPE)
        return RETV(v, PLAIN, c)
    end
    return FAILW(v, REG_EESCAPE)                    # unknown alphabetic escape
end

# PORT: regc_lex.c lexdigits
"""
Slurp up digits and return the chr value; errors signalled via ERR. This does not account for overflow; callers should
range-check the result if maxlen is large enough to make that possible (regc_lex.c).
"""
function lexdigits(v::vars{C}, base::Int, minlen::Int, maxlen::Int)::Int where {C}
    n = zero(uchr)                                  # unsigned to avoid overflow misbehavior
    len = 0
    while len < maxlen && !ATEOS(v)
        c = CHRAT(v, v.now)
        v.now += 1
        d = if CHR('0') <= c <= CHR('9')
            DIGITVAL(c)
        elseif CHR('a') <= c <= CHR('f')
            c - CHR('a') + 10
        elseif CHR('A') <= c <= CHR('F')
            c - CHR('A') + 10
        else
            v.now -= 1                              # oops, not a digit at all
            -1
        end

        if d >= base                                # not a plausible digit
            v.now -= 1
            d = -1
        end
        d < 0 && break                              # NOTE BREAK OUT
        n = n * (base % uchr) + d % uchr
        len += 1
    end
    len < minlen && ERR(v, REG_EESCAPE)

    return Int(n % C)
end

# PORT: regc_lex.c brenext
"""
Get the next BRE token; false on failure. This is much like EREs except for all the stupid backslashes and the
context-dependency of some things (regc_lex.c).
"""
function brenext(v::vars, c::Int)::Bool
    if c == CHR('*')
        (LASTTYPE(v, EMPTY) || LASTTYPE(v, '(') || LASTTYPE(v, '^')) &&
            return RETV(v, PLAIN, c)
        return RET(v, '*')
    elseif c == CHR('[')
        return _lexbracket(v)
    elseif c == CHR('.')
        return RET(v, '.')
    elseif c == CHR('^')
        LASTTYPE(v, EMPTY) && return RET(v, '^')
        if LASTTYPE(v, '(')
            NOTE(v, REG_UUNSPEC)
            return RET(v, '^')
        end
        return RETV(v, PLAIN, c)
    elseif c == CHR('$')
        v.cflags & REG_EXPANDED == 0 || skip(v)
        ATEOS(v) && return RET(v, '$')
        if NEXT2(v, '\\', ')')
            NOTE(v, REG_UUNSPEC)
            return RET(v, '$')
        end
        return RETV(v, PLAIN, c)
    elseif c != CHR('\\')
        return RETV(v, PLAIN, c)
    end

    ATEOS(v) && return FAILW(v, REG_EESCAPE)

    c = CHRAT(v, v.now)
    v.now += 1
    if c == CHR('{')
        INTOCON(v, L_BBND)
        NOTE(v, REG_UBOUNDS)
        return RET(v, '{')
    elseif c == CHR('(')
        return RETV(v, '(', 1)
    elseif c == CHR(')')
        return RETV(v, ')', c)
    elseif c == CHR('<')
        NOTE(v, REG_UNONPOSIX)
        return RET(v, '<')
    elseif c == CHR('>')
        NOTE(v, REG_UNONPOSIX)
        return RET(v, '>')
    elseif CHR('1') <= c <= CHR('9')
        NOTE(v, REG_UBACKREF)
        return RETV(v, BACKREF, DIGITVAL(c))
    end
    if iscalnum(c)
        NOTE(v, REG_UBSALNUM)
        NOTE(v, REG_UUNSPEC)
    end
    return RETV(v, PLAIN, c)
end

# PORT: regc_lex.c skip
"Skip white space and comments in expanded form (regc_lex.c)."
function skip(v::vars)::Nothing
    start = v.now

    while true
        while !ATEOS(v) && iscspace(CHRAT(v, v.now))
            v.now += 1
        end
        (ATEOS(v) || CHRAT(v, v.now) != CHR('#')) && break      # NOTE BREAK OUT
        while !ATEOS(v) && CHRAT(v, v.now) != CHR('\n')
            v.now += 1
        end
        # leave the newline to be picked up by the iscspace loop
    end

    v.now != start && NOTE(v, REG_UNONPOSIX)
    return nothing
end

# PORT: regc_lex.c newline
"The chr for a newline. This helps confine use of CHR to this source file (regc_lex.c)."
newline()::Int = CHR('\n')

# PORT: regc_lex.c chrnamed
"""
The chr known by the given (chr string) name, or `lastresort`. The code is a bit clumsy, but this routine gets only such
specialized use that it hardly matters (regc_lex.c).
"""
function chrnamed(v::vars{C}, name::Vector{C}, lastresort::Int)::Int where {C}
    errsave = v.err
    v.err = 0
    c = element(v, name, 1, length(name) + 1)
    e = v.err
    v.err = errsave

    e != 0 && return lastresort

    cv = range(v, c, c, false)::cvec{C}
    cv.nchrs == 0 && return lastresort
    return Int(cv.chrs[1])
end
