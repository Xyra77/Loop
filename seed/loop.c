// Interpreter lama dalam C, hanya untuk membandingkan hasil dengan compiler native (make test-setara).
#include <arpa/inet.h>
#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <libgen.h>
#include <limits.h>
#include <math.h>
#include <netdb.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <openssl/err.h>
#include <openssl/ssl.h>
#include <openssl/x509v3.h>
#include <regex.h>
#include <setjmp.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/select.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

extern char **environ;

#define LOOP_VERSI "0.6"
#define MAX_TOKEN 65536
#define MAX_IDENT 256
#define MAX_STRING 4096
#define MAX_PARAMS 32
#define MAX_ARGS 32
#define MAX_ARRAY 4096
#define MAX_ENV_VARS 1024
#define MAX_CALL_STACK 256
#define MAX_GABUNG_ELEMEN 64
#define MAX_INTERP_PARTS 128

static jmp_buf g_repl_jmp;
static int g_in_repl = 0;

/* Salah tulis saat dijalankan di terminal: tunggu berkasnya disimpan lagi,
 lalu mulai dari awal. Hanya sebelum program berjalan, supaya tidak ada
 perintah yang terulang. */
static char **g_argv_tunggu = NULL;
static const char *g_berkas_tunggu = NULL;

static void tunggu_perbaikan(void) {
  struct stat awal, kini;
  const char *atur = getenv("LOOP_TUNGGU");
  if (!g_argv_tunggu || !isatty(0) || !isatty(1) ||
      (atur && strcmp(atur, "mati") == 0) || stat(g_berkas_tunggu, &awal) != 0)
    return;
  fprintf(stderr, "Perbaiki lalu simpan, nanti dijalankan lagi. Ctrl+C untuk "
                  "berhenti\n");
  for (;;) {
    usleep(10000);
    if (stat(g_berkas_tunggu, &kini) == 0 && kini.st_size > 0 &&
        (kini.st_mtim.tv_sec != awal.st_mtim.tv_sec ||
         kini.st_mtim.tv_nsec != awal.st_mtim.tv_nsec))
      execv("/proc/self/exe", g_argv_tunggu);
  }
}

static void loop_galat(const char *fmt, ...) {
  va_list ap;
  fprintf(stderr, "[LOOP ERROR] ");
  va_start(ap, fmt);
  vfprintf(stderr, fmt, ap);
  va_end(ap);
  fprintf(stderr, "\n");
  if (g_in_repl)
    longjmp(g_repl_jmp, 1);
  tunggu_perbaikan();
  exit(1);
}

#define LOOP_ASSERT(cond, ...)                                                 \
  do {                                                                         \
    if (!(cond))                                                               \
      loop_galat(__VA_ARGS__);                                                 \
  } while (0)
typedef enum {
  TK_EOF = 0,
  TK_NUMBER,
  TK_STRING,
  TK_BOOL_BENAR,
  TK_BOOL_SALAH,
  TK_NULL,
  TK_IDENT,
  TK_FUNGSI,
  TK_KEMBALI,
  TK_JIKA,
  TK_MAKA,
  TK_SELAIN,
  TK_AKHIR,
  TK_SELAMA,
  TK_ULANG,
  TK_HENTIKAN,
  TK_LEWATI,
  TK_PILIH,
  TK_KASUS,
  TK_COBA,
  TK_TANGKAP,
  TK_ANGKA,
  TK_TEKS,
  TK_BOOL_T,
  TK_LARIK,
  TK_MILIK,
  TK_CETAK,
  TK_JALANKAN,
  TK_BACAFILE,
  TK_TULISFILE,
  TK_PAKAI,
  TK_DAN,
  TK_ATAU,
  TK_TIDAK,
  TK_PLUS,
  TK_MINUS,
  TK_BINTANG,
  TK_SLASH,
  TK_PERSEN,
  TK_PLUSEQ,
  TK_MINUSEQ,
  TK_STAREQ,
  TK_SLASHEQ,
  TK_PRSNEQ,
  TK_EQ,
  TK_NEQ,
  TK_LT,
  TK_GT,
  TK_LEQ,
  TK_GEQ,
  TK_ASSIGN,
  TK_PIPA,
  TK_PANAH,
  TK_LPAREN,
  TK_RPAREN,
  TK_LBRACE,
  TK_RBRACE,
  TK_LBRACKET,
  TK_RBRACKET,
  TK_COMMA,
} TokenType;

typedef struct {
  TokenType type;
  char val[MAX_STRING];
  int line;
  double num;
} Token;

typedef struct {
  const char *src;
  int pos;
  int line;
  Token tokens[MAX_TOKEN];
  int n_tokens;
} Lexer;

static int adalah_alfa(char c) { return isalpha((unsigned char)c) || c == '_'; }
static int adalah_alfanumerik(char c) {
  return isalnum((unsigned char)c) || c == '_';
}

static void lex_maju(Lexer *L) {
  if (L->src[L->pos])
    L->pos++;
}

static void lewati_spasi_komentar(Lexer *L) {
  for (;;) {
    while (L->src[L->pos] && strchr(" \t\r", L->src[L->pos])) {
      lex_maju(L);
    }
    if (L->src[L->pos] == '\n') {
      L->line++;
      lex_maju(L);
      continue;
    }
    if (L->src[L->pos] == '/' && L->src[L->pos + 1] == '/') {
      while (L->src[L->pos] && L->src[L->pos] != '\n')
        lex_maju(L);
      continue;
    }
    if (L->src[L->pos] == '/' && L->src[L->pos + 1] == '*') {
      lex_maju(L);
      lex_maju(L);
      while (L->src[L->pos] &&
             !(L->src[L->pos] == '*' && L->src[L->pos + 1] == '/')) {
        if (L->src[L->pos] == '\n')
          L->line++;
        lex_maju(L);
      }
      if (L->src[L->pos]) {
        lex_maju(L);
        lex_maju(L);
      }
      continue;
    }
    break;
  }
}

typedef struct {
  const char *kw;
  TokenType type;
} KwMap;
static const KwMap KEYWORDS[] = {{"fungsi", TK_FUNGSI},
                                 {"kembali", TK_KEMBALI},
                                 {"jika", TK_JIKA},
                                 {"maka", TK_MAKA},
                                 {"selain", TK_SELAIN},
                                 {"akhir", TK_AKHIR},
                                 {"selama", TK_SELAMA},
                                 {"ulang", TK_ULANG},
                                 {"hentikan", TK_HENTIKAN},
                                 {"lewati", TK_LEWATI},
                                 {"pilih", TK_PILIH},
                                 {"kasus", TK_KASUS},
                                 {"coba", TK_COBA},
                                 {"tangkap", TK_TANGKAP},
                                 {"angka", TK_ANGKA},
                                 {"teks", TK_TEKS},
                                 {"bool", TK_BOOL_T},
                                 {"larik", TK_LARIK},
                                 {"milik", TK_MILIK},
                                 {"cetak", TK_CETAK},
                                 {"jalankan", TK_JALANKAN},
                                 {"bacaFile", TK_BACAFILE},
                                 {"tulisFile", TK_TULISFILE},
                                 {"pakai", TK_PAKAI},
                                 {"dan", TK_DAN},
                                 {"atau", TK_ATAU},
                                 {"tidak", TK_TIDAK},
                                 {"benar", TK_BOOL_BENAR},
                                 {"salah", TK_BOOL_SALAH},
                                 {"null", TK_NULL},
                                 {NULL, 0}};

static TokenType cari_kataKunci(const char *s) {
  for (int i = 0; KEYWORDS[i].kw; i++)
    if (strcmp(s, KEYWORDS[i].kw) == 0)
      return KEYWORDS[i].type;
  return TK_IDENT;
}

// Fitur tingkat rendah (mentah, penunjuk, tak_aman, asm, eksternal, tipe
// berukuran tetap) hanya ada di loopc. Dikenali dari kata sesudahnya supaya
// nama-nama itu tetap bebas dipakai sebagai variabel.
static void tolak_rendah(Lexer *L, const char *kata) {
  const char *p = L->src + L->pos;
  while (*p == ' ' || *p == '\t')
    p++;
  int cocok = 0;
  if (!strcmp(kata, "mentah") || !strcmp(kata, "asm"))
    cocok = *p == '{';
  else if (!strcmp(kata, "penunjuk"))
    cocok = !strncmp(p, "<angka", 6) || !strncmp(p, "<mengambang", 11) ||
            !strncmp(p, "<penunjuk<", 10);
  else if (!strcmp(kata, "tak_aman") || !strcmp(kata, "eksternal"))
    cocok = !strncmp(p, "fungsi", 6) && !adalah_alfanumerik(p[6]);
  else if (!strcmp(kata, "angka8") || !strcmp(kata, "angka16") ||
           !strcmp(kata, "angka32") || !strcmp(kata, "angka64") ||
           !strcmp(kata, "mengambang32") || !strcmp(kata, "mengambang64")) {
    // tipe diikuti nama dan '='
    if (adalah_alfa(*p)) {
      while (adalah_alfanumerik(*p))
        p++;
      while (*p == ' ' || *p == '\t')
        p++;
      cocok = p[0] == '=' && p[1] != '=';
    }
  }
  if (cocok)
    loop_galat("Baris %d: '%s' butuh loopc, tidak bisa dijalankan interpreter",
               L->line, kata);
}

static void tokenisasi(Lexer *L) {
  L->pos = 0;
  L->line = 1;
  L->n_tokens = 0;
  for (;;) {
    lewati_spasi_komentar(L);
    char c = L->src[L->pos];
    if (!c) {
      L->tokens[L->n_tokens++] = (Token){TK_EOF, "", L->line, 0};
      break;
    }

    Token t;
    t.line = L->line;

    if (isdigit((unsigned char)c) ||
        (c == '0' &&
         (L->src[L->pos + 1] == 'x' || L->src[L->pos + 1] == 'X'))) {
      char buf[64];
      int bi = 0;
      if (c == '0' &&
          (L->src[L->pos + 1] == 'x' || L->src[L->pos + 1] == 'X')) {
        buf[bi++] = L->src[L->pos++];
        buf[bi++] = L->src[L->pos++];
        while (isxdigit((unsigned char)L->src[L->pos]))
          buf[bi++] = L->src[L->pos++];
      } else {
        while (isdigit((unsigned char)L->src[L->pos]))
          buf[bi++] = L->src[L->pos++];
        if (L->src[L->pos] == '.' &&
            isdigit((unsigned char)L->src[L->pos + 1])) {
          buf[bi++] = L->src[L->pos++];
          while (isdigit((unsigned char)L->src[L->pos]))
            buf[bi++] = L->src[L->pos++];
        }
        if (L->src[L->pos] == 'e' || L->src[L->pos] == 'E') {
          buf[bi++] = L->src[L->pos++];
          if (L->src[L->pos] == '+' || L->src[L->pos] == '-')
            buf[bi++] = L->src[L->pos++];
          while (isdigit((unsigned char)L->src[L->pos]))
            buf[bi++] = L->src[L->pos++];
        }
      }
      buf[bi] = 0;
      t.type = TK_NUMBER;
      t.num = strtod(buf, NULL);
      snprintf(t.val, MAX_STRING, "%s", buf);
      L->tokens[L->n_tokens++] = t;
      continue;
    }

    if (c == '"') {
      lex_maju(L);
      int bi = 0;
      t.type = TK_STRING;
      while (L->src[L->pos] && L->src[L->pos] != '"') {
        if (L->src[L->pos] == '\\') {
          lex_maju(L);
          char esc = L->src[L->pos];
          switch (esc) {
          case 'n':
            t.val[bi++] = '\n';
            break;
          case 't':
            t.val[bi++] = '\t';
            break;
          case 'r':
            t.val[bi++] = '\r';
            break;
          case '"':
            t.val[bi++] = '"';
            break;
          case '\\':
            t.val[bi++] = '\\';
            break;
          case '0':
            t.val[bi++] = '\0';
            break;
          default:
            t.val[bi++] = '\\';
            t.val[bi++] = esc;
            break;
          }
        } else {
          t.val[bi++] = L->src[L->pos];
        }
        lex_maju(L);
      }
      if (L->src[L->pos] == '"')
        lex_maju(L);
      t.val[bi] = 0;
      t.num = 0;
      L->tokens[L->n_tokens++] = t;
      continue;
    }

    if (adalah_alfa(c)) {
      int bi = 0;
      char buf[MAX_IDENT];
      while (adalah_alfanumerik(L->src[L->pos]))
        buf[bi++] = L->src[L->pos++];
      buf[bi] = 0;
      tolak_rendah(L, buf);
      t.type = cari_kataKunci(buf);
      snprintf(t.val, MAX_STRING, "%s", buf);
      t.num = 0;
      L->tokens[L->n_tokens++] = t;
      continue;
    }

    lex_maju(L);
    char c2 = L->src[L->pos];
    t.val[0] = c;
    t.val[1] = 0;
    t.num = 0;
#define TWOC(a, b, tp)                                                         \
  if (c == (a) && c2 == (b)) {                                                 \
    t.type = (tp);                                                             \
    snprintf(t.val, 4, "%c%c", (a), (b));                                      \
    lex_maju(L);                                                               \
    L->tokens[L->n_tokens++] = t;                                              \
    continue;                                                                  \
  }
    TWOC('|', '>', TK_PIPA)
    TWOC('-', '>', TK_PANAH)
    TWOC('=', '=', TK_EQ)
    TWOC('!', '=', TK_NEQ)
    TWOC('<', '=', TK_LEQ)
    TWOC('>', '=', TK_GEQ)
    TWOC('+', '=', TK_PLUSEQ)
    TWOC('-', '=', TK_MINUSEQ)
    TWOC('*', '=', TK_STAREQ)
    TWOC('/', '=', TK_SLASHEQ)
    TWOC('%', '=', TK_PRSNEQ)
#undef TWOC
    switch (c) {
    case '+':
      t.type = TK_PLUS;
      break;
    case '-':
      t.type = TK_MINUS;
      break;
    case '*':
      t.type = TK_BINTANG;
      break;
    case '/':
      t.type = TK_SLASH;
      break;
    case '%':
      t.type = TK_PERSEN;
      break;
    case '<':
      t.type = TK_LT;
      break;
    case '>':
      t.type = TK_GT;
      break;
    case '=':
      t.type = TK_ASSIGN;
      break;
    case '(':
      t.type = TK_LPAREN;
      break;
    case ')':
      t.type = TK_RPAREN;
      break;
    case '{':
      t.type = TK_LBRACE;
      break;
    case '}':
      t.type = TK_RBRACE;
      break;
    case '[':
      t.type = TK_LBRACKET;
      break;
    case ']':
      t.type = TK_RBRACKET;
      break;
    case ',':
      t.type = TK_COMMA;
      break;
    default:
      loop_galat("Baris %d: Karakter tak dikenal: '%c'", L->line, c);
    }
    L->tokens[L->n_tokens++] = t;
  }
}

typedef enum {
  N_LIT_NUM,
  N_LIT_STR,
  N_LIT_BOOL,
  N_LIT_NULL,
  N_VAR,
  N_ARRAY,
  N_STRING_INTERP,
  N_BINOP,
  N_UNIOP,
  N_INDEX,
  N_ASSIGN,
  N_ASSIGN_COMPOUND,
  N_CETAK,
  N_JALANKAN,
  N_BACA_FILE,
  N_TULIS_FILE,
  N_PAKAI,
  N_JIKA,
  N_SELAMA,
  N_ULANG,
  N_PILIH,
  N_COBA,
  N_FUNGSI,
  N_KEMBALI,
  N_HENTIKAN,
  N_LEWATI,
  N_PANGGIL,
  N_PIPA,
  N_PROGRAM,
} NodeType;

struct Node;
typedef struct Node Node;

typedef struct {
  int is_expr;
  char *text;
  Node *expr;
} InterpPart;

struct Node {
  NodeType type;
  int line;
  double num;
  char *str;
  int bval;
  char op[8];
  Node *left, *right, *cond;
  Node **body;
  int n_body;
  Node **selain;
  int n_selain;
  char *fname;
  char **params;
  int n_params;
  Node **args;
  int n_args;
  int is_async;
  int is_variadic;
  char *ret_type;
  char *varname;
  char *var_tipe;
  int is_const;
  Node **elems;
  int n_elems;
  Node *obj;
  Node *idx;
  Node **kasus_val;
  Node **kasus_body;
  int n_kasus;
  Node *lainnya;
  Node **tangkap;
  int n_tangkap;
  char *tangkap_var;
  InterpPart *interp;
  int n_interp;
  Node *pipa_kiri;
  char *pipa_fn;
  Node **pipa_extra;
  int n_pipa_extra;
  char *untuk_var;
  Node *untuk_iter;
  char *impor_path;
  char *impor_alias;
};

static Node *node_baru(NodeType t, int line) {
  Node *n = calloc(1, sizeof(Node));
  if (!n)
    loop_galat("Out of memory");
  n->type = t;
  n->line = line;
  return n;
}

typedef struct {
  Token *tokens;
  int pos;
  int n;
} Parser;

static Token *pcur(Parser *P) { return &P->tokens[P->pos]; }
static Token *intip_token(Parser *P) {
  int nx = P->pos + 1;
  return nx < P->n ? &P->tokens[nx] : &P->tokens[P->n - 1];
}

static Token *makan_token(Parser *P, TokenType t) {
  Token *cur = pcur(P);
  if (t && cur->type != t)
    loop_galat("Baris %d: Diharapkan token %d, dapat %d ('%s')", cur->line, t,
               cur->type, cur->val);
  P->pos++;
  return cur;
}

static Node **urai_blokKurung(Parser *P, int *out_n);
static Node *urai_pernyataan(Parser *P);
static Node *parse_expr(Parser *P);
static Node *urai_logika(Parser *P);
static Node *urai_pipa(Parser *P);
static Node *urai_perbandingan(Parser *P);
static Node *urai_tambahKurang(Parser *P);
static Node *urai_kaliBagi(Parser *P);
static Node *urai_uner(Parser *P);
static Node *urai_primer(Parser *P);

static void urai_interpolasiString(Node *n, const char *s) {
  int cap = 8;
  n->interp = malloc(sizeof(InterpPart) * cap);
  n->n_interp = 0;
  if (!n->interp)
    loop_galat("Out of memory (interp)");
  int i = 0, len = (int)strlen(s);
  char buf[MAX_STRING];
  int bi = 0;
  while (i < len) {
    if (s[i] == '#' && i + 1 < len && s[i + 1] == '{') {
      if (bi > 0) {
        buf[bi] = 0;
        if (n->n_interp >= cap) {
          cap *= 2;
          n->interp = realloc(n->interp, sizeof(InterpPart) * cap);
        }
        InterpPart *p = &n->interp[n->n_interp++];
        p->is_expr = 0;
        p->text = strdup(buf);
        p->expr = NULL;
        bi = 0;
      }
      i += 2;
      int depth = 1;
      int ei = 0;
      char ebuf[MAX_STRING];
      while (i < len && depth > 0) {
        if (s[i] == '{')
          depth++;
        else if (s[i] == '}') {
          depth--;
          if (depth == 0)
            break;
        }
        if (ei < MAX_STRING - 1)
          ebuf[ei++] = s[i];
        i++;
      }
      ebuf[ei] = 0;
      if (i < len && s[i] == '}')
        i++;
      if (n->n_interp >= cap) {
        cap *= 2;
        n->interp = realloc(n->interp, sizeof(InterpPart) * cap);
      }
      InterpPart *p = &n->interp[n->n_interp++];
      p->is_expr = 1;
      p->text = strdup(ebuf);
      p->expr = NULL;
    } else {
      if (bi < MAX_STRING - 1)
        buf[bi++] = s[i];
      i++;
    }
  }
  if (bi > 0) {
    buf[bi] = 0;
    if (n->n_interp >= cap) {
      cap *= 2;
      n->interp = realloc(n->interp, sizeof(InterpPart) * cap);
    }
    InterpPart *p = &n->interp[n->n_interp++];
    p->is_expr = 0;
    p->text = strdup(buf);
    p->expr = NULL;
  }
}

static int ada_interpolasi(const char *s) { return strstr(s, "#{") != NULL; }

static Node **urai_blokKurung(Parser *P, int *out_n) {
  makan_token(P, TK_LBRACE);
  Node **stmts = NULL;
  int n = 0, cap = 0;
  while (pcur(P)->type != TK_RBRACE && pcur(P)->type != TK_EOF) {
    if (n >= cap) {
      cap = cap ? cap * 2 : 8;
      stmts = realloc(stmts, sizeof(Node *) * cap);
    }
    stmts[n++] = urai_pernyataan(P);
  }
  makan_token(P, TK_RBRACE);
  *out_n = n;
  return stmts;
}

static Node **urai_blokJika(Parser *P, int *out_n, int *hit_selain) {
  Node **stmts = NULL;
  int n = 0, cap = 0;
  while (pcur(P)->type != TK_EOF) {
    TokenType t = pcur(P)->type;
    if (t == TK_AKHIR || t == TK_SELAIN)
      break;
    if (n >= cap) {
      cap = cap ? cap * 2 : 8;
      stmts = realloc(stmts, sizeof(Node *) * cap);
    }
    stmts[n++] = urai_pernyataan(P);
  }
  *hit_selain = (pcur(P)->type == TK_SELAIN);
  *out_n = n;
  return stmts;
}

static Node *urai_pernyataan(Parser *P) {
  Token *cur = pcur(P);
  int line = cur->line;
  if (cur->type == TK_ANGKA || cur->type == TK_TEKS || cur->type == TK_BOOL_T ||
      cur->type == TK_LARIK) {
    char tipe[MAX_IDENT];
    snprintf(tipe, MAX_IDENT, "%s", cur->val);
    makan_token(P, cur->type);
    Token *id = makan_token(P, TK_IDENT);
    makan_token(P, TK_ASSIGN);
    Node *val = parse_expr(P);
    Node *n = node_baru(N_ASSIGN, line);
    n->varname = strdup(id->val);
    n->var_tipe = strdup(tipe);
    n->right = val;
    return n;
  }
  if (cur->type == TK_MILIK) {
    makan_token(P, TK_MILIK);
    Token *id = makan_token(P, TK_IDENT);
    makan_token(P, TK_ASSIGN);
    Node *val = parse_expr(P);
    Node *n = node_baru(N_ASSIGN, line);
    n->varname = strdup(id->val);
    /* tandai sebagai deklarasi (beda dari 'x = ..'); validasi_tipe mengabaikan
     * "milik" */
    n->var_tipe = strdup("milik");
    n->right = val;
    return n;
  }
  switch (cur->type) {
  case TK_CETAK: {
    makan_token(P, TK_CETAK);
    Node *n = node_baru(N_CETAK, line);
    n->left = parse_expr(P);
    return n;
  }
  case TK_JALANKAN: {
    makan_token(P, TK_JALANKAN);
    Node *n = node_baru(N_JALANKAN, line);
    n->left = parse_expr(P);
    return n;
  }
  case TK_BACAFILE: {
    makan_token(P, TK_BACAFILE);
    makan_token(P, TK_LPAREN);
    Token *path = makan_token(P, TK_STRING);
    makan_token(P, TK_RPAREN);
    Node *n = node_baru(N_BACA_FILE, line);
    n->str = strdup(path->val);
    return n;
  }
  case TK_PAKAI: {
    makan_token(P, TK_PAKAI);
    Token *nm = makan_token(P, TK_IDENT);
    Node *n = node_baru(N_PAKAI, line);
    n->str = strdup(nm->val);
    return n;
  }
  case TK_TULISFILE: {
    makan_token(P, TK_TULISFILE);
    makan_token(P, TK_LPAREN);
    Token *path = makan_token(P, TK_STRING);
    makan_token(P, TK_COMMA);
    Node *isi = parse_expr(P);
    makan_token(P, TK_RPAREN);
    Node *n = node_baru(N_TULIS_FILE, line);
    n->str = strdup(path->val);
    n->left = isi;
    return n;
  }
  case TK_FUNGSI: {
    makan_token(P, TK_FUNGSI);
    Token *nm = makan_token(P, TK_IDENT);
    makan_token(P, TK_LPAREN);
    Node *n = node_baru(N_FUNGSI, line);
    n->fname = strdup(nm->val);
    n->n_params = 0;
    int params_cap = 0;
    n->params = NULL;
    while (pcur(P)->type != TK_RPAREN && pcur(P)->type != TK_EOF) {
      if (n->n_params >= params_cap) {
        params_cap = params_cap ? params_cap * 2 : 4;
        n->params = realloc(n->params, sizeof(char *) * params_cap);
      }
      n->params[n->n_params++] = strdup(makan_token(P, TK_IDENT)->val);
      if (pcur(P)->type == TK_COMMA)
        makan_token(P, TK_COMMA);
    }
    makan_token(P, TK_RPAREN);
    n->body = urai_blokKurung(P, &n->n_body);
    return n;
  }
  case TK_KEMBALI: {
    makan_token(P, TK_KEMBALI);
    Node *n = node_baru(N_KEMBALI, line);
    n->left = parse_expr(P);
    return n;
  }
  case TK_HENTIKAN:
    makan_token(P, TK_HENTIKAN);
    return node_baru(N_HENTIKAN, line);
  case TK_LEWATI:
    makan_token(P, TK_LEWATI);
    return node_baru(N_LEWATI, line);
  case TK_JIKA: {
    makan_token(P, TK_JIKA);
    Node *cond = parse_expr(P);
    makan_token(P, TK_MAKA);
    Node *n = node_baru(N_JIKA, line);
    n->cond = cond;
    int hit_selain = 0;
    n->body = urai_blokJika(P, &n->n_body, &hit_selain);
    if (hit_selain) {
      makan_token(P, TK_SELAIN);
      int dummy = 0;
      n->selain = urai_blokJika(P, &n->n_selain, &dummy);
    }
    makan_token(P, TK_AKHIR);
    return n;
  }
  case TK_SELAMA: {
    makan_token(P, TK_SELAMA);
    Node *cond = parse_expr(P);
    Node *n = node_baru(N_SELAMA, line);
    n->cond = cond;
    n->body = urai_blokKurung(P, &n->n_body);
    return n;
  }
  case TK_ULANG: {
    makan_token(P, TK_ULANG);
    Node *hitungan = parse_expr(P);
    Node *n = node_baru(N_ULANG, line);
    n->left = hitungan;
    n->body = urai_blokKurung(P, &n->n_body);
    return n;
  }
  case TK_PILIH: {
    makan_token(P, TK_PILIH);
    Node *eksp = parse_expr(P);
    Node *n = node_baru(N_PILIH, line);
    n->left = eksp;
    n->n_kasus = 0;
    n->lainnya = NULL;
    n->kasus_val = calloc(MAX_ARGS, sizeof(Node *));
    n->kasus_body = calloc(MAX_ARGS, sizeof(Node *));
    makan_token(P, TK_LBRACE);
    while (pcur(P)->type != TK_RBRACE && pcur(P)->type != TK_EOF) {
      if (pcur(P)->type == TK_KASUS) {
        makan_token(P, TK_KASUS);
        n->kasus_val[n->n_kasus] = parse_expr(P);
        makan_token(P, TK_PANAH);
        n->kasus_body[n->n_kasus] = urai_pernyataan(P);
        n->n_kasus++;
      } else if (pcur(P)->type == TK_SELAIN) {
        makan_token(P, TK_SELAIN);
        makan_token(P, TK_PANAH);
        n->lainnya = urai_pernyataan(P);
      } else {
        makan_token(P, 0);
      }
    }
    makan_token(P, TK_RBRACE);
    return n;
  }
  case TK_COBA: {
    makan_token(P, TK_COBA);
    Node *n = node_baru(N_COBA, line);
    n->body = urai_blokKurung(P, &n->n_body);
    makan_token(P, TK_TANGKAP);
    n->tangkap = urai_blokKurung(P, &n->n_tangkap);
    return n;
  }
  default:
    break;
  }
  if (cur->type == TK_IDENT) {
    TokenType nxt = intip_token(P)->type;
    if (nxt == TK_PLUSEQ || nxt == TK_MINUSEQ || nxt == TK_STAREQ ||
        nxt == TK_SLASHEQ || nxt == TK_PRSNEQ) {
      Token *id = makan_token(P, TK_IDENT);
      Token *op = makan_token(P, nxt);
      Node *val = parse_expr(P);
      Node *n = node_baru(N_ASSIGN_COMPOUND, line);
      n->varname = strdup(id->val);
      strncpy(n->op, op->val, 8);
      n->right = val;
      return n;
    }
    if (nxt == TK_ASSIGN) {
      Token *id = makan_token(P, TK_IDENT);
      makan_token(P, TK_ASSIGN);
      Node *val = parse_expr(P);
      Node *n = node_baru(N_ASSIGN, line);
      n->varname = strdup(id->val);
      n->right = val;
      return n;
    }
  }
  return parse_expr(P);
}

static Node *parse_expr(Parser *P) { return urai_pipa(P); }

static Node *urai_pipa(Parser *P) {
  Node *kiri = urai_logika(P);
  while (pcur(P)->type == TK_PIPA) {
    int line = pcur(P)->line;
    makan_token(P, TK_PIPA);
    Token *fn = makan_token(P, TK_IDENT);
    Node *n = node_baru(N_PIPA, line);
    n->pipa_kiri = kiri;
    n->pipa_fn = strdup(fn->val);
    n->pipa_extra = NULL;
    n->n_pipa_extra = 0;
    if (pcur(P)->type == TK_LPAREN) {
      makan_token(P, TK_LPAREN);
      int cap = 0;
      while (pcur(P)->type != TK_RPAREN && pcur(P)->type != TK_EOF) {
        if (n->n_pipa_extra >= cap) {
          cap = cap ? cap * 2 : 4;
          n->pipa_extra = realloc(n->pipa_extra, sizeof(Node *) * cap);
        }
        n->pipa_extra[n->n_pipa_extra++] = parse_expr(P);
        if (pcur(P)->type == TK_COMMA)
          makan_token(P, TK_COMMA);
      }
      makan_token(P, TK_RPAREN);
    }
    kiri = n;
  }
  return kiri;
}

static Node *urai_logika(Parser *P) {
  Node *kiri = urai_perbandingan(P);
  while (pcur(P)->type == TK_DAN || pcur(P)->type == TK_ATAU) {
    Token *op = makan_token(P, pcur(P)->type);
    Node *n = node_baru(N_BINOP, op->line);
    strncpy(n->op, op->val, 8);
    n->left = kiri;
    n->right = urai_perbandingan(P);
    kiri = n;
  }
  return kiri;
}

static Node *urai_perbandingan(Parser *P) {
  Node *kiri = urai_tambahKurang(P);
  while (pcur(P)->type == TK_EQ || pcur(P)->type == TK_NEQ ||
         pcur(P)->type == TK_LT || pcur(P)->type == TK_GT ||
         pcur(P)->type == TK_LEQ || pcur(P)->type == TK_GEQ) {
    Token *op = makan_token(P, pcur(P)->type);
    Node *n = node_baru(N_BINOP, op->line);
    strncpy(n->op, op->val, 8);
    n->left = kiri;
    n->right = urai_tambahKurang(P);
    kiri = n;
  }
  return kiri;
}

static Node *urai_tambahKurang(Parser *P) {
  Node *kiri = urai_kaliBagi(P);
  while (pcur(P)->type == TK_PLUS || pcur(P)->type == TK_MINUS) {
    Token *op = makan_token(P, pcur(P)->type);
    Node *n = node_baru(N_BINOP, op->line);
    strncpy(n->op, op->val, 8);
    n->left = kiri;
    n->right = urai_kaliBagi(P);
    kiri = n;
  }
  return kiri;
}

static Node *urai_kaliBagi(Parser *P) {
  Node *kiri = urai_uner(P);
  while (pcur(P)->type == TK_BINTANG || pcur(P)->type == TK_SLASH ||
         pcur(P)->type == TK_PERSEN) {
    Token *op = makan_token(P, pcur(P)->type);
    Node *n = node_baru(N_BINOP, op->line);
    strncpy(n->op, op->val, 8);
    n->left = kiri;
    n->right = urai_uner(P);
    kiri = n;
  }
  return kiri;
}

static Node *urai_uner(Parser *P) {
  if (pcur(P)->type == TK_TIDAK) {
    Token *op = makan_token(P, TK_TIDAK);
    Node *n = node_baru(N_UNIOP, op->line);
    strncpy(n->op, "tidak", 8);
    n->left = urai_uner(P);
    return n;
  }
  if (pcur(P)->type == TK_MINUS) {
    Token *op = makan_token(P, TK_MINUS);
    Node *n = node_baru(N_UNIOP, op->line);
    strncpy(n->op, "-", 8);
    n->left = urai_uner(P);
    return n;
  }
  return urai_primer(P);
}

static Node *urai_primer(Parser *P) {
  Token *cur = pcur(P);
  int line = cur->line;
  if (cur->type == TK_NUMBER) {
    makan_token(P, TK_NUMBER);
    Node *n = node_baru(N_LIT_NUM, line);
    n->num = cur->num;
    return n;
  }
  if (cur->type == TK_STRING) {
    makan_token(P, TK_STRING);
    if (ada_interpolasi(cur->val)) {
      Node *n = node_baru(N_STRING_INTERP, line);
      urai_interpolasiString(n, cur->val);
      return n;
    }
    Node *n = node_baru(N_LIT_STR, line);
    n->str = strdup(cur->val);
    return n;
  }
  if (cur->type == TK_BOOL_BENAR) {
    makan_token(P, TK_BOOL_BENAR);
    Node *n = node_baru(N_LIT_BOOL, line);
    n->bval = 1;
    return n;
  }
  if (cur->type == TK_BOOL_SALAH) {
    makan_token(P, TK_BOOL_SALAH);
    Node *n = node_baru(N_LIT_BOOL, line);
    n->bval = 0;
    return n;
  }
  /* N_LIT_NULL sudah ditangani evaluasi, tapi dulu tidak ada kata kunci yang
   menghasilkannya, jadi literal null tidak bisa ditulis. */
  if (cur->type == TK_NULL) {
    makan_token(P, TK_NULL);
    return node_baru(N_LIT_NULL, line);
  }
  if (cur->type == TK_LBRACKET) {
    makan_token(P, TK_LBRACKET);
    Node *n = node_baru(N_ARRAY, line);
    n->elems = NULL;
    n->n_elems = 0;
    int cap = 0;
    while (pcur(P)->type != TK_RBRACKET && pcur(P)->type != TK_EOF) {
      if (n->n_elems >= cap) {
        cap = cap ? cap * 2 : 8;
        n->elems = realloc(n->elems, sizeof(Node *) * cap);
      }
      n->elems[n->n_elems++] = parse_expr(P);
      if (pcur(P)->type == TK_COMMA)
        makan_token(P, TK_COMMA);
    }
    makan_token(P, TK_RBRACKET);
    Node *base = n;
    while (pcur(P)->type == TK_LBRACKET) {
      makan_token(P, TK_LBRACKET);
      Node *idx = parse_expr(P);
      makan_token(P, TK_RBRACKET);
      Node *in = node_baru(N_INDEX, line);
      in->obj = base;
      in->idx = idx;
      base = in;
    }
    return base;
  }
  if (cur->type == TK_LPAREN) {
    makan_token(P, TK_LPAREN);
    Node *n = parse_expr(P);
    makan_token(P, TK_RPAREN);
    return n;
  }
  if (cur->type == TK_IDENT) {
    Token *id = makan_token(P, TK_IDENT);
    if (pcur(P)->type == TK_LPAREN) {
      makan_token(P, TK_LPAREN);
      Node *n = node_baru(N_PANGGIL, line);
      n->fname = strdup(id->val);
      n->args = NULL;
      n->n_args = 0;
      int cap = 0;
      while (pcur(P)->type != TK_RPAREN && pcur(P)->type != TK_EOF) {
        if (n->n_args >= cap) {
          cap = cap ? cap * 2 : 4;
          n->args = realloc(n->args, sizeof(Node *) * cap);
        }
        n->args[n->n_args++] = parse_expr(P);
        if (pcur(P)->type == TK_COMMA)
          makan_token(P, TK_COMMA);
      }
      makan_token(P, TK_RPAREN);
      Node *base = n;
      while (pcur(P)->type == TK_LBRACKET) {
        makan_token(P, TK_LBRACKET);
        Node *idx = parse_expr(P);
        makan_token(P, TK_RBRACKET);
        Node *in = node_baru(N_INDEX, line);
        in->obj = base;
        in->idx = idx;
        base = in;
      }
      return base;
    }
    Node *n = node_baru(N_VAR, line);
    n->str = strdup(id->val);
    Node *base = n;
    while (pcur(P)->type == TK_LBRACKET) {
      makan_token(P, TK_LBRACKET);
      Node *idx = parse_expr(P);
      makan_token(P, TK_RBRACKET);
      Node *in = node_baru(N_INDEX, line);
      in->obj = base;
      in->idx = idx;
      base = in;
    }
    return base;
  }
  loop_galat("Baris %d: Token tak terduga: '%s'", line, cur->val);
  return NULL;
}

static Node *urai_program(Token *tokens, int n_tokens) {
  Parser P;
  P.tokens = tokens;
  P.pos = 0;
  P.n = n_tokens;
  Node *prog = node_baru(N_PROGRAM, 1);
  prog->body = NULL;
  prog->n_body = 0;
  int cap = 0;
  while (pcur(&P)->type != TK_EOF) {
    if (prog->n_body >= cap) {
      cap = cap ? cap * 2 : 16;
      prog->body = realloc(prog->body, sizeof(Node *) * cap);
    }
    prog->body[prog->n_body++] = urai_pernyataan(&P);
  }
  return prog;
}

typedef enum {
  VAL_NULL = 0,
  VAL_NUM,
  VAL_STR,
  VAL_BOOL,
  VAL_ARRAY,
  VAL_FUNC,
  VAL_PRIMA,
  VAL_ENKRIPSI,
  VAL_GANDA,
  VAL_KONEKSI,
} ValType;

typedef struct Val Val;
struct Val {
  ValType type;
  int refs;
  double num;
  char *str;
  int bval;
  Val **arr;
  int arr_n;
  Node *func_node;
  uint64_t prima_kunci;
  unsigned char *enc_data;
  int enc_len;
  char *enc_hex;
  uint64_t enc_seed;
  double ganda_asli;
  char *ganda_enc;
  int kon_fd;
  int kon_tls;
  void *kon_ssl;
  void *kon_ctx;
  char *kon_host;
  int kon_port;
};

static Val *val_kosong(void) {
  Val *v = calloc(1, sizeof(Val));
  v->type = VAL_NULL;
  v->refs = 1;
  return v;
}
static Val *val_angka(double n) {
  Val *v = calloc(1, sizeof(Val));
  v->type = VAL_NUM;
  v->num = n;
  v->refs = 1;
  return v;
}
static Val *val_boolean(int b) {
  Val *v = calloc(1, sizeof(Val));
  v->type = VAL_BOOL;
  v->bval = b;
  v->refs = 1;
  return v;
}
static Val *val_teks(const char *s) {
  Val *v = calloc(1, sizeof(Val));
  v->type = VAL_STR;
  v->str = strdup(s);
  v->refs = 1;
  return v;
}
static Val *val_larik(Val **arr, int n) {
  Val *v = calloc(1, sizeof(Val));
  v->type = VAL_ARRAY;
  v->arr = arr;
  v->arr_n = n;
  v->refs = 1;
  return v;
}
static Val *val_fungsi(Node *fn) {
  Val *v = calloc(1, sizeof(Val));
  v->type = VAL_FUNC;
  v->func_node = fn;
  v->refs = 1;
  return v;
}

static void val_hapus(Val *v) {
  if (!v)
    return;
  if (--v->refs > 0)
    return;
  if (v->str)
    free(v->str);
  if (v->arr) {
    for (int i = 0; i < v->arr_n; i++)
      val_hapus(v->arr[i]);
    free(v->arr);
  }
  if (v->enc_data)
    free(v->enc_data);
  if (v->enc_hex)
    free(v->enc_hex);
  if (v->ganda_enc)
    free(v->ganda_enc);
  if (v->type == VAL_KONEKSI) {
    if (v->kon_ssl) {
      SSL_shutdown((SSL *)v->kon_ssl);
      SSL_free((SSL *)v->kon_ssl);
    }
    if (v->kon_ctx)
      SSL_CTX_free((SSL_CTX *)v->kon_ctx);
    if (v->kon_fd >= 0)
      close(v->kon_fd);
    if (v->kon_host)
      free(v->kon_host);
  }
  free(v);
}

static Val *val_referensi(Val *v) {
  if (v)
    v->refs++;
  return v;
}

static void val_format(Val *v, char *buf, int bufsz) {
  if (!v) {
    snprintf(buf, bufsz, "kosong");
    return;
  }
  switch (v->type) {
  case VAL_NULL:
    snprintf(buf, bufsz, "kosong");
    break;
  case VAL_BOOL:
    snprintf(buf, bufsz, "%s", v->bval ? "benar" : "salah");
    break;
  case VAL_NUM: {
    double n = v->num;
    if (n == (int64_t)n)
      snprintf(buf, bufsz, "%lld", (long long)(int64_t)n);
    else
      snprintf(buf, bufsz, "%g", n);
    break;
  }
  case VAL_STR:
    snprintf(buf, bufsz, "%s", v->str ? v->str : "");
    break;
  case VAL_FUNC:
    snprintf(buf, bufsz, "<fungsi %s>",
             v->func_node ? v->func_node->fname : "?");
    break;
  case VAL_ARRAY: {
    int off = 0;
    off += snprintf(buf + off, bufsz - off, "[");
    for (int i = 0; i < v->arr_n && off < bufsz - 4; i++) {
      if (i)
        off += snprintf(buf + off, bufsz - off, ", ");
      char tmp[256];
      val_format(v->arr[i], tmp, 256);
      off += snprintf(buf + off, bufsz - off, "%s", tmp);
    }
    snprintf(buf + off, bufsz - off, "]");
    break;
  }
  case VAL_PRIMA:
    snprintf(buf, bufsz, "[KunciPrima | kunci=%llu]",
             (unsigned long long)v->prima_kunci);
    break;
  case VAL_ENKRIPSI:
    snprintf(buf, bufsz, "[Terenkripsi | hex=%s | seed=%llu]",
             v->enc_hex ? v->enc_hex : "?", (unsigned long long)v->enc_seed);
    break;
  case VAL_GANDA:
    snprintf(buf, bufsz, "[Ganda | asli=%g | enc=%s]", v->ganda_asli,
             v->ganda_enc ? v->ganda_enc : "?");
    break;
  case VAL_KONEKSI:
    snprintf(buf, bufsz, "[Koneksi | %s:%d | %s | %s]",
             v->kon_host ? v->kon_host : "?", v->kon_port,
             v->kon_tls ? "tls" : "tcp",
             v->kon_fd >= 0 ? "terbuka" : "tertutup");
    break;
  default:
    snprintf(buf, bufsz, "?");
    break;
  }
}

/* Kesamaan nilai untuk ==, != dan 'pilih/kasus'.
   Sebelumnya == hanya membandingkan teks-vs-teks lewat strcmp, selain itu
 L->num == R->num. Boolean hanya mengisi bval (num selalu 0), dan null/larik
 juga num == 0, sehingga: 'benar == salah' -> benar, 'null == 0' -> benar,
'"abc" == 0' -> benar, dan dua larik apa pun dianggap sama.
Aturan baru, KHUSUS di antara tipe dasar (null/angka/teks/bool/larik): tipe
beda -> tidak sama; tipe sama -> bandingkan isinya (larik rekursif). Tipe
khusus (fungsi, kunci_prima, terenkripsi, ganda, koneksi) memakai perilaku
lama supaya kode yang bergantung padanya tidak berubah. */
static int val_tipe_dasar(const Val *v) {
  return v->type == VAL_NULL || v->type == VAL_NUM || v->type == VAL_STR ||
         v->type == VAL_BOOL || v->type == VAL_ARRAY;
}

static int val_sama(const Val *a, const Val *b) {
  if (!val_tipe_dasar(a) || !val_tipe_dasar(b)) {
    if (a->type == VAL_STR && b->type == VAL_STR)
      return strcmp(a->str, b->str) == 0;
    return a->num == b->num; /* perilaku lama untuk tipe khusus */
  }
  if (a->type != b->type)
    return 0;
  switch (a->type) {
  case VAL_NULL:
    return 1;
  case VAL_NUM:
    return a->num == b->num;
  case VAL_STR:
    return strcmp(a->str, b->str) == 0;
  case VAL_BOOL:
    return (a->bval != 0) == (b->bval != 0);
  case VAL_ARRAY:
    if (a->arr_n != b->arr_n)
      return 0;
    for (int i = 0; i < a->arr_n; i++) {
      const Val *x = a->arr[i], *y = b->arr[i];
      if (!x || !y) {
        if (x != y)
          return 0;
        continue;
      }
      if (!val_sama(x, y))
        return 0;
    }
    return 1;
  default:
    return 0;
  }
}

typedef struct Env Env;
struct Env {
  char names[MAX_ENV_VARS][MAX_IDENT];
  Val *vals[MAX_ENV_VARS];
  int n;
  Env *parent;
  /* 1 untuk frame pemanggilan fungsi; dipakai env_deklarasi(). */
  int is_frame;
};

static Env *env_baru(Env *parent) {
  Env *e = calloc(1, sizeof(Env));
  e->parent = parent;
  e->n = 0;
  return e;
}

static Val *env_ambil(Env *e, const char *name) {
  for (; e; e = e->parent)
    for (int i = e->n - 1; i >= 0; i--)
      if (strcmp(e->names[i], name) == 0)
        return e->vals[i];
  loop_galat("Variabel tidak ditemukan: '%s'", name);
  return NULL;
}

static void env_atur(Env *e, const char *name, Val *v) {
  for (Env *cur = e; cur; cur = cur->parent)
    for (int i = cur->n - 1; i >= 0; i--)
      if (strcmp(cur->names[i], name) == 0) {
        val_hapus(cur->vals[i]);
        cur->vals[i] = val_referensi(v);
        return;
      }
  LOOP_ASSERT(e->n < MAX_ENV_VARS, "Terlalu banyak variabel");
  strncpy(e->names[e->n], name, MAX_IDENT);
  e->vals[e->n] = val_referensi(v);
  e->n++;
}

static void env_aturLokal(Env *e, const char *name, Val *v) {
  for (int i = e->n - 1; i >= 0; i--)
    if (strcmp(e->names[i], name) == 0) {
      val_hapus(e->vals[i]);
      e->vals[i] = val_referensi(v);
      return;
    }
  LOOP_ASSERT(e->n < MAX_ENV_VARS, "Terlalu banyak variabel lokal");
  strncpy(e->names[e->n], name, MAX_IDENT);
  e->vals[e->n] = val_referensi(v);
  e->n++;
}

/* Untuk DEKLARASI ('angka x = ..', 'teks/bool/larik x = ..', 'milik x = ..').
   Berbeda dari env_atur (assignment biasa 'x = ..'), pencarian ke atas berhenti
   di frame fungsi: deklarasi di dalam fungsi TIDAK menimpa binding global.
 Tanpa ini 'teks isi = ..' di dalam sebuah fungsi menghapus fungsi global
 isi() (fungsi disimpan sebagai variabel di env global). Deklarasi di blok
 bersarang dalam fungsi tetap menemukan variabel level-fungsi, dan di
 top-level perilakunya sama persis dengan env_atur. */
static void env_deklarasi(Env *e, const char *name, Val *v) {
  for (Env *cur = e; cur; cur = cur->parent) {
    for (int i = cur->n - 1; i >= 0; i--)
      if (strcmp(cur->names[i], name) == 0) {
        val_hapus(cur->vals[i]);
        cur->vals[i] = val_referensi(v);
        return;
      }
    if (cur->is_frame)
      break;
  }
  LOOP_ASSERT(e->n < MAX_ENV_VARS, "Terlalu banyak variabel");
  strncpy(e->names[e->n], name, MAX_IDENT);
  e->vals[e->n] = val_referensi(v);
  e->n++;
}

static void env_hapus(Env *e) {
  for (int i = 0; i < e->n; i++)
    val_hapus(e->vals[i]);
  free(e);
}

static int adalah_prima(uint64_t n) {
  if (n < 2)
    return 0;
  if (n == 2)
    return 1;
  if (n % 2 == 0)
    return 0;
  for (uint64_t i = 3; i * i <= n; i += 2)
    if (n % i == 0)
      return 0;
  return 1;
}

static uint64_t prima_berikutnya(uint64_t n) {
  n++;
  while (!adalah_prima(n))
    n++;
  return n;
}

static int jumlah_faktor_prima(uint64_t n) {
  int total = 0;
  if (n < 2)
    return 0;
  for (uint64_t p = 2; p * p <= n; p++) {
    while (n % p == 0) {
      total++;
      n /= p;
    }
  }
  if (n > 1)
    total++;
  return total;
}

static uint64_t hitung_lapisan(uint64_t n, uint64_t sebelumnya, int is_first) {
  if (n < 2)
    n = 2;
  int jf = jumlah_faktor_prima(n);
  uint64_t raw = (uint64_t)jf * n;
  uint64_t mod;
  if (is_first) {
    mod = prima_berikutnya(n);
    uint64_t hasil = raw % mod;
    if (hasil == 0)
      hasil = (uint64_t)jf * mod;
    return hasil;
  } else {
    mod = sebelumnya > 1 ? sebelumnya : 2;
    uint64_t hasil = raw % mod;
    if (hasil == 0)
      hasil = (uint64_t)jf * prima_berikutnya(mod);
    return hasil;
  }
}

static void xor_bytes(unsigned char *dst, const unsigned char *src, int src_len,
                      const unsigned char *key, int key_len) {
  for (int i = 0; i < src_len; i++)
    dst[i] = src[i] ^ key[i % key_len];
}

static void acak_bytes(unsigned char *data, int len, uint64_t seed) {
  for (int i = len - 1; i > 0; i--) {
    seed = seed * 6364136223846793005ULL + 1442695040888963407ULL;
    int j = (int)(seed >> 33) % (i + 1);
    unsigned char tmp = data[i];
    data[i] = data[j];
    data[j] = tmp;
  }
}

static char *bytes_keHex(const unsigned char *data, int len) {
  char *hex = malloc(len * 2 + 1);
  for (int i = 0; i < len; i++)
    snprintf(hex + i * 2, 3, "%02x", data[i]);
  hex[len * 2] = 0;
  return hex;
}

static int g_kembali = 0;
static Val *g_kembali_v = NULL;
static int g_hentikan = 0;
static int g_lewati = 0;
static int g_error = 0;
static char g_error_msg[MAX_STRING] = {0};

/* Baca seluruh isi FILE* sampai EOF. Aman untuk input yang tidak bisa di-seek
 (pipe, FIFO, /dev/stdin): ftell() di sana mengembalikan -1, dan kode lama
 (malloc(sz + 1); fread(.., sz, ..); kode[sz] = 0) menjadi heap overflow. */
static char *baca_file_penuh(FILE *f) {
  size_t cap = 4096, len = 0, got;
  char *buf = malloc(cap);
  if (!buf) {
    fprintf(stderr, "[LOOP] Kehabisan memori\n");
    exit(1);
  }
  while ((got = fread(buf + len, 1, cap - len - 1, f)) > 0) {
    len += got;
    if (len + 1 >= cap) {
      char *nb = realloc(buf, cap * 2);
      if (!nb) {
        free(buf);
        fprintf(stderr, "[LOOP] Kehabisan memori\n");
        exit(1);
      }
      buf = nb;
      cap *= 2;
    }
  }
  buf[len] = 0;
  return buf;
}

static char g_stdlib_dir[PATH_MAX] = {0};
static char *g_pakai_loaded[64];
static int g_pakai_n_loaded = 0;

static void inisialisasi_dirStdlib(void) {
  const char *override = getenv("LOOP_STDLIB");
  if (override && override[0]) {
    strncpy(g_stdlib_dir, override, PATH_MAX - 1);
    return;
  }
  char exe[PATH_MAX] = {0};
  ssize_t len = readlink("/proc/self/exe", exe, sizeof(exe) - 1);
  if (len <= 0) {
    strncpy(g_stdlib_dir, "Library", PATH_MAX - 1);
    return;
  }
  exe[len] = 0;
  char *dir = dirname(exe);
  snprintf(g_stdlib_dir, PATH_MAX, "%s/Library", dir);
  // di repo, Library ada di sebelah folder seed
  if (access(g_stdlib_dir, F_OK) != 0)
    snprintf(g_stdlib_dir, PATH_MAX, "%s/../Library", dir);
}

static Val *evaluasi(Node *n, Env *env);
static Val *jalankan_kode(const char *kode, Env *env);
static Env *g_global_env = NULL;
static Val *panggil_nilai_fungsi(Val *fv, Val **args, int n_args, int line);

typedef Val *(*BuiltinFn)(Val **args, int n_args, int line);

static Val *bawaan_panjang(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "panjang() butuh 1 argumen");
  if (args[0]->type == VAL_STR)
    return val_angka((double)strlen(args[0]->str));
  if (args[0]->type == VAL_ARRAY)
    return val_angka((double)args[0]->arr_n);
  loop_galat("Baris %d: panjang() tidak bisa untuk tipe ini", line);
  return NULL;
}

static Val *bawaan_jumlah(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_ARRAY, "jumlah() butuh 1 larik");
  double s = 0;
  for (int i = 0; i < args[0]->arr_n; i++)
    s += args[0]->arr[i]->num;
  return val_angka(s);
}

static Val *bawaan_maks(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_ARRAY && args[0]->arr_n > 0,
              "maks() butuh larik isi");
  double m = args[0]->arr[0]->num;
  for (int i = 1; i < args[0]->arr_n; i++)
    if (args[0]->arr[i]->num > m)
      m = args[0]->arr[i]->num;
  return val_angka(m);
}

static Val *bawaan_min(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_ARRAY && args[0]->arr_n > 0,
              "min() butuh larik isi");
  double m = args[0]->arr[0]->num;
  for (int i = 1; i < args[0]->arr_n; i++)
    if (args[0]->arr[i]->num < m)
      m = args[0]->arr[i]->num;
  return val_angka(m);
}

static Val *bawaan_rerata(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_ARRAY && args[0]->arr_n > 0,
              "rerata() butuh larik isi");
  double s = 0;
  for (int i = 0; i < args[0]->arr_n; i++)
    s += args[0]->arr[i]->num;
  return val_angka(s / args[0]->arr_n);
}

static int banding_val(const void *a, const void *b) {
  Val *va = *(Val **)a, *vb = *(Val **)b;
  if (va->num < vb->num)
    return -1;
  if (va->num > vb->num)
    return 1;
  return 0;
}

static Val *bawaan_urut(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_ARRAY, "urut() butuh larik");
  Val **copy = malloc(sizeof(Val *) * args[0]->arr_n);
  for (int i = 0; i < args[0]->arr_n; i++) {
    copy[i] = args[0]->arr[i];
    copy[i]->refs++;
  }
  qsort(copy, args[0]->arr_n, sizeof(Val *), banding_val);
  return val_larik(copy, args[0]->arr_n);
}

static Val *bawaan_balik(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_ARRAY, "balik() butuh larik");
  int sz = args[0]->arr_n;
  Val **copy = malloc(sizeof(Val *) * sz);
  for (int i = 0; i < sz; i++) {
    copy[i] = args[0]->arr[sz - 1 - i];
    copy[i]->refs++;
  }
  return val_larik(copy, sz);
}

static Val *bawaan_angkaTeks(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "angkaTeks() butuh 1 argumen");
  char buf[64];
  double v = args[0]->num;
  if (v == (int64_t)v)
    snprintf(buf, 64, "%lld", (long long)(int64_t)v);
  else
    snprintf(buf, 64, "%g", v);
  return val_teks(buf);
}

static Val *bawaan_teksAngka(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR, "teksAngka() butuh teks");
  return val_angka(atof(args[0]->str));
}

static Val *bawaan_masukan(Val **args, int n, int line) {
  if (n > 0 && args[0]->type == VAL_STR)
    printf("%s", args[0]->str);
  char buf[4096];
  if (!fgets(buf, 4096, stdin))
    buf[0] = 0;
  int len = strlen(buf);
  if (len > 0 && buf[len - 1] == '\n')
    buf[len - 1] = 0;
  return val_teks(buf);
}

static Val *bawaan_tipe(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "tipe() butuh 1 argumen");
  switch (args[0]->type) {
  case VAL_NUM:
    return val_teks("angka");
  case VAL_STR:
    return val_teks("teks");
  case VAL_BOOL:
    return val_teks("bool");
  case VAL_ARRAY:
    return val_teks("larik");
  case VAL_FUNC:
    return val_teks("fungsi");
  case VAL_PRIMA:
    return val_teks("kunci_prima");
  case VAL_ENKRIPSI:
    return val_teks("terenkripsi");
  case VAL_GANDA:
    return val_teks("ganda");
  case VAL_KONEKSI:
    return val_teks("koneksi");
  default:
    return val_teks("kosong");
  }
}

static Val *bawaan_tambah(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2, "tambah() butuh 2 argumen");
  Val *a = args[0], *b = args[1];
  if (a->type == VAL_STR && b->type == VAL_STR) {
    char *s = malloc(strlen(a->str) + strlen(b->str) + 1);
    strcpy(s, a->str);
    strcat(s, b->str);
    Val *r = val_teks(s);
    free(s);
    return r;
  }
  if (a->type == VAL_NUM && b->type == VAL_NUM)
    return val_angka(a->num + b->num);
  if (a->type == VAL_ARRAY) {
    int sz = a->arr_n + 1;
    Val **arr = malloc(sizeof(Val *) * sz);
    for (int i = 0; i < a->arr_n; i++) {
      arr[i] = a->arr[i];
      arr[i]->refs++;
    }
    arr[a->arr_n] = val_referensi(b);
    return val_larik(arr, sz);
  }
  if (a->type == VAL_PRIMA && b->type == VAL_PRIMA) {
    Val *r = calloc(1, sizeof(Val));
    r->type = VAL_PRIMA;
    r->refs = 1;
    r->prima_kunci = a->prima_kunci ^ b->prima_kunci;
    return r;
  }
  char ba[512], bb[512];
  val_format(a, ba, 512);
  val_format(b, bb, 512);
  char *s = malloc(strlen(ba) + strlen(bb) + 1);
  strcpy(s, ba);
  strcat(s, bb);
  Val *r = val_teks(s);
  free(s);
  return r;
}

static Val *bawaan_kodeKarakter(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR, "kodeKarakter() butuh teks");
  unsigned char c =
      (args[0]->str && args[0]->str[0]) ? (unsigned char)args[0]->str[0] : 0;
  return val_angka((double)c);
}

static Val *bawaan_karakter(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_STR && args[1]->type == VAL_NUM,
              "karakter() butuh (teks, indeks)");
  const char *s = args[0]->str ? args[0]->str : "";
  int idx = (int)args[1]->num;
  int len = (int)strlen(s);
  if (idx < 0 || idx >= len)
    return val_teks("");
  char buf[2] = {s[idx], 0};
  return val_teks(buf);
}

static Val *bawaan_bulatkan(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_NUM, "bulatkan() butuh angka");
  double v = args[0]->num;
  return val_angka(v >= 0 ? floor(v + 0.5) : ceil(v - 0.5));
}

static Val *bawaan_irisLarik(Val **args, int n, int line) {
  LOOP_ASSERT(n == 3 && args[0]->type == VAL_ARRAY &&
                  args[1]->type == VAL_NUM && args[2]->type == VAL_NUM,
              "irisLarik() butuh (larik, awal, akhir)");
  Val *arr = args[0];
  int awal = (int)args[1]->num, akhir = (int)args[2]->num;
  if (awal < 0)
    awal = 0;
  if (akhir >= arr->arr_n)
    akhir = arr->arr_n - 1;
  if (akhir < awal - 1) {
    return val_larik(NULL, 0);
  }
  int sz = akhir - awal + 1;
  if (sz <= 0)
    return val_larik(NULL, 0);
  Val **out = malloc(sizeof(Val *) * (size_t)sz);
  for (int i = 0; i < sz; i++)
    out[i] = val_referensi(arr->arr[awal + i]);
  return val_larik(out, sz);
}

static Val *bawaan_lempar(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR,
              "Baris %d: lempar() butuh (pesan teks)", line);
  snprintf(g_error_msg, MAX_STRING, "%s", args[0]->str);
  g_error = 1;
  return val_kosong();
}

static Val *bawaan_bacaFileTeks(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR,
              "bacaFileTeks() butuh path teks");
  FILE *f = fopen(args[0]->str, "rb");
  if (!f)
    return val_teks("");
  fseek(f, 0, SEEK_END);
  long sz = ftell(f);
  fseek(f, 0, SEEK_SET);
  if (sz < 0) {
    fclose(f);
    return val_teks("");
  }
  char *buf = malloc((size_t)sz + 1);
  size_t got = fread(buf, 1, (size_t)sz, f);
  buf[got] = 0;
  fclose(f);
  Val *r = val_teks(buf);
  free(buf);
  return r;
}

static Val *bawaan_tulisFileTeks(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_STR && args[1]->type == VAL_STR,
              "tulisFileTeks() butuh (path, isi)");
  FILE *f = fopen(args[0]->str, "wb");
  if (!f)
    return val_boolean(0);
  fputs(args[1]->str, f);
  fclose(f);
  return val_boolean(1);
}

static Val *bawaan_eksekusi(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR,
              "jalankan() butuh teks perintah");
  int rc = system(args[0]->str);
  if (rc == -1)
    return val_angka(-1);
  if (WIFEXITED(rc))
    return val_angka(WEXITSTATUS(rc));
  return val_angka(-1);
}

static Val *bawaan_syscall(Val **args, int n, int line) {
  // syscall(nomor, a1, a2, a3, a4, a5, a6) -- panggilan kernel MENTAH.
  // Nomor & argumen angka dipakai langsung (sesuai ABI syscall x86-64 Linux).
  // Argumen teks dikirim sebagai alamat buffer mentahnya (char*).
  // AMAN dipakai untuk syscall yang cuma MEMBACA buffer teks (mis. write()).
  // TIDAK AMAN untuk syscall yang MENULIS ke buffer teks (mis. read()) --
  // panjang & pencatatan internal string Loop bisa jadi rusak/tidak sinkron.
  LOOP_ASSERT(n >= 1 && n <= 7 && args[0]->type == VAL_NUM,
              "Baris %d: syscall() butuh (nomor, a1..a6) -- nomor wajib "
              "angka",
              line);
  long a[6] = {0, 0, 0, 0, 0, 0};
  for (int i = 1; i < n; i++) {
    if (args[i]->type == VAL_STR) {
      a[i - 1] = (long)(intptr_t)args[i]->str;
    } else if (args[i]->type == VAL_NUM) {
      a[i - 1] = (long)args[i]->num;
    } else {
      LOOP_ASSERT(0, "Baris %d: syscall() argumen ke-%d harus angka atau teks",
                  line, i + 1);
    }
  }
  long nomor = (long)args[0]->num;
  long hasil = syscall(nomor, a[0], a[1], a[2], a[3], a[4], a[5]);
  return val_angka((double)hasil);
}

static Val *bawaan_gabungTeks(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_ARRAY && args[1]->type == VAL_STR,
              "gabungTeks() butuh (larik, pemisah)");
  Val *arr = args[0];
  const char *sep = args[1]->str;
  size_t seplen = strlen(sep);
  size_t cap = 4096, len = 0;
  char *out = malloc(cap);
  out[0] = 0;
  for (int i = 0; i < arr->arr_n; i++) {
    char tmp[512];
    const char *piece;
    if (arr->arr[i]->type == VAL_STR) {
      piece = arr->arr[i]->str ? arr->arr[i]->str : "";
    } else {
      val_format(arr->arr[i], tmp, sizeof(tmp));
      piece = tmp;
    }
    size_t plen = strlen(piece);
    size_t need = len + plen + (i < arr->arr_n - 1 ? seplen : 0) + 1;
    if (need > cap) {
      while (cap < need)
        cap *= 2;
      out = realloc(out, cap);
    }
    memcpy(out + len, piece, plen);
    len += plen;
    if (i < arr->arr_n - 1) {
      memcpy(out + len, sep, seplen);
      len += seplen;
    }
    out[len] = 0;
  }
  Val *r = val_teks(out);
  free(out);
  return r;
}

static Val *bawaan_cetakTanpaBaris(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "cetakTanpaBaris() butuh 1 argumen");
  if (args[0]->type == VAL_STR) {
    printf("%s", args[0]->str ? args[0]->str : "");
  } else {
    char buf[65536];
    val_format(args[0], buf, sizeof(buf));
    printf("%s", buf);
  }
  return val_kosong();
}

static Val *bawaan_gabung(Val **args, int n, int line) {
  LOOP_ASSERT(n >= 1, "gabung() butuh minimal 1 argumen");
  // gabung(larik, teks) = sambung elemen jadi teks
  if (n == 2 && args[0]->type == VAL_ARRAY && args[1]->type == VAL_STR) {
    const char *sep = args[1]->str ? args[1]->str : "";
    char *out = calloc(1, 1);
    size_t len = 0;
    for (int i = 0; i < args[0]->arr_n; i++) {
      char tmp[MAX_STRING];
      Val *e = args[0]->arr[i];
      const char *t = tmp;
      if (e->type == VAL_STR)
        t = e->str ? e->str : "";
      else
        val_format(e, tmp, MAX_STRING);
      size_t tl = strlen(t), sl = i ? strlen(sep) : 0;
      out = realloc(out, len + sl + tl + 1);
      memcpy(out + len, sep, sl);
      memcpy(out + len + sl, t, tl);
      len += sl + tl;
      out[len] = 0;
    }
    Val *r = val_teks(out);
    free(out);
    return r;
  }
  Val **arr = malloc(sizeof(Val *) * n);
  for (int i = 0; i < n; i++)
    arr[i] = val_referensi(args[i]);
  Val *v = val_larik(arr, n);
  v->type = VAL_ARRAY;
  return v;
}

static Val *bawaan_prima(Val **args, int n, int line) {
  LOOP_ASSERT(n >= 1, "prima() butuh minimal 1 argumen");
  uint64_t sebelumnya = 0;
  uint64_t prod = 1;
  uint64_t mod_prima = 1;
  for (int i = 0; i < n; i++) {
    uint64_t ni = (uint64_t)fabs(args[i]->num);
    if (ni < 2)
      ni = 2;
    uint64_t L = hitung_lapisan(ni, sebelumnya, i == 0);
    sebelumnya = L;
    prod *= L;
    mod_prima *= prima_berikutnya(ni);
  }
  uint64_t kunci = mod_prima > 0 ? prod % mod_prima : prod;
  if (kunci == 0)
    kunci = prod + n;
  Val *v = calloc(1, sizeof(Val));
  v->type = VAL_PRIMA;
  v->refs = 1;
  v->prima_kunci = kunci;
  return v;
}

static Val *bawaan_acak(Val **args, int n, int line) {
  LOOP_ASSERT(n >= 1, "acak() butuh minimal 1 argumen");
  char tmp[MAX_STRING];
  val_format(args[0], tmp, MAX_STRING);
  unsigned char *data = (unsigned char *)tmp;
  int dlen = strlen(tmp);
  uint64_t seed;
  unsigned char kbuf[8];
  int klen;
  if (n >= 2 && args[1]->type == VAL_PRIMA) {
    seed = args[1]->prima_kunci;
    for (int i = 0; i < 8; i++)
      kbuf[7 - i] = (seed >> (i * 8)) & 0xFF;
    klen = 8;
  } else if (n >= 2) {
    char kb[256];
    val_format(args[1], kb, 256);
    klen = strlen(kb);
    if (klen > 8)
      klen = 8;
    memcpy(kbuf, kb, klen);
    seed = 0;
    for (int i = 0; i < klen; i++)
      seed = seed * 256 + kbuf[i];
  } else {
    seed = (uint64_t)time(NULL);
    for (int i = 0; i < 8; i++)
      kbuf[7 - i] = (seed >> (i * 8)) & 0xFF;
    klen = 8;
  }
  unsigned char *out = malloc(dlen);
  memcpy(out, data, dlen);
  acak_bytes(out, dlen, seed);
  xor_bytes(out, out, dlen, kbuf, klen);
  if (n >= 3 && args[2]->type == VAL_NUM) {
    uint64_t pv = (uint64_t)args[2]->num;
    LOOP_ASSERT(adalah_prima(pv),
                "Baris %d: acak() arg ke-3 harus prima, dapat %llu", line,
                (unsigned long long)pv);
    unsigned char pb[8];
    int plen = 0;
    uint64_t tmp2 = pv;
    while (tmp2 > 0) {
      pb[plen++] = tmp2 & 0xFF;
      tmp2 >>= 8;
    }
    xor_bytes(out, out, dlen, pb, plen);
  }
  char *hex = bytes_keHex(out, dlen);
  Val *v = calloc(1, sizeof(Val));
  v->type = VAL_ENKRIPSI;
  v->refs = 1;
  v->enc_data = out;
  v->enc_len = dlen;
  v->enc_hex = hex;
  v->enc_seed = seed;
  return v;
}

static Val *bawaan_ganda(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "ganda() butuh 1 argumen");
  double asli = args[0]->num;
  Val *karg[1] = {val_angka(fabs(asli) < 2 ? 2 : fabs(asli))};
  Val *kunci = bawaan_prima(karg, 1, line);
  val_hapus(karg[0]);
  char src[64];
  snprintf(src, 64, "%g", asli);
  unsigned char kbuf[8];
  uint64_t k = kunci->prima_kunci;
  for (int i = 0; i < 8; i++)
    kbuf[7 - i] = (k >> (i * 8)) & 0xFF;
  unsigned char out[64];
  int slen = strlen(src);
  xor_bytes(out, (unsigned char *)src, slen, kbuf, 8);
  val_hapus(kunci);
  char *hex = bytes_keHex(out, slen);
  Val *v = calloc(1, sizeof(Val));
  v->type = VAL_GANDA;
  v->refs = 1;
  v->ganda_asli = asli;
  v->ganda_enc = hex;
  return v;
}

static int net_tcpSambung(const char *host, int port) {
  char portstr[16];
  snprintf(portstr, sizeof(portstr), "%d", port);
  struct addrinfo hints, *res, *rp;
  memset(&hints, 0, sizeof(hints));
  hints.ai_family = AF_UNSPEC;
  hints.ai_socktype = SOCK_STREAM;
  if (getaddrinfo(host, portstr, &hints, &res) != 0)
    return -1;
  int fd = -1;
  for (rp = res; rp != NULL; rp = rp->ai_next) {
    fd = socket(rp->ai_family, rp->ai_socktype, rp->ai_protocol);
    if (fd < 0)
      continue;
    if (connect(fd, rp->ai_addr, rp->ai_addrlen) == 0)
      break;
    close(fd);
    fd = -1;
  }
  freeaddrinfo(res);
  return fd;
}

static int net_parse_url(const char *url, char *skema, char *host, int *port,
                         char *path) {
  skema[0] = 0;
  host[0] = 0;
  path[0] = 0;
  *port = 0;
  const char *p = strstr(url, "://");
  const char *rest;
  if (p) {
    int slen = (int)(p - url);
    if (slen >= 16)
      slen = 15;
    memcpy(skema, url, slen);
    skema[slen] = 0;
    rest = p + 3;
  } else {
    strcpy(skema, "http");
    rest = url;
  }
  const char *slash = strchr(rest, '/');
  const char *hostend = slash ? slash : rest + strlen(rest);
  char hostport[512];
  int hlen = (int)(hostend - rest);
  if (hlen >= (int)sizeof(hostport))
    hlen = (int)sizeof(hostport) - 1;
  memcpy(hostport, rest, hlen);
  hostport[hlen] = 0;
  char *colon = strchr(hostport, ':');
  if (colon) {
    *colon = 0;
    *port = atoi(colon + 1);
  }
  strncpy(host, hostport, 255);
  host[255] = 0;
  if (*port == 0)
    *port = (strcmp(skema, "https") == 0) ? 443 : 80;
  if (slash) {
    strncpy(path, slash, MAX_STRING - 1);
    path[MAX_STRING - 1] = 0;
  } else
    strcpy(path, "/");
  return 1;
}

static Val *net_make_koneksi(int fd, int tls, void *ssl, void *ctx,
                             const char *host, int port) {
  Val *v = calloc(1, sizeof(Val));
  v->type = VAL_KONEKSI;
  v->refs = 1;
  v->kon_fd = fd;
  v->kon_tls = tls;
  v->kon_ssl = ssl;
  v->kon_ctx = ctx;
  v->kon_host = strdup(host ? host : "");
  v->kon_port = port;
  return v;
}

static Val *bawaan_sambung(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_STR && args[1]->type == VAL_NUM,
              "sambung() butuh (host, port)");
  int port = (int)args[1]->num;
  int fd = net_tcpSambung(args[0]->str, port);
  LOOP_ASSERT(fd >= 0, "Baris %d: sambung() gagal konek ke %s:%d", line,
              args[0]->str, port);
  return net_make_koneksi(fd, 0, NULL, NULL, args[0]->str, port);
}

// File PEM tambahan dari tlsPercaya()
static char *tls_percaya[16];
static int tls_npercaya = 0;

// Jabat tangan TLS dengan sertifikat server yang selalu diverifikasi: rantainya harus sampai ke CA
// yang dipercaya sistem dan namanya harus cocok. Gagal = NULL, alasannya ditulis ke 'sebab'.
static SSL *tls_buka(int fd, const char *host, SSL_CTX **out, char *sebab,
                     size_t nsebab) {
  *out = NULL;
  snprintf(sebab, nsebab, "handshake gagal");
  SSL_CTX *ctx = SSL_CTX_new(TLS_client_method());
  if (!ctx)
    return NULL;
  SSL *ssl = NULL;
  SSL_CTX_set_min_proto_version(ctx, TLS1_2_VERSION);
  SSL_CTX_set_verify(ctx, SSL_VERIFY_PEER, NULL);
  // SSL_CERT_FILE dan SSL_CERT_DIR ikut dibaca oleh OpenSSL di sini
  if (SSL_CTX_set_default_verify_paths(ctx) != 1)
    goto gagal;
  for (int i = 0; i < tls_npercaya; i++)
    if (SSL_CTX_load_verify_locations(ctx, tls_percaya[i], NULL) != 1)
      goto gagal;
  ssl = SSL_new(ctx);
  if (!ssl)
    goto gagal;
  X509_VERIFY_PARAM *vp = SSL_get0_param(ssl);
  X509_VERIFY_PARAM_set_hostflags(vp, X509_CHECK_FLAG_NO_PARTIAL_WILDCARDS |
                                          X509_CHECK_FLAG_NEVER_CHECK_SUBJECT);
  struct in_addr ip;
  if (inet_pton(AF_INET, host, &ip) == 1) {
    if (X509_VERIFY_PARAM_set1_ip_asc(vp, host) != 1)
      goto gagal;
  } else {
    if (X509_VERIFY_PARAM_set1_host(vp, host, 0) != 1)
      goto gagal;
    SSL_set_tlsext_host_name(ssl, host);
  }
  SSL_set_fd(ssl, fd);
  if (SSL_connect(ssl) != 1) {
    long v = SSL_get_verify_result(ssl);
    if (v != X509_V_OK)
      snprintf(sebab, nsebab, "sertifikat ditolak: %s",
               X509_verify_cert_error_string(v));
    goto gagal;
  }
  *out = ctx;
  return ssl;
gagal:
  if (ssl)
    SSL_free(ssl);
  SSL_CTX_free(ctx);
  return NULL;
}

static Val *bawaan_tlsPercaya(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR, "tlsPercaya() butuh (path)");
  LOOP_ASSERT(tls_npercaya < 16, "Baris %d: tlsPercaya() terlalu banyak file",
              line);
  FILE *f = fopen(args[0]->str, "r");
  int jumlah = 0;
  if (f) {
    X509 *x;
    while ((x = PEM_read_X509(f, NULL, NULL, NULL))) {
      X509_free(x);
      jumlah++;
    }
    ERR_clear_error();
    fclose(f);
  }
  LOOP_ASSERT(jumlah > 0, "Baris %d: tlsPercaya(): tidak ada sertifikat di '%s'",
              line, args[0]->str);
  tls_percaya[tls_npercaya++] = strdup(args[0]->str);
  return val_angka(jumlah);
}

static Val *bawaan_tlsSambung(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_STR && args[1]->type == VAL_NUM,
              "tlsSambung() butuh (host, port)");
  int port = (int)args[1]->num;
  int fd = net_tcpSambung(args[0]->str, port);
  LOOP_ASSERT(fd >= 0, "Baris %d: tlsSambung() gagal konek ke %s:%d", line,
              args[0]->str, port);
  SSL_CTX *ctx;
  char sebab[256];
  SSL *ssl = tls_buka(fd, args[0]->str, &ctx, sebab, sizeof(sebab));
  if (!ssl) {
    close(fd);
    loop_galat("Baris %d: tlsSambung() ke %s:%d gagal: %s", line, args[0]->str,
               port, sebab);
  }
  return net_make_koneksi(fd, 1, ssl, ctx, args[0]->str, port);
}

static Val *bawaan_kirim(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_KONEKSI,
              "kirim() butuh (koneksi, data)");
  Val *kon = args[0];
  LOOP_ASSERT(kon->kon_fd >= 0, "Baris %d: kirim() koneksi sudah tertutup",
              line);
  char buf[MAX_STRING];
  const char *data;
  int len;
  if (args[1]->type == VAL_STR) {
    data = args[1]->str ? args[1]->str : "";
    len = (int)strlen(data);
  } else {
    val_format(args[1], buf, sizeof(buf));
    data = buf;
    len = (int)strlen(buf);
  }
  int sent = kon->kon_tls ? SSL_write((SSL *)kon->kon_ssl, data, len)
                          : (int)send(kon->kon_fd, data, len, 0);
  LOOP_ASSERT(sent >= 0, "Baris %d: kirim() gagal mengirim data", line);
  return val_angka((double)sent);
}

static Val *bawaan_terima(Val **args, int n, int line) {
  LOOP_ASSERT(n >= 1 && args[0]->type == VAL_KONEKSI,
              "terima() butuh (koneksi, [maks])");
  Val *kon = args[0];
  LOOP_ASSERT(kon->kon_fd >= 0, "Baris %d: terima() koneksi sudah tertutup",
              line);
  int maks = (n >= 2 && args[1]->type == VAL_NUM) ? (int)args[1]->num : 4096;
  if (maks <= 0)
    maks = 4096;
  if (maks > 65536)
    maks = 65536;
  char *buf = malloc(maks + 1);
  int got = kon->kon_tls ? SSL_read((SSL *)kon->kon_ssl, buf, maks)
                         : (int)recv(kon->kon_fd, buf, maks, 0);
  if (got < 0)
    got = 0;
  buf[got] = 0;
  Val *r = val_teks(buf);
  free(buf);
  return r;
}

static Val *bawaan_tutupKoneksi(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_KONEKSI,
              "tutupKoneksi() butuh (koneksi)");
  Val *kon = args[0];
  if (kon->kon_ssl) {
    SSL_shutdown((SSL *)kon->kon_ssl);
    SSL_free((SSL *)kon->kon_ssl);
    kon->kon_ssl = NULL;
  }
  if (kon->kon_ctx) {
    SSL_CTX_free((SSL_CTX *)kon->kon_ctx);
    kon->kon_ctx = NULL;
  }
  if (kon->kon_fd >= 0) {
    close(kon->kon_fd);
    kon->kon_fd = -1;
  }
  return val_kosong();
}

// Transfer-Encoding: chunked -> isi potongan disambung di tempat.
// Hasilnya 0 bila potongan penutup (berukuran 0) tidak ada.
static int lepas_chunk(char *s) {
  size_t n = strlen(s), r = 0, w = 0;
  int lengkap = 0;
  while (r < n) {
    char *sisa;
    unsigned long uk = strtoul(s + r, &sisa, 16);
    if (sisa != s + r && uk == 0)
      lengkap = 1;
    if (sisa == s + r || uk == 0)
      break;
    char *nl = strchr(sisa, '\n');
    if (!nl)
      break;
    r = (size_t)(nl - s) + 1;
    if (uk > n - r)
      break;
    memmove(s + w, s + r, uk);
    w += uk;
    r += uk + 2;
  }
  s[w] = 0;
  return lengkap;
}

static char *net_httpAmbil(const char *url, int line, char *out_host) {
  char skema[16], host[256], path[MAX_STRING];
  int port;
  // spasi dan karakter kendali (CR, LF) bisa menyelipkan kepala atau permintaan tambahan
  for (const unsigned char *u = (const unsigned char *)url; *u; u++)
    LOOP_ASSERT(*u > 32 && *u != 127,
                "Baris %d: ambil(): url berisi spasi atau karakter kendali", line);
  net_parse_url(url, skema, host, &port, path);
  for (char *k = skema; *k; k++)
    *k = (char)tolower((unsigned char)*k);
  LOOP_ASSERT(strcmp(skema, "http") == 0 || strcmp(skema, "https") == 0,
              "Baris %d: ambil(): url harus diawali http:// atau https://", line);
  LOOP_ASSERT(port > 0 && port < 65536 && host[0] && !strchr(host, '@'),
              "Baris %d: ambil(): host atau port tidak sah", line);
  int tls = (strcmp(skema, "https") == 0);
  if (out_host)
    strncpy(out_host, host, 255);
  int fd = net_tcpSambung(host, port);
  LOOP_ASSERT(fd >= 0, "Baris %d: ambil()/telusuri() gagal konek ke %s:%d",
              line, host, port);
  SSL_CTX *ctx = NULL;
  SSL *ssl = NULL;
  if (tls) {
    char sebab[256];
    ssl = tls_buka(fd, host, &ctx, sebab, sizeof(sebab));
    if (!ssl) {
      close(fd);
      loop_galat("Baris %d: ambil()/telusuri() ke %s gagal: %s", line, host,
                 sebab);
    }
  }
  char req[MAX_STRING];
  snprintf(req, sizeof(req),
           "GET %s HTTP/1.1\r\nHost: %s\r\nUser-Agent: Loop/%s\r\nConnection: "
           "close\r\n\r\n",
           path, host, LOOP_VERSI);
  int rlen = (int)strlen(req);
  if (tls)
    SSL_write(ssl, req, rlen);
  else
    send(fd, req, rlen, 0);
  size_t cap = 65536, len = 0;
  char *out = malloc(cap);
  char chunk[4096];
  int got;
  while ((got = tls ? SSL_read(ssl, chunk, sizeof(chunk))
                    : (int)recv(fd, chunk, sizeof(chunk), 0)) > 0) {
    if (len + (size_t)got > 104857600) {
      free(out);
      if (ssl)
        SSL_free(ssl);
      if (ctx)
        SSL_CTX_free(ctx);
      close(fd);
      loop_galat("Baris %d: ambil(): jawaban dari %s lebih dari 100 MB", line, host);
    }
    if (len + (size_t)got + 1 > cap) {
      while (len + (size_t)got + 1 > cap)
        cap *= 2;
      out = realloc(out, cap);
    }
    memcpy(out + len, chunk, got);
    len += got;
  }
  out[len] = 0;
  // putus tanpa close_notify: jawabannya mungkin dipotong di tengah jalan
  int terpotong = ssl && SSL_get_error(ssl, got) != SSL_ERROR_ZERO_RETURN;
  if (ssl) {
    if (!terpotong)
      SSL_shutdown(ssl);
    SSL_free(ssl);
  }
  if (ctx)
    SSL_CTX_free(ctx);
  close(fd);
  char *body = strstr(out, "\r\n\r\n");
  if (body) {
    int chunked = 0;
    for (char *h = out; h < body; h++)
      if (strncasecmp(h, "\r\ncontent-length:", 17) == 0)
        terpotong = len - (size_t)(body + 4 - out) <
                    strtoull(h + 17, NULL, 10);
    for (char *h = out; h < body; h++)
      if (strncasecmp(h, "\r\ntransfer-encoding:", 20) == 0) {
        char *e = strstr(h + 2, "\r\n");
        for (char *v = h + 20; e && v + 7 <= e; v++)
          if (strncasecmp(v, "chunked", 7) == 0)
            chunked = 1;
      }
    body += 4;
    memmove(out, body, strlen(body) + 1);
    if (chunked)
      terpotong = !lepas_chunk(out);
  }
  if (terpotong) {
    free(out);
    loop_galat("Baris %d: ambil()/telusuri(): jawaban dari %s terpotong", line,
               host);
  }
  return out;
}

static Val *bawaan_ambil(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR, "ambil() butuh (url)");
  char *body = net_httpAmbil(args[0]->str, line, NULL);
  Val *r = val_teks(body);
  free(body);
  return r;
}

static Val *bawaan_telusuri(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 || n == 2, "telusuri() butuh (url) atau (url, kedalaman)");
  LOOP_ASSERT(args[0]->type == VAL_STR,
              "telusuri(): argumen pertama harus teks (url)");
  int max_depth = 0;
  if (n == 2) {
    LOOP_ASSERT(args[1]->type == VAL_NUM, "telusuri(): kedalaman harus angka");
    max_depth = (int)args[1]->num;
    if (max_depth < 0)
      max_depth = 0;
    if (max_depth > 5)
      max_depth = 5;
  }
  char host[256];
  char *body = net_httpAmbil(args[0]->str, line, host);
  if (!body)
    return val_larik(NULL, 0);
  Val **links = malloc(sizeof(Val *) * MAX_ARRAY);
  int nlinks = 0;
  const char *p = body;
  while ((p = strstr(p, "href=")) != NULL && nlinks < MAX_ARRAY) {
    p += 5;
    char quote = *p;
    if (quote != '"' && quote != '\'') {
      continue;
    }
    p++;
    const char *end = strchr(p, quote);
    if (!end)
      break;
    int llen = (int)(end - p);
    if (llen > 0 && llen < MAX_STRING) {
      char buf[MAX_STRING];
      memcpy(buf, p, llen);
      buf[llen] = 0;
      links[nlinks++] = val_teks(buf);
    }
    p = end + 1;
  }
  free(body);
  if (nlinks == 0) {
    free(links);
    return val_larik(NULL, 0);
  }
  return val_larik(links, nlinks);
}

static Val *bawaan_tambahFileTeks(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_STR && args[1]->type == VAL_STR,
              "tambahFileTeks() butuh (path, isi)");
  FILE *f = fopen(args[0]->str, "ab");
  if (!f)
    return val_boolean(0);
  fputs(args[1]->str, f);
  fclose(f);
  return val_boolean(1);
}

static Val *bawaan_appendFile(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_STR,
              "appendFile() butuh (path, isi)");
  FILE *f = fopen(args[0]->str, "ab");
  if (!f)
    return val_boolean(0);
  if (args[1]->type == VAL_STR) {
    fputs(args[1]->str, f);
  } else {
    char buf[65536];
    val_format(args[1], buf, sizeof(buf));
    fputs(buf, f);
  }
  fclose(f);
  return val_boolean(1);
}

static Val *bawaan_tulis(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "tulis() butuh 1 argumen");
  if (args[0]->type == VAL_STR)
    printf("%s", args[0]->str ? args[0]->str : "");
  else {
    char buf[65536];
    val_format(args[0], buf, sizeof(buf));
    printf("%s", buf);
  }
  return val_kosong();
}

static Val *bawaan_tulisInline(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "tulisInline() butuh 1 argumen");
  if (args[0]->type == VAL_STR)
    printf("%s", args[0]->str ? args[0]->str : "");
  else {
    char buf[65536];
    val_format(args[0], buf, sizeof(buf));
    printf("%s", buf);
  }
  fflush(stdout);
  return val_kosong();
}

static Val *bawaan_tulisStderr(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "tulisStderr() butuh 1 argumen");
  if (args[0]->type == VAL_STR)
    fprintf(stderr, "%s\n", args[0]->str ? args[0]->str : "");
  else {
    char buf[65536];
    val_format(args[0], buf, sizeof(buf));
    fprintf(stderr, "%s\n", buf);
  }
  return val_kosong();
}

static Val *bawaan_tulisError(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "tulisError() butuh 1 argumen");
  if (args[0]->type == VAL_STR)
    fprintf(stderr, "[error] %s\n", args[0]->str ? args[0]->str : "");
  else {
    char buf[65536];
    val_format(args[0], buf, sizeof(buf));
    fprintf(stderr, "[error] %s\n", buf);
  }
  return val_kosong();
}

static Val *bawaan_barisBaru(Val **args, int n, int line) {
  printf("\n");
  return val_kosong();
}

static Val *bawaan_waktumilisdetik(Val **args, int n, int line) {
  struct timespec ts;
  clock_gettime(CLOCK_REALTIME, &ts);
  double ms = (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec / 1000000.0;
  return val_angka(ms);
}

static Val *bawaan_waktuSekarang(Val **args, int n, int line) {
  return val_angka((double)time(NULL));
}

static Val *bawaan_waktuISO(Val **args, int n, int line) {
  time_t t = time(NULL);
  struct tm tmv;
  gmtime_r(&t, &tmv);
  char buf[64];
  strftime(buf, sizeof(buf), "%Y-%m-%dT%H:%M:%SZ", &tmv);
  return val_teks(buf);
}

static Val *bawaan_tidur(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_NUM,
              "tidur() butuh angka (milidetik)");
  long ms = (long)args[0]->num;
  if (ms > 0)
    usleep((useconds_t)(ms * 1000));
  return val_kosong();
}

static Val *bawaan_keAngka(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "keAngka() butuh 1 argumen");
  if (args[0]->type == VAL_NUM)
    return val_angka(args[0]->num);
  if (args[0]->type == VAL_BOOL)
    return val_angka(args[0]->bval ? 1 : 0);
  if (args[0]->type == VAL_STR)
    return val_angka(atof(args[0]->str ? args[0]->str : ""));
  loop_galat("Baris %d: keAngka() tidak bisa untuk tipe ini", line);
  return NULL;
}

static Val *bawaan_keDesimal(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "keDesimal() butuh 1 argumen");
  if (args[0]->type == VAL_NUM)
    return val_angka(args[0]->num);
  if (args[0]->type == VAL_STR)
    return val_angka(atof(args[0]->str ? args[0]->str : ""));
  loop_galat("Baris %d: keDesimal() tidak bisa untuk tipe ini", line);
  return NULL;
}

static Val *bawaan_keTeks(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "keTeks() butuh 1 argumen");
  char buf[65536];
  val_format(args[0], buf, sizeof(buf));
  return val_teks(buf);
}

static Val *bawaan_dariKode(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_NUM, "dariKode() butuh angka");
  char buf[2] = {(char)(int)args[0]->num, 0};
  return val_teks(buf);
}

static Val *bawaan_potong(Val **args, int n, int line) {
  LOOP_ASSERT(n >= 2 && args[0]->type == VAL_STR && args[1]->type == VAL_NUM,
              "potong() butuh (teks, awal[, panjang])");
  const char *s = args[0]->str ? args[0]->str : "";
  int len = (int)strlen(s);
  int awal = (int)args[1]->num;
  if (awal < 0)
    awal = len + awal;
  if (awal < 0)
    awal = 0;
  int ambil =
      (n >= 3 && args[2]->type == VAL_NUM) ? (int)args[2]->num : (len - awal);
  if (awal >= len || ambil <= 0)
    return val_teks("");
  if (awal + ambil > len)
    ambil = len - awal;
  char *buf = malloc((size_t)ambil + 1);
  memcpy(buf, s + awal, (size_t)ambil);
  buf[ambil] = 0;
  Val *r = val_teks(buf);
  free(buf);
  return r;
}

static Val *bawaan_cariTeks(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_STR && args[1]->type == VAL_STR,
              "cariTeks() butuh (teks, cari)");
  const char *hay = args[0]->str ? args[0]->str : "";
  const char *needle = args[1]->str ? args[1]->str : "";
  const char *p = strstr(hay, needle);
  return val_angka(p ? (double)(p - hay) : -1);
}

static Val *bawaan_gantiTeks(Val **args, int n, int line) {
  LOOP_ASSERT(n == 3 && args[0]->type == VAL_STR && args[1]->type == VAL_STR &&
                  args[2]->type == VAL_STR,
              "gantiTeks() butuh (teks, cari, ganti)");
  const char *s = args[0]->str ? args[0]->str : "";
  const char *cari = args[1]->str ? args[1]->str : "";
  const char *ganti = args[2]->str ? args[2]->str : "";
  size_t cari_len = strlen(cari);
  if (cari_len == 0)
    return val_teks(s);
  size_t cap = strlen(s) + 1, len = 0;
  char *out = malloc(cap);
  out[0] = 0;
  const char *cur = s;
  while (*cur) {
    const char *p = strstr(cur, cari);
    if (!p) {
      size_t rest = strlen(cur);
      if (len + rest + 1 > cap) {
        cap = len + rest + 1;
        out = realloc(out, cap);
      }
      memcpy(out + len, cur, rest);
      len += rest;
      out[len] = 0;
      break;
    }
    size_t pre = (size_t)(p - cur);
    size_t ganti_len = strlen(ganti);
    if (len + pre + ganti_len + 1 > cap) {
      cap = (len + pre + ganti_len + 1) * 2;
      out = realloc(out, cap);
    }
    memcpy(out + len, cur, pre);
    len += pre;
    memcpy(out + len, ganti, ganti_len);
    len += ganti_len;
    out[len] = 0;
    cur = p + cari_len;
  }
  Val *r = val_teks(out);
  free(out);
  return r;
}

static Val *bawaan_hurufBesar(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR, "hurufBesar() butuh teks");
  char *s = strdup(args[0]->str ? args[0]->str : "");
  for (char *p = s; *p; p++)
    *p = (char)toupper((unsigned char)*p);
  Val *r = val_teks(s);
  free(s);
  return r;
}

static Val *bawaan_hurufKecil(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR, "hurufKecil() butuh teks");
  char *s = strdup(args[0]->str ? args[0]->str : "");
  for (char *p = s; *p; p++)
    *p = (char)tolower((unsigned char)*p);
  Val *r = val_teks(s);
  free(s);
  return r;
}

static Val *bawaan_pisah(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_STR && args[1]->type == VAL_STR,
              "pisah() butuh (teks, pemisah)");
  const char *s = args[0]->str ? args[0]->str : "";
  const char *sep = args[1]->str ? args[1]->str : "";
  size_t sep_len = strlen(sep);
  int cap = 8, cnt = 0;
  Val **out = malloc(sizeof(Val *) * cap);
  if (sep_len == 0) {
    int len = (int)strlen(s);
    for (int i = 0; i < len; i++) {
      if (cnt >= cap) {
        cap *= 2;
        out = realloc(out, sizeof(Val *) * cap);
      }
      char buf[2] = {s[i], 0};
      out[cnt++] = val_teks(buf);
    }
    return val_larik(out, cnt);
  }
  const char *cur = s;
  for (;;) {
    const char *p = strstr(cur, sep);
    if (cnt >= cap) {
      cap *= 2;
      out = realloc(out, sizeof(Val *) * cap);
    }
    if (!p) {
      out[cnt++] = val_teks(cur);
      break;
    }
    size_t plen = (size_t)(p - cur);
    char *piece = malloc(plen + 1);
    memcpy(piece, cur, plen);
    piece[plen] = 0;
    out[cnt++] = val_teks(piece);
    free(piece);
    cur = p + sep_len;
  }
  return val_larik(out, cnt);
}

static Val *bawaan_trimTeks(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR, "trimTeks() butuh teks");
  const char *s = args[0]->str ? args[0]->str : "";
  int a = 0, b = (int)strlen(s) - 1;
  while (a <= b && isspace((unsigned char)s[a]))
    a++;
  while (b >= a && isspace((unsigned char)s[b]))
    b--;
  int len = b - a + 1;
  if (len < 0)
    len = 0;
  char *buf = malloc((size_t)len + 1);
  memcpy(buf, s + a, (size_t)len);
  buf[len] = 0;
  Val *r = val_teks(buf);
  free(buf);
  return r;
}

static Val *bawaan_mulaiDengan(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_STR && args[1]->type == VAL_STR,
              "mulaiDengan() butuh (teks, awalan)");
  const char *s = args[0]->str ? args[0]->str : "";
  const char *p = args[1]->str ? args[1]->str : "";
  return val_boolean(strncmp(s, p, strlen(p)) == 0);
}

static Val *bawaan_akhiriDengan(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_STR && args[1]->type == VAL_STR,
              "akhiriDengan() butuh (teks, akhiran)");
  const char *s = args[0]->str ? args[0]->str : "";
  const char *p = args[1]->str ? args[1]->str : "";
  size_t sl = strlen(s), pl = strlen(p);
  if (pl > sl)
    return val_boolean(0);
  return val_boolean(strcmp(s + (sl - pl), p) == 0);
}

static Val *bawaan_regexCocok(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_STR && args[1]->type == VAL_STR,
              "regexCocok() butuh (teks, pola)");
  regex_t re;
  if (regcomp(&re, args[1]->str, REG_EXTENDED) != 0)
    loop_galat("Baris %d: regexCocok() pola tidak valid", line);
  int rc = regexec(&re, args[0]->str ? args[0]->str : "", 0, NULL, 0);
  regfree(&re);
  return val_boolean(rc == 0);
}

static Val *bawaan_regexGanti(Val **args, int n, int line) {
  LOOP_ASSERT(n == 3 && args[0]->type == VAL_STR && args[1]->type == VAL_STR &&
                  args[2]->type == VAL_STR,
              "regexGanti() butuh (teks, pola, ganti)");
  regex_t re;
  if (regcomp(&re, args[1]->str, REG_EXTENDED) != 0)
    loop_galat("Baris %d: regexGanti() pola tidak valid", line);
  const char *s = args[0]->str ? args[0]->str : "";
  const char *ganti = args[2]->str ? args[2]->str : "";
  size_t cap = strlen(s) + 1, len = 0;
  char *out = malloc(cap);
  out[0] = 0;
  const char *cur = s;
  regmatch_t m;
  while (*cur && regexec(&re, cur, 1, &m, 0) == 0) {
    size_t pre = (size_t)m.rm_so;
    size_t glen = strlen(ganti);
    if (len + pre + glen + 1 > cap) {
      cap = (len + pre + glen + 1) * 2;
      out = realloc(out, cap);
    }
    memcpy(out + len, cur, pre);
    len += pre;
    memcpy(out + len, ganti, glen);
    len += glen;
    out[len] = 0;
    if (m.rm_eo == m.rm_so) {
      if (cur[m.rm_eo] == 0) {
        cur += m.rm_eo; // tanpa ini sisa teks tersalin dua kali
        break;
      }
      if (len + 1 + 1 > cap) {
        cap *= 2;
        out = realloc(out, cap);
      }
      out[len++] = cur[m.rm_eo];
      out[len] = 0;
      cur += m.rm_eo + 1;
    } else {
      cur += m.rm_eo;
    }
  }
  size_t rest = strlen(cur);
  if (len + rest + 1 > cap) {
    cap = len + rest + 1;
    out = realloc(out, cap);
  }
  memcpy(out + len, cur, rest);
  len += rest;
  out[len] = 0;
  regfree(&re);
  Val *r = val_teks(out);
  free(out);
  return r;
}

static Val *bawaan_terakhirIndexDari(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_STR && args[1]->type == VAL_STR,
              "terakhirIndexDari() butuh (teks, cari)");
  const char *hay = args[0]->str ? args[0]->str : "";
  const char *needle = args[1]->str ? args[1]->str : "";
  size_t nlen = strlen(needle);
  if (nlen == 0)
    return val_angka((double)strlen(hay));
  const char *last = NULL, *cur = hay;
  for (;;) {
    const char *p = strstr(cur, needle);
    if (!p)
      break;
    last = p;
    cur = p + nlen;
  }
  return val_angka(last ? (double)(last - hay) : -1);
}

static Val *bawaan__dorong(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2, "_dorong() butuh 2 argumen");
  Val *a = args[0];
  if (a->type == VAL_ARRAY) {
    a->arr = realloc(a->arr, sizeof(Val *) * (size_t)(a->arr_n + 1));
    a->arr[a->arr_n] = val_referensi(args[1]);
    a->arr_n++;
    return val_referensi(a);
  }
  return bawaan_tambah(args, n, line);
}

static Val *bawaan_dorong(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_ARRAY,
              "dorong() butuh (larik, nilai)");
  Val *a = args[0];
  int sz = a->arr_n + 1;
  Val **arr = malloc(sizeof(Val *) * (size_t)sz);
  for (int i = 0; i < a->arr_n; i++)
    arr[i] = val_referensi(a->arr[i]);
  arr[a->arr_n] = val_referensi(args[1]);
  return val_larik(arr, sz);
}

static Val *bawaan_hapusTerakhir(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_ARRAY,
              "hapusTerakhir() butuh larik");
  Val *a = args[0];
  int sz = a->arr_n > 0 ? a->arr_n - 1 : 0;
  Val **arr = sz > 0 ? malloc(sizeof(Val *) * (size_t)sz) : NULL;
  for (int i = 0; i < sz; i++)
    arr[i] = val_referensi(a->arr[i]);
  return val_larik(arr, sz);
}

static Val *bawaan_hapusKunci(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_ARRAY && args[1]->type == VAL_NUM,
              "hapusKunci() butuh (larik, indeks)");
  Val *a = args[0];
  int idx = (int)args[1]->num;
  if (idx < 0 || idx >= a->arr_n) {
    Val **arr = a->arr_n > 0 ? malloc(sizeof(Val *) * a->arr_n) : NULL;
    for (int i = 0; i < a->arr_n; i++)
      arr[i] = val_referensi(a->arr[i]);
    return val_larik(arr, a->arr_n);
  }
  int sz = a->arr_n - 1;
  Val **arr = sz > 0 ? malloc(sizeof(Val *) * (size_t)sz) : NULL;
  int j = 0;
  for (int i = 0; i < a->arr_n; i++)
    if (i != idx)
      arr[j++] = val_referensi(a->arr[i]);
  return val_larik(arr, sz);
}

static Val *bawaan_hapusLarik(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_ARRAY,
              "hapusLarik() butuh (larik, nilai)");
  Val *a = args[0], *target = args[1];
  int found = -1;
  for (int i = 0; i < a->arr_n; i++) {
    Val *e = a->arr[i];
    if (e->type != target->type)
      continue;
    int sama = 0;
    if (e->type == VAL_NUM)
      sama = (e->num == target->num);
    else if (e->type == VAL_STR)
      sama =
          (strcmp(e->str ? e->str : "", target->str ? target->str : "") == 0);
    else if (e->type == VAL_BOOL)
      sama = (e->bval == target->bval);
    if (sama) {
      found = i;
      break;
    }
  }
  if (found < 0) {
    Val **arr = a->arr_n > 0 ? malloc(sizeof(Val *) * a->arr_n) : NULL;
    for (int i = 0; i < a->arr_n; i++)
      arr[i] = val_referensi(a->arr[i]);
    return val_larik(arr, a->arr_n);
  }
  int sz = a->arr_n - 1;
  Val **arr = sz > 0 ? malloc(sizeof(Val *) * (size_t)sz) : NULL;
  int j = 0;
  for (int i = 0; i < a->arr_n; i++)
    if (i != found)
      arr[j++] = val_referensi(a->arr[i]);
  return val_larik(arr, sz);
}

static Val *bawaan_iris(Val **args, int n, int line) {
  LOOP_ASSERT(n == 3 && args[1]->type == VAL_NUM && args[2]->type == VAL_NUM,
              "iris() butuh (larik|teks, awal, akhir)");
  int awal = (int)args[1]->num, akhir = (int)args[2]->num;
  if (args[0]->type == VAL_ARRAY) {
    Val *arr = args[0];
    if (awal < 0)
      awal = 0;
    if (akhir >= arr->arr_n)
      akhir = arr->arr_n - 1;
    int sz = akhir - awal + 1;
    if (sz <= 0)
      return val_larik(NULL, 0);
    Val **out = malloc(sizeof(Val *) * (size_t)sz);
    for (int i = 0; i < sz; i++)
      out[i] = val_referensi(arr->arr[awal + i]);
    return val_larik(out, sz);
  }
  if (args[0]->type == VAL_STR) {
    const char *s = args[0]->str ? args[0]->str : "";
    int len = (int)strlen(s);
    if (awal < 0)
      awal = 0;
    if (akhir >= len)
      akhir = len - 1;
    int sz = akhir - awal + 1;
    if (sz <= 0)
      return val_teks("");
    char *buf = malloc((size_t)sz + 1);
    memcpy(buf, s + awal, (size_t)sz);
    buf[sz] = 0;
    Val *r = val_teks(buf);
    free(buf);
    return r;
  }
  loop_galat("Baris %d: iris() butuh larik atau teks", line);
  return NULL;
}

static Val *bawaan_adaDalam(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_ARRAY,
              "adaDalam() butuh (larik, nilai)");
  Val *a = args[0], *target = args[1];
  for (int i = 0; i < a->arr_n; i++) {
    Val *e = a->arr[i];
    if (e->type != target->type)
      continue;
    if (e->type == VAL_NUM && e->num == target->num)
      return val_boolean(1);
    if (e->type == VAL_STR &&
        strcmp(e->str ? e->str : "", target->str ? target->str : "") == 0)
      return val_boolean(1);
    if (e->type == VAL_BOOL && e->bval == target->bval)
      return val_boolean(1);
  }
  return val_boolean(0);
}

static Val *bawaan_saring(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_ARRAY && args[1]->type == VAL_FUNC,
              "saring() butuh (larik, fungsi)");
  Val *a = args[0];
  int cap = a->arr_n > 0 ? a->arr_n : 1, cnt = 0;
  Val **out = malloc(sizeof(Val *) * (size_t)cap);
  for (int i = 0; i < a->arr_n; i++) {
    Val *fargs[1] = {a->arr[i]};
    Val *r = panggil_nilai_fungsi(args[1], fargs, 1, line);
    int keep =
        (r->type == VAL_BOOL && r->bval) || (r->type == VAL_NUM && r->num != 0);
    val_hapus(r);
    if (keep)
      out[cnt++] = val_referensi(a->arr[i]);
  }
  return val_larik(out, cnt);
}

static Val *bawaan_peta(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_ARRAY && args[1]->type == VAL_FUNC,
              "peta() butuh (larik, fungsi)");
  Val *a = args[0];
  Val **out = a->arr_n > 0 ? malloc(sizeof(Val *) * (size_t)a->arr_n) : NULL;
  for (int i = 0; i < a->arr_n; i++) {
    Val *fargs[1] = {a->arr[i]};
    out[i] = panggil_nilai_fungsi(args[1], fargs, 1, line);
  }
  return val_larik(out, a->arr_n);
}

static Val *bawaan_kurangi(Val **args, int n, int line) {
  LOOP_ASSERT(n == 3 && args[0]->type == VAL_ARRAY && args[1]->type == VAL_FUNC,
              "kurangi() butuh (larik, fungsi, nilaiAwal)");
  Val *a = args[0];
  Val *acc = val_referensi(args[2]);
  for (int i = 0; i < a->arr_n; i++) {
    Val *fargs[2] = {acc, a->arr[i]};
    Val *r = panggil_nilai_fungsi(args[1], fargs, 2, line);
    val_hapus(acc);
    acc = r;
  }
  return acc;
}

static Val *bawaan_kunciObjek(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_ARRAY, "kunciObjek() butuh larik");
  Val *a = args[0];
  Val **out = a->arr_n > 0 ? malloc(sizeof(Val *) * (size_t)a->arr_n) : NULL;
  for (int i = 0; i < a->arr_n; i++)
    out[i] = val_angka(i);
  return val_larik(out, a->arr_n);
}

static Val *val_salinDalam(Val *v) {
  switch (v->type) {
  case VAL_STR:
    return val_teks(v->str ? v->str : "");
  case VAL_NUM:
    return val_angka(v->num);
  case VAL_BOOL:
    return val_boolean(v->bval);
  case VAL_ARRAY: {
    Val **out = v->arr_n > 0 ? malloc(sizeof(Val *) * (size_t)v->arr_n) : NULL;
    for (int i = 0; i < v->arr_n; i++)
      out[i] = val_salinDalam(v->arr[i]);
    return val_larik(out, v->arr_n);
  }
  default:
    return val_referensi(v);
  }
}

static Val *bawaan_salin(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "salin() butuh 1 argumen");
  return val_salinDalam(args[0]);
}

static Val *bawaan_lantai(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_NUM, "lantai() butuh angka");
  return val_angka(floor(args[0]->num));
}

static Val *bawaan_langit(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_NUM, "langit() butuh angka");
  return val_angka(ceil(args[0]->num));
}

static Val *bawaan_absolut(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_NUM, "absolut() butuh angka");
  return val_angka(fabs(args[0]->num));
}

static Val *bawaan_acakAngka(Val **args, int n, int line) {
  if (n >= 2 && args[0]->type == VAL_NUM && args[1]->type == VAL_NUM) {
    double lo = args[0]->num, hi = args[1]->num;
    double r = lo + ((double)rand() / ((double)RAND_MAX + 1.0)) * (hi - lo);
    return val_angka(r);
  }
  return val_angka((double)rand() / ((double)RAND_MAX + 1.0));
}

static Val *bawaan_log(Val **args, int n, int line) {
  LOOP_ASSERT(n >= 1 && args[0]->type == VAL_NUM, "log() butuh angka");
  if (n >= 2 && args[1]->type == VAL_NUM)
    return val_angka(log(args[0]->num) / log(args[1]->num));
  return val_angka(log(args[0]->num));
}

static Val *bawaan_kosinus(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_NUM, "kosinus() butuh angka");
  return val_angka(cos(args[0]->num));
}

static Val *bawaan_sinus(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_NUM, "sinus() butuh angka");
  return val_angka(sin(args[0]->num));
}

static Val *bawaan_akarKuadrat(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_NUM, "akarKuadrat() butuh angka");
  LOOP_ASSERT(args[0]->num >= 0, "Baris %d: akarKuadrat() dari angka negatif",
              line);
  return val_angka(sqrt(args[0]->num));
}

static Val *bawaan_PI(Val **args, int n, int line) {
  return val_angka(3.14159265358979323846);
}

static Val *bawaan_bitAND(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_NUM && args[1]->type == VAL_NUM,
              "bitAND() butuh 2 angka");
  return val_angka((double)((int64_t)args[0]->num & (int64_t)args[1]->num));
}

static Val *bawaan_bitOR(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_NUM && args[1]->type == VAL_NUM,
              "bitOR() butuh 2 angka");
  return val_angka((double)((int64_t)args[0]->num | (int64_t)args[1]->num));
}

static Val *bawaan_bitXOR(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_NUM && args[1]->type == VAL_NUM,
              "bitXOR() butuh 2 angka");
  return val_angka((double)((int64_t)args[0]->num ^ (int64_t)args[1]->num));
}

static Val *bawaan_bitKiri(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_NUM && args[1]->type == VAL_NUM,
              "bitKiri() butuh 2 angka");
  return val_angka((double)((int64_t)args[0]->num << (int64_t)args[1]->num));
}

static Val *bawaan_bitKanan(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_NUM && args[1]->type == VAL_NUM,
              "bitKanan() butuh 2 angka");
  return val_angka((double)((int64_t)args[0]->num >> (int64_t)args[1]->num));
}

static Val *bawaan_bitNOT(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_NUM, "bitNOT() butuh 1 angka");
  return val_angka((double)(~(int64_t)args[0]->num));
}

static Val *bawaan_sistemEnvGet(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR,
              "_sistemEnvGet() butuh nama teks");
  const char *v = getenv(args[0]->str);
  return val_teks(v ? v : "");
}

static Val *bawaan_sistemEnvSet(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_STR && args[1]->type == VAL_STR,
              "_sistemEnvSet() butuh (nama, nilai)");
  return val_boolean(setenv(args[0]->str, args[1]->str, 1) == 0);
}

static Val *bawaan_sistemEnvHapus(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR,
              "_sistemEnvHapus() butuh nama teks");
  return val_boolean(unsetenv(args[0]->str) == 0);
}

static Val *bawaan_sistemEnvSemua(Val **args, int n, int line) {
  int cnt = 0;
  for (char **e = environ; *e; e++)
    cnt++;
  Val **out = cnt > 0 ? malloc(sizeof(Val *) * (size_t)cnt) : NULL;
  for (int i = 0; i < cnt; i++)
    out[i] = val_teks(environ[i]);
  return val_larik(out, cnt);
}

static Val *bawaan_sistemArgumen(Val **args, int n, int line) {
  return val_referensi(env_ambil(g_global_env, "argumen"));
}

static Val *bawaan_sistemDirKerja(Val **args, int n, int line) {
  char buf[4096];
  if (!getcwd(buf, sizeof(buf)))
    return val_teks("");
  return val_teks(buf);
}

static Val *bawaan_sistemPindahDir(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR,
              "_sistemPindahDir() butuh path teks");
  return val_boolean(chdir(args[0]->str) == 0);
}

static Val *bawaan_sistemPathSep(Val **args, int n, int line) {
  return val_teks("/");
}

static Val *bawaan_sistemNamaOS(Val **args, int n, int line) {
  return val_teks("linux");
}

static Val *bawaan_sistemArsitektur(Val **args, int n, int line) {
  struct utsname u;
  if (uname(&u) != 0)
    return val_teks("?");
  return val_teks(u.machine);
}

static Val *bawaan_sistemJumlahCPU(Val **args, int n, int line) {
  long c = sysconf(_SC_NPROCESSORS_ONLN);
  return val_angka(c > 0 ? (double)c : 1);
}

static Val *bawaan_sistemPID(Val **args, int n, int line) {
  return val_angka((double)getpid());
}

static Val *bawaan_sistemKeluar(Val **args, int n, int line) {
  int code = (n >= 1 && args[0]->type == VAL_NUM) ? (int)args[0]->num : 0;
  exit(code);
  return val_kosong();
}

static Val *bawaan_sistemJalankan(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR,
              "_sistemJalankan() butuh teks perintah");
  int rc = system(args[0]->str);
  if (rc == -1)
    return val_angka(-1);
  if (WIFEXITED(rc))
    return val_angka(WEXITSTATUS(rc));
  return val_angka(-1);
}

static Val *bawaan_trimKiri(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR, "trimKiri() butuh teks");
  const char *s = args[0]->str ? args[0]->str : "";
  int a = 0, b = (int)strlen(s);
  while (a < b && isspace((unsigned char)s[a]))
    a++;
  char *buf = strdup(s + a);
  Val *r = val_teks(buf);
  free(buf);
  return r;
}

static Val *bawaan_trimKanan(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR, "trimKanan() butuh teks");
  const char *s = args[0]->str ? args[0]->str : "";
  int b = (int)strlen(s) - 1;
  while (b >= 0 && isspace((unsigned char)s[b]))
    b--;
  char *buf = malloc(b + 2);
  memcpy(buf, s, b + 1);
  buf[b + 1] = 0;
  Val *r = val_teks(buf);
  free(buf);
  return r;
}

static Val *bawaan_hurufKapital(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR, "hurufKapital() butuh teks");
  const char *s = args[0]->str ? args[0]->str : "";
  char *buf = strdup(s);
  int cap = 1;
  for (int i = 0; buf[i]; i++) {
    if (isspace((unsigned char)buf[i]) || buf[i] == '.' || buf[i] == '!' ||
        buf[i] == '?') {
      cap = 1;
    } else if (cap && isalpha((unsigned char)buf[i])) {
      buf[i] = toupper((unsigned char)buf[i]);
      cap = 0;
    } else {
      buf[i] = tolower((unsigned char)buf[i]);
    }
  }
  Val *r = val_teks(buf);
  free(buf);
  return r;
}

static Val *bawaan_balikTeks(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_STR, "balikTeks() butuh teks");
  const char *s = args[0]->str ? args[0]->str : "";
  int len = (int)strlen(s);
  char *buf = malloc(len + 1);
  for (int i = 0; i < len; i++)
    buf[i] = s[len - 1 - i];
  buf[len] = 0;
  Val *r = val_teks(buf);
  free(buf);
  return r;
}

static Val *bawaan_hapusIndeks(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_ARRAY && args[1]->type == VAL_NUM,
              "hapusIndeks() butuh (larik, indeks)");
  Val *a = args[0];
  int idx = (int)args[1]->num;
  if (idx < 0 || idx >= a->arr_n) {
    Val **arr = a->arr_n > 0 ? malloc(sizeof(Val *) * a->arr_n) : NULL;
    for (int i = 0; i < a->arr_n; i++)
      arr[i] = val_referensi(a->arr[i]);
    return val_larik(arr, a->arr_n);
  }
  int sz = a->arr_n - 1;
  Val **arr = sz > 0 ? malloc(sizeof(Val *) * (size_t)sz) : NULL;
  int j = 0;
  for (int i = 0; i < a->arr_n; i++)
    if (i != idx)
      arr[j++] = val_referensi(a->arr[i]);
  return val_larik(arr, sz);
}

static Val *bawaan_sisip(Val **args, int n, int line) {
  LOOP_ASSERT(n == 3 && args[0]->type == VAL_ARRAY && args[1]->type == VAL_NUM,
              "sisip() butuh (larik, indeks, nilai)");
  Val *a = args[0];
  int idx = (int)args[1]->num;
  if (idx < 0)
    idx = 0;
  if (idx > a->arr_n)
    idx = a->arr_n;
  int sz = a->arr_n + 1;
  Val **arr = malloc(sizeof(Val *) * (size_t)sz);
  int j = 0;
  for (int i = 0; i < sz; i++) {
    if (i == idx)
      arr[i] = val_referensi(args[2]);
    else
      arr[i] = val_referensi(a->arr[j++]);
  }
  return val_larik(arr, sz);
}

static Val *bawaan_ambilIndeks(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_ARRAY && args[1]->type == VAL_NUM,
              "ambilIndeks() butuh (larik, indeks)");
  Val *a = args[0];
  int idx = (int)args[1]->num;
  if (idx < 0)
    idx = a->arr_n + idx;
  if (idx < 0 || idx >= a->arr_n)
    return val_kosong();
  return val_referensi(a->arr[idx]);
}

static Val *bawaan_isiIndeks(Val **args, int n, int line) {
  LOOP_ASSERT(n == 3 && args[0]->type == VAL_ARRAY && args[1]->type == VAL_NUM,
              "isiIndeks() butuh (larik, indeks, nilai)");
  Val *a = args[0];
  int idx = (int)args[1]->num;
  if (idx < 0)
    idx = a->arr_n + idx;
  if (idx < 0 || idx >= a->arr_n)
    return val_referensi(a);
  val_hapus(a->arr[idx]);
  a->arr[idx] = val_referensi(args[2]);
  return val_referensi(a);
}

static Val *bawaan_potongArray(Val **args, int n, int line) {
  LOOP_ASSERT(n == 3 && args[0]->type == VAL_ARRAY &&
                  args[1]->type == VAL_NUM && args[2]->type == VAL_NUM,
              "potongArray() butuh (larik, mulai, banyak)");
  Val *a = args[0];
  int m = (int)args[1]->num;
  int ambil = (int)args[2]->num;
  if (m < 0)
    m = a->arr_n + m;
  if (m < 0)
    m = 0;
  if (m >= a->arr_n || ambil <= 0)
    return val_larik(NULL, 0);
  if (m + ambil > a->arr_n)
    ambil = a->arr_n - m;
  Val **arr = malloc(sizeof(Val *) * (size_t)ambil);
  for (int i = 0; i < ambil; i++)
    arr[i] = val_referensi(a->arr[m + i]);
  return val_larik(arr, ambil);
}

static Val *bawaan_unik(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_ARRAY, "unik() butuh larik");
  Val *a = args[0];
  Val **out = NULL;
  int cnt = 0, cap = 0;
  for (int i = 0; i < a->arr_n; i++) {
    int found = 0;
    for (int j = 0; j < cnt; j++) {
      Val *e = a->arr[i], *o = out[j];
      if (e->type == o->type) {
        if (e->type == VAL_NUM && e->num == o->num) {
          found = 1;
          break;
        }
        if (e->type == VAL_STR &&
            strcmp(e->str ? e->str : "", o->str ? o->str : "") == 0) {
          found = 1;
          break;
        }
        if (e->type == VAL_BOOL && e->bval == o->bval) {
          found = 1;
          break;
        }
      }
    }
    if (!found) {
      if (cnt >= cap) {
        cap = cap ? cap * 2 : 8;
        out = realloc(out, sizeof(Val *) * cap);
      }
      out[cnt++] = val_referensi(a->arr[i]);
    }
  }
  return val_larik(out, cnt);
}

static Val *bawaan_urutTurun(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_ARRAY, "urutTurun() butuh larik");
  Val *sorted = bawaan_urut(args, n, line);
  Val *reversed = bawaan_balik(&sorted, 1, line);
  val_hapus(sorted);
  return reversed;
}

static Val *bawaan_cariTerakhir(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_ARRAY,
              "cariTerakhir() butuh (larik, nilai)");
  Val *a = args[0], *target = args[1];
  for (int i = a->arr_n - 1; i >= 0; i--) {
    Val *e = a->arr[i];
    if (e->type == target->type) {
      if (e->type == VAL_NUM && e->num == target->num)
        return val_angka(i);
      if (e->type == VAL_STR &&
          strcmp(e->str ? e->str : "", target->str ? target->str : "") == 0)
        return val_angka(i);
      if (e->type == VAL_BOOL && e->bval == target->bval)
        return val_angka(i);
    }
  }
  return val_angka(-1);
}

static Val *bawaan_ada(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_ARRAY,
              "ada() butuh (larik, nilai)");
  return bawaan_adaDalam(args, n, line);
}

static Val *bawaan_median(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_ARRAY && args[0]->arr_n > 0,
              "median() butuh larik isi");
  Val *sorted = bawaan_urut(args, n, line);
  int mid = sorted->arr_n / 2;
  double med;
  if (sorted->arr_n % 2 == 1)
    med = sorted->arr[mid]->num;
  else
    med = (sorted->arr[mid - 1]->num + sorted->arr[mid]->num) / 2.0;
  val_hapus(sorted);
  return val_angka(med);
}

static Val *bawaan_modus(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_ARRAY && args[0]->arr_n > 0,
              "modus() butuh larik isi");
  Val *a = args[0];
  Val **uniq = NULL;
  int *freq = NULL;
  int cnt = 0, cap = 0;
  for (int i = 0; i < a->arr_n; i++) {
    int found = -1;
    for (int j = 0; j < cnt; j++) {
      Val *e = a->arr[i], *u = uniq[j];
      if (e->type == u->type) {
        if (e->type == VAL_NUM && e->num == u->num) {
          found = j;
          break;
        }
        if (e->type == VAL_STR &&
            strcmp(e->str ? e->str : "", u->str ? u->str : "") == 0) {
          found = j;
          break;
        }
        if (e->type == VAL_BOOL && e->bval == u->bval) {
          found = j;
          break;
        }
      }
    }
    if (found == -1) {
      if (cnt >= cap) {
        cap = cap ? cap * 2 : 8;
        uniq = realloc(uniq, sizeof(Val *) * cap);
        freq = realloc(freq, sizeof(int) * cap);
      }
      uniq[cnt] = val_referensi(a->arr[i]);
      freq[cnt++] = 1;
    } else {
      freq[found]++;
    }
  }
  int maxf = 0, maxi = 0;
  for (int i = 0; i < cnt; i++) {
    if (freq[i] > maxf) {
      maxf = freq[i];
      maxi = i;
    }
  }
  Val *r = val_referensi(uniq[maxi]);
  for (int i = 0; i < cnt; i++)
    val_hapus(uniq[i]);
  free(uniq);
  free(freq);
  return r;
}

static Val *bawaan_pangkat(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2 && args[0]->type == VAL_NUM && args[1]->type == VAL_NUM,
              "pangkat() butuh (alas, eksponen)");
  return val_angka(pow(args[0]->num, args[1]->num));
}

static Val *bawaan_faktorial(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_NUM && args[0]->num >= 0,
              "faktorial() butuh angka >= 0");
  long long result = 1;
  for (int i = 2; i <= (int)args[0]->num; i++)
    result *= i;
  return val_angka((double)result);
}

static Val *bawaan_fibonacci(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1 && args[0]->type == VAL_NUM && args[0]->num >= 0,
              "fibonacci() butuh angka >= 0");
  int N = (int)args[0]->num;
  if (N <= 0)
    return val_angka(0);
  if (N == 1)
    return val_angka(1);
  long long a = 0, b = 1;
  for (int i = 2; i <= N; i++) {
    long long c = a + b;
    a = b;
    b = c;
  }
  return val_angka((double)b);
}

static Val *bawaan_keBoolean(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "keBoolean() butuh 1 argumen");
  Val *v = args[0];
  /* Boolean sudah boolean: keBoolean(salah) harus salah. Sebelumnya VAL_BOOL
   tidak ditangani dan jatuh ke 'return benar' di bawah. */
  if (v->type == VAL_BOOL)
    return val_boolean(v->bval != 0);
  if (v->type == VAL_NULL || (v->type == VAL_NUM && v->num == 0))
    return val_boolean(0);
  if (v->type == VAL_STR && v->str && strlen(v->str) == 0)
    return val_boolean(0);
  if (v->type == VAL_ARRAY && v->arr_n == 0)
    return val_boolean(0);
  return val_boolean(1);
}

static Val *bawaan_tipeData(Val **args, int n, int line) {
  return bawaan_tipe(args, n, line);
}

static Val *bawaan_isAngka(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "isAngka() butuh 1 argumen");
  return val_boolean(args[0]->type == VAL_NUM);
}

static Val *bawaan_isTeks(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "isTeks() butuh 1 argumen");
  return val_boolean(args[0]->type == VAL_STR);
}

static Val *bawaan_isLarik(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "isLarik() butuh 1 argumen");
  return val_boolean(args[0]->type == VAL_ARRAY);
}

static Val *bawaan_isKamus(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "isKamus() butuh 1 argumen");
  if (args[0]->type != VAL_ARRAY)
    return val_boolean(0);
  Val *a = args[0];
  for (int i = 0; i < a->arr_n; i++) {
    if (a->arr[i]->type != VAL_ARRAY || a->arr[i]->arr_n != 2)
      return val_boolean(0);
  }
  return val_boolean(1);
}

static Val *bawaan_isBoolean(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "isBoolean() butuh 1 argumen");
  return val_boolean(args[0]->type == VAL_BOOL);
}

static Val *bawaan_isNull(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "isNull() butuh 1 argumen");
  return val_boolean(args[0]->type == VAL_NULL);
}

static Val *bawaan_cetak(Val **args, int n, int line) {
  for (int i = 0; i < n; i++) {
    if (i > 0)
      printf(" ");
    if (args[i]->type == VAL_STR) {
      printf("%s", args[i]->str ? args[i]->str : "");
    } else {
      char buf[65536];
      val_format(args[i], buf, sizeof(buf));
      printf("%s", buf);
    }
  }
  printf("\n");
  return val_kosong();
}

static Val *bawaan_kamusBaru(Val **args, int n, int line) {
  return val_larik(NULL, 0);
}

static Val *bawaan_kamusSet(Val **args, int n, int line) {
  LOOP_ASSERT(n == 3, "kamusSet() butuh (kamus, key, value)");
  LOOP_ASSERT(args[0]->type == VAL_ARRAY,
              "kamusSet(): argumen pertama harus kamus");
  Val *d = args[0];
  for (int i = 0; i < d->arr_n; i++) {
    LOOP_ASSERT(d->arr[i]->type == VAL_ARRAY && d->arr[i]->arr_n == 2,
                "kamus invalid: harus [key, value]");
    Val *k = d->arr[i]->arr[0];
    if (k->type == args[1]->type) {
      int sama = 0;
      if (k->type == VAL_NUM && k->num == args[1]->num)
        sama = 1;
      else if (k->type == VAL_STR &&
               strcmp(k->str ? k->str : "", args[1]->str ? args[1]->str : "") ==
                   0)
        sama = 1;
      else if (k->type == VAL_BOOL && k->bval == args[1]->bval)
        sama = 1;
      if (sama) {
        val_hapus(d->arr[i]->arr[1]);
        d->arr[i]->arr[1] = val_referensi(args[2]);
        return val_referensi(d);
      }
    }
  }
  Val **pair_arr = malloc(sizeof(Val *) * 2);
  pair_arr[0] = val_referensi(args[1]);
  pair_arr[1] = val_referensi(args[2]);
  Val *pair = val_larik(pair_arr, 2);
  Val **new_arr = malloc(sizeof(Val *) * (d->arr_n + 1));
  for (int i = 0; i < d->arr_n; i++)
    new_arr[i] = val_referensi(d->arr[i]);
  new_arr[d->arr_n] = pair;
  return val_larik(new_arr, d->arr_n + 1);
}

static Val *bawaan_kamusAmbil(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2, "kamusAmbil() butuh (kamus, key)");
  LOOP_ASSERT(args[0]->type == VAL_ARRAY,
              "kamusAmbil(): argumen pertama harus kamus");
  Val *d = args[0];
  for (int i = 0; i < d->arr_n; i++) {
    Val *k = d->arr[i]->arr[0];
    if (k->type == args[1]->type) {
      int sama = 0;
      if (k->type == VAL_NUM && k->num == args[1]->num)
        sama = 1;
      else if (k->type == VAL_STR &&
               strcmp(k->str ? k->str : "", args[1]->str ? args[1]->str : "") ==
                   0)
        sama = 1;
      else if (k->type == VAL_BOOL && k->bval == args[1]->bval)
        sama = 1;
      if (sama)
        return val_referensi(d->arr[i]->arr[1]);
    }
  }
  return val_teks("");
}

static Val *bawaan_kamusAda(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2, "kamusAda() butuh (kamus, key)");
  LOOP_ASSERT(args[0]->type == VAL_ARRAY,
              "kamusAda(): argumen pertama harus kamus");
  Val *d = args[0];
  for (int i = 0; i < d->arr_n; i++) {
    Val *k = d->arr[i]->arr[0];
    if (k->type == args[1]->type) {
      int sama = 0;
      if (k->type == VAL_NUM && k->num == args[1]->num)
        sama = 1;
      else if (k->type == VAL_STR &&
               strcmp(k->str ? k->str : "", args[1]->str ? args[1]->str : "") ==
                   0)
        sama = 1;
      else if (k->type == VAL_BOOL && k->bval == args[1]->bval)
        sama = 1;
      if (sama)
        return val_boolean(1);
    }
  }
  return val_boolean(0);
}

static Val *bawaan_kamusHapus(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2, "kamusHapus() butuh (kamus, key)");
  LOOP_ASSERT(args[0]->type == VAL_ARRAY,
              "kamusHapus(): argumen pertama harus kamus");
  Val *d = args[0];
  int found = -1;
  for (int i = 0; i < d->arr_n; i++) {
    Val *k = d->arr[i]->arr[0];
    if (k->type == args[1]->type) {
      int sama = 0;
      if (k->type == VAL_NUM && k->num == args[1]->num)
        sama = 1;
      else if (k->type == VAL_STR &&
               strcmp(k->str ? k->str : "", args[1]->str ? args[1]->str : "") ==
                   0)
        sama = 1;
      else if (k->type == VAL_BOOL && k->bval == args[1]->bval)
        sama = 1;
      if (sama) {
        found = i;
        break;
      }
    }
  }
  if (found == -1)
    return val_referensi(d);
  int sz = d->arr_n - 1;
  Val **arr = sz > 0 ? malloc(sizeof(Val *) * (size_t)sz) : NULL;
  int j = 0;
  for (int i = 0; i < d->arr_n; i++) {
    if (i != found)
      arr[j++] = val_referensi(d->arr[i]);
  }
  return val_larik(arr, sz);
}

static Val *bawaan_kamusKunci(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "kamusKunci() butuh (kamus)");
  LOOP_ASSERT(args[0]->type == VAL_ARRAY, "kamusKunci(): argumen harus kamus");
  Val *d = args[0];
  Val **arr = d->arr_n > 0 ? malloc(sizeof(Val *) * (size_t)d->arr_n) : NULL;
  for (int i = 0; i < d->arr_n; i++)
    arr[i] = val_referensi(d->arr[i]->arr[0]);
  return val_larik(arr, d->arr_n);
}

static Val *bawaan_kamusNilai(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "kamusNilai() butuh (kamus)");
  LOOP_ASSERT(args[0]->type == VAL_ARRAY, "kamusNilai(): argumen harus kamus");
  Val *d = args[0];
  Val **arr = d->arr_n > 0 ? malloc(sizeof(Val *) * (size_t)d->arr_n) : NULL;
  for (int i = 0; i < d->arr_n; i++)
    arr[i] = val_referensi(d->arr[i]->arr[1]);
  return val_larik(arr, d->arr_n);
}

static Val *bawaan_kamusUkuran(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "kamusUkuran() butuh (kamus)");
  LOOP_ASSERT(args[0]->type == VAL_ARRAY, "kamusUkuran(): argumen harus kamus");
  return val_angka((double)args[0]->arr_n);
}

static Val *bawaan_kamusKosong(Val **args, int n, int line) {
  LOOP_ASSERT(n == 1, "kamusKosong() butuh (kamus)");
  LOOP_ASSERT(args[0]->type == VAL_ARRAY, "kamusKosong(): argumen harus kamus");
  return val_boolean(args[0]->arr_n == 0);
}

static Val *bawaan_kamusGabung(Val **args, int n, int line) {
  LOOP_ASSERT(n == 2, "kamusGabung() butuh (kamus1, kamus2)");
  LOOP_ASSERT(args[0]->type == VAL_ARRAY && args[1]->type == VAL_ARRAY,
              "kamusGabung(): argumen harus kamus");
  Val *d1 = args[0], *d2 = args[1];
  Val **arr = malloc(sizeof(Val *) * (d1->arr_n + d2->arr_n));
  int idx = 0;
  for (int i = 0; i < d1->arr_n; i++)
    arr[idx++] = val_referensi(d1->arr[i]);
  for (int i = 0; i < d2->arr_n; i++)
    arr[idx++] = val_referensi(d2->arr[i]);
  return val_larik(arr, idx);
}

typedef struct {
  const char *nama;
  BuiltinFn fn;
} BuiltinEntry;
static const BuiltinEntry BUILTINS[] = {
    {"panjang", bawaan_panjang},
    {"jumlah", bawaan_jumlah},
    {"maks", bawaan_maks},
    {"min", bawaan_min},
    {"rerata", bawaan_rerata},
    {"urut", bawaan_urut},
    {"balik", bawaan_balik},
    {"angkaTeks", bawaan_angkaTeks},
    {"teksAngka", bawaan_teksAngka},
    {"masukan", bawaan_masukan},
    {"tipe", bawaan_tipe},
    {"tambah", bawaan_tambah},
    {"gabung", bawaan_gabung},
    {"prima", bawaan_prima},
    {"acak", bawaan_acak},
    {"ganda", bawaan_ganda},
    {"kodeKarakter", bawaan_kodeKarakter},
    {"karakter", bawaan_karakter},
    {"bulatkan", bawaan_bulatkan},
    {"irisLarik", bawaan_irisLarik},
    {"lempar", bawaan_lempar},
    {"bacaFileTeks", bawaan_bacaFileTeks},
    {"tulisFileTeks", bawaan_tulisFileTeks},
    {"gabungTeks", bawaan_gabungTeks},
    {"cetakTanpaBaris", bawaan_cetakTanpaBaris},
    {"eksekusi", bawaan_eksekusi},
    {"syscall", bawaan_syscall},
    {"sambung", bawaan_sambung},
    {"tlsSambung", bawaan_tlsSambung},
    {"tlsPercaya", bawaan_tlsPercaya},
    {"kirim", bawaan_kirim},
    {"terima", bawaan_terima},
    {"tutupKoneksi", bawaan_tutupKoneksi},
    {"ambil", bawaan_ambil},
    {"telusuri", bawaan_telusuri},
    {"tambahFileTeks", bawaan_tambahFileTeks},
    {"appendFile", bawaan_appendFile},
    {"tulis", bawaan_tulis},
    {"tulisInline", bawaan_tulisInline},
    {"tulisStderr", bawaan_tulisStderr},
    {"tulisError", bawaan_tulisError},
    {"barisBaru", bawaan_barisBaru},
    {"waktumilisdetik", bawaan_waktumilisdetik},
    {"waktuSekarang", bawaan_waktuSekarang},
    {"waktuISO", bawaan_waktuISO},
    {"tidur", bawaan_tidur},
    {"keAngka", bawaan_keAngka},
    {"keDesimal", bawaan_keDesimal},
    {"keTeks", bawaan_keTeks},
    {"dariKode", bawaan_dariKode},
    {"potong", bawaan_potong},
    {"cariTeks", bawaan_cariTeks},
    {"gantiTeks", bawaan_gantiTeks},
    {"ganti", bawaan_gantiTeks},
    {"hurufBesar", bawaan_hurufBesar},
    {"hurufKecil", bawaan_hurufKecil},
    {"naik", bawaan_hurufBesar},
    {"turunkan", bawaan_hurufKecil},
    {"pisah", bawaan_pisah},
    {"trimTeks", bawaan_trimTeks},
    {"trim", bawaan_trimTeks},
    {"mulaiDengan", bawaan_mulaiDengan},
    {"akhiriDengan", bawaan_akhiriDengan},
    {"regexGanti", bawaan_regexGanti},
    {"regexCocok", bawaan_regexCocok},
    {"terakhirIndexDari", bawaan_terakhirIndexDari},
    {"dorong", bawaan_dorong},
    {"_dorong", bawaan__dorong},
    {"hapusTerakhir", bawaan_hapusTerakhir},
    {"hapusKunci", bawaan_hapusKunci},
    {"hapusLarik", bawaan_hapusLarik},
    {"iris", bawaan_iris},
    {"adaDalam", bawaan_adaDalam},
    {"saring", bawaan_saring},
    {"peta", bawaan_peta},
    {"kurangi", bawaan_kurangi},
    {"jenisNilai", bawaan_tipe},
    {"kunciObjek", bawaan_kunciObjek},
    {"salin", bawaan_salin},
    {"lantai", bawaan_lantai},
    {"langit", bawaan_langit},
    {"absolut", bawaan_absolut},
    {"acakAngka", bawaan_acakAngka},
    {"log", bawaan_log},
    {"kosinus", bawaan_kosinus},
    {"sinus", bawaan_sinus},
    {"akarKuadrat", bawaan_akarKuadrat},
    {"PI", bawaan_PI},
    {"bitAND", bawaan_bitAND},
    {"bitOR", bawaan_bitOR},
    {"bitXOR", bawaan_bitXOR},
    {"bitKiri", bawaan_bitKiri},
    {"bitKanan", bawaan_bitKanan},
    {"bitNOT", bawaan_bitNOT},
    {"_sistemEnvGet", bawaan_sistemEnvGet},
    {"_sistemEnvSet", bawaan_sistemEnvSet},
    {"_sistemEnvHapus", bawaan_sistemEnvHapus},
    {"_sistemEnvSemua", bawaan_sistemEnvSemua},
    {"_sistemArgumen", bawaan_sistemArgumen},
    {"_sistemDirKerja", bawaan_sistemDirKerja},
    {"_sistemPindahDir", bawaan_sistemPindahDir},
    {"_sistemPathSep", bawaan_sistemPathSep},
    {"_sistemNamaOS", bawaan_sistemNamaOS},
    {"_sistemArsitektur", bawaan_sistemArsitektur},
    {"_sistemJumlahCPU", bawaan_sistemJumlahCPU},
    {"_sistemPID", bawaan_sistemPID},
    {"_sistemKeluar", bawaan_sistemKeluar},
    {"_sistemJalankan", bawaan_sistemJalankan},
    {"trimKiri", bawaan_trimKiri},
    {"trimKanan", bawaan_trimKanan},
    {"hurufKapital", bawaan_hurufKapital},
    {"balikTeks", bawaan_balikTeks},
    {"hapusIndeks", bawaan_hapusIndeks},
    {"sisip", bawaan_sisip},
    {"ambilIndeks", bawaan_ambilIndeks},
    {"isiIndeks", bawaan_isiIndeks},
    {"potongArray", bawaan_potongArray},
    {"unik", bawaan_unik},
    {"urutTurun", bawaan_urutTurun},
    {"cariTerakhir", bawaan_cariTerakhir},
    {"ada", bawaan_ada},
    {"median", bawaan_median},
    {"modus", bawaan_modus},
    {"pangkat", bawaan_pangkat},
    {"faktorial", bawaan_faktorial},
    {"fibonacci", bawaan_fibonacci},
    {"keBoolean", bawaan_keBoolean},
    {"tipeData", bawaan_tipeData},
    {"isAngka", bawaan_isAngka},
    {"isTeks", bawaan_isTeks},
    {"isLarik", bawaan_isLarik},
    {"isKamus", bawaan_isKamus},
    {"isBoolean", bawaan_isBoolean},
    {"isNull", bawaan_isNull},
    {"cetak", bawaan_cetak},
    {"kamusBaru", bawaan_kamusBaru},
    {"kamusSet", bawaan_kamusSet},
    {"kamusAmbil", bawaan_kamusAmbil},
    {"kamusAda", bawaan_kamusAda},
    {"kamusHapus", bawaan_kamusHapus},
    {"kamusKunci", bawaan_kamusKunci},
    {"kamusNilai", bawaan_kamusNilai},
    {"kamusUkuran", bawaan_kamusUkuran},
    {"kamusKosong", bawaan_kamusKosong},
    {"kamusGabung", bawaan_kamusGabung},
    {NULL, NULL}};

static BuiltinFn cari_bawaan(const char *name) {
  for (int i = 0; BUILTINS[i].nama; i++)
    if (strcmp(BUILTINS[i].nama, name) == 0)
      return BUILTINS[i].fn;
  return NULL;
}

static void validasi_tipe(const char *tipe, Val *v, const char *nama,
                          int line) {
  if (!tipe[0])
    return;
  /* Ada galat tertunda (mis. dari lempar()): nilai v cuma pengisi kosong,
     biarkan blok tangkap yang menangani, jangan jadi galat fatal. */
  if (g_error)
    return;
  if (strcmp(tipe, "angka") == 0 && v->type != VAL_NUM)
    loop_galat("Baris %d: Variabel '%s' harus angka", line, nama);
  if (strcmp(tipe, "teks") == 0 && v->type != VAL_STR)
    loop_galat("Baris %d: Variabel '%s' harus teks", line, nama);
  if (strcmp(tipe, "bool") == 0 && v->type != VAL_BOOL)
    loop_galat("Baris %d: Variabel '%s' harus bool", line, nama);
  if (strcmp(tipe, "larik") == 0 && v->type != VAL_ARRAY)
    loop_galat("Baris %d: Variabel '%s' harus larik", line, nama);
}

static Val *eval_panggil(const char *fname, Node **arg_nodes, int n_args,
                         Env *env, int line);
static Val *evaluasi(Node *n, Env *env) {
  if (!n)
    return val_kosong();
  switch (n->type) {
  case N_LIT_NUM:
    return val_angka(n->num);
  case N_LIT_BOOL:
    return val_boolean(n->bval);
  case N_LIT_NULL:
    return val_kosong();
  case N_LIT_STR:
    return val_teks(n->str);
  case N_STRING_INTERP: {
    char result[MAX_STRING * 2];
    result[0] = 0;
    int off = 0;
    for (int i = 0; i < n->n_interp; i++) {
      InterpPart *p = &n->interp[i];
      if (!p->is_expr) {
        off += snprintf(result + off, sizeof(result) - off, "%s", p->text);
      } else {
        Lexer *L2 = calloc(1, sizeof(Lexer));
        if (!L2)
          loop_galat("Out of memory (string interp lexer)");
        L2->src = p->text;
        tokenisasi(L2);
        Parser P2;
        P2.tokens = L2->tokens;
        P2.pos = 0;
        P2.n = L2->n_tokens;
        Node *expr = parse_expr(&P2);
        free(L2);
        Val *v = evaluasi(expr, env);
        char tmp[MAX_STRING];
        val_format(v, tmp, MAX_STRING);
        off += snprintf(result + off, sizeof(result) - off, "%s", tmp);
        val_hapus(v);
      }
    }
    return val_teks(result);
  }
  case N_VAR:
    return val_referensi(env_ambil(env, n->str));
  case N_ARRAY: {
    Val **arr = malloc(sizeof(Val *) * n->n_elems);
    for (int i = 0; i < n->n_elems; i++)
      arr[i] = evaluasi(n->elems[i], env);
    return val_larik(arr, n->n_elems);
  }
  case N_INDEX: {
    Val *obj = evaluasi(n->obj, env);
    Val *idx = evaluasi(n->idx, env);
    LOOP_ASSERT(obj->type == VAL_ARRAY, "Baris %d: Indeks hanya untuk larik",
                n->line);
    int i = (int)idx->num;
    LOOP_ASSERT(i >= 0 && i < obj->arr_n,
                "Baris %d: Indeks %d di luar batas (panjang %d)", n->line, i,
                obj->arr_n);
    Val *r = val_referensi(obj->arr[i]);
    val_hapus(obj);
    val_hapus(idx);
    return r;
  }
  case N_BINOP: {
    Val *L, *R;
    if (strcmp(n->op, "dan") == 0) {
      L = evaluasi(n->left, env);
      int lb = (L->type == VAL_BOOL ? L->bval
                                    : L->type != VAL_NULL &&
                                          !(L->type == VAL_NUM && L->num == 0));
      val_hapus(L);
      if (!lb)
        return val_boolean(0);
      R = evaluasi(n->right, env);
      int rb = (R->type == VAL_BOOL ? R->bval
                                    : R->type != VAL_NULL &&
                                          !(R->type == VAL_NUM && R->num == 0));
      val_hapus(R);
      return val_boolean(rb);
    }
    if (strcmp(n->op, "atau") == 0) {
      L = evaluasi(n->left, env);
      int lb = (L->type == VAL_BOOL ? L->bval
                                    : L->type != VAL_NULL &&
                                          !(L->type == VAL_NUM && L->num == 0));
      if (lb) {
        val_hapus(L);
        return val_boolean(1);
      }
      val_hapus(L);
      R = evaluasi(n->right, env);
      int rb = (R->type == VAL_BOOL ? R->bval
                                    : R->type != VAL_NULL &&
                                          !(R->type == VAL_NUM && R->num == 0));
      val_hapus(R);
      return val_boolean(rb);
    }
    L = evaluasi(n->left, env);
    R = evaluasi(n->right, env);
    Val *res = NULL;
    if (strcmp(n->op, "+") == 0) {
      if (L->type == VAL_STR || R->type == VAL_STR) {
        char a[MAX_STRING], b[MAX_STRING];
        val_format(L, a, MAX_STRING);
        val_format(R, b, MAX_STRING);
        char *s = malloc(strlen(a) + strlen(b) + 1);
        strcpy(s, a);
        strcat(s, b);
        res = val_teks(s);
        free(s);
      } else
        res = val_angka(L->num + R->num);
    } else if (strcmp(n->op, "-") == 0)
      res = val_angka(L->num - R->num);
    else if (strcmp(n->op, "*") == 0)
      res = val_angka(L->num * R->num);
    else if (strcmp(n->op, "/") == 0) {
      if (R->num == 0) {
        snprintf(g_error_msg, MAX_STRING, "Pembagian dengan nol");
        g_error = 1;
        res = val_kosong();
      } else
        res = val_angka(L->num / R->num);
    } else if (strcmp(n->op, "%") == 0)
      res = val_angka(fmod(L->num, R->num));
    else if (strcmp(n->op, "==") == 0) {
      res = val_boolean(val_sama(L, R));
    } else if (strcmp(n->op, "!=") == 0) {
      res = val_boolean(!val_sama(L, R));
    } else if (strcmp(n->op, "<") == 0)
      res = val_boolean(L->num < R->num);
    else if (strcmp(n->op, ">") == 0)
      res = val_boolean(L->num > R->num);
    else if (strcmp(n->op, "<=") == 0)
      res = val_boolean(L->num <= R->num);
    else if (strcmp(n->op, ">=") == 0)
      res = val_boolean(L->num >= R->num);
    else
      loop_galat("Baris %d: Operator tak dikenal: '%s'", n->line, n->op);
    val_hapus(L);
    val_hapus(R);
    return res;
  }
  case N_UNIOP: {
    Val *v = evaluasi(n->left, env);
    if (strcmp(n->op, "-") == 0) {
      Val *r = val_angka(-v->num);
      val_hapus(v);
      return r;
    }
    if (strcmp(n->op, "tidak") == 0) {
      int b = (v->type == VAL_BOOL) ? !v->bval
                                    : (v->type == VAL_NULL ||
                                       (v->type == VAL_NUM && v->num == 0));
      val_hapus(v);
      return val_boolean(b);
    }
    val_hapus(v);
    return val_kosong();
  }
  case N_ASSIGN: {
    Val *v = evaluasi(n->right, env);
    if (n->var_tipe && n->var_tipe[0]) {
      validasi_tipe(n->var_tipe, v, n->varname, n->line);
      env_deklarasi(env, n->varname,
                    v); /* deklarasi: tidak menembus frame fungsi */
    } else {
      env_atur(env, n->varname, v); /* assignment biasa: cari ke atas */
    }
    Val *r = val_referensi(v);
    val_hapus(v);
    return r;
  }
  case N_ASSIGN_COMPOUND: {
    Val *cur = val_referensi(env_ambil(env, n->varname));
    Val *rhs = evaluasi(n->right, env);
    Val *res;
    char op = n->op[0];
    if (op == '+') {
      if (cur->type == VAL_STR) {
        char a[MAX_STRING], b[MAX_STRING];
        val_format(cur, a, MAX_STRING);
        val_format(rhs, b, MAX_STRING);
        char *s = malloc(strlen(a) + strlen(b) + 1);
        strcpy(s, a);
        strcat(s, b);
        res = val_teks(s);
        free(s);
      } else
        res = val_angka(cur->num + rhs->num);
    } else if (op == '-')
      res = val_angka(cur->num - rhs->num);
    else if (op == '*')
      res = val_angka(cur->num * rhs->num);
    else if (op == '/')
      res = rhs->num != 0 ? val_angka(cur->num / rhs->num) : val_angka(0);
    else if (op == '%')
      res = val_angka(fmod(cur->num, rhs->num));
    else
      res = val_kosong();
    env_atur(env, n->varname, res);
    val_hapus(cur);
    val_hapus(rhs);
    Val *r = val_referensi(res);
    val_hapus(res);
    return r;
  }
  case N_CETAK: {
    Val *v = evaluasi(n->left, env);
    if (g_error) { /* galat saat mengevaluasi argumen: jangan cetak setengah jadi */
      val_hapus(v);
      return val_kosong();
    }
    char buf[MAX_STRING * 2];
    val_format(v, buf, sizeof(buf));
    printf("%s\n", buf);
    Val *r = val_referensi(v);
    val_hapus(v);
    return r;
  }
  case N_JALANKAN: {
    Val *v = evaluasi(n->left, env);
    if (v->type != VAL_STR) {
      snprintf(g_error_msg, MAX_STRING, "jalankan() butuh teks perintah");
      g_error = 1;
      val_hapus(v);
      return val_kosong();
    }
    int rc = system(v->str);
    Val *r;
    if (rc == -1)
      r = val_angka(-1);
    else if (WIFEXITED(rc))
      r = val_angka(WEXITSTATUS(rc));
    else
      r = val_angka(-1);
    val_hapus(v);
    return r;
  }
  case N_BACA_FILE: {
    FILE *f = fopen(n->str, "r");
    if (!f) {
      snprintf(g_error_msg, MAX_STRING, "File tidak ditemukan: %s", n->str);
      g_error = 1;
      return val_kosong();
    }
    char *kode = baca_file_penuh(f);
    fclose(f);
    Val *r = jalankan_kode(kode, env);
    free(kode);
    return r;
  }
  case N_TULIS_FILE: {
    Val *isi = evaluasi(n->left, env);
    char buf[MAX_STRING];
    val_format(isi, buf, sizeof(buf));
    FILE *f = fopen(n->str, "w");
    if (!f) {
      snprintf(g_error_msg, MAX_STRING, "Tidak bisa buka file: %s", n->str);
      g_error = 1;
      val_hapus(isi);
      return val_kosong();
    }
    fprintf(f, "%s", buf);
    fclose(f);
    val_hapus(isi);
    return val_kosong();
  }
  case N_PAKAI: {
    for (int i = 0; i < g_pakai_n_loaded; i++) {
      if (strcmp(g_pakai_loaded[i], n->str) == 0)
        return val_kosong();
    }
    // modul ini memakai sintaks yang hanya dikenal compiler
    static const char *khusus_loopc[] = {
        "json",  "csv",  "struktur", "matematika", "ml",        "acak",
        "waktu", "berkas", "http",   "peladen",    "templat",   "basisdata",
        "sandi", "cli",  "terminal", "uji",        NULL};
    for (int i = 0; khusus_loopc[i]; i++) {
      if (strcmp(khusus_loopc[i], n->str) == 0) {
        snprintf(g_error_msg, MAX_STRING,
                 "modul '%s' butuh compiler, bukan interpreter. Jalankan "
                 "'make' di folder seed, lalu: ./loopc program.lp",
                 n->str);
        g_error = 1;
        return val_kosong();
      }
    }
    char path[PATH_MAX];
    snprintf(path, sizeof(path), "%s/%s.lp", g_stdlib_dir, n->str);
    FILE *f = fopen(path, "r");
    if (!f) {
      snprintf(g_error_msg, MAX_STRING,
               "pakai: modul '%s' tidak ditemukan (dicari di %s)", n->str,
               path);
      g_error = 1;
      return val_kosong();
    }
    char *kode = baca_file_penuh(f);
    fclose(f);
    Val *r = jalankan_kode(kode, env);
    free(kode);
    if (g_pakai_n_loaded < 64) {
      g_pakai_loaded[g_pakai_n_loaded++] = strdup(n->str);
    }
    return r;
  }
  case N_FUNGSI:
    env_atur(env, n->fname, val_fungsi(n));
    return val_kosong();
  case N_PANGGIL: {
    return eval_panggil(n->fname, n->args, n->n_args, env, n->line);
  }
  case N_KEMBALI: {
    g_kembali_v = evaluasi(n->left, env);
    g_kembali = 1;
    return val_kosong();
  }
  case N_HENTIKAN:
    g_hentikan = 1;
    return val_kosong();
  case N_LEWATI:
    g_lewati = 1;
    return val_kosong();
  case N_JIKA: {
    Val *cond = evaluasi(n->cond, env);
    int ok = (cond->type == VAL_BOOL)
                 ? cond->bval
                 : (cond->type != VAL_NULL &&
                    !(cond->type == VAL_NUM && cond->num == 0));
    val_hapus(cond);
    Env *sub = env_baru(env);
    if (ok) {
      for (int i = 0;
           i < n->n_body && !g_kembali && !g_hentikan && !g_lewati && !g_error;
           i++)
        val_hapus(evaluasi(n->body[i], sub));
    } else if (n->selain) {
      for (int i = 0; i < n->n_selain && !g_kembali && !g_hentikan &&
                      !g_lewati && !g_error;
           i++)
        val_hapus(evaluasi(n->selain[i], sub));
    }
    env_hapus(sub);
    return val_kosong();
  }
  case N_SELAMA: {
    for (;;) {
      Val *cond = evaluasi(n->cond, env);
      int ok = (cond->type == VAL_BOOL)
                   ? cond->bval
                   : (cond->type != VAL_NULL &&
                      !(cond->type == VAL_NUM && cond->num == 0));
      val_hapus(cond);
      if (!ok)
        break;
      Env *sub = env_baru(env);
      for (int i = 0;
           i < n->n_body && !g_kembali && !g_hentikan && !g_lewati && !g_error;
           i++)
        val_hapus(evaluasi(n->body[i], sub));
      env_hapus(sub);
      if (g_hentikan) {
        g_hentikan = 0;
        break;
      }
      if (g_lewati) {
        g_lewati = 0;
        continue;
      }
      if (g_kembali || g_error)
        break;
    }
    return val_kosong();
  }
  case N_ULANG: {
    Val *hv = evaluasi(n->left, env);
    int count = (int)hv->num;
    val_hapus(hv);
    for (int ci = 0; ci < count; ci++) {
      Env *sub = env_baru(env);
      for (int i = 0;
           i < n->n_body && !g_kembali && !g_hentikan && !g_lewati && !g_error;
           i++)
        val_hapus(evaluasi(n->body[i], sub));
      env_hapus(sub);
      if (g_hentikan) {
        g_hentikan = 0;
        break;
      }
      if (g_lewati) {
        g_lewati = 0;
        continue;
      }
      if (g_kembali || g_error)
        break;
    }
    return val_kosong();
  }
  case N_PILIH: {
    Val *eksp = evaluasi(n->left, env);
    int matched = 0;
    for (int i = 0; i < n->n_kasus; i++) {
      Val *kval = evaluasi(n->kasus_val[i], env);
      int eq = val_sama(eksp, kval);
      val_hapus(kval);
      if (eq) {
        Env *sub = env_baru(env);
        val_hapus(evaluasi(n->kasus_body[i], sub));
        env_hapus(sub);
        matched = 1;
        break;
      }
    }
    if (!matched && n->lainnya) {
      Env *sub = env_baru(env);
      val_hapus(evaluasi(n->lainnya, sub));
      env_hapus(sub);
    }
    val_hapus(eksp);
    return val_kosong();
  }
  case N_COBA: {
    int saved_error = g_error;
    g_error = 0;
    Env *sub = env_baru(env);
    for (int i = 0;
         i < n->n_body && !g_kembali && !g_hentikan && !g_lewati && !g_error;
         i++)
      val_hapus(evaluasi(n->body[i], sub));
    env_hapus(sub);
    if (g_error) {
      g_error = 0;
      Env *catch_env = env_baru(env);
      /* Pesan galat tersedia sebagai variabel `e` di dalam blok tangkap. */
      Val *ev = val_teks(g_error_msg);
      env_aturLokal(catch_env, "e", ev);
      val_hapus(ev);
      for (int i = 0;
           i < n->n_tangkap && !g_kembali && !g_hentikan && !g_lewati; i++)
        val_hapus(evaluasi(n->tangkap[i], catch_env));
      env_hapus(catch_env);
    } else {
      g_error = saved_error;
    }
    return val_kosong();
  }
  case N_PIPA: {
    Val *kiri = evaluasi(n->pipa_kiri, env);
    Val **pargs = malloc(sizeof(Val *) * (n->n_pipa_extra + 1));
    pargs[0] = kiri;
    for (int i = 0; i < n->n_pipa_extra; i++)
      pargs[i + 1] = evaluasi(n->pipa_extra[i], env);
    int total = n->n_pipa_extra + 1;
    BuiltinFn bf = cari_bawaan(n->pipa_fn);
    Val *result;
    if (bf) {
      result = bf(pargs, total, n->line);
    } else {
      Val *fv = env_ambil(env, n->pipa_fn);
      LOOP_ASSERT(fv && fv->type == VAL_FUNC, "Baris %d: '%s' bukan fungsi",
                  n->line, n->pipa_fn);
      Node *fn = fv->func_node;
      Env *fe = env_baru(g_global_env);
      fe->is_frame = 1;
      for (int i = 0; i < fn->n_params && i < total; i++)
        env_aturLokal(fe, fn->params[i], pargs[i]);
      for (int i = 0; i < fn->n_body && !g_kembali && !g_error; i++)
        val_hapus(evaluasi(fn->body[i], fe));
      result = g_kembali ? g_kembali_v : val_kosong();
      g_kembali = 0;
      g_kembali_v = NULL;
      env_hapus(fe);
    }
    for (int i = 0; i < total; i++)
      val_hapus(pargs[i]);
    free(pargs);
    return result;
  }
  case N_PROGRAM: {
    Val *last = val_kosong();
    for (int i = 0; i < n->n_body && !g_kembali && !g_error; i++) {
      val_hapus(last);
      last = evaluasi(n->body[i], env);
    }
    return last;
  }
  default:
    loop_galat("Baris %d: Node tak dikenal: %d", n->line, n->type);
  }
  return val_kosong();
}

static Val *eval_panggil(const char *fname, Node **arg_nodes, int n_args,
                         Env *env, int line) {
  BuiltinFn bf = cari_bawaan(fname);
  Val **args = malloc(sizeof(Val *) * n_args);
  for (int i = 0; i < n_args; i++)
    args[i] = evaluasi(arg_nodes[i], env);
  if (g_error) {
    /* galat muncul saat mengevaluasi argumen: jangan panggil fungsinya
       (mis. cetak() tidak boleh mencetak setengah jadi) */
    for (int i = 0; i < n_args; i++)
      val_hapus(args[i]);
    free(args);
    return val_kosong();
  }
  Val *result;
  if (bf) {
    result = bf(args, n_args, line);
  } else {
    Val *fv = env_ambil(env, fname);
    LOOP_ASSERT(fv && fv->type == VAL_FUNC, "Baris %d: '%s' bukan fungsi", line,
                fname);
    Node *fn = fv->func_node;
    LOOP_ASSERT(n_args == fn->n_params,
                "Baris %d: Fungsi '%s' butuh %d argumen, dapat %d", line, fname,
                fn->n_params, n_args);
    Env *fe = env_baru(g_global_env);
    fe->is_frame = 1;
    for (int i = 0; i < fn->n_params; i++)
      env_aturLokal(fe, fn->params[i], args[i]);
    for (int i = 0; i < fn->n_body && !g_kembali && !g_error; i++)
      val_hapus(evaluasi(fn->body[i], fe));
    result = g_kembali ? g_kembali_v : val_kosong();
    g_kembali = 0;
    g_kembali_v = NULL;
    env_hapus(fe);
  }
  for (int i = 0; i < n_args; i++)
    val_hapus(args[i]);
  free(args);
  return result;
}

static Val *panggil_nilai_fungsi(Val *fv, Val **args, int n_args, int line) {
  LOOP_ASSERT(fv && fv->type == VAL_FUNC, "Baris %d: nilai bukan fungsi", line);
  Node *fn = fv->func_node;
  LOOP_ASSERT(n_args == fn->n_params,
              "Baris %d: Fungsi '%s' butuh %d argumen, dapat %d", line,
              fn->fname ? fn->fname : "?", fn->n_params, n_args);
  Env *fe = env_baru(g_global_env);
  fe->is_frame = 1;
  for (int i = 0; i < fn->n_params; i++)
    env_aturLokal(fe, fn->params[i], args[i]);
  for (int i = 0; i < fn->n_body && !g_kembali && !g_error; i++)
    val_hapus(evaluasi(fn->body[i], fe));
  Val *result = g_kembali ? g_kembali_v : val_kosong();
  g_kembali = 0;
  g_kembali_v = NULL;
  env_hapus(fe);
  return result;
}

static Val *jalankan_kode(const char *kode, Env *env) {
  Lexer *L = calloc(1, sizeof(Lexer));
  if (!L)
    loop_galat("Out of memory (jalankan_kode lexer)");
  L->src = kode;
  tokenisasi(L);
  Node *prog = urai_program(L->tokens, L->n_tokens);
  free(L);
  return evaluasi(prog, env);
}

typedef struct {
  char data[1 << 20];
  int dlen;
  char text[1 << 22];
  int tlen;
  char bss[4096];
  int bsslen;
  int label_cnt;
  int str_cnt;
  char varnames[MAX_ENV_VARS][MAX_IDENT];
  int varoffs[MAX_ENV_VARS];
  int n_vars;
  int stack_sz;
  int in_func;
  char func_end[MAX_IDENT];
} Codegen;

#define CG_EMIT(cg, ...)                                                       \
  do {                                                                         \
    char _buf[512];                                                            \
    snprintf(_buf, 512, __VA_ARGS__);                                          \
    int _l = strlen(_buf);                                                     \
    memcpy((cg)->text + (cg)->tlen, _buf, _l);                                 \
    (cg)->tlen += _l;                                                          \
    (cg)->text[(cg)->tlen] = 0;                                                \
  } while (0)

#define CG_DATA(cg, ...)                                                       \
  do {                                                                         \
    char _buf[512];                                                            \
    snprintf(_buf, 512, __VA_ARGS__);                                          \
    int _l = strlen(_buf);                                                     \
    memcpy((cg)->data + (cg)->dlen, _buf, _l);                                 \
    (cg)->dlen += _l;                                                          \
    (cg)->data[(cg)->dlen] = 0;                                                \
  } while (0)

static char *cg_labelBaru(Codegen *cg, const char *pfx) {
  static char lbl[MAX_IDENT];
  snprintf(lbl, MAX_IDENT, "_%s%d", pfx, ++cg->label_cnt);
  return lbl;
}

static char *cg_labelStr(Codegen *cg, const char *s) {
  static char lbl[MAX_IDENT];
  snprintf(lbl, MAX_IDENT, "__str%d", ++cg->str_cnt);
  char escaped[MAX_STRING * 4];
  int ei = 0;
  for (int i = 0; s[i]; i++) {
    unsigned char c = (unsigned char)s[i];
    if (c == '\n') {
      memcpy(escaped + ei, "', 0xA, '", 9);
      ei += 9;
    } else if (c == '\t') {
      memcpy(escaped + ei, "', 0x9, '", 9);
      ei += 9;
    } else if (c == '\'') {
      memcpy(escaped + ei, "', 0x27, '", 10);
      ei += 10;
    } else {
      escaped[ei++] = c;
    }
  }
  escaped[ei] = 0;
  int bytes = strlen(s) + 2;
  CG_DATA(cg, "    %s db '%s', 0xA, 0    ; len=%d\n", lbl, escaped, bytes);
  return lbl;
}

static int cg_alokasiVar(Codegen *cg, const char *name) {
  for (int i = 0; i < cg->n_vars; i++)
    if (strcmp(cg->varnames[i], name) == 0)
      return cg->varoffs[i];
  cg->stack_sz += 8;
  int off = -cg->stack_sz;
  strncpy(cg->varnames[cg->n_vars], name, MAX_IDENT);
  cg->varoffs[cg->n_vars++] = off;
  return off;
}

static int cg_offsetVar(Codegen *cg, const char *name) {
  for (int i = 0; i < cg->n_vars; i++)
    if (strcmp(cg->varnames[i], name) == 0)
      return cg->varoffs[i];
  return cg_alokasiVar(cg, name);
}

static void cg_ekspresi(Codegen *cg, Node *n);
static void cg_pernyataan(Codegen *cg, Node *n);

static void cg_ekspresi(Codegen *cg, Node *n) {
  if (!n) {
    CG_EMIT(cg, "    xor  rax, rax\n");
    return;
  }
  switch (n->type) {
  case N_LIT_NUM:
    if (n->num == (int64_t)n->num)
      CG_EMIT(cg, "    mov  rax, %lld\n", (long long)(int64_t)n->num);
    else
      CG_EMIT(cg, "    mov  rax, 0  ; float %.6g (integer truncated)\n",
              n->num);
    break;
  case N_LIT_BOOL:
    CG_EMIT(cg, "    mov  rax, %d\n", n->bval);
    break;
  case N_LIT_NULL:
    CG_EMIT(cg, "    xor  rax, rax\n");
    break;
  case N_LIT_STR: {
    char *lbl = cg_labelStr(cg, n->str);
    CG_EMIT(cg, "    mov  rax, %s\n", lbl);
    break;
  }
  case N_VAR: {
    int off = cg_offsetVar(cg, n->str);
    CG_EMIT(cg, "    mov  rax, qword [rbp%+d]\n", off);
    break;
  }
  case N_UNIOP:
    cg_ekspresi(cg, n->left);
    if (strcmp(n->op, "-") == 0)
      CG_EMIT(cg, "    neg  rax\n");
    else if (strcmp(n->op, "tidak") == 0) {
      CG_EMIT(cg, "    test rax, rax\n    setz al\n    movzx rax, al\n");
    }
    break;
  case N_BINOP: {
    const char *op = n->op;
    if (strcmp(op, "dan") == 0) {
      char lf[MAX_IDENT], le[MAX_IDENT];
      snprintf(lf, MAX_IDENT, "_%d_df", ++cg->label_cnt);
      snprintf(le, MAX_IDENT, "_%d_de", cg->label_cnt);
      cg_ekspresi(cg, n->left);
      CG_EMIT(cg, "    test rax, rax\n    jz %s\n", lf);
      cg_ekspresi(cg, n->right);
      CG_EMIT(cg,
              "    test rax, rax\n    jz %s\n    mov rax, 1\n    jmp %s\n%s:\n "
              "   xor rax, rax\n%s:\n",
              lf, le, lf, le);
      break;
    }
    if (strcmp(op, "atau") == 0) {
      char lt[MAX_IDENT], le[MAX_IDENT];
      snprintf(lt, MAX_IDENT, "_%d_ot", ++cg->label_cnt);
      snprintf(le, MAX_IDENT, "_%d_oe", cg->label_cnt);
      cg_ekspresi(cg, n->left);
      CG_EMIT(cg, "    test rax, rax\n    jnz %s\n", lt);
      cg_ekspresi(cg, n->right);
      CG_EMIT(cg,
              "    test rax, rax\n    jnz %s\n    xor rax, rax\n    jmp "
              "%s\n%s:\n    mov rax, 1\n%s:\n",
              lt, le, lt, le);
      break;
    }
    cg_ekspresi(cg, n->left);
    CG_EMIT(cg, "    push rax\n");
    cg_ekspresi(cg, n->right);
    CG_EMIT(cg, "    mov  rcx, rax\n    pop  rax\n");
    if (strcmp(op, "+") == 0)
      CG_EMIT(cg, "    add  rax, rcx\n");
    else if (strcmp(op, "-") == 0)
      CG_EMIT(cg, "    sub  rax, rcx\n");
    else if (strcmp(op, "*") == 0)
      CG_EMIT(cg, "    imul rax, rcx\n");
    else if (strcmp(op, "/") == 0)
      CG_EMIT(cg, "    cqo\n    idiv rcx\n");
    else if (strcmp(op, "%") == 0)
      CG_EMIT(cg, "    cqo\n    idiv rcx\n    mov  rax, rdx\n");
    else {
      char ct[MAX_IDENT], ce[MAX_IDENT];
      snprintf(ct, MAX_IDENT, "_%d_ct", ++cg->label_cnt);
      snprintf(ce, MAX_IDENT, "_%d_ce", cg->label_cnt);
      CG_EMIT(cg, "    cmp  rax, rcx\n");
      const char *jmp = "je";
      if (strcmp(op, "!=") == 0)
        jmp = "jne";
      else if (strcmp(op, "<") == 0)
        jmp = "jl";
      else if (strcmp(op, ">") == 0)
        jmp = "jg";
      else if (strcmp(op, "<=") == 0)
        jmp = "jle";
      else if (strcmp(op, ">=") == 0)
        jmp = "jge";
      CG_EMIT(cg,
              "    %s %s\n    xor  rax, rax\n    jmp  %s\n%s:\n    mov  rax, "
              "1\n%s:\n",
              jmp, ct, ce, ct, ce);
    }
    break;
  }
  case N_PANGGIL: {
    const char *regs[] = {"rdi", "rsi", "rdx", "rcx", "r8", "r9"};
    if (strcmp(n->fname, "tambah") == 0 && n->n_args == 2) {
      cg_ekspresi(cg, n->args[0]);
      CG_EMIT(cg, "    push rax\n");
      cg_ekspresi(cg, n->args[1]);
      CG_EMIT(cg, "    mov rcx, rax\n    pop rax\n    add rax, rcx\n");
      break;
    }
    for (int i = 0; i < n->n_args && i < 6; i++) {
      cg_ekspresi(cg, n->args[i]);
      CG_EMIT(cg, "    push rax\n");
    }
    for (int i = n->n_args - 1; i >= 0 && i < 6; i--)
      CG_EMIT(cg, "    pop  %s\n", regs[i]);
    CG_EMIT(cg, "    call %s\n", n->fname);
    break;
  }
  case N_ASSIGN: {
    cg_ekspresi(cg, n->right);
    int off = cg_alokasiVar(cg, n->varname);
    CG_EMIT(cg, "    mov  qword [rbp%+d], rax\n", off);
    break;
  }
  default:
    fprintf(stderr,
            "[LOOP KOMPILASI] Baris %d: node ekspresi tipe %d belum "
            "didukung codegen NASM (mis. larik, indeks larik, atau "
            "interpolasi teks). Kompilasi dihentikan di sini alih-alih "
            "diam-diam menghasilkan biner yang salah (nol).\n",
            n->line, n->type);
    exit(1);
  }
}

static const char *REGS[] = {"rdi", "rsi", "rdx", "rcx", "r8", "r9"};

static void cg_fungsi(Codegen *cg, Node *fn) {
  char sv_names[MAX_ENV_VARS][MAX_IDENT];
  int sv_offs[MAX_ENV_VARS];
  int sv_n = cg->n_vars, sv_sz = cg->stack_sz, sv_in = cg->in_func;
  char sv_end[MAX_IDENT];
  memcpy(sv_names, cg->varnames, sizeof(sv_names));
  memcpy(sv_offs, cg->varoffs, sizeof(sv_offs));
  strncpy(sv_end, cg->func_end, MAX_IDENT);
  cg->n_vars = 0;
  cg->stack_sz = 0;
  cg->in_func = 1;
  snprintf(cg->func_end, MAX_IDENT, "_%s_end", fn->fname);
  CG_EMIT(cg, "\n; fungsi %s\n%s:\n    push rbp\n    mov  rbp, rsp\n",
          fn->fname, fn->fname);
  int ph = cg->tlen;
  CG_EMIT(cg, "    sub  rsp, %-6d         ; placeholder\n", 0);
  for (int i = 0; i < fn->n_params && i < 6; i++) {
    int off = cg_alokasiVar(cg, fn->params[i]);
    CG_EMIT(cg, "    mov  qword [rbp%+d], %s\n", off, REGS[i]);
  }
  for (int i = 0; i < fn->n_body; i++)
    cg_pernyataan(cg, fn->body[i]);
  CG_EMIT(cg, "    xor  rax, rax\n%s:\n", cg->func_end);
  int aligned = ((cg->stack_sz + 15) / 16) * 16;
  if (aligned == 0)
    aligned = 16;
  char patch[32];
  snprintf(patch, 32, "    sub  rsp, %d", aligned);
  memcpy(cg->text + ph, patch, strlen(patch));
  CG_EMIT(cg, "    mov  rsp, rbp\n    pop  rbp\n    ret\n");
  cg->n_vars = sv_n;
  cg->stack_sz = sv_sz;
  cg->in_func = sv_in;
  memcpy(cg->varnames, sv_names, sizeof(sv_names));
  memcpy(cg->varoffs, sv_offs, sizeof(sv_offs));
  strncpy(cg->func_end, sv_end, MAX_IDENT);
}

static void cg_pernyataan(Codegen *cg, Node *n) {
  if (!n)
    return;
  switch (n->type) {
  case N_FUNGSI:
    cg_fungsi(cg, n);
    break;
  case N_ASSIGN:
  case N_ASSIGN_COMPOUND: {
    cg_ekspresi(cg, n->right);
    int off = cg_alokasiVar(cg, n->varname);
    if (n->type == N_ASSIGN_COMPOUND) {
      CG_EMIT(cg, "    mov  rcx, rax\n    mov  rax, qword [rbp%+d]\n", off);
      char op = n->op[0];
      if (op == '+')
        CG_EMIT(cg, "    add  rax, rcx\n");
      else if (op == '-')
        CG_EMIT(cg, "    sub  rax, rcx\n");
      else if (op == '*')
        CG_EMIT(cg, "    imul rax, rcx\n");
      else if (op == '/')
        CG_EMIT(cg, "    cqo\n    idiv rcx\n");
      else if (op == '%')
        CG_EMIT(cg, "    cqo\n    idiv rcx\n    mov rax, rdx\n");
    }
    CG_EMIT(cg, "    mov  qword [rbp%+d], rax\n", off);
    break;
  }
  case N_CETAK: {
    Node *e = n->left;
    if (e->type == N_LIT_STR) {
      char *lbl = cg_labelStr(cg, e->str);
      int bytes = strlen(e->str) + 2;
      CG_EMIT(cg,
              "    mov  rax, 1\n    mov  rdi, 1\n    mov  rsi, %s\n    mov  "
              "rdx, %d\n    syscall\n",
              lbl, bytes);
    } else {
      cg_ekspresi(cg, e);
      CG_EMIT(cg, "    mov  rdi, rax\n    call __print_int\n");
    }
    break;
  }
  case N_JIKA: {
    char lsel[MAX_IDENT], lend[MAX_IDENT];
    snprintf(lsel, MAX_IDENT, "_%d_jsel", ++cg->label_cnt);
    snprintf(lend, MAX_IDENT, "_%d_jend", cg->label_cnt);
    cg_ekspresi(cg, n->cond);
    CG_EMIT(cg, "    test rax, rax\n    jz   %s\n", lsel);
    for (int i = 0; i < n->n_body; i++)
      cg_pernyataan(cg, n->body[i]);
    CG_EMIT(cg, "    jmp  %s\n%s:\n", lend, lsel);
    for (int i = 0; i < n->n_selain; i++)
      cg_pernyataan(cg, n->selain[i]);
    CG_EMIT(cg, "%s:\n", lend);
    break;
  }
  case N_SELAMA: {
    char lcek[MAX_IDENT], lend[MAX_IDENT];
    snprintf(lcek, MAX_IDENT, "_%d_wc", ++cg->label_cnt);
    snprintf(lend, MAX_IDENT, "_%d_we", cg->label_cnt);
    CG_EMIT(cg, "%s:\n", lcek);
    cg_ekspresi(cg, n->cond);
    CG_EMIT(cg, "    test rax, rax\n    jz   %s\n", lend);
    for (int i = 0; i < n->n_body; i++)
      cg_pernyataan(cg, n->body[i]);
    CG_EMIT(cg, "    jmp  %s\n%s:\n", lcek, lend);
    break;
  }
  case N_ULANG: {
    char lctr[MAX_IDENT], lcek[MAX_IDENT], lend[MAX_IDENT];
    snprintf(lctr, MAX_IDENT, "__uctr%d", ++cg->label_cnt);
    snprintf(lcek, MAX_IDENT, "_%d_uc", cg->label_cnt);
    snprintf(lend, MAX_IDENT, "_%d_ue", cg->label_cnt);
    cg_ekspresi(cg, n->left);
    int off = cg_alokasiVar(cg, lctr);
    CG_EMIT(cg,
            "    mov  qword [rbp%+d], rax\n%s:\n    cmp  qword [rbp%+d], 0\n   "
            " jle  %s\n",
            off, lcek, off, lend);
    for (int i = 0; i < n->n_body; i++)
      cg_pernyataan(cg, n->body[i]);
    CG_EMIT(cg, "    dec  qword [rbp%+d]\n    jmp  %s\n%s:\n", off, lcek, lend);
    break;
  }
  case N_KEMBALI:
    cg_ekspresi(cg, n->left);
    if (cg->func_end[0])
      CG_EMIT(cg, "    jmp  %s\n", cg->func_end);
    break;
  case N_PANGGIL:
    cg_ekspresi(cg, n);
    break;
  default:
    cg_ekspresi(cg, n);
    break;
  }
}

static void cg_pembantu(Codegen *cg) {
  CG_EMIT(cg,
          "\n__int_to_str:\n"
          "    push rbp\n    mov  rbp, rsp\n"
          "    push rbx\n    push r12\n    push r13\n"
          "    mov  rax, rdi\n"
          "    mov  rbx, __intbuf + 31\n"
          "    mov  byte [rbx], 0x0A\n    dec  rbx\n"
          "    xor  r12, r12\n    test rax, rax\n    jge  .pos\n"
          "    mov  r12, 1\n    neg  rax\n"
          ".pos:\n    mov  r13, 10\n"
          ".lp:\n    xor  rdx, rdx\n    div  r13\n"
          "    add  dl, 0x30\n    mov  [rbx], dl\n    dec  rbx\n"
          "    test rax, rax\n    jnz  .lp\n"
          "    test r12, r12\n    jz   .done\n"
          "    mov  byte [rbx], 0x2D\n    dec  rbx\n"
          ".done:\n    inc  rbx\n    mov  rsi, rbx\n"
          "    mov  rdx, __intbuf + 32\n    sub  rdx, rbx\n"
          "    pop  r13\n    pop  r12\n    pop  rbx\n    pop  rbp\n    ret\n"
          "\n__print_int:\n"
          "    push rbp\n    mov  rbp, rsp\n"
          "    call __int_to_str\n"
          "    mov  rax, 1\n    mov  rdi, 1\n    syscall\n"
          "    pop  rbp\n    ret\n");
}

static char *nasm_hasilkan(Node *prog) {
  Codegen *cg = calloc(1, sizeof(Codegen));
  cg->bsslen = snprintf(cg->bss, sizeof(cg->bss),
                        "section .bss\n    __intbuf resb 32\n");
  CG_EMIT(cg, "\nglobal _start\n_start:\n    push rbp\n    mov  rbp, rsp\n");
  int ph = cg->tlen;
  CG_EMIT(cg, "    sub  rsp, %-6d         ; placeholder\n", 0);
  for (int i = 0; i < prog->n_body; i++) {
    if (prog->body[i]->type != N_FUNGSI)
      cg_pernyataan(cg, prog->body[i]);
  }
  CG_EMIT(cg, "\n    xor  rdi, rdi\n    mov  rax, 60\n    syscall\n");
  int aligned = ((cg->stack_sz + 15) / 16) * 16;
  if (aligned == 0)
    aligned = 16;
  char patch[32];
  snprintf(patch, 32, "    sub  rsp, %d", aligned);
  memcpy(cg->text + ph, patch, strlen(patch));
  for (int i = 0; i < prog->n_body; i++)
    if (prog->body[i]->type == N_FUNGSI)
      cg_fungsi(cg, prog->body[i]);
  cg_pembantu(cg);
  int outsz = 64 + cg->dlen + cg->bsslen + cg->tlen + 64;
  char *out = malloc(outsz);
  snprintf(out, outsz,
           "; Loop Compiler v%s - NASM x86-64 Linux\n"
           "section .data\n%s\n%s\nsection .text\n%s\n",
           LOOP_VERSI, cg->data, cg->bss, cg->text);
  free(cg);
  return out;
}

static char *baca_file(const char *path) {
  FILE *f = fopen(path, "r");
  if (!f) {
    fprintf(stderr, "[LOOP] File tidak ditemukan: %s\n", path);
    exit(1);
  }
  char *buf = baca_file_penuh(f);
  fclose(f);
  return buf;
}

static int repl_masih_gantung(Token *toks, int n) {
  int depth = 0;
  for (int i = 0; i < n; i++) {
    TokenType t = toks[i].type;
    if (t == TK_LBRACE || t == TK_JIKA)
      depth++;
    else if (t == TK_RBRACE || t == TK_AKHIR)
      depth--;
  }
  return depth > 0;
}

static int repl_node_adalah_stmt(NodeType t) {
  return t == N_ASSIGN || t == N_ASSIGN_COMPOUND || t == N_CETAK ||
         t == N_BACA_FILE || t == N_TULIS_FILE || t == N_PAKAI || t == N_JIKA ||
         t == N_SELAMA || t == N_ULANG || t == N_PILIH || t == N_COBA ||
         t == N_FUNGSI || t == N_KEMBALI || t == N_HENTIKAN || t == N_LEWATI ||
         t == N_PROGRAM;
}

static void jalankan_repl(void) {
  printf("Loop %s (main, %s %s) [GCC %s] on linux\n", LOOP_VERSI, __DATE__,
         __TIME__, __VERSION__);
  printf("Ketik pernyataan Loop. Ctrl-D buat keluar.\n");
  g_global_env = env_baru(NULL);
  Val *argumen_val = val_larik(NULL, 0);
  env_atur(g_global_env, "argumen", argumen_val);
  val_hapus(argumen_val);
  g_in_repl = 1;
  static char accum[65536];
  char linebuf[4096];
  accum[0] = 0;
  for (;;) {
    if (setjmp(g_repl_jmp)) {
      g_error = 0;
      accum[0] = 0;
    }
    printf(accum[0] ? "... " : ">>> ");
    fflush(stdout);
    if (!fgets(linebuf, sizeof(linebuf), stdin)) {
      printf("\n");
      break;
    }
    if (strlen(accum) + strlen(linebuf) + 1 >= sizeof(accum)) {
      fprintf(stderr, "[LOOP] Baris terlalu panjang, direset.\n");
      accum[0] = 0;
      continue;
    }
    strcat(accum, linebuf);
    int kosong = 1;
    for (char *p = accum; *p; p++) {
      if (!isspace((unsigned char)*p)) {
        kosong = 0;
        break;
      }
    }
    if (kosong) {
      accum[0] = 0;
      continue;
    }
    Lexer *L = calloc(1, sizeof(Lexer));
    if (!L) {
      fprintf(stderr, "[LOOP] Fatal: out of memory\n");
      break;
    }
    L->src = accum;
    tokenisasi(L);
    if (repl_masih_gantung(L->tokens, L->n_tokens)) {
      free(L);
      continue;
    }
    Node *prog = urai_program(L->tokens, L->n_tokens);
    free(L);
    Val *last = NULL;
    NodeType last_type = N_PROGRAM;
    for (int i = 0; i < prog->n_body; i++) {
      if (last)
        val_hapus(last);
      last_type = prog->body[i]->type;
      last = evaluasi(prog->body[i], g_global_env);
      if (g_error) {
        fprintf(stderr, "[LOOP ERROR] %s\n", g_error_msg);
        g_error = 0;
        last = NULL;
        break;
      }
    }
    if (last && last->type != VAL_NULL && !repl_node_adalah_stmt(last_type)) {
      char buf[MAX_STRING * 4];
      val_format(last, buf, sizeof(buf));
      printf("%s\n", buf);
    }
    if (last)
      val_hapus(last);
    accum[0] = 0;
  }
  env_hapus(g_global_env);
}

int main(int argc, char **argv) {
  inisialisasi_dirStdlib();
  if (argc < 2) {
    jalankan_repl();
    return 0;
  }
  const char *filepath = NULL;
  int do_nasm = 0;
  int do_debug = 0;
  const char *outfile = NULL;
  for (int i = 1; i < argc; i++) {
    if (strcmp(argv[i], "--nasm") == 0 || strcmp(argv[i], "--kompilasi") == 0) {
      do_nasm = 1;
    } else if (strcmp(argv[i], "--target") == 0 && i + 1 < argc) {
      if (strcmp(argv[i + 1], "nasm") == 0)
        do_nasm = 1;
      i++;
    } else if (strcmp(argv[i], "--debug") == 0) {
      do_debug = 1;
    } else if ((strcmp(argv[i], "-o") == 0 ||
                strcmp(argv[i], "--output") == 0) &&
               i + 1 < argc) {
      outfile = argv[++i];
    } else if (argv[i][0] != '-') {
      if (!filepath)
        filepath = argv[i];
    } else {
      fprintf(stderr,
              "[LOOP] Peringatan: flag tidak dikenal '%s' - diabaikan\n",
              argv[i]);
    }
  }
  if (!filepath) {
    fprintf(stderr, "Error: tidak ada file .lp\n");
    return 1;
  }
  char *kode = baca_file(filepath);
  if (!do_nasm) {
    g_berkas_tunggu = filepath;
    g_argv_tunggu = argv;
  }
  if (do_debug) {
    fprintf(stderr, "[LOOP DEBUG] File    : %s\n", filepath);
    fprintf(stderr, "[LOOP DEBUG] Ukuran  : %d byte\n", (int)strlen(kode));
    fprintf(stderr, "[LOOP DEBUG] Mode    : %s\n",
            do_nasm ? "NASM codegen" : "interpreter");
  }
  Lexer *L = calloc(1, sizeof(Lexer));
  if (!L) {
    fprintf(stderr, "[LOOP] Fatal: out of memory\n");
    free(kode);
    return 1;
  }
  L->src = kode;
  tokenisasi(L);
  if (do_debug) {
    fprintf(stderr, "[LOOP DEBUG] Token   : %d\n", L->n_tokens);
  }
  Node *prog = urai_program(L->tokens, L->n_tokens);
  free(L);
  g_argv_tunggu = NULL;
  if (do_debug) {
    fprintf(stderr, "[LOOP DEBUG] Node top-level: %d\n", prog->n_body);
  }
  if (do_nasm) {
    char *nasm = nasm_hasilkan(prog);
    if (outfile) {
      FILE *f = fopen(outfile, "w");
      if (!f) {
        fprintf(stderr, "Tidak bisa buka output: %s\n", outfile);
        free(kode);
        return 1;
      }
      fputs(nasm, f);
      fclose(f);
      fprintf(stderr, "[LOOP] NASM → %s\n", outfile);
      fprintf(stderr, "       Untuk menjalankan:\n");
      fprintf(stderr,
              "       nasm -f elf64 %s -o out.o && ld out.o -o out && ./out\n",
              outfile);
    } else {
      puts(nasm);
    }
    free(nasm);
  } else {
    g_global_env = env_baru(NULL);
    int aan = argc - 1;
    Val **av = malloc(sizeof(Val *) * (size_t)(aan > 0 ? aan : 1));
    for (int i = 1; i < argc; i++)
      av[i - 1] = val_teks(argv[i]);
    Val *argumen_val = val_larik(av, aan);
    env_atur(g_global_env, "argumen", argumen_val);
    val_hapus(argumen_val);
    Val *result = evaluasi(prog, g_global_env);
    if (g_error) {
      fprintf(stderr, "[LOOP ERROR] %s\n", g_error_msg);
      val_hapus(result);
      env_hapus(g_global_env);
      free(kode);
      return 1;
    }
    if (do_debug) {
      fprintf(stderr, "[LOOP DEBUG] Eksekusi selesai.\n");
    }
    val_hapus(result);
    env_hapus(g_global_env);
  }
  free(kode);
  return 0;
}