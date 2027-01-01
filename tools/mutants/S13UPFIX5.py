"""Mutants of S13UPFIX5 (more of upstream's fixes after V11.1.2 adopted on the 11.1.0 line)."""

UF = "test/core_lang/test_s13upfix.jl"
TARGETS = [UF]

MUTANTS = [
    dict(id="S13UPFIX5-M1 the library index does not mark the module that reexports (KILL: xref_public_list_reexport)",
         file="vendor/swipl-devel/library/INDEX.pl", targets=[UF],
         old="index(:(reexport,true), pio, pio).\n",
         new=""),
    dict(id="S13UPFIX5-M2 listing/2 gives comment/1 an atom for an answer subsumption table (KILL: listing_answer_subsumption)",
         file="vendor/swipl-devel/library/listing.pl", targets=[UF],
         old="comment(['% tabled using answer subsumption~n']),\n",
         new="comment('[% tabled using answer subsumption~n]'),\n"),
    dict(id="S13UPFIX5-M3 listing/2 gives comment/1 an atom for a decompiled clause (KILL: listing_decompiled_*)",
         file="vendor/swipl-devel/library/listing.pl", targets=[UF],
         old="comment(['% From database (decompiled)~n']),\n",
         new="comment('[% From database (decompiled)~n]'),\n"),
]
