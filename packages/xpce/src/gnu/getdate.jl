# UPSTREAM: swipl-devel packages/xpce/src/gnu/getdate.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (C) 1984, 1989, 1990 Free Software Foundation, Inc.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# get_date: the time a text like "next monday 10:00 pst" or "2 days ago" names. getdate.c is the output of GNU Bison 1.25 for
# getdate-source.y; the copyright line is that of Bison's parser skeleton, whose special exception allows its use in a parser
# without restriction. The grammar and the scanner were written by Steven M. Bellovin, Rich $alz and Jim Berets and are in the
# public domain.
#
# What C compiles only with YYDEBUG, YYPURE, YYLSP_NEEDED, YYERROR_VERBOSE or TEST (its `main`) is not here, nor is
# __yy_memcpy, C's own copy loop for a compiler other than GNU's, nor are macros the parser does
# not use. C renames the parser's globals to gd_* for the linker; here they keep their own names, as fields of S_getdate.

# ── tokens ───────────────────────────────────────────────────────────────────────────────────────

# PORT: getdate.c tAGO
const tAGO = 258
# PORT: getdate.c tDAY
const tDAY = 259
# PORT: getdate.c tDAY_UNIT
const tDAY_UNIT = 260
# PORT: getdate.c tDAYZONE
const tDAYZONE = 261
# PORT: getdate.c tDST
const tDST = 262
# PORT: getdate.c tHOUR_UNIT
const tHOUR_UNIT = 263
# PORT: getdate.c tID
const tID = 264
# PORT: getdate.c tMERIDIAN
const tMERIDIAN = 265
# PORT: getdate.c tMINUTE_UNIT
const tMINUTE_UNIT = 266
# PORT: getdate.c tMONTH
const tMONTH = 267
# PORT: getdate.c tMONTH_UNIT
const tMONTH_UNIT = 268
# PORT: getdate.c tSEC_UNIT
const tSEC_UNIT = 269
# PORT: getdate.c tSNUMBER
const tSNUMBER = 270
# PORT: getdate.c tUNUMBER
const tUNUMBER = 271
# PORT: getdate.c tYEAR_UNIT
const tYEAR_UNIT = 272
# PORT: getdate.c tZONE
const tZONE = 273

# ── characters ───────────────────────────────────────────────────────────────────────────────────

# PORT: getdate.c IN_CTYPE_DOMAIN
"C's `isascii`."
@inline IN_CTYPE_DOMAIN(c::UInt8)::Bool = c < 0x80
# PORT: getdate.c ISSPACE
@inline ISSPACE(c::UInt8)::Bool = c == UInt8(' ') || 0x09 <= c <= 0x0d
# PORT: getdate.c ISALPHA
@inline ISALPHA(c::UInt8)::Bool =
    IN_CTYPE_DOMAIN(c) && (UInt8('a') <= c <= UInt8('z') || UInt8('A') <= c <= UInt8('Z'))
# PORT: getdate.c ISDIGIT
@inline ISDIGIT(c::UInt8)::Bool = UInt8('0') <= c <= UInt8('9')

# PORT: getdate.c EPOCH
const EPOCH = 1970
# PORT: getdate.c HOUR
"A time zone's hours in minutes."
@inline HOUR(x::Int)::Int = x * 60

# PORT: getdate.c _TABLE as TABLE
"An entry in the lexical lookup table. C ends a table with a row whose name is NULL."
struct TABLE
    name::String
    type::Int
    value::Int
end

# PORT: getdate.c _MERIDIAN as MERIDIAN
"Meridian: am, pm, or 24-hour style. It shares the union YYSTYPE with the numbers, so it is one."
const MERIDIAN = Int
const MERam = 0
const MERpm = 1
const MER24 = 2

# PORT: getdate.c YYSTYPE
"A semantic value: C's union of `Number` and `Meridian`."
const YYSTYPE = Int

# PORT: getdate.c yyInput as getdate_state
"""
The globals of getdate.c: the scanner's place in the text (C's `yyInput` points into it; here the text with its final 0 and the
position `yyPos` from 1), what the parser found, and the parser's `yychar`, `yylval` and `yynerrs`.
"""
mutable struct getdate_state
    yyInput::Vector{UInt8}
    yyPos::Int
    yyDayOrdinal::Int
    yyDayNumber::Int
    yyHaveDate::Int
    yyHaveDay::Int
    yyHaveRel::Int
    yyHaveTime::Int
    yyHaveZone::Int
    yyTimezone::Int
    yyDay::Int
    yyHour::Int
    yyMinutes::Int
    yyMonth::Int
    yySeconds::Int
    yyYear::Int
    yyMeridian::MERIDIAN
    yyRelDay::Int
    yyRelHour::Int
    yyRelMinutes::Int
    yyRelMonth::Int
    yyRelSeconds::Int
    yyRelYear::Int
    yychar::Int
    yylval::YYSTYPE
    yynerrs::Int
    getdate_state() = new(
        UInt8[0], 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, MERam, 0, 0, 0, 0, 0, 0,
        0, 0, 0
    )
end
const S_getdate = getdate_state()

# ── the parser's tables ──────────────────────────────────────────────────────────────────────────

# PORT: getdate.c YYFINAL
const YYFINAL = 61
# PORT: getdate.c YYFLAG
const YYFLAG = -32768
# PORT: getdate.c YYNTBASE
const YYNTBASE = 22

#! format: off
# PORT: getdate.c yytranslate
const yytranslate = Int[
       0,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,
       2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,
       2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,   20,    2,    2,   21,
       2,    2,    2,    2,    2,    2,    2,    2,    2,    2,   19,    2,    2,    2,    2,    2,
       2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,
       2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,
       2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,
       2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,
       2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,
       2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,
       2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,
       2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,
       2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,
       2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,
       2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,
       2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,    2,
       1,    2,    3,    4,    5,    6,    7,    8,    9,   10,   11,   12,   13,   14,   15,   16,
      17,   18,
]

# PORT: getdate.c yyr1
const yyr1 = Int[
         0,     22,     22,     23,     23,     23,     23,     23,     23,     24,
        24,     24,     24,     24,     25,     25,     25,     26,     26,     26,
        27,     27,     27,     27,     27,     27,     27,     27,     28,     28,
        29,     29,     29,     29,     29,     29,     29,     29,     29,     29,
        29,     29,     29,     29,     29,     29,     29,     29,     30,     31,
        31,
]

# PORT: getdate.c yyr2
const yyr2 = Int[
         0,      0,      2,      1,      1,      1,      1,      1,      1,      2,
         4,      4,      6,      6,      1,      1,      2,      1,      2,      2,
         3,      5,      3,      3,      2,      4,      2,      3,      2,      1,
         2,      2,      1,      2,      2,      1,      2,      2,      1,      2,
         2,      1,      2,      2,      1,      2,      2,      1,      1,      0,
         1,
]

# PORT: getdate.c yydefact
const yydefact = Int[
         1,      0,     17,     38,     15,     41,     44,      0,     35,     47,
         0,     48,     32,     14,      2,      3,      4,      6,      5,      7,
        29,      8,     18,     24,     37,     40,     43,     34,     46,     31,
        19,     36,     39,      9,     42,     26,     33,     45,      0,     30,
         0,      0,     16,     28,      0,     23,     27,     22,     49,     20,
        25,     50,     11,      0,     10,      0,     49,     21,     13,     12,
         0,      0,
]

# PORT: getdate.c yydefgoto
const yydefgoto = Int[
         1,     14,     15,     16,     17,     18,     19,     20,     21,     54,
]

# PORT: getdate.c yypact
const yypact = Int[
    -32768,      0,    -19, -32768, -32768, -32768, -32768,    -13, -32768, -32768,
        30,     15, -32768,     14, -32768, -32768, -32768, -32768, -32768, -32768,
        19, -32768, -32768,      4, -32768, -32768, -32768, -32768, -32768, -32768,
    -32768, -32768, -32768, -32768, -32768,     -6, -32768, -32768,     16, -32768,
        17,     23, -32768, -32768,     24, -32768, -32768, -32768,     27,     28,
    -32768, -32768, -32768,     29, -32768,     32,     -8, -32768, -32768, -32768,
        50, -32768,
]

# PORT: getdate.c yypgoto
const yypgoto = Int[
    -32768, -32768, -32768, -32768, -32768, -32768, -32768, -32768, -32768,     -5,
]

# PORT: getdate.c YYLAST
const YYLAST = 51

# PORT: getdate.c yytable
const yytable = Int[
        60,     22,     51,     23,      2,      3,      4,     58,      5,     45,
        46,      6,      7,      8,      9,     10,     11,     12,     13,     30,
        31,     42,     43,     32,     44,     33,     34,     35,     36,     37,
        38,     47,     39,     48,     40,     24,     41,     51,     25,     49,
        50,     26,     52,     27,     28,     56,     53,     29,     57,     55,
        61,     59,
]

# PORT: getdate.c yycheck
const yycheck = Int[
         0,     20,     10,     16,      4,      5,      6,     15,      8,     15,
        16,     11,     12,     13,     14,     15,     16,     17,     18,      4,
         5,      7,      3,      8,     20,     10,     11,     12,     13,     14,
        15,     15,     17,     16,     19,      5,     21,     10,      8,     16,
        16,     11,     15,     13,     14,     16,     19,     17,     16,     21,
         0,     56,
]
#! format: on

# PORT: getdate.c YYTRANSLATE
"The parser's number of token `x`; the tables are C's, indexed from 0."
@inline YYTRANSLATE(x::Int)::Int = 0 <= x <= 273 ? yytranslate[x + 1] : 32

# PORT: getdate.c YYEMPTY
const YYEMPTY = -2
# PORT: getdate.c YYEOF
const YYEOF = 0
# PORT: getdate.c YYTERROR
const YYTERROR = 1
# PORT: getdate.c YYINITDEPTH
const YYINITDEPTH = 200
# PORT: getdate.c YYMAXDEPTH
const YYMAXDEPTH = 10000

"C's `yyvsp[k]` in `yyparse`."
macro yyv(k)
    return esc(:(yyvs[yyvsp + $k + 1]))
end

# PORT: getdate.c yyparse
"""
Bison's parser with the grammar's actions: 0 if the text is a date, 1 if it is not. The stack pointers `yyssp` and `yyvsp` are
positions from 0 in `yyss` and `yyvs`.
"""
@pce function yyparse()::Int
    S = S_getdate
    yychar1 = 0                                        # lookahead token as an internal (translated) token number
    yystacksize = YYINITDEPTH
    yyss = zeros(Int, yystacksize)                     # the state stack
    yyvs = zeros(YYSTYPE, yystacksize)                 # the semantic value stack
    yyval::YYSTYPE = 0                                 # semantic values from the action routines
    yylen = 0
    yyn = 0

    yystate = 0
    yyerrstatus = 0                                    # number of tokens to shift before error messages enabled
    S.yynerrs = 0
    S.yychar = YYEMPTY                                 # Cause a token to be read.

    # Waste one element of value stack so that it stays on the same level as the state stack.
    yyssp = -1
    yyvsp = 0

    # Push a new state, which is found in yystate.
    @label yynewstate
    yyssp += 1
    yyss[yyssp + 1] = yystate

    if yyssp >= yystacksize - 1
        # Extend the stack
        if yystacksize >= YYMAXDEPTH
            yyerror("parser stack overflow")
            return 2
        end
        yystacksize *= 2
        if yystacksize > YYMAXDEPTH
            yystacksize = YYMAXDEPTH
        end
        resize!(yyss, yystacksize)
        resize!(yyvs, yystacksize)

        yyssp >= yystacksize - 1 && return 1
    end

    # Do appropriate processing given the current state. First try to decide what to do without reference to lookahead token.
    yyn = yypact[yystate + 1]
    yyn == YYFLAG && @goto yydefault

    # Not known => get a lookahead token if don't already have one.
    # yychar is either YYEMPTY or YYEOF or a valid token in external form.
    if S.yychar == YYEMPTY
        S.yychar = yylex()
    end

    # Convert token to internal form (in yychar1) for indexing tables with
    if S.yychar <= 0                                   # This means end of input.
        yychar1 = 0
        S.yychar = YYEOF                               # Don't call yylex any more
    else
        yychar1 = YYTRANSLATE(S.yychar)
    end

    yyn += yychar1
    (yyn < 0 || yyn > YYLAST || yycheck[yyn + 1] != yychar1) && @goto yydefault

    yyn = yytable[yyn + 1]

    # yyn is what to do for this token type in this state.
    # Negative => reduce, -yyn is rule number. Positive => shift, yyn is new state.
    # New state is final state => don't bother to shift, just return success.
    # 0, or most negative number => error.
    if yyn < 0
        yyn == YYFLAG && @goto yyerrlab
        yyn = -yyn
        @goto yyreduce
    elseif yyn == 0
        @goto yyerrlab
    end

    yyn == YYFINAL && return 0

    # Shift the lookahead token. Discard the token being shifted unless it is eof.
    if S.yychar != YYEOF
        S.yychar = YYEMPTY
    end

    yyvsp += 1
    yyvs[yyvsp + 1] = S.yylval

    # count tokens shifted since error; after three, turn off error status.
    if yyerrstatus != 0
        yyerrstatus -= 1
    end

    yystate = yyn
    @goto yynewstate

    # Do the default action for the current state.
    @label yydefault
    yyn = yydefact[yystate + 1]
    yyn == 0 && @goto yyerrlab

    # Do a reduction. yyn is the number of a rule to reduce with.
    @label yyreduce
    yylen = yyr2[yyn + 1]
    if yylen > 0
        yyval = @yyv(1 - yylen)                        # implement default value of the action
    end

    if yyn == 3
        S.yyHaveTime += 1
    elseif yyn == 4
        S.yyHaveZone += 1
    elseif yyn == 5
        S.yyHaveDate += 1
    elseif yyn == 6
        S.yyHaveDay += 1
    elseif yyn == 7
        S.yyHaveRel += 1
    elseif yyn == 9
        S.yyHour = @yyv(-1)
        S.yyMinutes = 0
        S.yySeconds = 0
        S.yyMeridian = @yyv(0)
    elseif yyn == 10
        S.yyHour = @yyv(-3)
        S.yyMinutes = @yyv(-1)
        S.yySeconds = 0
        S.yyMeridian = @yyv(0)
    elseif yyn == 11
        S.yyHour = @yyv(-3)
        S.yyMinutes = @yyv(-1)
        S.yyMeridian = MER24
        S.yyHaveZone += 1
        n = @yyv(0)
        S.yyTimezone = n < 0 ? (-n) % 100 + ((-n) ÷ 100) * 60 : -(n % 100 + (n ÷ 100) * 60)
    elseif yyn == 12
        S.yyHour = @yyv(-5)
        S.yyMinutes = @yyv(-3)
        S.yySeconds = @yyv(-1)
        S.yyMeridian = @yyv(0)
    elseif yyn == 13
        S.yyHour = @yyv(-5)
        S.yyMinutes = @yyv(-3)
        S.yySeconds = @yyv(-1)
        S.yyMeridian = MER24
        S.yyHaveZone += 1
        n = @yyv(0)
        S.yyTimezone = n < 0 ? (-n) % 100 + ((-n) ÷ 100) * 60 : -(n % 100 + (n ÷ 100) * 60)
    elseif yyn == 14
        S.yyTimezone = @yyv(0)
    elseif yyn == 15
        S.yyTimezone = @yyv(0) - 60
    elseif yyn == 16
        S.yyTimezone = @yyv(-1) - 60
    elseif yyn == 17
        S.yyDayOrdinal = 1
        S.yyDayNumber = @yyv(0)
    elseif yyn == 18
        S.yyDayOrdinal = 1
        S.yyDayNumber = @yyv(-1)
    elseif yyn == 19
        S.yyDayOrdinal = @yyv(-1)
        S.yyDayNumber = @yyv(0)
    elseif yyn == 20
        S.yyMonth = @yyv(-2)
        S.yyDay = @yyv(0)
    elseif yyn == 21
        # Interpret as YYYY/MM/DD if the first number >= 1000, otherwise as MM/DD/YY. The goal in recognizing YYYY/MM/DD is
        # solely to support legacy machine-generated dates like those in an RCS log listing. If you want portability, use the
        # ISO 8601 format.
        if @yyv(-4) >= 1000
            S.yyYear = @yyv(-4)
            S.yyMonth = @yyv(-2)
            S.yyDay = @yyv(0)
        else
            S.yyMonth = @yyv(-4)
            S.yyDay = @yyv(-2)
            S.yyYear = @yyv(0)
        end
    elseif yyn == 22
        # ISO 8601 format. yyyy-mm-dd.
        S.yyYear = @yyv(-2)
        S.yyMonth = -@yyv(-1)
        S.yyDay = -@yyv(0)
    elseif yyn == 23
        # e.g. 17-JUN-1992.
        S.yyDay = @yyv(-2)
        S.yyMonth = @yyv(-1)
        S.yyYear = -@yyv(0)
    elseif yyn == 24
        S.yyMonth = @yyv(-1)
        S.yyDay = @yyv(0)
    elseif yyn == 25
        S.yyMonth = @yyv(-3)
        S.yyDay = @yyv(-2)
        S.yyYear = @yyv(0)
    elseif yyn == 26
        S.yyMonth = @yyv(0)
        S.yyDay = @yyv(-1)
    elseif yyn == 27
        S.yyMonth = @yyv(-1)
        S.yyDay = @yyv(-2)
        S.yyYear = @yyv(0)
    elseif yyn == 28
        S.yyRelSeconds = -S.yyRelSeconds
        S.yyRelMinutes = -S.yyRelMinutes
        S.yyRelHour = -S.yyRelHour
        S.yyRelDay = -S.yyRelDay
        S.yyRelMonth = -S.yyRelMonth
        S.yyRelYear = -S.yyRelYear
    elseif yyn == 30
        S.yyRelYear += @yyv(-1) * @yyv(0)
    elseif yyn == 31
        S.yyRelYear += @yyv(-1) * @yyv(0)
    elseif yyn == 32
        S.yyRelYear += 1
    elseif yyn == 33
        S.yyRelMonth += @yyv(-1) * @yyv(0)
    elseif yyn == 34
        S.yyRelMonth += @yyv(-1) * @yyv(0)
    elseif yyn == 35
        S.yyRelMonth += 1
    elseif yyn == 36
        S.yyRelDay += @yyv(-1) * @yyv(0)
    elseif yyn == 37
        S.yyRelDay += @yyv(-1) * @yyv(0)
    elseif yyn == 38
        S.yyRelDay += 1
    elseif yyn == 39
        S.yyRelHour += @yyv(-1) * @yyv(0)
    elseif yyn == 40
        S.yyRelHour += @yyv(-1) * @yyv(0)
    elseif yyn == 41
        S.yyRelHour += 1
    elseif yyn == 42
        S.yyRelMinutes += @yyv(-1) * @yyv(0)
    elseif yyn == 43
        S.yyRelMinutes += @yyv(-1) * @yyv(0)
    elseif yyn == 44
        S.yyRelMinutes += 1
    elseif yyn == 45
        S.yyRelSeconds += @yyv(-1) * @yyv(0)
    elseif yyn == 46
        S.yyRelSeconds += @yyv(-1) * @yyv(0)
    elseif yyn == 47
        S.yyRelSeconds += 1
    elseif yyn == 48
        n = @yyv(0)
        if S.yyHaveTime != 0 && S.yyHaveDate != 0 && S.yyHaveRel == 0
            S.yyYear = n
        else
            if n > 10000
                S.yyHaveDate += 1
                S.yyDay = n % 100
                S.yyMonth = (n ÷ 100) % 100
                S.yyYear = n ÷ 10000
            else
                S.yyHaveTime += 1
                if n < 100
                    S.yyHour = n
                    S.yyMinutes = 0
                else
                    S.yyHour = n ÷ 100
                    S.yyMinutes = n % 100
                end
                S.yySeconds = 0
                S.yyMeridian = MER24
            end
        end
    elseif yyn == 49
        yyval = MER24
    elseif yyn == 50
        yyval = @yyv(0)
    end

    yyvsp -= yylen
    yyssp -= yylen

    yyvsp += 1
    yyvs[yyvsp + 1] = yyval

    # Now "shift" the result of the reduction. Determine what state that goes to, based on the state we popped back to and the
    # rule number reduced by.
    yyn = yyr1[yyn + 1]

    yystate = yypgoto[yyn - YYNTBASE + 1] + yyss[yyssp + 1]
    if yystate >= 0 && yystate <= YYLAST && yycheck[yystate + 1] == yyss[yyssp + 1]
        yystate = yytable[yystate + 1]
    else
        yystate = yydefgoto[yyn - YYNTBASE + 1]
    end

    @goto yynewstate

    @label yyerrlab                                    # here on detecting error
    if yyerrstatus == 0
        # If not already recovering from an error, report this error.
        S.yynerrs += 1
        yyerror("parse error")
    end

    # C's yyerrlab1: here on error raised explicitly by an action
    if yyerrstatus == 3
        # if just tried and failed to reuse lookahead token after an error, discard it.
        # return failure if at end of input
        S.yychar == YYEOF && return 1
        S.yychar = YYEMPTY
    end

    # Else will try to reuse lookahead token after shifting the error token.
    yyerrstatus = 3                                    # Each real token shifted decrements this

    @goto yyerrhandle

    # C's yyerrdefault (current state does not do anything special for the error token) and yyerrpop: pop the current state
    # because it cannot handle the error token
    @label yyerrpop
    yyssp == 0 && return 1
    yyvsp -= 1
    yyssp -= 1
    yystate = yyss[yyssp + 1]

    @label yyerrhandle
    yyn = yypact[yystate + 1]
    yyn == YYFLAG && @goto yyerrpop

    yyn += YYTERROR
    (yyn < 0 || yyn > YYLAST || yycheck[yyn + 1] != YYTERROR) && @goto yyerrpop

    yyn = yytable[yyn + 1]
    if yyn < 0
        yyn == YYFLAG && @goto yyerrpop
        yyn = -yyn
        @goto yyreduce
    elseif yyn == 0
        @goto yyerrpop
    end

    yyn == YYFINAL && return 0

    yyvsp += 1
    yyvs[yyvsp + 1] = S.yylval

    yystate = yyn
    @goto yynewstate
end

# ── the scanner's tables ─────────────────────────────────────────────────────────────────────────

# PORT: getdate.c MonthDayTable
"Month and day table."
const MonthDayTable = TABLE[
    TABLE("january", tMONTH, 1),
    TABLE("february", tMONTH, 2),
    TABLE("march", tMONTH, 3),
    TABLE("april", tMONTH, 4),
    TABLE("may", tMONTH, 5),
    TABLE("june", tMONTH, 6),
    TABLE("july", tMONTH, 7),
    TABLE("august", tMONTH, 8),
    TABLE("september", tMONTH, 9),
    TABLE("sept", tMONTH, 9),
    TABLE("october", tMONTH, 10),
    TABLE("november", tMONTH, 11),
    TABLE("december", tMONTH, 12),
    TABLE("sunday", tDAY, 0),
    TABLE("monday", tDAY, 1),
    TABLE("tuesday", tDAY, 2),
    TABLE("tues", tDAY, 2),
    TABLE("wednesday", tDAY, 3),
    TABLE("wednes", tDAY, 3),
    TABLE("thursday", tDAY, 4),
    TABLE("thur", tDAY, 4),
    TABLE("thurs", tDAY, 4),
    TABLE("friday", tDAY, 5),
    TABLE("saturday", tDAY, 6)
]

# PORT: getdate.c UnitsTable
"Time units table."
const UnitsTable = TABLE[
    TABLE("year", tYEAR_UNIT, 1),
    TABLE("month", tMONTH_UNIT, 1),
    TABLE("fortnight", tDAY_UNIT, 14),
    TABLE("week", tDAY_UNIT, 7),
    TABLE("day", tDAY_UNIT, 1),
    TABLE("hour", tHOUR_UNIT, 1),
    TABLE("minute", tMINUTE_UNIT, 1),
    TABLE("min", tMINUTE_UNIT, 1),
    TABLE("second", tSEC_UNIT, 1),
    TABLE("sec", tSEC_UNIT, 1)
]

# PORT: getdate.c OtherTable
"Assorted relative-time words."
const OtherTable = TABLE[
    TABLE("tomorrow", tMINUTE_UNIT, 1 * 24 * 60),
    TABLE("yesterday", tMINUTE_UNIT, -1 * 24 * 60),
    TABLE("today", tMINUTE_UNIT, 0),
    TABLE("now", tMINUTE_UNIT, 0),
    TABLE("last", tUNUMBER, -1),
    TABLE("this", tMINUTE_UNIT, 0),
    TABLE("next", tUNUMBER, 2),
    TABLE("first", tUNUMBER, 1),
    TABLE("third", tUNUMBER, 3),
    TABLE("fourth", tUNUMBER, 4),
    TABLE("fifth", tUNUMBER, 5),
    TABLE("sixth", tUNUMBER, 6),
    TABLE("seventh", tUNUMBER, 7),
    TABLE("eighth", tUNUMBER, 8),
    TABLE("ninth", tUNUMBER, 9),
    TABLE("tenth", tUNUMBER, 10),
    TABLE("eleventh", tUNUMBER, 11),
    TABLE("twelfth", tUNUMBER, 12),
    TABLE("ago", tAGO, 1)
]

# PORT: getdate.c TimezoneTable
"The timezone table (C keeps more rows under `#if 0`)."
const TimezoneTable = TABLE[
    TABLE("gmt", tZONE, HOUR(0)),           # Greenwich Mean
    TABLE("ut", tZONE, HOUR(0)),            # Universal (Coordinated)
    TABLE("utc", tZONE, HOUR(0)),
    TABLE("wet", tZONE, HOUR(0)),           # Western European
    TABLE("bst", tDAYZONE, HOUR(0)),        # British Summer
    TABLE("wat", tZONE, HOUR(1)),           # West Africa
    TABLE("at", tZONE, HOUR(2)),            # Azores
    TABLE("ast", tZONE, HOUR(4)),           # Atlantic Standard
    TABLE("adt", tDAYZONE, HOUR(4)),        # Atlantic Daylight
    TABLE("est", tZONE, HOUR(5)),           # Eastern Standard
    TABLE("edt", tDAYZONE, HOUR(5)),        # Eastern Daylight
    TABLE("cst", tZONE, HOUR(6)),           # Central Standard
    TABLE("cdt", tDAYZONE, HOUR(6)),        # Central Daylight
    TABLE("mst", tZONE, HOUR(7)),           # Mountain Standard
    TABLE("mdt", tDAYZONE, HOUR(7)),        # Mountain Daylight
    TABLE("pst", tZONE, HOUR(8)),           # Pacific Standard
    TABLE("pdt", tDAYZONE, HOUR(8)),        # Pacific Daylight
    TABLE("yst", tZONE, HOUR(9)),           # Yukon Standard
    TABLE("ydt", tDAYZONE, HOUR(9)),        # Yukon Daylight
    TABLE("hst", tZONE, HOUR(10)),          # Hawaii Standard
    TABLE("hdt", tDAYZONE, HOUR(10)),       # Hawaii Daylight
    TABLE("cat", tZONE, HOUR(10)),          # Central Alaska
    TABLE("ahst", tZONE, HOUR(10)),         # Alaska-Hawaii Standard
    TABLE("nt", tZONE, HOUR(11)),           # Nome
    TABLE("idlw", tZONE, HOUR(12)),         # International Date Line West
    TABLE("cet", tZONE, -HOUR(1)),          # Central European
    TABLE("met", tZONE, -HOUR(1)),          # Middle European
    TABLE("mewt", tZONE, -HOUR(1)),         # Middle European Winter
    TABLE("mest", tDAYZONE, -HOUR(1)),      # Middle European Summer
    TABLE("mesz", tDAYZONE, -HOUR(1)),      # Middle European Summer
    TABLE("swt", tZONE, -HOUR(1)),          # Swedish Winter
    TABLE("sst", tDAYZONE, -HOUR(1)),       # Swedish Summer
    TABLE("fwt", tZONE, -HOUR(1)),          # French Winter
    TABLE("fst", tDAYZONE, -HOUR(1)),       # French Summer
    TABLE("eet", tZONE, -HOUR(2)),          # Eastern Europe, USSR Zone 1
    TABLE("bt", tZONE, -HOUR(3)),           # Baghdad, USSR Zone 2
    TABLE("zp4", tZONE, -HOUR(4)),          # USSR Zone 3
    TABLE("zp5", tZONE, -HOUR(5)),          # USSR Zone 4
    TABLE("zp6", tZONE, -HOUR(6)),          # USSR Zone 5
    TABLE("wast", tZONE, -HOUR(7)),         # West Australian Standard
    TABLE("wadt", tDAYZONE, -HOUR(7)),      # West Australian Daylight
    TABLE("cct", tZONE, -HOUR(8)),          # China Coast, USSR Zone 7
    TABLE("jst", tZONE, -HOUR(9)),          # Japan Standard, USSR Zone 8
    TABLE("east", tZONE, -HOUR(10)),        # Eastern Australian Standard
    TABLE("eadt", tDAYZONE, -HOUR(10)),     # Eastern Australian Daylight
    TABLE("gst", tZONE, -HOUR(10)),         # Guam Standard, USSR Zone 9
    TABLE("nzt", tZONE, -HOUR(12)),         # New Zealand
    TABLE("nzst", tZONE, -HOUR(12)),        # New Zealand Standard
    TABLE("nzdt", tDAYZONE, -HOUR(12)),     # New Zealand Daylight
    TABLE("idle", tZONE, -HOUR(12))        # International Date Line East
]

# PORT: getdate.c MilitaryTable
"Military timezone table."
const MilitaryTable = TABLE[
    TABLE("a", tZONE, HOUR(1)),
    TABLE("b", tZONE, HOUR(2)),
    TABLE("c", tZONE, HOUR(3)),
    TABLE("d", tZONE, HOUR(4)),
    TABLE("e", tZONE, HOUR(5)),
    TABLE("f", tZONE, HOUR(6)),
    TABLE("g", tZONE, HOUR(7)),
    TABLE("h", tZONE, HOUR(8)),
    TABLE("i", tZONE, HOUR(9)),
    TABLE("k", tZONE, HOUR(10)),
    TABLE("l", tZONE, HOUR(11)),
    TABLE("m", tZONE, HOUR(12)),
    TABLE("n", tZONE, HOUR(-1)),
    TABLE("o", tZONE, HOUR(-2)),
    TABLE("p", tZONE, HOUR(-3)),
    TABLE("q", tZONE, HOUR(-4)),
    TABLE("r", tZONE, HOUR(-5)),
    TABLE("s", tZONE, HOUR(-6)),
    TABLE("t", tZONE, HOUR(-7)),
    TABLE("u", tZONE, HOUR(-8)),
    TABLE("v", tZONE, HOUR(-9)),
    TABLE("w", tZONE, HOUR(-10)),
    TABLE("x", tZONE, HOUR(-11)),
    TABLE("y", tZONE, HOUR(-12)),
    TABLE("z", tZONE, HOUR(0))
]

# ── the scanner and get_date ─────────────────────────────────────────────────────────────────────

# PORT: getdate.c yyerror
@pce function yyerror(s::String)::Int
    return 0
end

# PORT: getdate.c ToHour
@pce function ToHour(Hours::Int, Meridian::MERIDIAN)::Int
    if Meridian == MER24
        if Hours < 0 || Hours > 23
            return -1
        end
        return Hours
    elseif Meridian == MERam
        if Hours < 1 || Hours > 12
            return -1
        end
        if Hours == 12
            Hours = 0
        end
        return Hours
    elseif Meridian == MERpm
        if Hours < 1 || Hours > 12
            return -1
        end
        if Hours == 12
            Hours = 0
        end
        return Hours + 12
    else
        error("xpce: ToHour: no meridian: $Meridian")  # C stops the program here
    end
end

# PORT: getdate.c ToYear
@pce function ToYear(Year::Int)::Int
    if Year < 0
        Year = -Year
    end

    # XPG4 suggests that years 00-68 map to 2000-2068, and years 69-99 map to 1969-1999.
    if Year < 69
        Year += 2000
    elseif Year < 100
        Year += 1900
    end

    return Year
end

"The loop `for (tp = table; tp->name; tp++)` of `LookupWord`: the token of the word `buff`, 0 if `table` has none."
function _lookup_table(table::Vector{TABLE}, buff::String)::Int
    for tp in table
        if buff == tp.name
            S_getdate.yylval = tp.value
            return tp.type
        end
    end
    return 0
end

# PORT: getdate.c LookupWord
"The token of the word `buff` (letters and periods); its value goes to `yylval`."
@pce function LookupWord(buff::String)::Int
    S = S_getdate

    # Make it lowercase.
    buff = lowercase(buff)

    if buff == "am" || buff == "a.m."
        S.yylval = MERam
        return tMERIDIAN
    end
    if buff == "pm" || buff == "p.m."
        S.yylval = MERpm
        return tMERIDIAN
    end

    # See if we have an abbreviation for a month.
    if ncodeunits(buff) == 3
        abbrev = true
    elseif ncodeunits(buff) == 4 && buff[4] == '.'
        abbrev = true
        buff = buff[1:3]
    else
        abbrev = false
    end

    for tp in MonthDayTable
        if abbrev
            if startswith(tp.name, buff)
                S.yylval = tp.value
                return tp.type
            end
        elseif buff == tp.name
            S.yylval = tp.value
            return tp.type
        end
    end

    t = _lookup_table(TimezoneTable, buff)
    t != 0 && return t

    if buff == "dst"
        return tDST
    end

    t = _lookup_table(UnitsTable, buff)
    t != 0 && return t

    # Strip off any plural and try the units table again.
    if buff[end] == 's'
        t = _lookup_table(UnitsTable, buff[1:(end - 1)])
        t != 0 && return t
    end

    t = _lookup_table(OtherTable, buff)
    t != 0 && return t

    # Military timezones.
    if ncodeunits(buff) == 1 && ISALPHA(codeunit(buff, 1))
        t = _lookup_table(MilitaryTable, buff)
        t != 0 && return t
    end

    # Drop out any periods and try the timezone table again.
    if '.' in buff
        t = _lookup_table(TimezoneTable, replace(buff, "." => ""))
        t != 0 && return t
    end

    return tID
end

# PORT: getdate.c yylex
"""
The next token. Another character is its own token; one above 127 is negative in C's `char`, which the parser takes for the end
of the text. A number is C's `int`, which wraps.
"""
@pce function yylex()::Int
    S = S_getdate
    text = S.yyInput

    while true
        while ISSPACE(text[S.yyPos])
            S.yyPos += 1
        end

        c = text[S.yyPos]
        if ISDIGIT(c) || c == UInt8('-') || c == UInt8('+')
            if c == UInt8('-') || c == UInt8('+')
                sign = c == UInt8('-') ? -1 : 1
                S.yyPos += 1
                if !ISDIGIT(text[S.yyPos])
                    # skip the '-' sign
                    continue
                end
            else
                sign = 0
            end
            S.yylval = 0
            while ISDIGIT(text[S.yyPos])
                S.yylval = Int((10 * S.yylval + Int(text[S.yyPos] - UInt8('0'))) % Int32)
                S.yyPos += 1
            end
            if sign < 0
                S.yylval = -S.yylval
            end
            return sign != 0 ? tSNUMBER : tUNUMBER
        end
        if ISALPHA(c)
            buff = UInt8[]
            c = text[S.yyPos]
            while ISALPHA(c) || c == UInt8('.')
                if length(buff) < 19                   # C: char buff[20]
                    push!(buff, c)
                end
                S.yyPos += 1
                c = text[S.yyPos]
            end
            return LookupWord(String(buff))
        end
        if c != UInt8('(')
            S.yyPos += 1
            return Int(c % Int8)
        end
        Count = 0
        while true
            c = text[S.yyPos]
            S.yyPos += 1
            if c == 0x00
                return Int(c)
            end
            if c == UInt8('(')
                Count += 1
            elseif c == UInt8(')')
                Count -= 1
            end
            Count > 0 || break
        end
    end
end

# PORT: getdate.c TM_YEAR_ORIGIN
const TM_YEAR_ORIGIN = 1900

# PORT: getdate.c difftm
"Yield A - B, measured in seconds."
@pce function difftm(a::struct_tm, b::struct_tm)::Int
    ay = Int(a.tm_year) + (TM_YEAR_ORIGIN - 1)
    by = Int(b.tm_year) + (TM_YEAR_ORIGIN - 1)
    days = Int(a.tm_yday) - Int(b.tm_yday)             # difference in day of year
    days += (ay >> 2) - (by >> 2)                      # + intervening leap days
    days -= ay ÷ 100 - by ÷ 100
    days += ((ay ÷ 100) >> 2) - ((by ÷ 100) >> 2)
    days += (ay - by) * 365                            # + difference in years * 365
    return (
        60 * (
            60 * (24 * days + (Int(a.tm_hour) - Int(b.tm_hour))) +
            (Int(a.tm_min) - Int(b.tm_min))
        ) + (Int(a.tm_sec) - Int(b.tm_sec))
    )
end

"C's struct assignment `to = from`."
function _assign_tm(to::struct_tm, from::struct_tm)::struct_tm
    for i in 1:fieldcount(struct_tm)
        setfield!(to, i, getfield(from, i))
    end
    return to
end

# PORT: getdate.c get_date
"The time the text `p` names, relative to `now` (`nothing`: the current time); -1 if it is no date."
@pce function get_date(p::String, now::Union{Nothing, Int})::Int
    S = S_getdate
    tm = struct_tm()
    tm0 = struct_tm()

    S.yyInput = push!(collect(UInt8, codeunits(p)), 0x00)
    S.yyPos = 1
    Start = now !== nothing ? now : libc_time()
    tmp = libc_localtime(Start)::struct_tm
    S.yyYear = tmp.tm_year + TM_YEAR_ORIGIN
    S.yyMonth = tmp.tm_mon + 1
    S.yyDay = tmp.tm_mday
    S.yyHour = tmp.tm_hour
    S.yyMinutes = tmp.tm_min
    S.yySeconds = tmp.tm_sec
    S.yyMeridian = MER24
    S.yyRelSeconds = 0
    S.yyRelMinutes = 0
    S.yyRelHour = 0
    S.yyRelDay = 0
    S.yyRelMonth = 0
    S.yyRelYear = 0
    S.yyHaveDate = 0
    S.yyHaveDay = 0
    S.yyHaveRel = 0
    S.yyHaveTime = 0
    S.yyHaveZone = 0

    if yyparse() != 0 ||
        S.yyHaveTime > 1 ||
        S.yyHaveZone > 1 ||
        S.yyHaveDate > 1 ||
        S.yyHaveDay > 1
        return -1
    end

    tm.tm_year = (ToYear(S.yyYear) - TM_YEAR_ORIGIN + S.yyRelYear) % Cint
    tm.tm_mon = (S.yyMonth - 1 + S.yyRelMonth) % Cint
    tm.tm_mday = (S.yyDay + S.yyRelDay) % Cint
    if S.yyHaveTime != 0 || (S.yyHaveRel != 0 && S.yyHaveDate == 0 && S.yyHaveDay == 0)
        tm.tm_hour = ToHour(S.yyHour, S.yyMeridian)
        if tm.tm_hour < 0
            return -1
        end
        tm.tm_min = S.yyMinutes % Cint
        tm.tm_sec = S.yySeconds % Cint
    else
        tm.tm_hour = tm.tm_min = tm.tm_sec = 0
    end
    tm.tm_hour = (tm.tm_hour + S.yyRelHour) % Cint
    tm.tm_min = (tm.tm_min + S.yyRelMinutes) % Cint
    tm.tm_sec = (tm.tm_sec + S.yyRelSeconds) % Cint
    tm.tm_isdst = -1
    _assign_tm(tm0, tm)

    Start = libc_mktime(tm)

    if Start == -1
        # Guard against falsely reporting errors near the time_t boundaries when parsing times in other time zones. For
        # example, if the min time_t value is 1970-01-01 00:00:00 UTC and we are 8 hours ahead of UTC, then the min localtime
        # value is 1970-01-01 08:00:00; if we apply mktime to 1970-01-01 00:00:00 we will get an error, so we apply mktime to
        # 1970-01-02 08:00:00 instead and adjust the time zone by 24 hours to compensate. This algorithm assumes that there is
        # no DST transition within a day of the time_t boundaries.
        if S.yyHaveZone != 0
            _assign_tm(tm, tm0)
            if tm.tm_year <= EPOCH - TM_YEAR_ORIGIN
                tm.tm_mday += Cint(1)
                S.yyTimezone -= 24 * 60
            else
                tm.tm_mday -= Cint(1)
                S.yyTimezone += 24 * 60
            end
            Start = libc_mktime(tm)
        end

        if Start == -1
            return Start
        end
    end

    if S.yyHaveDay != 0 && S.yyHaveDate == 0
        days =
            (S.yyDayNumber - tm.tm_wday + 7) % 7 +
            7 * (S.yyDayOrdinal - (0 < S.yyDayOrdinal))
        tm.tm_mday = (tm.tm_mday + days) % Cint
        Start = libc_mktime(tm)
        if Start == -1
            return Start
        end
    end

    if S.yyHaveZone != 0
        delta = S.yyTimezone * 60 + difftm(tm, libc_gmtime(Start)::struct_tm)
        if (Start + delta < Start) != (delta < 0)
            return -1                                  # time_t overflow
        end
        Start += delta
    end

    return Start
end
