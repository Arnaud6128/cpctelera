//-----------------------------LICENSE NOTICE------------------------------------
//  This file is part of CPCtelera: An Amstrad CPC Game Engine
//  Copyright (C) 2026 Arnaud Bouche (@Arnaud6128)
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU Lesser General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//  GNU Lesser General Public License for more details.
//
//  You should have received a copy of the GNU Lesser General Public License
//  along with this program.  If not, see <http://www.gnu.org/licenses/>.
//-------------------------------------------------------------------------------

#ifndef CPCT_PICOGX_H
#define CPCT_PICOGX_H

#include <types.h>

////////////////////////////////////////////////////////////////////////
// Group: Save of the PicoGX cartridge (firmware 1.0.5 and above)
////////////////////////////////////////////////////////////////////////
//    16 KB per cartridge, kept on the SD card. Protocol: https://github.com/Neo2003/PicoGX (Programming.md).
// The write starts at the offset 0 of the save and is committed at its end; the PicoGX is then busy for a
// while, so check the data by reading them back.
//    The byte following the written data may be overwritten by the stop command (0x3C, seen with the ACE-DL
// plugin, not checked on a real PicoGX): write all the data of the save in one call.
//    During each function, the cartridge is seen in a block of 16 KB, the window, chosen by the caller.
// WARNING: it is not checked. A wrong window crashes the program or gives wrong data. The window must not hold
// the code of the function (see its address in the .map file of the program) nor, to write, any byte of the
// data. The calling code and the stack may be in it. The functions modify their code: they must run from RAM.
// (start code)
//    cpct_picoGxSaveWrite(&save, sizeof(save), CPCT_PICOGX_WINDOW_0000);   // save.magic is the signature
//    ...
//    cpct_picoGxSaveRead(&loaded, 0, sizeof(loaded), CPCT_PICOGX_WINDOW_0000);
//    if (loaded.magic != SAVE_MAGIC) ...             // no PicoGX, no save yet, or still busy
// (end code)
//
// Constants:
//    CPCT_PICOGX_SAVE_SIZE - Size of the save (16 KB)
//    CPCT_PICOGX_WINDOW_xxxx - Window of the functions: 0x0000, 0x4000 or 0x8000
//
// Credits:
//    PicoGX cartridge created by Neo2003 (Rodrik Studio): https://github.com/Neo2003/PicoGX
//    Save protocol: https://github.com/Neo2003/PicoGX/blob/master/Programming.md
//
#define CPCT_PICOGX_SAVE_SIZE  0x4000

#define CPCT_PICOGX_WINDOW_0000  0x00
#define CPCT_PICOGX_WINDOW_4000  0x40
#define CPCT_PICOGX_WINDOW_8000  0x80

extern u8   cpct_isPicoGxPresent(u8 window);     // 1 if a PicoGX is detected (call it at the start of the program)
extern void cpct_picoGxSaveWrite(const void* src, u16 size, u8 window) __z88dk_callee;
extern void cpct_picoGxSaveRead(void* dst, u16 offset, u16 size, u8 window) __z88dk_callee;

#endif
