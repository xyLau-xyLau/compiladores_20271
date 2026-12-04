%require "3.6"

%{
#include <stdio.h>
#include <stdlib.h>

extern int yylex(void);
extern int yylineno;
extern char *yytext;
extern FILE *yyin;
extern int yylex_destroy(void);

void yyerror(const char *s);
%}

%union {
    int ival;
    double fval;
    char cval;
    char *sval;
}

/* Palabras reservadas */
%token TOK_KW_INT TOK_KW_FLOAT TOK_KW_CHAR TOK_KW_VOID TOK_KW_STR
%token TOK_KW_TRUE TOK_KW_FALSE
%token TOK_KW_IF TOK_KW_ELSE TOK_KW_WHILE
%token TOK_KW_BREAK TOK_KW_CONTINUE
%token TOK_KW_FUN TOK_KW_RETURN
%token TOK_KW_PRINT TOK_KW_READ

/* Operadores */
%token TOK_INC TOK_DEC
%token TOK_EQ TOK_NEQ TOK_AND TOK_OR
%token TOK_LEFT_SHIFT TOK_RIGHT_SHIFT
%token TOK_LE TOK_GE TOK_LT TOK_GT
%token TOK_LEFT_ASSIGN TOK_RIGHT_ASSIGN
%token TOK_NOT
%token TOK_PLUS TOK_MINUS TOK_MUL TOK_DIV TOK_MOD

/* Delimitadores */
%token TOK_LPAREN TOK_RPAREN
%token TOK_LBRACE TOK_RBRACE
%token TOK_LBRACKET TOK_RBRACKET
%token TOK_COMMA TOK_SEMICOLON TOK_COLON

/* Literales e identificadores con valor semantico */
%token <ival> TOK_INT_LITERAL
%token <fval> TOK_FLOAT_LITERAL
%token <cval> TOK_CHAR_LITERAL
%token <sval> TOK_STRING_LITERAL
%token <sval> TOK_IDENTIFIER

/* Libera memoria automaticamente al abortar por error lexico o sintactico */
%destructor { free($$); } TOK_IDENTIFIER TOK_STRING_LITERAL

/* Resolucion del dangling-else */
%nonassoc LOWER_THAN_ELSE
%nonassoc TOK_KW_ELSE

/* Precedencia y asociatividad de operadores (de menor a mayor) */
%right TOK_LEFT_ASSIGN
%left TOK_OR
%left TOK_AND
%left TOK_EQ TOK_NEQ
%left TOK_LT TOK_GT TOK_LE TOK_GE
%left TOK_LEFT_SHIFT TOK_RIGHT_SHIFT
%left TOK_PLUS TOK_MINUS
%left TOK_MUL TOK_DIV TOK_MOD
%right TOK_NOT UNARY

%start program

%%

program
    : decl_list
    ;

decl_list
    : /* vacio */
    | decl_list decl
    ;

decl
    : func_def
    | var_decl
    ;

func_def
    : TOK_KW_FUN TOK_IDENTIFIER TOK_LBRACKET param_list_opt TOK_RBRACKET TOK_RIGHT_ASSIGN type block
        { free($2); }
    ;

param_list_opt
    : /* vacio */
    | param_list
    ;

param_list
    : param
    | param_list TOK_COMMA param
    ;

param
    : TOK_IDENTIFIER TOK_COLON type
        { free($1); }
    ;

type
    : TOK_KW_INT
    | TOK_KW_FLOAT
    | TOK_KW_CHAR
    | TOK_KW_STR
    | TOK_KW_VOID
    ;

var_decl
    : TOK_IDENTIFIER TOK_COLON type TOK_SEMICOLON
        { free($1); }
    | TOK_IDENTIFIER TOK_COLON type TOK_LEFT_ASSIGN expr TOK_SEMICOLON
        { free($1); }
    ;

block
    : TOK_LBRACE stmt_list TOK_RBRACE
    ;

stmt_list
    : /* vacio */
    | stmt_list stmt
    ;

stmt
    : non_if_stmt
    | if_stmt
    ;

non_if_stmt
    : var_decl
    | block
    | while_stmt
    | return_stmt
    | print_stmt
    | TOK_KW_BREAK TOK_SEMICOLON
    | TOK_KW_CONTINUE TOK_SEMICOLON
    | expr TOK_SEMICOLON
    | TOK_SEMICOLON
    ;

if_stmt
    : if_chain %prec LOWER_THAN_ELSE
    | if_chain TOK_KW_ELSE non_if_stmt
    ;

if_chain
    : TOK_KW_IF TOK_LPAREN expr TOK_RPAREN stmt
    | if_chain TOK_KW_ELSE TOK_KW_IF TOK_LPAREN expr TOK_RPAREN stmt
    ;

while_stmt
    : TOK_KW_WHILE TOK_LPAREN expr TOK_RPAREN stmt
    ;

return_stmt
    : TOK_KW_RETURN TOK_SEMICOLON
    | TOK_KW_RETURN expr TOK_SEMICOLON
    ;

print_stmt
    : TOK_KW_PRINT TOK_LBRACKET arg_list_opt TOK_RBRACKET TOK_SEMICOLON
    ;

arg_list_opt
    : /* vacio */
    | arg_list
    ;

arg_list
    : expr
    | arg_list TOK_COMMA expr
    ;

expr
    : TOK_IDENTIFIER TOK_LEFT_ASSIGN expr
        { free($1); }
    | expr TOK_OR expr
    | expr TOK_AND expr
    | expr TOK_EQ expr
    | expr TOK_NEQ expr
    | expr TOK_LT expr
    | expr TOK_GT expr
    | expr TOK_LE expr
    | expr TOK_GE expr
    | expr TOK_LEFT_SHIFT expr
    | expr TOK_RIGHT_SHIFT expr
    | expr TOK_PLUS expr
    | expr TOK_MINUS expr
    | expr TOK_MUL expr
    | expr TOK_DIV expr
    | expr TOK_MOD expr
    | TOK_NOT expr
    | TOK_MINUS expr %prec UNARY
    | TOK_PLUS expr %prec UNARY
    | TOK_INC TOK_IDENTIFIER
        { free($2); }
    | TOK_DEC TOK_IDENTIFIER
        { free($2); }
    | TOK_IDENTIFIER TOK_INC
        { free($1); }
    | TOK_IDENTIFIER TOK_DEC
        { free($1); }
    | TOK_LPAREN expr TOK_RPAREN
    | TOK_IDENTIFIER TOK_LBRACKET arg_list_opt TOK_RBRACKET
        { free($1); }
    | TOK_KW_READ TOK_LBRACKET arg_list_opt TOK_RBRACKET
    | TOK_IDENTIFIER
        { free($1); }
    | TOK_INT_LITERAL
    | TOK_FLOAT_LITERAL
    | TOK_CHAR_LITERAL
    | TOK_STRING_LITERAL
        { free($1); }
    | TOK_KW_TRUE
    | TOK_KW_FALSE
    ;

%%

void yyerror(const char *s) {
    fprintf(stderr, "Error sintactico en linea %d (cerca de '%s'): %s\n",
            yylineno, yytext, s);
}

int main(int argc, char **argv) {
    FILE *file = NULL;
    if (argc > 1) {
        file = fopen(argv[1], "r");
        if (!file) {
            perror("No se pudo abrir el archivo");
            return 1;
        }
        yyin = file;
    }

    int status = yyparse();
    yylex_destroy();

    if (file) {
        fclose(file);
    }

    if (status == 0) {
        printf("Analisis sintactico exitoso.\n");
    }
    return status;
}