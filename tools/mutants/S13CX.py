# ORIGINAL: S13CX's mutant list: no swipl-devel counterpart.
# tools/mutants/S13CX.py: the `release` slot of the stream blob type (pl-file.c release_stream_ref). Format:
# tools/mutate_drive.py's (as S13BD.py). Verdicts: written by the battery, not yet run.
T = ["test/core_lang/test_file_leftrows11.jl"]
N = ["test/core_lang/test_s13mut15.jl"]
TARGETS = T + N
F = "src/os/pl-file.jl"
MUTANTS = [
    dict(id="S13CX-1 stream_blob installs no release hook (KILL the slot row)", file=F, targets=T,
         old="    release_stream_ref,\n",
         new="    nothing,\n"),
    dict(id="S13CX-2 the release slot releases nothing (KILL the count after release)", file=F, targets=T,
         old="    return release_stream_ref(ld, blob_stream_ref(ld, aref))\n",
         new="    return true\n"),
    dict(id="S13CX-3 the release slot swaps read and write (KILL the pair in the warning)", file=F, targets=N,
         old="    return release_stream_ref(ld, blob_stream_ref(ld, aref))\n",
         new="    r = blob_stream_ref(ld, aref)\n    return release_stream_ref(ld, stream_ref(r.write, r.read))\n"),
]
