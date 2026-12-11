#ifndef SEMANTIC_H
#define SEMANTIC_H

#include "ast.h"

/* Fase 2: valida tipos, rangos de literales, asignaciones y destinos de salto */
void semantic_check(AstNode *program);

#endif
