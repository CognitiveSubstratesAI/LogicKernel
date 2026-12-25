# ORIGINAL: S13JPLX's mutant list — no swipl-devel counterpart.
# tools/mutants/S13JPLX.py — packages/jpl `java_thread_done` and the thread key's value. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
TARGETS = [
    'test/foreign/test_s13jplx_jpl.jl',
]
MUTANTS = [
    dict(id='JPLX-1 java_thread_done warns for no engine and is silent for one',
         file='packages/jpl/jpl_fli.jl', targets=TARGETS,
         old='    if e !== nothing\n        text = "Warning: Java',
         new='    if e === nothing\n        text = "Warning: Java'),
    dict(id='JPLX-2 the destructor warns at process exit too',
         file='packages/jpl/jpl_fli.jl', targets=TARGETS,
         old='jpl_key_exiting[] || java_thread_done(value.e, io)',
         new='java_thread_done(value.e, io)'),
    dict(id='JPLX-3 the destructor passes no engine',
         file='packages/jpl/jpl_fli.jl', targets=TARGETS,
         old='jpl_key_exiting[] || java_thread_done(value.e, io)',
         new='jpl_key_exiting[] || java_thread_done(nothing, io)'),
]
