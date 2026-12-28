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

//-------------------------------------------------------------------------------
//  Example of the save of a PicoGX cartridge: it counts the launches of the program.
//  No text on a cartridge (there is no firmware font), so the result is shown with boxes:
//    top box      green = PicoGX detected, red = no PicoGX
//    middle box   green = the save has been read back after the write, red = it has not
//    squares      one for each launch (up to MAX_SQUARES, then it starts again at 1)
//
//  Test it in ACE-DL with the plugin "PicoGX save mechanism" (option -plugin picogx), the save is the
//  file picogx.sav next to picogx.cpr. Start it several times: one more square each time.
//
//  The save functions see the cartridge at 0x4000-0x7FFF: the program and its data must not be there
//  (it runs at 0x8100, see cfg/build_config.mk)
//-------------------------------------------------------------------------------

#include <cpctelera.h>

#define SAVE_MAGIC      0x4750      // signature of the save of this program
#define MAX_SQUARES     16
#define READ_RETRIES    100         // frames waited at most for the PicoGX to finish its write

#define PEN_WHITE       1
#define PEN_GREEN       2
#define PEN_RED         3

typedef struct {
    u16 magic;                      // SAVE_MAGIC, else there is no save yet
    u8  launches;
} TSave;

TSave g_save;                       // what is written
TSave g_check;                      // what is read back

const u8 g_palette[4] = { HW_BLACK, HW_BRIGHT_WHITE, HW_BRIGHT_GREEN, HW_BRIGHT_RED };

/*****************************************************/
/*                                                   */
/*    Draw a box of a pen (position in bytes/lines)  */
/*                                                   */
/*****************************************************/
void drawBox(u8 x, u8 y, u8 width, u8 height, u8 pen)
{
    u8* pvmem = cpct_getScreenPtr(CPCT_VMEM_START, x, y);
    cpct_drawSolidBox(pvmem, cpct_px2byteM1(pen, pen, pen, pen), width, height);
}

/*****************************************************/
/*                                                   */
/*    Read the save of the previous launch           */
/*                                                   */
/*****************************************************/
void loadSave(void)
{
    cpct_picoGxSaveRead(&g_save, 0, sizeof(TSave), CPCT_PICOGX_WINDOW_4000);

    // No save yet (zeros) or another data: start a new one
    if (g_save.magic != SAVE_MAGIC)
    {
        g_save.magic    = SAVE_MAGIC;
        g_save.launches = 0;
    }
}

/*****************************************************/
/*                                                   */
/*    Write the save and check it                    */
/*                                                   */
/*****************************************************/
u8 writeSave(void)
{
    cpct_picoGxSaveWrite(&g_save, sizeof(TSave), CPCT_PICOGX_WINDOW_4000);

    // Returns 1 when the data read back are the ones written. The PicoGX ignores the commands while it writes
    // its SD card, for an unknown time: the read is tried again at each frame
    for (u8 retry = 0; retry < READ_RETRIES; retry++)
    {
        cpct_waitVSYNCStart();
        g_check.magic = 0;
        cpct_picoGxSaveRead(&g_check, 0, sizeof(TSave), CPCT_PICOGX_WINDOW_4000);
        if (g_check.magic == g_save.magic && g_check.launches == g_save.launches)
            return 1;
    }
    return 0;
}

/*****************************************************/
/*                                                   */
/*    Main                                           */
/*                                                   */
/*****************************************************/
void main(void)
{
    cpct_disableFirmware();
    cpct_setPalette(g_palette, 4);
    cpct_setBorder(HW_BLACK);
    cpct_memset(CPCT_VMEM_START, 0, 0x4000);

    // Detection first: the PicoGX does not answer while it writes its SD card
    u8 present = cpct_isPicoGxPresent(CPCT_PICOGX_WINDOW_4000);
    drawBox(30, 30, 20, 24, present ? PEN_GREEN : PEN_RED);

    if (present)
    {
        loadSave();

        if (++g_save.launches > MAX_SQUARES)
            g_save.launches = 1;

        drawBox(30, 70, 20, 24, writeSave() ? PEN_GREEN : PEN_RED);

        for (u8 i = 0; i < g_save.launches; i++)
            drawBox(8 + i * 4, 130, 3, 12, PEN_WHITE);
    }

    while (1);
}
