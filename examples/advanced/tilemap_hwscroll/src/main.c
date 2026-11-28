//-----------------------------LICENSE NOTICE------------------------------------
//  This file is part of CPCtelera: An Amstrad CPC Game Engine
//  Copyright (C) 2015 ronaldo / Fremos / Cheesetea / ByteRealms (@FranGallegoBR)
//  Copyright (C) 2026 Arnaud Bouche (@Arnaud6128)//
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

#include <cpctelera.h>
#include "zone1.h"
#include "zone2.h"
#include "zone3.h"
#include "zone4.h"
#include "tiles.h"

/////////////////////////////////////////////////////////////////////////////////
// USEFUL MACROS AND CONSTANTS
#define SCR_TILE_WIDTH  40
#define NUM_ZONES       4
#define ZONE_WIDTH      g_zone1_W
#define MAP_HEIGHT      g_zone1_H

/* The CRTC start address is a 10 bits offset (units of 2 bytes = 1 tile column)
   in a ring of 2048 bytes per character line: RING_UNITS units, then it wraps.
   The scroll offset counts forever (it wraps at 65536, a multiple of the ring) */
#define RING_UNITS      1024
#define RING_MASK       (RING_UNITS - 1)
#define MAP_CHAR_ROWS   (MAP_HEIGHT / 2)

/* The zones, by number */
const u8* const g_zones[NUM_ZONES] = { g_zone1, g_zone2, g_zone3, g_zone4 };

/////////////////////////////////////////////////////////////////////////////////
// Structure defining a tilemap located on the screen

/* A position in the map: zone and column in this zone */
typedef struct {
    u8 zone;
    u8 col;
} TMapPos;

/* Tilemap displayed on the screen */
typedef struct {
    TMapPos left;     /* Map column shown in the leftmost screen column */
    TMapPos right;    /* Map column shown in the rightmost screen column */
    u16     scroll;   /* Scroll offset in video memory units, not wrapped */
} TScreenTilemap;

/*****************************************************/
/*                                                   */
/*    Wait for a key and return the scroll offset    */
/*                                                   */
/*****************************************************/
i16 wait4KeyboardInput(void)
{
    while (1)
    {
        cpct_scanKeyboard_f();

        if (cpct_isKeyPressed(Key_CursorRight))
            return 1;
        else if (cpct_isKeyPressed(Key_CursorLeft))
            return -1;
    }
}

/*****************************************************/
/*                                                   */
/*    Move a map position one column, over zones     */
/*                                                   */
/*****************************************************/
void movePos(TMapPos* pos, i16 dir)
{
    if (dir > 0)
    {
        pos->col++;
        if (pos->col == ZONE_WIDTH)
        {
            pos->col  = 0;
            pos->zone = (pos->zone + 1) & (NUM_ZONES - 1);
        }
    }
    else
    {
        if (pos->col == 0)
        {
            pos->col  = ZONE_WIDTH - 1;
            pos->zone = (pos->zone - 1) & (NUM_ZONES - 1);
        }
        else
            pos->col--;
    }
}

/*****************************************************/
/*                                                   */
/*    Video address of a unit, wrapped in the ring   */
/*                                                   */
/*****************************************************/
u8* getRingPtr(u16 unit)
{
    return (u8*)CPCT_VMEM_START + ((unit & RING_MASK) << 1);
}

/*****************************************************/
/*                                                   */
/*    Draw one map column at a video memory unit     */
/*                                                   */
/*****************************************************/
void drawMapColumn(const TMapPos* pos, u16 unit)
{
    /* A character row is not linear in memory once the offset has wrapped, the
       routine wraps the address of each character row in the 2K ring */
    cpct_etm_drawTileColumn2x4(g_zones[pos->zone] + pos->col, getRingPtr(unit), ZONE_WIDTH, MAP_CHAR_ROWS);
}

/*****************************************************/
/*                                                   */
/*    Scroll and redraw the new column               */
/*                                                   */
/*****************************************************/
void scrollScreenTilemap(TScreenTilemap* scr, i16 scroll)
{
    /* The map position moves with the scroll, over the zones */
    movePos(&scr->left,  scroll);
    movePos(&scr->right, scroll);
    scr->scroll += scroll;

    cpct_waitVSYNC();

    /* R12 holds the 2 high bits of the 10 bits offset, R13 the 8 low bits */
    cpct_setVideoMemoryPage(cpct_pageC0 | ((scr->scroll >> 8) & 3));
    cpct_setVideoMemoryOffset(scr->scroll & 0xFF);

    /* Redraw the newly appearing column (rightmost or leftmost) */
    if (scroll > 0)
        drawMapColumn(&scr->right, scr->scroll + SCR_TILE_WIDTH - 1);
    else
        drawMapColumn(&scr->left, scr->scroll);
}

/*****************************************************/
/*                                                   */
/*    Machine initialization                         */
/*                                                   */
/*****************************************************/
void initialize_CPC(void)
{
    cpct_disableFirmware();
    cpct_setVideoMode(0);
    cpct_setPalette(g_palette, sizeof(g_palette));
    cpct_setBorder(HW_BLACK);

    /* Must be set before using the etm functions */
    cpct_etm_setTileset2x4(g_tileset);
}

/*****************************************************/
/*                                                   */
/*    Draw the visible map for the first time        */
/*                                                   */
/*****************************************************/
void drawScreen(TScreenTilemap* scr)
{
    TMapPos pos = scr->left;
	
    for (u8 col = 0; col < SCR_TILE_WIDTH; col++)
    {
        drawMapColumn(&pos, scr->scroll + col);
        movePos(&pos, 1);
    }
}

/*****************************************************/
/*                                                   */
/*    Main                                           */
/*                                                   */
/*****************************************************/
void main(void)
{
    TScreenTilemap scr;
    i16 scroll_offset;

    initialize_CPC();

    // Starts at the beginning of zone 1
    scr.left.zone = 0;
    scr.left.col  = 0;
	scr.scroll    = 0;
    scr.right     = scr.left;
	
    for (scroll_offset = 1; scroll_offset < SCR_TILE_WIDTH; scroll_offset++)
        movePos(&scr.right, 1);
    
    drawScreen(&scr);

    // The scrolling is infinite, after the last zone it goes on with the first one (and the other way round) 
    while (1)
    {
        scroll_offset = wait4KeyboardInput();
		
        // Scroll and redraw the tilemap
        scrollScreenTilemap(&scr, scroll_offset);
    }
}
