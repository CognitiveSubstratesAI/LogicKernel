# ORIGINAL: S13STACKW's mutant list — the atom GC's scan of the stacks of an engine that runs (src/pl-gcdriver.jl), and the checks that no
# value beside the stacks names an atom (src/pl-gc.jl). Format: tools/mutate_drive.py's. Verdicts: the battery has not run.
# No row for the fence, the `:monotonic` order and the two `min`: a test cannot tell them apart on x86-64 (EQUIVALENT there).
GD = 'src/pl-gcdriver.jl'
GC = 'src/pl-gc.jl'
IN = 'src/pl-inline.jl'
TARGETS = ['test/core_lang/test_s13stackw_wb.jl', 'test/core_lang/test_s13agm1_swipl.jl', 'test/core_lang/test_s13agm6.jl',
           'test/core_lang/test_gc_checker.jl']
MUTANTS = [
    dict(id='S13STACKW-M1 the scan reads the word before', file=GD,
         old='unsafe_load(pointer(v), i, :monotonic)', new='unsafe_load(pointer(v), max(i - 1, 1), :monotonic)'),
    dict(id='S13STACKW-M2 the last word of a read is not scanned', file=GD,
         old='        for i in 1:length(words)\n', new='        for i in 1:(length(words) - 1)\n'),
    dict(id='S13STACKW-M3 the check of the value table is left out', file=GC,
         old='        kind(ld.vtable[i]) === GND ||\n', new='        true ||\n'),
    dict(id='S13STACKW-M4 the check of the side values is left out', file=GC,
         old='    _check_side_values!(r, ld)\n', new=''),
    dict(id='S13STACKW-M5 a symbol is stored as a side value', file=IN,
         old='    elseif k === SYM                                            # its atom word (L1e e1)\n',
         new='    elseif false\n'),
]
