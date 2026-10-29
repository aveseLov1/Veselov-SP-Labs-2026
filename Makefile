ASM = fasm
CC = gcc

TARGET = HomeWork

all: $(TARGET)

array.o: array.asm
	$(ASM) array.asm array.o

main.o: main.c
	$(CC) -Wall -Wextra -c main.c -o main.o

$(TARGET): main.o array.o
	$(CC) -no-pie main.o array.o -o $(TARGET)

clean:
	rm -f *.o $(TARGET)

run: $(TARGET)
	./$(TARGET)
