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
;; Function: cpct_asicCopySpriteDataVFlip
;;
;;   Copies an array of sprite data to a hardware sprite, flipped vertically (top / bottom)
;;
;; C Definition:
;;    void cpct_asicCopySpriteDataVFlip(<u16> *hardware_sprite_id*, <const u8*> *sprite_array*) __z88dk_callee;
;;
;; Assembly call:
;;    > call cpct_asicCopySpriteDataVFlip_asm
;;
;; Input Parameters (3 Bytes):
;;  (1B C)  hardware_sprite_id - Hardware sprite identifier (0..15)
;;  (2B HL) sprite_array - Pointer to the start of the array of sprite data
;;
;; Parameter Restrictions:
;;  * *hardware_sprite_id* hardware sprite identifier from 0 to 15
;;  * *sprite_array* 256 bytes (16x16 pixels), same format as <cpct_asicCopySpriteData>, at any address
;;
;; Requirements and limitations:
;;  * The functions *cpct_asicUnlock* and *cpct_asicPageConnect* must be called before using this function.
;;  * The Asic registers are paged from 0x4000 to 0x7FFF : this function, the stack and *sprite_array* must be outside.
;;  * The source is not modified. To flip back, copy it with <cpct_asicCopySpriteData>.
;;
;; Details:
;;   The ASIC can't flip a sprite : it is done during the copy. The rows of the source are copied from the last one to the first one.
;;
;; Destroyed Register values:
;;    AF, BC, DE, HL
;;
;; Required memory:
;;    C-binding   - 53 bytes
;;    ASM-binding - 51 bytes
;;
;; Time Measures:
;; (start code)
;; Case       | microSecs(us) | CPU Cycles
;; ----------------------------------------
;; Any        |     1472      |    5888
;; Asm saving |        2      |       8
;; ----------------------------------------
;; (end code)
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

   ld   a, #ASIC_HW_SPRITE_DATA ;; [2] | DE = hardware sprite (0x4X00)
   add  a, c                    ;; [1] |
   ld   d, a                    ;; [1] |
   ld   e, #0                   ;; [2] |
   ld   bc, #15 * 16            ;; [3] | HL = last row of the source
   add  hl, bc                  ;; [3] |
loop_row:
   .rept 16
      ldi                          ;; | [5*16] Row
   .endm
   ld   bc, #-2 * 16            ;; [3] | HL = previous row of the source
   add  hl, bc                  ;; [3] |
   ld   a, e                    ;; [1] | E = 0 : 16 rows copied
   or   a                       ;; [1] |
   jr   nz, loop_row            ;; [2/3]
   ret                          ;; [3] Return
