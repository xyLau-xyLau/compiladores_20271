#ifndef CODEGEN_H
#define CODEGEN_H

#include "tac.h"
#include <stdio.h>

/* Fase 4: traduce exclusivamente una lista TAC a ensamblador Motorola 68HC11 */
void asm68hc11_generate(const TacInstr *tac_list, FILE *out);

#endif