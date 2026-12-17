format ELF64 executable 3
entry start

; SeaBattle client, Linux x86-64, FASM.
; Connects to 127.0.0.1:5000 by default.
; Enter shots as A1..J10.

segment readable executable

start:
    ; socket(AF_INET, SOCK_STREAM, 0)
    mov eax, 41
    mov edi, 2
    mov esi, 1
    xor edx, edx
    syscall
    test rax, rax
    js fatal
    mov r12, rax

    ; connect()
    mov eax, 42
    mov rdi, r12
    mov rsi, sockaddr
    mov edx, 16
    syscall
    test rax, rax
    js fatal

    mov rdi, 1
    mov rsi, msg_connect
    mov edx, msg_connect_len
    call stdout_write

    ; Receive the 10x10 own board (100 bytes).
    mov rdi, r12
    mov rsi, raw_board
    mov edx, 100
    call socket_read_exact
    test rax, rax
    js fatal

    ; Convert server ship IDs to display characters S and .
    xor ecx, ecx
.convert_board:
    cmp ecx, 100
    jae .board_done
    cmp byte [raw_board+rcx], 0
    je .water
    mov byte [own_board+rcx], 'S'
    jmp .next_cell
.water:
    mov byte [own_board+rcx], '~'
.next_cell:
    inc ecx
    jmp .convert_board
.board_done:
    mov rdi, enemy_board
    mov ecx, 100
    mov al, '?'
    rep stosb

    mov rdi, title_intro
    call write_cstr

    ; Show both boards immediately, even while waiting for the opponent.
    call show_boards

client_loop:
    mov rdi, r12
    mov rsi, packet
    mov edx, 4
    call socket_read_exact
    test rax, rax
    js disconnected

    mov al, [packet]
    cmp al, 'T'
    je your_turn
    cmp al, 'W'
    je waiting_turn
    cmp al, 'R'
    je shot_result
    cmp al, 'E'
    je enemy_shot
    cmp al, 'I'
    je invalid_shot
    cmp al, 'V'
    je victory
    cmp al, 'L'
    je defeat
    jmp client_loop

your_turn:
    call show_boards
.input_again:
    mov rdi, prompt_shot
    call write_cstr

    ; Read coordinate such as B5 or J10.
    xor eax, eax
    xor edi, edi
    mov rsi, inputbuf
    mov edx, 32
    syscall
    test rax, rax
    jle disconnected
    mov [input_len], eax

    ; Column letter A..J (case-insensitive).
    mov al, [inputbuf]
    cmp al, 'a'
    jb .column_upper
    cmp al, 'j'
    ja .bad_input
    sub al, 32
.column_upper:
    cmp al, 'A'
    jb .bad_input
    cmp al, 'J'
    ja .bad_input
    sub al, 'A'
    mov [shotbuf+1], al

    ; Row number 1..10.
    mov al, [inputbuf+1]
    cmp al, '1'
    jb .bad_input
    cmp al, '9'
    ja .bad_input
    sub al, '0'
    mov bl, al
    cmp bl, 1
    jne .row_ready
    cmp dword [input_len], 3
    jb .row_ready
    cmp byte [inputbuf+2], '0'
    jne .row_ready
    mov bl, 10
.row_ready:
    dec bl
    mov [shotbuf], bl

    mov rdi, r12
    mov rsi, shotbuf
    mov edx, 2
    call socket_write_all
    test rax, rax
    js disconnected
    jmp client_loop

.bad_input:
    mov rdi, msg_bad_coord
    call write_cstr
    jmp .input_again

waiting_turn:
    mov rdi, msg_wait
    call write_cstr
    jmp client_loop

shot_result:
    ; Update opponent's visible board.
    movzx eax, byte [packet+1]
    imul eax, 10
    movzx ebx, byte [packet+2]
    add eax, ebx
    cmp byte [packet+3], 'M'
    je .mark_miss
    mov byte [enemy_board+rax], 'X'
    cmp byte [packet+3], 'S'
    jne .result_hit
    mov rdi, msg_sunk
    call write_cstr
    jmp .result_show
.mark_miss:
    mov byte [enemy_board+rax], 'O'
    mov rdi, msg_miss
    call write_cstr
    jmp .result_show
.result_hit:
    mov rdi, msg_hit
    call write_cstr
.result_show:
    call show_boards
    jmp client_loop

enemy_shot:
    ; Update our own board with the opponent's shot result.
    movzx eax, byte [packet+1]
    imul eax, 10
    movzx ebx, byte [packet+2]
    add eax, ebx
    cmp byte [packet+3], 'M'
    je .enemy_miss
    mov byte [own_board+rax], 'X'
    cmp byte [packet+3], 'S'
    jne .enemy_hit
    mov rdi, msg_our_sunk
    call write_cstr
    jmp .enemy_show
.enemy_miss:
    mov byte [own_board+rax], 'O'
    mov rdi, msg_enemy_miss
    call write_cstr
    jmp .enemy_show
.enemy_hit:
    mov rdi, msg_our_hit
    call write_cstr
.enemy_show:
    call show_boards
    jmp client_loop

invalid_shot:
    mov rdi, msg_invalid
    call write_cstr
    jmp client_loop

victory:
    mov rdi, msg_victory
    call write_cstr
    jmp close_client

defeat:
    mov rdi, msg_defeat
    call write_cstr
    jmp close_client

disconnected:
    mov rdi, msg_disconnect
    call write_cstr
    jmp close_client

; Display both boards.
show_boards:
    mov rdi, own_board
    mov rsi, title_own
    call print_board
    mov rdi, enemy_board
    mov rsi, title_enemy
    call print_board
    ret

; print_board(board pointer in RDI, title pointer in RSI)
print_board:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov rbx, rdi
    mov r12, rsi
    mov rdi, r12
    call write_cstr

    mov rdi, 1
    mov rsi, column_header
    mov edx, column_header_len
    call stdout_write

    xor r13d, r13d
.row_loop:
    cmp r13d, 10
    jae .done
    cmp r13d, 9
    je .row_ten
    mov byte [rowbuf], ' '
    mov eax, r13d
    add al, '1'
    mov [rowbuf+1], al
    mov byte [rowbuf+2], ' '
    jmp .fill_row
.row_ten:
    mov byte [rowbuf], '1'
    mov byte [rowbuf+1], '0'
    mov byte [rowbuf+2], ' '
.fill_row:
    xor r14d, r14d
.cell_loop:
    cmp r14d, 10
    jae .row_end
    mov eax, r13d
    imul eax, 10
    add eax, r14d
    mov dl, [rbx+rax]
    lea rax, [r14*2+3]
    mov [rowbuf+rax], dl
    cmp r14d, 9
    je .next_cell
    inc rax
    mov byte [rowbuf+rax], ' '
.next_cell:
    inc r14d
    jmp .cell_loop
.row_end:
    mov byte [rowbuf+22], 10
    mov eax, 1
    mov edi, 1
    mov rsi, rowbuf
    mov edx, 23
    syscall
    inc r13d
    jmp .row_loop
.done:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

write_cstr:
    ; RDI = zero-terminated string
    mov rsi, rdi
    xor edx, edx
.count:
    cmp byte [rsi+rdx], 0
    je .send
    inc rdx
    jmp .count
.send:
    mov eax, 1
    mov edi, 1
    syscall
    ret

stdout_write:
    mov eax, 1
    syscall
    ret

socket_write_all:
    push rbx
    push r12
    mov rbx, rsi
    mov r12, rdx
.write_loop:
    test r12, r12
    jz .write_ok
    mov eax, 44
    mov rsi, rbx
    mov rdx, r12
    mov r10d, 0x4000
    xor r8d, r8d
    xor r9d, r9d
    syscall
    test rax, rax
    jle .write_fail
    add rbx, rax
    sub r12, rax
    jmp .write_loop
.write_ok:
    xor eax, eax
    pop r12
    pop rbx
    ret
.write_fail:
    mov rax, -1
    pop r12
    pop rbx
    ret

socket_read_exact:
    push rbx
    push r12
    mov rbx, rsi
    mov r12, rdx
.read_loop:
    test r12, r12
    jz .read_ok
    mov eax, 45
    mov rsi, rbx
    mov rdx, r12
    xor r10d, r10d
    xor r8d, r8d
    xor r9d, r9d
    syscall
    test rax, rax
    jle .read_fail
    add rbx, rax
    sub r12, rax
    jmp .read_loop
.read_ok:
    xor eax, eax
    pop r12
    pop rbx
    ret
.read_fail:
    mov rax, -1
    pop r12
    pop rbx
    ret

close_client:
    mov eax, 3
    mov rdi, r12
    syscall
    mov eax, 60
    xor edi, edi
    syscall

fatal:
    mov eax, 60
    mov edi, 1
    syscall

segment readable writeable

sockaddr:
    dw 2
    dw 0x8813
    dd 0x0100007F
    dq 0

msg_connect db 'Connected to SeaBattle server. Waiting for the second player...',10
msg_connect_len = $ - msg_connect
db 0
msg_disconnect db 'Server disconnected.',10,0
msg_wait db 'Opponent is thinking... waiting for their move.',10,0
msg_bad_coord db 'Invalid coordinate. Use A1..J10.',10,0
msg_invalid db 'That cell was already targeted or the coordinate was invalid.',10,0
msg_hit db 'HIT!',10,0
msg_miss db 'MISS!',10,0
msg_sunk db 'SHIP SUNK!',10,0
msg_our_hit db 'Your ship was hit!',10,0
msg_our_sunk db 'One of your ships was sunk!',10,0
msg_enemy_miss db 'Opponent missed.',10,0
msg_victory db 'YOU WIN! All enemy ships destroyed.',10,0
msg_defeat db 'YOU LOSE! Your fleet was destroyed.',10,0
prompt_shot db 'Your turn. Enter target (A1-J10): ',0
title_intro db 'Fleet: 1x4, 2x3, 3x2, 4x1. Ships are placed automatically.',10,0
title_own db 10,'YOUR FIELD (S=ship, X=hit, O=miss, ~=water)',10,0
title_enemy db 10,'ENEMY FIELD (X=hit, O=miss, ?=unknown)',10,0
column_header db '   A B C D E F G H I J',10
column_header_len = $ - column_header

align 8
raw_board rb 100
own_board rb 100
enemy_board rb 100
packet rb 4
shotbuf rb 2
inputbuf rb 32
input_len dd 0
rowbuf rb 23
