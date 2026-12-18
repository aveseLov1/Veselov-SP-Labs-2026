format ELF64
public main

extrn printf
extrn cos

section '.data' writeable

    ; Константы
    one       dq 1.0
    four      dq 4.0
    pi2       dq 9.869604401089358

    ; Значения X
    x_values  dq 0.5, 1.0, 1.5, 2.0, 2.5, 3.0

    ; Значения точности
    eps_values dq 1.0e-2, 1.0e-3, 1.0e-4

    ; Рабочие переменные
    xval      dq 0.0
    epsval    dq 0.0
    cos_ref   dq 0.0
    numerator dq 0.0

    product   dq 1.0
    k         dq 1

    xidx      dq 0
    epsidx    dq 0

    max_terms dq 100000

    ; Форматы вывода
    header db '       X', 9, ' Accuracy', 9, 'Multipliers', 10, 0
    linefmt db '%10.4f', 9, '%10.1e', 9, '%8ld', 10, 0


section '.text' executable

main:

    push rbp
    mov rbp, rsp

    ; Вывод заголовка таблицы
    lea rdi, [header]
    xor eax, eax
    call printf

    mov qword [xidx], 0

x_loop:

    mov rax, [xidx]
    cmp rax, 6
    jge finish

    ; Загружаем X
    movsd xmm0, [x_values + rax*8]
    movsd [xval], xmm0

    mov qword [epsidx], 0

eps_loop:

    mov rax, [epsidx]
    cmp rax, 3
    jge next_x

    ; Загружаем точность
    movsd xmm0, [eps_values + rax*8]
    movsd [epsval], xmm0

    ; Вычисляем количество множителей
    call count_terms

    ; RAX содержит количество множителей
    mov rdx, rax

    ; Аргументы printf: X и точность
    movsd xmm0, [xval]
    movsd xmm1, [epsval]
    lea rdi, [linefmt]

    ; Два аргумента с плавающей точкой в XMM
    xor eax, eax
    mov al, 2
    call printf

    inc qword [epsidx]
    jmp eps_loop

next_x:
    inc qword [xidx]
    jmp x_loop

finish:
    xor eax, eax
    leave
    ret


; ----------------------------------------------------------
; count_terms
;
; P(n) = PRODUCT(1 - 4*x^2 / ((2*k-1)^2 * pi^2))
;
; Остановка при abs(P(n) - cos(x)) <= epsilon.
; Возвращает RAX = количество использованных множителей.
; ----------------------------------------------------------

count_terms:

    push rbp
    mov rbp, rsp

    ; Эталонное значение cos(x) используется только
    ; для оценки погрешности.
    movsd xmm0, [xval]
    call cos
    movsd [cos_ref], xmm0

    ; Числитель 4*x^2
    movsd xmm0, [xval]
    mulsd xmm0, xmm0
    mulsd xmm0, [four]
    movsd [numerator], xmm0

    ; Начальное произведение P = 1
    movsd xmm4, [one]
    movsd [product], xmm4
    mov qword [k], 1

calculate_loop:

    ; odd = 2*k - 1
    mov rax, [k]
    lea rdx, [rax*2-1]

    ; denominator = odd^2 * pi^2
    cvtsi2sd xmm1, rdx
    mulsd xmm1, xmm1
    mulsd xmm1, [pi2]

    ; factor = 1 - 4*x^2 / denominator
    movsd xmm2, [numerator]
    divsd xmm2, xmm1
    movsd xmm3, [one]
    subsd xmm3, xmm2

    ; P = P * factor
    mulsd xmm4, xmm3
    movsd [product], xmm4

    ; error = abs(P - cos(x))
    movsd xmm0, xmm4
    subsd xmm0, [cos_ref]

    ; Сброс знакового бита: abs(error)
    movq rdx, xmm0
    btr rdx, 63
    movq xmm0, rdx

    ; Проверка заданной точности
    ucomisd xmm0, [epsval]
    jbe calculation_done

    ; Защита от бесконечного цикла
    cmp qword [k], 100000
    jae calculation_done

    inc qword [k]
    jmp calculate_loop

calculation_done:
    mov rax, [k]
    leave
    ret
