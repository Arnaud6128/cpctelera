#!/bin/bash
##-----------------------------LICENSE NOTICE------------------------------------
##  This file is part of CPCtelera: An Amstrad CPC Game Engine 
##  Copyright (C) 2015 ronaldo / Fremos / Cheesetea / ByteRealms (@FranGallegoBR)
##  Copyright (C) 2026 Arnaud Bouche (@Arnaud6128)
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

###########################################################################
##                        CPCTELERA ENGINE                               ##
##                        Main  Setup File                               ##
##-----------------------------------------------------------------------##
## This file is a script intended for setting up the environment for the ##
## first time, before using it.                                          ##
###########################################################################

## Main Paths
SETUP_PATH="${PWD}"
CPCT_MAIN_DIR="${SETUP_PATH}/cpctelera"
CPCT_TOOLS_DIR="${CPCT_MAIN_DIR}/tools"
CPCT_SCRIPTS_DIR="${CPCT_TOOLS_DIR}/scripts"

## Bash Include files
source "${CPCT_SCRIPTS_DIR}/lib/bash_library.sh"

## Describe the use of the setup script and exit
##
function usage {
   echo "${COLOR_LIGHT_YELLOW}USAGE"
   echo "  ${COLOR_LIGHT_BLUE}$(basename $0) ${COLOR_LIGHT_CYAN}[options]"
   echo
   echo "${COLOR_CYAN}  Setups all the environment and installs CPCtelera. It first compiles \
all the tools included with CPCtelera, its Z80 library and code examples. Finally, it modifies \
your .bashrc or .bash_profile to include CPCT_PATH environment variable, which is used by \
CPCtelera projects to use the tools and link with the library."
   echo
   echo "${COLOR_LIGHT_YELLOW}OPTIONS"
   echo 
   echo "${COLOR_LIGHT_BLUE}  -eme | --enable-machine-echo"
   echo "${COLOR_LIGHT_BLUE}  -dme | --disable-machine-echo"
   echo "${COLOR_CYAN}       Enables or disables pauses between character writes that emulate \
classical machine echo to screen or printer. Enabled by default, except under Cygwin."
   echo 
   echo "${COLOR_LIGHT_BLUE}  -cri | --clean-reinstall"
   echo "${COLOR_CYAN}       Cleans all previous builds of CPCtelera before compiling and \
setting up tools, library and examples."
   echo
   echo "${COLOR_LIGHT_BLUE}  -sl | --slim"
   echo "${COLOR_CYAN}       Once everything is installed, removes the intermediate files generated \
while building the tools: SDCC's build tree (hundreds of MB), the object files of the other \
tools and the object files of the examples (their .dsk/.cdt/.cpr files are kept). The compressed sources of SDCC (sdcc-4.6.0.tar.gz) are kept, so SDCC can be rebuilt. The Arkos \
Tracker zips of the other systems are removed, the one of this system is kept. The installed \
tools keep working."
   echo
   echo "${COLOR_LIGHT_BLUE}  -h | --help"
   echo "${COLOR_CYAN}       Shows this help information"
   echo ${COLOR_NORMAL}
   exit 1
}

## More paths defined
CPCT_EXAMPLES_DIR=${SETUP_PATH}/examples
CPCT_SRC_DIR=${CPCT_MAIN_DIR}/src
CPCT_CFG_DIR=${CPCT_MAIN_DIR}/cfg
CPCT_BIN_DIR=${CPCT_MAIN_DIR}/bin
CPCT_DOCS_DIR=${CPCT_MAIN_DIR}/docs
CPCT_LOGS_DIR=${CPCT_MAIN_DIR}/logs
CPCT_TOOLS_2CDT_DIR=${CPCT_TOOLS_DIR}/2cdt
CPCT_TOOLS_CPC2CDT_DIR=${CPCT_TOOLS_DIR}/cpc2cdt
CPCT_TOOLS_HEX2BIN_DIR=${CPCT_TOOLS_DIR}/hex2bin-2.0
CPCT_TOOLS_DSKGEN_DIR=${CPCT_TOOLS_DIR}/dskgen 
CPCT_TOOLS_IDSK_DIR=${CPCT_TOOLS_DIR}/iDSK-0.13
CPCT_TOOLS_SDCC_DIR=${CPCT_TOOLS_DIR}/sdcc-4.6.0
CPCT_TOOLS_IMG2CPC_DIR=${CPCT_TOOLS_DIR}/img2cpc
CPCT_TOOLS_RGAS_DIR=${CPCT_TOOLS_DIR}/gfx/rgas-1.2.5
CPCT_TOOLS_ARKOS_DIR=${CPCT_TOOLS_DIR}/ArkosTracker-3
CPCT_TOOLS_ZX7B_DIR=${CPCT_TOOLS_DIR}/zx7b
CPCT_TOOLS_RASM_DIR=${CPCT_TOOLS_DIR}/rasm
CPCT_TOOLS_ANDROID_DIR=${CPCT_TOOLS_DIR}/android
CPCT_TOOLS_ANDROID_BIN_DIR=${CPCT_TOOLS_ANDROID_DIR}/bin
CPCT_TOOLS_ANDROID_CERTS_DIR=${CPCT_TOOLS_ANDROID_DIR}/certs
CPCT_TOOLS_ANDROID_RVMENG_DIR=${CPCT_TOOLS_ANDROID_DIR}/rvmengine
CPCT_TEMPLATES_DIR=${CPCT_SCRIPTS_DIR}/templates
CPCT_TEMPLATES_NEWPRJ_DIR=${CPCT_SCRIPTS_DIR}/templates/newprj
CPCT_TEMPLATES_NEWPRJ_SRC_DIR=${CPCT_SCRIPTS_DIR}/templates/newprj/src
CPCT_TEMPLATES_NEWPRJ_CFG_DIR=${CPCT_SCRIPTS_DIR}/templates/newprj/cfg
CPCT_TEMPLATES_NEWPRJ_VCD_DIR=${CPCT_SCRIPTS_DIR}/templates/newprj/vscode
CPCT_TEMPLATES_NEWPRJ_EXP_DIR=${CPCT_TEMPLATES_NEWPRJ_CFG_DIR}/export

## Main Makefiles and other files
CPCT_TOOLS_MAKEFILE=${CPCT_TOOLS_DIR}/Makefile
CPCT_LIB_MAKEFILE=${CPCT_MAIN_DIR}/Makefile
CPCT_EXAMPLES_MAKEFILE=${CPCT_EXAMPLES_DIR}/Makefile
CPCT_TEMPLATES_MAKEFILE=${CPCT_TEMPLATES_NEWPRJ_DIR}/Makefile
CPCT_TEMPLATES_CFG=${CPCT_TEMPLATES_NEWPRJ_CFG_DIR}/build_config.mk
CPCT_TEMPLATES_CDT=${CPCT_TEMPLATES_NEWPRJ_CFG_DIR}/cdt_manager.mk
CPCT_TEMPLATES_PCK=${CPCT_TEMPLATES_NEWPRJ_CFG_DIR}/compression.mk
CPCT_TEMPLATES_MUS=${CPCT_TEMPLATES_NEWPRJ_CFG_DIR}/music_conversion.mk
CPCT_TEMPLATES_TIL=${CPCT_TEMPLATES_NEWPRJ_CFG_DIR}/tilemap_conversion.mk
CPCT_TEMPLATES_IMG=${CPCT_TEMPLATES_NEWPRJ_CFG_DIR}/image_conversion.mk
CPCT_TEMPLATES_EXP_ANDROID=${CPCT_TEMPLATES_NEWPRJ_EXP_DIR}/android.mk
CPCT_TEMPLATES_CFG_TMPL=${CPCT_TEMPLATES_NEWPRJ_CFG_DIR}/build_config.tmpl.mk
CPCT_TEMPLATES_MAIN=${CPCT_TEMPLATES_NEWPRJ_SRC_DIR}/main.c
CPCT_TEMPLATES_BASHRC=${CPCT_TEMPLATES_DIR}/bashrc.tmpl

## Executable files
CPCT_ARKOS_SONG2AKG=${CPCT_TOOLS_ARKOS_DIR}/tools/SongToAkg.exe
CPCT_ARKOS_SONG2AKM=${CPCT_TOOLS_ARKOS_DIR}/tools/SongToAkm.exe
CPCT_ARKOS_SONG2FX=${CPCT_TOOLS_ARKOS_DIR}/tools/SongToSoundEffects.exe
CPCT_ZIPALIGN_LINUX32=${CPCT_TOOLS_ANDROID_BIN_DIR}/zipalign/linux/zipalign32
CPCT_ZIPALIGN_WIN32=${CPCT_TOOLS_ANDROID_BIN_DIR}/zipalign/win/32/zipalign.exe
CPCT_ZIPALIGN_WIN32_DLL=${CPCT_TOOLS_ANDROID_BIN_DIR}/zipalign/win/32/libwinpthread-1.dll
CPCT_JARSIGNER=${CPCT_TOOLS_ANDROID_BIN_DIR}/sun/jarsigner.jar
CPCT_KEYTOOL=${CPCT_TOOLS_ANDROID_BIN_DIR}/sun/keytool.jar
CPCT_APKTOOL=${CPCT_TOOLS_ANDROID_BIN_DIR}/apktool/apktool_2.4.0.jar
CPCT_RVMENG_APK=${CPCT_TOOLS_ANDROID_RVMENG_DIR}/defaultRVMapp.apk

## All directories and files
CPCT_DIRS=("${CPCT_MAIN_DIR}" "${CPCT_LOGS_DIR}" "${CPCT_EXAMPLES_DIR}" "${CPCT_TOOLS_DIR}"
           "${CPCT_SRC_DIR}" "${CPCT_CFG_DIR}" "${CPCT_TOOLS_2CDT_DIR}" "${CPCT_TOOLS_HEX2BIN_DIR}" 
           "${CPCT_TOOLS_IDSK_DIR}" "${CPCT_TOOLS_SDCC_DIR}" "${CPCT_TEMPLATES_DIR}"
           "${CPCT_TEMPLATES_NEWPRJ_DIR}" "${CPCT_TOOLS_IMG2CPC_DIR}" "${CPCT_TOOLS_RGAS_DIR}" 
           "${CPCT_TOOLS_ARKOS_DIR}" "${CPCT_TEMPLATES_NEWPRJ_SRC_DIR}" "${CPCT_BIN_DIR}"
           "${CPCT_TEMPLATES_NEWPRJ_CFG_DIR}" "${CPCT_TEMPLATES_NEWPRJ_VCD_DIR}" "${CPCT_TEMPLATES_NEWPRJ_EXP_DIR}"
           "${CPCT_DOCS_DIR}" "${CPCT_TOOLS_CPC2CDT_DIR}" "${CPCT_TOOLS_ANDROID_DIR}" "${CPCT_TOOLS_ANDROID_BIN_DIR}"
           "${CPCT_TOOLS_ANDROID_CERTS_DIR}" "${CPCT_TOOLS_ANDROID_RVMENG_DIR}" "${CPCT_TOOLS_DSKGEN_DIR}"
           "${CPCT_TOOLS_ZX7B_DIR}")
CPCT_FILES=("${CPCT_TOOLS_MAKEFILE}" "${CPCT_LIB_MAKEFILE}" "${CPCT_EXAMPLES_MAKEFILE}" 
            "${CPCT_TEMPLATES_CFG_TMPL}" "${CPCT_TEMPLATES_MAKEFILE}" "${CPCT_TEMPLATES_MAIN}"
            "${CPCT_TEMPLATES_CDT}" "${CPCT_TEMPLATES_PCK}" "${CPCT_TEMPLATES_MUS}" 
            "${CPCT_TEMPLATES_TIL}" "${CPCT_TEMPLATES_IMG}" "${CPCT_TEMPLATES_BASHRC}"
            "${CPCT_TEMPLATES_EXP_ANDROID}" )
CPCT_EXECUTABLE_FILES=("${CPCT_ARKOS_SONG2AKG}" "${CPCT_ARKOS_SONG2AKM}" "${CPCT_ARKOS_SONG2FX}" "${CPCT_ZIPALIGN_LINUX32}"
            "${CPCT_ZIPALIGN_WIN32}" "${CPCT_ZIPALIGN_WIN32_DLL}" "${CPCT_JARSIGNER}" "${CPCT_KEYTOOL}"
            "${CPCT_APKTOOL}" "${CPCT_RVMENG_APK}")

## Generated files
CPCT_EXAMPLES_BUILD_LOG=${CPCT_LOGS_DIR}/examples_building.log
CPCT_TOOLS_BUILD_LOG=${CPCT_LOGS_DIR}/tool_building.log
CPCT_LIB_BUILD_LOG=${CPCT_LOGS_DIR}/library_building.log
CPCT_EXAMPLES_BUILD_LOG_TOTAL_BYTES_CLEAN=41116
CPCT_EXAMPLES_BUILD_LOG_TOTAL_BYTES=244148
CPCT_TOOLS_BUILD_LOG_TOTAL_BYTES_CLEAN=65645
CPCT_TOOLS_BUILD_LOG_TOTAL_BYTES=1235188
CPCT_LIB_BUILD_LOG_TOTAL_BYTES_CLEAN=363
CPCT_LIB_BUILD_LOG_TOTAL_BYTES=141551

## Substitution tags
CPCT_TAG_MAINPATH="%%%CPCTELERA_PATH%%%"
CPCT_TAG_SCRIPTSPATH="%%%CPCTELERA_SCRIPTS_PATH%%%"

## Required stuff for running CPCtelera
REQUIRED_COMMANDS=(gcc g++ make bison flex clang tar)
COMM_NUM=0
COMMAND_EXPLANATION[$COMM_NUM]="${REQUIRED_COMMANDS[$COMM_NUM]} compiler is required to compile tools. Please \
install it or build-essentials and run setup again."
COMM_NUM=$((COMM_NUM + 1))
COMMAND_EXPLANATION[$COMM_NUM]="${REQUIRED_COMMANDS[$COMM_NUM]} compiler is required to compile tools. Please \
install it or build-essentials and run setup again."
COMM_NUM=$((COMM_NUM + 1))
COMMAND_EXPLANATION[$COMM_NUM]="${REQUIRED_COMMANDS[$COMM_NUM]} is required for all CPCtelera's build systems. \
Please, install it and run setup again."
COMM_NUM=$((COMM_NUM + 1))
COMMAND_EXPLANATION[$COMM_NUM]="${REQUIRED_COMMANDS[$COMM_NUM]} is required to compile SDCC. Please, install it \
and run setup again."
COMM_NUM=$((COMM_NUM + 1))
COMMAND_EXPLANATION[$COMM_NUM]="${REQUIRED_COMMANDS[$COMM_NUM]} is required to compile SDCC. Please, install it \
and run setup again."
COMM_NUM=$((COMM_NUM + 1))
COMMAND_EXPLANATION[$COMM_NUM]="${REQUIRED_COMMANDS[$COMM_NUM]} is required to compile rasm. Please, install it \
and run setup again."
COMM_NUM=$((COMM_NUM + 1))
COMMAND_EXPLANATION[$COMM_NUM]="${REQUIRED_COMMANDS[$COMM_NUM]} is required to extract the sources of SDCC. Please, install it \
and run setup again."
COMM_NUM=$((COMM_NUM + 1))
GCC_MINIMUM_VERSION="5.1"

REQUIRED_LIBRARIES=("boost/graph/adjacency_list.hpp")
LIBRARIES_EXPLANATION[0]="${REQUIRED_LIBRARIES[0]} is part of libboost, which is required for building SDCC. Please, install boost / libboost-dev / libboost-devel or similar in your system and run setup again."

REQUIRED_LIBRARIES+=("zlib.h")
LIBRARIES_EXPLANATION+=("${REQUIRED_LIBRARIES[1]} is required for building tools. Please, install zlib1g-dev / zlib-devel or similar in your system and run setup again.")

## libintl.h is not required in Mac OSX
if ! checkSystem "osx"; then
   REQUIRED_LIBRARIES+=( "libintl.h" )
   LIBRARIES_EXPLANATION+=( "Libintl (development) is required to build SDCC, which makes use of internationalization. Please, install intltool / libintl-dev / libint-devel or similar in your system and run setup again." )
fi
## Freeimage is not required in Cygwin (binaries already included)
if ! checkSystem "cygwin"; then
   REQUIRED_LIBRARIES+=( "FreeImage.h" )
   LIBRARIES_EXPLANATION+=( "Freeimage (development) is required to build Img2CPC. Please, install freeimage / libfreeimage-dev / freeimage-devel or similar in your system and run setup again." )
fi

## On cygwin, machine echo is disabled by default as it is too slow
if checkSystem "cygwin"; then
   disableMachineEchoSleep
fi

##
## Setup Control Variables and 
## Process Command line parameters
##
CLEANREINSTALL=false
SLIM=false
while (( $# >= 1 )); do
   case $1 in
      ## Disable Machine Echo
      "-eme" | "--enable-machine-echo")
         enableMachineEchoSleep
      ;;
      ## Disable Machine Echo
      "-dme" | "--disable-machine-echo")
         disableMachineEchoSleep
      ;;
      ## Get number of bytes
      "-cri" | "--clean-reinstall")
         CLEANREINSTALL=true
      ;;
      ## Remove SDCC intermediate build files once installed
      "-sl" | "--slim")
         SLIM=true
      ;;
      ## Show Help
      "-h" | "--help")
         usage
      ;;
      ## Unrecognized parameter / command line option
      *)
         paramError "Unrecognized parameter / command line option '$1'" 7
      ;;
   esac
   shift
done

###############################################################
###############################################################
## Perform CPCtelera requirements tests
##   - Check directory structure
##   - Check required commands installed
##   - Check required libraries installed
##
clearScreen
welcomeMessage
stageMessage "1" "CPCtelera initial tests"

# Check directory structure
coloredMachineEcho "${COLOR_CYAN}" 0.005 "> Checking directory structure..."

## Checking main path has no spaces in its name
EnsureFilenameHasNoSpaces "$CPCT_MAIN_DIR" "CPCtelera installation path cannot have spaces in between. Please ensure CPCtelera is in a path without spaces before relaunching setup.sh. "

## Checking that directories exist
for (( i = 0; i < ${#CPCT_DIRS[@]}; i++ )); do
   EnsureExists directory "${CPCT_DIRS[$i]}"
done
drawOK

# Check file structure
coloredMachineEcho "${COLOR_CYAN}" 0.005 "> Checking important files......."
for (( i = 0; i < ${#CPCT_FILES[@]}; i++ )); do
   EnsureExists file "${CPCT_FILES[$i]}"
done
drawOK

# Arkos Tracker 3 command line tools : one folder per system
#   tools/windows : SongTo*.exe  (Cygwin)
#   tools/linux   : SongTo*      (Linux, Windows Subsystem for Linux)
#   tools/macos   : SongTo*      (Mac OSX)
# Old layout (tools/SongTo*.exe) is kept if the system folder doesn't exist
if checkSystem "cygwin"; then
   AT3_TOOLS_OS=windows
   AT3_TOOLS_EXT=.exe
elif checkSystem "osx"; then
   AT3_TOOLS_OS=macos
   AT3_TOOLS_EXT=
else
   AT3_TOOLS_OS=linux
   AT3_TOOLS_EXT=
fi

# Arkos Tracker 3 is installed from the zip of the current system, in tools/ArkosTracker-3/zip:
#   ArkosTracker-windows-<version>.zip, ArkosTracker-linux64-<version>.zip, ArkosTracker-macosx-<version>.zip
# Only one version is kept there: to change it, replace the three zips. The content of the zip goes to
# tools/ArkosTracker-3, its command line tools to tools/ArkosTracker-3/tools/<system>. It is extracted again
# when the version changes or with --clean-reinstall (zip/ and cpctelera/ are never removed)
function installArkosTracker {
   local ZIPS VERSION TMP_DIR TOOLS_DIR
   case "${AT3_TOOLS_OS}" in
      windows) AT3_ZIP_SYSTEM=windows ;;
      linux)   AT3_ZIP_SYSTEM=linux64 ;;
      macos)   AT3_ZIP_SYSTEM=macosx  ;;
   esac

   ZIPS=("${CPCT_TOOLS_ARKOS_DIR}/zip/ArkosTracker-${AT3_ZIP_SYSTEM}-"*.zip)
   if [[ ${#ZIPS[@]} -ne 1 || ! -f "${ZIPS[0]}" ]]; then
      Error "There must be one (and only one) ArkosTracker-${AT3_ZIP_SYSTEM}-<version>.zip in '${CPCT_TOOLS_ARKOS_DIR}/zip'." 126
   fi
   VERSION=${ZIPS[0]##*-}
   VERSION=${VERSION%.zip}
   TOOLS_DIR="${CPCT_TOOLS_ARKOS_DIR}/tools/${AT3_TOOLS_OS}"

   # Already installed for this system
   if ! $CLEANREINSTALL && [[ "$(cat "${TOOLS_DIR}/.version" 2> /dev/null)" == "${VERSION}" ]]; then
      return 0
   fi

   EnsureCommandAvailable unzip "Command 'unzip' is required to install Arkos Tracker 3. Please, install it and run setup again."

   # Another version is installed: remove it, so that no file of it remains. The same version installed
   # for another system (folder shared by Cygwin and WSL) is kept
   if $CLEANREINSTALL || [[ "$(cat "${CPCT_TOOLS_ARKOS_DIR}/.version" 2> /dev/null)" != "${VERSION}" ]]; then
      find "${CPCT_TOOLS_ARKOS_DIR}" -mindepth 1 -maxdepth 1 ! -name zip ! -name cpctelera -exec rm -rf {} +
   fi

   TMP_DIR="${CPCT_TOOLS_ARKOS_DIR}/.extract"
   rm -rf "${TMP_DIR}"
   unzip -q "${ZIPS[0]}" -d "${TMP_DIR}" || Error "Could not extract '${ZIPS[0]}'." 127
   mkdir -p "${TOOLS_DIR}"
   mv -f "${TMP_DIR}/ArkosTracker3/tools/"* "${TOOLS_DIR}/" && rmdir "${TMP_DIR}/ArkosTracker3/tools" &&
      cp -Rpf "${TMP_DIR}/ArkosTracker3/." "${CPCT_TOOLS_ARKOS_DIR}/" ||
      Error "Could not install Arkos Tracker ${VERSION} in '${CPCT_TOOLS_ARKOS_DIR}'." 127
   rm -rf "${TMP_DIR}"

   # A zip does not always keep the execution rights
   chmod u+x "${TOOLS_DIR}/"*
   chmod -f u+x "${CPCT_TOOLS_ARKOS_DIR}/ArkosTracker3.exe" "${CPCT_TOOLS_ARKOS_DIR}/ArkosTracker3" \
                "${CPCT_TOOLS_ARKOS_DIR}/ArkosTracker3.app/Contents/MacOS/"*

   echo "${VERSION}" > "${CPCT_TOOLS_ARKOS_DIR}/.version"
   echo "${VERSION}" > "${TOOLS_DIR}/.version"
}

coloredMachineEcho "${COLOR_CYAN}" 0.005 "> Installing Arkos Tracker 3......."
installArkosTracker
drawOK

AT3_TOOLS_DIR=${CPCT_TOOLS_ARKOS_DIR}/tools/${AT3_TOOLS_OS}
if [[ -d "${AT3_TOOLS_DIR}" ]]; then
   for (( i = 0; i < ${#CPCT_EXECUTABLE_FILES[@]}; i++ )); do 
      CPCT_EXECUTABLE_FILES[$i]=${CPCT_EXECUTABLE_FILES[$i]/${CPCT_ARKOS_SONG2AKG}/"${AT3_TOOLS_DIR}/SongToAkg${AT3_TOOLS_EXT}"}
      CPCT_EXECUTABLE_FILES[$i]=${CPCT_EXECUTABLE_FILES[$i]/${CPCT_ARKOS_SONG2AKM}/"${AT3_TOOLS_DIR}/SongToAkm${AT3_TOOLS_EXT}"}
      CPCT_EXECUTABLE_FILES[$i]=${CPCT_EXECUTABLE_FILES[$i]/${CPCT_ARKOS_SONG2FX}/"${AT3_TOOLS_DIR}/SongToSoundEffects${AT3_TOOLS_EXT}"}
   done
fi

# Check executable files
coloredMachineEcho "${COLOR_CYAN}" 0.005 "> Checking executable files......"
for (( i = 0; i < ${#CPCT_EXECUTABLE_FILES[@]}; i++ )); do
   ensureExistsAndIsExecutable file "${CPCT_EXECUTABLE_FILES[$i]}"
done
drawOK

# Check installed commands
coloredMachineEcho "${COLOR_CYAN}" 0.005 "> Checking required commands..."$'\n'
for (( i = 0; i < ${#REQUIRED_COMMANDS[@]}; i++ )); do
   coloredMachineEcho "${COLOR_CYAN}" 0.005 ">>> Looking for '${REQUIRED_COMMANDS[$i]}'..."
   EnsureCommandAvailable ${REQUIRED_COMMANDS[$i]} "Command '${REQUIRED_COMMANDS[$i]}' not found installed in the system. ${COMMAND_EXPLANATION[$i]}"
   drawOK
done

# Check Command versions
coloredMachineEcho "${COLOR_CYAN}" 0.005 "> Checking command versions..."$'\n'

## Different check depending if the main compiler is CLang or GCC
if isClangDefaultCompiler; then
   ## Checks for CLang Compiler
   coloredMachineEcho "${COLOR_CYAN}" 0.005 ">>> Clang has C++11 support..."
   ensureClangHasRequiredFeatures
   drawOK
else
   ## Checks for GCC Compiler
   coloredMachineEcho "${COLOR_CYAN}" 0.005 ">>> GNU GCC/G++ Version >= $GCC_MINIMUM_VERSION..."
   checkMinimumGCCVersion "$GCC_MINIMUM_VERSION"
   case "$?" in
      1) Error "CPCtelera requires GCC $GCC_MINIMUM_VERSION or greater. Please, update \
   your GCC version and run setup again." 1
      ;;
      -1) Error "It was impossible to determine your GCC version. Either your GCC version \
   is too old (previous to 1999) or something is wrong with your GCC installation. Please \
   check your GCC installation and update your version to $GCC_MINIMUM_VERSION or greater \
   and run setup again." 2
      ;;
      *) drawOK 
      ;;
   esac
fi

# Check installed libraries
coloredMachineEcho "${COLOR_CYAN}" 0.005 "> Checking required libraries..."$'\n'
for (( i = 0; i < ${#REQUIRED_LIBRARIES[@]}; i++ )); do
   coloredMachineEcho "${COLOR_CYAN}" 0.005 ">>> Looking for '${REQUIRED_LIBRARIES[$i]}'..."
   EnsureCPPHeaderAvailable ${REQUIRED_LIBRARIES[$i]} "Header file '${REQUIRED_LIBRARIES[$i]}' not found in the system. ${LIBRARIES_EXPLANATION[$i]}"
   drawOK
done
coloredMachineEcho ${COLOR_LIGHT_GREEN} 0.002 "Everything seems to be OK."$'\n'

###############################################################
###############################################################
## Build CPCtelera tools, library and examples
##
stageMessage "2" "Building CPCtelera tools, z80 library and examples"
coloredMachineEcho "${COLOR_CYAN}" 0.005 "> Proceeding to build required tools to build and manage CPCtelera and other software for Amstrad CPC (This might take a while, depending on your system)."$'\n'

###------
# Clean previous installations, if the user requested it
###------
if $CLEANREINSTALL; then
   coloredMachineEcho "${COLOR_CYAN}" 0.005 ">> Cleaning previous installation to perform a clean reinstall..."$'\n'
   
   ## Cleaning tools
   coloredMachineEcho "${COLOR_CYAN}" 0.005 ">>> Cleaning previosly built tools:    "
   makeWithProgressSupervision "$CPCT_TOOLS_DIR" "$CPCT_TOOLS_BUILD_LOG" cleanall \
                              "$CPCT_TOOLS_BUILD_LOG_TOTAL_BYTES_CLEAN"  35  0.05  \
                    "There was an error cleaning previous build of CPCtelera's tools" 

   ## Cleaning library
   coloredMachineEcho "${COLOR_CYAN}" 0.005 ">>> Cleaning previosly built z80 lib:  "
   makeWithProgressSupervision "$CPCT_MAIN_DIR" "$CPCT_LIB_BUILD_LOG" cleanall \
                             "$CPCT_LIB_BUILD_LOG_TOTAL_BYTES_CLEAN"  35  0.05  \
               "There was an error cleaning previous build of CPCtelera's Z80 Library" 

   ## Cleaning examples
   coloredMachineEcho "${COLOR_CYAN}" 0.005 ">>> Cleaning previosly built examples: "
   makeWithProgressSupervision "$CPCT_EXAMPLES_DIR" "$CPCT_EXAMPLES_BUILD_LOG" cleanall \
                                 "$CPCT_EXAMPLES_BUILD_LOG_TOTAL_BYTES_CLEAN"  35  0.1  \
               "There was an error cleaning previous build of CPCtelera's examples" 

   coloredMachineEcho "${COLOR_CYAN}" 0.005 ">> Previous install is clean. Proceeding to rebuild..."$'\n'
fi

# Build tools in subshell process, then go monitoring until it finishes
coloredMachineEcho "${COLOR_CYAN}" 0.005 ">>> Building compilation tools:        "
makeWithProgressSupervision "$CPCT_TOOLS_DIR" "$CPCT_TOOLS_BUILD_LOG" "" \
                           "$CPCT_TOOLS_BUILD_LOG_TOTAL_BYTES"  35  0.3  \
                         "There was an error building CPCtelera tools"

# RASM executable name depends on the system: the default Makefile builds 'rasm.exe', while
# Makefile.MacOS / Makefile.MorphOS build 'rasm', and CPCtelera uses 'rasm' (see cfg/global_paths.mk).
# Cygwin resolves both names to the same file, so only other systems need a copy.
if ! checkSystem "cygwin" && [[ -f "${CPCT_TOOLS_RASM_DIR}/rasm.exe" ]]; then
   cp -f "${CPCT_TOOLS_RASM_DIR}/rasm.exe" "${CPCT_TOOLS_RASM_DIR}/rasm"
fi
ensureExistsAndIsExecutable file "${CPCT_TOOLS_RASM_DIR}/rasm"

# Build library in subshell process, then go monitoring until it finishes
coloredMachineEcho "${COLOR_CYAN}" 0.005 ">>> Building cpctelera z80 lib:        "
make -C "${CPCT_MAIN_DIR}" cleanall &> "${CPCT_LIB_BUILD_LOG}"
makeWithProgressSupervision "$CPCT_MAIN_DIR" "$CPCT_LIB_BUILD_LOG" "" \
                          "$CPCT_LIB_BUILD_LOG_TOTAL_BYTES"  35  0.1  \
                     "There was an error building CPCtelera z80 library"

coloredMachineEcho ${COLOR_LIGHT_GREEN} 0.002 "> Bulding procedure finished. "$'\n'
coloredMachineEcho ${COLOR_LIGHT_GREEN} 0.002 "> CPCtelera's tools and library are now ready to be used on your system."$'\n'

# Build examples in subshell process, then go monitoring until it finishes
coloredMachineEcho $'\n'"${COLOR_CYAN}" 0.005 ">>> Building cpctelera examples:       "
export PATH=$PATH:$CPCT_SCRIPTS_DIR
export CPCT_PATH=$CPCT_MAIN_DIR
makeWithProgressSupervision "$CPCT_EXAMPLES_DIR" "$CPCT_EXAMPLES_BUILD_LOG" "" \
                              "$CPCT_EXAMPLES_BUILD_LOG_TOTAL_BYTES"  35  0.1  \
                               "There was an error building CPCtelera examples."

###------
# Slim installation: remove intermediate build files of the tools, if the user requested it
###------
if $SLIM; then
   coloredMachineEcho "${COLOR_CYAN}" 0.005 $'\n'">>> Removing intermediate build files of the tools (--slim): "
   SLIM_BEFORE_MB=$(du -sm "${CPCT_TOOLS_DIR}" "${CPCT_EXAMPLES_DIR}" | awk '{s+=$1} END {print s}')

   ## Tools other than SDCC. Their 'clean' target only removes obj/ folders and object files, never the
   ## executables (rlewb is left out: its 'clean' target removes files that do not match its output)
   SLIM_TOOLS_DIRS=("${CPCT_TOOLS_2CDT_DIR}" "${CPCT_TOOLS_CPC2CDT_DIR}" "${CPCT_TOOLS_HEX2BIN_DIR}"
                    "${CPCT_TOOLS_IDSK_DIR}" "${CPCT_TOOLS_IMG2CPC_DIR}" "${CPCT_TOOLS_DSKGEN_DIR}"
                    "${CPCT_TOOLS_DIR}/zx0" "${CPCT_TOOLS_DIR}/zx1" "${CPCT_TOOLS_ZX7B_DIR}"
                    "${CPCT_TOOLS_RASM_DIR}" "${CPCT_SCRIPTS_DIR}/c_scripts")

   ## Remember every executable of these tools, to check later that none of them has been removed.
   ## Object files, libraries and obj/ folders are left out: they are the very files the cleaning removes, and
   ## some file systems (Cygwin/NTFS) mark them as executable
   SLIM_EXES=()
   while IFS= read -r SLIM_FILE; do
      SLIM_EXES+=("${SLIM_FILE}")
   done < <(find "${SLIM_TOOLS_DIRS[@]}" "${CPCT_SCRIPTS_DIR}" -maxdepth 3 -type f -perm -u+x \
                 ! -name '*.o' ! -name '*.a' ! -name '*.obj' ! -path '*/obj/*' 2> /dev/null)

   ## SDCC build tree: the biggest part
   if ! make -C "${CPCT_TOOLS_SDCC_DIR}" clean >> "${CPCT_TOOLS_BUILD_LOG}" 2>&1; then
      Error "There was an error removing SDCC intermediate build files. Please, check '${CPCT_TOOLS_BUILD_LOG}' for details." 125
   fi

   ## Object files of the other tools (a failure here does not prevent using the tools)
   for SLIM_DIR in "${SLIM_TOOLS_DIRS[@]}"; do
      if [[ -d "${SLIM_DIR}" ]] && ! make -C "${SLIM_DIR}" clean >> "${CPCT_TOOLS_BUILD_LOG}" 2>&1; then
         coloredMachineEcho "${COLOR_LIGHT_YELLOW}" 0.002 $'\n'"> Warning: could not clean '${SLIM_DIR}' (see '${CPCT_TOOLS_BUILD_LOG}')."
      fi
   done

   ## Library built for tmx2data: its 'cleanall' removes obj/ and the static library (tmx2data is already linked)
   SLIM_DIR="${CPCT_SCRIPTS_DIR}/c_scripts/tmx2data/libs/tmxlite"
   if [[ -d "${SLIM_DIR}" ]] && ! make -C "${SLIM_DIR}" cleanall >> "${CPCT_TOOLS_BUILD_LOG}" 2>&1; then
      coloredMachineEcho "${COLOR_LIGHT_YELLOW}" 0.002 $'\n'"> Warning: could not clean '${SLIM_DIR}' (see '${CPCT_TOOLS_BUILD_LOG}')."
   fi

   ## Examples: 'clean' removes their obj/ folders (and the files generated from their assets), but not the
   ## final .dsk/.cdt/.cpr/.sna. A failure here does not prevent using CPCtelera
   if ! make -C "${CPCT_EXAMPLES_DIR}" clean >> "${CPCT_EXAMPLES_BUILD_LOG}" 2>&1; then
      coloredMachineEcho "${COLOR_LIGHT_YELLOW}" 0.002 $'\n'"> Warning: could not clean the examples (see '${CPCT_EXAMPLES_BUILD_LOG}')."
   fi

   ## Arkos Tracker 3 zips of the other systems. The one of this system is kept, to be able to reinstall
   find "${CPCT_TOOLS_ARKOS_DIR}/zip" -maxdepth 1 -type f -name 'ArkosTracker-*.zip' \
        ! -name "ArkosTracker-${AT3_ZIP_SYSTEM}-*.zip" -delete

   ## Installed tools must have survived the cleaning
   ensureExistsAndIsExecutable file "${CPCT_TOOLS_SDCC_DIR}/bin/sdcc"
   for SLIM_FILE in "${SLIM_EXES[@]}"; do
      ensureExistsAndIsExecutable file "${SLIM_FILE}"
   done
   drawOK
   SLIM_AFTER_MB=$(du -sm "${CPCT_TOOLS_DIR}" "${CPCT_EXAMPLES_DIR}" | awk '{s+=$1} END {print s}')
   coloredMachineEcho "${COLOR_LIGHT_GREEN}" 0.002 "> Disk space saved: $(( SLIM_BEFORE_MB - SLIM_AFTER_MB )) MB"$'\n'
fi

###############################################################
###############################################################
## Configuring environment and project templates
##
stageMessage "3" "Configuring CPCtelera environment"
coloredMachineEcho "${COLOR_CYAN}" 0.005 "> Setting up present CPCtelera folder as install directory and configuring routes and templates..."$'\n'

## Select System-dependent profile script
PROFILE=$(bashProfileFilename)

# Configuring CPCTelera global path in templates
coloredMachineEcho "${COLOR_CYAN}" 0.005 ">>> CPCTelera full path: ${COLOR_WHITE}${CPCT_MAIN_DIR}"$'\n'
coloredMachineEcho "${COLOR_CYAN}" 0.005 ">>> Inserting full path into build config template..."
cp "${CPCT_TEMPLATES_CFG_TMPL}" "${CPCT_TEMPLATES_CFG}"
replaceTaggedLine "${CPCT_TAG_MAINPATH}" "CPCT_PATH := ${CPCT_MAIN_DIR}\#${CPCT_TAG_MAINPATH}" "${CPCT_TEMPLATES_CFG}" '#'
drawOK

# Configuring PATH to use CPCTelera scripts in the system
coloredMachineEcho "${COLOR_CYAN}" 0.005 ">>> CPCTelera scripts path: ${COLOR_WHITE}${CPCT_SCRIPTS_DIR}"$'\n'
coloredMachineEcho "${COLOR_CYAN}" 0.005 ">>> Adding scripts path to ${COLOR_WHITE}\$PATH${COLOR_CYAN} variable in ${COLOR_WHITE}${PROFILE}${COLOR_CYAN}..."

# First, eliminate previous instances of CPCTelera into PROFILE, then add new
touch "$PROFILE"
removeLinesBetween "###CPCTELERA_START" "###CPCTELERA_END" "$PROFILE"
removeTrailingBlankLines "$PROFILE"
cat "$CPCT_TEMPLATES_BASHRC" >> "$PROFILE"
replaceTag "$CPCT_TAG_MAINPATH" "$CPCT_MAIN_DIR" "$PROFILE" '#'
replaceTag "$CPCT_TAG_SCRIPTSPATH" "$CPCT_SCRIPTS_DIR" "$PROFILE" '#'
drawOK

###############################################################
###############################################################
## Final message to the user
##
echo
coloredMachineEcho ${COLOR_LIGHT_WHITE} 0.002 "%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%"$'\n'"%%%"
coloredMachineEcho ${COLOR_LIGHT_GREEN} 0.002 " CPCtelera is now ready to be used on your system. "
coloredMachineEcho ${COLOR_LIGHT_WHITE} 0.002 "%%%"$'\n'"%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%"$'\n'
echo

coloredMachineEcho ${COLOR_CYAN} 0.001 "You may now go to the examples folder and play around with the included \
example projects. Inside any project's folder, just type make to create CDT and DSK files for Amstrad CPC. In the \
${COLOR_WHITE}src/${COLOR_CYAN} folder you will find C source code for each example. The ${COLOR_WHITE}cfg/\
${COLOR_CYAN} folder contains the building configuration for your project. Change everything as you like."$'\n'
echo
coloredMachineEcho ${COLOR_CYAN} 0.001 "If you wanted to create a new project, you may use \
${COLOR_WHITE}cpct_mkproject <project_folder>${COLOR_CYAN}. This is a script that automates the creation \
of new projects. For convenience, it has been included in your ${COLOR_WHITE}\$PATH${COLOR_CYAN} environment \
variable (you need to open a new shell for this to take effect). You may create projects anywhere, provided \
you do not change CPCtelera's main folder location. "$'\n'
echo
coloredMachineEcho ${COLOR_CYAN} 0.001 "If you have any comments, please go to \
${COLOR_WHITE}https://github.com/lronaldo/cpctelera${COLOR_CYAN} or send an email \
${COLOR_WHITE}cpctelera@cheesetea.com${COLOR_CYAN}. We hope you enjoy the library and expect to see your \
games comming out soon :)."$'\n'
echo ${COLOR_NORMAL}
