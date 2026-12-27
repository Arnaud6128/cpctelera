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

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;
;; Function: cpct_spriteShiftLeftM2
;;
;;   Shifts a sprite, encoded in screen pixel format, *mode 2*, one pixel to the
;; left, and stores the result in another array that is one byte wider. No pixel is lost.
;;
;; C definition:
;;   void <cpct_spriteShiftLeftM2> (<u8> width, <u8> height, const void* src, void* dst) __z88dk_callee;
;;
;; Input Parameters (6 bytes):
;;  (1B B ) width  - Width of the sprite in *bytes* (*NOT* in pixels!). Must be >= 1.
;;  (1B C ) height - Height of the sprite in pixels / bytes (both are the same). 1 to 255 (0 is 256).
;;  (2B HL) src    - Pointer to the sprite array to be shifted (read only, so it may be in ROM)
;;  (2B DE) dst    - Pointer to the array receiving the shifted sprite: (*width* + 1) x *height* bytes
;;
;; Assembly call (Input parameters on registers):
;;    > call cpct_spriteShiftLeftM2_asm
;;
;; Parameter Restrictions:
;;
;;  * *src* must be an array with *width* x *height* bytes of sprite data in screen pixel
;; format (Mode 2 data), consecutive, starting from top-left corner and going
;; left-to-right, top-to-bottom.
;;  * *dst* must be an array of at least (*width* + 1) x *height* bytes (the shifted
;; sprite is one byte wider). It must not overlap *src*. *Warning!* This function admits any
;; 16-bits value as pointer and will *modify* bytes at *dst*.
;;  * *width* must be the width of the sprite *in bytes*, from 1 to 255.
;;  * *height* must be the height of the sprite, from 1 to 255, or 0 for 256 rows.
;;
;; Known limitations:
;;
;;  * This function does not do any kind of boundary check. If you give it
;; incorrect values, it might alter the contents of memory locations beyond *dst*.
;;  * Self-modifying code is used (the function cannot run from ROM, although *src* may be).
;;  * Only the pixel layout of mode 2 is supported.
;;
;; Details:
;;    In mode 2 a byte holds eight pixels: pixel 0 (the leftmost) in bit 7, pixel 1 in bit 6 ... and pixel 7 (the rightmost) in bit 0. The shifted sprite has one more byte per row, placed at the LEFT of the
;; sprite: it holds the pixel that leaves the left border of the original first byte. The last byte of the shifted
;; row holds the rightmost pixel of the last original byte. Drawing the shifted sprite one byte to the left of the place where
;; the original sprite would have been drawn makes it appear one pixel to the left of it. For each shifted byte k of a row:
;;
;; (start code)
;;    dst[k] = ((src[k-1] & 0x01) << 7) | (src[k] >> 1)    // k = 0..width, src[-1] = src[width] = 0
;; (end code)
;;
;;    Note that the bytes produced are the same as <cpct_spriteShiftRightM2> produces: shifting a sprite one pixel to the right
;; and drawing it at byte X is the same as shifting it one pixel to the left and drawing it at byte X + 1. The two functions
;; only differ in the point of view of the caller. Shifting a sprite twice does not lose any pixel but widens it two bytes (the
;; result is the original sprite with an empty byte at each side), so it is better to move the drawing position one byte.
;;
;; Destroyed Register values:
;;    AF, BC, DE, HL
;;
;; Required memory:
;;    C-bindings - 29 bytes
;;  ASM-bindings - 23 bytes
;;
;; Time Measures:
;; (start code)
;;  Case       |  microSecs (us) = NOPs   |  CPU Cycles
;; ----------------------------------------------------------------------
;;  Any size   |  (13 W + 13) H + 4       |  (52 W + 52) H + 16
;;  W=4,H=16   |  1044                    |  4176
;;  W=6,H=35   |  3189                    |  12756
;;  W=16,H=64  |  14148                   |  56592
;; ----------------------------------------------------------------------
;; (end code)
;;   *W* = *width*, *H* = *height* (estimated from the instruction timings: loop + setup, without the C binding)
;;   Measured on a 6 x 35 bytes sprite: about 3400 NOPs
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
   ;; Set Up placeholder for the width (B is restored with it for each new row). C = Height is the row counter
   ld    a, b             ;; [1] A = Width
   ld   (widthRestore), a ;; [4] Save it

nextrow:
widthRestore = .+1
   ld    b, #00           ;; [2] B = Width: counter of bytes to process in this row (00 is a placeholder)
   or    a                ;; [1] Carry = 0: nothing to the left of the first byte

nextbyte:
   ld    a, (hl)          ;; [2] A = Source byte
   rra                    ;; [1] A = (Carry << 7) | (A >> 1): the bit 0 of the previous byte enters at bit 7, the bit 0 of this one goes to Carry
   ld   (de), a           ;; [2] Write the shifted byte in the destination (LD, INC and DJNZ do not change Carry)
   inc   hl               ;; [2] HL++ (next source byte)
   inc   de               ;; [2] DE++ (next destination byte)
   djnz  nextbyte         ;; [3/4] One byte less in this row: continue until the row is done

   ;; Last byte of the shifted row: only the bit 0 of the last source byte remains (in Carry)
   xor   a                ;; [1] A = 0 (LD does not change Carry)
   rra                    ;; [1] A = Carry << 7
   ld   (de), a           ;; [2] Write it as the extra byte of the row
   inc   de               ;; [2] DE++ (start of the next destination row)

   dec   c                ;; [1] C-- (one row less)
   jr    nz, nextrow      ;; [2/3] Continue with the next row

   ;; Ret instruction provided by C/ASM bindings