# tools/mutants/LANED8.py — ENC1 (lane D relay 7): the UTF-16 / wchar_t encodings of the stream layer (pl-stream.c put_code, Sgetcode and helpers).
# Format: as LANED7.py. Killed by test/core_lang/test_lane_d_swipl.jl rows d351-d382 (and d229, d230).
# UNTESTED: nothing was compiled. Every `old` was checked to occur exactly once in its file at wip/lane-d.
# TARGETS (D-0238): the test files that open a UTF-16 or wchar_t stream or run put_code/Sgetcode over one: lane D's rows, the open/4 file rows.
# S05H: widened to every test file that reaches the UTF-16 / wchar_t code: test_seek_swipl.jl, test_stream2c_functions.jl,
# test_stream2_functions.jl, test_stream2f_functions.jl, test_stream_wchar_swipl.jl, test_file4_swipl.jl.
TL = ["test/core_lang/test_lane_d_swipl.jl", "test/files/test_open_close_swipl.jl", "test/files/test_seek_swipl.jl",
      "test/files/test_stream2c_functions.jl", "test/files/test_stream2_functions.jl", "test/files/test_stream2f_functions.jl",
      "test/files/test_stream_wchar_swipl.jl", "test/core_lang/test_file4_swipl.jl"]
TARGETS = TL
G = "src/os/pl-stream.jl"
MUTANTS = [
    dict(id="LD8-1 put_usc2: big endian writes the low byte first (KILL: d351 vs d352)", file=G, targets=TL,
         old="        if put_byte(c >> 8, s) < 0 || put_byte(c & 0xff, s) < 0\n",
         new="        if put_byte(c & 0xff, s) < 0 || put_byte(c >> 8, s) < 0\n"),
    dict(id="LD8-2 put_usc2: little endian writes the high byte first (KILL: d352)", file=G, targets=TL,
         old="        if put_byte(c & 0xff, s) < 0 || put_byte(c >> 8, s) < 0\n",
         new="        if put_byte(c >> 8, s) < 0 || put_byte(c & 0xff, s) < 0\n"),
    dict(id="LD8-3 put_utf16: a code above 0xffff is one unit (KILL: d351, d352: the surrogate pair)", file=G, targets=TL,
         old='    if c > 0xffff\n        c1, c2 = utf16_encode(c)\n',
         new='    if c > 0x10ffff\n        c1, c2 = utf16_encode(c)\n'),
    dict(id="LD8-4 put_utf16: the second unit of a pair is written little endian under UTF16BE (KILL: d351)", file=G, targets=TL,
         old="            put_usc2(c2, s, s.encoding == ENC_UTF16BE) < 0\n",
         new="            put_usc2(c2, s, s.encoding != ENC_UTF16BE) < 0\n"),
    dict(id="LD8-5 put_code: UTF16BE writes little endian (KILL: d351)", file=G, targets=TL,
         old='        put_utf16(c, s, true) < 0 && return -1\n    elseif enc == ENC_UTF16LE',
         new='        put_utf16(c, s, false) < 0 && return -1\n    elseif enc == ENC_UTF16LE'),
    dict(id="LD8-6 put_code: wchar_t writes two bytes (KILL: d353, d358)", file=G, targets=TL,
         old="        for b in reinterpret(UInt8, [c % Int32])        # pl_wchar_t chr = c; its bytes in memory order\n",
         new="        for b in reinterpret(UInt8, [c % Int32])[1:2]        # pl_wchar_t chr = c; its bytes in memory order\n"),
    dict(id="LD8-7 get_ucs2: big endian reads the low byte first (KILL: d356, d362)", file=G, targets=TL,
         old="            return (c1 << 8) + c2\n",
         new="            return (c2 << 8) + c1\n"),
    dict(id="LD8-8 get_ucs2: a half unit at the end is end of file (KILL: d368: 0xFFFD then -1)", file=G, targets=TL,
         old="        Sseterr(s, SIO_WARN, \"EOF in unicode character\")\n        return UTF8_MALFORMED_REPLACEMENT\n    else\n        if be",
         new="        return -1\n    else\n        if be"),
    dict(id="LD8-9 get_utf16: a pair is not joined (KILL: d356, d357, d229)", file=G, targets=TL,
         old='        return utf16_decode(c, c2)\n',
         new='        return c\n'),
    dict(id="LD8-10 get_utf16: a lead followed by a non-trail is accepted (KILL: d366)", file=G, targets=TL,
         old='        elseif !IS_UTF16_TRAIL(c2)\n',
         new='        elseif false\n'),
    dict(id="LD8-11 get_utf16: a lone trail surrogate is data (KILL: d365)", file=G, targets=TL,
         old='    elseif IS_UTF16_TRAIL(c)\n        Sseterr(s, SIO_WARN, "Lone UTF-16 trail surrogate")\n',
         new='    elseif false\n        Sseterr(s, SIO_WARN, "Lone UTF-16 trail surrogate")\n'),
    dict(id="LD8-12 Sgetcode: UTF16BE reads little endian (KILL: d356)", file=G, targets=TL,
         old='            c = get_utf16(s, true)\n',
         new='            c = get_utf16(s, false)\n'),
    dict(id="LD8-13 Sgetcode: UTF16LE reads big endian (KILL: d355, d357)", file=G, targets=TL,
         old='            c = get_utf16(s, false)\n        elseif enc == ENC_WCHAR',
         new='            c = get_utf16(s, true)\n        elseif enc == ENC_WCHAR'),
    dict(id="LD8-14 Sgetcode: a wchar_t cut short is end of file (KILL: d369: 0xFFFD)", file=G, targets=TL,
         old='            Sseterr(s, SIO_WARN, "EOF in UCS character")\n            return UTF8_MALFORMED_REPLACEMENT\n',
         new='            return -1\n'),
    dict(id="LD8-15 Sgetcode: wchar_t reads the high byte first (KILL: d358)", file=G, targets=TL,
         old="    return Int(reinterpret(Int32, chr)[1])\n",
         new="    return Int(reinterpret(Int32, reverse(chr))[1])\n"),
    # LD8-16, LD8-17, LD8-19 retired (S13STRM3): the ENC_ANSI refusals they mutated are gone; S13STRM1.py's ANSIR rows cover the read side
]
