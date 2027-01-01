;;-----------------------------LICENSE NOTICE------------------------------------
;;  This file is part of CPCtelera: An Amstrad CPC Game Engine 
;;  Copyright (C) 2026 Arnaud Bouche (@Arnaud)
;;  Copyright (C) 2019 ronaldo / Fremos / Cheesetea / ByteRealms (@FranGallegoBR)
;;
;;  This program is free software: you can redistribute it and/or modify
;;  it under the terms of the GNU Lesser General Public License as published by
;;  the Free Software Foundation, either version 3 of the License, or
;;  (at your option) any later version.
;;
;;  This program is distributed in the hope that it will be useful,
;;  but WITHOUT ANY WARRANTY; without even the implied warranty of
;;  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;;  GNU Lesser General Public License for more details.
;;
;;  You should have received a copy of the GNU Lesser General Public License
;;  along with this program.  If not, see <http://www.gnu.org/licenses/>.
;;-------------------------------------------------------------------------------
.module cpct_asic

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;
;; Function: cpct_asicSetLinesInterruptHandler
;;
;;    Define lines raster interrupt with a user provided function as new interrupt handler.
;;
;; C Definition:
;;    void <cpct_asicSetLinesInterruptHandler> ( void (*intHandler)(u8 line), const <u8*> *lines_interrupt*) __z88dk_callee
;;
;; Input Parameters (4 Bytes):
;;   (2B BC) intHandler      - A pointer to the function that will handle interrupts from now on
;;   (2B HL) lines_interrupt - Array with the line numbers (1..200) where the interruptions will occur, ended by 0
;;
;; Assembly call:
;;    > call cpct_asicSetLinesInterruptHandler_asm
;;
;; Parameter Restrictions:
;;
;;    * *intHandler* (BC) can theoretically be any 16-bit value. However, it must point to
;; the start of a function that will be called at each interrupt. If it points to somewhere else,
;; undefined behaviour will happen. Most probably, the program will crash as random code will
;; be executed (that placed at the provided address). User defined function (*intHandler*)
;; must not return any value and have *u8 line* parameter (__z88dk_fastcall, register L) to indicate
;; on which line the interrupt occurs.
;;    * *lines_interrupt* (HL) Raster line numbers (1..200) where the interrupt handler will be executed,
;; in the order of the screen, ended by a 0. It must contain at least one line before the 0, and no 0
;; in the middle. The array is read at each interrupt: it must stay in memory.
;;    * The Asic must be unlocked, and its page connected at each interrupt (<cpct_asicPageConnect>): the next
;; line is written in the page before *intHandler* is called. The page hides the RAM from 0x4000 to 0x7FFF: the
;; array and this function must not be there, nor the code and data used by *intHandler*.
;;    * The next line is programmed before the call of *intHandler*. If *intHandler* is still running at this line,
;; its interrupt is not lost: it occurs as soon as *intHandler* returns. Only one interrupt can wait: *intHandler*
;; must finish at least 2 lines before the line that follows the next one (time to program it).
;;
;; Details:
;;    Adapted from *cpct_setInterruptHandler* see for more informations
;;
;;    It modifies the interrupt vector to establish a new interrupt handler that calls
;; user provided function. The user must provide a pointer to the function (*intHandler*) 
;; that will handle interrupts. This function does not call *intHandler* or check it
;; in any way. It just sets it for being called at the next interrupts. Provided *intHandler*
;; function must not return any value and have *u8 line* parameters to indicate on which line the interrupt occurs.
;;
;;    This function creates wrapper code to safely call user provided *intHandler*. This
;; code saves registers on the stack (AF, BC, DE, HL, IX and IY) and restores them after 
;; user code from *intHandler* finishes. Therefore, user does not have to worry about
;; saving registers. However, *be very careful if you modify the alternate set of 
;; registers* (AF', BC', DE', HL') as they will not be saved by default. User is 
;; responsible for saving and restoring the values on the alternate register set
;; whenever they are modified. Otherwise, behaviour is undefined when returning from 
;; the function.
;;
;; Destroyed Register values: 
;;    A, BC, DE, HL
;;
;; Required memory:
;;    C-binding   - 78 bytes (3 C-binding + 31 bytes function + 44 bytes for safe interrupt wrapper code)
;;    ASM-binding - 75 bytes (31 bytes function + 44 bytes for safe interrupt wrapper code)
;;
;; Time Measures:
;;
;;  * This first measure is the time required for cpct_asicSetLinesInterruptHandler to 
;; execute: that is, the time for setting up the hook for the system to call
;; user defined code and store interrupt array informations.
;; (start code)
;; Case       | microSecs (us) | CPU Cycles
;; -----------------------------------------
;; Any        |      48        |    192
;; Asm saving |      -3        |    -12
;; -----------------------------------------
;; (end code)
;;
;;  * This second measure is the time overhead required for safely calling user defined function. 
;; That is, time required by the wrapper code to save registers and read the current line interrupt to set, 
;; program the next interrupt line, call user's *intHandler*, restore the registers and return.
;; This overhead is to be assumed each time interrupt handler is called, before the user's *intHandler* call.
;; (start code)
;; Overhead             | microSecs (us) | CPU Cycles
;; ----------------------------------------------------
;; Before call          |      60        |    240
;; Before call (restart)|      64        |    256
;; In total             |      84        |    336
;; In total (restart)   |      88        |    352
;; ----------------------------------------------------
;;    - Before call: Overhead time that occurs since interrupt is produced until the call to the
;;      user-defined interrupt-handler takes place (including the jump at 0x0038 and the call), not
;;      including the time the Z80 takes to accept the interrupt.
;;    - In total: Total time the wrapper adds as overhead to the call to the user interrupt handler.
;;    - In total (restart): Same as 'In total', when the 0 has been read and the first line of the
;;      array is programmed again.
;; (end code)
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

.equ firmware_RST_jp, 0x38    ;; Memory address were a jump (jp) to the firmware code is stored.
.equ GA_port_byte,    0x7F    ;; 8-bit Port of the Gate Array
.equ byte_ph,         0x00    ;; Byte-sized placeholder
.equ word_ph,         0x0000  ;; Word-sized placeholder
.equ JP_opcode,       0xC3    ;; Opcode for JP instruction

   ld (safeInterruptHandlerCall), bc           ;; [6] Place the pointer to the user interrupt handler function
   ld a, (hl)                                  ;; [2] A = First raster line number from array
   ld (next_rasline), a                        ;; [4] Save this rasterline number for the time when the interrupt occurs (it will be passed to user interrupt handler)
   ld (ptr_next_rasline_val), hl               ;; [5] Pointer to the raster line of the next interrupt (the first)
   ld (raslines_array_ptr), hl                 ;; [5] Save the pointer to the start of the raster lines array
   ;; Modify interrupt vector to call save interrupt handler hook (code below)
   di                                          ;; [1] Disable interrupts  
   ld (#ASIC_RASTER_INT), a                    ;; [4] Setting the first interrupt line value
   ld  a, #JP_opcode                           ;; [2] 0xC3 = JP instruction, that may have been removed by other functions                                       
   ld (firmware_RST_jp), a                     ;; [4] Add JP at the start of interrupt vector's code
   ld hl, #cpct_asicSafeInterruptHandlerHook   ;; [3] HL = pointer to safe interrupt handler hook
   ld (firmware_RST_jp + 1), hl                ;; [5] Place interrupt handler hook pointer after JP in the interrupt vector's code
   ei                                          ;; [1] Reenable interrupts
   ret                                         ;; [3] Return
  
;; Interrupt Handler Safe Wrapper Code. This is the code that
;; will be called at the start of the interrupt, and this code 
;; will call user defined function, after saving registers.
;;  Interrupts are already disabled when it starts (the Z80 disables them when it accepts one)
;;
cpct_asicSafeInterruptHandlerHook:
   push  af ;; [4] /
   push  bc ;; [4] |  Save all 
   push  de ;; [4] |  standard registers 
   push  hl ;; [4] |  on the stack
   push  ix ;; [5] |
   push  iy ;; [5] \

   ;;
   ;; Set up next raster interrupt line. This must be done before calling the user function: if it lasts until
   ;; the next line, the ASIC keeps the interrupt request and the interrupt is late, but not lost
   ;;
ptr_next_rasline_val = .+1
   ld    hl, #word_ph                     ;; [3] HL Points to present item in the line-index array
   inc   hl                               ;; [2] HL points to next raster line value
   ld    a, (hl)                          ;; [2] A = Next ASIC raster line in which to launch an interrupt
   or    a                                ;; [1] 0 = End of the array ?
   jr   nz, program_line                  ;; [2/3] No : program it

raslines_array_ptr = .+1
   ld   hl, #word_ph                      ;; [3] HL = Pointer to the start of the raster lines array
   ld    a, (hl)                          ;; [2] A = first raster line number
program_line:
   ld  (#ASIC_RASTER_INT), a              ;; [4] Program next raster interrupt line
   ld  (ptr_next_rasline_val), hl         ;; [5] Save this pointer for next call

   ;;
   ;; Call user Interrupt-Handler function
   ;;
   ;; BEWARE: Function called here must be defined __z88dk_fastcall 
   ;; if it is a C-function. Otherwise it will fail to retrieve parameter L
   ;;
next_rasline = .+1
   ld    l, #byte_ph                      ;; [2] L = Number of the line of this interrupt
   ld  (next_rasline), a                  ;; [4] Save next raster line number as parameter for next user-interrupt-handler call
safeInterruptHandlerCall = .+1   
   call  #word_ph                         ;; [5] Call Interrupt Handler (_z88dk_fastcall, it expects parameters in HL)

   pop  iy  ;; [4] / 
   pop  ix  ;; [4] | Restore all 
   pop  hl  ;; [3] | standard registers
   pop  de  ;; [3] | from the stack
   pop  bc  ;; [3] |
   pop  af  ;; [3] \
   
   ei       ;; [1] Reenable interrupts
   ret      ;; [3] Return to main program