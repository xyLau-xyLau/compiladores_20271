%require "3.6"
%defines
%locations
%define parse.error detailed

%code requires {
    #include "ast.h"
}

%{
#include <stdio.h>
#include <stdlib.h>
#include "symtab.h"
#include "semantic.h"
#include "tac.h"
#include "codegen.h"

extern int yylex(void);
extern char *yytext;
extern FILE *yyin;
extern int yylex_destroy(void);

int errores_lexicos = 0;
int errores_sintacticos = 0;

static AstNode *ast_root = NULL;

void yyerror(const char *s);
%}

%union {
    char *numval;
    char *hexval;
    char *idval;
    DataType dtype;
    AstNode *node;
}

/* Palabras reservadas */
%token TOK_KW_SIGNED TOK_KW_UNSIGNED
%token TOK_GOTO

/* Operadores */
%token TOK_AND TOK_OR TOK_XOR
%token TOK_ASSIGN TOK_LABEL_ASSIGN
%token TOK_LE TOK_GE
%token TOK_LT TOK_GT
%token TOK_EQ TOK_NEQ
%token TOK_PLUS TOK_MINUS

/* Delimitadores */
%token TOK_DEL_L TOK_DEL_R
%token TOK_END_OF_SENTENCE
%token TOK_COND_L TOK_COND_R

/* Literales e identificadores */
%token <numval> TOK_NUM_LITERAL
%token <hexval> TOK_HEX_LITERAL
%token <idval>  TOK_IDENTIFIER

/* Tipos semanticos de no terminales */
%type <dtype> type
%type <idval> id
%type <node>  decl_list command_list decl command cexp aexp num

/* Liberacion automatica en caso de error lexico o sintactico */
%destructor { free($$); }     TOK_NUM_LITERAL TOK_HEX_LITERAL TOK_IDENTIFIER id
%destructor { ast_free($$); } decl_list command_list decl command cexp aexp num

/* Precedencia y asociatividad de operadores (de menor a mayor) */
%left TOK_OR
%left TOK_XOR
%left TOK_AND
%left TOK_PLUS TOK_MINUS

%start program

%%

program
    : decl_list
        { ast_root = ast_new_program($1, NULL); }
    | decl_list command_list
        { ast_root = ast_new_program($1, $2); }
    ;

decl_list
    : /* vacio */
        { $$ = NULL; }
    | decl_list decl
        { $$ = ast_append($1, $2); }
    | decl_list error TOK_END_OF_SENTENCE
        { yyerrok; $$ = $1; }
    ;

command_list
    : command
        { $$ = $1; }
    | command_list command
        { $$ = ast_append($1, $2); }
    | command_list error TOK_END_OF_SENTENCE
        { yyerrok; $$ = $1; }
    ;

type
    : TOK_KW_SIGNED   { $$ = TYPE_SIGNED; }
    | TOK_KW_UNSIGNED { $$ = TYPE_UNSIGNED; }
    ;

decl
    : type id TOK_ASSIGN aexp TOK_END_OF_SENTENCE
        {
            $$ = ast_new_decl($2, $1, $4,
                              @2.first_line, @2.first_column,
                              @3.first_line, @3.first_column);
            free($2);
        }
    | type id TOK_END_OF_SENTENCE
        {
            $$ = ast_new_decl($2, $1, NULL,
                              @2.first_line, @2.first_column, 0, 0);
            free($2);
        }
    ;

command
    : id TOK_LABEL_ASSIGN TOK_END_OF_SENTENCE
        {
            $$ = ast_new_label_def($1, @1.first_line, @1.first_column);
            free($1);
        }
    | TOK_GOTO id TOK_END_OF_SENTENCE
        {
            $$ = ast_new_goto($2, @2.first_line, @2.first_column);
            free($2);
        }
    | TOK_COND_L cexp TOK_COND_R TOK_GOTO id TOK_END_OF_SENTENCE
        {
            $$ = ast_new_if_goto($2, $5,
                                 @1.first_line, @1.first_column,
                                 @5.first_line, @5.first_column);
            free($5);
        }
    | id TOK_ASSIGN aexp TOK_END_OF_SENTENCE
        {
            $$ = ast_new_assign($1, $3,
                                @1.first_line, @1.first_column,
                                @2.first_line, @2.first_column);
            free($1);
        }
    ;

cexp
    : aexp TOK_LE  aexp { $$ = ast_new_relop(REL_LE,  $1, $3, @2.first_line, @2.first_column); }
    | aexp TOK_GE  aexp { $$ = ast_new_relop(REL_GE,  $1, $3, @2.first_line, @2.first_column); }
    | aexp TOK_LT  aexp { $$ = ast_new_relop(REL_LT,  $1, $3, @2.first_line, @2.first_column); }
    | aexp TOK_GT  aexp { $$ = ast_new_relop(REL_GT,  $1, $3, @2.first_line, @2.first_column); }
    | aexp TOK_EQ  aexp { $$ = ast_new_relop(REL_EQ,  $1, $3, @2.first_line, @2.first_column); }
    | aexp TOK_NEQ aexp { $$ = ast_new_relop(REL_NEQ, $1, $3, @2.first_line, @2.first_column); }
    ;

aexp
    : aexp TOK_OR    aexp { $$ = ast_new_binop(BIN_OR,  $1, $3, @2.first_line, @2.first_column); }
    | aexp TOK_XOR   aexp { $$ = ast_new_binop(BIN_XOR, $1, $3, @2.first_line, @2.first_column); }
    | aexp TOK_AND   aexp { $$ = ast_new_binop(BIN_AND, $1, $3, @2.first_line, @2.first_column); }
    | aexp TOK_PLUS  aexp { $$ = ast_new_binop(BIN_ADD, $1, $3, @2.first_line, @2.first_column); }
    | aexp TOK_MINUS aexp { $$ = ast_new_binop(BIN_SUB, $1, $3, @2.first_line, @2.first_column); }
    | TOK_DEL_L aexp TOK_DEL_R { $$ = $2; }
    | num                 { $$ = $1; }
    | id
        {
            $$ = ast_new_var($1, @1.first_line, @1.first_column);
            free($1);
        }
    ;

num
    : TOK_MINUS TOK_NUM_LITERAL
        {
            $$ = ast_new_num($2, 10, 1, @1.first_line, @1.first_column);
            free($2);
        }
    | TOK_NUM_LITERAL
        {
            $$ = ast_new_num($1, 10, 0, @1.first_line, @1.first_column);
            free($1);
        }
    | TOK_HEX_LITERAL
        {
            $$ = ast_new_num($1, 16, 0, @1.first_line, @1.first_column);
            free($1);
        }
    ;

id
    : TOK_IDENTIFIER { $$ = $1; }
    ;

%%

void yyerror(const char *s) {
    errores_sintacticos++;
    const char *near = (yytext && yytext[0] != '\0') ? yytext : "fin de archivo";
    fprintf(stderr, "Error sintactico en linea %d, columna %d (cerca de '%s'): %s\n",
            yylloc.first_line, yylloc.first_column, near, s);
}

int main(int argc, char **argv) {
    FILE *file = NULL;
    if (argc > 1) {
        file = fopen(argv[1], "r");
        if (!file) {
            perror("No se pudo abrir el archivo de entrada");
            return 1;
        }
        yyin = file;
    }

    /* Fase 0: Lexico + Sintactico -> construye AST */
    int status = yyparse();
    yylex_destroy();
    if (file) fclose(file);

    if (errores_lexicos > 0 || errores_sintacticos > 0 || status != 0) {
        fprintf(stderr,
                "Compilacion abortada: %d error(es) lexico(s), %d sintactico(s).\n",
                errores_lexicos, errores_sintacticos);
        ast_free(ast_root);
        return 1;
    }

    /* Fase 1: Llenado de Tabla de Simbolos */
    symtab_build(ast_root);

    /* Fase 2: Validacion e inferencia de tipos */
    semantic_check(ast_root);

    if (errores_semanticos > 0) {
        fprintf(stderr,
                "Compilacion abortada: %d error(es) semantico(s).\n",
                errores_semanticos);
        ast_free(ast_root);
        ts_free();
        return 1;
    }

    /* Fase 3: Generacion de TAC y escritura en salida.tac */
    tac_build(ast_root);
    ts_print(stdout);

    const char *asm_path = (argc > 2) ? argv[2] : "salida.asm";
    const char *tac_path = (argc > 3) ? argv[3] : "salida.tac";

    FILE *tac_out = fopen(tac_path, "w");
    if (!tac_out) {
        perror("No se pudo crear archivo .tac");
        tac_free();
        ts_free();
        ast_free(ast_root);
        return 1;
    }
    tac_print(tac_out);
    fclose(tac_out);

    /* Fase 4: Generacion de ensamblador Motorola 68HC11 en salida.asm */
    FILE *asm_out = fopen(asm_path, "w");
    if (!asm_out) {
        perror("No se pudo crear archivo .asm");
        tac_free();
        ts_free();
        ast_free(ast_root);
        return 1;
    }
    asm68hc11_generate(tac_head_get(), asm_out);
    fclose(asm_out);

    printf("Compilacion exitosa.\n  TAC: %s\n  ASM: %s\n", tac_path, asm_path);

    tac_free();
    ts_free();
    ast_free(ast_root);
    return 0;
}
