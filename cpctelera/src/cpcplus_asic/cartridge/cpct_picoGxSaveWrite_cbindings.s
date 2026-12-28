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

.include "../asic.s"
.include "picogx_macros.h.s"

.globl _cpct_mode_rom_status

;;
;; C bindings for <cpct_picoGxSaveWrite>
;;
;;   12 us, 4 bytes
;;
_cpct_picoGxSaveWrite::
   ;; HL = src, DE = size (__sdcccall(1) convention), window (1 byte) in the stack
   pop  bc                       ;; [3] BC = Return address
   dec  sp                       ;; [2] | A = window (1 byte in the stack)
   pop  af                       ;; [3] |
   push bc                       ;; [4] Return address back (__z88dk_callee)

.include /cpct_picoGxSaveWrite.asm/
