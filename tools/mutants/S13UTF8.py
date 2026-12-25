# ORIGINAL: S13UTF8's mutant list: no swipl-devel counterpart.
# tools/mutants/S13UTF8.py: the battery of library(unicode), uniname and unicode_security (packages/utf8proc). Run ONCE, in CI.
# Format: tools/mutate_drive.py's. Verdicts: written by the battery, not yet run (NOT RUN).
T_U = "test/library/test_s13utf8_swipl.jl"
TARGETS = [T_U]
U = "packages/utf8proc/unicode4pl.jl"
MUTANTS = [
    dict(id="S13UTF8-1 unify_symbol: a category keeps its second letter in upper case (KILL the t01 row)", file=U, targets=[T_U],
         old="UInt8[UInt8(name[1]), UInt8(lowercase(name[2]))]", new="UInt8[UInt8(name[1]), UInt8(name[2])]"),
    dict(id="S13UTF8-2 unify_symbol: the one-letter category no longer matches", file=U, targets=[T_U],
         old="a !== nothing && a[1] == 1 && UInt8(name[1]) == a[2][1] && return true",
         new="a !== nothing && a[1] == 2 && UInt8(name[1]) == a[2][1] && return true"),
    dict(id="S13UTF8-3 unify_symbol: the value 0 is rejected for the Indic map too (KILL the `none` row)", file=U, targets=[T_U],
         old="code == 0 && map !== indic_conjunct_break_map && return false", new="code == 0 && return false"),
    dict(id="S13UTF8-4 unicode_property: the code range lets U+110000 through", file=U, targets=[T_U],
         old="if u < 0 || u > 0x10FFFF", new="if u < 0 || u > 0x110000"),
    dict(id="S13UTF8-5 unicode_property: the width reads the wrong bits", file=U, targets=[T_U],
         old="Int((p.flags >> 4) & 0x0003)", new="Int((p.flags >> 3) & 0x0003)"),
    dict(id="S13UTF8-6 unicode_property: uppercase of a code that has none answers itself", file=U, targets=[T_U],
         old="m = ccall(:utf8proc_toupper, Int32, (Int32,), uc)\n        ok = m != uc &&",
         new="m = ccall(:utf8proc_toupper, Int32, (Int32,), uc)\n        ok = true &&"),
    dict(id="S13UTF8-7 unicode_property: quiet is not read", file=U, targets=[T_U],
         old="elseif !quiet\n", new="elseif true\n"),
    dict(id="S13UTF8-8 get_map_mask: the option bits are shifted by one entry", file=U, targets=[T_U],
         old="values[k] === true && (m |= bit)", new="values[k] === true && (m |= bit << 1)"),
    dict(id="S13UTF8-9 unicode_map: an empty input goes to utf8proc", file=U, targets=[T_U],
         old="if len_in == 0                          # empty atom", new="if len_in < 0                          # empty atom"),
    dict(id="S13UTF8-10 unicode_map: not-assigned raises nothing", file=U, targets=[T_U],
         old="|| len_out == UTF8PROC_ERROR_NOTASSIGNED", new="|| len_out == -40"),
    dict(id="S13UTF8-11 text_to_graphemes: a cluster starts one byte late", file=U, targets=[T_U],
         old="            cluster_start = s\n", new="            cluster_start = s + 1\n"),
    dict(id="S13UTF8-12 graphemes_to_text: the tail is not checked for nil", file=U, targets=[T_U],
         old="if rc && !PL_get_nil_ex(ld, tail)", new="if rc && false"),
    dict(id="S13UTF8-13 codepoint_valid: an unassigned code is valid", file=U, targets=[T_U],
         old="return p.category != UTF8PROC_CATEGORY_CN ? FTRUE : FFALSE", new="return FTRUE"),
    dict(id="S13UTF8-14 install: the normalisation hook is not installed", file=U, targets=[T_U],
         old="    PL_atom_normalize_hook(gd, ld, _normalize_hook)\n", new="",
         equivalent="pl-prologflag.jl ensure_unicode_normalize_hook installs the same function on the first request"),
]
