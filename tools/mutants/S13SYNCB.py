# ORIGINAL: S13SYNCB's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SYNCB.py — boot/, library/ and packages' Prolog text of 10.1.21: each mutant takes one changed clause back, or
# breaks it (a mutant of a vendored file is restored by the driver: no vendored file is edited by hand). test_vendored_swipl.jl
# also kills the vendor/ ones; it is left out of TARGETS because it is red until tools/SWIPL_VERSION names V10.1.21.
# Format: tools/mutate_drive.py's. Not yet run.
_SY = "test/library/test_s13syncb_swipl.jl"
_UU = "test/library/test_s13cuuid_swipl.jl"
_HT = "test/library/test_s13httpl_swipl.jl"
TARGETS = [_SY, _UU, _HT]

_M = "vendor/swipl-devel/boot/messages.pl"
MUTANTS = [
    dict(id="S13SYNCB-1 ~W is not seen as a directive that calls goals (KILL t02)",
         file=_M, targets=[_SY],
         old="( C == 0'@ ; C == 0'W )",
         new="( C == 0'@ )"),
    dict(id="S13SYNCB-2 the star argument of a directive is not skipped (KILL t10)",
         file=_M, targets=[_SY],
         old="fmt_skip_argument([0'*|T0], T) :-",
         new="fmt_skip_argument([0'+|T0], T) :-"),
    dict(id="S13SYNCB-3 an unhandled exception is translated as a message of the program (KILL t03, t05, t10, t11, t13)",
         file=_M, targets=[_SY],
         old="    [ 'Unhandled exception: ' ],\n    (   translate_exception(E)",
         new="    [ 'Unhandled exception: ' ],\n    (   translate_message(E)"),
    dict(id="S13SYNCB-4 EPL 1.0 is a permissive license (KILL t22)",
         file="vendor/swipl-devel/boot/license.pl", targets=[_SY],
         old="license(epl, copyleft,",
         new="license(epl, permissive,"),
    dict(id="S13SYNCB-5 a library module keeps the dialect of the application (KILL t26)",
         file="vendor/swipl-devel/boot/autoload.pl", targets=[_SY],
         old="swi_module_class(library).\n",
         new=""),
    dict(id="S13SYNCB-6 a .qlf file may be written in system mode (KILL t31)",
         file="vendor/swipl-devel/boot/init.pl", targets=[_SY],
         old="    \\+ current_prolog_flag(access_level, system).",
         new="    true."),
    dict(id="S13SYNCB-7 term_string/3 is not module transparent (KILL t32)",
         file="vendor/swipl-devel/boot/syspred.pl", targets=[_SY],
         old=":- module_transparent term_string/3.\n",
         new=""),
    dict(id="S13SYNCB-8 the :- if condition is not checked (KILL t37)",
         file="vendor/swipl-devel/library/prolog_source.pl", targets=[_SY],
         old="    safe_cond(Cond),\n",
         new=""),
    dict(id="S13SYNCB-9 an alias of a loaded file is its own source id (KILL t39)",
         file="vendor/swipl-devel/library/prolog_source.pl", targets=[_SY],
         old="    atom(Source),\n    '$time_source_file'(Source, Time, _),\n    float(Time),",
         new="    source_file(Source),"),
    dict(id="S13SYNCB-10 uuid's third field is shifted into the second (KILL test_s13cuuid_swipl.jl t04)",
         file="packages/clib/uuid.pl", targets=[_UU],
         old="(C<<64)",
         new="(C<<84)"),
]
