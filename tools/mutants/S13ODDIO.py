# ORIGINAL: S13ODDIO's mutant list — no swipl-devel counterpart. NOT RUN: written edit-only.
# The last row of chunk 2 of the sequences (test/library/s13oddio_seqs_2.pl, seq 9001): the stream an open/3 with a bound
# result argument leaves open is listed by stream_property/2.
PF = "src/os/pl-file.jl"
TARGETS = ["test/library/test_s13oddio_2_swipl.jl"]
MUTANTS = [
    dict(id="ODDIO-1 setFileNameStream_unlocked: the stream gets no context, a refused open/3's stream is not listed", file=PF, targets=TARGETS,
         old="    getStreamContext(ld, s)\n    old = get(gd.stream_filenames",
         new="    old = get(gd.stream_filenames"),
]

# The repairs the sequences found: a stream's locale (pl-stream.c Snew) and peek_string/3 on a wchar_t stream.
PINS = ["test/library/test_s13oddio_repairs_swipl.jl"]
PS = "src/os/pl-stream.jl"
MUTANTS += [
    dict(id="ODDIO-2 Snew(ld, ...): no locale for the new stream", file=PS, targets=PINS,
         old="    (flags & SIO_STATIC) == 0 && initStreamLocale(ld::PL_local_data, s)\n", new=""),
    dict(id="ODDIO-2B Snew(ld, ...): a standard stream gets the current locale too", file=PS,
         targets=["test/core_text/test_locale_stream_swipl.jl"],
         old="    (flags & SIO_STATIC) == 0 && initStreamLocale(ld::PL_local_data, s)\n",
         new="    initStreamLocale(ld::PL_local_data, s)\n"),
    dict(id="ODDIO-3 Sopenmem(ld, ...): no locale for a string stream", file=PS, targets=PINS,
         old="    initStreamLocale(ld::PL_local_data, s)          # pl-stream.c Snew, which Sopenmem calls\n", new=""),
    dict(id="ODDIO-4 open_memory_file: no locale for the memory file's stream", file="packages/clib/memfile.jl", targets=PINS,
         old="        initStreamLocale(ld, fd)                    # pl-stream.c Snew\n", new=""),
    dict(id="ODDIO-5 pipe/2: no locale for the reading end", file="packages/clib/unix.jl", targets=PINS,
         old="    initStreamLocale(ld, in_)                       # pl-stream.c Snew, which Sfdopen calls\n", new=""),
    dict(id="ODDIO-6 pipe/2: no locale for the writing end", file="packages/clib/unix.jl", targets=PINS,
         old="    initStreamLocale(ld, out)\n", new=""),
    dict(id="ODDIO-7 peek_string/3: a wchar_t stream's bytes are counted as its characters", file=PF, targets=PINS,
         old="(s.limitp - s.bufp) ÷ (s.encoding == ENC_WCHAR ? 4 : 1), s.encoding, false\n            )\n\n            if !",
         new="s.limitp - s.bufp, s.encoding, false\n            )\n\n            if !"),
]
TARGETS = TARGETS + PINS + ["test/core_text/test_locale_stream_swipl.jl"]
