format ELF64

public create_array
public fill_random
public count_primes
public get_odd_numbers
public count_even
public free_array

section '.text' executable

; ----------------------------------------
; Создание массива через mmap
; int* create_array(size_t n)
; ----------------------------------------

create_array:
    test rdi, rdi
    jz .fail

    mov rax, 0x3FFFFFFFFFFFFFFF
    cmp rdi, rax
    ja .fail

    shl rdi, 2

    mov rsi, rdi
    xor edi, edi
    mov edx, 3
    mov r10d, 0x22
    mov r8, -1
    xor r9d, r9d
    mov eax, 9
    syscall

    cmp rax, -4095
    jae .fail

    ret

.fail:
    xor eax, eax
    ret


; ----------------------------------------
; Заполнение массива случайными числами
; void fill_random(int* arr, size_t n)
; ----------------------------------------

fill_random:
    push rbx
    push r12
    push r13

    mov rbx, rdi
    mov r12, rsi
    xor r13d, r13d

.loop:
    cmp r13, r12
    jae .done

    mov eax, [random_seed]

    ; Генератор xorshift32
    mov edx, eax
    shl edx, 13
    xor eax, edx

    mov edx, eax
    shr edx, 17
    xor eax, edx

    mov edx, eax
    shl edx, 5
    xor eax, edx

    mov [random_seed], eax

    ; Число от 0 до 99
    xor edx, edx
    mov ecx, 100
    div ecx

    mov [rbx + r13*4], edx

    inc r13
    jmp .loop

.done:
    pop r13
    pop r12
    pop rbx
    ret


; ----------------------------------------
; Подсчёт простых чисел
; size_t count_primes(int* arr, size_t n)
; ----------------------------------------

count_primes:
    push rbx
    push r12
    push r13
    push r14
    push r15

    mov rbx, rdi
    mov r12, rsi
    xor r13d, r13d
    xor r14d, r14d

.next_number:
    cmp r13, r12
    jae .finish

    mov r15d, [rbx + r13*4]

    cmp r15d, 2
    jl .next

    mov ecx, 2

.check_divisor:
    mov eax, ecx
    imul eax, ecx

    cmp eax, r15d
    jg .is_prime

    mov eax, r15d
    xor edx, edx
    div ecx

    test edx, edx
    jz .next

    inc ecx
    jmp .check_divisor

.is_prime:
    inc r14

.next:
    inc r13
    jmp .next_number

.finish:
    mov rax, r14

    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret


; ----------------------------------------
; Получение массива нечётных чисел
; int* get_odd_numbers(int* arr, size_t n,
;                      size_t* out_count)
; ----------------------------------------

get_odd_numbers:
    push rbx
    push r12
    push r13
    push r14
    push r15

    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx

    mov qword [r13], 0

    mov rdi, r12
    call create_array

    test rax, rax
    jz .finish

    mov r14, rax
    xor r15d, r15d

    xor ecx, ecx

.loop:
    cmp rcx, r12
    jae .done

    mov eax, [rbx + rcx*4]

    test eax, 1
    jz .skip

    mov [r14 + r15*4], eax
    inc r15

.skip:
    inc rcx
    jmp .loop

.done:
    mov [r13], r15
    mov rax, r14
    jmp .finish

.finish:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret


; ----------------------------------------
; Подсчёт чётных чисел
; size_t count_even(int* arr, size_t n)
; ----------------------------------------

count_even:
    xor eax, eax
    xor ecx, ecx

.loop:
    cmp rcx, rsi
    jae .done

    test dword [rdi + rcx*4], 1
    jnz .skip

    inc rax

.skip:
    inc rcx
    jmp .loop

.done:
    ret


; ----------------------------------------
; Освобождение памяти через munmap
; void free_array(int* arr, size_t n)
; ----------------------------------------

free_array:
    test rdi, rdi
    jz .done

    shl rsi, 2
    mov eax, 11
    syscall

.done:
    ret


section '.data' writeable

random_seed dd 123456789
