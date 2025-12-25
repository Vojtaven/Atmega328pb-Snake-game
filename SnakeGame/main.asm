;
; ST7920 Text Mode Test
; Tests basic text display functionality
;
; Author : Vojtech Venzara
;

.include <m328pbdef.inc>

.equ RESET_PIN = PORTB0
.equ READ_WRITE_PIN = PORTB2
.equ RS_PIN = PORTB1
.equ ENABLE_PIN = PORTB5
.equ BUSY_LED = PORTB3

.equ COMM_PORT = PORTB
.equ COMM_DDR = DDRB

.equ BUSY_PIN = PORTD7
.equ DATA_PORT = PORTD
.equ DATA_DDR = DDRD
.equ DATA_PIN = PIND

.def TEMP_REG = r23

.cseg
.org 0x0000
rjmp RESET

RESET:
    ; Initialize stack pointer
    ldi TEMP_REG, HIGH(RAMEND)
    out SPH, TEMP_REG
    ldi TEMP_REG, LOW(RAMEND)
    out SPL, TEMP_REG

    ; Set up I/O pins
    ldi TEMP_REG, (1<<RESET_PIN)|(1<<READ_WRITE_PIN)|(1<<RS_PIN)|(1<<ENABLE_PIN)|(1<<BUSY_LED)
    out COMM_DDR, TEMP_REG
    ldi TEMP_REG, 0xFF
    out DATA_DDR, TEMP_REG
    jmp main

main:
    call initialize_display
    //call test_text_display
    //call delay_1_second
	ldi TEMP_REG, 0xff
	mov r4, TEMP_REG
	ldi TEMP_REG, 0x00
	mov r5, TEMP_REG
    call test_graphics_mode
    rjmp done

test_graphics_mode:
    ; --- Draw a simple pattern ---
    ; Fill top half with vertical stripes
    ldi r24, 0             ; Y counter (0-31 = top half)
    
pattern_loop_y:
    ; Set Vertical Address
    mov r16, r24
    ori r16, 0x80          ; Add bit 7
    ldi r17, 0
    call display_write
    mov TEMP_REG, r24
	andi TEMP_REG, 0x0f
	brne skip_swap
	mov TEMP_REG, r4
	mov r4,r5
	mov r5, TEMP_REG

	skip_swap:
    ; Set Horizontal Address to 0
    ldi r16, 0x80
    ldi r17, 0
    call display_write
    
    ; Draw 16 bytes across (128 pixels)
    ldi r25, 16            ; X counter
    
pattern_loop_x:
    mov r16, r25
    
    ; Draw 0x55 pattern
    mov r16, r4
    ldi r17, 1
    call display_write
    mov r16, r5
    ldi r17, 1
    call display_write
  
    dec r25
    brne pattern_loop_x
    
    inc r24
    cpi r24, 32            ; Do 32 rows (top half)
    brne pattern_loop_y
	call delay_1_second
	mov TEMP_REG, r4
	mov r4,r5
	mov r5, TEMP_REG
	rjmp test_graphics_mode

delay_1_second:
    push r18
    push r19
    push r20
    ldi r20, 45           ; Outer loop
delay_outer:
    ldi r18, 0xFF
    ldi r19, 0xFF
delay_inner:
    subi r18, 1
    sbci r19, 0
    brne delay_inner
    dec r20
    brne delay_outer
    pop r20
    pop r19
    pop r18
    ret


done:
    rjmp done

initialize_display:
    ; RESET (40 ms)
    call reset_display
    
    ; Function Set: 8-bit interface, basic instruction set
    ldi r17, 0
    ldi r16, 0b00110000
    call display_write
    
    ; Display ON (Display ON, Cursor OFF, Blink OFF)
    ldi r16, 0b00001100
    call display_write
    
    ; Display Clear
    ldi r16, 0b00000001
    call display_write
    
    ; Add extra delay after clear (takes longer)
    call long_delay
    
    ; Entry Mode Set (Increment, No shift)
    ldi r16, 0b00000110
    call display_write

	; --- Switch to Extended Instruction Set with Graphics ON ---
    ldi r16, 0b00110100    ; First set RE=1 (extended instruction)
    ldi r17, 0
    call display_write
    
    ldi r16, 0b00110110    ; Then set G=1 (graphics ON)
    ldi r17, 0
    call display_write
    ret

; --- Write Byte Subroutine ---
display_write:
    call wait_till_not_busy
    
    ; Set RS (Command or Data)
    sbrc r17, 0
    sbi  COMM_PORT, RS_PIN
    sbrs r17, 0
    cbi  COMM_PORT, RS_PIN
    
    ; Set R/W to Low (Write)
    cbi  COMM_PORT, READ_WRITE_PIN
    
    ; Address Setup Time
    nop
    
    ; Set Enable High
    sbi  COMM_PORT, ENABLE_PIN
    
    ; Write Data
    out  DATA_PORT, r16
    
    ; Pulse Width delay
    nop
    nop
    nop
    
    ; Set Enable Low
    cbi  COMM_PORT, ENABLE_PIN
    
    ; Hold Time
    nop
    call dummy_wait
    
    ret

; --- Dummy Wait ---
dummy_wait:
    nop
    nop
    ret

; --- Long Delay (for clear command) ---
long_delay:
    push r18
    push r19
    ldi r18, 0xFF
    ldi r19, 0x20
delay_loop:
    subi r18, 1
    sbci r19, 0
    brne delay_loop
    pop r19
    pop r18
    ret

; --- Wait Till Not Busy ---
wait_till_not_busy:
    sbi COMM_PORT, BUSY_LED
    ldi TEMP_REG, 0
    out DATA_DDR, TEMP_REG
    
check_start:
    ; RS = 0, RW = 1
    cbi COMM_PORT, RS_PIN
    sbi COMM_PORT, READ_WRITE_PIN
    
    ; Address Setup Time
    nop
    
    ; Set Enable High
    sbi  COMM_PORT, ENABLE_PIN
    nop
    nop
    
    ; Read Data
    in  TEMP_REG, DATA_PIN
    
    ; Pulse Width
    nop
    
    ; Set Enable Low
    cbi  COMM_PORT, ENABLE_PIN
    nop
    call dummy_wait
    
    ; Check busy flag (bit 7)
    sbrc TEMP_REG, BUSY_PIN
    rjmp check_start
    
    ; Clear R/W
    cbi  COMM_PORT, READ_WRITE_PIN
    
    ; Set data pins back to output
    ldi TEMP_REG, 0xFF
    out DATA_DDR, TEMP_REG
    cbi COMM_PORT, BUSY_LED
    
    ret

; --- Reset Display ---
reset_display:
    ldi r18, 0xb0
    ldi r19, 0xb3
    sbi COMM_PORT, RESET_PIN
    
wait_init:
    subi r18, 1
    sbci r19, 0
    call dummy_wait
    brcc wait_init
    
    cbi COMM_PORT, RESET_PIN
    ldi r18, 0x00
    ldi r19, 0x08
    
wait_reset:
    subi r18, 1
    sbci r19, 0
    call dummy_wait
    brcc wait_reset
    
    sbi COMM_PORT, RESET_PIN
    ret
