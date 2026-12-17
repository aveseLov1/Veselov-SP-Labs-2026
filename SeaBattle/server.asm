
format ELF64 executable 3
entry start

; SeaBattle server, Linux x86-64, FASM.
; Random fleet generation for both players.
;
; TCP protocol:
;   initial: 100 board bytes (0=water, 1..10=ship ID)
;   client -> server: 2 bytes (row, column)
;   server -> client: 4 bytes [kind,row,col,result]
;
; Fleet: 1x4, 2x3, 3x2, 4x1.
; Ships cannot touch, including diagonally.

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

    ; bind 0.0.0.0:5000
    mov eax, 49
    mov rdi, r12
    mov rsi, sockaddr
    mov edx, 16
    syscall
    test rax, rax
    js fatal

    ; listen
    mov eax, 50
    mov rdi, r12
    mov esi, 2
    syscall
    test rax, rax
    js fatal

    mov rdi, 1
    mov rsi, msg_wait
    mov edx, msg_wait_len
    call stdout_write

    ; Accept player 1.
    mov eax, 43
    mov rdi, r12
    xor esi, esi
    xor edx, edx
    syscall
    test rax, rax
    js fatal
    mov r13, rax

    mov rdi, 1
    mov rsi, msg_p1
    mov edx, msg_p1_len
    call stdout_write

    ; Accept player 2.
    mov eax, 43
    mov rdi, r12
    xor esi, esi
    xor edx, edx
    syscall
    test rax, rax
    js fatal
    mov r14, rax

    mov rdi, 1
    mov rsi, msg_p2
    mov edx, msg_p2_len
    call stdout_write

    ; Generate independent random boards.
    mov rdi, board1
    call generate_board
    test rax, rax
    js fatal

    mov rdi, board2
    call generate_board
    test rax, rax
    js fatal

    ; Send each player only their own board.
    mov rdi, r13
    mov rsi, board1
    mov edx, 100
    call socket_write_all
    test rax, rax
    js fatal

    mov rdi, r14
    mov rsi, board2
    mov edx, 100
    call socket_write_all
    test rax, rax
    js fatal

    mov byte [turn], 0
    mov dword [hits1], 0
    mov dword [hits2], 0

game_loop:
    ; Send T to active player and W to opponent.
    mov byte [packet], 'T'
    mov byte [packet+1], 0
    mov byte [packet+2], 0
    mov byte [packet+3], 0

    cmp byte [turn], 0
    jne .player2_turn

    ; Player 1 turn.
    mov rdi, r13
    mov rsi, packet
    mov edx, 4
    call socket_write_all
    test rax, rax
    js fatal

    mov byte [packet], 'W'
    mov rdi, r14
    mov rsi, packet
    mov edx, 4
    call socket_write_all
    test rax, rax
    js fatal

    mov rdi, r13
    mov rsi, shotbuf
    mov edx, 2
    call socket_read_exact
    test rax, rax
    js fatal

    ; Validate coordinates.
    movzx eax, byte [shotbuf]
    cmp eax, 9
    ja invalid_shot

    movzx ebx, byte [shotbuf+1]
    cmp ebx, 9
    ja invalid_shot

    imul eax, 10
    add eax, ebx
    mov r15d, eax

    cmp byte [shots1+r15], 0
    jne invalid_shot

    mov byte [shots1+r15], 1

    ; Player 1 shoots at player 2.
    movzx ebx, byte [board2+r15]
    test ebx, ebx
    jz .p1_miss

    dec byte [remaining2+rbx]
    inc dword [hits2]

    mov byte [shot_result], 'H'

    cmp byte [remaining2+rbx], 0
    jne .p1_result

    mov byte [shot_result], 'S'
    jmp .p1_result

.p1_miss:
    mov byte [shot_result], 'M'

.p1_result:
    ; R packet to shooter.
    mov byte [packet], 'R'
    mov al, [shotbuf]
    mov [packet+1], al
    mov al, [shotbuf+1]
    mov [packet+2], al
    mov al, [shot_result]
    mov [packet+3], al

    mov rdi, r13
    mov rsi, packet
    mov edx, 4
    call socket_write_all
    test rax, rax
    js fatal

    ; E packet to defender.
    mov byte [packet], 'E'
    mov al, [shotbuf]
    mov [packet+1], al
    mov al, [shotbuf+1]
    mov [packet+2], al
    mov al, [shot_result]
    mov [packet+3], al

    mov rdi, r14
    mov rsi, packet
    mov edx, 4
    call socket_write_all
    test rax, rax
    js fatal

    cmp dword [hits2], 20
    jne .p1_continue

    ; Player 1 wins.
    mov byte [packet], 'V'
    mov rdi, r13
    mov rsi, packet
    mov edx, 4
    call socket_write_all

    mov byte [packet], 'L'
    mov rdi, r14
    mov rsi, packet
    mov edx, 4
    call socket_write_all

    jmp shutdown

.p1_continue:
    ; Hit or sunk: player continues.
    cmp byte [shot_result], 'M'
    jne game_loop

    mov byte [turn], 1
    jmp game_loop

.player2_turn:
    ; Player 2 turn.
    mov rdi, r14
    mov rsi, packet
    mov edx, 4
    call socket_write_all
    test rax, rax
    js fatal

    mov byte [packet], 'W'
    mov rdi, r13
    mov rsi, packet
    mov edx, 4
    call socket_write_all
    test rax, rax
    js fatal

    mov rdi, r14
    mov rsi, shotbuf
    mov edx, 2
    call socket_read_exact
    test rax, rax
    js fatal

    ; Validate coordinates.
    movzx eax, byte [shotbuf]
    cmp eax, 9
    ja invalid_shot

    movzx ebx, byte [shotbuf+1]
    cmp ebx, 9
    ja invalid_shot

    imul eax, 10
    add eax, ebx
    mov r15d, eax

    cmp byte [shots2+r15], 0
    jne invalid_shot

    mov byte [shots2+r15], 1

    ; Player 2 shoots at player 1.
    movzx ebx, byte [board1+r15]
    test ebx, ebx
    jz .p2_miss

    dec byte [remaining1+rbx]
    inc dword [hits1]

    mov byte [shot_result], 'H'

    cmp byte [remaining1+rbx], 0
    jne .p2_result

    mov byte [shot_result], 'S'
    jmp .p2_result

.p2_miss:
    mov byte [shot_result], 'M'

.p2_result:
    ; R packet to shooter.
    mov byte [packet], 'R'
    mov al, [shotbuf]
    mov [packet+1], al
    mov al, [shotbuf+1]
    mov [packet+2], al
    mov al, [shot_result]
    mov [packet+3], al

    mov rdi, r14
    mov rsi, packet
    mov edx, 4
    call socket_write_all
    test rax, rax
    js fatal

    ; E packet to defender.
    mov byte [packet], 'E'
    mov al, [shotbuf]
    mov [packet+1], al
    mov al, [shotbuf+1]
    mov [packet+2], al
    mov al, [shot_result]
    mov [packet+3], al

    mov rdi, r13
    mov rsi, packet
    mov edx, 4
    call socket_write_all
    test rax, rax
    js fatal

    cmp dword [hits1], 20
    jne .p2_continue

    ; Player 2 wins.
    mov byte [packet], 'V'
    mov rdi, r14
    mov rsi, packet
    mov edx, 4
    call socket_write_all

    mov byte [packet], 'L'
    mov rdi, r13
    mov rsi, packet
    mov edx, 4
    call socket_write_all

    jmp shutdown

.p2_continue:
    cmp byte [shot_result], 'M'
    jne game_loop

    mov byte [turn], 0
    jmp game_loop

invalid_shot:
    mov byte [packet], 'I'
    mov byte [packet+1], 0
    mov byte [packet+2], 0
    mov byte [packet+3], 0

    cmp byte [turn], 0
    jne .invalid_p2

    mov rdi, r13
    jmp .invalid_send

.invalid_p2:
    mov rdi, r14

.invalid_send:
    mov rsi, packet
    mov edx, 4
    call socket_write_all
    jmp game_loop


; ============================================================
; generate_board
;
; RDI = board pointer (100 bytes)
; RAX = 0 success, -1 failure
;
; Uses randomized candidate placements.
; Each placement is checked against the surrounding 8 cells.
; ============================================================

generate_board:
    push rbx
    push r12
    push r13
    push r14
    push r15

    mov [gen_board], rdi

    ; Clear board.
    mov rdi, [gen_board]
    xor eax, eax
    mov ecx, 100
    cld
    rep stosb

    mov byte [ship_id], 1

.ship_loop:
    cmp byte [ship_id], 11
    jae .success

    ; Get ship length.
    movzx eax, byte [ship_id]
    dec eax
    mov al, [ship_lengths+rax]
    mov [ship_len], al

    mov dword [attempts], 0

.retry:
    ; Limit attempts to prevent infinite loops.
    inc dword [attempts]
    cmp dword [attempts], 10000
    ja .failure

    ; Obtain random bytes from Linux getrandom.
    mov eax, 318
    mov rdi, randbuf
    mov esi, 3
    xor edx, edx
    syscall

    cmp rax, 3
    jne .retry

    ; Random starting row: 0..9.
    movzx eax, byte [randbuf]
    xor edx, edx
    mov ecx, 10
    div ecx
    mov [start_row], dl

    ; Random starting column: 0..9.
    movzx eax, byte [randbuf+1]
    xor edx, edx
    mov ecx, 10
    div ecx
    mov [start_col], dl

    ; Random orientation.
    mov al, [randbuf+2]
    and al, 1
    mov [orientation], al

    ; Check whether ship fits horizontally or vertically.
    cmp byte [orientation], 0
    jne .check_vertical

    movzx eax, byte [start_col]
    movzx edx, byte [ship_len]
    add eax, edx
    cmp eax, 10
    ja .retry
    jmp .calculate_bounds

.check_vertical:
    movzx eax, byte [start_row]
    movzx edx, byte [ship_len]
    add eax, edx
    cmp eax, 10
    ja .retry

.calculate_bounds:
    ; Calculate minimum row.
    mov al, [start_row]
    test al, al
    jz .row_min_zero

    dec al
    mov [r_min], al
    jmp .row_max

.row_min_zero:
    mov byte [r_min], 0

.row_max:
    movzx eax, byte [start_row]

    cmp byte [orientation], 0
    jne .row_max_vertical

    inc eax
    jmp .row_max_clamp

.row_max_vertical:
    movzx edx, byte [ship_len]
    add eax, edx

.row_max_clamp:
    cmp eax, 9
    jbe .save_row_max
    mov eax, 9

.save_row_max:
    mov [r_max], al

    ; Calculate minimum column.
    mov al, [start_col]
    test al, al
    jz .col_min_zero

    dec al
    mov [c_min], al
    jmp .col_max

.col_min_zero:
    mov byte [c_min], 0

.col_max:
    movzx eax, byte [start_col]

    cmp byte [orientation], 0
    jne .col_max_vertical

    movzx edx, byte [ship_len]
    add eax, edx
    jmp .col_max_clamp

.col_max_vertical:
    inc eax

.col_max_clamp:
    cmp eax, 9
    jbe .save_col_max
    mov eax, 9

.save_col_max:
    mov [c_max], al

    ; Check surrounding rectangle.
    mov al, [r_min]
    mov [scan_row], al

.scan_rows:
    mov al, [c_min]
    mov [scan_col], al

.scan_columns:
    movzx eax, byte [scan_row]
    imul eax, 10

    movzx edx, byte [scan_col]
    add eax, edx

    mov rbx, [gen_board]

    cmp byte [rbx+rax], 0
    jne .retry

    inc byte [scan_col]

    mov al, [scan_col]
    cmp al, [c_max]
    jbe .scan_columns

    inc byte [scan_row]

    mov al, [scan_row]
    cmp al, [r_max]
    jbe .scan_rows

    ; Placement is valid. Place the ship.
    xor r15d, r15d

.place_ship:
    movzx eax, byte [start_row]

    cmp byte [orientation], 0
    jne .place_vertical

    ; Horizontal.
    imul eax, 10
    movzx edx, byte [start_col]
    add eax, edx
    add eax, r15d
    jmp .write_ship

.place_vertical:
    ; Vertical.
    add eax, r15d
    imul eax, 10
    movzx edx, byte [start_col]
    add eax, edx

.write_ship:
    mov rbx, [gen_board]
    mov dl, [ship_id]
    mov [rbx+rax], dl

    inc r15d
    movzx eax, byte [ship_len]
    cmp r15d, eax
    jne .place_ship

    ; Next ship.
    inc byte [ship_id]
    jmp .ship_loop

.success:
    xor eax, eax
    jmp .return

.failure:
    mov rax, -1

.return:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret


; ============================================================
; socket_write_all(fd, buffer, length)
; ============================================================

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


; ============================================================
; socket_read_exact(fd, buffer, length)
; ============================================================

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


stdout_write:
    mov eax, 1
    syscall
    ret


shutdown:
    mov eax, 3
    mov rdi, r13
    syscall

    mov eax, 3
    mov rdi, r14
    syscall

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
    dd 0
    dq 0

msg_wait db 'SeaBattle server: waiting for two players on TCP port 5000...',10
msg_wait_len = $ - msg_wait

msg_p1 db 'Player 1 connected.',10
msg_p1_len = $ - msg_p1

msg_p2 db 'Player 2 connected. Game started!',10
msg_p2_len = $ - msg_p2


; Fleet ship lengths, IDs 1..10.
ship_lengths:
    db 4,3,3,2,2,2,1,1,1,1

; Random generator.
randbuf rb 4

; Generator variables.
gen_board dq 0

ship_id db 0
ship_len db 0

start_row db 0
start_col db 0
orientation db 0

r_min db 0
r_max db 0
c_min db 0
c_max db 0

scan_row db 0
scan_col db 0

attempts dd 0

align 8

board1 rb 100
board2 rb 100

shots1 rb 100
shots2 rb 100

remaining1:
    db 0,4,3,3,2,2,2,1,1,1,1

remaining2:
    db 0,4,3,3,2,2,2,1,1,1,1

turn db 0
shot_result db 0

hits1 dd 0
hits2 dd 0

shotbuf rb 2
packet rb 4
