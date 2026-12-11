#ifndef SYMTAB_H
#define SYMTAB_H

#include "ast.h"
#include <stdio.h>

typedef enum {
    SYM_VAR,
    SYM_LABEL
} SymKind;

typedef struct Symbol {
    char name[64];
    SymKind kind;
    DataType type;     /* Solo SYM_VAR */
    int decl_order;    /* >0 para variables de usuario, 0 para temporales/etiquetas */
    int line;
    struct Symbol *next;
} Symbol;

extern int errores_semanticos;

/* Fase 1: llena la Tabla de Simbolos a partir del AST */
void symtab_build(AstNode *program);

/* Consultas y utilidades usadas por semantic.c, tac.c y codegen.c */
const Symbol *ts_find(const char *name);
const Symbol *ts_head_get(void);
const char *ts_insert_temp(DataType type);
void          ts_print(FILE *out);
void          ts_free(void);


#endif
