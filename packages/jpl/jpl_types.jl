# UPSTREAM: swipl-devel packages/jpl/src/main/c/jpl.c @ f225c2a78bc6
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2026, Paul Singleton
#
# S13JPL1 (packages/jpl/src/main/c/jpl.c): the records of library(jpl)'s foreign half: the JNI types, the hashed
# global references and the C statics. Included before pl-global.jl: one `jpl_statics` is a field of PL_global_data.

# ORIGINAL (S13JPL1): <jni.h> `jboolean`.
const jboolean = UInt8
# ORIGINAL (S13JPL1): <jni.h> `jbyte`.
const jbyte = Int8
# ORIGINAL (S13JPL1): <jni.h> `jchar`.
const jchar = UInt16
# ORIGINAL (S13JPL1): <jni.h> `jshort`.
const jshort = Int16
# ORIGINAL (S13JPL1): <jni.h> `jint`.
const jint = Int32
# ORIGINAL (S13JPL1): <jni.h> `jlong`.
const jlong = Int64
# ORIGINAL (S13JPL1): <jni.h> `jfloat`.
const jfloat = Float32
# ORIGINAL (S13JPL1): <jni.h> `jdouble`.
const jdouble = Float64
# ORIGINAL (S13JPL1): <jni.h> `jsize`.
const jsize = jint
# ORIGINAL (S13JPL1): <jni.h> `jobject` and its subtypes (`jclass`, `jstring`, ...), and `jfieldID`, `jmethodID`.
const jobject = Ptr{Cvoid}
# ORIGINAL (S13JPL1): <jni.h> `jvalue`, an 8-byte union, held as its bits.
const jvalue = UInt64

# PORT: jpl.c pointer as jpl_pointer
const jpl_pointer = Int

# PORT: jpl.c Hr_Entry
"A single interned reference (jpl.c `HrEntry`)."
mutable struct Hr_Entry
    obj::jobject                        # a JNI global ref
    hash::jint                          # identityHashCode(obj)
    next::Union{Nothing, Hr_Entry}      # next entry in this chain
end

# PORT: jpl.c Hr_Table
"The table of the interned references (jpl.c `HrTable`)."
mutable struct Hr_Table
    count::Int                                  # current # entries
    threshold::Int                              # rehash on add when count==threshold
    length::Int                                 # slots in slot array
    slots::Vector{Union{Nothing, Hr_Entry}}     # the slot array
end

# PORT: jpl.c JPL_INIT_RAW
const JPL_INIT_RAW = 101
# PORT: jpl.c JPL_SYNTAX_UNDEFINED
const JPL_SYNTAX_UNDEFINED = 201

# PORT: jpl.c jvm_ia
const jvm_ia = ("-Xrs",)

# ORIGINAL (S13JPL1): jpl.c's static variables as one record. The atom and functor statics are not held: an atom or
# functor is made where it is used.
"The statics of jpl.c. The class references and field IDs keep upstream's names."
mutable struct jpl_statics
    jvm::Ptr{Cvoid}                             # non-null: JVM successfully loaded & initialised
    jvm_dia::Vector{String}                     # default JVM init args (after jpl init, until jvm init)
    jvm_aia::Union{Nothing, Vector{String}}     # actual JVM init args (after jvm init)
    hr_table::Union{Nothing, Hr_Table}          # allocated on demand
    hr_add_count::Int64                         # total of new refs interned
    hr_old_count::Int64                         # total of old refs reused
    hr_del_count::Int64                         # total of dead refs released
    jpl_status::Int                             # JPL_INIT_*
    pvm_dia::jobject                            # default PVM init args (after jpl init, until pvm init)
    pvm_aia::jobject                            # actual PVM init args (after pvm init)
    engines::Vector{Union{Nothing, AbstractLocalData}}  # the pooled Prolog engines (jpl_pool.jl)
    engines_allocated::Int                      # size of engines array
    jpl_syntax::Int                             # JPL_SYNTAX_*
    const engines_cond::Threads.Condition       # pool access (and engines_mutex)
    const jvm_init_mutex::ReentrantLock
    const pvm_init_mutex::ReentrantLock
    const jref_mutex::ReentrantLock
    c_class::jobject                             # jclass
    c_getName::jobject                           # jmethodID
    str_class::jobject                           # jclass
    term_class::jobject                          # jclass
    termt_class::jobject                         # jclass
    sys_class::jobject                           # jclass
    sys_ihc::jobject                             # jmethodID
    term_getTerm::jobject                        # jmethodID
    term_put::jobject                            # jmethodID
    term_putTerm::jobject                        # jmethodID
    jString_c::jobject                           # jclass
    jJPLException_c::jobject                     # jclass
    jTermT_c::jobject                            # jclass
    jAtomT_c::jobject                            # jclass
    jFunctorT_c::jobject                         # jclass
    jFidT_c::jobject                             # jclass
    jPredicateT_c::jobject                       # jclass
    jQidT_c::jobject                             # jclass
    jModuleT_c::jobject                          # jclass
    jEngineT_c::jobject                          # jclass
    jLongHolder_c::jobject                       # jclass
    jPointerHolder_c::jobject                    # jclass
    jIntHolder_c::jobject                        # jclass
    jInt64Holder_c::jobject                      # jclass
    jDoubleHolder_c::jobject                     # jclass
    jStringHolder_c::jobject                     # jclass
    jObjectHolder_c::jobject                     # jclass
    jBooleanHolder_c::jobject                    # jclass
    jLongHolderValue_f::jobject                  # jfieldID
    jPointerHolderValue_f::jobject               # jfieldID
    jIntHolderValue_f::jobject                   # jfieldID
    jInt64HolderValue_f::jobject                 # jfieldID
    jDoubleHolderValue_f::jobject                # jfieldID
    jStringHolderValue_f::jobject                # jfieldID
    jObjectHolderValue_f::jobject                # jfieldID
    jBooleanHolderValue_f::jobject               # jfieldID
end

# ORIGINAL (S13JPL1): the initial values of jpl.c's statics.
"The statics of a process in which neither JPL nor the JVM is initialised."
function jpl_statics()::jpl_statics
    return jpl_statics(
        C_NULL, String[jvm_ia...], nothing, nothing, 0, 0, 0, JPL_INIT_RAW, C_NULL, C_NULL,
        Union{Nothing, AbstractLocalData}[], 0,
        JPL_SYNTAX_UNDEFINED, Threads.Condition(), ReentrantLock(), ReentrantLock(),
        ReentrantLock(),
        C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL,
        C_NULL, C_NULL,
        C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL,
        C_NULL, C_NULL,
        C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL,
        C_NULL, C_NULL
    )
end
