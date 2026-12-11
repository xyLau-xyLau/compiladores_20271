#ifndef AST_H
#define AST_H
#include "types.h"

typedef enum {
    BIN_ADD,
    BIN_SUB,
    BIN_AND,
    BIN_OR, 
    BIN_XOR 
} BinOp;

typedef enum {
    AST_PROGRAM,
    AST_DECL,
    AST_ASSIGN,
    AST_LABEL_DEF,
    AST_GOTO,
    AST_IF_GOTO,
    AST_BINOP,
    AST_RELOP,
    AST_NUM,
    AST_VAR
} AstKind;

typedef struct AstNode {
    AstKind kind;
    int line;
    int col;

    /* Coordenadas auxiliares (operador '¬' o etiqueta destino) */
    int aux_line;
    int aux_col;

    /* Datos capturados durante el parseo */
    char name[64];
    DataType decl_type;   /* Solo AST_DECL */
    BinOp binop;          /* Solo AST_BINOP */
    RelOp relop;          /* Solo AST_RELOP */
    int num_base;         /* 10 o 16 (solo AST_NUM) */
    int is_neg;           /* 1 si tiene '-' unario (solo AST_NUM) */

    /* Anotaciones llenadas en Fase 1 (symtab) y Fase 2 (semantic) */
    int decl_order;       /* Orden de declaracion para evitar uso antes de declarar */
    int sym_ok;           /* 1 si la declaracion entro sin error a la TS */
    DataType inferred_type; /* Tipo inferido (aexp) o tipo comun de comparacion (cexp) */
    int const_val;        /* Valor validado en [-128, 255] (solo AST_NUM) */

    /* Hijos y encadenamiento de listas (decl_list / command_list) */
    struct AstNode *left;
    struct AstNode *right;
    struct AstNode *next;
} AstNode;

AstNode *ast_new_program(AstNode *decls, AstNode *cmds);
AstNode *ast_new_decl(const char *name, DataType dtype, AstNode *init,
                      int id_line, int id_col, int assign_line, int assign_col);
AstNode *ast_new_assign(const char *name, AstNode *expr,
                        int id_line, int id_col, int assign_line, int assign_col);
AstNode *ast_new_label_def(const char *name, int line, int col);
AstNode *ast_new_goto(const char *label, int line, int col);
AstNode *ast_new_if_goto(AstNode *cond, const char *label,
                         int cond_line, int cond_col, int lbl_line, int lbl_col);
AstNode *ast_new_binop(BinOp op, AstNode *left, AstNode *right, int line, int col);
AstNode *ast_new_relop(RelOp op, AstNode *left, AstNode *right, int line, int col);
AstNode *ast_new_num(const char *lexeme, int base, int is_neg, int line, int col);
AstNode *ast_new_var(const char *name, int line, int col);

AstNode *ast_append(AstNode *list, AstNode *item);
void     ast_free(AstNode *node);

const char *datatype_str(DataType t);
const char *binop_str(BinOp op);
const char *relop_str(RelOp op);

#endif
