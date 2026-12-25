#!/usr/bin/env python3
# tools/mutants/S13FLIREST.py - PL_query(PL_QUERY_ARGV) and PL_version_info's two signatures (pl-fli.c, pl-ext.c,
# mkvmi.c). NOT RUN (edit-only).
W = "test/core_lang/test_s13flirest_wb.jl"
P = "test/core_lang/test_fli_api1_cells.jl"
F7 = "test/core_lang/test_fli7_wb.jl"
TARGETS = [W, P, F7]
F = "src/pl-fli.jl"
E = "src/pl-ext.jl"
V = "src/pl-vmi.jl"


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('S13FLIREST-1 PL_QUERY_ARGV answers a copy', F,
      'return gd.cmdline.appl_argv                         #',
      'return copy(gd.cmdline.appl_argv)                   #', [W, P]),
    m('S13FLIREST-2 PL_VERSION_VM answers the built-in signature', F,
      'return vm_signature()             #', 'return _foreign_signature()       #'),
    m('S13FLIREST-3 PL_VERSION_BUILT_IN answers 0', F,
      'return _foreign_signature() # return GD', 'return UInt32(0) # return GD'),
    m('S13FLIREST-4 the signature is the last entry, not the XOR', E,
      'sig ⊻= predicate_signature(', 'sig = predicate_signature(', [W]),
    m('S13FLIREST-5 a $ predicate gets TRACE_ME in the signature', E,
      "defflags = startswith(name, '\\$') ? UInt64(0) : TRACE_ME   # userpred ? TRACE_ME : 0\n        sig",
      "defflags = TRACE_ME\n        sig", [W]),
    m('S13FLIREST-6 foreigns is left out of the signature', E,
      'sig = _sign_builtins(UInt32(0), _extension_sigs(foreigns))', 'sig = UInt32(0)', [W]),
    m('S13FLIREST-7 only the first REG_PLIST table is signed', E,
      'return _sign_builtins(sig, collect(_PRED_TABLE_SIGS))',
      'return _sign_builtins(sig, _extension_sigs(first(_PRED_TABLES)))', [W]),
    m('S13FLIREST-8 the VM signature has another seed', V,
      'length(text), 0x12345678)', 'length(text), 0x1a3be34a)', [W]),
    m('S13FLIREST-9 the operand count is not in the VM text', V,
      "print(syn, info.name, '&', info.arguments, '&')", "print(syn, info.name, '&')", [W]),
    m('S13FLIREST-10 the padding kinds are in the VM text', V,
      "for a in info.argtype if a != 0x00), ',')", "for a in info.argtype), ',')", [W]),
]
