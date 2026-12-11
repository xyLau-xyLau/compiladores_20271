#include "codegen.h"

static void fmt_68hc11_op(Operand o, char *buf, size_t sz) {
    if (o.is_const) {
        unsigned int byte_val = (unsigned int)(o.const_val & 0xFF);
        snprintf(buf, sz, "#$%02X", byte_val);
    } else {
        snprintf(buf, sz, "%s", o.name);
    }
}

static const char *branch_68hc11(RelOp r, DataType cmp_type) {
    int is_signed = (cmp_type == TYPE_SIGNED);
    switch (r) {
        case REL_EQ:  return "BEQ";
        case REL_NEQ: return "BNE";
        case REL_LT:  return is_signed ? "BLT" : "BLO";
        case REL_LE:  return is_signed ? "BLE" : "BLS";
        case REL_GT:  return is_signed ? "BGT" : "BHI";
        case REL_GE:  return is_signed ? "BGE" : "BHS";
        default:      return "NOP";
    }
}

/* Determina si una instruccion TAC introduce una variable o temporal nuevo */
static int tac_defines_storage(const TacInstr *i) {
    switch (i->op) {
        case TAC_DECL:
        case TAC_ADD:
        case TAC_SUB:
        case TAC_AND:
        case TAC_OR:
        case TAC_XOR:
            return 1;
        case TAC_ASSIGN:
            return i->is_decl;
        default:
            return 0;
    }
}

void asm68hc11_generate(const TacInstr *tac_list, FILE *out) {
    char op1[64], op2[64];

    /* Pasada 1 sobre TAC: seccion de datos ($0000) */
    fprintf(out, "        ORG $0000\n");
    for (const TacInstr *i = tac_list; i; i = i->next) {
        if (tac_defines_storage(i)) {
            fprintf(out, "%-8s RMB 1\n", i->res.name);
        }
    }

    /* Pasada 2 sobre TAC: seccion de codigo ($C000) */
    fprintf(out, "\n        ORG $C000\n");
    for (const TacInstr *i = tac_list; i; i = i->next) {
        switch (i->op) {
            case TAC_DECL:
                /* Solo reserva memoria en ORG $0000; no emite instrucciones */
                break;

            case TAC_ASSIGN:
                if (i->arg1.is_const && i->arg1.const_val == 0) {
                    fprintf(out, "        CLR %s\n", i->res.name);
                } else {
                    fmt_68hc11_op(i->arg1, op1, sizeof(op1));
                    fprintf(out, "        LDAA %s\n", op1);
                    fprintf(out, "        STAA %s\n", i->res.name);
                }
                break;
            case TAC_ADD:
            case TAC_SUB:
            case TAC_AND:
            case TAC_OR:
            case TAC_XOR: {
                const char *mnem = (i->op == TAC_ADD) ? "ADDA" :
                                   (i->op == TAC_SUB) ? "SUBA" :
                                   (i->op == TAC_AND) ? "ANDA" :
                                   (i->op == TAC_OR)  ? "ORAA" : "EORA";
                fmt_68hc11_op(i->arg1, op1, sizeof(op1));
                fmt_68hc11_op(i->arg2, op2, sizeof(op2));
                fprintf(out, "        LDAA %s\n", op1);
                fprintf(out, "        %s %s\n", mnem, op2);
                fprintf(out, "        STAA %s\n", i->res.name);
                break;
            }
            case TAC_LABEL:
                fprintf(out, "%s:\n", i->res.name);
                break;
            case TAC_GOTO:
                fprintf(out, "        JMP %s\n", i->res.name);
                break;
            case TAC_IF_GOTO:
                fmt_68hc11_op(i->arg1, op1, sizeof(op1));
                fmt_68hc11_op(i->arg2, op2, sizeof(op2));
                fprintf(out, "        LDAA %s\n", op1);
                fprintf(out, "        CMPA %s\n", op2);
                fprintf(out, "        %s %s\n",
                        branch_68hc11(i->relop, i->cmp_type), i->res.name);
                break;
        }
    }
}