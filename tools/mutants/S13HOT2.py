#!/usr/bin/env python3
# tools/mutants/S13HOT2.py - buffers of pl-rec.c's walks that the engine keeps between calls. NOT RUN.
T = "test/db/test_s13hot2_record_buffers.jl"
TARGETS = [T]


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


F = "src/pl-rec.jl"
MUTANTS = [
    m('S13HOT2-1 a record is the kept code buffer itself', F,
      'flags, copy(info.code), values)', 'flags, info.code, values)'),
    m('S13HOT2-2 the kept compile_info is not taken out', F,
      '    ld.rec_buffers = nothing\n', ''),
    m('S13HOT2-3 the kept code buffer is not emptied', F,
      '    empty!(info.code)\n    empty!(info.values)', '    empty!(info.values)'),
    m('S13HOT2-4 the variable count stays', F,
      '    info.nvars = 0\n    ld.rec_buffers = info', '    ld.rec_buffers = info'),
    m('S13HOT2-5 the size on the global stack stays', F,
      '    info.size = 0\n    info.nvars = 0\n    ld.rec_buffers', '    info.nvars = 0\n    ld.rec_buffers'),
    m('S13HOT2-6 the buffers of a large term are kept', F,
      'info.size > 4096 || info.nvars > 512) && return nothing', 'false) && return nothing'),
    m('S13HOT2-7 the kept copy state starts where the last copy ended', F,
      'b.data, b.gbase, b.gstore = 1, gbase, gbase', 'b.gbase, b.gstore = gbase, gbase'),
    m('S13HOT2-8 a byte above ASCII is taken as UTF-8', "src/os/pl-text.jl",
      'b[i] < 0x80 || return nothing', 'true'),
    m("S13HOT2-9 a reference's number is read one byte only", "src/pl-dbref.jl",
      'x |= UInt64(name[i]) << (8 * (i - 1))', 'i == 1 && (x |= UInt64(name[i]))'),
]
