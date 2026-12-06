%option noyywrap yylineno noinput nounput

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "proyecto.tab.h"

int profundidad = 0;

static char *copy_lexeme(const char *text, int len) {
    char *res = (char *)malloc((size_t)len + 1);
    if (!res) {
        fprintf(stderr, "Error de memoria al copiar identificador\n");
        exit(EXIT_FAILURE);
    }
    memcpy(res, text, (size_t)len);
    res[len] = '\0';
    return res;
}


%}

%x COMMENT

ID          [a-zA-Z_][a-zA-Z0-9_]*
NUM         [0-9]+
WS          [ \t\r\n]+
HEX         0[xX][0-9a-fA-F]+

%%

"[" { BEGIN(COMMENT); }

<COMMENT>{
    "["               { profundidad++; }
    "]"            { if (profundidad)
                             profundidad--;
                         else
                             BEGIN(INITIAL);
                       }
    <<EOF>>            { profundidad = 0;
                         BEGIN(INITIAL);
                         fprintf(stderr, "Error lexico en linea %d: fin de archivo con comentario abierto\n", yylineno);
                         return YYerror; }
}
"--"[^\n]*             { /* comentario de linea */ }

{WS}                   { /* ignorar espacios */ }

"$"                    { return TOK_KW_SIGNED; }
"~"                    { return TOK_KW_UNSIGNED; }
"¬"                    { return TOK_ASSIGN; }
"<-"                   { return TOK_LABEL_ASSIGN; }
"->"                   { return TOK_GOTO; }

"."                    { return TOK_AND; }
":"                    { return TOK_OR; }
"|"                    { return TOK_XOR; }

"("                    { return TOK_DEL_L; }
")"                    { return TOK_DEL_R; }
"°"                    { return TOK_END_OF_SENTENCE; }

"¿"                    { return TOK_COND_L; }
"?"                    { return TOK_COND_R; }

"<="                   { return TOK_LE; }
">="                   { return TOK_GE; }
"<"                    { return TOK_LT; }
">"                    { return TOK_GT; }
"=="                   { return TOK_EQ; }
"!="                   { return TOK_NEQ; }

"+"                    { return TOK_PLUS; }
"-"                    { return TOK_MINUS; }


{NUM}                  { yylval.numval = copy_lexeme(yytext, yyleng);
                         return TOK_NUM_LITERAL; }
{HEX}                  { yylval.hexval = copy_lexeme(yytext, yyleng);
                         return TOK_HEX_LITERAL; } 
0[xX][0-9a-fA-F]*      { fprintf(stderr, "Error lexico en linea %d: hexadecimal mal formado ('%s')\n",
                                 yylineno, yytext);
                         return YYerror; }
{NUM}{ID}              { fprintf(stderr, "Error lexico en linea %d: variables deben empezar con _ o letras ('%s')\n",
                                 yylineno, yytext);
                         return YYerror; }
{ID}                   { yylval.idval = copy_lexeme(yytext, yyleng);
                         return TOK_IDENTIFIER; }

<<EOF>>                { return YYEOF; }
.                      { fprintf(stderr, "Error lexico en linea %d: caracter no reconocido ('%s')\n",
                                 yylineno, yytext);
                         return YYerror; }

%%