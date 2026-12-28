//-----------------------------LICENSE NOTICE------------------------------------
//  This file is part of CPCtelera: An Amstrad CPC Game Engine
//  Copyright (C) 2015 ronaldo / Fremos / Cheesetea / ByteRealms (@FranGallegoBR)
//  Copyright (C) 2026 Bouche Arnaud (@Arnaud6128)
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
//------------------------------------------------------------------------------

#include <cpctelera.h>
#include "sprites/character.h"

//////////////////////////////////////////////////////////////////////////////////////////
// DATA STRUCTURES AND CONSTANT VALUES
//

// Constant values
#define SCR_WIDTH_PIXELS      160
#define SCR_HEIGHT_PIXELS     200
#define PIXELS_PER_BYTE     (u8)2
#define SPRITE_WIDTH_PIXELS    16
#define SPRITE_HEIGHT_PIXELS   24
#define SPRITE_WIDTH_BYTES    (SPRITE_WIDTH_PIXELS / PIXELS_PER_BYTE)
#define SPRITE_HEIGHT_BYTES   SPRITE_HEIGHT_PIXELS
// The shifted copy of a sprite is one byte wider than the sprite
#define SHIFTED_WIDTH_BYTES   (SPRITE_WIDTH_BYTES + 1)

// Struct for storing entity information
typedef struct {
   u8  x,  y;          // Pixel Location
   u8 nx, ny;          // Next pixel location
   u8  w,  h;          // Width and height of the entity (in bytes!)
   const u8* sprite;   // Sprite, to be drawn at even pixel locations
   const u8* shifted;  // Sprite shifted 1 pixel (w+1 bytes wide), to be drawn at odd pixel locations
} TEntity;

// Copy of the character shifted 1 pixel, computed once at start
u8 g_character_shifted[SHIFTED_WIDTH_BYTES * SPRITE_HEIGHT_BYTES];

//////////////////////////////////////////////////////////////////////////////////////////
// Redraw an entity on the screen, synchronized with VSYNC.
//  - It erases previous location of the entity, then draws it at its new location
//
void drawEntity(TEntity *e) {
   u8 *pscr;            // Pointer to the screen byte where character will be drawn
   u8 width;            // Width in bytes of what is erased, and then drawn
   const u8* sprite;    // What is drawn: the sprite or its shifted copy

   // Wait for VSYNC
   cpct_waitVSYNC();

   // Erase the sprite drawing a 0 colour (background) box
   // Horizontal location is in pixels, so we divide it by the number of pixels per byte
   // (2 in mode 0) to give the screen location in bytes, as cpct_getScreenPtr requires.
   // At an odd pixel location the sprite that was drawn is one byte wider
   width = (e->x & 1) ? e->w + 1 : e->w;
   pscr = cpct_getScreenPtr(CPCT_VMEM_START, e->x / PIXELS_PER_BYTE, e->y);
   cpct_drawSolidBox(pscr, 0x00, width, e->h);

   // Draw the sprite at its new location. A byte holds 2 pixels: at an odd pixel location
   // we draw the shifted copy, at the byte that contains that pixel
   if (e->nx & 1) {
      sprite = e->shifted;
      width  = e->w + 1;
   } else {
      sprite = e->sprite;
      width  = e->w;
   }
   pscr = cpct_getScreenPtr(CPCT_VMEM_START, e->nx / PIXELS_PER_BYTE, e->ny);
   cpct_drawSprite(sprite, pscr, width, e->h);

   // Update sprite coordinates
   e->x = e->nx;
   e->y = e->ny;
}

//////////////////////////////////////////////////////////////////////////////////////////
// Check User Input and perform actions
//
void checkUserInput(TEntity *e) {
   cpct_scanKeyboard_f();

   // Check input keys and produce movements 
   // Checking also that we do not exit from boundaries
   if (cpct_isKeyPressed(Key_CursorLeft) && e->nx > 0) {
      e->nx--;
   } else if (cpct_isKeyPressed(Key_CursorRight) && e->nx + e->w*PIXELS_PER_BYTE < SCR_WIDTH_PIXELS) {
      e->nx++;
   }
   if (cpct_isKeyPressed(Key_CursorUp) && e->ny > 0) {
      e->ny--;
   } else if (cpct_isKeyPressed(Key_CursorDown) && e->ny + e->h < SCR_HEIGHT_PIXELS) {
      e->ny++;
   }
}

//////////////////////////////////////////////////////////////////////////////////////////
// APPLICATION START
//
void main(void) {
   // Create and initialize the character entity
   TEntity e = { 
      32, 88,              // Present pixel location
      32, 88,              // Next pixel location
      SPRITE_WIDTH_BYTES,  // | Sprite Size in bytes
      SPRITE_HEIGHT_BYTES, // |
      g_character,         // Pointer to sprite definition
      g_character_shifted  // Pointer to its shifted copy
   };

   // Initialization
   cpct_disableFirmware();          // Firmware must be disabled
   cpct_setVideoMode(0);            // We will be using mode 0
   cpct_setPalette(g_palette, 5);   // We are only using 5 first palette colours
   cpct_setBorder(g_palette[0]);    // Set the border to the background colour (colour 0)
   cpct_clearScreen_f64(0x5555);    // Fastly fillup the screen with a background pattern

   // Compute the shifted copy of the character (1 pixel to the right), used at odd pixel locations.
   // It is the same whether the character moves to the right or to the left, so it is done once.
   // (cpct_spriteShiftLeftM0 gives the same bytes, to be drawn 1 byte further to the left)
   cpct_spriteShiftRightM0(SPRITE_WIDTH_BYTES, SPRITE_HEIGHT_BYTES, g_character, g_character_shifted);

   // Loop forever
   while (1) {
      checkUserInput(&e);  // Get user input and perform actions
      drawEntity(&e);      // Draw the entity at its new location on screen
   }
}
