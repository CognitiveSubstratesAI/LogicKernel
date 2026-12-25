# ORIGINAL: the mutant list S13ODBC1, S13ODBC3 and S13ODBC4 left open: NULL values, findall/2, the chain of connections and
# the encodings of packages/odbc/odbc.jl; no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the testset expected to kill it.
O = "test/library/test_s13odbct_wb.jl"
O3 = "test/library/test_s13odbc3.jl"
O5 = "test/library/test_s13odbc5.jl"
P = "test/library/test_s13plt_odbc.jl"
TARGETS = [O, O3, O5, P]
F = "packages/odbc/odbc.jl"


def m(id, old, new, file=F):
    return dict(id=id, file=file, old=old, new=new, targets=TARGETS)


MUTANTS = [
    m("S13ODBC4-1 any one-argument term is a functor (KILL 'the four representations')",
      "        if var_argument\n", "        if f !== nothing && f[2] == 1\n"),
    m("S13ODBC4-2 a null functor asks no arity (KILL 'the four representations')",
      "return f !== nothing && f[2] == 1 && PL_new_functor(ld, f[1], 1) == nd.functor",
      "return f !== nothing && PL_new_functor(ld, f[1], 1) == nd.functor"),
    m("S13ODBC4-3 the default null atom gets a definition (KILL 'the four representations')",
      "        sym_key(a) == sym_key(_odbc_null_atom(ld)) && return nothing # default specifier\n", ""),
    m("S13ODBC4-4 a variable of the row is any variable (KILL 'findall(Template, Row)')",
      "PL_compare(ld, info.tmp, var) == 0 && return i", "PL_compare(ld, info.tmp, var) != 0 && return i"),
    m("S13ODBC4-5 the column of a template is one off (KILL 'findall(Template, Row)')",
      "pl_put_column(ld, st, ctxt, column - 1, result)", "pl_put_column(ld, st, ctxt, 2 - column, result)"),
    m("S13ODBC4-6 the arguments of a compound all start at the first (KILL 'findall(Template, Row)')",
      "            next = r\n        end\n", "        end\n"),
    m("S13ODBC4-7 a persistent float is a copied reference (KILL 'findall(Template, Row)', persistent)",
      "push!(info.buf, UInt64(PL_FLOAT), reinterpret(UInt64, v))", "push!(info.buf, UInt64(PL_FLOAT), UInt64(1))"),
    m("S13ODBC4-8 a persistent string loses its last character (KILL 'findall(Template, Row)', persistent)",
      "                    len = length(s)\n", "                    len = length(s) - 1\n"),
    m("S13ODBC4-9 a bound column of the row is accepted (KILL 'a bound column')",
      "            odbc_type_error(ld, t, \"unbound\")\n            return nothing\n", ""),
    m("S13ODBC4-10 a persistent atom takes no reference (KILL 'gives its atoms back')",
      "        odbc_ison(info, CTX_PERSISTENT) && PL_register_atom(ld, val)\n", ""),
    m("S13ODBC4-11 the atoms go back with the first reference (KILL 'gives its atoms back')",
      "        if in.references == 0 && odbc_ison(in, CTX_PERSISTENT)\n", "        if odbc_ison(in, CTX_PERSISTENT)\n"),
    m("S13ODBC4-12 an integer argument is skipped as nothing when atoms go back (KILL 'gives its atoms back')",
      "    elseif op == ROW_ARG || op == PL_INTEGER || op == PL_TERM       # 1-based column\n        return PC + 1\n",
      "    elseif op == ROW_ARG || op == PL_INTEGER || op == PL_TERM       # 1-based column\n        return PC\n"),
    m("S13ODBC4-13 an alias may be taken twice (KILL 'odbc connections')",
      "    alias !== nothing && find_connection(st, alias) !== nothing && return nothing\n", ""),
    m("S13ODBC4-14 the data source is looked up among the aliases (KILL 'odbc connections')",
      "        d !== nothing && sym_key(d) == sym_key(dsn) && break\n", "        d !== nothing && sym_key(d) == sym_key(dsn) && c.alias !== nothing && break\n"),
    m("S13ODBC4-15 the last connection of the chain stays in it (KILL 'odbc connections')",
      "                c2.next = c.next\n", ""),
    m("S13ODBC4-16 the handle of a freed connection still finds it (KILL 'odbc connections')",
      "    delete!(st.by_id, c.id)\n    unlock(st.mutex)\n", "    unlock(st.mutex)\n"),
    m("S13ODBC4-17 the name unicode is utf8 (KILL 'odbc encodings')",
      "    (:unicode, ENC_SQLWCHAR)\n", "    (:unicode, ENC_UTF8)\n"),
    m("S13ODBC4-18 locale text is taken as UTF-8 (KILL 'odbc encodings')",
      "    enc == ENC_ANSI && return Int(REP_MB)\n", "    enc == ENC_ANSI && return Int(REP_UTF8)\n"),
    m("S13ODBC4-19 the rows of findall/2 stay one short of the list's end (KILL 'findall(Template, Row)')",
      "                return PL_unify_nil(ld, tail) ? FTRUE : FFALSE\n", "                return FTRUE\n", "packages/odbc/odbc_exec.jl"),
]
