%require "3.6"
%defines
%locations
%define parse.error detailed

%{
#include <stdio.h>
#include <stdlib.h>

extern int yylex(void);
extern char *yytext;
extern FILE *yyin;
extern int yylex_destroy(void);

int errores_lexicos = 0;
int errores_sintacticos = 0;

void yyerror(const char *s);
%}

%union {
    char *numval;
    char *hexval;
    char *idval;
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

/* Literales e identificadores con valor semantico */
%token <numval> TOK_NUM_LITERAL
%token <hexval> TOK_HEX_LITERAL
%token <idval> TOK_IDENTIFIER

/* Libera memoria automaticamente al abortar por error lexico o sintactico */
%destructor { free($$); } TOK_NUM_LITERAL TOK_HEX_LITERAL TOK_IDENTIFIER



/* Precedencia y asociatividad de operadores (de menor a mayor) */
%left TOK_OR
%left TOK_XOR
%left TOK_AND
%left TOK_PLUS TOK_MINUS

%start program

%%

program
    : decl_list
    | decl_list command_list
    ;

decl_list
    : /* vacio */
    | decl_list decl
    | decl_list error TOK_END_OF_SENTENCE { yyerrok; }
    ;

command_list
    : command
    | command_list command
    | command_list error TOK_END_OF_SENTENCE { yyerrok; }
    ;

type
    : TOK_KW_SIGNED
    | TOK_KW_UNSIGNED
    ;

decl
    : type id TOK_ASSIGN aexp TOK_END_OF_SENTENCE
    | type id TOK_END_OF_SENTENCE
    ;

command
    : id TOK_LABEL_ASSIGN TOK_END_OF_SENTENCE
    | TOK_GOTO id TOK_END_OF_SENTENCE
    | TOK_COND_L cexp TOK_COND_R TOK_GOTO id TOK_END_OF_SENTENCE
    | id TOK_ASSIGN aexp TOK_END_OF_SENTENCE
    ;

cexp
    : aexp TOK_LE aexp
    | aexp TOK_GE aexp
    | aexp TOK_LT aexp
    | aexp TOK_GT aexp
    | aexp TOK_EQ aexp
    | aexp TOK_NEQ aexp
    ;

aexp
    : aexp TOK_OR aexp
    | aexp TOK_XOR aexp
    | aexp TOK_AND aexp
    | aexp TOK_PLUS aexp
    | aexp TOK_MINUS aexp
    | TOK_DEL_L aexp TOK_DEL_R
    | num
    | id
    ;

num
    : TOK_MINUS TOK_NUM_LITERAL 
        { free ($2); }
    | TOK_NUM_LITERAL
        { free ($1); }
    | TOK_HEX_LITERAL
        { free ($1); }
    ;

id
    : TOK_IDENTIFIER
        { free ($1); }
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
    if (errores_lexicos > 0) {
        fprintf(stderr, 
                "Proceso de compilación abortado, se encontraron %d errores léxicos",
                errores_lexicos);
        return 1;
    }

    if (status == 0 && errores_sintacticos == 0 ) {
        printf("Analisis sintactico exitoso.\n");
        return 0;
    }

    fprintf(stderr, "Analisis finalizado con %d error(es).\n",
            errores_lexicos > 0 ? errores_lexicos : 1);
    return 1;
}