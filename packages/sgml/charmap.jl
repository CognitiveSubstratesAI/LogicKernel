# UPSTREAM: swipl-devel packages/sgml/charmap.c @ 8161f403ecdb
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2011, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13SG1 (packages/sgml/charmap.c): the default character classes and character functions.

# PORT: charmap.c char_range
# DIVERGES: `from` and `to` are 0-based character codes, the array is 1-based.
function char_range(map::dtd_charclass, from::Int, to::Int, msk::UInt8)::Nothing
    for i in from:to
        map.class[i + 1] |= msk
    end
    return nothing
end

# PORT: charmap.c new_charclass
"The default classification of the characters 0..255 (charmap.c)."
function new_charclass()::dtd_charclass
    map = dtd_charclass()
    ca = map.class

    char_range(map, Int('a'), Int('z'), sgml_CH_LCLETTER)
    char_range(map, Int('A'), Int('Z'), sgml_CH_LCLETTER)
    char_range(map, Int('0'), Int('9'), sgml_CH_DIGIT)

    ca[Int('.') + 1] |= sgml_CH_CNM
    ca[Int('-') + 1] |= sgml_CH_CNM
    ca[183 + 1] |= sgml_CH_CNM                  # XML
    ca[Int(':') + 1] |= sgml_CH_CNMSTRT         # HTML and XML
    ca[Int('_') + 1] |= sgml_CH_CNMSTRT         # HTML and XML

    char_range(map, 192, 214, sgml_CH_CNMSTRT)  # XML ISO-LATIN-1 accented chars
    char_range(map, 216, 246, sgml_CH_CNMSTRT)
    char_range(map, 248, 255, sgml_CH_CNMSTRT)

    ca[Int('\t') + 1] |= sgml_CH_WHITE
    ca[Int(' ') + 1] |= sgml_CH_WHITE
    ca[Int('\r') + 1] |= sgml_CH_RE
    ca[Int('\n') + 1] |= sgml_CH_RS

    return map
end

# PORT: charmap.c new_charfunc
"The default characters of the SGML functions (charmap.c)."
function new_charfunc()::dtd_charfunc
    f = dtd_charfunc()
    cf = f.func

    cf[CF_STAGO + 1] = ichar('<')
    cf[CF_STAGC + 1] = ichar('>')
    cf[CF_ETAGO1 + 1] = ichar('<')
    cf[CF_ETAGO2 + 1] = ichar('/')
    cf[CF_VI + 1] = ichar('=')
    cf[CF_NS + 1] = ichar(':')
    cf[CF_LIT + 1] = ichar('"')
    cf[CF_LITA + 1] = ichar('\'')
    cf[CF_PERO + 1] = ichar('%')
    cf[CF_ERO + 1] = ichar('&')
    cf[CF_ERC + 1] = ichar(';')
    cf[CF_MDO1 + 1] = ichar('<')
    cf[CF_MDO2 + 1] = ichar('!')
    cf[CF_MDC + 1] = ichar('>')
    cf[CF_PRO1 + 1] = ichar('<')
    cf[CF_PRO2 + 1] = ichar('?')
    cf[CF_PRC + 1] = ichar('>')
    cf[CF_GRPO + 1] = ichar('(')
    cf[CF_GRPC + 1] = ichar(')')
    cf[CF_SEQ + 1] = ichar(',')
    cf[CF_AND + 1] = ichar('&')
    cf[CF_OR + 1] = ichar('|')
    cf[CF_OPT + 1] = ichar('?')
    cf[CF_PLUS + 1] = ichar('+')
    cf[CF_DSO + 1] = ichar('[')
    cf[CF_DSC + 1] = ichar(']')
    cf[CF_REP + 1] = ichar('*')
    cf[CF_RS + 1] = ichar('\n')
    cf[CF_RE + 1] = ichar('\r')
    cf[CF_CMT + 1] = ichar('-')

    return f
end
