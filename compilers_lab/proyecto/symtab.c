#include "symtab.h"
#include <stdlib.h>
#include <string.h>

int errores_semanticos = 0;

static Symbol *ts_head = NULL;
static Symbol *ts_tail = NULL;
static int temp_count = 0;

static Symbol *ts_append(const char *name, SymKind kind, DataType type,
                         int decl_order, int line) {
    Symbol *s = (Symbol *)calloc(1, sizeof(Symbol));
    if (!s) {
        perror("malloc");
        exit(EXIT_FAILURE);
    }
    snprintf(s->name, sizeof(s->name), "%s", name);
    s->kind       = kind;
    s->type       = type;
    s->decl_order = decl_order;
    s->line       = line;

    if (!ts_head) ts_head = ts_tail = s;
    else { ts_tail->next = s; ts_tail = s; }
    return s;
}

const Symbol *ts_find(const char *name) {
    for (Symbol *s = ts_head; s; s = s->next) {
        if (strcmp(s->name, name) == 0) return s;
    }
    return NULL;
}

const Symbol *ts_head_get(void) {
    return ts_head;
}

static int ts_insert_var(const char *name, DataType type, int order, int line, int col) {
    const Symbol *existing = ts_find(name);
    if (existing) {
        errores_semanticos++;
        fprintf(stderr,
                "Error semantico en linea %d, columna %d: identificador '%s' ya declarado en linea %d\n",
                line, col, name, existing->line);
        return 0;
    }
    ts_append(name, SYM_VAR, type, order, line);
    return 1;
}

static int ts_insert_label(const char *name, int line, int col) {
    const Symbol *existing = ts_find(name);
    if (existing) {
        errores_semanticos++;
        if (existing->kind == SYM_VAR) {
            fprintf(stderr,
                    "Error semantico en linea %d, columna %d: '%s' ya existe como variable (linea %d)\n",
                    line, col, name, existing->line);
        } else {
            fprintf(stderr,
                    "Error semantico en linea %d, columna %d: etiqueta '%s' redefinida (previa en linea %d)\n",
                    line, col, name, existing->line);
        }
        return 0;
    }
    ts_append(name, SYM_LABEL, TYPE_ERROR, 0, line);
    return 1;
}

void symtab_build(AstNode *program) {
    if (!program || program->kind != AST_PROGRAM) return;
    int order = 0;
    /* 1. Registrar todas las variables declaradas */
    for (AstNode *d = program->left; d; d = d->next) {
        if (d->kind == AST_DECL) {
            order++;
            d->decl_order = order;
            d->sym_ok = ts_insert_var(d->name, d->decl_type, order, d->line, d->col);
        }
    }
    /* 2. Registrar todas las definiciones de etiquetas */
    for (AstNode *c = program->right; c; c = c->next) {
        if (c->kind == AST_LABEL_DEF) {
            c->sym_ok = ts_insert_label(c->name, c->line, c->col);
        }
    }
}

const char *ts_insert_temp(DataType type) {
    char buf[64];
    do {
        snprintf(buf, sizeof(buf), "t%d", temp_count++);
    } while (ts_find(buf) != NULL);

    DataType final_t = (type == TYPE_SIGNED) ? TYPE_SIGNED : TYPE_UNSIGNED;
    Symbol *s = ts_append(buf, SYM_VAR, final_t, 0, 0);
    return s->name;
}

void ts_print(FILE *out) {
    fprintf(out, "=== TABLA DE SIMBOLOS ===\n");
    for (Symbol *s = ts_head; s; s = s->next) {
        if (s->kind == SYM_VAR) {
            fprintf(out, "  VAR   %-16s tipo=%-8s (linea %d)\n",
                    s->name, datatype_str(s->type), s->line);
        } else {
            fprintf(out, "  LABEL %-16s definida=1    (linea %d)\n",
                    s->name, s->line);
        }
    }
}

void ts_free(void) {
    Symbol *s = ts_head;
    while (s) {
        Symbol *next = s->next;
        free(s);
        s = next;
    }
    ts_head = ts_tail = NULL;
    temp_count = 0;
}
