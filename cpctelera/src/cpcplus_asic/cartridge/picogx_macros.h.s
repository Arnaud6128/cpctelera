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

;;
;; Macros of the PicoGX save functions.
;;
;; The bank 0 is seen in a window chosen by the caller of the functions (see their documentation).
;; The interrupts must be disabled, and the stack is not used between PICOGX_MAP and PICOGX_UNMAP.
;;

;; Maps the bank 0 in the window H' (0x00, 0x40 or 0x80: high byte of its address), alternate registers
;; selected. Gives HL' = window + PICOGX_ADDR1, DE' = window + PICOGX_ADDR2, B' = window. A is destroyed
.macro PICOGX_MAP
   ld   a, h                     ;; [1] | L = RMR2: 101 ww 000, ww = block of the window
   rrca                          ;; [1] |
   rrca                          ;; [1] |
   rrca                          ;; [1] |
   or   #CART_RMR2_LOWER         ;; [2] |
   ld   l, a                     ;; [1] |
   ld   a, (_cpct_mode_rom_status)  ;; [4] | RMR now, read before any ROM is mapped: PICOGX_UNMAP
   ld   (picogx_rmr + 1), a         ;; [4] | restores it (self-modifying code)
   and  #0xFB                       ;; [2] A = RMR with the lower ROM enabled
   ld   bc, #(CART_GA_PORT_HI * 256);; [3] | BC = port of the Gate Array and RMR2
   ld   c, l                     ;; [1] |
   out  (c), c                      ;; [4] RMR2: lower ROM bank 0 in the window
   out  (c), a                      ;; [4] RMR: enable the lower ROM
   ld   b, h                        ;; [1] B' = window
   ld   a, h                     ;; [1] | HL' = window + ADDR1
   add  a, #>(PICOGX_ADDR1)      ;; [2] |
   ld   h, a                     ;; [1] |
   ld   l, #<(PICOGX_ADDR1)      ;; [2] |
   ld   a, b                     ;; [1] | DE' = window + ADDR2
   add  a, #>(PICOGX_ADDR2)      ;; [2] |
   ld   d, a                     ;; [1] |
   ld   e, #<(PICOGX_ADDR2)      ;; [2] |
.endm
;; Command of the PicoGX (alternate registers selected): 3 reads of the bank 0. A is destroyed
.macro PICOGX_COMMAND command
   ld   c, #command              ;; [2] | BC = window + number of the command, then read ADDR1, ADDR2 and it
   ld   a, (hl)                  ;; [2] |
   ld   a, (de)                  ;; [2] |
   ld   a, (bc)                  ;; [2] |
.endm

;; Disconnects the lower ROM, sets its bank 0 back at 0x0000 and selects the main registers
.macro PICOGX_UNMAP
   ld   b, #CART_GA_PORT_HI      ;; [2] | RMR as before (value written by PICOGX_MAP)
picogx_rmr:
   ld   a, #0                    ;; [2] |
   out  (c), a                   ;; [4] |
   ld   c, #CART_RMR2_LOWER      ;; [2] | Lower ROM bank 0 back at 0x0000
   out  (c), c                   ;; [4] |
   exx                           ;; [1] Main registers
.endm
