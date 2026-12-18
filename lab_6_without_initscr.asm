format ELF64 executable
entry main

; ---- системные вызовы Linux x86-64 ----
SYS_read      = 0
SYS_write     = 1
SYS_ioctl     = 16
SYS_nanosleep = 35
SYS_exit      = 60
SYS_fcntl     = 72

; ---- ioctl ----
TIOCGWINSZ    = 0x5413

; ---- fcntl ----
F_SETFL       = 4
O_NONBLOCK    = 0x800

segment writeable

    winsz       dw 0, 0, 0, 0

    delay_ms    dd 80
    current_col dd 31          ; 31 = красный, 32 = зелёный (ANSI)

    ; ANSI: очистка экрана + скрытие курсора
    init_seq    db 27, '[2J', 27, '[?25l'
    init_len    = $ - init_seq

    ; ANSI: показать курсор + сброс атрибутов
    fini_seq    db 27, '[?25h', 27, '[0m'
    fini_len    = $ - fini_seq

    ; Буфер для вывода: ESC [ <col> m <ch> ESC [ 0 m
    outbuf      db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

    ; Буфер для перемещения курсора: ESC [ row ; col H
    movebuf     db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

segment executable

main:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    push r15
    sub  rsp, 8

    ; ---- неблокирующий stdin: fcntl(0, F_SETFL, O_NONBLOCK) ----
    mov  eax, SYS_fcntl
    xor  edi, edi
    mov  esi, F_SETFL
    mov  edx, O_NONBLOCK
    syscall

    ; ---- очистка экрана и скрытие курсора ----
    mov  eax, SYS_write
    mov  edi, 1
    lea  rsi, [init_seq]
    mov  edx, init_len
    syscall

    ; ---- получить размер терминала ----
    mov  eax, SYS_ioctl
    mov  edi, 1
    mov  esi, TIOCGWINSZ
    lea  rdx, [winsz]
    syscall

    movzx r15d, word [winsz]        ; rows
    movzx ebx,  word [winsz + 2]    ; cols

    test r15d, r15d
    jnz  .rows_ok
    mov  r15d, 24
.rows_ok:
    test ebx, ebx
    jnz  .cols_ok
    mov  ebx, 80
.cols_ok:

    ; ---- начальная позиция: правый верхний угол ----
    xor  r12d, r12d                 ; row = 0
    mov  r13d, ebx
    dec  r13d                       ; col = cols-1
    mov  r14d, -1                   ; direction = left
    mov  dword [current_col], 31    ; красный

.loop:

    ; ---- неблокирующее чтение клавиши ----
    sub  rsp, 16
    mov  eax, SYS_read
    xor  edi, edi
    mov  rsi, rsp
    mov  edx, 1
    syscall
    test eax, eax
    jle  .no_key
    movzx eax, byte [rsp]

    cmp  al, 'r'
    je   .exit
    cmp  al, 'h'
    jne  .no_key

    mov  eax, [delay_ms]
    cmp  eax, 20
    jbe  .reset_speed
    sub  eax, 10
    mov  [delay_ms], eax
    jmp  .no_key
.reset_speed:
    mov  dword [delay_ms], 100
.no_key:
    add  rsp, 16

    ; ---- выбрать символ (сохраняем в r10b!) ----
    cmp  r14d, -1
    jne  .draw_right

    test r13d, r13d
    jz   .arrow_left
    mov  r10b, '-'
    jmp  .print
.arrow_left:
    mov  r10b, '<'
    jmp  .print

.draw_right:
    mov  eax, ebx
    dec  eax
    cmp  r13d, eax
    je   .arrow_right
    mov  r10b, '-'
    jmp  .print
.arrow_right:
    mov  r10b, '>'

.print:
    ; ---- сформировать ESC [ row ; col H ----
    lea  rdi, [movebuf]
    mov  byte [rdi], 27
    mov  byte [rdi+1], '['
    inc  rdi
    inc  rdi
    mov  eax, r12d
    inc  eax
    call .utoa
    mov  byte [rdi], ';'
    inc  rdi
    mov  eax, r13d
    inc  eax
    call .utoa
    mov  byte [rdi], 'H'
    inc  rdi

    ; ---- вывести movebuf ----
    mov  rdx, rdi
    lea  rsi, [movebuf]
    sub  rdx, rsi
    mov  eax, SYS_write
    mov  edi, 1
    syscall

    ; ---- сформировать ESC [ col m <ch> ESC [ 0 m ----
    lea  rdi, [outbuf]
    mov  byte [rdi], 27
    mov  byte [rdi+1], '['
    inc  rdi
    inc  rdi
    mov  eax, [current_col]
    call .utoa
    mov  byte [rdi], 'm'
    inc  rdi
    mov  byte [rdi], r10b           ; символ
    inc  rdi
    mov  byte [rdi], 27
    mov  byte [rdi+1], '['
    mov  byte [rdi+2], '0'
    mov  byte [rdi+3], 'm'
    add  rdi, 4

    lea  rsi, [outbuf]
    mov  rdx, rdi
    sub  rdx, rsi
    mov  eax, SYS_write
    mov  edi, 1
    syscall

    ; ---- задержка ----
    mov  edi, [delay_ms]
    call .sleep_ms

    ; ---- движение ----
    cmp  r14d, -1
    jne  .move_right
    test r13d, r13d
    jz   .turn_right
    dec  r13d
    jmp  .loop
.turn_right:
    mov  eax, r12d
    add  eax, 2
    cmp  eax, r15d
    jae  .restart
    add  r12d, 2
    mov  r14d, 1
    jmp  .loop

.move_right:
    mov  eax, ebx
    dec  eax
    cmp  r13d, eax
    je   .turn_left
    inc  r13d
    jmp  .loop
.turn_left:
    mov  eax, r12d
    add  eax, 2
    cmp  eax, r15d
    jae  .restart
    add  r12d, 2
    mov  r13d, ebx
    dec  r13d
    mov  r14d, -1
    jmp  .loop

.restart:
    xor  r12d, r12d
    mov  r13d, ebx
    dec  r13d
    mov  r14d, -1
    cmp  dword [current_col], 31
    jne  .set_red
    mov  dword [current_col], 32
    jmp  .loop
.set_red:
    mov  dword [current_col], 31
    jmp  .loop

.exit:
    mov  eax, SYS_write
    mov  edi, 1
    lea  rsi, [fini_seq]
    mov  edx, fini_len
    syscall

    xor  eax, eax
    add  rsp, 8
    pop  r15
    pop  r14
    pop  r13
    pop  r12
    pop  rbp
    pop  rbx
    ret

; ============================================================
; .utoa: eax = число, rdi = буфер; пишет десятичные цифры,
;        продвигает rdi. Использует r8, r9.
; ============================================================
.utoa:
    mov  r8d, eax
    mov  r9d, 0
    mov  ecx, 10
    test r8d, r8d
    jnz  .div_loop
    mov  byte [rdi], '0'
    inc  rdi
    ret
.div_loop:
    xor  edx, edx
    mov  eax, r8d
    div  ecx
    mov  r8d, eax
    push rdx
    inc  r9d
    test r8d, r8d
    jnz  .div_loop
.rev_loop:
    pop  rax
    add  al, '0'
    mov  [rdi], al
    inc  rdi
    dec  r9d
    jnz  .rev_loop
    ret

; ============================================================
; .sleep_ms: edi = миллисекунды; nanosleep
; ============================================================
.sleep_ms:
    sub  rsp, 16
    mov  eax, edi
    xor  edx, edx
    mov  ecx, 1000
    div  ecx
    mov  [rsp], rax
    mov  eax, edx
    imul eax, eax, 1000000
    mov  [rsp+8], rax
    mov  eax, SYS_nanosleep
    mov  rdi, rsp
    xor  esi, esi
    syscall
    add  rsp, 16
    ret
