#ifndef TYPES_H
#define TYPES_H

typedef enum {
    TYPE_ERROR = 0,
    TYPE_SIGNED,     /* s: [-128, 127] */
    TYPE_UNSIGNED,   /* u: [0, 255] */
    TYPE_BOTH        /* Literal [0, 127] */
} DataType;

typedef enum {
    REL_NONE = 0,
    REL_EQ, 
    REL_NEQ,
    REL_LT, 
    REL_LE, 
    REL_GT, 
    REL_GE  
} RelOp;

#endif