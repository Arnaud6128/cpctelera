//-----------------------------LICENSE NOTICE------------------------------------
//  This file is part of CPCtelera: An Amstrad CPC Game Engine
//  Copyright (C) 2026 ronaldo / Fremos / Cheesetea / ByteRealms (@FranGallegoBR)
//  Copyright (C) 2026 Arnaud BOUCHE (@Arnaud6128)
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

//#####################################################################
//### MODULE: Sprites                                               ###
//### SUBMODULE: Shift                                              ###
//#####################################################################
//### This module contains functions to shift sprites by a number   ###
//### of pixels                                                     ###
//#####################################################################

#ifndef CPCT_SPRITESHIFT_H
#define CPCT_SPRITESHIFT_H

#include <types.h>

// Function to shift a mode 0 sprite one pixel to the right / to the left (the result is one byte wider than the source)
extern  void cpct_spriteShiftRightM0 (u8 width, u8 height, const void* src, void* dst) __z88dk_callee;
extern  void cpct_spriteShiftLeftM0  (u8 width, u8 height, const void* src, void* dst) __z88dk_callee;

// Functions to shift a mode 1 sprite one pixel to the right / to the left (the result is one byte wider than the source)
extern  void cpct_spriteShiftRightM1 (u8 width, u8 height, const void* src, void* dst) __z88dk_callee;
extern  void cpct_spriteShiftLeftM1  (u8 width, u8 height, const void* src, void* dst) __z88dk_callee;

// Functions to shift a mode 2 sprite one pixel to the right / to the left (the result is one byte wider than the source)
extern  void cpct_spriteShiftRightM2 (u8 width, u8 height, const void* src, void* dst) __z88dk_callee;
extern  void cpct_spriteShiftLeftM2  (u8 width, u8 height, const void* src, void* dst) __z88dk_callee;

#endif