# UPSTREAM: swipl-devel packages/xpce/src/rgx/regex.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c) 1998, 1999 Henry Spencer.  All rights reserved.
#
# S13XPRGX: the interface of the engine: `regex_t`, the results of a match, the flags and the error codes. The whole
# notice is upstream's file COPYRIGHT in this directory.

# PORT: regex.h REG_UBACKREF
# The bits of `re_info`, one constant per #define.
const REG_UBACKREF = 0x0001
const REG_ULOOKAHEAD = 0x0002
const REG_UBOUNDS = 0x0004
const REG_UBRACES = 0x0008
const REG_UBSALNUM = 0x0010
const REG_UPBOTCH = 0x0020
const REG_UBBS = 0x0040
const REG_UNONPOSIX = 0x0080
const REG_UUNSPEC = 0x0100
const REG_UUNPORT = 0x0200
const REG_ULOCALE = 0x0400
const REG_UEMPTYMATCH = 0x0800
const REG_UIMPOSSIBLE = 0x1000
const REG_USHORTEST = 0x2000

# PORT: regex.h regex_t
# DIVERGES: C hides the innards behind `char *re_guts` and `char *re_fns`; here they are the type parameters `G` and `F`,
# and regcomp.jl names the one instance.
"A compiled regular expression, or rather the front end to it (regex.h)."
mutable struct regex_t{G, F}
    re_magic::Int                                   # magic number
    re_nsub::Int                                    # number of subexpressions
    re_info::Int                                    # information about RE
    re_csize::Int                                   # sizeof(character)
    re_endp::Int                                    # backward compatibility kludge
    re_guts::Union{Nothing, G}
    re_fns::Union{Nothing, F}
    regex_t{G, F}() where {G, F} = new{G, F}(0, 0, 0, 0, 0, nothing, nothing)
end

# PORT: regex.h regmatch_t
"Where a (sub)expression matched: the offsets, from 0, of its start and of its end; -1 for no match (regex.h)."
struct regmatch_t
    rm_so::Int                                      # start of substring
    rm_eo::Int                                      # end of substring
end

# PORT: regex.h rm_detail_t
"Supplementary reporting of a match (regex.h)."
mutable struct rm_detail_t
    rm_extend::regmatch_t                           # see REG_EXPECT
end

# PORT: regex.h REG_BASIC
# The flags of the compilation, one constant per #define.
const REG_BASIC = 0x0000                            # BREs (convenience)
const REG_EXTENDED = 0x0001                         # EREs
const REG_ADVF = 0x0002                             # advanced features in EREs
const REG_ADVANCED = 0x0003                         # AREs (which are also EREs)
const REG_QUOTE = 0x0004                            # no special characters, none
const REG_NOSPEC = REG_QUOTE                        # historical synonym
const REG_ICASE = 0x0008                            # ignore case
const REG_NOSUB = 0x0010                            # don't care about subexpressions
const REG_EXPANDED = 0x0020                         # expanded format, white space & comments
const REG_NLSTOP = 0x0040                           # \n doesn't match . or [^ ]
const REG_NLANCH = 0x0080                           # ^ matches after \n, $ before
const REG_NEWLINE = 0x00c0                          # newlines are line terminators
const REG_PEND = 0x0100                             # ugh -- backward-compatibility hack
const REG_EXPECT = 0x0200                           # report details on partial/limited matches
const REG_BOSONLY = 0x0400                          # temporary kludge for BOS-only matches
const REG_DUMP = 0x0800                             # none of your business :-)
const REG_FAKE = 0x1000                             # none of your business :-)
const REG_PROGRESS = 0x2000                         # none of your business :-)

# PORT: regex.h REG_NOTBOL
# The flags of the execution, one constant per #define.
const REG_NOTBOL = 0x0001                           # BOS is not BOL
const REG_NOTEOL = 0x0002                           # EOS is not EOL
const REG_STARTEND = 0x0004                         # backward compatibility kludge
const REG_FTRACE = 0x0008                           # none of your business
const REG_MTRACE = 0x0010                           # none of your business
const REG_SMALL = 0x0020                            # none of your business

# PORT: regex.h REG_OKAY
# The error codes, one constant per #define.
const REG_OKAY = 0                                  # no errors detected
const REG_NOMATCH = 1                               # failed to match
const REG_BADPAT = 2                                # invalid regexp
const REG_ECOLLATE = 3                              # invalid collating element
const REG_ECTYPE = 4                                # invalid character class
const REG_EESCAPE = 5                               # invalid escape \ sequence
const REG_ESUBREG = 6                               # invalid backreference number
const REG_EBRACK = 7                                # brackets [] not balanced
const REG_EPAREN = 8                                # parentheses () not balanced
const REG_EBRACE = 9                                # braces {} not balanced
const REG_BADBR = 10                                # invalid repetition count(s)
const REG_ERANGE = 11                               # invalid character range
const REG_ESPACE = 12                               # out of memory
const REG_BADRPT = 13                               # quantifier operand invalid
const REG_ASSERT = 15                               # "can't happen" -- you found a bug
const REG_INVARG = 16                               # invalid argument to regex function
const REG_MIXED = 17                                # character widths of regex and string differ
const REG_BADOPT = 18                               # invalid embedded option
# two specials for debugging and testing
const REG_ATOI = 101                                # convert error-code name to number
const REG_ITOA = 102                                # convert error-code number to name
