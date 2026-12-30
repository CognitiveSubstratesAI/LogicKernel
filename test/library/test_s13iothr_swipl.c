/* ORIGINAL (S13IOTHR): c_stand(+MicroSeconds, -End) for swipl alone: one stay inside a C call, whatever signal comes; End is the time at its
   end. It is how test_s13iothr_swipl.out was made:
     swipl-ld -shared -o c_stand.so test_s13iothr_swipl.c
     swipl -q -f none -F none -g "use_foreign_library('./c_stand.so'),warm,p_all,c_all,halt" test_s13iothr_swipl.pl </dev/null */
#include <SWI-Prolog.h>
#include <sys/time.h>
#include <unistd.h>

static double now(void)
{ struct timeval tv;
  gettimeofday(&tv, NULL);
  return tv.tv_sec + tv.tv_usec/1000000.0;
}

static foreign_t c_stand(term_t us, term_t t)
{ int n;
  double end, left;
  if ( !PL_get_integer_ex(us, &n) )
    return FALSE;
  end = now() + n/1000000.0;
  while ( (left = end-now()) > 0 )
    usleep((useconds_t)(left*1000000.0)+1);
  return PL_unify_float(t, now());
}

install_t install(void)
{ PL_register_foreign("c_stand", 2, c_stand, 0);
}
