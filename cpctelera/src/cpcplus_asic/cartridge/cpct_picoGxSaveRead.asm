;;-----------------------------LICENSE NOTICE------------------------------------
;;  This file is part of CPCtelera: An Amstrad CPC Game Engine
;;  Copyright (C) 2026 Arnaud Bouche (@Arnaud6128)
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

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;
;; Function: cpct_picoGxSaveRead
;;
;;   Reads the save of a PicoGX cartridge
;;
;; C Definition:
;;    void <cpct_picoGxSaveRead> (void* *dst*, <u16> *offset*, <u16> *size*, <u8> *window*) __z88dk_callee;
;;
;; Assembly call:
;;    > call cpct_picoGxSaveRead_asm
;;
;; Input Parameters (7 Bytes):
;;  (2B DE) dst    - Buffer receiving the data
;;  (2B HL) offset - First byte read in the save (0 to 16383)
;;  (2B BC) size   - Number of bytes (*offset* + *size* up to 16384). Nothing is done with 0
;;  (1B A ) window - Where the bank 0 is seen during the function, high byte of the address:
;;                   0x00 (0x0000-0x3FFF), 0x40 (0x4000-0x7FFF) or 0x80 (0x8000-0xBFFF).
;;                   Constants CPCT_PICOGX_WINDOW_0000, _4000 and _8000
;;
;; Details:
;;    In read mode the bank 0 of the cartridge shows the save instead of the ROM. A cartridge with no save
;; gives zeros.
;;
;; Known limitations:
;;  * PicoGX firmware 1.0.5 or above. There is no detection command: on another cartridge, or while the PicoGX
;; is still writing after <cpct_picoGxSaveWrite>, the bytes read are those of the ROM. Put a signature
;; at the start of the save and check it.
;;  * The ASIC must be unlocked (<cpct_asicUnlock>) and the firmware disabled.
;;  * *WARNING*: nothing checks *window*. A wrong one crashes the program or gives wrong data. The window must be
;; 0x00, 0x40 or 0x80 (0xC000 cannot be one) and its block of 16 KB must not hold:
;;      - any byte of the code of this function (see its address in the .map file of the program)
;; *dst* may be anywhere, even in the window: the ROM only hides the RAM for reading.
;; The code calling the function and the stack may be in the window.
;;  * The function modifies its own code: it must run from RAM.
;;  * The lower ROM bank is set back to 0 at 0x0000: the ASIC page is disconnected.
;;  * Interrupts are disabled during the function (restored at the end).
;;
;; Destroyed Register values:
;;    AF, BC, DE, HL, BC', DE', HL' (the alternate registers are only used while the interrupts are disabled)
;;
;; Required memory:
;;    C-binding   - 104 bytes
;;    ASM-binding - 88 bytes
;;
;; Time Measures:
;; (start code)
;;  Case       |  microSecs (us) = NOPs   |  CPU Cycles
;; ----------------------------------------------------------------------
;;  Any size   |  138 + 6 S               |  552 + 24 S
;; ----------------------------------------------------------------------
;;  S=16       |  234                     |  936
;; ----------------------------------------------------------------------
;;  S=256      |  1674                    |  6696
;; ----------------------------------------------------------------------
;;  Asm saving |  -28                     |  -112
;; ----------------------------------------------------------------------
;; (end code)
;;   *S* = *size* (estimated from the instruction timings)
;;
;; Credits:
;;    PicoGX cartridge created by Neo2003 (Rodrik Studio): https://github.com/Neo2003/PicoGX
;;    Save protocol: https://github.com/Neo2003/PicoGX/blob/master/Programming.md
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

   ld   (picogx_window + 1), a   ;; [4] Window written in the code (no register left to keep it)
   ld   a, b                     ;; [1] | Nothing to read
   or   c                        ;; [1] |
   jr   z, picogx_end            ;; [2/3] |

   ld   a, h                     ;; [1] | H = offset in the bank
   and  #0x3F                    ;; [2] |
   ld   h, a                     ;; [1] |

   ld   a, i                     ;; [3] | P/V = interrupts enabled
   push af                       ;; [4] |
   di                            ;; [1] No read of the cartridge between the reads of a command

   exx                           ;; [1] Alternate registers (interrupts disabled)
picogx_window:
   ld   h, #0                    ;; [2] H' = window (value written above)
   PICOGX_MAP
   PICOGX_COMMAND PICOGX_CMD_READ
   ld   a, b                     ;; [1] | HL = address of the offset in the window
   exx                           ;; [1] |
   or   h                        ;; [1] |
   ld   h, a                     ;; [1] |

   ldir                          ;; [6*S-1] Save to dst

   exx                           ;; [1] Alternate registers (command)
   PICOGX_COMMAND PICOGX_CMD_STOP   ;; Back to the ROM
   PICOGX_UNMAP

   pop  af                       ;; [3] P/V = interrupts enabled at the call
   jp   po, picogx_end           ;; [3] Interrupts were disabled
   ei                            ;; [1] Else enable them again
picogx_end:
;; Return is included in bindings
