# ORIGINAL: S13AGCR5's mutant list — the atom references of pl-thread.c's holders: aliasThread, unalias_thread, free_thread_info,
# copy_local_data, the thread class, thread_create, thread_detach, engine_create, the message queues.
# tools/mutants/S13AGCR5.py — run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as ATOMGAP1.py).
# Verdicts: the battery has not run.
TH = 'src/pl-thread.jl'
TARGETS = ['test/core_lang/test_s13agcr5_swipl.jl', 'test/core_lang/test_s02_eng_swipl.jl',
           'test/core_lang/test_thr_a3_class_a_swipl.jl', 'test/core_lang/test_thr_t2_class_a_swipl.jl',
           'test/core_lang/test_thr_b1_swipl.jl', 'test/core_lang/test_thr_rest1_class_a_swipl.jl']
def M(id, old, new):
    return dict(id='S13AGCR5-' + id, file=TH, old=old, new=new)
MUTANTS = [
    M('A1 aliasThread: the name not counted',
      '    _registered_atom_word!(gd.atoms, gd.atom_symbols, name, ld) # PL_register_atom(name)\n', ''),
    M('A2 aliasThread: the symbol not counted',
      '                ts.thread_table[sym_key(name)] = blob_handle(th.symbol::T)  # addNewHTable(', '                PL_unregister_atom(gd.atoms, info.symbol)\n                ts.thread_table[sym_key(name)] = blob_handle(th.symbol::T)  # addNewHTable('),
    M('U3 unalias_thread: the name kept',
      '            PL_unregister_atom(gd.atoms, w)                         # PL_unregister_atom(name)\n', ''),
    M('U4 unalias_thread: the symbol kept',
      '            PL_unregister_atom(gd.atoms, symbol)\n        end\n    end\n', '        end\n    end\n'),
    M('F1 free_thread_info: a detached symbol kept',
      '        PL_unregister_atom(gd.atoms, symbol)        # see create_thread_handle()\n', '        nothing\n'),
    M('F2 free_thread_info: the class kept',
      '        _unregister_class!(gd, info.class::T)  # PL_unregister_atom(info->class)\n', ''),
    M('C1 copy_local_data: prompt.current not counted',
      '    PL_register_atom(caller, ldold.prompt_current)  # PL_register_atom(ldold->prompt.current): not through `ldold`, which may run (S13POOLLINT)\n', ''),
    M('C2 copy_local_data: prompt.first not counted',
      '        PL_register_atom(caller, ldnew.prompt_first::T) # PL_register_atom(ldnew->prompt.first)\n', '        nothing\n'),
    M('S1 set_thread_class: the old class kept',
      '        old === nothing || _unregister_class!(gd, old)          # PL_unregister_atom(old)\n', ''),
    M('S2 set_thread_class: the new class not counted',
      '        class === nothing || _register_class!(gd, class)        # PL_register_atom(class)\n', ''),
    M('T1 thread_create: the class not counted',
      '    _register_class!(gd, info.class::T)                 # PL_register_atom(info->class)\n', ''),
    M('T2 thread_create: the creator keeps its reference',
      '    PL_unregister_atom(gd.atoms, blob_handle(th.symbol::T), ld)     # see create_thread_handle() (SYNC: 10.1.21)\n', '    nothing\n'),
    M('D1 thread_detach: no reference',
      '                registerAtomIfLive(gd.atoms, info.symbol, ld)\n', '                nothing\n'),
    M('E1 engine_create: the creator keeps its reference',
      '    PL_unregister_atom(gd.atoms, info.symbol, ld)       # PL_unregister_atom(th->symbol)\n\n    pred', '\n    pred'),
    M('Q1 message_queue_create: an anonymous queue keeps a reference',
      '            PL_unregister_atom(gd.atoms, blob_handle(q.id::T), ld)  # reclaim on GC\n', '            nothing\n'),
    M('Q2 message_queue_create: a named queue not counted',
      '            _registered_atom_word!(gd.atoms, gd.atom_symbols, q.id::T, ld)  # protect against reclaim\n', '            nothing\n'),
    M('Q3 message_queue_destroy: the name kept',
      '        PL_unregister_atom(gd.atoms, w, ld)             # PL_unregister_atom(q->id)\n', '        nothing\n'),
]
