# ORIGINAL: S13XRGX3's test of xpce's regular expression engine (packages/xpce/src/rgx); upstream has no table of cases, its
# rgx/test.c is a command that prints the offsets of one match.
# Every expected row is the answer of upstream's own C at 8d0882112972, built with gcc: a small driver compiles each
# expression and matches it as src/txt/regex.c does, through a fetch function. The driver, the list of cases and the
# generator of this file are the evidence of the step. The engine holds no terms, so there is no term type to choose.
#
# A row: [compile's code], and after 0 also: number of subexpressions, `re_info`, exec's code, with REG_EXPECT the two
# offsets of `rm_extend`, and after a match the offsets of start and end of each entry asked for. -9 is an entry that
# exec did not touch.
using Test

include(joinpath(@__DIR__, "..", "src", "rgx", "rgx.jl"))
using .rgx: charA, charW, regmatch_t, rm_detail_t, re_error, re_free
using .rgx: REG_ADVF, REG_BASIC, REG_BOSONLY, REG_EXPANDED, REG_EXPECT, REG_FAKE, REG_ICASE
using .rgx: REG_NEWLINE, REG_NLANCH, REG_NLSTOP, REG_NOSUB, REG_NOTBOL, REG_NOTEOL,
    REG_QUOTE, REG_SMALL
const ADV = rgx.REG_ADVANCED
const EXT = rgx.REG_EXTENDED

"The characters of `s` as the engine takes them."
chars(::Type{C}, s::String) where {C} = C[C(UInt32(c)) for c in s]

re_compile(re, s::Vector{charA}, flags) = rgx.re_compileA(re, s, length(s), Int(flags))
re_compile(re, s::Vector{charW}, flags) = rgx.re_compileW(re, s, length(s), Int(flags))
re_exec(re, s::Vector{charA}, args...) = rgx.re_execA(re, s, args...)
re_exec(re, s::Vector{charW}, args...) = rgx.re_execW(re, s, args...)

"The answer of one match: exec's code, the reported extension, the offsets."
function match_row(
    re, text::Vector{C}, fetch, closure, eflags, nmatch, offset, len
) where {C}
    details = rm_detail_t(regmatch_t(-7, -7))
    m = fill(regmatch_t(-9, -9), max(nmatch, 1))
    code = re_exec(re, text, offset, len, fetch, closure, details, nmatch, m, Int(eflags))
    row = [code]
    e = details.rm_extend
    e == regmatch_t(-7, -7) || push!(row, e.rm_so, e.rm_eo)
    if code == 0
        for i in 1:nmatch
            push!(row, m[i].rm_so, m[i].rm_eo)
        end
    end
    return row
end

"""
The row of an expression and a text. The text is read twice, by a fetch function (as xpce does) and directly; if the two
answers differ, both are in the row, which then equals no expected one.
"""
function answer(
    ::Type{C}, re::String, text::String, cflags, eflags, nmatch, offset
) where {C}
    r = rgx.regex()
    code = re_compile(r, chars(C, re), cflags)
    code == 0 || return [code]
    t = chars(C, text)
    n = nmatch === nothing ? r.re_nsub + 1 : nmatch
    fetched = match_row(
        r, C[], (p, v) -> Int(v[p + 1]), t, eflags, n, offset, length(t) - offset
    )
    direct = match_row(r, t, nothing, nothing, eflags, n, offset, length(t) - offset)
    row = [code, r.re_nsub, r.re_info]
    re_free(r)
    return fetched == direct ? vcat(row, fetched) : vcat(row, fetched, -99, direct)
end

wide(re, text; cflags=ADV, eflags=0, nmatch=nothing, offset=0) =
    answer(charW, re, text, cflags, eflags, nmatch, offset)
narrow(re, text; cflags=ADV, eflags=0, nmatch=nothing, offset=0) =
    answer(charA, re, text, cflags, eflags, nmatch, offset)

const PROBE = "\u0001\t\n !09AFZ_afz\u007fªµÀ×ßé÷ÿ"
const WIDE_PROBE =
    PROBE * "ĀāǅʰαΩ\u05d0\u0660\u0669\u2003\u2028\u3000—一龦가Ａ𠀀"

"The characters of `probe` that the class `name` holds."
function members(::Type{C}, name::String, probe::String, cflags) where {C}
    r = rgx.regex()
    code = re_compile(r, chars(C, "[[:$name:]]"), cflags)
    code == 0 || return "compile answers $code"
    return filter(probe) do c
        match_row(r, chars(C, string(c)), nothing, nothing, 0, 1, 0, 1) == [0, 0, 1]
    end
end
members_wide(name; cflags=ADV) = members(charW, name, WIDE_PROBE, cflags)
members_narrow(name; cflags=ADV) = members(charA, name, PROBE, cflags)

"The text of an error code, and the space it needs: what `re_error` leaves in a buffer that holds `input`."
function error_text(code, input="", size=200)
    buf = fill(UInt8('#'), 200)
    copyto!(buf, codeunits(input * "\0"))
    n = re_error(code, nothing, buf, size)
    return n, String(buf[1:(findfirst(iszero, buf) - 1)])
end

# ORIGINAL: random expressions and texts with the answers of upstream's C, which gives the same ones for both widths. A row:
# expression, text (EMPTY for none), cflags, eflags, answer; nmatch is 4.
const RANDOM_ROWS = raw"""
.|cc|\1{2,}a??b b-aadadaadbAb 11 32 6
(c{1,3})d a 3 32 0,1,4,1
b*? acaa 515 2 0,0,10368,0,4,4,0,0,-1,-1,-1,-1,-1,-1
[b-d].?(d{1,2}?\1$) bb 11 3 6
b?? bc-bcbabddbaa-aa 515 0 0,0,10368,0,16,16,0,0,-1,-1,-1,-1,-1,-1
b((?:a)\M??) bAbbdddaAbAbbb 11 0 13
\1 -dca 3 3 6
b\Y{1,3} abcb-ac-aabbb 515 1 13
(c) b--bda 3 32 0,1,0,1
a{0,2} cc--AbaaAA 11 1 0,0,2052,0,0,0,-1,-1,-1,-1,-1,-1
(c)? bAda--cbaaAa 3 2 0,1,2048,0,0,0,-1,-1,-1,-1,-1,-1
(d)* cc 3 0 0,1,2048,0,0,0,-1,-1,-1,-1,-1,-1
d{1,2}? ababbddbabaaaaa 515 2 0,0,8324,0,15,15,5,6,-1,-1,-1,-1,-1,-1
\1+dc*? dbabbAc-baacAbd 3 32 6
d*|d AA 515 2 0,0,2048,0,2,2,0,0,-1,-1,-1,-1,-1,-1
(\1{2,}(b?b)+?) dcba 3 32 6
bd{2}a+ bdbcabbcacba-ad 3 32 0,0,4,1
(b{2,}\wb){1,2}? aa- 3 2 0,1,9348,1
db{2}|\1 EMPTY 3 0 6
(b)b*\2+|d bbbAbda-daca-Adb 3 0 6
(?:\1\2) ca 3 32 6
(?:c?) bcbbbabca 11 32 0,0,2176,0,0,0,-1,-1,-1,-1,-1,-1
d c 3 1 0,0,0,1
\1a{2,}a{1,2}? aaaaaab-aad 3 3 6
(cd.|d\w?) baca-ba 3 32 0,1,1152,1
c?bd?\2+ acA-bbcaAbccbAaa 3 0 6
a*a Abc-aaAabaacaA- 515 32 0,0,0,0,15,15,4,6,-1,-1,-1,-1,-1,-1
[^a]{2,}b --cbaad--a 11 32 0,0,4,0,0,4,-1,-1,-1,-1,-1,-1
\Add+ bb 3 32 0,0,128,1
\w cAbdbA 3 32 0,0,1152,0,0,1,-1,-1,-1,-1,-1,-1
a{1,2}? dAdabda 3 0 0,0,8324,0,3,4,-1,-1,-1,-1,-1,-1
b{2,} Aaab 3 3 0,0,4,1
\2? cb 11 1 6
.+? Ac-abbdbaccca- 515 2 0,0,8320,0,14,14,0,1,-1,-1,-1,-1,-1,-1
.|cd EMPTY 3 3 0,0,0,1
d+\2 bdc- 3 32 6
(([b-d]a\1{1,3}){1,3}a??)+? dabbbAbd 3 0 6
.* aA-Aabdd 3 32 0,0,2048,0,0,8,-1,-1,-1,-1,-1,-1
a bbbd 3 32 0,0,0,1
c*?a bbabaabdbaabbdad 515 1 0,0,8320,0,16,16,2,3,-1,-1,-1,-1,-1,-1
\1|c aaa 515 32 6
[b-d]c?b{1,2}? abcbdbbaa-Aac-a- 515 0 0,0,644,0,16,16,1,4,-1,-1,-1,-1,-1,-1
a*(c*.+?a{2}b) baa 3 2 0,1,132,1
[b-d]?|a{0,2}|\Z[^a] adbab--ababb-b 3 1 0,0,2692,0,0,1,-1,-1,-1,-1,-1,-1
b+? -aba 3 0 0,0,8320,0,2,3,-1,-1,-1,-1,-1,-1
ca a 515 0 0,0,0,1,1,1
(b)+? adbAdabba 515 32 0,1,8320,0,9,9,2,3,2,3,-1,-1,-1,-1
d(ba) aaA- 11 3 0,1,0,1
(a+?)[ab]([b-d]a+\1+?)b Abdadcdcb 3 0 0,2,8833,1
[b-d]b\1 c-babbab 11 32 6
.{2,} aA 515 2 0,0,4,0,0,2,0,2,-1,-1,-1,-1,-1,-1
ac((?:\2+?)??)[b-d] a 3 32 6
c -b 3 3 0,0,0,1
[b-d] -a 515 32 0,0,512,1,2,2
b+a bcabdbbbbbddb 11 0 0,0,0,1
\1*?db{2,} aaAb-baacaA-d 3 1 6
(c|(d)|bb\1{1,3})a db-aaAAb--bAabc 3 0 6
d+?da EMPTY 3 2 0,0,8320,1
(b*)|.b{2} aaAc-a--Ab-bd-- 3 0 0,1,2052,0,0,0,0,0,-1,-1,-1,-1
c{1,3} EMPTY 3 32 0,0,4,1
d\w+ a-adaab 3 1 0,0,1152,0,3,7,-1,-1,-1,-1,-1,-1
d? acb-dd 3 0 0,0,2048,0,0,0,-1,-1,-1,-1,-1,-1
(b??)* -bcbabad-abbb 3 1 0,1,2176,0,0,0,0,0,-1,-1,-1,-1
d{2} bbA-badb 3 32 0,0,4,1
ad{1,2}?b*|d|a -A 3 0 0,0,132,1
d+? abcd-bbaaaAAbAb- 11 1 0,0,8320,0,3,4,-1,-1,-1,-1,-1,-1
b\2{0,2}[b-d]* EMPTY 3 32 6
.[^a]*c{1,3} bcda-a 11 3 0,0,4,0,0,2,-1,-1,-1,-1,-1,-1
([^a]*?){1,3} bab 3 2 0,1,2180,0,0,1,1,1,-1,-1,-1,-1
a??(bb{0,2}a){0,2} c- 3 32 0,1,10372,0,0,0,-1,-1,-1,-1,-1,-1
[ab]? -accdAbbaaabbd 11 0 0,0,2048,0,0,0,-1,-1,-1,-1,-1,-1
(?!c) b 11 32 0,0,130,0,0,0,-1,-1,-1,-1,-1,-1
((c+(\1[b-d]*^d)cb){1,2}?c)* bada 3 32 6
.{2}c+?[ab]a{2,} a- 3 1 0,0,8324,1
\1{1,3} EMPTY 3 1 6
d+?b{0,2} cac-b-daa-bcAc 515 32 0,0,8324,0,14,14,6,7,-1,-1,-1,-1,-1,-1
a+d\y{1,2}? ccbabda-bcAbd-a 515 32 13
[b-d]?? dadAccaababaabd 11 0 0,0,10880,0,0,0,-1,-1,-1,-1,-1,-1
d+(?=(cc*?)) dbbdabbaabacbb 3 2 0,0,130,1
(?:\1\1a{2})a+?|\w*?dd aababbadbbAb-aAA 3 32 6
c{1,2}?c ba 3 2 0,0,8324,1
\Y A 515 2 0,0,3200,1,1,1
ca|a|b+c{0,2} bac-aaadcbbc 3 1 0,0,4,0,0,1,-1,-1,-1,-1,-1,-1
b|[ab]b|d?? bab 3 2 0,0,2176,0,0,1,-1,-1,-1,-1,-1,-1
b[ab] c-aaaabdb 11 0 0,0,0,1
cb A-abb 11 2 0,0,0,1
([^a])[ab]*? db-b-bac 3 0 0,1,8320,0,0,1,0,1,-1,-1,-1,-1
(?:\1??c[ab]){0,2}\1 aa-abab 11 1 6
\1*? EMPTY 3 32 6
$*? a 11 32 13
(d)ab{2} ba 515 0 0,1,4,1,2,2
a*?a?\m EMPTY 11 3 0,0,11392,1
a??c+?\w aab 3 3 0,0,9344,1
(a+?b{0,2}(cb)) aAacabaacbab 3 0 0,2,8324,0,6,10,6,10,8,10,-1,-1
(\1??b?) EMPTY 3 3 6
(a\y\1{1,2}?c)aab{2} a 3 0 6
d* b-baA-b 11 1 0,0,2048,0,0,0,-1,-1,-1,-1,-1,-1
[b-d]d+?(d) Adbbaaa 11 0 0,1,8832,1
c* bacc-abd 515 3 0,0,2048,0,8,8,0,0,-1,-1,-1,-1,-1,-1
d{2,} abba 515 0 0,0,4,1,4,4
b\m(b{2,}) bcda-a 3 0 0,1,5252,1
c+?|bd*? bbbabcdbcaab 3 0 0,0,128,0,0,1,-1,-1,-1,-1,-1,-1
b+?b+ abcab 3 3 0,0,8320,1
.{1,3}\Zcb abaabacbAaA-a 3 3 0,0,4228,1
^|a[^a]{2} EMPTY 3 2 0,0,2052,0,0,0,-1,-1,-1,-1,-1,-1
(c+b)\1?|\1*? a-bab-acda- 3 3 0,1,2177,0,0,0,-1,-1,-1,-1,-1,-1
c{1,2}? Aaa-baadaa 11 0 0,0,8324,1
a+c{2} bdaaA 3 0 0,0,4,1
[^a]+? bad-- 3 1 0,0,8320,0,0,1,-1,-1,-1,-1,-1,-1
a*[^a]*?db AA--Abbca 3 1 0,0,128,1
[^a]*[b-d]a aacbaAbbbb 3 0 0,0,512,0,2,5,-1,-1,-1,-1,-1,-1
(bdb)+d{0,2} -d 3 0 0,1,4,1
^b? AaAbdbbacAbbcAbb 3 3 0,0,2048,1
\Yb+?d ab-AAab 3 3 0,0,9344,1
(dc(.+?bd{1,3}a)*?)$\1? EMPTY 3 32 0,2,8325,1
b{0,2} A 11 1 0,0,2052,0,0,0,-1,-1,-1,-1,-1,-1
.??a dcba 3 32 0,0,8320,0,2,4,-1,-1,-1,-1,-1,-1
[ab]d{1,2}? bAaAabdbAacaA 3 0 0,0,8324,0,5,7,-1,-1,-1,-1,-1,-1
[^a]* bba- 515 0 0,0,2048,0,4,4,0,2,-1,-1,-1,-1,-1,-1
ab(?:c*)*a{2,} ab-adab 3 32 0,0,132,1
([b-d]a{2,}) bbAbbAa 3 0 0,1,516,1
\w[ab]a*.?? EMPTY 11 0 0,0,1152,1
d{2}a(((ad*)){1,2}?)*?[^a] cbAdbdb 11 2 0,3,8324,1
a(a)dd+|dc+(?:a) AAdab 3 32 0,1,128,1
d{0,2} -aaacAcAcbab- 11 2 0,0,2052,0,0,0,-1,-1,-1,-1,-1,-1
b+(b) - 3 0 0,1,0,1
cc aaabaadbA 3 0 0,0,0,1
([ab]{1,3})|[b-d]? abdcd-b- 3 3 0,1,2564,0,0,2,0,2,-1,-1,-1,-1
(?![b-d]b{1,2}?) aa--abbab--adda 3 0 0,0,646,0,0,0,-1,-1,-1,-1,-1,-1
(d{1,3})d+? c 3 0 0,1,132,1
b{1,3} --bbb 515 0 0,0,4,0,2,5,2,5,-1,-1,-1,-1,-1,-1
[ab]{1,3} b-ababadabc- 3 2 0,0,4,0,0,1,-1,-1,-1,-1,-1,-1
c? caa 3 1 0,0,2048,0,0,1,-1,-1,-1,-1,-1,-1
d(c)* EMPTY 3 32 0,1,0,1
\Zc{2} da 3 0 0,0,4228,1
a*?dcc bb 3 32 0,0,8320,1
a?b? A-dbaacA-aaA 11 0 0,0,2048,0,0,1,-1,-1,-1,-1,-1,-1
\wbc?d|b*?b? aabcd-bc-aabba 3 32 0,0,3200,0,0,0,-1,-1,-1,-1,-1,-1
((b(b*?){1,3})){2}(a)+ -bbdaA 11 3 0,4,132,1
ba*ab+? -Aaa-bdab 3 0 0,0,128,1
.{1,2}?a dbacdbbAAbbdbab 3 0 0,0,8324,0,0,3,-1,-1,-1,-1,-1,-1
b+(\w\w*cd+) b 11 1 0,1,1152,1
aa\w+?|bac?|b??a* cAaAAAAdAaa-b 3 1 0,0,3200,0,0,0,-1,-1,-1,-1,-1,-1
b*ab\M Aadaacabb 11 2 0,0,1152,1
(caba) b 3 32 0,1,0,1
[b-d]??[ab]a bb-AbAa- 515 32 0,0,8832,1,8,8
.a+b{1,3}a?? da- 3 2 0,0,132,1
[^a]{1,3}a{0,2}b*? bb--baAAdaAaaaa 3 0 0,0,132,0,0,3,-1,-1,-1,-1,-1,-1
b+(aa){0,2} a-abbadbabdaad-b 3 0 0,1,4,0,3,5,-1,-1,-1,-1,-1,-1
a{1,3} baA 3 2 0,0,4,0,1,2,-1,-1,-1,-1,-1,-1
a([^a]??cc)*?b{0,2} abda-A 515 0 0,1,8324,0,6,6,0,1,-1,-1,-1,-1,-1,-1
c{0,2} dAbbabacb 3 0 0,0,2052,0,0,0,-1,-1,-1,-1,-1,-1
a? b-a-cb 515 0 0,0,2048,0,6,6,0,0,-1,-1,-1,-1,-1,-1
[ab]{1,2}?a* bba-dcbaab 3 32 0,0,8324,0,0,1,-1,-1,-1,-1,-1,-1
\w.b+\M|a baabb-ccb-abc- 11 32 0,0,1152,0,1,5,-1,-1,-1,-1,-1,-1
c+? cdabab-bcababbcA 3 0 0,0,8320,0,0,1,-1,-1,-1,-1,-1,-1
a* a-ba 3 1 0,0,2048,0,0,1,-1,-1,-1,-1,-1,-1
[b-d]bd+?\w|b|c*? dbbb-d-dA 515 2 0,0,3712,0,9,9,0,0,-1,-1,-1,-1,-1,-1
[ab][ab]* dbbdAaaccA--cb 3 0 0,0,0,0,1,3,-1,-1,-1,-1,-1,-1
[^a]*[ab]?\m a-aadbaaAdbbbab 3 0 0,0,3200,0,0,0,-1,-1,-1,-1,-1,-1
\M|b{2} Aa-bAda 515 1 0,0,3204,0,7,7,2,2,-1,-1,-1,-1,-1,-1
b+ cbdbbba-a-dc 515 1 0,0,0,0,12,12,1,2,-1,-1,-1,-1,-1,-1
d??d+? baabbabbabdA 515 0 0,0,8320,0,12,12,10,11,-1,-1,-1,-1,-1,-1
\A bb 3 3 0,0,2176,0,0,0,-1,-1,-1,-1,-1,-1
a([b-d])? aaba-dAb-abAab 11 32 0,1,512,0,0,1,-1,-1,-1,-1,-1,-1
[^a]+\w bdabca-aaacAbacb 515 1 0,0,1152,0,16,16,0,3,-1,-1,-1,-1,-1,-1
(d*?)+ abb 3 0 0,1,2176,0,0,0,0,0,-1,-1,-1,-1
d{2,}|a aabbAbb-daa 3 32 0,0,4,0,0,1,-1,-1,-1,-1,-1,-1
b(c+?((a)a)|\Z[^a]){2}b|a?$ aAbcbaabbbaab 3 32 0,3,2180,0,13,13,-1,-1,-1,-1,-1,-1
a*\w$ bbdaa 11 32 0,0,1152,0,3,5,-1,-1,-1,-1,-1,-1
c{0,2}\w?? bbbAb 515 32 0,0,3204,0,5,5,0,1,-1,-1,-1,-1,-1,-1
c{0,2}[b-d]?? a-ba 3 32 0,0,2692,0,0,0,-1,-1,-1,-1,-1,-1
([^a]{0,2}){2,} a 3 3 0,1,2052,0,0,0,0,0,-1,-1,-1,-1
a{0,2}b{0,2} aba-cddad- 515 32 0,0,2052,0,10,10,0,2,-1,-1,-1,-1,-1,-1
b{2} b--abbbb 3 3 0,0,4,0,4,6,-1,-1,-1,-1,-1,-1
c??a{1,2}? a-babb-Aab- 11 2 0,0,8324,0,0,1,-1,-1,-1,-1,-1,-1
\m A 515 32 0,0,3200,0,0,1,0,0,-1,-1,-1,-1,-1,-1
([^a]{1,2}?) aAcadAbbA 3 32 0,1,8324,0,1,2,1,2,-1,-1,-1,-1
ab?(b)a bbabaacbcbbba 3 3 0,1,0,0,2,5,3,4,-1,-1,-1,-1
[^a]? EMPTY 3 2 0,0,2048,0,0,0,-1,-1,-1,-1,-1,-1
(c)*?b{1,2}? bcAAbaa-bbb--Ab- 11 32 0,1,8324,0,0,1,-1,-1,-1,-1,-1,-1
.{2}|(c)??\w{2}c{2}\1*? baaaabcabadaaa 11 0 0,1,1157,0,0,2,-1,-1,-1,-1,-1,-1
a+? babAaac 3 0 0,0,8320,0,1,2,-1,-1,-1,-1,-1,-1
\M[^a] cabA-dabcdbab 3 0 0,0,1152,0,4,5,-1,-1,-1,-1,-1,-1
a?|((\w{1,3}){2}) baAb- 3 32 0,2,3204,0,0,4,0,4,3,4,-1,-1
c(?:a[^a])*? b-babc-- 3 0 0,0,8320,0,5,6,-1,-1,-1,-1,-1,-1
.+ bAaababaababb 515 32 0,0,0,0,0,13,0,13,-1,-1,-1,-1,-1,-1
b*?\m bacabdA 11 0 0,0,11392,0,0,0,-1,-1,-1,-1,-1,-1
.c{1,2}?\w cacbbbdbbdc 515 3 0,0,9348,0,11,11,1,4,-1,-1,-1,-1,-1,-1
([^a]*?|a*)+|c|b ddbbacbacbaca 3 1 0,1,2176,0,0,13,13,13,-1,-1,-1,-1
c*?. cAb 3 2 0,0,8320,0,0,1,-1,-1,-1,-1,-1,-1
[^a]??\w c-bbba-bAA- 3 1 0,0,9344,0,0,1,-1,-1,-1,-1,-1,-1
da*?[^a]+ baabbb-da-Abb 3 1 0,0,8320,0,7,10,-1,-1,-1,-1,-1,-1
b+?a da-baaA-ddaab 3 1 0,0,8320,0,3,5,-1,-1,-1,-1,-1,-1
[^a]??(?:b*) d-dbbb 11 0 0,0,10368,0,0,0,-1,-1,-1,-1,-1,-1
d?? aadabdcA 3 0 0,0,10368,0,0,0,-1,-1,-1,-1,-1,-1
bb{1,3} bbbbbaab 515 2 0,0,4,0,8,8,0,4,-1,-1,-1,-1,-1,-1
(c?){2}|d* EMPTY 3 3 0,1,2052,0,0,0,0,0,-1,-1,-1,-1
d+ Adc-cbbabbcaa 3 3 0,0,0,0,1,2,-1,-1,-1,-1,-1,-1
c?c Aaaca-adcaAba- 3 0 0,0,0,0,3,4,-1,-1,-1,-1,-1,-1
.*[ab]+?b -abaAbcbbA 515 3 0,0,128,0,0,10,0,9,-1,-1,-1,-1,-1,-1
d{1,3} badacdc--acAac 515 0 0,0,4,0,14,14,2,3,-1,-1,-1,-1,-1,-1
.[^a]{1,2}?|\w|c{1,3} aaabb-a 515 2 0,0,1156,0,7,7,0,1,-1,-1,-1,-1,-1,-1
([b-d]*?)+? b 11 2 0,1,10880,0,0,0,0,0,-1,-1,-1,-1
a{0,2}. a-bb--ba 515 0 0,0,4,0,8,8,0,2,-1,-1,-1,-1,-1,-1
dd*? bdAbaabaadba 11 32 0,0,8320,0,1,2,-1,-1,-1,-1,-1,-1
(b??|d)a abdAabbbababad 515 32 0,1,128,0,14,14,0,1,0,0,-1,-1,-1,-1
c*? abacd 3 32 0,0,10368,0,0,0,-1,-1,-1,-1,-1,-1
\wb abAcb-d 11 2 0,0,1152,0,0,2,-1,-1,-1,-1,-1,-1
a?? - 3 1 0,0,10368,0,0,0,-1,-1,-1,-1,-1,-1
a*?\w{2,} Adbbaacac-caa-b 515 0 0,0,9348,0,15,15,0,2,-1,-1,-1,-1,-1,-1
\w{1,3}a* aAbaabab 3 0 0,0,1156,0,0,5,-1,-1,-1,-1,-1,-1
(?![ab]{1,3}dc{0,2}) adadcAa-A 3 3 0,0,134,0,1,1,-1,-1,-1,-1,-1,-1
(a{1,2}?)\1* a-AbAaaAbbaAbA 3 3 0,1,8325,0,0,1,0,1,-1,-1,-1,-1
[ab]+? acdAaabdbcbda-bd 515 32 0,0,8320,0,16,16,0,1,-1,-1,-1,-1,-1,-1
(b+) b-ab 3 0 0,1,0,0,0,1,0,1,-1,-1,-1,-1
.\y A-bababccbbdcb 3 0 0,0,1152,0,0,1,-1,-1,-1,-1,-1,-1
abd?? abcb 3 32 0,0,8320,0,0,2,-1,-1,-1,-1,-1,-1
[b-d]|d{1,3}|a+? abdAAaaba 3 32 0,0,644,0,0,1,-1,-1,-1,-1,-1,-1
d*? cAaaab 3 0 0,0,10368,0,0,0,-1,-1,-1,-1,-1,-1
c??(b)?? -acc-bab 3 32 0,1,10368,0,0,0,-1,-1,-1,-1,-1,-1
(c){0,2} EMPTY 515 0 0,1,2052,0,0,0,0,0,-1,-1,-1,-1,-1,-1
[^a]a|(aa*?d).{2,} bad-db--adcbac 515 0 0,1,132,0,14,14,0,2,-1,-1,-1,-1,-1,-1
[ab]*? bd- 3 32 0,0,10368,0,0,0,-1,-1,-1,-1,-1,-1
b{0,2}(c??)b aacba-aabbcbab 3 1 0,1,132,0,2,4,2,3,-1,-1,-1,-1
\Yd bbaAdbbd-aac 515 3 0,0,1152,0,12,12,4,5,-1,-1,-1,-1,-1,-1
ba{1,3}((?:a)d+?b)?? aabcbbbbaaaba 11 32 0,1,132,0,7,11,-1,-1,-1,-1,-1,-1
b*?c cabc-ab 3 2 0,0,8320,0,0,1,-1,-1,-1,-1,-1,-1
(c*[^a]*?)* bbbba-dab 3 32 0,1,2176,0,0,4,4,4,-1,-1,-1,-1
c{1,2}?b{0,2} AbaaacAdccbacb- 515 3 0,0,8324,0,15,15,5,6,-1,-1,-1,-1,-1,-1
a|.([b-d]{1,2}?)? adA 3 3 0,1,644,0,0,2,1,2,-1,-1,-1,-1
baa*[ab] daabbabAabAa- 3 32 0,0,0,0,4,7,-1,-1,-1,-1,-1,-1
c??d|^ Ada 515 0 0,0,2176,0,3,3,0,0,-1,-1,-1,-1,-1,-1
b+?(?=b*) -baabAA 3 32 0,0,8322,0,1,2,-1,-1,-1,-1,-1,-1
b{1,2}?[b-d]+? bdbaca 3 32 0,0,8836,0,0,2,-1,-1,-1,-1,-1,-1
a{2,} bab--bbcaabdbb 3 1 0,0,4,0,8,10,-1,-1,-1,-1,-1,-1
(d??)+?[b-d]a ada-A 3 2 0,1,8832,0,1,3,1,1,-1,-1,-1,-1
b*[ab]{1,2}? aaaabac 3 32 0,0,132,0,0,2,-1,-1,-1,-1,-1,-1
b??b.d?? bAababcb 3 1 0,0,8320,0,0,2,-1,-1,-1,-1,-1,-1
a{0,2}[^a] ccacbbbba 3 3 0,0,4,0,0,1,-1,-1,-1,-1,-1,-1
\M aAAbbbdbbacabcb 515 1 0,0,3200,0,15,15,15,15,-1,-1,-1,-1,-1,-1
(?:d??(b)){0,2} d 515 32 0,1,2180,0,0,1,0,0,-1,-1,-1,-1,-1,-1
(d{0,2})+?\1 acAdb 3 2 0,1,10373,0,0,0,0,0,-1,-1,-1,-1
d(a+)|a{0,2} bcaabb- 515 32 0,1,2052,0,7,7,0,0,-1,-1,-1,-1,-1,-1
bdb(.)|c? acabadAcbb 3 0 0,1,2048,0,0,0,-1,-1,-1,-1,-1,-1
b*a ac-caadb--adacdb 515 1 0,0,0,0,16,16,0,1,-1,-1,-1,-1,-1,-1
(?=b+\w) aadaaAaabbb 515 2 0,0,1154,0,11,11,8,8,-1,-1,-1,-1,-1,-1
(?:(b)){1,3} bdadbcaaadaadad 3 1 0,1,132,0,0,1,0,1,-1,-1,-1,-1
(d[ab])??c{0,2}b abbabbabd 3 0 0,1,8324,0,1,2,-1,-1,-1,-1,-1,-1
(a{0,2}) babdbbaabcab 3 32 0,1,2052,0,0,0,0,0,-1,-1,-1,-1
([^a]+?){2} cdb- 3 0 0,1,8324,0,0,2,1,2,-1,-1,-1,-1
(d){1,3} a-abad- 3 32 0,1,4,0,5,6,5,6,-1,-1,-1,-1
(a{0,2}c*). AA-AaaAaab-abab 3 0 0,1,4,0,0,1,0,0,-1,-1,-1,-1
((.+)*d*|a)\1 bdb-acaAabac 3 0 0,2,2177,0,0,0,0,0,-1,-1,-1,-1
(b) daabacaaAbadc- 11 0 0,1,0,0,3,4,3,4,-1,-1,-1,-1
d*?b{1,3} babdcaabAbacab 515 32 0,0,8324,0,14,14,0,1,-1,-1,-1,-1,-1,-1
b{2,}(?:d*?[ab])c?? babbbdd-abd 3 3 0,0,132,0,2,5,-1,-1,-1,-1,-1,-1
\w{2,} ab 3 3 0,0,1156,0,0,2,-1,-1,-1,-1,-1,-1
.{1,2}?aa b-bbabAaab--aa 3 3 0,0,8324,0,5,9,-1,-1,-1,-1,-1,-1
[^a]{1,2}?.{0,2} dAb-ccAb 11 0 0,0,8324,0,0,1,-1,-1,-1,-1,-1,-1
b..+?c?? ca-bb-cdcddbbab 3 0 0,0,8320,0,3,6,-1,-1,-1,-1,-1,-1
(?:a+?b)* abaaccab 11 2 0,0,2176,0,0,2,-1,-1,-1,-1,-1,-1
[^a]c+?((cd*){0,2}){0,2} abab---ca 3 0 0,2,8324,0,6,8,8,8,-1,-1,-1,-1
((.+)??a) abcad-dc-bba 3 32 0,2,8320,0,0,1,0,1,-1,-1,-1,-1
([ab]{2,})? abbA- 3 0 0,1,2052,0,0,3,0,3,-1,-1,-1,-1
.{1,2}? -caA 3 32 0,0,8324,0,0,1,-1,-1,-1,-1,-1,-1
c+?b babbb-badb-cbaA 3 0 0,0,8320,0,11,13,-1,-1,-1,-1,-1,-1
\y dbbbd 515 32 0,0,3200,0,5,5,0,0,-1,-1,-1,-1,-1,-1
c*d* b 3 0 0,0,2048,0,0,0,-1,-1,-1,-1,-1,-1
\wc*(d)?(a?)?? aaaaadb 3 0 0,2,1152,0,0,2,-1,-1,1,2,-1,-1
((d)){0,2} b-b-bbbadbdba 3 0 0,2,2052,0,0,0,-1,-1,-1,-1,-1,-1
a{2,}|d|(?!b)(?=db+?aa) dcda-caa-cbdaa 515 3 0,0,134,0,14,14,0,1,-1,-1,-1,-1,-1,-1
c??a a 3 2 0,0,8320,0,0,1,-1,-1,-1,-1,-1,-1
c{0,2}(?:.)\w bAa 11 3 0,0,1156,0,0,2,-1,-1,-1,-1,-1,-1
\Z bbabdbAAababaa 11 3 0,0,2176,0,14,14,-1,-1,-1,-1,-1,-1
(d+?(?:d)c)|d -bAcAbdb--aAaaad 515 0 0,1,128,0,16,16,6,7,-1,-1,-1,-1,-1,-1
(b{1,3})d?? accA-aaAaba-Abb 515 0 0,1,132,0,15,15,9,10,9,10,-1,-1,-1,-1
\M|.*?|a baa-acaadd 3 0 0,0,3200,0,0,10,-1,-1,-1,-1,-1,-1
d*?[b-d]b\w abdabA-bbb 11 0 0,0,9856,0,7,10,-1,-1,-1,-1,-1,-1
cb* bcc-b-acaaAcba 515 1 0,0,0,0,14,14,1,2,-1,-1,-1,-1,-1,-1
c|.[ab]+? cdbbbbAaAbc- 515 32 0,0,128,0,12,12,0,1,-1,-1,-1,-1,-1,-1
[b-d]+? c-a 11 1 0,0,8832,0,0,1,-1,-1,-1,-1,-1,-1
d*c* EMPTY 3 1 0,0,2048,0,0,0,-1,-1,-1,-1,-1,-1
d|a[b-d]{1,2}? bdaadAa 515 0 0,0,644,0,7,7,1,2,-1,-1,-1,-1,-1,-1
d{1,3}[b-d] AA-abaAdc 11 32 0,0,516,0,7,9,-1,-1,-1,-1,-1,-1
([^a]{2,})|[^a]d|ad+? cbAa-A-Adb 11 32 0,1,132,0,0,2,0,2,-1,-1,-1,-1
(bbb)?? ba- 3 0 0,1,10368,0,0,0,-1,-1,-1,-1,-1,-1
\w{1,3} -b 3 3 0,0,1156,0,1,2,-1,-1,-1,-1,-1,-1
(c)+|a|\1{0,2}\1* a-abab 515 1 0,1,2181,0,6,6,0,1,-1,-1,-1,-1,-1,-1
\m|cc bc--ddad- 3 0 0,0,3200,0,0,0,-1,-1,-1,-1,-1,-1
\m|c aAAaAb-bbbbb--dd 3 3 0,0,3200,0,0,0,-1,-1,-1,-1,-1,-1
([b-d]+)??b*?a+ aadddaAcbaba-bb 515 32 0,1,8832,0,15,15,0,1,-1,-1,-1,-1,-1,-1
[^a]{2,}a A-aabbbababaaaba 3 2 0,0,4,0,0,3,-1,-1,-1,-1,-1,-1
db? aaadbab 3 2 0,0,0,0,3,5,-1,-1,-1,-1,-1,-1
(b?){2} dcacb 11 0 0,1,2052,0,0,0,0,0,-1,-1,-1,-1
.*(\w?)* bAb 3 2 0,1,3200,0,0,3,3,3,-1,-1,-1,-1
(d*?)b* baabbaaab 3 1 0,1,10368,0,0,0,0,0,-1,-1,-1,-1
b.* bb-adbbaacAa 515 32 0,0,0,0,0,12,0,12,-1,-1,-1,-1,-1,-1
[ab]?? ca-abbaa-bacb 515 3 0,0,10368,0,13,13,0,0,-1,-1,-1,-1,-1,-1
.?? cdaababa 3 1 0,0,10368,0,0,0,-1,-1,-1,-1,-1,-1
a+?|(a)[b-d]\wc|\mb{1,2}? cba 3 3 0,1,1668,0,2,3,-1,-1,-1,-1,-1,-1
ba{1,3} abbabbadaaaaa 11 2 0,0,4,0,2,4,-1,-1,-1,-1,-1,-1
ca\w|\w[^a]+|$ EMPTY 3 32 0,0,3200,0,0,0,-1,-1,-1,-1,-1,-1
a*? bb 515 3 0,0,10368,0,2,2,0,0,-1,-1,-1,-1,-1,-1
(d+c)+? ddcaabbaca-AA 11 0 0,1,8320,0,0,3,0,3,-1,-1,-1,-1
[^a]{1,2}?a??b abba-aca- 3 32 0,0,8324,0,1,3,-1,-1,-1,-1,-1,-1
d+?|a bd-bA 515 32 0,0,128,0,5,5,1,2,-1,-1,-1,-1,-1,-1
d*a bb-aabbcac-abA 3 0 0,0,0,0,3,4,-1,-1,-1,-1,-1,-1
(c?)\1d AbaAcdbabbAbc 3 3 0,1,129,0,5,6,5,5,-1,-1,-1,-1
a[b-d]{1,2}? Aab 3 1 0,0,8836,0,1,3,-1,-1,-1,-1,-1,-1
d*?b adcbbbbd 3 2 0,0,8320,0,3,4,-1,-1,-1,-1,-1,-1
[^a]*?b* A 3 32 0,0,10368,0,0,0,-1,-1,-1,-1,-1,-1
c{0,2}c(d?c{2,}|b+?) aacbbaA-b 3 3 0,1,132,0,2,5,3,5,-1,-1,-1,-1
b((c*d){0,2}c) Aab-bbcababa 515 32 0,2,4,0,12,12,5,7,6,7,-1,-1,-1,-1
[^a]{2}a*?(b)* aaAbadcadb 3 3 0,1,8324,0,2,4,-1,-1,-1,-1,-1,-1
\w+ baAab-cd-baa-adb 3 3 0,0,1152,0,0,5,-1,-1,-1,-1,-1,-1
(a??cc*[b-d])|d+?b|c+? abbcabb 515 32 0,1,640,0,7,7,3,4,-1,-1,-1,-1,-1,-1
[b-d]|(bb??d{1,2}?c)+ bAAAaaa 11 0 0,1,644,0,0,1,-1,-1,-1,-1,-1,-1
c((b?)b) baAbabd-adaacb 3 3 0,2,0,0,12,14,13,14,13,13,-1,-1
(..??c)[ab] babbAa-ad-cba 3 0 0,1,8320,0,8,12,8,11,-1,-1,-1,-1
b* aa 3 0 0,0,2048,0,0,0,-1,-1,-1,-1,-1,-1
(b??)??.?(d??) bbc-bbabb 3 1 0,2,10368,0,0,0,0,0,0,0,-1,-1
b? -abbAb 3 32 0,0,2048,0,0,0,-1,-1,-1,-1,-1,-1
b|[b-d]b{1,3} abaAa 515 3 0,0,516,0,5,5,1,2,-1,-1,-1,-1,-1,-1
a{1,2}?.ab -ba-bbAababaaA 515 2 0,0,8324,0,14,14,7,11,-1,-1,-1,-1,-1,-1
(\y)\A ba-a 3 32 0,1,3200,0,0,0,0,0,-1,-1,-1,-1
(a{1,2}?){1,3} bacA-baababb 3 32 0,1,132,0,1,2,1,2,-1,-1,-1,-1
(b+?c*?) b 11 3 0,1,8320,0,0,1,0,1,-1,-1,-1,-1
(?=cc)|\M ba-acbabb 11 1 0,0,3202,0,2,2,-1,-1,-1,-1,-1,-1
b{0,2}(b{2})? -aabd 3 2 0,1,2052,0,0,0,-1,-1,-1,-1,-1,-1
(d)+ aAadabbaab 3 2 0,1,0,0,3,4,3,4,-1,-1,-1,-1
\A.a? cb 11 0 0,0,128,0,0,1,-1,-1,-1,-1,-1,-1
b{0,2}(a) abAcb-aaabb-a 3 2 0,1,4,0,0,1,0,1,-1,-1,-1,-1
(bc[ab])a|b -b-abAcbAaaAa 515 32 0,1,0,0,13,13,1,2,-1,-1,-1,-1,-1,-1
.ad(c)|(c*?b??) b-bcabb-b 3 0 0,2,2176,0,0,1,-1,-1,0,1,-1,-1
.{2} abaaAbb-bdba 515 3 0,0,4,0,12,12,0,2,-1,-1,-1,-1,-1,-1
b{1,2}? adb 515 32 0,0,8324,0,3,3,2,3,-1,-1,-1,-1,-1,-1
[^a]*.? aacabbabb 515 1 0,0,2048,0,9,9,0,1,-1,-1,-1,-1,-1,-1
([ab]{1,3}(d)){0,2}a?|c* baAbabb 3 0 0,2,2052,0,0,0,-1,-1,-1,-1,-1,-1
[ab]{2,} acbcaa-bca- 3 0 0,0,4,0,4,6,-1,-1,-1,-1,-1,-1
.??d bddc-Aa 3 2 0,0,8320,0,0,2,-1,-1,-1,-1,-1,-1
(a)\w{2,}(\w{2,}){0,2} baabcb-d-a 11 1 0,2,1156,0,1,6,1,2,-1,-1,-1,-1
d*\Y caacA-bdad 3 1 0,0,3200,0,1,1,-1,-1,-1,-1,-1,-1
a+?b aabbab 3 0 0,0,8320,0,0,3,-1,-1,-1,-1,-1,-1
.{1,2}?b+ cbd 3 3 0,0,8324,0,0,2,-1,-1,-1,-1,-1,-1
[^a]?b+?c?? -b 3 1 0,0,128,0,0,2,-1,-1,-1,-1,-1,-1
b{1,2}?(c?.?)|[ab][^a] caaaAdbAAacadb 3 32 0,1,132,0,3,5,-1,-1,-1,-1,-1,-1
a.{2,} b-aAb-babb-a 515 1 0,0,4,0,2,12,2,12,-1,-1,-1,-1,-1,-1
\w{1,2}? baa 3 32 0,0,9348,0,0,1,-1,-1,-1,-1,-1,-1
([b-d]) -b-aaba- 3 32 0,1,512,0,1,2,1,2,-1,-1,-1,-1
d??b bdaaddababacaaab 3 32 0,0,8320,0,0,1,-1,-1,-1,-1,-1,-1
a+ aac-aa 515 0 0,0,0,0,6,6,0,2,-1,-1,-1,-1,-1,-1
a??(a)\w caAb 3 1 0,1,9344,0,1,3,1,2,-1,-1,-1,-1
c(?:(?:d{1,2}?))?? ad-babcA-bb 11 2 0,0,8324,0,6,7,-1,-1,-1,-1,-1,-1
.{1,2}?[^a]* AA 3 32 0,0,8324,0,0,1,-1,-1,-1,-1,-1,-1
c{0,2}b{1,2}? abb 515 32 0,0,132,0,1,3,1,3,-1,-1,-1,-1,-1,-1
a?d Ab-aabaad 11 32 0,0,0,0,7,9,-1,-1,-1,-1,-1,-1
(b{1,3}) bbb 11 2 0,1,4,0,0,3,0,3,-1,-1,-1,-1
[^a]((?!(?:d{1,3}))) bb 3 2 0,1,134,0,0,1,1,1,-1,-1,-1,-1
(?:\Z) EMPTY 3 32 0,0,2176,0,0,0,-1,-1,-1,-1,-1,-1
dc+?|\y cda 3 0 0,0,3200,0,0,0,-1,-1,-1,-1,-1,-1
\w{2} dcbabaacabba-Ab 3 0 0,0,1156,0,0,2,-1,-1,-1,-1,-1,-1
(a??b)(?:b{1,3}[ab]+?b??)? abab-bbb 515 32 0,1,8324,0,8,8,0,2,0,2,-1,-1,-1,-1
([^a]) bA 3 32 0,1,0,0,0,1,0,1,-1,-1,-1,-1
(\wc*)* cbc 515 3 0,1,3200,0,0,3,0,3,2,3,-1,-1,-1,-1
(?=a)a[ab] Aa-dAbccbbaaccb 3 32 0,0,130,0,10,12,-1,-1,-1,-1,-1,-1
\Ab baa-aAab 3 32 0,0,128,0,0,1,-1,-1,-1,-1,-1,-1
a?\A bdA 3 0 0,0,2176,0,0,0,-1,-1,-1,-1,-1,-1
c??[b-d] caabAbc-bbd 515 3 0,0,8832,0,11,11,0,1,-1,-1,-1,-1,-1,-1
c??|(b{2,})|\1? acdA- 3 3 0,1,2181,0,0,0,-1,-1,-1,-1,-1,-1
"""

# The classes and the case of a character are the C library's, for the locale of the process; the expected answers are
# those of C.UTF-8.
const CTYPE_CATEGORY = Sys.isapple() ? 2 : 0
setlocale(name) = ccall(:setlocale, Cstring, (Cint, Cstring), CTYPE_CATEGORY, name)
const OLD_LOCALE = unsafe_string(
    ccall(:setlocale, Cstring, (Cint, Ptr{Cchar}), CTYPE_CATEGORY, C_NULL)
)

@testset "xpce rgx: the regular expression engine" begin
    @test setlocale("C.UTF-8") != C_NULL

    @testset "plain characters, alternation, concatenation" begin
        @test wide("abc", "xabcy") == [0, 0, 0, 0, 1, 4]
        @test wide("abc", "xaby") == [0, 0, 0, 1]
        @test wide("a|bc|d", "zzbc") == [0, 0, 0, 0, 2, 4]
        @test wide("a(b|cd)e", "acde") == [0, 1, 0, 0, 0, 4, 1, 3]
        @test wide("(a)(b)(c)", "abc") == [0, 3, 0, 0, 0, 3, 0, 1, 1, 2, 2, 3]
        @test wide("", "abc") == [0, 0, 2304, 0, 0, 0]
        @test wide("()", "a") == [0, 1, 2304, 0, 0, 0, 0, 0]
        @test wide("a||b", "xb") == [0, 0, 2304, 0, 0, 0]
        @test wide("(|a)b", "ab") == [0, 1, 256, 0, 0, 2, 0, 1]
        @test wide("x*", "aaa") == [0, 0, 2048, 0, 0, 0]
        @test wide("a.c", "abc a.c") == [0, 0, 0, 0, 0, 3]
        @test wide("abcd|abc|ab", "abcx") == [0, 0, 0, 0, 0, 3]
        @test wide("(ab|a)(bc|c)?", "abc") == [0, 2, 0, 0, 0, 3, 0, 2, 2, 3]
    end

    @testset "quantifiers, longest and shortest" begin
        @test wide("a*", "baaa") == [0, 0, 2048, 0, 0, 0]
        @test wide("a+b", "caaab") == [0, 0, 0, 0, 1, 5]
        @test wide("a?b", "aab") == [0, 0, 0, 0, 1, 3]
        @test wide("a{2}", "aaaa") == [0, 0, 4, 0, 0, 2]
        @test wide("a{2,3}", "aaaa") == [0, 0, 4, 0, 0, 3]
        @test wide("a{2,}", "baaaa") == [0, 0, 4, 0, 1, 5]
        @test wide("a{0}b", "ab") == [0, 0, 4, 0, 1, 2]
        @test wide("(a){0}b", "ab") == [0, 1, 4, 0, 1, 2, -1, -1]
        @test wide("a{0,1}b", "aab") == [0, 0, 4, 0, 1, 3]
        @test wide("a{0,2}b", "aaab") == [0, 0, 4, 0, 1, 4]
        @test wide("a{1,3}", "aaaa") == [0, 0, 4, 0, 0, 3]
        @test wide("a{2,4}?", "aaaa") == [0, 0, 8324, 0, 0, 2]
        @test wide("a+?", "aaa") == [0, 0, 8320, 0, 0, 1]
        @test wide("a*?b", "aab") == [0, 0, 8320, 0, 0, 3]
        @test wide("a??b", "ab") == [0, 0, 8320, 0, 0, 2]
        @test wide("(a+?)(a*)", "aaaa") == [0, 2, 8320, 0, 0, 1, 0, 1, 1, 1]
        @test wide("(a+)(a*)", "aaaa") == [0, 2, 0, 0, 0, 4, 0, 4, 4, 4]
        @test wide("(a*?)(b*)", "aabb") == [0, 2, 10368, 0, 0, 0, 0, 0, 0, 0]
        @test wide("<(.+?)>", "<a><b>") == [0, 1, 8320, 0, 0, 3, 1, 2]
        @test wide("<(.+)>", "<a><b>") == [0, 1, 0, 0, 0, 6, 1, 5]
        @test wide("(ab){2,3}", "abababab") == [0, 1, 4, 0, 0, 6, 4, 6]
        @test wide("(a|ab)(c|bcd)(d*)", "abcd") == [0, 3, 0, 0, 0, 4, 0, 2, 2, 3, 3, 4]
        @test wide("x{255}", "x"^255) == [0, 0, 4, 0, 0, 255]
        @test wide("(?:ab)+", "xababa") == [0, 0, 128, 0, 1, 5]
        @test wide("(a{1,2}){2}", "aaaa") == [0, 1, 4, 0, 0, 4, 2, 4]
        @test wide("(a??)(ab)?", "ab") == [0, 2, 10368, 0, 0, 0, 0, 0, -1, -1]
        @test wide("((a)|b)*", "ab") == [0, 2, 2048, 0, 0, 2, 1, 2, -1, -1]
    end

    @testset "anchors and constraints" begin
        @test wide("^abc", "abc") == [0, 0, 0, 0, 0, 3]
        @test wide("^b", "ab") == [0, 0, 0, 1]
        @test wide("c\$", "abc") == [0, 0, 0, 0, 2, 3]
        @test wide("b\$", "abc") == [0, 0, 0, 1]
        @test wide("^\$", "") == [0, 0, 2048, 0, 0, 0]
        @test wide("^a", "ba\na"; cflags=ADV | REG_NLANCH) == [0, 0, 0, 0, 3, 4]
        @test wide("a\$", "a\nb"; cflags=ADV | REG_NLANCH) == [0, 0, 0, 0, 0, 1]
        @test wide("a\$", "a\nb") == [0, 0, 0, 1]
        @test wide("^a", "a"; eflags=REG_NOTBOL) == [0, 0, 0, 1]
        @test wide("a\$", "a"; eflags=REG_NOTEOL) == [0, 0, 0, 1]
        # the longest match stops before a $ that does not hold at the end
        @test wide("a(b\$)?", "ab"; eflags=REG_NOTEOL) == [0, 1, 0, 0, 0, 1, -1, -1]
        @test wide(raw"\Aa", "a"; eflags=REG_NOTBOL) == [0, 0, 128, 0, 0, 1]
        @test wide(raw"\Aa", "ba") == [0, 0, 128, 1]
        @test wide(raw"a\Z", "ba") == [0, 0, 128, 0, 1, 2]
        @test wide("(?=a)a", "ba") == [0, 0, 130, 0, 1, 2]
        @test wide("(?!a).", "ab") == [0, 0, 130, 0, 1, 2]
        @test wide("a(?=b)", "acab") == [0, 0, 130, 0, 2, 3]
        @test wide("a(?!b).", "abac") == [0, 0, 130, 0, 2, 4]
        @test wide("(?=.*b)a+", "aab") == [0, 0, 130, 0, 0, 2]
        @test wide(raw"\mab", "cab ab") == [0, 0, 1152, 0, 4, 6]
        @test wide(raw"ab\M", "abc ab") == [0, 0, 1152, 0, 4, 6]
        @test wide(raw"\yab\y", "cab ab") == [0, 0, 1152, 0, 4, 6]
        @test wide(raw"\Yb", "b ab") == [0, 0, 1152, 0, 3, 4]
        @test wide("[[:<:]]ab[[:>:]]", "xab ab") == [0, 0, 1152, 0, 4, 6]
        @test wide("a^b", "ab") == [0, 0, 4096, 1]
        @test wide("\$a", "a") == [0, 0, 4096, 1]
        @test wide("(^a|b)c", "bcac") == [0, 1, 0, 0, 0, 2, 0, 1]
        @test wide("x(?=y(?!z))", "xyzxy") == [0, 0, 130, 0, 3, 4]
        @test wide("^*a", "a") == [13]
    end

    @testset "back references" begin
        @test wide(raw"(a*)b\1", "aabaa") == [0, 1, 129, 0, 0, 5, 0, 2]
        @test wide(raw"(a+)\1", "aaaaa") == [0, 1, 129, 0, 0, 4, 0, 2]
        @test wide(raw"(ab|cd)\1", "abcdcd") == [0, 1, 129, 0, 2, 6, 2, 4]
        @test wide(raw"(.)(.)\2\1", "xabba") == [0, 2, 129, 0, 1, 5, 1, 2, 2, 3]
        @test wide(raw"(a)\1{2,3}", "aaaaaa") == [0, 1, 133, 0, 0, 4, 0, 1]
        @test wide(raw"(a)\1*", "aaa") == [0, 1, 129, 0, 0, 3, 0, 1]
        @test wide(raw"(a)\1?b", "aab") == [0, 1, 129, 0, 0, 3, 0, 1]
        @test wide(raw"(a*)\1", "b") == [0, 1, 2177, 0, 0, 0, 0, 0]
        @test wide(raw"(\w+) \1", "the the cat") == [0, 1, 1153, 0, 0, 7, 0, 3]
        @test wide(raw"(a+?)\1$", "aaaa") == [0, 1, 8321, 0, 0, 4, 0, 2]
        @test wide(raw"(a|b)*\1c", "abbc") == [0, 1, 129, 0, 0, 4, 1, 2]
        @test wide(raw"(A)\1", "Aa"; cflags=ADV | REG_ICASE) == [0, 1, 129, 0, 0, 2, 0, 1]
        @test wide(raw"(ab)\1", "abAB") == [0, 1, 129, 1]
        @test wide(raw"(a)(b)?\2", "a") == [0, 2, 129, 1]
        @test wide(raw"^(.*)\1$", "abcabc") == [0, 1, 2177, 0, 0, 6, 0, 3]
        @test wide(raw"(..)\1+?x", "abababx") == [0, 1, 8321, 0, 0, 7, 0, 2]
        @test wide(raw"((a)\2|b)+", "aab") == [0, 2, 129, 0, 0, 3, 2, 3, -1, -1]
        @test wide(raw"(a.)\1|b", "bab") == [0, 1, 129, 0, 0, 1, -1, -1]
        @test wide(raw"\(a\)\1", "aa"; cflags=REG_BASIC) == [0, 1, 1, 0, 0, 2, 0, 1]
        @test wide(raw"(x)(?:a|\1)z", "xxz") == [0, 1, 129, 0, 0, 3, 0, 1]
        @test wide(raw"(a)\1{0}b", "ab") == [0, 1, 133, 0, 0, 2, 0, 1]
        # fewer repeats than the minimum: the group of three that repeats once is not taken (xpce answers 0-6, 0-2)
        @test wide(raw"(a+)\1{2,3}", "aaaaaa") == [0, 1, 133, 0, 0, 6, 0, 2]
        # a back reference that fails leaves the next branch to be tried (xpce answers 0-2, 0-1)
        @test wide(raw"^(\w)(?:\1|.)$", "ab") == [0, 1, 1153, 0, 0, 2, 0, 1]
        # the part before a failed attempt is tried afresh at its next end (xpce answers 0-3, 0-1 and 0-7, 6-6)
        @test wide(raw"(?:((?:[ab])+?))??\1.", "aaaaacba") == [0, 1, 8321, 0, 0, 3, 0, 1]
        @test wide(raw"((?:.)*){1,2}(?:\1\1|\1)b", "abccccba") == [0, 1, 133, 0, 0, 7, 6, 6]
    end

    @testset "bracket expressions" begin
        @test wide("[abc]+", "xxbcad") == [0, 0, 0, 0, 2, 5]
        @test wide("[^abc]+", "abxyc") == [0, 0, 0, 0, 2, 4]
        @test wide("[a-c]+", "zabcd") == [0, 0, 512, 0, 1, 4]
        @test wide("[]a]+", "a]") == [0, 0, 0, 0, 0, 2]
        @test wide("[^]a]", "a]b") == [0, 0, 0, 0, 2, 3]
        @test wide("[a-]+", "-a") == [0, 0, 0, 0, 0, 2]
        @test wide("[[:alpha:]]+", "12ab3") == [0, 0, 1024, 0, 2, 4]
        @test wide("[[:digit:][:space:]]+", "a1 2b") == [0, 0, 1024, 0, 1, 4]
        @test wide("[^[:alnum:]_]+", "ab_ -!c") == [0, 0, 1024, 0, 3, 6]
        @test wide("[[=a=]]", "ba") == [0, 0, 1024, 0, 1, 2]
        @test wide("[[.a.]]", "ba") == [0, 0, 0, 0, 1, 2]
        @test wide("[[.hyphen.]-/]+", "a-./b") == [0, 0, 1536, 0, 1, 4]
        @test wide("[[.space.]]", "a b") == [0, 0, 1024, 0, 1, 2]
        @test wide("[[.comma.]-0]", "a,") == [0, 0, 1536, 0, 1, 2]
        @test wide("[a-c]+", "xABCabc"; cflags=ADV | REG_ICASE) == [0, 0, 512, 0, 1, 7]
        @test wide("[^a]", "A"; cflags=ADV | REG_ICASE) == [0, 0, 0, 1]
        @test wide("[[:upper:]]+", "abCD"; cflags=ADV | REG_ICASE) == [0, 0, 1024, 0, 0, 4]
        @test wide("[^a]+", "a\nb"; cflags=ADV | REG_NLSTOP) == [0, 0, 0, 0, 2, 3]
        @test wide(".+", "ab\ncd"; cflags=ADV | REG_NLSTOP) == [0, 0, 0, 0, 0, 2]
        @test wide(".+", "ab\ncd") == [0, 0, 0, 0, 0, 5]
        @test wide("[[=x=]]+", "axyXYb"; cflags=ADV | REG_FAKE) == [0, 0, 1024, 0, 1, 3]
        got = wide("[[=x=]]+", "axyXYb"; cflags=ADV | REG_ICASE | REG_FAKE)
        @test got == [0, 0, 1024, 0, 1, 5]
        @test wide(raw"[\d]+", "ab12") == [0, 0, 1216, 0, 2, 4]
        @test wide(raw"[\s\w]+", "-a b-") == [0, 0, 1216, 0, 1, 4]
        @test wide(raw"[\\]", "a\\b"; cflags=EXT) == [0, 0, 64, 0, 1, 2]
        @test wide(raw"[a\]]", "a]"; cflags=EXT) == [0, 0, 64, 0, 0, 2]
        @test wide(raw"[\u0000-\uffff]+", "aé一") == [0, 0, 704, 0, 0, 3]
        @test wide("[b-a]|x", "x"; cflags=EXT) == [11]
    end

    @testset "escapes" begin
        @test wide(raw"\d+", "ab12") == [0, 0, 1152, 0, 2, 4]
        @test wide(raw"\D+", "12ab") == [0, 0, 1152, 0, 2, 4]
        @test wide(raw"\s", "a b") == [0, 0, 1152, 0, 1, 2]
        @test wide(raw"\S+", " ab ") == [0, 0, 1152, 0, 1, 3]
        @test wide(raw"\w+", "- a_1 -") == [0, 0, 1152, 0, 2, 5]
        @test wide(raw"\W+", "ab -!c") == [0, 0, 1152, 0, 2, 5]
        @test wide(raw"\x41", "A") == [0, 0, 640, 0, 0, 1]
        @test wide(raw"\u0041b", "Ab") == [0, 0, 128, 0, 0, 2]
        @test wide(raw"\U00000041", "A") == [0, 0, 128, 0, 0, 1]
        @test wide(raw"\t\n\r\f\v", "\t\n\r\u000c\u000b") == [0, 0, 128, 0, 0, 5]
        @test wide(raw"\a\e", "\u0007\u001b") == [0, 0, 1664, 0, 0, 2]
        @test wide(raw"\b", "\u0008") == [0, 0, 128, 0, 0, 1]
        @test wide(raw"\B", "\\") == [0, 0, 128, 0, 0, 1]
        @test wide(raw"\cA", "\u0001") == [0, 0, 640, 0, 0, 1]
        @test wide(raw"\0", "\u0000") == [0, 0, 640, 0, 0, 1]
        @test wide(raw"\101", "A") == [0, 0, 640, 0, 0, 1]
        @test wide(raw"\12", "\n") == [0, 0, 640, 0, 0, 1]
        @test wide(raw"\.", "a.") == [0, 0, 0, 0, 1, 2]
        @test wide(raw"\[x\]", "[x]") == [0, 0, 0, 0, 0, 3]
        @test wide(raw"\041", "!") == [0, 0, 640, 0, 0, 1]
        @test wide(raw"a\b", "ab"; cflags=EXT) == [0, 0, 272, 0, 0, 2]
        @test wide(raw"a\.b", "a.b"; cflags=EXT) == [0, 0, 0, 0, 0, 3]
    end

    @testset "prefixes and embedded options" begin
        @test wide("***=a.c", "abca.c") == [0, 0, 128, 0, 3, 6]
        @test wide("***:a+", "aa"; cflags=EXT) == [0, 0, 128, 0, 0, 2]
        @test wide("(?i)ab", "xAB") == [0, 0, 128, 0, 1, 3]
        @test wide("(?c)ab", "AB"; cflags=ADV | REG_ICASE) == [0, 0, 128, 1]
        @test wide("(?x)a b # c\n c", "abc") == [0, 0, 128, 0, 0, 3]
        @test wide("(?q)a.b", "axba.b") == [0, 0, 128, 0, 3, 6]
        @test wide("(?n)a.b|^c", "a\nb\nc") == [0, 0, 128, 0, 4, 5]
        @test wide("(?s)a.b", "a\nb"; cflags=ADV | REG_NEWLINE) == [0, 0, 128, 0, 0, 3]
        @test wide("(?p)a.b|^c", "a\nb\nc") == [0, 0, 128, 1]
        @test wide("(?w)a.b", "xa\nb") == [0, 0, 128, 0, 1, 4]
        @test wide("(?t)a b", "a b"; cflags=ADV | REG_EXPANDED) == [0, 0, 128, 0, 0, 3]
        @test wide("(?e)a+", "aa") == [0, 0, 128, 0, 0, 2]
        @test wide("(?b)a+", "aa+") == [0, 0, 128, 0, 1, 3]
        @test wide("(?m)^b", "a\nb") == [0, 0, 128, 0, 2, 3]
        @test wide("a(?#note)b", "ab") == [0, 0, 128, 0, 0, 2]
        @test wide(" a b ", "ab"; cflags=ADV | REG_EXPANDED) == [0, 0, 128, 0, 0, 2]
        @test wide(raw"a\ b", "a b"; cflags=ADV | REG_EXPANDED) == [0, 0, 0, 0, 0, 3]
        @test wide("a{ 1 , 2 }", "aaa"; cflags=ADV | REG_EXPANDED) == [0, 0, 132, 0, 0, 2]
        @test wide("a.b", "axba.b"; cflags=REG_QUOTE) == [0, 0, 0, 0, 3, 6]
    end

    @testset "basic and extended expressions" begin
        @test wide(raw"a\{2\}", "aaa"; cflags=REG_BASIC) == [0, 0, 4, 0, 0, 2]
        @test wide(raw"\(ab\)*", "abab"; cflags=REG_BASIC) == [0, 1, 2048, 0, 0, 4, 2, 4]
        @test wide("a+", "aa+"; cflags=REG_BASIC) == [0, 0, 0, 0, 1, 3]
        @test wide("*a", "*a"; cflags=REG_BASIC) == [0, 0, 0, 0, 0, 2]
        @test wide("a*", "aa"; cflags=REG_BASIC) == [0, 0, 2048, 0, 0, 2]
        @test wide("^*a", "*a"; cflags=REG_BASIC) == [0, 0, 0, 0, 0, 2]
        @test wide("a^b\$c", "a^b\$c"; cflags=REG_BASIC) == [0, 0, 0, 0, 0, 5]
        @test wide(raw"\(^a$\)", "a"; cflags=REG_BASIC) == [0, 1, 256, 0, 0, 1, 0, 1]
        @test wide(raw"\<ab\>", "xab ab"; cflags=REG_BASIC) == [0, 0, 1152, 0, 4, 6]
        @test wide("[[:<:]]a", "ba a"; cflags=REG_BASIC) == [0, 0, 1152, 0, 3, 4]
        @test wide("a\$", "ba"; cflags=REG_BASIC) == [0, 0, 0, 0, 1, 2]
        @test wide("[a]", "a"; cflags=REG_BASIC) == [0, 0, 0, 0, 0, 1]
        @test wide("[^a]", "ab"; cflags=REG_BASIC) == [0, 0, 0, 0, 1, 2]
        @test wide(".", "a"; cflags=REG_BASIC) == [0, 0, 0, 0, 0, 1]
        @test wide(raw"\.", "a."; cflags=REG_BASIC) == [0, 0, 0, 0, 1, 2]
        @test wide(raw"a\)", "a"; cflags=REG_BASIC) == [8]
        @test wide("a)", "a)"; cflags=EXT) == [0, 0, 32, 0, 0, 2]
        @test wide("a{x", "a{x"; cflags=EXT) == [0, 0, 264, 0, 0, 3]
        @test wide("a{,2}", "a{,2}") == [0, 0, 264, 0, 0, 5]
        @test wide("a|b", "b"; cflags=EXT) == [0, 0, 0, 0, 0, 1]
        @test wide("a?", "a"; cflags=EXT) == [0, 0, 2048, 0, 0, 1]
    end

    @testset "errors of the compilation" begin
        @test wide("(a", "") == [8]
        @test wide("a)", "") == [8]
        @test wide("[a", "") == [7]
        @test wide("[a-", "") == [7]
        @test wide("[[:alpha:", "") == [7]
        @test wide("[[:foo:]]", "") == [4]
        @test wide("[[.foo.]]", "") == [3]
        @test wide("[[=", "") == [7]
        @test wide("[[::]]", "") == [4]
        @test wide("[[..]]", "") == [3]
        @test wide("[b-a]", "") == [11]
        @test wide("[a-c-e]", "") == [11]
        @test wide("[a-[:alpha:]]", "") == [11]
        @test wide("a{1", "") == [9]
        @test wide("a{1,2", "") == [9]
        @test wide("a{2,1}", "") == [10]
        @test wide("a{256}", "") == [10]
        @test wide("a{1a}", "") == [10]
        @test wide(raw"a{1\}", "") == [10]
        @test wide("*a", "") == [13]
        @test wide("a**", "") == [13]
        @test wide("+", "") == [13]
        @test wide("(?z)a", "") == [18]
        @test wide("(?i", "") == [18]
        @test wide("(?", "") == [13]
        @test wide("(?<a)", "") == [13]
        @test wide("***", "") == [13]
        @test wide("***a", "") == [13]
        @test wide("***?", "") == [2]
        @test wide("a\\", "") == [5]
        @test wide(raw"\q", "") == [5]
        @test wide(raw"\x", "") == [5]
        @test wide(raw"\u12", "") == [5]
        @test wide(raw"\1", "") == [6]
        @test wide(raw"(a)\2", "") == [6]
        @test wide(raw"(?=(a)\1)", "") == [6]
        @test wide(raw"[\D]", "") == [5]
        @test wide("[\\", "") == [5]
        @test wide(raw"\c", "") == [5]
        @test wide("a", ""; cflags=EXT | REG_QUOTE) == [16]
        @test wide("a", ""; cflags=REG_ADVF) == [16]
        @test wide(raw"a\{1", ""; cflags=REG_BASIC) == [9]
        @test wide(raw"a\{1x\}", ""; cflags=REG_BASIC) == [10]
        @test wide(raw"a\{1}", ""; cflags=REG_BASIC) == [10]
        @test wide("a\\", ""; cflags=REG_BASIC) == [5]
        @test wide(raw"\(a", ""; cflags=REG_BASIC) == [8]
        @test wide(raw"\U80000000", "") == [5]
        @test wide(raw"\xffffffff", "") == [5]
    end

    @testset "REG_EXPECT, REG_NOSUB, REG_BOSONLY" begin
        @test wide("abc", "xxab"; cflags=ADV | REG_EXPECT) == [0, 0, 0, 1, 2, 4]
        @test wide("abc", "xxabc"; cflags=ADV | REG_EXPECT) == [0, 0, 0, 0, 2, 5, 2, 5]
        @test wide("a+", "xaa"; cflags=ADV | REG_EXPECT) == [0, 0, 0, 0, 1, 3, 1, 3]
        @test wide("abc", "xyz"; cflags=ADV | REG_EXPECT) == [0, 0, 0, 1, 3, 3]
        @test wide(raw"(a)b\1", "xab"; cflags=ADV | REG_EXPECT) == [0, 1, 129, 1, 1, 3]
        got = wide(raw"(a)b\1", "xaba"; cflags=ADV | REG_EXPECT)
        @test got == [0, 1, 129, 0, 1, 4, 1, 4, 1, 2]
        got = wide("(a)(b)", "xab"; cflags=ADV | REG_NOSUB, nmatch=3)
        @test got == [0, 0, 0, 0, -9, -9, -9, -9, -9, -9]
        @test wide("b", "ab"; cflags=ADV | REG_BOSONLY) == [0, 0, 0, 1]
        @test wide("b", "ba"; cflags=ADV | REG_BOSONLY) == [0, 0, 0, 0, 0, 1]
        @test wide("(a|b)c", "bc"; cflags=ADV | REG_BOSONLY) == [0, 1, 0, 0, 0, 2, 0, 1]
        @test wide("a(b)", "ab"; nmatch=0) == [0, 1, 0, 0]
        @test wide("(a)(b)", "ab"; nmatch=1) == [0, 2, 0, 0, 0, 2]
        @test wide("(a)(b)", "ab"; nmatch=2) == [0, 2, 0, 0, 0, 2, 0, 1]
        @test wide(raw"(a)(b)\1", "aba"; nmatch=2) == [0, 2, 129, 0, 0, 3, 0, 1]
        got = wide(raw"(a)(b)\1", "aba"; nmatch=5)
        @test got == [0, 2, 129, 0, 0, 3, 0, 1, 1, 2, -1, -1, -1, -1]
        @test wide("(a)", "a"; nmatch=4) == [0, 1, 0, 0, 0, 1, 0, 1, -1, -1, -1, -1]
    end

    @testset "the cache of the DFA, many colors, many subexpressions" begin
        got = wide("(a|b)*c(a|b){3}\$", "abbabacabcabbabcbab"; eflags=REG_SMALL)
        @test got == [0, 2, 4, 0, 10, 19, 14, 15, 18, 19]
        # the state set that holds the match is given away to later ones, its end is remembered (rege_dfa.c getvacant)
        got = wide("z(?:(?:a|b)*a(?:a|b){5}c)?", "z" * "abbabbbaababab"^8; eflags=REG_SMALL)
        @test got == [0, 0, 132, 0, 0, 1]
        got = wide("(a+b)+c", "aabab"^30 * "c"; eflags=REG_SMALL, nmatch=1)
        @test got == [0, 1, 0, 0, 0, 151]
        got = wide("(?:a|b)*a(?:a|b){5}c", "abbabbbaababab"^8 * "abbbbbc"; eflags=REG_SMALL)
        @test got == [0, 0, 132, 0, 0, 119]
        got = wide("(?:a|b)*a(?:a|b){5}c", "abbabbbaababab"^8 * "abbbbbc")
        @test got == [0, 0, 132, 0, 0, 119]
        got = wide("abcdefghijklmnopqrstuvwxyz0123", "-abcdefghijklmnopqrstuvwxyz0123")
        @test got == [0, 0, 0, 0, 1, 31]
        @test wide("[a-e]|[c-h]|[g-k]|x|y|z|1|2|3|4", "-4") == [0, 0, 512, 0, 1, 2]
        got = wide("(a)(b)(c)(d)(e)(f)(g)(h)(i)(j)(k)(l)", "abcdefghijkl")
        @test got[1:16] == [0, 12, 0, 0, 0, 12, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5]
        @test got[17:end] == [5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12]
        got = wide(raw"(a)(b)(c)(d)(e)(f)(g)(h)(i)(j)(k)\11\10", "abcdefghijkkj")
        @test got[1:16] == [0, 11, 129, 0, 0, 13, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5]
        @test got[17:end] == [5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11]
        @test wide("(?:[ab]c){12}", "acbcacbcacbcacbcacbcacbc") == [0, 0, 132, 0, 0, 24]
    end

    @testset "wide characters" begin
        @test wide("α+", "xαα") == [0, 0, 0, 0, 1, 3]
        @test wide("Δ", "δ"; cflags=ADV | REG_ICASE) == [0, 0, 0, 0, 0, 1]
        @test wide("[α-ω]+", "aβγz") == [0, 0, 512, 0, 1, 3]
        @test wide("[^一]", "一丁") == [0, 0, 0, 0, 1, 2]
        @test wide("[Ѐ-ӿ]+", "abЖЗc") == [0, 0, 512, 0, 2, 4]
        @test wide("[Ā-\u2fff]+", "aā\u2ffe\u3000") == [0, 0, 512, 0, 1, 3]
        @test wide("[𐀀-\U0001ffff]", "a😀") == [0, 0, 512, 0, 1, 2]
        @test wide(raw"\u4e00\U0001f600", "一😀") == [0, 0, 128, 0, 0, 2]
        @test wide(".", "😀") == [0, 0, 0, 0, 0, 1]
        @test wide("[α-γ]+", "ΑΒ"; cflags=ADV | REG_ICASE) == [0, 0, 512, 0, 0, 2]
        @test wide("é|è", "cafè") == [0, 0, 0, 0, 3, 4]
        @test wide("[āȁ\u0301Ё]", "Ё") == [0, 0, 0, 0, 0, 1]
    end

    @testset "characters fetched by a function" begin
        @test wide("b+", "abbbc"; offset=1) == [0, 0, 0, 0, 0, 3]
        @test wide("^b", "abc"; offset=1) == [0, 0, 0, 0, 0, 1]
        @test wide(raw"(b)\1c", "abbc"; offset=1) == [0, 1, 129, 0, 0, 3, 0, 1]
        @test wide("[[:<:]]b", "abc"; offset=1) == [0, 0, 1152, 0, 0, 1]
        got = wide(raw"(b)\1", "abB"; cflags=ADV | REG_ICASE, offset=1)
        @test got == [0, 1, 129, 0, 0, 2, 0, 1]
    end

    @testset "8-bit characters" begin
        @test narrow("a(b*)c", "xabbc") == [0, 1, 0, 0, 1, 5, 2, 4]
        @test narrow("[^a]+", "abÿa") == [0, 0, 0, 0, 1, 3]
        @test narrow("é", "cafÉ"; cflags=ADV | REG_ICASE) == [0, 0, 0, 0, 3, 4]
        @test narrow("[a-z]+", "AbC"; cflags=ADV | REG_ICASE) == [0, 0, 512, 0, 0, 3]
        @test narrow(raw"(a)\1", "aa") == [0, 1, 129, 0, 0, 2, 0, 1]
        @test narrow(raw"(\xe9)\1", "éé") == [0, 1, 641, 0, 0, 2, 0, 1]
        @test narrow("[[:alpha:]]+", "1éa2") == [0, 0, 1024, 0, 1, 3]
        @test narrow(raw"\w+\s", "ab c") == [0, 0, 1152, 0, 0, 3]
        @test narrow(raw"\x100", "\u0000") == [0, 0, 640, 0, 0, 1]
        @test narrow(".*?b", "aab") == [0, 0, 8320, 0, 0, 3]
        @test narrow("[\u0001-þ]+", "\u0001þÿ") == [0, 0, 512, 0, 0, 2]
        @test narrow("(", "") == [8]
        @test narrow("[[:upper:]]", "a") == [0, 0, 1024, 1]
    end

    @testset "the character classes: which characters of a probe belong to each" begin
        @test members_wide("alnum") == "09AFZafzªµÀßéÿĀāǅʰαΩ\u05d0\u0660\u0669一가Ａ"
        @test members_wide("alpha") == "AFZafzªµÀßéÿĀāǅʰαΩ\u05d0一가Ａ"
        @test members_wide("ascii") == "\u0001\t\n !09AFZ_afz\u007f"
        @test members_wide("blank") == "\t "
        @test members_wide("cntrl") == "\u0001\t\n\u007f"
        @test members_wide("digit") == "09\u0660\u0669"
        got = members_wide("graph")
        @test got == "!09AFZ_afzªµÀ×ßé÷ÿĀāǅʰαΩ\u05d0\u0660\u0669\u2003\u2028\u3000—一가Ａ"
        @test members_wide("lower") == "afzªµßéÿāα"
        @test members_wide("lower"; cflags=ADV | REG_ICASE) ==
            "AFZafzªµÀßéÿĀāǅʰαΩ\u05d0一가Ａ"
        @test members_wide("print") == "09AFZafzªµÀßéÿĀāǅʰαΩ\u05d0\u0660\u0669一가Ａ"
        @test members_wide("punct") == "!_—"
        @test members_wide("space") == "\t\n \u2003\u2028\u3000"
        @test members_wide("upper") == "AFZÀĀΩＡ"
        @test members_wide("upper"; cflags=ADV | REG_ICASE) ==
            "AFZafzªµÀßéÿĀāǅʰαΩ\u05d0一가Ａ"
        @test members_wide("xdigit") == "09AFaf"
        @test members_narrow("alnum") == "09AFZafzªµÀßéÿ"
        @test members_narrow("alpha") == "AFZafzªµÀßéÿ"
        @test members_narrow("ascii") == "\u0001\t\n !09AFZ_afz\u007f"
        @test members_narrow("blank") == "\t "
        @test members_narrow("cntrl") == "\u0001\t\n\u007f"
        @test members_narrow("digit") == "09"
        @test members_narrow("graph") == "!09AFZ_afzªµÀ×ßé÷ÿ"
        @test members_narrow("lower") == "afzªµßéÿ"
        @test members_narrow("lower"; cflags=ADV | REG_ICASE) == "AFZafzªµÀßéÿ"
        @test members_narrow("print") == "09AFZafzªµÀßéÿ"
        @test members_narrow("punct") == "!_"
        @test members_narrow("space") == "\t\n "
        @test members_narrow("upper") == "AFZÀ"
        @test members_narrow("upper"; cflags=ADV | REG_ICASE) == "AFZafzªµÀßéÿ"
        @test members_narrow("xdigit") == "09AFaf"
    end

    @testset "random expressions" begin
        rows = split(RANDOM_ROWS, '\n'; keepempty=false)
        @test length(rows) == 370
        for row in rows
            re, text, cflags, eflags, expected = String.(split(row, ' '))
            text == "EMPTY" && (text = "")
            flags = (cflags=parse(Int, cflags), eflags=parse(Int, eflags), nmatch=4)
            want = parse.(Int, split(expected, ','))
            @test (row, wide(re, text; flags...)) == (row, want)
            @test (row, narrow(re, text; flags...)) == (row, want)
        end
    end

    @testset "the texts of the error codes" begin
        @test error_text(0) == (19, "no errors detected")
        @test error_text(1) == (16, "failed to match")
        @test error_text(2) == (33, "invalid regexp (reg version 0.8)")
        @test error_text(3) == (26, "invalid collating element")
        @test error_text(4) == (24, "invalid character class")
        @test error_text(5) == (26, raw"invalid escape \ sequence")
        @test error_text(6) == (29, "invalid backreference number")
        @test error_text(7) == (25, "brackets [] not balanced")
        @test error_text(8) == (28, "parentheses () not balanced")
        @test error_text(9) == (23, "braces {} not balanced")
        @test error_text(10) == (28, "invalid repetition count(s)")
        @test error_text(11) == (24, "invalid character range")
        @test error_text(12) == (14, "out of memory")
        @test error_text(13) == (27, "quantifier operand invalid")
        @test error_text(15) == (34, "\"can't happen\" -- you found a bug")
        @test error_text(16) == (35, "invalid argument to regex function")
        @test error_text(17) == (44, "character widths of regex and string differ")
        @test error_text(18) == (24, "invalid embedded option")
        # a number that is no code
        @test error_text(14) == (37, "*** unknown regex error code 0xe ***")
        @test error_text(-1) == (44, "*** unknown regex error code 0xffffffff ***")
        @test error_text(-2) == (44, "*** unknown regex error code 0xfffffffe ***")
        # the space of the caller
        @test error_text(1, "", 0) == (16, "")
        @test error_text(1, "", 1) == (16, "")
        @test error_text(1, "", 7) == (16, "failed")
        @test error_text(1, "", 15) == (16, "failed to matc")
        @test error_text(1, "", 16) == (16, "failed to match")
        # from the name to the number and back
        @test error_text(rgx.REG_ATOI, "REG_EBRACE") == (2, "9")
        @test error_text(rgx.REG_ATOI, "REG_OKAY") == (2, "0")
        @test error_text(rgx.REG_ATOI, "REG_BADOPT") == (3, "18")
        @test error_text(rgx.REG_ATOI, "REG_NONE") == (3, "-1")
        @test error_text(rgx.REG_ATOI, "") == (3, "-1")
        @test error_text(rgx.REG_ITOA, "9") == (11, "REG_EBRACE")
        @test error_text(rgx.REG_ITOA, "0") == (9, "REG_OKAY")
        @test error_text(rgx.REG_ITOA, "14") == (7, "REG_14")
        @test error_text(rgx.REG_ITOA, "-1") == (15, "REG_4294967295")
        @test error_text(rgx.REG_ITOA, "  17x") == (10, "REG_MIXED")
        @test error_text(rgx.REG_ITOA, "zz") == (9, "REG_OKAY")
    end

    @testset "wrong arguments, and the record before, between and after" begin
        exec_b(r, C, details) = re_exec(
            r, chars(C, "ab"), 0, 2, nothing, nothing, details, 1, [regmatch_t(-9, -9)],
            0
        )
        details = rm_detail_t(regmatch_t(-7, -7))
        r = rgx.regex()
        @test exec_b(r, charW, details) == 16                       # never compiled
        @test re_free(nothing) === nothing

        @test re_compile(r, chars(charW, "b"), ADV) == 0
        @test (r.re_magic, r.re_csize, r.re_nsub, r.re_endp) == (0xfed7, 4, 0, 0)
        @test exec_b(r, charW, details) == 0
        @test exec_b(r, charA, details) == 17                       # REG_MIXED
        @test exec_b(r, charW, nothing) == 0
        re_free(r)
        @test (r.re_magic, r.re_guts, r.re_fns) == (0, nothing, nothing)
        @test exec_b(r, charW, details) == 16

        @test re_compile(r, chars(charA, "b"), ADV) == 0
        @test r.re_csize == 1
        @test exec_b(r, charW, details) == 17
        @test exec_b(r, charA, details) == 0
        re_free(r)

        @test re_compile(r, chars(charW, "b"), ADV | REG_EXPECT) == 0
        @test exec_b(r, charW, nothing) == 16                       # REG_EXPECT wants details
        @test exec_b(r, charW, details) == 0
        re_free(r)

        @test re_compile(r, chars(charW, "("), ADV) == 8            # a failure leaves no regex
        @test (r.re_magic, r.re_csize, r.re_info, r.re_nsub) == (0, 4, 256, 0)
        @test (r.re_guts, r.re_fns) == (nothing, nothing)

        @test re_compile(r, chars(charW, raw"a$b"), ADV) == 0       # REG_UIMPOSSIBLE
        @test r.re_info == 4096
        @test exec_b(r, charW, details) == 1
        re_free(r)
    end

    setlocale(OLD_LOCALE)
end
