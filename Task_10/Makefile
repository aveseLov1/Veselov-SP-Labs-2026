ASM = fasm
CC = gcc
TARGET = Task_10

all: $(TARGET)

Task_10.o: Task_10.asm
	$(ASM) $< $@

$(TARGET): Task_10.o
	$(CC) -no-pie $< -o $@ -lm

run: $(TARGET)
	./$(TARGET)

clean:
	rm -f Task_10.o $(TARGET)

.PHONY: all run clean
