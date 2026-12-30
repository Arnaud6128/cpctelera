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
;; Function: cpct_picoGxSaveWrite
;;
;;   Writes the save of a PicoGX cartridge (file saves/<cartridge name>.SAV of its SD card)
;;
;; C Definition:
;;    void <cpct_picoGxSaveWrite> (const void* *src*, <u16> *size*, <u8> *window*) __z88dk_callee;
;;
;; Assembly call:
;;    > call cpct_picoGxSaveWrite_asm
;;
;; Input Parameters (5 Bytes):
;;  (2B HL) src  - Data to save
;;  (2B DE) size - Number of bytes (1 to 16384). Nothing is done with 0
;;  (1B A ) window - Where the bank 0 is seen during the function, high byte of the address:
;;                   0x00 (0x0000-0x3FFF), 0x40 (0x4000-0x7FFF) or 0x80 (0x8000-0xBFFF).
;;                   Constants CPCT_PICOGX_WINDOW_0000, _4000 and _8000
;;
;; Details:
;;    The PicoGX only sees the reads of the cartridge: the commands are 3 reads of the bank 0 (offsets 0x133C,
;; 0x25C4 and the number of the command), and in write mode each read stores the low byte of its address.
;; The save is always written from its offset 0, and the stop command commits it to the SD card.
;;
;;    The *window* is the block of 16 KB where the bank 0 is seen during the function. It hides the RAM for
;; reading, so choose a block holding neither the data nor this function.
;; For instance, for a program loaded at 0x0100 with its data above 0x8000 and the library in 0x4000-0x7FFF:
;; (start code)
;;    cpct_picoGxSaveWrite(&save, sizeof(save), CPCT_PICOGX_WINDOW_0000);
;; (end code)
;;
;; Known limitations:
;;  * PicoGX firmware 1.0.5 or above. On another cartridge it only reads the ROM.
;;  * After the commit the PicoGX is busy writing the SD card (duration not known) and ignores the commands:
;; check what was written with <cpct_picoGxSaveRead>, retrying until it is right.
;;  * The byte of the save which follows the data (offset *size*) may be overwritten: the first read of the
;; stop command (offset 0x133C) is made in write mode, so it can be saved as a data (0x3C). Seen with the PicoGX
;; plugin of ACE-DL, not checked on a real PicoGX. Keep nothing there: save all the data in one call. With
;; *size* = 16384 the plugin keeps the offset 0 unchanged.
;;  * The ASIC must be unlocked (<cpct_asicUnlock>) and the firmware disabled.
;;  * *WARNING*: nothing checks *window*. A wrong one crashes the program or gives wrong data. The window must be
;; 0x00, 0x40 or 0x80 (0xC000 cannot be one) and its block of 16 KB must not hold:
;;      - any byte of the code of this function (see its address in the .map file of the program)
;;      - any byte of *src*: the ROM would be read instead, and saved
;; The code calling the function and the stack may be in the window.
;;  * The function modifies its own code: it must run from RAM.
;;  * The lower ROM bank is set back to 0 at 0x0000: the ASIC page is disconnected.
;;  * Interrupts are disabled during the function (restored at the end).
;;
;; Destroyed Register values:
;;    AF, BC, DE, HL, BC', DE', HL' (the alternate registers are only used while the interrupts are disabled)
;;
;; Required memory:
;;    C-binding   - 88 bytes
;;    ASM-binding - 84 bytes
;;
;; Time Measures:
;; (start code)
;;  Case       |  microSecs (us) = NOPs   |  CPU Cycles
;; ----------------------------------------------------------------------
;;  Any size   |  113 + 13 S              |  452 + 52 S
;; ----------------------------------------------------------------------
;;  S=16       |  321                     |  1284
;; ----------------------------------------------------------------------
;;  S=256      |  3441                    |  13764
;; ----------------------------------------------------------------------
;;  Asm saving |  -12                     |  -48
;; ----------------------------------------------------------------------
;; (end code)
;;   *S* = *size* (estimated from the instruction timings)
;;
;; Credits:
;;    PicoGX cartridge created by Neo2003 (Rodrik Studio): https://github.com/Neo2003/PicoGX
;;    Save protocol: https://github.com/Neo2003/PicoGX/blob/master/Programming.md
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

   ld   c, a                     ;; [1] C = window
   ld   a, d                     ;; [1] | Nothing to save
   or   e                        ;; [1] |
   ret  z                        ;; [2/4] |

   ld   a, i                     ;; [3] | P/V = interrupts enabled
   push af                       ;; [4] |
   di                            ;; [1] No read of the cartridge between the reads of a command

   ld   a, c                     ;; [1] | H' = window (alternate registers: interrupts disabled)
   exx                           ;; [1] |
   ld   h, a                     ;; [1] |

   PICOGX_MAP
   PICOGX_COMMAND PICOGX_CMD_WRITE
   ld   a, b                     ;; [1] | B = window: BC = window + byte, reading it saves the byte
   exx                           ;; [1] |
   ld   b, a                     ;; [1] |
write_loop:
   ld   c, (hl)                  ;; [2] | Read window + value of each byte of src: the PicoGX stores the value
   ld   a, (bc)                  ;; [2] |
   inc  hl                       ;; [2] |
   dec  de                       ;; [2] |
   ld   a, d                     ;; [1] |
   or   e                        ;; [1] |
   jr   nz, write_loop           ;; [2/3] |

   exx                           ;; [1] Alternate registers (command)
   PICOGX_COMMAND PICOGX_CMD_STOP   ;; Commit
   PICOGX_UNMAP

   pop  af                       ;; [3] P/V = interrupts enabled at the call
   ret  po                       ;; [2/4] Interrupts were disabled
   ei                            ;; [1] Else enable them again
   ret                           ;; [3] Return
