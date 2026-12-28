# UPSTREAM: swipl-devel packages/nlp/isub.c @ b8570e776407
# CLASS: code
# COPYRIGHT: Copyright 2004-2011 by the National and Technical University of Athens
#
# S13NLP: the isub string similarity (Giorgos Stoilos, modified by Jan Wielemaker and Jerome Euzenat). All of isub.c
# but its `STAND_ALONE` `main` (NOT PORTED: a test program). A C `wchar_t *` is a `Vector{UInt32}` that keeps its NUL,
# edited in place; the pointer is its first element. `DEBUG` expands to nothing and has no Julia text.

# PORT: isub.c ZERO_TO_ONE as ISUB_ZERO_TO_ONE
"Result in [0,1] range, [-1,1] if not set (isub.c)."
const ISUB_ZERO_TO_ONE = 0x1
# PORT: isub.c NORMALIZE as ISUB_NORMALIZE
"Normalize input words (isub.c)."
const ISUB_NORMALIZE = 0x2

# ORIGINAL: the C library's `wcslen` over a vector (no kernel form of it; upstream calls libc).
"The number of elements before the first NUL of `s` (the C library's `wcslen`)."
function isub_wcslen(s::Vector{UInt32})::Int
    n = 0
    while n < length(s) && s[n + 1] != 0
        n += 1
    end
    return n
end

# PORT: isub.c toLowerCase
"Lower-case `s` in place, by the C library's `iswupper` and `towlower` (isub.c)."
function toLowerCase(s::Vector{UInt32})::Nothing
    q = 1
    while s[q] != 0
        c = s[q]
        if ccall(:iswupper, Cint, (Cuint,), c) != 0
            s[q] = ccall(:towlower, Cuint, (Cuint,), c)
        end
        q += 1
    end
    return nothing
end

# PORT: isub.c normalizeString
"Remove every `remo` from `s` in place (isub.c)."
function normalizeString(s::Vector{UInt32}, remo::UInt32)::Nothing
    o = 1
    q = 1
    while s[q] != 0
        if s[q] != remo
            s[o] = s[q]
            o += 1
        end
        q += 1
    end
    s[o] = 0
    return nothing
end

# PORT: isub.c common_prefix_length
"The length of the common prefix of `s1` and `s2` (isub.c)."
function common_prefix_length(s1::Vector{UInt32}, s2::Vector{UInt32})::Int
    n = min(isub_wcslen(s1), isub_wcslen(s2))
    i = 0
    while i < n
        s1[i + 1] != s2[i + 1] && break
        i += 1
    end
    return i
end

# isub_score_inplace() takes O(N^3) time for strings of length N. If interrupted is not `nothing` (upstream: NULL) it is
# called regularly and the computation is aborted, returning 0.0, if it returns true.

# PORT: isub.c isub_score_inplace
# (`i`, `j`, `k` and the `start`/`end` indexes are upstream's 0-based offsets; `s[x + 1]` is `s[x]`)
# SYNC: 10.1.21 f162d40
"The isub similarity of the NUL-terminated `s1` and `s2`, which it modifies; 0.0 when `interrupted` says so (isub.c)."
function isub_score_inplace(
    s1::Vector{UInt32}, s2::Vector{UInt32}, options::Int, substring_threshold::Int,
    interrupted::F
)::Float64 where {F}
    common = 0.0
    best = 2

    if options & ISUB_NORMALIZE != 0
        toLowerCase(s1)
        toLowerCase(s2)

        normalizeString(s1, UInt32('.'))
        normalizeString(s2, UInt32('.'))
        normalizeString(s1, UInt32('_'))
        normalizeString(s2, UInt32('_'))
        normalizeString(s1, UInt32(' '))
        normalizeString(s2, UInt32(' '))
    end

    common_prefix_len = common_prefix_length(s1, s2)
    l1 = isub_wcslen(s1)                                    # length of s
    l2 = isub_wcslen(s2)                                    # length of t
    L1 = l1
    L2 = l2
    L1 == 0 && L2 == 0 && return 1.0

    # Modification JE: giorgos put -1 instead of 0
    (L1 == 0 || L2 == 0) && return 0.0

    while l1 > 0 && l2 > 0 && best != 0
        i = 0                                               # iterates through s1
        startS2 = 0
        endS2 = 0
        startS1 = 0
        endS1 = 0
        p = 0

        best = 0                                            # the best subs length so far

        while i < l1 && l1 - i > best
            j = 0                                           # iterates through s2

            interrupted !== nothing && i % 64 == 0 && interrupted() && return 0.0

            while l2 - j > best
                k = i

                while j < l2 && s1[k + 1] != s2[j + 1]
                    j += 1
                end
                if j != l2                                  # we have found a starting point
                    p = j
                    j += 1
                    k += 1
                    while j < l2 && k < l1 && s1[k + 1] == s2[j + 1]
                        j += 1
                        k += 1
                    end
                    if k - i > best
                        best = k - i
                        startS1 = i
                        endS1 = k
                        startS2 = p
                        endS2 = j
                    end
                end
            end
            i += 1
        end

        copyto!(s1, startS1 + 1, s1, endS1 + 1, l1 + 1 - endS1)     # memmove
        copyto!(s2, startS2 + 1, s2, endS2 + 1, l2 + 1 - endS2)
        l1 -= endS1 - startS1
        l2 -= endS2 - startS2

        if best > substring_threshold                       # Original algorighm used best > 2
            common += best
        else
            best = 0
        end
    end

    scaledCommon = Float64(2.0 * common) / Float64(L1 + L2)
    commonality = scaledCommon
    dissimilarity = 0.0
    rest1 = Float64(L1) - common
    rest2 = Float64(L2) - common
    unmatchedS1 = rest1 / Float64(L1)
    unmatchedS2 = rest2 / Float64(L2)

    # Hamacher Product
    suma = unmatchedS1 + unmatchedS2
    product = unmatchedS1 * unmatchedS2
    p = 0.6                                                 # For 1 it coincides with the algebraic product

    winklerImprovementVal = Float64(min(4, common_prefix_len)) * 0.1 * (1.0 - commonality)

    if (suma - product) == 0
        dissimilarity = 0.0
    else
        dissimilarity = product / (p + (1 - p) * (suma - product))
    end

    # Modification JE: returned normalization (instead of [-1 1])
    result = commonality - dissimilarity + winklerImprovementVal

    if options & ISUB_ZERO_TO_ONE != 0
        return (result + 1) / 2
    else
        return result                                       # Original algorithm returns result in [-1,1]
    end
end

# PORT: isub.c isub_score
# SYNC: 10.1.21 f162d40
"`isub_score_inplace` over copies of `st1` and `st2` (isub.c)."
function isub_score(
    st1::Vector{UInt32}, st2::Vector{UInt32}, options::Int, substring_threshold::Int
)::Float64
    s1 = copy(st1)
    s2 = copy(st2)
    return isub_score_inplace(s1, s2, options, substring_threshold, nothing)
end
