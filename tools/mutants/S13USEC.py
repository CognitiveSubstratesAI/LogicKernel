# ORIGINAL: S13USEC's mutant list: no swipl-devel counterpart.
# tools/mutants/S13USEC.py: the battery of library(unicode_security) (packages/utf8proc/unicode_security4pl.jl). Run ONCE, in CI.
# Format: tools/mutate_drive.py's. Verdicts: written by the battery, not yet run (NOT RUN).
T_U = "test/library/test_s13usec_swipl.jl"
TARGETS = [T_U]
U = "packages/utf8proc/unicode_security4pl.jl"
MUTANTS = [
    dict(id="S13USEC-1 range_lookup: the range takes one code point too many", file=U, targets=[T_U],
         old="elseif cp >= e.start + e.len", new="elseif cp > e.start + e.len"),
    dict(id="S13USEC-2 unicode_script: the code range lets -1 reach the table", file=U, targets=[T_U],
         old="    (cp < 0 || cp > 0x10FFFF) && return FFALSE\n    sid = ", new="    cp > 0x10FFFF && return FFALSE\n    sid = "),
    dict(id="S13USEC-3 augment_scx: Hiragana does not add Jpan", file=U, targets=[T_U],
         old="if sc_Hira >= 0 && bs_get(b, sc_Hira)\n        sc_Jpan >= 0 && (b = bs_set(b, sc_Jpan))",
         new="if sc_Hira >= 0 && bs_get(b, sc_Hira)\n        sc_Jpan >= 0 && (b = b)"),
    dict(id="S13USEC-4 resolved_scripts: the sets are not intersected", file=U, targets=[T_U],
         old="cur = bs_and(cur, scx)", new="cur = scx"),
    dict(id="S13USEC-5 intentional_lookup: no pair is intentional", file=U, targets=[T_U],
         old="            return true\n        end\n    end\n    return false\nend",
         new="            return false\n        end\n    end\n    return false\nend"),
    dict(id="S13USEC-6 substitute_skeleton: the mapping starts one code point late", file=U, targets=[T_U],
         old="reinterpret(Int32, chars[off + j])", new="reinterpret(Int32, chars[off + j + 1])"),
    dict(id="S13USEC-7 skeleton: no final NFD", file=U, targets=[T_U],
         old="    return nfd(sub)\n", new="    return sub\n"),
    dict(id="S13USEC-8 options: ignore_intentional(false) sets the flag", file=U, targets=[T_U],
         old="                flag = false\n            else", new="                flag = true\n            else"),
    dict(id="S13USEC-9 options: a partial list is accepted", file=U, targets=[T_U],
         old="if PL_skip_list(ld, opts)[1] != PL_LIST", new="if PL_skip_list(ld, opts)[1] == PL_NOT_A_LIST"),
    dict(id="S13USEC-10 classify_text: ascii_only does not ask for Allowed", file=U, targets=[T_U],
         old="only_ascii && all_allowed && return \"ascii_only\"", new="only_ascii && return \"ascii_only\""),
    dict(id="S13USEC-11 classify_text: Latin with Greek is not moderately restrictive", file=U, targets=[T_U],
         old='profile_pair(sc_Latn, sc_Grek)) &&\n            return', new="profile_pair(sc_Latn, sc_Latn)) && return"),
    dict(id="S13USEC-12 unicode_identifier_type: the last type is left out", file=U, targets=[T_U],
         old="for i in 0:(UTS39_IDTYPE_COUNT - 1)", new="for i in 0:(UTS39_IDTYPE_COUNT - 2)"),
]
