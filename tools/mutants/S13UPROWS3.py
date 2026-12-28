# ORIGINAL: S13UPROWS3's mutant list. Each id names the testset that kills it. NOTHING was run when this list was written.
FM = "test/core_lang/test_format_swipl.jl"
UL = "test/library/test_s13up_library.jl"
TARGETS = [FM, UL]


def m(id, file, old, new, targets, equivalent=""):
    return dict(id=id, file=file, targets=targets, old=old, new=new, equivalent=equivalent)


MUTANTS = [
    m('UPR3-F1 the output of a call-back starts without a buffer (KILL: f107-f112; profile_report:no_samples)', 'src/os/pl-fmt.jl',
      '(UInt8[0x00]), Ref(1), fstate, nothing', '(nothing), Ref(0), fstate, nothing', [FM, UL],
      equivalent="the first write takes a new buffer either way (src/os/pl-stream.jl Swrite_memfile: the given one is not "
                 "malloced and holds one byte, `nothing` has `allocated == 0`); with nothing written the size is 0, so "
                 "`end_sub_format` puts nothing out from either; no code but that function reads the buffer"),
]
