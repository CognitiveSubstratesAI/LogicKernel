# ORIGINAL: (S13UPFIX8D) how the white-box rows of pl-qlf.c read the `qlf_format_error` a reader raised (abf0a5006).

"The message of the `error(qlf_format_error(_, Message), _)` pending in `ld`, which is cleared; `nothing` if none."
function qlf_error_text(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    formal, msg = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    LK._PL_get_arg(ld, 1, ex, formal)
    name, arity = LK.PL_get_name_arity(ld, formal)
    String(LK.sym_text(name)) == "qlf_format_error" && arity == 2 || error("another error")
    LK._PL_get_arg(ld, 2, formal, msg)
    text = String(LK.sym_text(LK.PL_get_atom(ld, msg)))
    LK.PL_clear_exception(ld)
    return text
end
