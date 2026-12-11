CC      = gcc
CFLAGS  = -Wall -Wextra
BISON   = bison
FLEX    = flex

TARGET  = compilador
SRCS    = ast.c symtab.c semantic.c tac.c codegen.c
HEADERS = types.h ast.h symtab.h semantic.h tac.h codegen.h
GEN     = proyecto.tab.c proyecto.tab.h lex.yy.c

.PHONY: all clean

all: $(TARGET)

$(TARGET): proyecto.y proyecto.l $(SRCS) $(HEADERS)
	$(BISON) -d proyecto.y
	$(FLEX) proyecto.l
	$(CC) $(CFLAGS) proyecto.tab.c lex.yy.c $(SRCS) -o $(TARGET)

clean:
	rm -f $(TARGET) $(GEN) 