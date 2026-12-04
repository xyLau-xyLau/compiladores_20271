CC     = gcc
CFLAGS = -Wall -Wextra
BISON  = bison
FLEX   = flex
TARGET = parser

.PHONY: all clean

all: $(TARGET)

$(TARGET): practica07.tab.c lex.yy.c
	$(CC) $(CFLAGS) lex.yy.c practica07.tab.c -o $(TARGET)

practica07.tab.c practica07.tab.h: practica07.y
	$(BISON) -d practica07.y

lex.yy.c: practica07.l practica07.tab.h
	$(FLEX) practica07.l

clean:
	rm -f $(TARGET) lex.yy.c practica07.tab.c practica07.tab.h