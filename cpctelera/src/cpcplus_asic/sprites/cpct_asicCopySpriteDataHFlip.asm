;;-----------------------------LICENSE NOTICE------------------------------------
;;  This file is part of CPCtelera: An Amstrad CPC Game Engine 
;;  Copyright (C) 2026 Arnaud Bouche (@Arnaud6128)
;;  Copyright (C) 2026 ronaldo / Fremos / Cheesetea / ByteRealms (@FranGallegoBR)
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
;; Function: cpct_asicCopySpriteDataHFlip
;;
;;   Copies an array of sprite data to a hardware sprite, flipped horizontally (left / right)
;;
;; C Definition:
;;    void cpct_asicCopySpriteDataHFlip(<u16> *hardware_sprite_id*, <const u8*> *sprite_array*) __z88dk_callee;
;;
;; Assembly call:
;;    > call cpct_asicCopySpriteDataHFlip_asm
;;
;; Input Parameters (3 Bytes):
;;  (1B C)  hardware_sprite_id - Hardware sprite identifier (0..15)
;;  (2B DE) sprite_array - Pointer to the start of the array of sprite data
;;
;; Parameter Restrictions:
;;  * *hardware_sprite_id* hardware sprite identifier from 0 to 15
;;  * *sprite_array* 256 bytes (16x16 pixels), same format as <cpct_asicCopySpriteData>, at an address multiple
;; of 16 (__at in C, .bndry in assembly) : a row must not cross a page of 256 bytes
;;
;; Requirements and limitations:
;;  * The functions *cpct_asicUnlock* and *cpct_asicPageConnect* must be called before using this function.
;;  * The Asic registers are paged from 0x4000 to 0x7FFF : this function, the stack and *sprite_array* must be outside.
;;  * The source is not modified. To flip back, copy it with <cpct_asicCopySpriteData>.
;;
;; Details:
;;   The ASIC can't flip a sprite : it is done during the copy. Each row of the source is written from right to left in the hardware sprite.
;;
;; Destroyed Register values:
;;    AF, BC, DE, HL
;;
;; Required memory:
;;    C-binding   - 80 bytes
;;    ASM-binding - 79 bytes
;;
;; Time Measures:
;; (start code)
;; Case       | microSecs(us) | CPU Cycles
;; ----------------------------------------
;; Any        |     1676      |    6704
;; Asm saving |        1      |       4
;; ----------------------------------------
;; (end code)
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

   ld   a, #ASIC_HW_SPRITE_DATA ;; [2] High byte of the hardware sprite
   add  a, c                    ;; [1]
   ld   h, a                    ;; [1] | HL = end of the first row of the hardware sprite (0x4X0F)
   ld   l, #0x0F                ;; [2] |
   ld   bc, #0x1020             ;; [3] B = 16 rows, C = offset from the end of a row to the end of the next one, plus 16
loop_row:
   .rept 15
      ld   a, (de)              ;; [2] | Pixel, source forwards and hardware sprite backwards
      ld   (hl), a              ;; [2] |
      inc  e                    ;; [1] | (source aligned : no carry inside a row)
      dec  l                    ;; [1] |
   .endm
   ld   a, (de)                 ;; [2] | Pixel, source forwards and hardware sprite backwards
   ld   (hl), a                 ;; [2] |
   inc  de                      ;; [2] | Next row
   dec  l                       ;; [1] |
   ld   a, l                    ;; [1] | L = end of the next row
   add  a, c                    ;; [1] |
   ld   l, a                    ;; [1] |
   djnz loop_row                ;; [3/4] 16 rows
   ret                          ;; [3] Return
