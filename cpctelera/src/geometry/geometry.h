//-----------------------------LICENSE NOTICE------------------------------------
//  This file is part of CPCtelera: An Amstrad CPC Game Engine
// Copyright (C) 2026 Arnaud Bouche (@Arnaud6128)
//  Copyright (C) 2026 ronaldo / Fremos / Cheesetea / ByteRealms (@FranGallegoBR)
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
//### MODULE: Geometry                                              ###
//#####################################################################
//### This module contains several functions and routines to manage ###
//### geometric primitives                                          ###
//#####################################################################
//

#ifndef cpct_geometry_H
#define cpct_geometry_H

// Line clipping (all modes)
extern void cpct_setClipRect(i16 xmin, i16 ymin, i16 xmax, i16 ymax) __z88dk_callee;
extern u8   cpct_clipLine(i16* x0, i16* y0, i16* x1, i16* y1) __z88dk_callee;
extern u8   cpct_clipTriangle(i16* ptArray, i16 *outputPolygon);

// Mode 1
#include "M1/bayer/bayer.h"

extern void cpct_drawLineM1_f(u8* screen_start, u16 x0, u16 y0, u16 x1, u8 y1, u8 color) __z88dk_callee;
extern void cpct_drawLineM1  (u8* screen_start, u16 x0, u16 y0, u16 x1, u8 y1, u8 color) __z88dk_callee;
extern void cpct_drawPlotM1  (u8* screen_start, u16 x, u8 y, u8 color) __z88dk_callee;
extern void cpct_drawCircleM1(u8* vmem, u16 centerx, u16 centery, u8 radius, u8 color) __z88dk_callee;
extern void cpct_scanFillM1  (u8* vmem, u16 x, u8 y, u8 newColor) __z88dk_callee;
extern u8   cpct_getColorAtM1(u8* vmem, u16 x, u16 y) __z88dk_callee;

// Mode 0
extern void cpct_drawLineM0_f(u8* screen_start, u16 x0, u16 y0, u16 x1, u8 y1, u8 color) __z88dk_callee;
extern void cpct_drawLineM0  (u8* screen_start, u16 x0, u16 y0, u16 x1, u8 y1, u8 color) __z88dk_callee;
extern void cpct_drawPlotM0  (u8* screen_start, u16 x, u8 y, u8 color) __z88dk_callee;
extern void cpct_drawCircleM0(u8* vmem, u16 centerx, u16 centery, u8 radius, u8 color) __z88dk_callee;
extern void cpct_scanFillM0  (u8* vmem, u16 x, u8 y, u8 newColor) __z88dk_callee;
extern u8   cpct_getColorAtM0(u8* vmem, u16 x, u16 y) __z88dk_callee;


#endif