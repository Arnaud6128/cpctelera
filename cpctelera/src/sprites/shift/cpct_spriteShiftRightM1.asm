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
;; Function: cpct_spriteShiftRightM1
;;
;;   Shifts a sprite, encoded in screen pixel format, *mode 1*, one pixel to the
;; right, and stores the result in another array that is one byte wider.
;;
;; C definition:
;;   void <cpct_spriteShiftRightM1> (<u8> width, <u8> height, const void* src, void* dst) __z88dk_callee;
;;
;; Input Parameters (6 bytes):
;;  (1B B ) width  - Width of the sprite in *bytes* (*NOT* in pixels!). Must be >= 1.
;;  (1B C ) height - Height of the sprite in pixels / bytes (both are the same). 1 to 255
;;  (2B HL) src    - Pointer to the sprite array to be shifted (read only, so it may be in ROM)
;;  (2B DE) dst    - Pointer to the array receiving the shifted sprite: (*width* + 1) x *height* bytes
;;
;; Assembly call (Input parameters on registers):
;;    > call cpct_spriteShiftRightM1_asm
;;
;; Parameter Restrictions:
;;
;;  * *src* must be an array with *width* x *height* bytes of sprite data in screen pixel
;; format (Mode 1 data), consecutive, starting from top-left corner and going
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
;;  * Only the pixel layout of mode 1 is supported.
;;
;; Details:
;;    In mode 1 a byte holds four pixels: pixel 0 (the leftmost) in bits 7 and 3, pixel 1 in bits 6 and 2, pixel 2 in bits 5 and 1, and pixel 3 (the rightmost) in bits 4 and 0. Moving a sprite one pixel to the right means that, in each
;; row, pixels 0 to 2 of every byte go to pixels 1 to 3 of the same byte, and pixel 3 goes to pixel 0 of the next byte. The shifted row has one more byte: a first byte that gets the shifted pixels of the first
;; byte (its leftmost pixels are 0) and a last byte that receives the rightmost pixel of the last byte. Pixels that appear
;; as new have pen 0 (usually transparent in masked sprites). For each shifted byte k of a row:
;;
;; (start code)
;;    dst[k] = ((src[k-1] & 0x11) << 3) | ((src[k] & 0xEE) >> 1)    // src[-1] = src[width] = 0
;; (end code)
;;
;;    This is the way to draw a sprite at an odd pixel position: the sprite is drawn from the shifted copy, one byte to
;; the left of the position where it would have been drawn.
;;
;; Destroyed Register values:
;;    C-bindings - AF, BC, DE, HL
;;    ASM-bindings - AF, BC, DE, HL, IX
;;
;; Required memory:
;;    C-bindings - 58 bytes
;;  ASM-bindings - 44 bytes
;;
;; Time Measures:
;; (start code)
;;  Case       |  microSecs (us) = NOPs   |  CPU Cycles
;; ----------------------------------------------------------------------
;;  Any size   |  (27 W + 18) H + 6       |  (108 W + 72) H + 24
;;  W=4,H=16   |  2022                    |  8088
;;  W=6,H=35   |  6306                    |  25224
;;  W=16,H=64  |  28806                   |  115224
;; ----------------------------------------------------------------------
;; (end code)
;;   *W* = *width*, *H* = *height* (estimated from the instruction timings: loop + setup, without the C binding)
;;   Measured on a 6 x 35 bytes sprite: about 6700 NOPs
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

   ;; Set Up placeholder for the width (B is restored with it for each new row) and the row counter (IXH)
   ld   a, b             ;; [1] A = Width
   ld  (widthRestore), a ;; [4] Save it
   ld__ixh_c             ;; [2] IXH = Height

nextrow:
widthRestore = .+1
   ld   b, #00           ;; [2] B = Width: counter of bytes to process in this row (00 is a placeholder)
   ld   c, #0            ;; [2] C = Previous source byte (nothing to the left of the first byte: 0)

nextbyte:
   ld   a, c             ;; [1] A = Previous source byte
   and  #0x11            ;; [2] Keep its pixel 3 (bits 4 and 0)...
   rlca                  ;; [1] ... and move it to the pixel 0 of this byte (bits 7 and 3): rotate left 3 times
   rlca                  ;; [1]
   rlca                  ;; [1]
   ld__ixl_a             ;; [2] IXL = Pixel 0 of the shifted byte
   ld   a, (hl)          ;; [2] A = Source byte
   ld   c, a             ;; [1] C = Source byte (previous byte for the next iteration)
   and  #0xEE            ;; [2] Keep its pixels 0 to 2...
   srl  a                ;; [2] ... and move them to the pixels 1 to 3
   or__ixl               ;; [2] A = Shifted byte
   ld  (de), a           ;; [2] Write it in the destination
   inc  hl               ;; [2] HL++ (next source byte)
   inc  de               ;; [2] DE++ (next destination byte)
   djnz nextbyte         ;; [3/4] One byte less in this row: continue until the row is done

   ;; Last byte of the shifted row: only the pixel 3 of the last source byte remains
   ld   a, c             ;; [1] A = Last source byte
   and  #0x11            ;; [2] Keep its pixel 3...
   rlca                  ;; [1] ... and move it to the pixel 0
   rlca                  ;; [1]
   rlca                  ;; [1]
   ld  (de), a           ;; [2] Write it as the extra byte of the row
   inc  de               ;; [2] DE++ (start of the next destination row)

   dec__ixh              ;; [2] IXH-- (one row less)
   jr   nz, nextrow      ;; [2/3] Continue with the next row

   ;; Ret instruction provided by C/ASM bindings