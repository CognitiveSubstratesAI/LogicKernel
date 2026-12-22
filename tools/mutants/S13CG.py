# ORIGINAL: S13CG's mutant list: no swipl-devel counterpart.
# tools/mutants/S13CG.py: the `write` and `save` slots of the clause, record, undo and closure blobs and the writer's call of
# them. Format: tools/mutate_drive.py's. Verdicts: written by the battery, not yet run.
TARGETS = ["test/core_lang/test_blobhooks_leftrows17.jl"]
D = "src/pl-dbref.jl"
U = "src/pl-undo.jl"
W = "src/pl-wrap.jl"
R = "src/pl-write.jl"
def _blob(flags, name, rel="nothing", cmp="nothing", write="nothing", acq="nothing",
          save="nothing", load="nothing"):
    """The constructor text of one blob type, one slot per line, as src has it."""
    slots = [flags, '"%s"' % name, rel, cmp, write, acq, save, load]
    return "PL_blob_t(\n" + ",\n".join("    " + s for s in slots) + "\n)\n"


def _clause(**kw):
    a = dict(write="write_clause_ref", acq="acquire_clause_blob",
             save="save_clause_ref", load="load_clause_ref")
    a.update(kw)
    return _blob("PL_BLOB_UNIQUE", "clause", **a)


def _record(**kw):
    a = dict(write="write_record_ref", acq="acquire_record")
    a.update(kw)
    return _blob("PL_BLOB_UNIQUE", "record", **a)


def _undo(**kw):
    a = dict(write="write_undo_ref", acq="acquire_undo_blob",
             save="save_undo_ref", load="load_undo_ref")
    a.update(kw)
    return _blob("PL_BLOB_UNIQUE", "undo", **a)


def _closure(**kw):
    a = dict(write="write_closure", acq="acquire_closure",
             save="save_closure", load="load_closure")
    a.update(kw)
    return _blob("PL_BLOB_UNIQUE", "closure", **a)


def _stream(**kw):
    a = dict(rel="release_stream_ref", write="write_stream_ref", acq="acquire_stream_ref",
             save="save_stream_ref", load="load_stream_ref")
    a.update(kw)
    return _blob("PL_BLOB_UNIQUE", "stream", **a)


def _thread(**kw):
    a = dict(write="write_thread_handle", save="save_thread", load="load_thread")
    a.update(kw)
    return _blob("PL_BLOB_UNIQUE", "thread", **a)


MUTANTS = [
    dict(id="S13CG-1 clause_blob installs no write slot (KILL the slots testset)", file=D, targets=TARGETS,
         old=_clause(),
         new=_clause(write="nothing")),
    dict(id="S13CG-2 record_blob installs no write slot (KILL the slots testset)", file=D, targets=TARGETS,
         old=_record(),
         new=_record(write="nothing")),
    dict(id="S13CG-3 undo_blob installs no save slot (KILL the slots testset)", file=U, targets=TARGETS,
         old=_undo(),
         new=_undo(save="nothing")),
    dict(id="S13CG-4 closure_blob installs no save slot (KILL the slots testset)", file=W, targets=TARGETS,
         old=_closure(),
         new=_closure(save="nothing")),
    dict(id="S13CG-5 writeAtom does not call the clause blob's write slot (KILL the writeAtom row of the slots testset)", file=R, targets=TARGETS,
         old="        if hook isa typeof(write_clause_ref)\n",
         new="        if false\n"),
    # S13CM: the other blob types' slots
    dict(id='S13CM-1 the load slot load_clause_ref is not installed (KILL the slots testset)', file='src/pl-dbref.jl', targets=TARGETS,
         old=_clause(),
         new=_clause(load="nothing")),
    dict(id='S13CM-2 the load slot load_undo_ref is not installed (KILL the slots testset)', file='src/pl-undo.jl', targets=TARGETS,
         old=_undo(),
         new=_undo(load="nothing")),
    dict(id='S13CM-3 the load slot load_closure is not installed (KILL the slots testset)', file='src/pl-wrap.jl', targets=TARGETS,
         old=_closure(),
         new=_closure(load="nothing")),
    dict(id='S13CM-4 the slot of write_stream_ref is not installed (KILL the slots testset)', file='src/os/pl-file.jl', targets=TARGETS,
         old=_stream(),
         new=_stream(write="nothing")),
    dict(id='S13CM-5 the slot of save_stream_ref is not installed (KILL the slots testset)', file='src/os/pl-file.jl', targets=TARGETS,
         old=_stream(),
         new=_stream(save="nothing")),
    dict(id='S13CM-6 the slot of load_stream_ref is not installed (KILL the slots testset)', file='src/os/pl-file.jl', targets=TARGETS,
         old=_stream(),
         new=_stream(load="nothing")),
    dict(id='S13CM-7 the slot of write_message_queue_ref is not installed (KILL the slots testset)', file='src/pl-thread.jl', targets=TARGETS,
         old='    write_message_queue_ref,\n',
         new='    nothing,\n'),
    dict(id='S13CM-8 the slot of save_message_queue is not installed (KILL the slots testset)', file='src/pl-thread.jl', targets=TARGETS,
         old='    save_message_queue,\n',
         new='    nothing,\n'),
    dict(id='S13CM-9 the slot of load_message_queue is not installed (KILL the slots testset)', file='src/pl-thread.jl', targets=TARGETS,
         old="    load_message_queue\n)",
         new="    nothing\n)"),
    dict(id='S13CM-10 the slot of write_thread_handle is not installed (KILL the slots testset)', file='src/pl-thread.jl', targets=TARGETS,
         old=_thread(),
         new=_thread(write="nothing")),
    dict(id='S13CM-11 the slot of save_thread is not installed (KILL the slots testset)', file='src/pl-thread.jl', targets=TARGETS,
         old=_thread(),
         new=_thread(save="nothing")),
    dict(id='S13CM-12 the slot of load_thread is not installed (KILL the slots testset)', file='src/pl-thread.jl', targets=TARGETS,
         old=_thread(),
         new=_thread(load="nothing")),
    dict(id='S13CM-13 the slot of write_trie_ref is not installed (KILL the slots testset)', file='src/pl-trie.jl', targets=TARGETS,
         old='PL_BLOB_NOCOPY, "trie", nothing, nothing, write_trie_ref, nothing, save_trie, load_trie',
         new='PL_BLOB_NOCOPY, "trie", nothing, nothing, nothing, nothing, save_trie, load_trie'),
    dict(id='S13CM-14 the slot of save_trie is not installed (KILL the slots testset)', file='src/pl-trie.jl', targets=TARGETS,
         old='PL_BLOB_NOCOPY, "trie", nothing, nothing, write_trie_ref, nothing, save_trie, load_trie',
         new='PL_BLOB_NOCOPY, "trie", nothing, nothing, write_trie_ref, nothing, nothing, load_trie'),
    dict(id='S13CM-15 the slot of load_trie is not installed (KILL the slots testset)', file='src/pl-trie.jl', targets=TARGETS,
         old='PL_BLOB_NOCOPY, "trie", nothing, nothing, write_trie_ref, nothing, save_trie, load_trie',
         new='PL_BLOB_NOCOPY, "trie", nothing, nothing, write_trie_ref, nothing, save_trie, nothing'),
    dict(id='S13CM-16 the load slot load_zipper is not installed (KILL the slots testset)', file='src/pl-zip.jl', targets=TARGETS,
         old=_blob("PL_BLOB_NOCOPY", "zipper", acq="acquire_zipper", save="save_zipper", load="load_zipper"),
         new=_blob("PL_BLOB_NOCOPY", "zipper", acq="acquire_zipper", save="save_zipper", load="nothing")),
    dict(id='S13CM-17 writeAtom does not call write_stream_ref (KILL the slots testset)', file='src/pl-write.jl', targets=TARGETS,
         old='        if hook isa typeof(write_stream_ref)\n',
         new='        if false\n'),
    dict(id='S13CM-18 writeAtom does not call write_thread_handle (KILL the slots testset)', file='src/pl-write.jl', targets=TARGETS,
         old='        if hook isa typeof(write_thread_handle)\n',
         new='        if false\n'),
    dict(id='S13CM-19 writeAtom does not call write_message_queue_ref (KILL the slots testset)', file='src/pl-write.jl', targets=TARGETS,
         old='        if hook isa typeof(write_message_queue_ref)\n',
         new='        if false\n'),
    dict(id='S13CM-20 writeAtom does not call write_trie_ref (KILL the slots testset)', file='src/pl-write.jl', targets=TARGETS,
         old='        if hook isa typeof(write_trie_ref)\n',
         new='        if false\n'),
    dict(id='S13CM-21 writeAtom does not call write_record_ref (KILL the slots testset)', file='src/pl-write.jl', targets=TARGETS,
         old='        if hook isa typeof(write_record_ref)\n',
         new='        if false\n'),
    dict(id='S13CM-22 the clause load hook makes another atom (KILL the slots testset)', file='src/pl-dbref.jl', targets=TARGETS,
         old='codeunits("<saved-clause-ref>")',
         new='codeunits("<saved-clause-refx>")'),
    dict(id='S13CM-23 the undo load hook makes another atom (KILL the slots testset)', file='src/pl-undo.jl', targets=TARGETS,
         old='codeunits("<saved-undo-ref>")',
         new='codeunits("<saved-undo-refx>")'),
    dict(id='S13CM-24 the closure load hook makes another atom (KILL the slots testset)', file='src/pl-wrap.jl', targets=TARGETS,
         old='codeunits("<saved-closure>")',
         new='codeunits("<saved-closurex>")'),
    dict(id='S13CM-25 the stream load hook makes another atom (KILL the slots testset)', file='src/os/pl-file.jl', targets=TARGETS,
         old='codeunits("<saved-stream-ref>")',
         new='codeunits("<saved-stream-refx>")'),
    dict(id='S13CM-26 the thread load hook makes another atom (KILL the slots testset)', file='src/pl-thread.jl', targets=TARGETS,
         old='codeunits("<saved-thread-handle>")',
         new='codeunits("<saved-thread-handlex>")'),
    dict(id='S13CM-27 the message_queue load hook makes another atom (KILL the slots testset)', file='src/pl-thread.jl', targets=TARGETS,
         old='codeunits("<saved-message-queue-ref>")',
         new='codeunits("<saved-message-queue-refx>")'),
    dict(id='S13CM-28 the trie load hook makes another atom (KILL the slots testset)', file='src/pl-trie.jl', targets=TARGETS,
         old='codeunits("<saved-trie-ref>")',
         new='codeunits("<saved-trie-refx>")'),
]
