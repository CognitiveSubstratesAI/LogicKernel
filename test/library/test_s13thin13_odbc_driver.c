/* ORIGINAL: S13THIN13, an ODBC driver without a database, for test_s13thin13_odbc.jl; the same file was linked with
   packages/odbc/odbc.c and swipl to make the .out. No ODBC header is needed.  A statement is words: A<n> rows
   affected, R<n> rows, C<type>,<size>,<value> a column (`#` in the value: the number of the row, `$<n>`: parameter n
   as it came, `!`: NULL), P<type>,<size> a parameter for SQLDescribeParam, E fails, I succeeds with a message, F<n>
   the fetch of row n fails, G SQLGetData fails, M<n> n more result sets. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
typedef void *H; typedef short S; typedef unsigned short U; typedef int I; typedef long L; typedef unsigned long UL;
#define N 16
typedef struct { S type; L size; char value[200]; S ct; void *buf; L room; L *ind; L got; } col;
typedef struct { S type; UL size; S ct, st, scale; UL bsize; void *ptr; L *lenp; char text[600]; int has; } par;
typedef struct { char dsn[100]; } con;
typedef struct { con *c; char text[2000]; int ncols, nparams, rows, row, affected, err, info, ferr, nogd, more, need;
                 col cols[N]; par pars[N]; } stm;
static char last[200]; static int source, live;
static S fail(const char *m) { strcpy(last, m); return -1; }
int stub_live(void) { return live; }

S SQLError(H e, H c, H s, unsigned char *state, I *native, unsigned char *msg, S room, S *len)
{ if ( !last[0] ) return 100;
  strcpy((char *)state, "HY000"); *native = 42; strcpy((char *)msg, last); *len = strlen(last); last[0] = 0; return 0; }
S SQLAllocEnv(H *e) { *e = malloc(1); return 0; }
S SQLFreeEnv(H e) { free(e); return 0; }
S SQLSetEnvAttr(H e, I a, H v, I l) { return 0; }
S SQLAllocConnect(H e, H *c) { *c = calloc(1, sizeof(con)); live++; return 0; }
S SQLFreeConnect(H c) { free(c); live--; return 0; }
S SQLSetConnectAttr(H c, I a, H v, I l) { return a == 1224 ? fail("no MARS") : 0; }
S SQLSetConnectOption(H c, U o, UL v) { if ( o == 6 && v == 2 ) return fail("no dynamic cursor"); return 0; }
S SQLConnect(H c, unsigned char *dsn, S dl, unsigned char *u, S ul, unsigned char *p, S pl)
{ if ( dsn && strcmp((char *)dsn, "bad") == 0 ) return fail("no such source");
  snprintf(((con *)c)->dsn, 100, "%s/%s/%s", dsn ? (char *)dsn : "DEFAULT", u ? (char *)u : "-", p ? (char *)p : "-");
  if ( dsn && strcmp((char *)dsn, "info") == 0 ) { strcpy(last, "connected"); return 1; }
  return 0; }
S SQLDriverConnect(H c, H w, unsigned char *in, S il, unsigned char *out, S room, S *ol, U how)
{ snprintf(((con *)c)->dsn, 100, "[%s]", in); strcpy((char *)out, "x"); *ol = 1; return 0; }
S SQLDisconnect(H c) { return 0; }
S SQLTransact(H e, H c, U o) { return o ? fail("no rollback") : 0; }
S SQLGetInfo(H c, U id, void *buf, S room, S *len)
{ if ( id == 16 ) strcpy(buf, ((con *)c)->dsn);
  else if ( id == 1 ) { *(S *)buf = 7; *len = 2; return 0; }
  else if ( id == 34 ) { *(U *)buf = 10; *len = 2; return 0; }
  else if ( id == 18 ) return fail("no version");
  else sprintf(buf, "info%d", id);
  *len = strlen(buf); return 0; }
S SQLDataSources(H e, U dir, unsigned char *d, S dr, S *dl, unsigned char *t, S tr, S *tl)
{ if ( dir == 2 ) source = 0;
  if ( source++ >= 2 ) return 100;
  *dl = sprintf((char *)d, "dsn%d", source); *tl = sprintf((char *)t, "driver %d", source); return 0; }

S SQLAllocStmt(H c, H *s) { stm *t = calloc(1, sizeof(stm)); t->c = c; *s = t; live++; return 0; }
S SQLFreeStmt(H s, U how) { stm *t = s; if ( how == 1 ) { free(t); live--; } else if ( how == 0 ) t->row = 0;
  else for ( int i = 0; i < N; i++ ) t->cols[i].buf = NULL;
  return 0; }
S SQLCancel(H s) { ((stm *)s)->need = 0; return 0; }
static void parse(stm *t)
{ char *e, *p = t->text; int k;
  t->ncols = t->rows = t->row = t->affected = t->err = t->info = t->ferr = t->nogd = 0; k = 0;
  while ( *p )
  { char c = *p++; col *q = &t->cols[t->ncols];
    switch(c)
    { case 'A': t->affected = strtol(p, &p, 10); break;
      case 'R': t->rows = strtol(p, &p, 10); break;
      case 'F': t->ferr = strtol(p, &p, 10); break;
      case 'M': t->more = strtol(p, &p, 10); break;
      case 'E': t->err = 1; break;
      case 'I': t->info = 1; break;
      case 'G': t->nogd = 1; break;
      case 'P': t->pars[k].type = strtol(p, &p, 10); t->pars[k++].size = strtol(p+1, &p, 10); break;
      case 'C': q->type = strtol(p, &p, 10); q->size = strtol(p+1, &p, 10);
        for ( e = q->value, p++; *p && *p != ' '; ) *e++ = *p++;
        *e = 0; t->ncols++; break;
    }
    while ( *p == ' ' ) p++;
  }
}
static void setA(stm *t, const char *s, I len) { memcpy(t->text, s, len); t->text[len] = 0; t->nparams = 0;
  for ( s = t->text; (s = strchr(s, '?')); s++ ) t->nparams++;
  for ( char *q = t->text; *q; q++ ) if ( *q == '?' ) *q = ' '; }
static void setW(stm *t, const U *s, I len) { char b[2000]; int i; for ( i = 0; i < len; i++ ) b[i] = (char)s[i]; setA(t, b, len); }
static S run(stm *t) { parse(t); if ( t->err ) return fail("bad statement"); if ( t->info ) { strcpy(last, "done"); return 1; } return 0; }
S SQLPrepareA(H s, unsigned char *q, I l) { setA(s, (char *)q, l); parse(s); return ((stm *)s)->nparams > N ? fail("many") : 0; }
S SQLPrepareW(H s, U *q, I l) { setW(s, q, l); parse(s); return 0; }
S SQLExecDirectA(H s, unsigned char *q, I l) { setA(s, (char *)q, l); return run(s); }
S SQLExecDirectW(H s, U *q, I l) { setW(s, q, l); return run(s); }
S SQLNumParams(H s, S *n) { *n = ((stm *)s)->nparams; return 0; }
S SQLDescribeParam(H s, U i, S *type, UL *size, S *scale, S *nullable)
{ par *p = &((stm *)s)->pars[i-1]; if ( !p->type ) return fail("no description");
  *type = p->type; *size = p->size; *scale = 0; *nullable = 1; return 0; }
S SQLBindParameter(H s, U i, S io, S ct, S st, UL size, S scale, void *ptr, L max, L *lenp)
{ par *p = &((stm *)s)->pars[i-1]; p->ct = ct; p->st = st; p->bsize = size; p->scale = scale; p->ptr = ptr; p->lenp = lenp; return 0; }
static void hex(char *o, const unsigned char *p, L n) { while ( n-- > 0 ) o += sprintf(o, "%02x", *p++); }
static void render(par *p)
{ char *o = p->text; void *v = p->ptr; L n = p->lenp ? *p->lenp : -99; U *u = v; S *h = v;
  o += sprintf(o, "%d:%d:%ld:%d:", p->ct, p->st, (L)p->bsize, p->scale);
  if ( n == -1 ) { strcpy(o, "NULL"); return; }
  o += sprintf(o, "%ld:", n);
  switch(p->ct)
  { case 1: memcpy(o, v, n); o[n] = 0; break;
    case -2: case -8: hex(o, v, n); break;
    case -16: sprintf(o, "%d", *(I *)v); break;
    case -25: sprintf(o, "%ld", *(L *)v); break;
    case 8: sprintf(o, "%g", *(double *)v); break;
    case 91: case 92: sprintf(o, "%d/%d/%d", h[0], u[1], u[2]); break;
    default: sprintf(o, "%d/%d/%d/%d/%d/%d/%u", h[0], u[1], u[2], u[3], u[4], u[5], *(unsigned *)&u[6]); }
  for ( o = p->text; *o; o++ ) if ( *o == ' ' ) *o = '_';
}
static S next_need(stm *t, H *token)
{ for ( ; t->need < t->nparams; t->need++ ) { par *p = &t->pars[t->need];
    if ( p->lenp && *p->lenp == -100 && !p->has ) { *token = p->ptr; return 99; } }
  return run(t); }
S SQLExecute(H s)
{ stm *t = s; int i; H dummy; t->need = 0;
  for ( i = 0; i < t->nparams; i++ ) { par *p = &t->pars[i]; p->has = 0; if ( p->lenp && *p->lenp == -100 ) p->text[0] = 0; else render(p); }
  return next_need(t, &dummy); }
S SQLParamData(H s, H *token) { return next_need(s, token); }
S SQLPutData(H s, void *data, L len)
{ stm *t = s; par *p = &t->pars[t->need]; p->has = 1;
  if ( len == -1 ) strcpy(p->text, "put:NULL"); else { sprintf(p->text, "put:%ld:", len); hex(p->text+strlen(p->text), data, len); }
  return 0; }
S SQLNumResultCols(H s, S *n) { *n = ((stm *)s)->ncols; return 0; }
S SQLDescribeCol(H s, U i, unsigned char *name, S room, S *nlen, S *type, UL *size, S *digits, S *nullable)
{ col *q = &((stm *)s)->cols[i-1]; *nlen = sprintf((char *)name, "col%d", i); *type = q->type; *size = q->size; *digits = 0; *nullable = 1; return 0; }
S SQLColAttributes(H s, U i, U what, void *buf, S room, S *len, L *ival)
{ if ( i == 2 ) { last[0] = 0; return 100; } *len = sprintf(buf, "tab"); return 0; }
S SQLBindCol(H s, U i, S ct, void *buf, L room, L *ind)
{ col *q = &((stm *)s)->cols[i-1]; q->ct = ct; q->buf = buf; q->room = room; q->ind = ind; return 0; }
static L bytes(stm *t, col *q, S ct, char *o)              /* the value as the C type ct; its length or -1 */
{ char b[6000], *e = b; const char *p; L n;
  if ( strcmp(q->value, "!") == 0 ) return -1;
  for ( p = q->value; *p; p++ )
    if ( *p == '#' ) e += sprintf(e, "%d", t->row);
    else if ( *p == '$' ) e += sprintf(e, "%s", t->pars[*++p - '1'].text);
    else if ( *p == '*' ) { n = strtol(p+1, (char **)&p, 10); p--; while ( n-- > 0 ) *e++ = 'a' + n%26; }
    else *e++ = *p;
  *e = 0; n = e-b;
  switch(ct)
  { case -8: { L i; for ( i = 0; i < n; i++ ) ((U *)o)[i] = b[i] == '~' ? 0xd83d : b[i] == '^' ? 0xde00 : (unsigned char)b[i]; return 2*n; }
    case -16: *(I *)o = atoi(b); return 4;
    case -25: *(L *)o = atol(b); return 8;
    case 8: *(double *)o = atof(b); return 8;
    case 91: case 92: { int v[3] = {0}; sscanf(b, "%d-%d-%d", v, v+1, v+2); ((S *)o)[0] = v[0]; ((U *)o)[1] = v[1]; ((U *)o)[2] = v[2]; return 6; }
    case 11: case 93: { int v[7] = {0}, i; sscanf(b, "%d-%d-%d-%d-%d-%d-%d", v, v+1, v+2, v+3, v+4, v+5, v+6);
      for ( i = 0; i < 6; i++ ) ((U *)o)[i] = v[i]; *(I *)(o+12) = v[6]; return 16; }
    default: memcpy(o, b, n); return n; } }
static int padof(S ct) { return ct == 1 ? 1 : ct == -8 ? 2 : 0; }
S SQLFetch(H s)
{ stm *t = s; int i; char o[12000];
  if ( t->row >= t->rows ) return 100;
  t->row++;
  if ( t->row == t->ferr ) return fail("fetch failed");
  for ( i = 0; i < t->ncols; i++ )
  { col *q = &t->cols[i]; L n; q->got = 0;
    if ( !q->buf ) continue;
    n = bytes(t, q, q->ct, o); *q->ind = n;
    if ( n >= 0 && q->room > 0 ) { L m = n > q->room-padof(q->ct) ? q->room-padof(q->ct) : n; memcpy(q->buf, o, m); memset((char *)q->buf+m, 0, padof(q->ct)); } }
  return 0; }
S SQLFetchScroll(H s, S how, L off) { stm *t = s; t->row = how == 2 ? 0 : how == 3 ? t->rows-1 : how == 4 ? t->row-2 : how == 5 ? off-1 : t->row+off-1; if ( t->row < 0 ) { t->row = 0; return 100; } return SQLFetch(s); }
S SQLGetData(H s, U i, S ct, void *buf, L room, L *ind)
{ stm *t = s; col *q = &t->cols[i-1]; char o[12000]; L n, m, pad = padof(ct);
  if ( t->nogd ) return fail("no SQLGetData");
  n = bytes(t, q, ct, o); if ( n < 0 ) { if ( q->got ) return 100; q->got = 1; *ind = -1; return 0; }
  if ( q->got && q->got >= n ) return 100;
  n -= q->got; *ind = n; m = n > room-pad ? room-pad : n;
  memcpy(buf, o+q->got, m); memset((char *)buf+m, 0, pad); q->got += m; return m < n ? 1 : 0; }
S SQLRowCount(H s, L *n) { *n = ((stm *)s)->affected; return 0; }
S SQLMoreResults(H s) { stm *t = s; if ( !t->more ) return 100; { int m = t->more-1; parse(t); t->more = m; } return 0; }
S SQLTables(H s, H a, S al, H b, S bl, H c, S cl, H d, S dl) { setA(s, "R2 C12,4000,t# C4,4,#", 21); return run(s); }
S SQLColumns(H s, H a, S al, H b, S bl, char *c, S cl, H d, S dl)
{ char q[300]; I n = sprintf(q, "R1 C12,2000,%.*s", cl, c); if ( cl == 3 && !strncmp(c, "bad", 3) ) return fail("no table"); setA(s, q, n); return run(s); }
S SQLPrimaryKeys(H s, H a, S al, H b, S bl, char *c, S cl) { char q[300]; I n = sprintf(q, "R1 C12,20,%.*s", cl, c); setA(s, q, n); return run(s); }
S SQLForeignKeys(H s, H a, S al, H b, S bl, char *c, S cl, H d, S dl, H e, S el, char *f, S fl)
{ char q[300]; I n = sprintf(q, "R1 C12,20,%.*s/%.*s", cl, c ? c : "", fl, f ? f : ""); setA(s, q, n); return run(s); }
S SQLGetTypeInfo(H s, S type) { char q[60]; I n = sprintf(q, "R1 C4,4,%d", type); setA(s, q, n); return run(s); }
