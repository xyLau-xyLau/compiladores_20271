#include "ast.h"
#include <stdlib.h>
#include <stdio.h>

static AstNode *ast_alloc(AstKind kind, int line, int col) {
    AstNode *n = (AstNode *)calloc(1, sizeof(AstNode));
    if (!n) {
        perror("malloc");
        exit(EXIT_FAILURE);
    }
    n->kind = kind;
    n->line = line;
    n->col  = col;
    return n;
}

AstNode *ast_new_program(AstNode *decls, AstNode *cmds) {
    AstNode *n = ast_alloc(AST_PROGRAM, 1, 1);
    n->left  = decls;
    n->right = cmds;
    return n;
}

AstNode *ast_new_decl(const char *name, DataType dtype, AstNode *init,
                      int id_line, int id_col, int assign_line, int assign_col) {
    AstNode *n = ast_alloc(AST_DECL, id_line, id_col);
    snprintf(n->name, sizeof(n->name), "%s", name);
    n->decl_type = dtype;
    n->left      = init;
    n->aux_line  = assign_line;
    n->aux_col   = assign_col;
    return n;
}

AstNode *ast_new_assign(const char *name, AstNode *expr,
                        int id_line, int id_col, int assign_line, int assign_col) {
    AstNode *n = ast_alloc(AST_ASSIGN, id_line, id_col);
    snprintf(n->name, sizeof(n->name), "%s", name);
    n->left     = expr;
    n->aux_line = assign_line;
    n->aux_col  = assign_col;
    return n;
}

AstNode *ast_new_label_def(const char *name, int line, int col) {
    AstNode *n = ast_alloc(AST_LABEL_DEF, line, col);
    snprintf(n->name, sizeof(n->name), "%s", name);
    return n;
}

AstNode *ast_new_goto(const char *label, int line, int col) {
    AstNode *n = ast_alloc(AST_GOTO, line, col);
    snprintf(n->name, sizeof(n->name), "%s", label);
    return n;
}

AstNode *ast_new_if_goto(AstNode *cond, const char *label,
                         int cond_line, int cond_col, int lbl_line, int lbl_col) {
    AstNode *n = ast_alloc(AST_IF_GOTO, cond_line, cond_col);
    snprintf(n->name, sizeof(n->name), "%s", label);
    n->left     = cond;
    n->aux_line = lbl_line;
    n->aux_col  = lbl_col;
    return n;
}

AstNode *ast_new_binop(BinOp op, AstNode *left, AstNode *right, int line, int col) {
    AstNode *n = ast_alloc(AST_BINOP, line, col);
    n->binop = op;
    n->left  = left;
    n->right = right;
    return n;
}

AstNode *ast_new_relop(RelOp op, AstNode *left, AstNode *right, int line, int col) {
    AstNode *n = ast_alloc(AST_RELOP, line, col);
    n->relop = op;
    n->left  = left;
    n->right = right;
    return n;
}

AstNode *ast_new_num(const char *lexeme, int base, int is_neg, int line, int col) {
    AstNode *n = ast_alloc(AST_NUM, line, col);
    snprintf(n->name, sizeof(n->name), "%s", lexeme);
    n->num_base = base;
    n->is_neg   = is_neg;
    return n;
}

AstNode *ast_new_var(const char *name, int line, int col) {
    AstNode *n = ast_alloc(AST_VAR, line, col);
    snprintf(n->name, sizeof(n->name), "%s", name);
    return n;
}

AstNode *ast_append(AstNode *list, AstNode *item) {
    if (!item) return list;
    if (!list) return item;
    AstNode *cur = list;
    while (cur->next) cur = cur->next;
    cur->next = item;
    return list;
}

void ast_free(AstNode *node) {
    while (node) {
        AstNode *next = node->next;
        ast_free(node->left);
        ast_free(node->right);
        free(node);
        node = next;
    }
}

const char *datatype_str(DataType t) {
    switch (t) {
        case TYPE_SIGNED:   return "signed";
        case TYPE_UNSIGNED: return "unsigned";
        case TYPE_BOTH:     return "literal [0..127]";
        default:            return "error";
    }
}

const char *binop_str(BinOp op) {
    switch (op) {
        case BIN_ADD: return "+";
        case BIN_SUB: return "-";
        case BIN_AND: return "&";
        case BIN_OR:  return "|";
        case BIN_XOR: return "^";
        default:      return "?";
    }
}

const char *relop_str(RelOp op) {
    switch (op) {
        case REL_EQ:  return "==";
        case REL_NEQ: return "!=";
        case REL_LT:  return "<";
        case REL_LE:  return "<=";
        case REL_GT:  return ">";
        case REL_GE:  return ">=";
        default:      return "?";
    }
}
