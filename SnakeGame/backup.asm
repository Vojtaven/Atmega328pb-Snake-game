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
    call test_text_display
    rjmp done

test_text_display:
    ; --- Line 1: Display "Hello!" ---
    ; Set DDRAM address to line 1, position 0 (address 0x80)
    ldi r16, 0b10000000    ; Set address to 0x00 (line 1, pos 0)
    ldi r17, 0             ; Command
    call display_write

    ; Write "Hello!"
    ldi r16, 'H'
    ldi r17, 1             ; Data
    call display_write
    
    ldi r16, 'e'
    ldi r17, 1
    call display_write
    
    ldi r16, 'l'
    ldi r17, 1
    call display_write
    
    ldi r16, 'l'
    ldi r17, 1
    call display_write
    
    ldi r16, 'o'
    ldi r17, 1
    call display_write
    
    ldi r16, '!'
    ldi r17, 1
    call display_write

    ; --- Line 2: Display "Test 123" ---
    ; Set DDRAM address to line 2, position 0 (address 0x90)
    ldi r16, 0b10010000    ; Set address to 0x10 (line 2, pos 0)
    ldi r17, 0             ; Command
    call display_write

    ; Write "Test 123"
    ldi r16, 'T'
    ldi r17, 1
    call display_write
    
    ldi r16, 'e'
    ldi r17, 1
    call display_write
    
    ldi r16, 's'
    ldi r17, 1
    call display_write
    
    ldi r16, 't'
    ldi r17, 1
    call display_write
    
    ldi r16, ' '
    ldi r17, 1
    call display_write
    
    ldi r16, '1'
    ldi r17, 1
    call display_write
    
    ldi r16, '2'
    ldi r17, 1
    call display_write
    
    ldi r16, '3'
    ldi r17, 1
    call display_write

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