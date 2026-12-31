#!/usr/bin/env python3
# tools/mutants/S13SYMKEY.py - the keys of symbols in a database out of a package image (src/gd_template.jl `adopt_global_data`,
# the copies of a term and a definition). NOT RUN (edit-only).
I = "test/db/test_s13symkey_image.jl"
G = "test/db/test_gd_template.jl"
A = "test/core_lang/test_s13agm2.jl"
TARGETS = [I, G, A]
F = "src/gd_template.jl"


def m(i, file, old, new, targets=(I, G)):
    return dict(id=i, file=file, targets=list(targets), old=old, new=new)


MUTANTS = [
    m('S13SYMKEY-1 a copied text atom keeps its key (KILL plain_terms_right)', "src/default_term.jl",
      '        _reserved_sym_key(t.name)\n    else\n        _sym_key(t.name)\n    end\n    # dynamic calls',
      '        _reserved_sym_key(t.name)\n    else\n        t.key\n    end\n    # dynamic calls'),
    m('S13SYMKEY-2 a copied reserved symbol keeps its key (KILL plain_terms_right)', "src/default_term.jl",
      '    elseif t.reserved\n        _reserved_sym_key(t.name)\n    else\n        _sym_key(t.name)\n    end\n    # dynamic calls',
      '    elseif t.reserved\n        t.key\n    else\n        _sym_key(t.name)\n    end\n    # dynamic calls'),
    m('S13SYMKEY-3 a definition keeps the key of its name (KILL stale)', "src/pl-incl.jl",
      '    key = kind(name) === SYM ? sym_key(name) : d.functor_name\n    y = definition{T}(\n', '    key = d.functor_name\n    y = definition{T}(\n'),
    m('S13SYMKEY-18 the key of an idle record is asked of its placeholder (KILL on alt: sym_key has no method)', "src/pl-incl.jl",
      '    key = kind(name) === SYM ? sym_key(name) : d.functor_name\n', '    key = sym_key(name)\n',
      [A]),
    m('S13SYMKEY-4 a module keeps the key of its name (KILL stale)', F,
      '        m.name = sym_key(m.atom)\n', ''),
    m('S13SYMKEY-5 the procedures keep their keys (KILL procedures)', F,
      '        _rekey!(m.procedures, keys)\n', ''),
    m('S13SYMKEY-6 the exports keep their keys (KILL exports)', F,
      '        _rekey!(m.public_, keys)\n', ''),
    m('S13SYMKEY-7 the order of the exports keeps its keys (KILL exports)', F,
      '        _rekey!(m.public_order, keys)\n', ''),
    m('S13SYMKEY-8 the operators keep their keys (KILL operators)', F,
      '        _rekey!(m.operators, keys)\n', ''),
    m('S13SYMKEY-9 the module names keep their keys (KILL modules)', F,
      '    _rekey!(ms.names, keys)\n', ''),
    m('S13SYMKEY-10 the source files keep their keys (KILL files)', F,
      '    _rekey!(y.files_table, keys)\n', ''),
    m('S13SYMKEY-11 the thread names keep their keys (KILL thread)', F,
      '    _rekey!(ts.thread_table, keys)\n', ''),
    m('S13SYMKEY-12 the thread classes keep their keys (KILL class)', F,
      '    _rekey!(ts.debug_classes, keys)\n', ''),
    m('S13SYMKEY-13 the queues keep their keys (KILL queue)', F,
      '    qt === nothing || _rekey!(qt, keys)\n', ''),
    m('S13SYMKEY-14 the mutexes keep their keys (KILL mutex)', F,
      '    mt === nothing || _rekey!(mt, keys)\n', ''),
    m('S13SYMKEY-15 the operator bits are not set again (KILL operators)', F,
      '        foreach(k -> addOperatorName(y, k), Base.keys(m.operators))\n', '        nothing\n'),
    m('S13SYMKEY-16 the compiler names are copied (KILL stale)', F,
      '    functors_control=:names, subclause_names=:names,\n',
      '    functors_control=:deep, subclause_names=:deep,\n'),
    m('S13SYMKEY-17 no state is kept (KILL the kept state of test_gd_template.jl)',
      F, '        gd = adopt_global_data(template::PL_global_data{T})\n',
      '        return nothing\n        gd = adopt_global_data(template::PL_global_data{T})\n', [G]),
]
