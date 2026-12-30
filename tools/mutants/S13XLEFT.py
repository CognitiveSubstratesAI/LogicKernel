# ORIGINAL: S13XLEFT — no swipl-devel counterpart.
# tools/mutants/S13XLEFT.py — the mutation list of utf8.h's functions for wide text. Run in CI by tools/mutate_ci.py; each `old`
# occurs EXACTLY once.

H = ["packages/xpce/test/test_h.jl"]
MENU = ["packages/xpce/test/test_sdlmenu.jl"]
TARGETS = H + MENU

MUTANTS = [
    dict(id="XL1 a pair is stored as one unit (KILL: test_h.jl, wide text, 2 bytes)", file="packages/xpce/src/h/utf8.jl", targets=H,
         old="sizeof(eltype(out)) == 2 && return utf16_put_char(out, i, chr)", new="sizeof(eltype(out)) == 1 && return utf16_put_char(out, i, chr)"),
    dict(id="XL2 the last code point of one unit becomes a pair (KILL: test_h.jl, 0xFFFF)", file="packages/xpce/src/h/utf8.jl", targets=H,
         old="    if chr <= 0xffff\n", new="    if chr < 0xffff\n"),
    dict(id="XL3 the trail is lost (KILL: test_h.jl, wide text, 2 bytes)", file="packages/xpce/src/h/utf8.jl", targets=H,
         old="out[i + 1] = t % eltype(out)", new="out[i + 1] = l % eltype(out)"),
    dict(id="XL4 pairs are combined in units of 4 bytes (KILL: test_h.jl, UInt32[0xD83D, 0xDE00])", file="packages/xpce/src/h/utf8.jl", targets=H,
         old="if sizeof(eltype(in)) == 2 && IS_UTF16_LEAD(c)", new="if IS_UTF16_LEAD(c)"),
    dict(id="XL5 a lead is combined with any unit (KILL: test_h.jl, a lead before another character)", file="packages/xpce/src/h/utf8.jl", targets=H,
         old='&&\n        IS_UTF16_TRAIL(in[i + 1])', new=""),
    dict(id="XL6 the position after a pair is its trail (KILL: test_h.jl, get_wchar gives next)", file="packages/xpce/src/h/utf8.jl", targets=H,
         old="in[i + 1]), i + 2)", new="in[i + 1]), i + 1)"),
    dict(id="XL7 every character goes to the first place (KILL: test_sdlmenu.jl, a wide text)", file="packages/xpce/src/txt/i18n.jl", targets=MENU,
         old="o = put_wchar(ws, o, chr)", new="put_wchar(ws, o, chr)"),
]
