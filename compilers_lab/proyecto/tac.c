#include "tac.h"
#include "symtab.h"
#include <stdlib.h>
#include <string.h>
#include "ast.h"

static TacInstr *tac_head = NULL;
static TacInstr *tac_tail = NULL;

static Operand op_var(const char *name) {
    Operand o;
    memset(&o, 0, sizeof(o));
    o.is_const = 0;
    snprintf(o.name, sizeof(o.name), "%s", name);
    return o;
}

static Operand op_const(int val) {
    Operand o;
    memset(&o, 0, sizeof(o));
    o.is_const  = 1;
    o.const_val = val;
    snprintf(o.name, sizeof(o.name), "%d", val);
    return o;
}

static TacInstr *tac_append(TacOp op) {
    TacInstr *ins = (TacInstr *)calloc(1, sizeof(TacInstr));
    if (!ins) {
        perror("malloc");
        exit(EXIT_FAILURE);
    }
    ins->op = op;
    if (!tac_head) tac_head = tac_tail = ins;
    else { tac_tail->next = ins; tac_tail = ins; }
    return ins;
}

static void emit_decl(Operand res, DataType res_type) {
    TacInstr *ins = tac_append(TAC_DECL);
    ins->res      = res;
    ins->res_type = res_type;
    ins->is_decl  = 1;
}

static void emit_assign(Operand res, Operand arg1, int is_decl, DataType res_type) {
    TacInstr *ins = tac_append(TAC_ASSIGN);
    ins->res      = res;
    ins->arg1     = arg1;
    ins->is_decl  = is_decl;
    ins->res_type = res_type;
}

static void emit_binop(TacOp op, Operand res, Operand arg1, Operand arg2, DataType res_type) {
    TacInstr *ins = tac_append(op);
    ins->res      = res;
    ins->arg1     = arg1;
    ins->arg2     = arg2;
    ins->res_type = res_type;
}

static void emit_label(const char *label) {
    TacInstr *ins = tac_append(TAC_LABEL);
    ins->res = op_var(label);
}

static void emit_goto(const char *label) {
    TacInstr *ins = tac_append(TAC_GOTO);
    ins->res = op_var(label);
}

static void emit_if_goto(RelOp rel, Operand arg1, Operand arg2,
                         const char *label, DataType cmp_type) {
    TacInstr *ins = tac_append(TAC_IF_GOTO);
    ins->relop    = rel;
    ins->arg1     = arg1;
    ins->arg2     = arg2;
    ins->res      = op_var(label);
    ins->cmp_type = cmp_type;
                         }

static TacOp binop_to_tacop(BinOp op) {
    switch (op) {
        case BIN_ADD: return TAC_ADD;
        case BIN_SUB: return TAC_SUB;
        case BIN_AND: return TAC_AND;
        case BIN_OR:  return TAC_OR;
        case BIN_XOR: return TAC_XOR;
        default:      return TAC_ADD;
    }
}

static const char *type_tag(DataType t) {
    return (t == TYPE_SIGNED) ? "s" : "u";
}

static Operand gen_aexp(const AstNode *n) {
    switch (n->kind) {
        case AST_NUM:
            return op_const(n->const_val);

        case AST_VAR:
            return op_var(n->name);

        case AST_BINOP: {
            Operand a1     = gen_aexp(n->left);
            Operand a2     = gen_aexp(n->right);
            DataType res_t = (n->inferred_type == TYPE_SIGNED) ? TYPE_SIGNED : TYPE_UNSIGNED;
            Operand res    = op_var(ts_insert_temp(res_t));
            emit_binop(binop_to_tacop(n->binop), res, a1, a2, res_t);
            return res;
        }

        default:
            return op_const(0);
    }
}

void tac_build(const AstNode *program) {
    if (!program || program->kind != AST_PROGRAM) return;
    /* 1. Declaraciones de variables (con o sin inicializador) */
    for (const AstNode *d = program->left; d; d = d->next) {
        if (d->kind == AST_DECL) {
            if (d->left) {
                Operand val = gen_aexp(d->left);
                emit_assign(op_var(d->name), val, 1, d->decl_type);
            } else {
                emit_decl(op_var(d->name), d->decl_type);
            }
        }
    }
    /* 2. Comandos (asignaciones posteriores no llevan anotacion) */
    for (const AstNode *c = program->right; c; c = c->next) {
        switch (c->kind) {
            case AST_ASSIGN: {
                Operand val = gen_aexp(c->left);
                emit_assign(op_var(c->name), val, 0, TYPE_ERROR);
                break;
            }
            case AST_LABEL_DEF:
                emit_label(c->name);
                break;
            case AST_GOTO:
                emit_goto(c->name);
                break;
            case AST_IF_GOTO: {
                const AstNode *cond = c->left;
                Operand a1 = gen_aexp(cond->left);
                Operand a2 = gen_aexp(cond->right);
                emit_if_goto(cond->relop, a1, a2, c->name, cond->inferred_type);
                break;
            }
            default:
                break;
        }
    }
}

const TacInstr *tac_head_get(void) {
    return tac_head;
}

void tac_print(FILE *out) {
    for (TacInstr *i = tac_head; i; i = i->next) {
        switch (i->op) {
            case TAC_DECL:
                fprintf(out, "  %s (%s)\n", i->res.name, type_tag(i->res_type));
                break;
            case TAC_ASSIGN:
                if (i->is_decl) {
                    fprintf(out, "  %s (%s) = %s\n",
                            i->res.name, type_tag(i->res_type), i->arg1.name);
                } else {
                    fprintf(out, "  %s = %s\n", i->res.name, i->arg1.name);
                }
                break;
            case TAC_ADD:
            case TAC_SUB:
            case TAC_AND:
            case TAC_OR:
            case TAC_XOR: {
                const char *sym = (i->op == TAC_ADD) ? "+" :
                                  (i->op == TAC_SUB) ? "-" :
                                  (i->op == TAC_AND) ? "AND" :
                                  (i->op == TAC_OR)  ? "OR" : "XOR";
                fprintf(out, "  %s (%s) = %s %s %s\n",
                        i->res.name, type_tag(i->res_type),
                        i->arg1.name, sym, i->arg2.name);
                break;
            }
            case TAC_LABEL:
                fprintf(out, "%s:\n", i->res.name);
                break;
            case TAC_GOTO:
                fprintf(out, "  goto %s\n", i->res.name);
                break;
            case TAC_IF_GOTO:
                fprintf(out, "  if %s %s %s (%s) goto %s\n",
                        i->arg1.name, relop_str(i->relop), i->arg2.name,
                        type_tag(i->cmp_type), i->res.name);
                break;
        }
    }
}

void tac_free(void) {
    TacInstr *i = tac_head;
    while (i) {
        TacInstr *next = i->next;
        free(i);
        i = next;
    }
    tac_head = tac_tail = NULL;
}
