# ORIGINAL: S13APPS's mutant list — no swipl-devel counterpart.
# tools/mutants/S13APPS.py — the vendored app/ scripts: the home-tree builder, the manifest and the vendored files themselves (a mutant of a
# vendored file is restored by the driver: no vendored file is edited by hand). No Julia source changed in this step.
# Format: tools/mutate_drive.py's. Not yet run.
_HT = "test/test_home_tree.jl"
_VS = "test/test_vendored_swipl.jl"
_AP = "test/core_lang/test_s13apps_swipl.jl"
TARGETS = [_HT, _VS, _AP]

MUTANTS = [
    dict(id="S13APPS-1 the home tree links no app/ (KILL test_home_tree.jl: the wanted set and the app file rows)",
         file="tools/build_home.jl", targets=[_HT],
         old='const _BH_DIRS = ("app", "boot", "customize", "demo", "library")',
         new='const _BH_DIRS = ("boot", "customize", "demo", "library")'),
    dict(id="S13APPS-2 `app list` prints a space after each name (KILL test_s13apps_swipl.jl `app list`; test_vendored_swipl.jl blob row)",
         file="vendor/swipl-devel/app/app.pl", targets=[_AP, _VS],
         old="format('~w~n', [App]).",
         new="format('~w ~n', [App])."),
    dict(id="S13APPS-3 `app list -l` pads to column 21 (KILL test_s13apps_swipl.jl `app list -l`; test_vendored_swipl.jl blob row)",
         file="vendor/swipl-devel/app/app.pl", targets=[_AP, _VS],
         old="ansi_format(code, '~t~20|~w~n', [File]),",
         new="ansi_format(code, '~t~21|~w~n', [File]),"),
    dict(id="S13APPS-4 the manifest drops app/README.md: the file is ADDED to the tree (KILL test_vendored_swipl.jl: the 6-file count)",
         file="tools/swipl_vendor_blobs.txt", targets=[_VS],
         old="100644 blob 13e55643ce8d68cff816386ac55174567bdd202e\tapp/README.md\n",
         new=""),
]
