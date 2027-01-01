# UPSTREAM: swipl-devel packages/xpce/src/h/charwidth.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: charwidth.h uchar_display_width
"Display columns of a code point: 0 for combining characters, 2 for wide ones, else what the host says."
function uchar_display_width(c::Integer)::Int
    c == 0 && return 0
    if (0x0300 <= c <= 0x036F) ||
        (0x1AB0 <= c <= 0x1AFF) ||
        (0x1DC0 <= c <= 0x1DFF) ||
        (0x20D0 <= c <= 0x20FF) ||
        (0xFE20 <= c <= 0xFE2F) ||
        c == 0x200C || c == 0x200D ||
        c == 0xFE0E || c == 0xFE0F
        return 0
    end
    if (0x1100 <= c <= 0x115F) ||
        (0x2E80 <= c <= 0x303E) ||
        (0x3041 <= c <= 0x33BF) ||
        (0x3400 <= c <= 0x4DBF) ||
        (0x4E00 <= c <= 0x9FFF) ||
        (0xA000 <= c <= 0xA4CF) ||
        (0xA960 <= c <= 0xA97F) ||
        (0xAC00 <= c <= 0xD7FF) ||
        (0xF900 <= c <= 0xFAFF) ||
        (0xFE10 <= c <= 0xFE1F) ||
        (0xFE30 <= c <= 0xFE4F) ||
        (0xFF01 <= c <= 0xFF60) ||
        (0xFFE0 <= c <= 0xFFE6) ||
        (0x1B000 <= c <= 0x1B0FF) ||
        (0x1F004 <= c <= 0x1F0CF) ||
        (0x1F300 <= c <= 0x1F9FF) ||
        (0x20000 <= c <= 0x2FFFD) ||
        (0x30000 <= c <= 0x3FFFD)
        return 2
    end
    w = hostWcWidth(Int(c))
    return w >= 0 ? w : 1
end
