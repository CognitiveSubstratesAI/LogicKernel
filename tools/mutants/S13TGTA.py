# ORIGINAL: the mutant list of S13TGTA, the changes of pl-btree.c and pl-index.c from V10.1.21 to af9e2e7e (11.1.0); the list itself is the
# kernel's own. tools/mutants/S13TGTA.py: each id names the testset that kills it. NOTHING was run when this list was written.
BTREE = ["test/core_lang/test_sync1110_btree.jl", "test/core_lang/test_g1gc_safe_points.jl"]
TARGETS = [*BTREE]
B = 'src/pl-btree.jl'


def m(id, old, new, file=B, targets=BTREE):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('TGA-B1 the heavy side is the other one (KILL bt1)', 'side == AVL_LEFT ? _AVL_SMALLER : _AVL_LARGER',
      'side == AVL_LEFT ? _AVL_LARGER : _AVL_SMALLER'),
    m('TGA-B2 the flag occurs_check is not asked for (KILL bt3)',
      '    ld.prolog_flag_occurs_check == OCCURS_CHECK_FALSE || return FFALSE\n', ''),
    m('TGA-B3 the path may be one node longer (KILL bt4)', 'length(path) == AVL_MAX_DEPTH', 'length(path) > AVL_MAX_DEPTH'),
    m('TGA-B4 a smaller key goes right (KILL bt1)', 'dir = d < 0 ? AVL_LEFT : AVL_RIGHT', 'dir = d < 0 ? AVL_RIGHT : AVL_LEFT'),
    m('TGA-B5 the cells stay taken after a refusal (KILL bt2)',
      '                    ld.gTop = g0\n                    return FFALSE\n', '                    return FFALSE\n'),
    m('TGA-B6 a balance that is none is kept (KILL bt2, nobal)',
      '                ld.gTop = g0\n                return FFALSE\n            end\n        end\n',
      '                changed = false\n            end\n        end\n'),
    m('TGA-B7 the double rotation takes the balance of n from the wrong side (KILL bt1)',
      'b1 == AVL_HEAVY(dir) ? AVL_HEAVY(other) : _AVL_MINUS', 'b1 == AVL_HEAVY(other) ? AVL_HEAVY(other) : _AVL_MINUS'),
    m('TGA-B8 the double rotation takes the balance of cur from the wrong side (KILL bt1)',
      'b1 == AVL_HEAVY(other) ? AVL_HEAVY(dir) : _AVL_MINUS', 'b1 == AVL_HEAVY(dir) ? AVL_HEAVY(dir) : _AVL_MINUS'),
    m('TGA-B9 a bound output is not unified (KILL bt5)', '        return PL_unify(ld, A4, tmp) ? FTRUE : FFALSE\n',
      '        return FTRUE\n'),
    m('TGA-B10 the old key is replaced as well (KILL bt5: the value goes to the key of a new node)', '    vcell = cur + AVL_VALUE\n',
      '    vcell = cur + AVL_KEY\n'),
    m('TGA-B11 no room is made when a collection is forced (KILL g54)', 'fits && !(gc && ld.gc_force) && break', 'fits && break'),
    m('TGA-B12 a variable of an old node is copied, not referred to (KILL bt5)',
      'needsRef(w) ? makeRefG(from + i) : w', 'w'),
    m('TGA-G1 the empty tree is a type error (KILL bt6)',
      'if kt == DU_WORD && wt == _AVL_T', 'if false'),
    m('TGA-G2 a term of four arguments is a tree (KILL bt6)', 'arityFunctor(ld.functors, fd) < AVL_RIGHT', 'arityFunctor(ld.functors, fd) < AVL_LEFT'),
    m('TGA-G3 a node of another functor is walked into (KILL bt6)', '        ld.gstack[f] == fd || return FFALSE ', '        true || return FFALSE '),
    m('TGA-G4 small integers are compared the other way round (KILL bt1)', 'cmp(valInt(wk), valInt(wa))', 'cmp(valInt(wa), valInt(wk))'),
    m('TGA-G5 the key is unified, not the value (KILL bt1)', 'unify_ptrs_cells(ld, f + AVL_VALUE,', 'unify_ptrs_cells(ld, f + AVL_KEY,'),
]
