# tools/mutants/S13RDFMON.py — the mutation battery of the raising rdf monitor paths of packages/semweb.
# Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
WM = "test/library/test_s13rdfmon_wb.jl"
W34 = "test/library/test_s13rdf34_wb.jl"
P34 = "test/library/test_s13rdf34_swipl.jl"
TARGETS = [WM, W34, P34]
Q = "packages/semweb/query.jl"
A = "packages/semweb/rdf_db_args.jl"
I = "packages/semweb/rdf_db_info.jl"

# the broadcasts whose failure leaves the query or transaction open, as in C: each mutant closes it
_RET = "                    rdf_broadcast(ld, db, EV_RETRACT, t, nothing) || return false"
_ADD = "                    rdf_broadcast(ld, db, id, t, nothing) || return false"
_UPD = "rdf_broadcast(ld, db, EV_UPDATE, to, tn) || return false"
_RST = "    rdf_broadcast(ld, db, EV_RESET, nothing, nothing) || return FFALSE\n"
_CLOSE = " || (close_transaction(ld, db, q); return false)"


def _closed(old):
    return old.replace(" || return false", _CLOSE)


MUTANTS = [
    dict(id="RDFMON-1 a commit closes its query after a raising assert monitor", file=Q, targets=TARGETS,
         old=_ADD, new=_closed(_ADD)),
    dict(id="RDFMON-2 a failed begin event discards the transaction", file=A, targets=TARGETS,
         old="""!put_begin_end(ld, be, "end", depth)
                    return FFALSE
""",
         new="""!put_begin_end(ld, be, "end", depth)
                    discard_transaction(ld, db, q)
                    return FFALSE
"""),
    dict(id="RDFMON-3 a failed reset event closes the query", file=I, targets=TARGETS,
         old=_RST, new=_RST.replace("return FFALSE", "(close_query(ld, db, q); return FFALSE)")),
    dict(id="RDFMON-4 a commit closes its query after a raising retract monitor", file=Q, targets=TARGETS,
         old=_RET, new=_closed(_RET)),
    dict(id="RDFMON-5 a commit closes its query after a raising update monitor", file=Q, targets=TARGETS,
         old=_UPD, new=_closed(_UPD)),
    dict(id="RDFMON-6 a failed reset event clears `resetting`", file=I, targets=TARGETS,
         old=_RST, new=_RST.replace("return FFALSE", "(db.resetting = false; return FFALSE)")),
]
