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
;; Function: cpct_spriteShiftLeftM0
;;
;;   Shifts a sprite, encoded in screen pixel format, *mode 0*, one pixel to the
;; left, and stores the result in another array that is one byte wider. No pixel is lost.
;;
;; C definition:
;;   void <cpct_spriteShiftLeftM0> (<u8> width, <u8> height, const void* src, void* dst) __z88dk_callee;
;;
;; Input Parameters (6 bytes):
;;  (1B B ) width  - Width of the sprite in *bytes* (*NOT* in pixels!). Must be >= 1.
;;  (1B C ) height - Height of the sprite in pixels / bytes (both are the same). 1 to 255 (0 is 256).
;;  (2B HL) src    - Pointer to the sprite array to be shifted (read only, so it may be in ROM)
;;  (2B DE) dst    - Pointer to the array receiving the shifted sprite: (*width* + 1) x *height* bytes
;;
;; Assembly call (Input parameters on registers):
;;    > call cpct_spriteShiftLeftM0_asm
;;
;; Parameter Restrictions:
;;
;;  * *src* must be an array with *width* x *height* bytes of sprite data in screen pixel
;; format (Mode 0 data), consecutive, starting from top-left corner and going
;; left-to-right, top-to-bottom.
;;  * *dst* must be an array of at least (*width* + 1) x *height* bytes (the shifted
;; sprite is one byte wider). It must not overlap *src*. *Warning!* This function admits
;; any 16-bits value as pointer and will *modify* bytes at *dst*.
;;  * *width* must be the width of the sprite *in bytes*, from 1 to 255.
;;  * *height* must be the height of the sprite, from 1 to 255, or 0 for 256 rows.
;;
;; Known limitations:
;;
;;  * This function does not do any kind of boundary check. If you give it 
;; incorrect values, it might alter the contents of memory locations beyond *dst*.
;;  * Self-modifying code is used (the function cannot run from ROM, although *src* may be).
;;  * Only the pixel layout of mode 0 is supported (byte = 2 pixels).
;;
;; Details:
;;    The shifted sprite has one more byte per row, placed at the LEFT of the sprite: it holds
;; the pixel that leaves the left border of the original first byte (as its right pixel; its left pixel is
;; 0). The last byte of the shifted row holds the right pixel of the last original byte (as its left
;; pixel; its right pixel is 0). Drawing the shifted sprite one byte to the left of the place where
;; the original sprite would have been drawn makes it appear one pixel to the left of it. For each
;; shifted byte k of a row:
;;
;; (start code)
;;    dst[k] = ((src[k-1] & 0x55) << 1) | ((src[k] & 0xAA) >> 1)    // k = 0..width, src[-1] = src[width] = 0
;;
;;    // To draw the sprite at an odd pixel position p, draw this shifted copy at byte (p >> 1):
;;    // its first byte (the extra one) is then the byte that precedes the one where the original
;;    // sprite would have been drawn if p were rounded up to the next even pixel, (p + 1) >> 1
;; (end code)
;;
;;    Note that the bytes produced are the same as <cpct_spriteShiftRightM0> produces: shifting
;; a sprite one pixel to the right and drawing it at byte X is the same as shifting it one pixel to the
;; left and drawing it at byte X + 1. The two functions only differ in the point of view of the caller
;; (and in the name that makes the code that uses them easier to read). Shifting a sprite twice with this
;; function does not lose any pixel but widens it two bytes (the result is the original sprite with
;; an empty byte at each side), so it is better to move the drawing position one byte.
;;
;; Destroyed Register values: 
;;    C-bindings - AF, BC, DE, HL
;;    ASM-bindings - AF, BC, DE, HL, IX
;;
;; Required memory:
;;    C-bindings - 54 bytes
;;  ASM-bindings - 40 bytes
;;
;; Time Measures:
;; (start code)
;;  Case       |  microSecs (us) = NOPs   |  CPU Cycles
;; ----------------------------------------------------------------------
;;  Any size   |  (25 W + 16) H + 6       |  (100 W + 64) H + 24
;;  W=4,H=16   |  1862                    |  7448
;;  W=6,H=35   |  5816                    |  23264
;;  W=16,H=64  |  26630                   |  106520
;; ----------------------------------------------------------------------
;; (end code)
;;   *W* = *width*, *H* = *height* (estimated from the instruction timings: loop + setup, without the C binding)
;;   Measured on a 6 x 35 bytes sprite: about 6100 NOPs
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

   ;; Set Up placeholder for the width (B is restored with it for each new row) and
   ;; the row counter (IXH)
   ld     a, b           ;; [1] A = Width
   ld  (widthRestore), a ;; [4] Save it
   ld__ixh_c             ;; [2] IXH = Height

nextrow:
widthRestore = .+1
   ld     b, #00         ;; [2] B = Width: counter of bytes to process in this row (00 is a placeholder)
   ld     c, #0          ;; [2] C = Previous source byte (nothing to the left of the first byte: 0)

nextbyte:
   ld     a, c           ;; [1] A = Previous source byte
   and  #0x55            ;; [2] Keep its right pixel (bits 6, 4, 2, 0)...
   add    a, a           ;; [1] ... and move it to the left pixel of this byte (bits 7, 5, 3, 1)
   ld__ixl_a             ;; [2] IXL = Left pixel of the shifted byte
   ld     a, (hl)        ;; [2] A = Source byte
   ld     c, a           ;; [1] C = Source byte (previous byte for the next iteration)
   and  #0xAA            ;; [2] Keep its left pixel...
   srl    a              ;; [2] ... and move it to the right pixel of the shifted byte
   or__ixl               ;; [2] A = Shifted byte
   ld  (de), a           ;; [2] Write it in the destination
   inc   hl              ;; [2] HL++ (next source byte)
   inc   de              ;; [2] DE++ (next destination byte)
   djnz  nextbyte        ;; [3/4] One byte less in this row: continue until the row is done

   ;; Last byte of the shifted row: only the right pixel of the last source byte remains
   ld     a, c           ;; [1] A = Last source byte
   and  #0x55            ;; [2] Keep its right pixel...
   add    a, a           ;; [1] ... and move it to the left pixel
   ld  (de), a           ;; [2] Write it as the extra byte of the row
   inc   de              ;; [2] DE++ (start of the next destination row)

   dec__ixh              ;; [2] IXH-- (one row less)
   jr    nz, nextrow     ;; [2/3] Continue with the next row

   ;; Ret instruction provided by C/ASM bindings
