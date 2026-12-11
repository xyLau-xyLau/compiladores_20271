#ifndef TAC_H
#define TAC_H

#include "types.h"
#include <stdio.h>

struct AstNode;

typedef enum {
    TAC_DECL,     /* Declaracion sin inicializador: x (s) */
    TAC_ASSIGN,   /* Asignacion o declaracion inicializada */
    TAC_ADD,
    TAC_SUB,
    TAC_AND,
    TAC_OR,
    TAC_XOR,
    TAC_LABEL,
    TAC_GOTO,
    TAC_IF_GOTO
} TacOp;

typedef struct {
    int is_const;
    int const_val;
    char name[64];
} Operand;

typedef struct TacInstr {
    TacOp op;
    Operand res;
    Operand arg1;
    Operand arg2;
    RelOp relop;
    DataType cmp_type;
    int is_decl;        /* 1 si proviene de AST_DECL con inicializador */
    DataType res_type;  /* Tipo de res en TAC_DECL, AST_DECL y temporales */
    struct TacInstr *next;
} TacInstr;

void            tac_build(const struct AstNode *program);
const TacInstr *tac_head_get(void);
void            tac_print(FILE *out);
void            tac_free(void);

#endif