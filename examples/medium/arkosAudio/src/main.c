//-----------------------------LICENSE NOTICE------------------------------------
//  This file is part of CPCtelera: An Amstrad CPC Game Engine
//  Copyright (C) 2025 CPCteleraNext (@Arnaud6128)
//  Copyright (C) 2025 CPCtelera - ronaldo / Fremos / Cheesetea / ByteRealms (@FranGallegoBR)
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
#include <stdio.h>

#include "molusk.h"
#include "sfx.h"

// This file is generated on compilation from music/molusk.aks
// In this example the AKG Player is used but it can be changed to AKM
// For example both generations was used, binary for music and assembly for sounds.
// See arkosTracker3 documentation about different players or for custom generation

// Defined type to know the status of a Key 
//    Key is either Pressed / Released, and K_NOEVENT is used to
//    report that a key is in the same status as in previous checks
//    (Continues pressed or continues released)
//
typedef enum { K_NOEVENT, K_RELEASED, K_PRESSED } TKeyStatus;

// Fade out of the AKG Player: 0 = full volume, 16 = silence
#define FADE_SILENCE    16
#define FADE_FRAMES     6    // Frames (1/50 s) between 2 steps of an automatic fade

// Playing sound
u8 gPlaying;

// Fade out state (set in main: initial values of globals are not guaranteed)
u8 gFade;          // Current fade value
i8 gFadeDir;       // Automatic fade: 1 = fade out, -1 = fade in, 0 = none
u8 gFadeFrames;    // Frames elapsed since the last step of the automatic fade

////////////////////////////////////////////////////////////////////////
// Advances the automatic fade (called once per frame)
//
void updateFade(void)
{
    if (gFadeDir == 0 || ++gFadeFrames < FADE_FRAMES)
        return;

    gFadeFrames = 0;
    gFade += gFadeDir;

    if (gFade == 0 || gFade == FADE_SILENCE)
        gFadeDir = 0;
}

////////////////////////////////////////////////////////////////////////
// Play Music on interruption 
//
void MusicInterruptHandler(void)
{
    static u8 sInterrupt = 0;
    
    // Play next music 1/50 step.
    if (sInterrupt == 1)
    {
        if (gPlaying)
        {
            updateFade();
            cpct_PLY_AKG_SetFadeOut(gFade);   // Fade applied by the next Play
            cpct_PLY_AKG_Play();
        }
    }
    else if (sInterrupt == 6)
    {        
        cpct_scanKeyboard_if();
        sInterrupt = 0;
    }

    sInterrupt++;
}

////////////////////////////////////////////////////////////////////////
// Checks if a Key has changed from pressed to released or viceversa
// If it has changed, that is considered and event, the status of 
// the key is changed and the concrete event is returned. If it is
// in its previous status, nothing is done and K_NOEVENT is returned
//
TKeyStatus checkKeyEvent(cpct_keyID key, TKeyStatus *keystatus) {
   TKeyStatus newstatus;   // Hold the new status of the key (pressed / released)

   // Check the new status of the key and save it into newstatus
   if ( cpct_isKeyPressed(key) )
      newstatus = K_PRESSED;   // Key is now pressed
   else
      newstatus = K_RELEASED;  // Key is now released

   // Check if newstatus is same or different than previous one
   // If it is different, change key status and report the event
   if (newstatus == *keystatus)
      return K_NOEVENT;       // Same key status, report NO EVENT
   else {
      *keystatus = newstatus; // Status has changed, save it...
      return newstatus;       // And return the new status
   }
}

////////////////////////////////////////////////////////////////////////
// Draws the current fade value on screen
//
void drawFade(u8 fade, u8* pvideomem)
{
    char text[] = "Fade out : 00 / 16";

    // No division: the fade value is never above 16
    if (fade >= 10) {
        text[11] = '1';
        fade -= 10;
    }
    text[12] = '0' + fade;
    cpct_drawStringM2(text, pvideomem);
}

////////////////////////////////////////////////////////////////////////
// MAIN: Arkos Tracker Music Example
//    Keys:
//       * SPACE - Start / Stop Music
//       *   1   - Play a sound effect on Channel A
//       *   2   - Play a sound effect on Channel C
//       *   F   - Automatic fade out
//       *   I   - Automatic fade in
//       * Cursor Down / Up - Fade out / in step by step
//
void main(void) 
{
   TKeyStatus k_space, k_1, k_2;    // Status of the Keys for this example (Space, 1, 2)
   TKeyStatus k_f, k_i, k_down, k_up; // Status of the fade Keys (F, I, Cursors)
   u8* pvideomem;                   // Pointer to video memory where the fade value is drawn
   u8  shownFade;                   // Fade value currently on screen

   // All keys are considered to be released at the start of the program
   k_space = k_1 = k_2 = K_RELEASED;
   k_f = k_i = k_down = k_up = K_RELEASED;
   gPlaying = 1;
   gFade = 0;
   gFadeDir = 0;
   gFadeFrames = 0;

   // Initialize CPC
   cpct_disableFirmware();    // Disable firmware to prevent interaction
   cpct_setVideoMode(2);      // Set Mode 2 (640x200, 2 colours)
   cpct_setDrawCharM2(1, 0);  // Set Initial colours for drawCharM2 (Foreground/Background)

   printf("ArkosTracker 3 demo.\r\n\r\nPress 'Space bar' to stop/play sound.\r\nPress '1' or '2' to play sound effect.\r\nPress 'F' to fade out, 'I' to fade in.\r\nPress 'Cursor Down/Up' to fade by step.");

   pvideomem = cpct_getScreenPtr(CPCT_VMEM_START, 0, 80);
   shownFade = 0;
   drawFade(shownFade, pvideomem);
   
   // Initialize the song to be played
   cpct_PLY_AKG_Init(g_music, 0);    // Initialize the music
   cpct_PLY_AKG_InitSoundEffects(effectsSoundEffects); // Initialize the sound effects

   // Scan the keyboard once, so that no key is seen as pressed before the first interrupt
   cpct_scanKeyboard_f();

    // Music is played on interrupt.
   cpct_setInterruptHandler(MusicInterruptHandler);

   while (1) 
   {
       // When Space is released, stop / continue music
       if ( checkKeyEvent(Key_Space, &k_space) == K_RELEASED ) 
       {                       
           // Change it from playing to not playing and viceversa (0 to 1, 1 to 0)
           gPlaying ^= 1;
           
           // Stop sound
           if (!gPlaying){
               cpct_PLY_AKG_Stop(); // Cut down sound output
           }
           else{
               cpct_PLY_AKG_PlaySoundEffect(1, AT3_CHANNEL_A, 0); // Play sound
           }
       } 

       // Play sound effect when press key 1, or 2
       // !! Warning sound effect start at index 1 !!
       if ( checkKeyEvent(Key_1, &k_1) == K_RELEASED ) 
       {
           cpct_PLY_AKG_PlaySoundEffect(2, AT3_CHANNEL_A, 0);
       } 

       if ( checkKeyEvent(Key_2, &k_2) == K_RELEASED ) 
       {
           cpct_PLY_AKG_PlaySoundEffect(3, AT3_CHANNEL_A, 0);
       } 

       // Automatic fade out / fade in
       if ( checkKeyEvent(Key_F, &k_f) == K_RELEASED && gFade < FADE_SILENCE )
           gFadeDir = 1;

       if ( checkKeyEvent(Key_I, &k_i) == K_RELEASED && gFade > 0 )
           gFadeDir = -1;

       // Step by step fade (stops the automatic one)
       if ( checkKeyEvent(Key_CursorDown, &k_down) == K_RELEASED )
       {
           gFadeDir = 0;
           if (gFade < FADE_SILENCE)
               gFade++;
       }

       if ( checkKeyEvent(Key_CursorUp, &k_up) == K_RELEASED )
       {
           gFadeDir = 0;
           if (gFade > 0)
               gFade--;
       }

       // Redraw the value only when it changes
       if (gFade != shownFade)
       {
           shownFade = gFade;
           drawFade(shownFade, pvideomem);
       }
   }
}
