#!/usr/bin/env python3
"""S13UP7: the repairs found with swipl-devel's own test files: is/2 and a pending signal, format/2 and an empty call-back."""
TARGETS = ["test/core_lang/test_s13up7.jl"]
MUTANTS = [
    dict(id='S13UP7-1 is/2 on a large term does not look at a pending signal', file='src/pl-arith.jl',
         old='if pushed % 1024 == 0 && is_signalled(ld)',
         new='if false && is_signalled(ld)'),
    dict(id='S13UP7-2 the walk goes on where it was after a collection', file='src/pl-arith.jl',
         old='                if ogtop != ld.gTop                         # gc or stack shift',
         new='                if false                                    # gc or stack shift'),
    dict(id='S13UP7-3 a call-back that wrote no byte fails the format', file='src/os/pl-fmt.jl',
         old='buf === nothing || (rc = oututf8(',
         new='buf === nothing ? (rc = false) : (rc = oututf8(',
         equivalent="`buf` is never nothing: `prepare_sub_format` (src/os/pl-fmt.jl) makes `state.bufp` with a vector and "
                    "`Swrite_memfile` (src/os/pl-stream.jl) only stores a vector in it; no other code writes it, so the "
                    "`nothing` arm is not taken (the line is reached, that arm never)"),
    dict(id='S13UP7-4 the words under the header of a frame stay', file='src/pl-gcdriver.jl',
         old='_clear_header!(slots, ld.frames[i].base, SIZEOF_LOCALFRAME, ltop)',
         new='_clear_header!(slots, ld.frames[i].base, 0, ltop)'),
    dict(id='S13UP7-5 the words under the header of a choice point stay', file='src/pl-gcdriver.jl',
         old='_clear_header!(slots, ld.choices[i].base, SIZEOF_CHOICE, ltop)',
         new='_clear_header!(slots, ld.choices[i].base, 0, ltop)'),
    dict(id='S13UP7-6 the words under the header of a foreign frame stay', file='src/pl-gcdriver.jl',
         old='_clear_header!(slots, ld.fliframes[i].base, SIZEOF_FLIFRAME, ltop)',
         new='_clear_header!(slots, ld.fliframes[i].base, 0, ltop)'),
    dict(id='S13UP7-7 the words under the header of a query stay', file='src/pl-gcdriver.jl',
         old='_clear_header!(slots, ld.queries[i].base, SIZEOF_QUERYFRAME, ltop)',
         new='_clear_header!(slots, ld.queries[i].base, 0, ltop)'),
    dict(id='S13UP7-8 the collection scans the words under the headers', file='src/pl-fli.jl',
         old='clear_header_cells!(ld)  ',
         new='nothing  '),
    dict(id='S13UP7-9 garbage_collect_atoms/0 scans the dead words above lTop', file='src/pl-fli.jl',
         old='    _clear_unread_words!(ld)\n',
         new=''),
]
