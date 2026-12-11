%option noyywrap yylineno noinput nounput nodefault

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "proyecto.tab.h"
#define MAX_ID_LEN 63

extern int errores_lexicos;

static int profundidad = 0;
static int comment_start_line = 0;
static int comment_start_col = 0;

static int yycolumn = 1;
static int tok_col = 1;

/* Actualiza la columna contando puntos de codigo UTF-8 (no bytes crudos) */
static void update_location(const char *text, size_t len) {
    tok_col = yycolumn;
    for (size_t i = 0; i < len; i++) {
        unsigned char c = (unsigned char)text[i];
        if (c == '\n') {
            yycolumn = 1;
        } else if (c == '\r') {
            /* Ignorar retorno de carro en archivos CRLF */
        } else if ((c & 0xC0) != 0x80) {
            /* Contar solo bytes iniciales de UTF-8 (omitir bytes de continuacion) */
            yycolumn++;
        }
    }
    yylloc.first_line   = yylineno;
    yylloc.first_column = tok_col;
    yylloc.last_line    = yylineno;
    yylloc.last_column  = (yycolumn > tok_col) ? yycolumn - 1 : tok_col;
}

#define YY_USER_ACTION update_location(yytext, (size_t)yyleng);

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

"["                   { profundidad = 0;
                        comment_start_line = yylineno;
                        comment_start_col = tok_col;
                        BEGIN(COMMENT); }

"]"                   { errores_lexicos++;
                        fprintf(stderr,
                                "Error lexico en linea %d, columna %d:cierre de comentario sin apertura\n",
                                yylineno, tok_col);
                        return YYerror; }

<COMMENT>{
    "["               { profundidad++; }
    "]"               { if (profundidad > 0)
                             profundidad--;
                         else
                             BEGIN(INITIAL);
                       }
    [^\[\]\n]+        { /* Ignora texto */ }
    \n                { /* Consume salto de línea */ }
    <<EOF>>            { profundidad = 0;
                         BEGIN(INITIAL);
                         errores_lexicos++;
                         fprintf(stderr, 
                                 "Error lexico en linea %d, columna %d: fin de archivo con comentario abierto en linea %d, columna %d\n", 
                                 yylineno, tok_col, comment_start_line, comment_start_col);
                         return YYerror; }
}

"//"[^\r\n]*             { /* comentario de linea */ }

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
0[xX][0-9a-zA-Z]*      { errores_lexicos++;
                         fprintf(stderr, "Error lexico en linea %d: hexadecimal mal formado ('%s')\n",
                                 yylineno, yytext);
                         return YYerror; }
{NUM}{ID}              { errores_lexicos++;
                         fprintf(stderr, "Error lexico en linea %d: variables deben empezar con _ o letras ('%s')\n",
                                 yylineno, yytext);
                         return YYerror; }

{ID}                   { if(yyleng > MAX_ID_LEN) {
                            errores_lexicos++;
                            fprintf(stderr, "Error lexico en linea %d, columna %d: identificador excede %d caracteres\n",
                                    yylineno, tok_col, MAX_ID_LEN);
                            return YYerror;
                         }
                         yylval.idval = copy_lexeme(yytext, yyleng);
                         return TOK_IDENTIFIER; }

<<EOF>>                { return YYEOF; }

[\xC2-\xDF][\x80-\xBF]|[\xE0-\xEF][\x80-\xBF]{2}|[\xF0-\xF7][\x80-\xBF]{3} {
                          errores_lexicos++;
                          fprintf(stderr, "Error lexico en linea %d: caracter no reconocido ('%s')\n",
                                  yylineno, yytext);
                          return YYerror; }

.                      { errores_lexicos++;
                         fprintf(stderr, "Error lexico en linea %d: caracter no reconocido ('%s')\n",
                                 yylineno, yytext);
                         return YYerror; }

%%