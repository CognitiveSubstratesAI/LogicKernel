# Mutants of the pointer integer (swipl-devel 0bf03c7fb): each makes it a plain integer somewhere upstream keeps it apart.
T = "test/core_lang/test_pointer_integer.jl"
U = "test/core_lang/test_s13up_core.jl"          # upstream's tests/core_lang/test_ptrint.pl among its files
TARGETS = [T, U]


def m(id, file, old, new):
    return dict(id=id, file=file, old=old, new=new, targets=[T, U])


MUTANTS = [
    m("S13PTRINT-1 the term order has no tie-break", "src/default_term.jl",
      "return c != CMP_EQUAL ? c : _sign(cmp(a.pointer, b.pointer))", "return c"),
    m("S13PTRINT-2 the word order puts the pointer first", "src/pl-prims.jl",
      "return isPtrInt(w1) ? CMP_GREATER : CMP_LESS", "return isPtrInt(w1) ? CMP_LESS : CMP_GREATER"),
    m("S13PTRINT-3 a pointer term is written as a plain integer", "src/pl-inline.jl",
      "PLMINTAGGEDINT <= a <= PLMAXTAGGEDINT && return consPtrInt(a)",
      "PLMINTAGGEDINT <= a <= PLMAXTAGGEDINT && return consInt(a)"),
    m("S13PTRINT-4 a pointer word reads back as a plain integer", "src/pl-inline.jl",
      "isPtrInt(w) && return mk_pointer(T, valInt(w))", "isPtrInt(w) && return mk_gnd(T, valInt(w))"),
    m("S13PTRINT-5 PL_get_pointer takes a plain integer", "src/pl-fli.jl",
      "isPtrInt(w) && return Int(valInt(w))                    # if",
      "isTaggedIntW(w) && return Int(valInt(w))                # if"),
    m("S13PTRINT-6 PL_unify_pointer makes a plain integer", "src/pl-fli.jl",
      "pw = consPtrInt(ptr)", "pw = consInt(ptr)"),
    m("S13PTRINT-7 the compiler emits H_SMALLINT and B_SMALLINT", "src/pl-comp.jl",
      "is_pointer_integer(t) && return body ? B_PTRINT : H_PTRINT", "false && return body ? B_PTRINT : H_PTRINT"),
    m("S13PTRINT-8 argKey does not key H_PTRINT", "src/pl-comp.jl",
      "elseif c == H_SMALLINT || c == H_PTRINT              # the operand's", "elseif c == H_SMALLINT # the operand's"),
    m("S13PTRINT-9 a record holds a plain integer", "src/pl-rec.jl",
      "isPtrInt(w) && !info.external ? PL_TYPE_PTRINT : PL_TYPE_TAGGED_INTEGER", "PL_TYPE_TAGGED_INTEGER"),
    m("S13PTRINT-10 an external record keeps the pointer", "src/pl-rec.jl",
      "isPtrInt(w) && !info.external ? PL_TYPE_PTRINT", "isPtrInt(w) ? PL_TYPE_PTRINT"),
    m("S13PTRINT-11 a compiled trie emits T_SMALLINT (KILL `the instructions of a compiled trie`)", "src/pl-trie.jl",
      "isPtrInt(w) && return add_vmi_d!(st, T_PTRINT, code(w))", "false && return add_vmi_d!(st, T_PTRINT, code(w))"),
]
