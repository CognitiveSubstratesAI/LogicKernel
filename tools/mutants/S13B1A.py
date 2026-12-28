# ORIGINAL: S13B1A's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13B1A.py - the `release` step of the atom collector (pl-atom.c invalidateAtom), first part. NOT RUN (edit-only).
# The collection beside a live thread has its rows in S13GCLIFT2.py.
TARGETS = [
    "test/core_lang/test_s13b1a_wb.jl",
    "test/core_lang/test_s13g1a_wb.jl",
]
# the files that set, read or close with the locale of a stream
TL = [
    "test/core_lang/test_s13b1a_wb.jl",
    "test/core_text/test_locale_stream_swipl.jl",
    "test/core_text/test_locale_swipl.jl",
]
TARGETS = TARGETS + TL[1:]
F = "src/pl-fli.jl"
P = "src/pl-thread.jl"


def m(i, file, old, new):
    return dict(id=i, file=file, targets=TARGETS[:2], old=old, new=new)


MUTANTS = [
    # M1 (a kept type) went with S13THRBLOB: every kernel type has its release; M2 (the refusal beside a live thread) went with S13GCLIFT2
    # M3 and M5 (a type named in the collector) went with S13B1D: the collector calls the slot of the type
    m('B1A-M4 a mutex blob is freed without its release (KILL released: an anonymous mutex)', 'src/pl-mutex.jl',
      '    "mutex",\n    release_mutexref,\n', '    "mutex",\n    nothing,\n'),
    m('B1A-M6 a queue blob is freed without its release (KILL released: an anonymous message queue)', P,
      '    "message_queue",\n    release_message_queue_ref!,\n', '    "message_queue",\n    nothing,\n'),
    # S13B1B item 1: the reference of lookupBlob goes once the term holds the blob
    m('B1B-M1 unifyLocale keeps the reference (KILL a new handle has no reference but the holder\'s: locale)', 'src/os/pl-locale.jl',
      '    PL_unregister_atom(gd.atoms, w, ld)                         # PL_put_blob', '    # PL_put_blob'),
    m('B1B-M2 PL_unify_recref keeps the reference (KILL the same: record)', 'src/pl-dbref.jl',
      '    PL_unregister_atom(gd.atoms, w, ld)     # PL_unify_blob', '    # PL_unify_blob'),
    m('B1B-M3 unify_zipper keeps the reference (KILL the same: zipper)', 'src/pl-zip.jl',
      '    PL_unregister_atom(gd.atoms, w, ld)         # PL_unify_blob', '    # PL_unify_blob'),
    m('B1B-M4 unify_stream_ref keeps the reference (KILL the same: stream)', 'src/os/pl-file.jl',
      '    PL_unregister_atom(ld, a)                                    # PL_unify_blob', '    # PL_unify_blob'),
    m('B1B-M5 stream_pair/3 keeps the reference (KILL the same: the pair)', 'src/os/pl-file.jl',
      '    PL_unregister_atom(ld, blob)                        # PL_unify_blob', '    # PL_unify_blob'),
    m('B1B-M6 the stream of a read error keeps the reference (KILL the same: _stream_or_alias_term)', 'src/pl-read.jl',
      '    PL_unregister_atom(ld, a)                               # PL_unify_blob', '    # PL_unify_blob'),
    # S13B1B item 2: the locale
    m('B1B-L2 a locale blob is freed without its release (KILL released: a locale)', 'src/os/pl-locale.jl',
      '    "locale",\n    release_locale_ref,\n', '    "locale",\n    nothing,\n'),
    dict(id='B1B-L3 a stream takes no reference on its locale (KILL a stream counts a reference)', file='src/os/pl-stream.jl', targets=TL,
         old='        Threads.atomic_add!(new.references, 1) ', new='        nothing '),
    dict(id='B1B-L4 a stream keeps the reference of the locale it had (KILL a stream counts a reference)', file='src/os/pl-stream.jl', targets=TL,
         old='        Threads.atomic_sub!(old.references, 1) ', new='        nothing '),
    dict(id='B1B-L5 a closed stream keeps the reference on its locale (KILL a stream counts a reference)', file='src/os/pl-stream.jl', targets=TL,
         old='    old = Ssetlocale(s, nothing)                # if ( s->locale )', new='    old = nothing                # if ( s->locale )'),
    dict(id='B1B-L6 the locales with no object are counted (KILL a locale with no object behind it is not counted)', file='src/os/pl-stream.jl', targets=TL,
         old='    if new !== nothing && new.serial != 0\n', new='    if new !== nothing\n'),
]
