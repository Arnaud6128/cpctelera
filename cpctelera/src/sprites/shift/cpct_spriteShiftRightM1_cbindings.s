;;-----------------------------LICENSE NOTICE------------------------------------
;;  This file is part of CPCtelera: An Amstrad CPC Game Engine
;;  Copyright (C) 2026 Bouche Arnaud (@Arnaud6128)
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
.module cpct_sprites

.include "macros/cpct_undocumentedOpcodes.h.s"

;;
;; C bindings for <cpct_spriteShiftRightM1>
;;
;;   30 us, 12 bytes
;;
_cpct_spriteShiftRightM1::
   ld (restoreIX), ix  ;; [6] Save IX before using it

   ;; Get parameters from A and L registers and stack ((8 + 8) + (16 + 16) bits) with __sdcccall(1) convention
   ;; A = Width
   ;; L = Height
   ld    b, a          ;; [1] B = Width
   ld    c, l          ;; [1] C = Height

   ;; Next parameters retrieval from stack
   pop   af            ;; [3] AF = Return address
   pop   hl            ;; [3] HL = Source sprite pointer
   pop   de            ;; [3] DE = Destination pointer
   push  af            ;; [4] Leave only the return address in the stack as this function uses __z88dk_callee convention

.include /cpct_spriteShiftRightM1.asm/

restoreIX = .+2
   ld    ix, #0000     ;; [4] Restore IX before returning
   ret                 ;; [3] Return to caller
