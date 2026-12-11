#include "semantic.h"
#include "symtab.h"
#include <errno.h>
#include <limits.h>
#include <stdlib.h>

static DataType check_arith_type(DataType t1, DataType t2, const char *op, int line, int col) {
    if (t1 == TYPE_ERROR || t2 == TYPE_ERROR) return TYPE_ERROR;
    if (t1 == TYPE_SIGNED   && t2 == TYPE_SIGNED)   return TYPE_SIGNED;
    if (t1 == TYPE_UNSIGNED && t2 == TYPE_UNSIGNED) return TYPE_UNSIGNED;

    if (t1 == TYPE_BOTH && t2 == TYPE_SIGNED)   return TYPE_SIGNED;
    if (t1 == TYPE_SIGNED && t2 == TYPE_BOTH)   return TYPE_SIGNED;
    if (t1 == TYPE_BOTH && t2 == TYPE_UNSIGNED) return TYPE_UNSIGNED;
    if (t1 == TYPE_UNSIGNED && t2 == TYPE_BOTH) return TYPE_UNSIGNED;
    if (t1 == TYPE_BOTH && t2 == TYPE_BOTH)     return TYPE_UNSIGNED;

    errores_semanticos++;
    fprintf(stderr,
            "Error semantico en linea %d, columna %d: operador '%s' incompatible entre %s y %s\n",
            line, col, op, datatype_str(t1), datatype_str(t2));
    return TYPE_ERROR;
}

static DataType check_bitwise_type(DataType t1, DataType t2) {
    if (t1 == TYPE_ERROR || t2 == TYPE_ERROR) return TYPE_ERROR;
    if (t1 == TYPE_SIGNED && t2 == TYPE_SIGNED) return TYPE_SIGNED;
    if (t1 == TYPE_SIGNED && t2 == TYPE_BOTH)   return TYPE_SIGNED;
    if (t1 == TYPE_BOTH   && t2 == TYPE_SIGNED) return TYPE_SIGNED;
    return TYPE_UNSIGNED;
}

static DataType check_rel_type(DataType t1, DataType t2, int line, int col) {
    if (t1 == TYPE_ERROR || t2 == TYPE_ERROR) return TYPE_ERROR;
    if (t1 == TYPE_SIGNED   && t2 == TYPE_SIGNED)   return TYPE_SIGNED;
    if (t1 == TYPE_UNSIGNED && t2 == TYPE_UNSIGNED) return TYPE_UNSIGNED;

    if (t1 == TYPE_BOTH && t2 == TYPE_SIGNED)   return TYPE_SIGNED;
    if (t1 == TYPE_SIGNED && t2 == TYPE_BOTH)   return TYPE_SIGNED;
    if (t1 == TYPE_BOTH && t2 == TYPE_UNSIGNED) return TYPE_UNSIGNED;
    if (t1 == TYPE_UNSIGNED && t2 == TYPE_BOTH) return TYPE_UNSIGNED;
    if (t1 == TYPE_BOTH && t2 == TYPE_BOTH)     return TYPE_UNSIGNED;

    errores_semanticos++;
    fprintf(stderr,
            "Error semantico en linea %d, columna %d: comparacion relacional incompatible entre %s y %s\n",
            line, col, datatype_str(t1), datatype_str(t2));
    return TYPE_ERROR;
}

static int check_assign(DataType dest, const AstNode *expr_node,
                        const char *var, int line, int col) {
    if (dest == TYPE_ERROR || !expr_node || expr_node->inferred_type == TYPE_ERROR) {
        return 0;
    }

    /* Validacion estricta de rango para literales directos (incluye parentesis como (129)) */
    if (expr_node->kind == AST_NUM) {
        if (dest == TYPE_SIGNED && expr_node->const_val > 127) {
            errores_semanticos++;
            fprintf(stderr,
                    "Error semantico en linea %d, columna %d: literal '%d' fuera de rango para variable signed '%s' (rango valido [-128, 127])\n",
                    expr_node->line, expr_node->col, expr_node->const_val, var);
            return 0;
        }
        if (dest == TYPE_UNSIGNED && expr_node->const_val < 0) {
            errores_semanticos++;
            fprintf(stderr,
                    "Error semantico en linea %d, columna %d: literal '%d' fuera de rango para variable unsigned '%s' (rango valido [0, 255])\n",
                    expr_node->line, expr_node->col, expr_node->const_val, var);
            return 0;
        }
    }

    if (dest == TYPE_UNSIGNED && expr_node->inferred_type == TYPE_SIGNED) {
        errores_semanticos++;
        fprintf(stderr,
                "Error semantico en linea %d, columna %d: asignacion incompatible a '%s' (unsigned <- signed prohibido)\n",
                line, col, var);
        return 0;
    }

    /* s <- u se mantiene permitido para variables y expresiones */
    return 1;
}

static DataType lookup_var(const char *name, int max_decl_order, int line, int col) {
    const Symbol *s = ts_find(name);
    if (!s) {
        errores_semanticos++;
        fprintf(stderr,
                "Error semantico en linea %d, columna %d: variable '%s' no declarada\n",
                line, col, name);
        return TYPE_ERROR;
    }
    if (s->kind != SYM_VAR) {
        errores_semanticos++;
        fprintf(stderr,
                "Error semantico en linea %d, columna %d: '%s' es una etiqueta, no una variable\n",
                line, col, name);
        return TYPE_ERROR;
    }
    if (s->decl_order > max_decl_order) {
        errores_semanticos++;
        fprintf(stderr,
                "Error semantico en linea %d, columna %d: variable '%s' usada antes de su declaracion\n",
                line, col, name);
        return TYPE_ERROR;
    }
    return s->type;
}

static void check_label_ref(const char *name, int line, int col) {
    const Symbol *s = ts_find(name);
    if (!s) {
        errores_semanticos++;
        fprintf(stderr,
                "Error semantico en linea %d, columna %d: etiqueta '%s' nunca fue definida\n",
                line, col, name);
        return;
    }
    if (s->kind != SYM_LABEL) {
        errores_semanticos++;
        fprintf(stderr,
                "Error semantico en linea %d, columna %d: destino de salto '%s' es una variable\n",
                line, col, name);
    }
}

static DataType check_num(AstNode *n) {
    errno = 0;
    char *endptr = NULL;
    long raw = strtol(n->name, &endptr, n->num_base);

    if (n->is_neg) {
        if (errno == ERANGE || raw > 128) {
            errores_semanticos++;
            fprintf(stderr,
                    "Error semantico en linea %d, columna %d: desbordamiento de 8 bits en literal '-%s' (minimo -128)\n",
                    n->line, n->col, n->name);
            n->inferred_type = TYPE_ERROR;
            return TYPE_ERROR;
        }
        long val = -raw;
        n->const_val     = (int)val;
        n->inferred_type = (val < 0) ? TYPE_SIGNED : TYPE_BOTH;
        return n->inferred_type;
    }

    if (errno == ERANGE || raw < 0 || raw > 255) {
        errores_semanticos++;
        fprintf(stderr,
                "Error semantico en linea %d, columna %d: desbordamiento de 8 bits en literal '%s' (rango 0..255)\n",
                n->line, n->col, n->name);
        n->inferred_type = TYPE_ERROR;
        return TYPE_ERROR;
    }

    n->const_val     = (int)raw;
    n->inferred_type = (raw <= 127) ? TYPE_BOTH : TYPE_UNSIGNED;
    return n->inferred_type;
}

static DataType check_aexp(AstNode *n, int max_decl_order) {
    if (!n) return TYPE_ERROR;

    switch (n->kind) {
        case AST_NUM:
            return check_num(n);

        case AST_VAR:
            n->inferred_type = lookup_var(n->name, max_decl_order, n->line, n->col);
            return n->inferred_type;

        case AST_BINOP: {
            DataType t1 = check_aexp(n->left, max_decl_order);
            DataType t2 = check_aexp(n->right, max_decl_order);
            if (n->binop == BIN_ADD || n->binop == BIN_SUB) {
                n->inferred_type = check_arith_type(t1, t2, binop_str(n->binop), n->line, n->col);
            } else {
                n->inferred_type = check_bitwise_type(t1, t2);
            }
            return n->inferred_type;
        }

        default:
            return TYPE_ERROR;
    }
}

static void check_cexp(AstNode *n) {
    if (!n || n->kind != AST_RELOP) return;
    DataType t1 = check_aexp(n->left, INT_MAX);
    DataType t2 = check_aexp(n->right, INT_MAX);
    n->inferred_type = check_rel_type(t1, t2, n->line, n->col);
}

void semantic_check(AstNode *program) {
    if (!program || program->kind != AST_PROGRAM) return;

    /* 1. Validar inicializadores de declaraciones */
    for (AstNode *d = program->left; d; d = d->next) {
        if (d->kind == AST_DECL && d->left) {
            check_aexp(d->left, d->decl_order - 1);
            if (d->sym_ok) {
                check_assign(d->decl_type, d->left, d->name, d->aux_line, d->aux_col);
            }
        }
    }

    /* 2. Validar comandos */
    for (AstNode *c = program->right; c; c = c->next) {
        switch (c->kind) {
            case AST_ASSIGN: {
                check_aexp(c->left, INT_MAX);
                DataType dest_t = lookup_var(c->name, INT_MAX, c->line, c->col);
                check_assign(dest_t, c->left, c->name, c->aux_line, c->aux_col);
                break;
            }
            case AST_GOTO:
                check_label_ref(c->name, c->line, c->col);
                break;

            case AST_IF_GOTO:
                check_cexp(c->left);
                check_label_ref(c->name, c->aux_line, c->aux_col);
                break;

            case AST_LABEL_DEF:
                break;

            default:
                break;
        }
    }
}
