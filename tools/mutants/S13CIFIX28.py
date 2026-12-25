# S13CIFIX28's mutant list: the close of a query a host error left (the repair is the 11.1.0 line's a0c34d761).
# NOT RUN when written (edit-only).
QM = "test/foreign/test_query_out_of_memory.jl"
TARGETS = [QM]

MUTANTS = [
    dict(id="S13CIFIX28-1 an abandoned query keeps the step's environment (KILL the watched goal's cleanup)",
         file="src/pl-wam.jl", targets=[QM],
         old="    ld.environment_frame = q.frame                  # as after an answer",
         new="    # as after an answer"),
]
