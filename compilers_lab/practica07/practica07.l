%option noyywrap yylineno noinput nounput

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "practica07.tab.h"

int profundidad = 0;

static char parse_char_literal(const char *text) {
    if (text[1] == '\\') {
        switch (text[2]) {
            case 'n':  return '\n';
            case 't':  return '\t';
            case 'r':  return '\r';
            case '0':  return '\0';
            case '\\': return '\\';
            case '\'': return '\'';
            case '\"': return '\"';
            default:   return text[2];
        }
    }
    return text[1];
}

static char *parse_string_literal(const char *text, int len) {
    char *res = (char *)malloc((size_t)(len - 1));
    if (!res) {
        fprintf(stderr, "Error de memoria al leer cadena\n");
        exit(EXIT_FAILURE);
    }
    int j = 0;
    for (int i = 1; i < len - 1; i++) {
        if (text[i] == '\\' && i + 1 < len - 1) {
            i++;
            switch (text[i]) {
                case 'n':  res[j++] = '\n'; break;
                case 't':  res[j++] = '\t'; break;
                case 'r':  res[j++] = '\r'; break;
                case '\\': res[j++] = '\\'; break;
                case '\"': res[j++] = '\"'; break;
                default:   res[j++] = text[i]; break;
            }
        } else {
            res[j++] = text[i];
        }
    }
    res[j] = '\0';
    return res;
}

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
INT         [0-9]+
FLOAT       ({INT}\.[0-9]*([eE][+-]?{INT})?|{INT}[eE][+-]?{INT})
WS          [ \t\r\n]+

%%

"/*" { BEGIN(COMMENT); }

<COMMENT>{
    "/*"               { profundidad++; }
    "*"+"/"            { if (profundidad)
                             profundidad--;
                         else
                             BEGIN(INITIAL);
                       }
    "*"+               ;
    [^/*\n]+           ;
    [/]                ;
    \n                 ;
    <<EOF>>            { profundidad = 0;
                         BEGIN(INITIAL);
                         fprintf(stderr, "Error lexico en linea %d: fin de archivo con comentario abierto\n", yylineno);
                         return YYerror; }
}
"//"[^\n]*             { /* comentario de linea */ }

{WS}                   { /* ignorar espacios */ }

"int"                  { return TOK_KW_INT; }
"float"                { return TOK_KW_FLOAT; }
"char"                 { return TOK_KW_CHAR; }
"void"                 { return TOK_KW_VOID; }
"#t"                   { return TOK_KW_TRUE; }
"#f"                   { return TOK_KW_FALSE; }
"if"                   { return TOK_KW_IF; }
"else"                 { return TOK_KW_ELSE; }
"while"                { return TOK_KW_WHILE; }
"break"                { return TOK_KW_BREAK; }
"continue"             { return TOK_KW_CONTINUE; }
"fun"                  { return TOK_KW_FUN; }
"return"               { return TOK_KW_RETURN; }
"str"                  { return TOK_KW_STR; }
"print"                { return TOK_KW_PRINT; }
"read"                 { return TOK_KW_READ; }

"++"                   { return TOK_INC; }
"--"                   { return TOK_DEC; }
"=="                   { return TOK_EQ; }
"!="                   { return TOK_NEQ; }
"&&"                   { return TOK_AND; }
"||"                   { return TOK_OR; }
"<<"                   { return TOK_LEFT_SHIFT; }
">>"                   { return TOK_RIGHT_SHIFT; }
"<="                   { return TOK_LE; }
">="                   { return TOK_GE; }
"<-"                   { return TOK_LEFT_ASSIGN; }
"->"                   { return TOK_RIGHT_ASSIGN; }
"<"                    { return TOK_LT; }
">"                    { return TOK_GT; }
"!"                    { return TOK_NOT; }
"+"                    { return TOK_PLUS; }
"-"                    { return TOK_MINUS; }
"*"                    { return TOK_MUL; }
"/"                    { return TOK_DIV; }
"%"                    { return TOK_MOD; }

"("                    { return TOK_LPAREN; }
")"                    { return TOK_RPAREN; }
"{"                    { return TOK_LBRACE; }
"}"                    { return TOK_RBRACE; }
"["                    { return TOK_LBRACKET; }
"]"                    { return TOK_RBRACKET; }
","                    { return TOK_COMMA; }
";"                    { return TOK_SEMICOLON; }
":"                    { return TOK_COLON; }

{FLOAT}                { yylval.fval = strtod(yytext, NULL);
                         return TOK_FLOAT_LITERAL; }
{INT}                  { yylval.ival = (int)strtol(yytext, NULL, 10);
                         return TOK_INT_LITERAL; }
\'([^'\\\n]|\\.)\'     { yylval.cval = parse_char_literal(yytext);
                         return TOK_CHAR_LITERAL; }
\"([^"\\\n]|\\.)*\"    { yylval.sval = parse_string_literal(yytext, yyleng);
                         return TOK_STRING_LITERAL; }
{INT}{ID}              { fprintf(stderr, "Error lexico en linea %d: variables deben empezar con _ o letras ('%s')\n",
                                 yylineno, yytext);
                         return YYerror; }
{ID}                   { yylval.sval = copy_lexeme(yytext, yyleng);
                         return TOK_IDENTIFIER; }

<<EOF>>                { return YYEOF; }

.                      { fprintf(stderr, "Error lexico en linea %d: caracter no reconocido ('%s')\n",
                                 yylineno, yytext);
                         return YYerror; }

%%