; format ELF executable 3
; entry start
;
; segment readable executable
; start:
;     mov eax, 4
;     mov ebx, 1
;     mov ecx, fam
;     mov edx, fam_len
;     int 0x80
;
;     mov eax, 4
;     mov ebx, 1
;     mov ecx, nam
;     mov edx, nam_len
;     int 0x80
;
;     mov eax, 4
;     mov ebx, 1
;     mov ecx, otch
;     mov edx, otch_len
;     int 0x80
;
;     mov eax, 1
;     xor ebx, ebx
;     int 0x80
;
; segment readable writeable
; fam  db 'Веселов', 0x0A
; fam_len = $ - fam
; nam  db 'Артём', 0x0A
; nam_len = $ - nam
; otch db 'Денисович', 0x0A
; otch_len = $ - otch




format ELF executable 3
entry start

segment readable executable
start:
    mov esi, otch_len
    mov edi, otch
    call print_rev

    mov esi, nam_len
    mov edi, nam
    call print_rev

    mov esi, fam_len
    mov edi, fam
    call print_rev

    mov eax, 1
    xor ebx, ebx
    int 0x80

print_rev:
.loop:
    cmp esi, edi
    jbe .done

.find_start:
    dec esi
    mov al, [esi]
    and al, 0C0h
    cmp al, 080h
    je .find_start

    mov al, [esi]
    mov edx, 1
    cmp al, 0F0h
    jae .four
    cmp al, 0E0h
    jae .three
    cmp al, 0C0h
    jae .two
    jmp .print
.two:   mov edx, 2
        jmp .print
.three: mov edx, 3
        jmp .print
.four:  mov edx, 4

.print:
    mov eax, 4
    mov ebx, 1
    mov ecx, esi
    int 0x80

    mov eax, 4
    mov ebx, 1
    mov ecx, newline
    mov edx, 1
    int 0x80

    jmp .loop
.done:
    ret

segment readable writeable

fam  db 'Веселов'
fam_len = $
nam  db 'Артём'
nam_len = $
otch db 'Денисович'
otch_len = $


newline db 0x0A
