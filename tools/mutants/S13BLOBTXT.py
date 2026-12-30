# tools/mutants/S13BLOBTXT.py - the mutation battery of S13BLOBTXT (an argument that is a blob or has no text the C can read).
# Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
OWN = "test/core_lang/test_s13blobtxt_swipl.jl"
THR = "src/pl-thread.jl"
THR_T = [OWN, "test/core_lang/test_thr_a3_class_a_swipl.jl", "test/core_lang/test_thr_rest1_class_a_swipl.jl",
         "test/core_lang/test_s13engr_wb.jl", "test/core_lang/test_s13resatom3_swipl.jl"]
FLG = "src/os/pl-prologflag.jl"
FLG_T = [OWN, "test/core_lang/test_prolog_flag_swipl.jl"]
RD = "src/pl-read.jl"
WR = "src/pl-write.jl"
FILE = "src/os/pl-file.jl"
TARGETS = [*THR_T, *FLG_T[1:]]


def m(name, file, targets, old, new, **more):
    return dict(id=name, file=file, targets=targets, old=old, new=new, **more)


MUTANTS = [
    m("S13BLOBTXT-1 thread_property/2: the class is made again from its name (KILL row 4)", THR, THR_T,
      "PL_unify_atom(ld, prop, info.class::T)", "PL_unify_atom(ld, prop, mk_sym(T, sym_name(info.class::T)))"),
    m("S13BLOBTXT-2 $debug_thread_class/4: every thread with a class matches (KILL row 7)", THR, THR_T,
      "info.class !== nothing && sym_key(info.class::T) == sym_key(class) && ", "info.class !== nothing && "),
    m("S13BLOBTXT-3 the OS name of a thread is asked for an alias without a text (KILL the alias row)", THR, [OWN, THR_T[1]],
      "    isTextAtom(alias) || return false                   # get_atom_text(alias, &text) fails: no blob, not `[]`\n", ""),
    m("S13BLOBTXT-4 syntax_errors(Blob) reads the text (KILL the read_term row)", RD, [OWN],
      "(rd.on_error = _sym_of_text(_atom_name(vals[10]::T)))", "(rd.on_error = _sym_of_text(sym_text(vals[10]::T)))"),
    m("S13BLOBTXT-5 $is_named_var(Blob) is false (KILL its row)", RD, [OWN],
      "    is_blob(name) && return FTRUE  ", "    is_blob(name) && return FFALSE  "),
    m("S13BLOBTXT-6 $code_class(_, Blob) reads the text (KILL its row)", RD, [OWN],
      "    c = _atom_name(class) ", "    c = sym_text(class) "),
    m("S13BLOBTXT-7 a stream does not keep a blob as its file name (KILL the file_name row)", FILE, [OWN],
      "if name !== nothing && !_sym_is(name, Symbol(\"\"))", "if name !== nothing && !is_blob(name) && !_sym_is(name, Symbol(\"\"))"),
    m("S13BLOBTXT-8 the empty name is kept as a file name (KILL the file_name('') row)", FILE, [OWN],
      "if name !== nothing && !_sym_is(name, Symbol(\"\"))", "if name !== nothing"),
    m("S13BLOBTXT-9 a format atom without a text is read (KILL R1's own rows)", WR, [OWN],
      "(isTextAtom(a) ? sym_text(a) : \"\")::String", "sym_text(a)::String"),
    m("S13BLOBTXT-10 spacing(Blob) reads the text (KILL its row)", WR, [OWN],
      "_sym_of_text(_atom_name(vals[22]::T))", "_sym_of_text(sym_text(vals[22]::T))"),
    m("S13BLOBTXT-11 the value of a flag named by a blob reads the text (KILL the flag rows)", FLG, FLG_T,
      'function find_special_flag(k::T)::Union{Nothing, flag_special} where {T}\n    name = _atom_name(k)\n', 'function find_special_flag(k::T)::Union{Nothing, flag_special} where {T}\n    name = sym_text(k)\n'),
]
