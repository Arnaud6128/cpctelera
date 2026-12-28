##-----------------------------LICENSE NOTICE------------------------------------
##  This file is part of CPCtelera: An Amstrad CPC Game Engine
##  Copyright (C) 2026 Arnaud Bouche (@Arnaud6128)
##  Use of Claude.ai - Opus 5.5
##
##  This program is free software: you can redistribute it and/or modify
##  it under the terms of the GNU Lesser General Public License as published by
##  the Free Software Foundation, either version 3 of the License, or
##  (at your option) any later version.
##
##  This program is distributed in the hope that it will be useful,
##  but WITHOUT ANY WARRANTY; without even the implied warranty of
##  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
##  GNU Lesser General Public License for more details.
##
##  You should have received a copy of the GNU Lesser General Public License
##  along with this program.  If not, see <http://www.gnu.org/licenses/>.
##------------------------------------------------------------------------------
############################################################################
##                        CPCTELERA ENGINE                                ##
##              Cartridge (CPR) of the CPC Plus / GX4000                  ##
##------------------------------------------------------------------------##
## This file is intended for users to build a cartridge: the files are    ##
## put in banks of 16 KB (32 at most). The bank 0 is the boot and the     ##
## program of the project (copied to the RAM at Z80CODELOC).              ##
############################################################################
##              DETAILED INSTRUCTIONS AND PARAMETERS                      ##
##------------------------------------------------------------------------##
##                                                                        ##
## Macros used are :                                                      ##
##  ADD_BANK_FILE : Add file (arg1) at the end of the bank (arg2, 1-31).  ##
##                  The files of a bank follow each other, in the order   ##
##                  of the commands. If they do not fit in the 16 KB the  ##
##                  build stops with an error message. Optional arg3:     ##
##                  LOWER = read by the lower ROM, bank must be 1-7       ##
##                  (checked); UPPER or nothing = any bank                ##
##  SET_HEADER    : C header where the bank, the offset and the size of   ##
##                  each file are written: CART_<NAME>_BANK / _OFS /      ##
##                  _SIZE / _UPPER (address in the upper ROM 0xC000-)     ##
##                                                                        ##
############################################################################

# The macro CARTRIDGE (cfg/modules/cartridge.mk) and the script cpct_mkcart are in the engine.
# The crt0 (cart/cpct_cart_crt0.s) is a file of the project: it is the boot of the bank 0.
# The save of the PicoGX is on its SD card: nothing to declare here.

# This example puts no file in the banks: the save is on the SD card of the PicoGX
