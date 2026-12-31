#!/usr/bin/env python3
# tools/mutants/S13RES.py - time and memory beside swipl: the built-in constants by id fold at compile time. NOT RUN (edit-only).
T = "test/core_lang/test_s13res_builtin_const.jl"
TARGETS = [T]


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('S13RES-1 the built-in atom is searched at each call', "src/pl-atom.jl",
      'Base.@assume_effects :foldable function builtin_atom(', 'function builtin_atom('),
    m('S13RES-2 the built-in functor is searched at each call', "src/pl-funct.jl",
      'Base.@assume_effects :foldable function builtin_functor(', 'function builtin_functor('),
]
