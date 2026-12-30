# UPSTREAM: swipl-devel packages/xpce/src/rgx/regerror.c @ 5d3ebfc0075c
# UPSTREAM: swipl-devel packages/xpce/src/rgx/regerrs.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c) 1998, 1999 Henry Spencer.  All rights reserved.
#
# S13XPRGX: the error codes in words. The whole notice is upstream's file COPYRIGHT in this directory.

# PORT: regerror.c rerr
"Struct to map among codes, code names, and explanations (regerror.c)."
struct rerr
    code::Int
    name::String
    explain::String
end

# PORT: regerror.c rerrs
# the rows of regerrs.h
const rerrs = rerr[
    rerr(REG_OKAY, "REG_OKAY", "no errors detected"),
    rerr(REG_NOMATCH, "REG_NOMATCH", "failed to match"),
    rerr(REG_BADPAT, "REG_BADPAT", "invalid regexp (reg version 0.8)"),
    rerr(REG_ECOLLATE, "REG_ECOLLATE", "invalid collating element"),
    rerr(REG_ECTYPE, "REG_ECTYPE", "invalid character class"),
    rerr(REG_EESCAPE, "REG_EESCAPE", "invalid escape \\ sequence"),
    rerr(REG_ESUBREG, "REG_ESUBREG", "invalid backreference number"),
    rerr(REG_EBRACK, "REG_EBRACK", "brackets [] not balanced"),
    rerr(REG_EPAREN, "REG_EPAREN", "parentheses () not balanced"),
    rerr(REG_EBRACE, "REG_EBRACE", "braces {} not balanced"),
    rerr(REG_BADBR, "REG_BADBR", "invalid repetition count(s)"),
    rerr(REG_ERANGE, "REG_ERANGE", "invalid character range"),
    rerr(REG_ESPACE, "REG_ESPACE", "out of memory"),
    rerr(REG_BADRPT, "REG_BADRPT", "quantifier operand invalid"),
    rerr(REG_ASSERT, "REG_ASSERT", "\"can't happen\" -- you found a bug"),
    rerr(REG_INVARG, "REG_INVARG", "invalid argument to regex function"),
    rerr(REG_MIXED, "REG_MIXED", "character widths of regex and string differ"),
    rerr(REG_BADOPT, "REG_BADOPT", "invalid embedded option"),
    rerr(-1, "", "oops")                           # explanation special-cased in code
]

# PORT: regerror.c regerror as re_error
"""
The interface to error numbers: write the text for `errcode`, 0-terminated, into the first `errbuf_size` bytes of
`errbuf`; the space needed, including the 0. REG_ATOI and REG_ITOA read a name or a number from `errbuf` and write the
number or the name (regerror.c).
"""
function re_error(
    errcode::Int, ::Union{Nothing, regex}, errbuf::Vector{UInt8}, errbuf_size::Int
)::Int
    if errcode == REG_ATOI                          # convert name to number
        name = _errbuf_text(errbuf)
        i = findfirst(r -> r.code < 0 || r.name == name, rerrs)::Int
        msg = string(rerrs[i].code)                 # code is -1 for unknown
    elseif errcode == REG_ITOA                      # convert number to name
        icode = Int(ccall(:atoi, Cint, (Ptr{UInt8},), errbuf))      # not our problem if this fails
        r = _rerr(icode)
        msg = r.code >= 0 ? r.name : "REG_$(icode % UInt32)"        # unknown; tell him the number
    else                                            # a real, normal error code
        r = _rerr(errcode)
        if r.code >= 0
            msg = r.explain
        else                                        # unknown; say so
            msg = "*** unknown regex error code 0x$(string(errcode % UInt32; base=16)) ***"
        end
    end

    len = ncodeunits(msg) + 1                       # space needed, including NUL
    if errbuf_size > 0
        n = min(len - 1, errbuf_size - 1)           # truncate to fit
        copyto!(errbuf, 1, codeunits(msg), 1, n)
        errbuf[n + 1] = 0x00
    end

    return len
end

# ORIGINAL: the search loop that two arms of regerror have.
"The row of `code`, or the last one."
_rerr(code::Int)::rerr = rerrs[findfirst(r -> r.code < 0 || r.code == code, rerrs)::Int]

# ORIGINAL: a `char *` as a String.
"The bytes of `buf` before its first 0."
function _errbuf_text(buf::Vector{UInt8})::String
    n = findfirst(iszero, buf)
    return String(n === nothing ? copy(buf) : buf[1:(n - 1)])
end
