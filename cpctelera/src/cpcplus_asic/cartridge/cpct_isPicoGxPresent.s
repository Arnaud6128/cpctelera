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
.module cpct_asic

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;
;; Function: cpct_isPicoGxPresent
;;
;;   Detects the save channel of a PicoGX cartridge
;;
;; C Definition:
;;    <u8> <cpct_isPicoGxPresent> (<u8> *window*);
;;
;; Assembly call:
;;    > call cpct_isPicoGxPresent_asm
;;
;; Input Parameters (1 Byte):
;;  (1B A ) window - Where the bank 0 is seen during the function, high byte of the address:
;;                   0x00 (0x0000-0x3FFF), 0x40 (0x4000-0x7FFF) or 0x80 (0x8000-0xBFFF).
;;                   Constants CPCT_PICOGX_WINDOW_0000, _4000 and _8000
;;
;; Return Value:
;;  (1B A) 1 if a PicoGX is detected, 0 otherwise
;;
;; Details:
;;    The PicoGX has no identification command: the first 4 bytes of the bank 0 are read in the ROM, then
;; again after the read command. On a PicoGX they are then those of the save (zeros if there is no save yet),
;; on another cartridge they are still those of the ROM.
;;
;; Known limitations:
;;  * 0 is returned with a firmware under 1.0.5, while the PicoGX is still writing after
;; <cpct_picoGxSaveWrite> (call it at the start of the program), or if the save begins with the same 4 bytes
;; as the cartridge (C3 40 00... with the crt0 of CPCtelera).
;;  * The ASIC must be unlocked (<cpct_asicUnlock>) and the firmware disabled.
;;  * *WARNING*: nothing checks *window*. A wrong one crashes the program or gives wrong data. The window must be
;; 0x00, 0x40 or 0x80 (0xC000 cannot be one) and its block of 16 KB must not hold:
;;      - any byte of the code of this function (see its address in the .map file of the program)
;; The code calling the function and the stack may be in the window.
;;  * The function modifies its own code: it must run from RAM.
;;  * The lower ROM bank is set back to 0 at 0x0000: the ASIC page is disconnected.
;;  * Interrupts are disabled during the function (restored at the end).
;;
;; Destroyed Register values:
;;    AF, BC, DE, HL, BC', DE', HL' (the alternate registers are only used while the interrupts are disabled)
;;
;; Required memory:
;;    107 bytes
;;
;; Time Measures:
;; (start code)
;;  Case       |  microSecs (us) = NOPs   |  CPU Cycles
;; ----------------------------------------------------------------------
;;  Present    |  125                     |  500
;; ----------------------------------------------------------------------
;;  Absent     |  140                     |  560
;; ----------------------------------------------------------------------
;; (end code)
;;   Estimated from the instruction timings, interrupts enabled
;;
;; Credits:
;;    PicoGX cartridge created by Neo2003 (Rodrik Studio): https://github.com/Neo2003/PicoGX
;;    Save protocol: https://github.com/Neo2003/PicoGX/blob/master/Programming.md
;;    The detection method is specific to CPCtelera: it is not part of the PicoGX documentation
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

.include "../asic.s"
.include "picogx_macros.h.s"

.globl _cpct_mode_rom_status

_cpct_isPicoGxPresent::
cpct_isPicoGxPresent_asm::
   ld   c, a                     ;; [1] C = window (LD A, I destroys A)
   ld   a, i                     ;; [3] | P/V = interrupts enabled
   push af                       ;; [4] |
   di                            ;; [1] No read of the cartridge between the reads of a command

   ld   a, c                     ;; [1] | H' = window (alternate registers: interrupts disabled)
   exx                           ;; [1] |
   ld   h, a                     ;; [1] |

   PICOGX_MAP
   ld   a, b                     ;; [1] | HL = window
   exx                           ;; [1] |
   ld   h, a                     ;; [1] |
   ld   l, #0                    ;; [2] |
   ld   c, (hl)                  ;; [2] | DEBC = first 4 bytes of the ROM
   inc  l                        ;; [1] |
   ld   b, (hl)                  ;; [2] |
   inc  l                        ;; [1] |
   ld   e, (hl)                  ;; [2] |
   inc  l                        ;; [1] |
   ld   d, (hl)                  ;; [2] |

   exx                           ;; [1] | Send the read command
   PICOGX_COMMAND PICOGX_CMD_READ
   exx                           ;; [1] |

   ld   a, (hl)                  ;; [2] | Same addresses, from the last one: ROM or save? Stop at the first byte changed
   cp   d                        ;; [1] |
   jr   nz, compared             ;; [2/3] |
   dec  l                        ;; [1] |
   ld   a, (hl)                  ;; [2] |
   cp   e                        ;; [1] |
   jr   nz, compared             ;; [2/3] |
   dec  l                        ;; [1] |
   ld   a, (hl)                  ;; [2] |
   cp   b                        ;; [1] |
   jr   nz, compared             ;; [2/3] |
   dec  l                        ;; [1] |
   ld   a, (hl)                  ;; [2] |
   cp   c                        ;; [1] |
compared:
   ld   e, #0                    ;; [2] | E = result: 0 if the bytes are the same
   jr   z, stop                  ;; [2/3] |
   inc  e                        ;; [1] |

stop:
   exx                           ;; [1] Alternate registers (command)
   PICOGX_COMMAND PICOGX_CMD_STOP   ;; Back to the ROM
   PICOGX_UNMAP

   pop  af                       ;; [3] | A = result (the flags of the interrupts are kept)
   ld   a, e                     ;; [1] |
   ret  po                       ;; [2/4] Interrupts were disabled
   ei                            ;; [1] Else enable them again
   ret                           ;; [3] Return
