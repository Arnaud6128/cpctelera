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
;; sprite. Drawing the shifted sprite one byte to the left of the place where the original sprite would have been drawn
;; makes it appear one pixel to the left of it. Each shifted byte holds the pixels 1 to 7 of the previous source byte,
;; followed by the pixel 0 of the current one. For each shifted byte k of a row:
;;
;; (start code)
;;    dst[k] = (src[k-1] << 1) | (src[k] >> 7)    // k = 0..width, src[-1] = src[width] = 0
;; (end code)
;;
;;    The bytes produced are NOT those of <cpct_spriteShiftRightM2>: with the extra byte at the left, moving one pixel
;; to the left means moving 7 pixels to the right inside the shifted array. Shifting a sprite twice widens it two bytes,
;; so the drawing position has to be moved one more byte to the left.
;;
;; Destroyed Register values:
;;    C-bindings - AF, BC, DE, HL
;;    ASM-bindings - AF, BC, DE, HL, IX
;;
;; Required memory:
;;    C-bindings - 43 bytes
;;  ASM-bindings - 29 bytes
;;
;; Time Measures:
;; (start code)
;;  Case       |  microSecs (us) = NOPs   |  CPU Cycles
;; ----------------------------------------------------------------------
;;  Any size   |  (17 W + 14) H + 6       |  (68 W + 56) H + 24
;;  W=4,H=16   |  1318                    |  5272
;;  W=6,H=35   |  4066                    |  16264
;;  W=16,H=64  |  18310                   |  73240
;; ----------------------------------------------------------------------
;; (end code)
;;   *W* = *width*, *H* = *height* (estimated from the instruction timings: loop + setup, without the C binding)
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
   ;; Set Up placeholder for the width (B is restored with it for each new row) and the row counter (IXH)
   ld    a, b             ;; [1] A = Width
   ld   (widthRestore), a ;; [4] Save it
   ld__ixh_c              ;; [2] IXH = Height

nextrow:
widthRestore = .+1
   ld    b, #00           ;; [2] B = Width: counter of bytes to process in this row (00 is a placeholder)
   ld    c, #0            ;; [2] C = Previous source byte (nothing to the left of the first byte: 0)

nextbyte:
   ld    a, (hl)          ;; [2] A = Source byte
   rla                    ;; [1] Carry = pixel 0 of the source byte (its bit 7)
   ld    a, c             ;; [1] A = Previous source byte (LD, INC and DJNZ do not change Carry)
   rla                    ;; [1] A = (previous byte << 1) | Carry
   ld   (de), a           ;; [2] Write the shifted byte in the destination
   ld    c, (hl)          ;; [2] C = Source byte (previous byte for the next iteration)
   inc   hl               ;; [2] HL++ (next source byte)
   inc   de               ;; [2] DE++ (next destination byte)
   djnz  nextbyte         ;; [3/4] One byte less in this row: continue until the row is done

   ;; Last byte of the shifted row: only the pixels 1 to 7 of the last source byte remain
   ld    a, c             ;; [1] A = Last source byte
   add   a, a             ;; [1] A = A << 1
   ld   (de), a           ;; [2] Write it as the extra byte of the row
   inc   de               ;; [2] DE++ (start of the next destination row)

   dec__ixh               ;; [2] IXH-- (one row less)
   jr    nz, nextrow      ;; [2/3] Continue with the next row

   ;; Ret instruction provided by C/ASM bindings