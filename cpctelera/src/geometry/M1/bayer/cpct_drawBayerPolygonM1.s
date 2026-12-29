;;-----------------------------LICENSE NOTICE------------------------------------
;;  This file is part of CPCtelera: An Amstrad CPC Game Engine
;;  Copyright (C) 2026 Xavier Jollet (@SagaDS)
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
.module cpct_geometry

; Common bayer variables
.globl bayer_screenY                            ;

; Helper methods
.globl cpct_bayerDrawHLineM1_asm                ; Draw an horizontal line based on bayer matrix
.globl cpct_compareSigned16_asm                 ; Compare 2 signed 16bit values (HL and DE)
.globl cpct_compScreenLine_asm                  ; Compute the starting adress of a line of screen using current VMemStart
.globl cpct_incScreenLine_asm                   ; Retrieve next line starting adress of screen (from compScreenLine)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;
;; Function: cpct_drawBayerPolygonM1
;;
;;    Draw a Bayer 4x4 dithering area defined by an ordered convex list of on-screen (u16 x, u16 y) points.
;;    
;;
;; C Definition:
;;    void <cpct_drawBayerPolygonM1>(const u16 *PtArray, u16 nbPoints);
;;
;; Input Parameters:
;;    (2B HL)     PtArray - Adress of i16 Points list defining a polygon to draw
;;    (2B DE)     nbPoints - Only E (low byte) is used
;;
;; Warning:
;;    The area defined by the polygon is drawn from lowest to highest Y vertex 
;;    by following edges on each side.
;;    So geometry need to be convex while drawing an horizontal scanline.
;;    The algorithm inactivate vertex that does not follow this rule.
;;
;; Details:
;;   1. Reject polygons with less than three vertices.
;;   2. Preserve the input pointer and vertex count in the geometry workspace.
;;   3. Scan every vertex to find topY, bottomY,  topIndex, topMinX,
;;      and topMaxX.
;;   4. Select topY as the initial scanline and position it in the Bayer
;;      screen-line lookup.
;;   5. Draw the topmost horizontal interval from topMinX through topMaxX.
;;   6. If the top and bottom rows are the same, terminate; otherwise initialize
;;      one forward edge and one reverse-order edge.
;;   7. Advance both initialized edges once to place their X coordinates on the
;;      row immediately below the topmost row.
;;   8. Set currentY to that first row below the top row.
;;   9. At the start of each row, replace either chain edge that has reached its
;;      end by the next non-horizontal polygon edge.
;;   10. Copy the forward-edge X coordinate into spanX0 and the backward-edge X
;;       coordinate into spanX1.
;;   11. Draw the current horizontal span using Bayer Matrix.
;;   12. If currentY is bottomY, terminate without advancing further.
;;   13. Advance every active edge from the current row to the next row.
;;   14. Increment currentY and repeat from step 9.
;;   15. Restore IX/IY and return when the row loop or the initial validation
;;       exits.
;; 
;; Destroyed Register values:
;;    AF, BC, DE, HL
;;
;; Required memory:
;;    888 bytes code + 62 bytes data
;;
;; Time Measures (estimated; excludes time spent inside external routines):
;; (start code)
;;    Case / Coordinates                        | NOP (us) | Outside calls
;;   ----------------------------------------------------------------------
;;    Triangle  (0,0) (100,30) (30,100)         | ~32,000  | 202
;;    Rectangle (0,0) (319,0) (319,199) (0,199) | ~50,000  | 402
;;   ----------------------------------------------------------------------
;;
;; Outside-call breakdown on first triangle case:
;;      cpct_compScreenLine_asm          1  Initial top scanline address
;;      cpct_incScreenLine_asm         100  One per transition between scanlines
;;      cpct_bayerDrawHLineM1_asm      101  One per scanline, including both ends
;;      cpct_compareSigned16_asm       2xV  V = Nb vertex sharing the top scanline - 1
;; (end code)
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;


.area _CODE
_cpct_drawBayerPolygonM1::
cpct_drawBayerPolygonM1_asm::
    push    ix                                  ;; [5] Preserve caller IX
    push    iy                                  ;; [5] Preserve caller IY

    ld      (inputPtr),hl                       ;; [5] Save the ordered vertex-list pointer
    ld      a,e                                 ;; [1] Get the byte-sized vertex count
    ld      (nbInput),a                         ;; [4] Store the vertex count in workspace
    cp      #3                                  ;; [2] A polygon needs at least three vertices
    jp      c,polygon_exit                      ;; [3] Exit for an invalid polygon

    call    findVerticalBounds                  ;; [5] Find vertical limits and top-row X limits

    ld      a,(topY)                            ;; [4] Load the first row to draw
    ld      (currentY),a                        ;; [4] Initialize the current scanline
    ld      b,a                                 ;; [1] B = Y for screen-line helper
    call    cpct_compScreenLine_asm             ;; [5] Calculate the top screen row address

    ld      hl,(topMinX)                        ;; [5] Load the left top-row endpoint
    ld      (spanX0),hl                         ;; [5] Set the span left endpoint
    ld      hl,(topMaxX)                        ;; [5] Load the right top-row endpoint
    ld      (spanX1),hl                         ;; [5] Set the span right endpoint
    call    drawSpan                            ;; [5] Draw the top horizontal span

    ld      a,(topY)                            ;; [4] Check whether there are lower rows
    ld      b,a                                 ;; [1] Keep top Y for the comparison
    ld      a,(bottomY)                         ;; [4] Load the bottom Y
    cp      b                                   ;; [1] Compare bottom Y with top Y
    jp      z,polygon_exit                      ;; [3] Exit if the polygon is a flat segment

    call    setupForwardChain                   ;; [5] Build the forward contour edge
    call    setupBackwardChain                  ;; [5] Build the reverse contour edge

    ld      hl,#edgeForward                     ;; [3] HL =  forward edge state
    ld      a,(forwardActive)                   ;; [4] A = forward edge exists
    or      a                                   ;; [1] Check if 0
    call    nz,polygonAdvanceEdge               ;; [3/5] Advance the forward edge to the next row
    ld      hl,#edgeBackward                    ;; [3] HL = backward edge state
    ld      a,(backwardActive)                  ;; [4] A =  backward edge exists
    or      a                                   ;; [1] Check if 0
    call    nz,polygonAdvanceEdge               ;; [3/5] Advance the backward edge to the next row

    ld      a,(topY)                            ;; [4] A = First Y value from TOP
    inc     a                                   ;; [1] Increment to the next scanline
    ld      (currentY),a                        ;; [4] Store the first lower row in current algorithm
    call    cpct_incScreenLine_asm              ;; [5] Advance the shared Bayer screen row

;; The row loop
row_loop:
    call    updateForwardChain                  ;; [5] Switch forward chain at a reached vertex if needed
    call    updateBackwardChain                 ;; [5] Switch backward chain at a reached vertex if needed

    ld      hl,(edgeForward)                    ;; [5] Read the forward edge X coordinate adress
    ld      (spanX0),hl                         ;; [5] Use it as the left span endpoint
    ld      hl,(edgeBackward)                   ;; [5] Read the backward edge X coordinate adress
    ld      (spanX1),hl                         ;; [5] Use it as the right span endpoint
    call    drawSpan                            ;; [5] draw the bayer 4x4 horizontal row span

    ld      a,(currentY)                        ;; [4] Load the row just drawn
    ld      b,a                                 ;; [1] Keep current Y for comparison
    ld      a,(bottomY)                         ;; [4] Load the final scanline
    cp      b                                   ;; [1] Compare current Y with bottom Y
    jp      z,polygon_exit                      ;; [3] Stop after drawing the bottom row

    ld      hl,#edgeForward                     ;; [3] Select the forward edge state
    ld      a,(forwardActive)                   ;; [4] A = Forward active state
    or      a                                   ;; [1] Check if 0
    call    nz,polygonAdvanceEdge               ;; [3/5] Advance the active forward edge if still active
    ld      hl,#edgeBackward                    ;; [3] Select the backward edge state
    ld      a,(backwardActive)                  ;; [4] A = Backward active state
    or      a                                   ;; [1] Check if 0
    call    nz,polygonAdvanceEdge               ;; [3/5] Advance the active backward edge if still active

    ld      a,(currentY)                        ;; [4] Load the row whose next line follows
    inc     a                                   ;; [1] Move to the next scanline
    ld      (currentY),a                        ;; [4] Store the next current Y
    call    cpct_incScreenLine_asm              ;; [5] Increment screen row
    jp      row_loop                            ;; [3] Process the next polygon row

polygon_exit:
    pop    iy                                   ;; [5] Restore IY
    pop    ix                                   ;; [5] Restore IX
    ret                                         ;; [3] Exit

;; Find the top and bottom rows and the horizontal extent of the top row. HL = Adress of point list
findVerticalBounds:
    ;; Initialize both bounds and the top-row span from vertex zero.
    ld      e,(hl)                              ;; [2] E = LSB X 
    inc     hl                                  ;; [2] Advance to X high byte
    ld      d,(hl)                              ;; [2] DE = X 
    ld      (topMinX),de                        ;; [6] Initialize top-row minimum X
    ld      (topMaxX),de                        ;; [6] Initialize top-row maximum X
    inc     hl                                  ;; [2] Advance to first vertex Y
    ld      a,(hl)                              ;; [2] A = Y
    ld      (topY),a                            ;; [4] Initialize the top bound
    ld      (bottomY),a                         ;; [4] Initialize the bottom bound
    xor     a                                   ;; [1] A = 0
    ld      (topIndex),a                        ;; [4] Initialize the top vertex index
    ld      a,#1                                ;; [2] Begin scanning at vertex one
    ld      (elemIndex),a                       ;; [4] Store the first remaining index

find_bounds_loop:
    ;; Stop once every vertex has been inspected. A = elemIndex
    ld      b,a                                 ;; [1] Preserve it for getPoint
    ld      a,(nbInput)                         ;; [4] Load the vertex count
    cp      b                                   ;; [1] Compare count with current index
    ret     z                                   ;; [2/4] Finish when all vertices are inspected

    ld      a,b                                 ;; [1] A = vertex index
    call    getPoint                            ;; [5] HL = vertex address
    ;; Extract this vertex's signed X and Y coordinates.
    ld      e,(hl)                              ;; [2] E = LSB X
    inc     hl                                  ;; [2] Advance to X MSB
    ld      d,(hl)                              ;; [2] DE = X
    ld      (currentX),de                       ;; [6] Preserve this vertex X
    inc     hl                                  ;; [2] Advance to Y LSB
    ld      a,(hl)                              ;; [2] A = Y
    ld      (scanY),a                           ;; [4] Preserve Y for bottom check

    ld      b,a                                 ;; [1] Keep current Y in B
    ld      a,(topY)                            ;; [4] Load the current top Y
    cp      b                                   ;; [1] Compare top Y with current Y
    ;; A new lower Y belongs below top; skip top handling for an existing row.
    jr      c,find_bounds_check_bottom          ;; [2/3] Current Y is below the top
    ;; A matching Y extends the horizontal top-row interval.
    jr      z,find_bounds_not_new_top           ;; [2/3] Current Y equals the top
    ;; This vertex is above every previous vertex, so replace all top values.
    ld      a,b                                 ;; [1] A = new top Y
    ld      (topY),a                            ;; [4] Store it
    ld      a,(elemIndex)                       ;; [4] A = new top vertex index
    ld      (topIndex),a                        ;; [4] Store it
    ld      hl,(currentX)                       ;; [5] HL = new X
    ld      (topMinX),hl                        ;; [5] Reset top-row minimum X
    ld      (topMaxX),hl                        ;; [5] Reset top-row maximum X
    jr      find_bounds_check_bottom            ;; [3] Continue with bottom-Y check

find_bounds_not_new_top:
    ;; Compare the current X against the top-row minimum.
    ld      hl,(topMinX)                        ;; [5] HL = current top-row minimum X
    ld      de,(currentX)                       ;; [6] Load current X
    call    cpct_compareSigned16_asm            ;; [5] Compare the signed X values
    jr      c,find_bounds_check_top_max         ;; [2/3] Current X is not lower
    jr      z,find_bounds_check_top_max         ;; [2/3] Current X equals the minimum
    ld      (topMinX),de                        ;; [6] Replace top-row minimum X

find_bounds_check_top_max:
    ;; Compare the current X against the top-row maximum.
    ld      hl,(topMaxX)                        ;; [5] HL = top-row maximum X - DE = current X
    call    cpct_compareSigned16_asm            ;; [5] Compare the signed X values
    jr      nc,find_bounds_check_bottom         ;; [2/3] Current X is not higher
    ld      (topMaxX),de                        ;; [6] Replace top-row maximum X

find_bounds_check_bottom:
    ;; Update the bottom Y only when this vertex is lower.
    ld      a,(scanY)                           ;; [4] Reload current Y
    ld      b,a                                 ;; [1] Preserve current Y
    ld      a,(bottomY)                         ;; [4] Load current bottom Y
    cp      b                                   ;; [1] Compare bottom Y with current Y
    jr      nc,find_bounds_next                 ;; [2/3] Current Y is not below bottom
    ld      a,b                                 ;; [1] Select the new bottom Y
    ld      (bottomY),a                         ;; [4] Raise the bottom bound

find_bounds_next:
    ;; Continue scanning with the next vertex index.
    ld      a,(elemIndex)                       ;; [4] Load current vertex index
    inc     a                                   ;; [1] Advance to the next vertex
    ld      (elemIndex),a                       ;; [4] Store the next vertex index
    jp      find_bounds_loop                    ;; [3] Inspect the next vertex

;; Initialize each contour chain by skipping the horizontal top edge.
setupForwardChain:
    ;; Start from the top vertex and seek clockwise to a non-horizontal edge
    ld      a,(topIndex)                        ;; [4] Load the top vertex index
    ld      (forwardVertex),a                   ;; [4] Initialize forward chain position
setup_forward_seek:                             ; A = forwardVertex even when looping
    call    nextForwardIndex                    ;; [5] Get next clockwise vertex
    ld      (candidateIndex),a                  ;; [4] Preserve the candidate index
    call    getPoint                            ;; [5] Resolve candidate vertex address
    inc     hl                                  ;; [2] Advance to candidate X high byte
    inc     hl                                  ;; [2] Advance to candidate Y low byte
    ld      b,(hl)                              ;; [2] B = candidate Y
    ld      a,(topY)                            ;; [4] Load top Y
    cp      b                                   ;; [1] Compare candidate Y with top Y
    jr      nz,setup_forward_store              ;; [2/3] This candidate is not the top row
    ld      a,(candidateIndex)                  ;; [4] Load horizontal-edge candidate
    ld      (forwardVertex),a                   ;; [4] Move forward chain past it
    jr      setup_forward_seek                  ;; [3] Seek the next candidate
setup_forward_store:
    ;; The first candidate that leaves the top row defines the initial edge.
    ld      a,(forwardVertex)                   ;; [4] Load forward edge start index
    ld      (chainStart),a                      ;; [4] Set shared edge start
    ld      a,(candidateIndex)                  ;; [4] Load forward edge end index
    ld      (chainEnd),a                        ;; [4] Set shared edge end
    ld      (forwardVertex),a                   ;; [4] Advance forward chain position
    ld      hl,#edgeForward                     ;; [3] Select forward edge state
    ld      (setupState),hl                     ;; [5] Pass state pointer to setup
    ld      hl,#forwardEndY                     ;; [3] Select forward end-Y field
    ld      (setupEndY),hl                      ;; [5] Pass end-Y pointer to setup
    call    polygonSetupEdge                    ;; [5] Initialize forward edge geometry
    ld      a,#1                                ;; [2] Select active edge state
    ld      (forwardActive),a                   ;; [4] Mark forward edge active
    ret                                         ;; [3] Return to the main routine

setupBackwardChain:
    ;; Start from the top vertex and seek counter-clockwise to an edge
    ld      a,(topIndex)                        ;; [4] Load the top vertex index
    ld      (backwardVertex),a                  ;; [4] Initialize backward chain position
setup_backward_seek:
    call    nextBackwardIndex                   ;; [5] Get next counter-clockwise vertex
    ld      (candidateIndex),a                  ;; [4] Preserve candidate index
    call    getPoint                            ;; [5] Resolve candidate vertex address
    inc     hl                                  ;; [2] Advance to candidate X high byte
    inc     hl                                  ;; [2] Advance to candidate Y low byte
    ld      b,(hl)                              ;; [2] B =  candidate Y
    ld      a,(topY)                            ;; [4] Load top Y
    cp      b                                   ;; [1] Compare candidate Y with top Y
    jr      nz,setup_backward_store             ;; [2/3] This candidate is not the top row
    ld      a,(candidateIndex)                  ;; [4] Load horizontal-edge candidate
    ld      (backwardVertex),a                  ;; [4] Move backward chain past it
    jr      setup_backward_seek                 ;; [3] Seek the next candidate

setup_backward_store:
    ;; The first candidate that leaves the top row defines the initial edge.
    ld      a,(backwardVertex)                  ;; [4] Load backward edge start index
    ld      (chainStart),a                      ;; [4] Set shared edge start
    ld      a,(candidateIndex)                  ;; [4] Load backward edge end index
    ld      (chainEnd),a                        ;; [4] Set shared edge end
    ld      (backwardVertex),a                  ;; [4] Advance backward chain position
    ld      hl,#edgeBackward                    ;; [3] Select backward edge state
    ld      (setupState),hl                     ;; [5] Pass state pointer to setup
    ld      hl,#backwardEndY                    ;; [3] Select backward end-Y field
    ld      (setupEndY),hl                      ;; [5] Pass end-Y pointer to setup
    call    polygonSetupEdge                    ;; [5] Initialize backward edge geometry
    ld      a,#1                                ;; [2] Select active edge state
    ld      (backwardActive),a                  ;; [4] Mark backward edge active
    ret                                         ;; [3] Return to the main routine


;; Switch to the next non-horizontal edge when this chain reaches a vertex.
updateForwardChain:
    ;; No action is needed if this chain already ended.
    ld      a,(forwardActive)                   ;; [4] Load forward active state
    or      a                                   ;; [1] Test whether it is zero
    ret     z                                   ;; [2/4] Return if the chain is inactive
    ld      a,(forwardEndY)                     ;; [4] Load forward edge end Y
    ld      b,a                                 ;; [1] Preserve end Y
    ld      a,(currentY)                        ;; [4] Load current scanline
    cp      b                                   ;; [1] Compare current Y with edge end Y
    ;; Keep the existing edge until the current row reaches its end Y.
    ret     nz                                  ;; [2/4] Keep the edge until current Y reaches end Y

update_forward_seek:
    ld      a,(forwardVertex)                   ;; [4] Load reached forward vertex
    call    nextForwardIndex                    ;; [5] Get next clockwise candidate
    ld      (candidateIndex),a                  ;; [4] Preserve candidate index
    call    getPoint                            ;; [5] Resolve candidate vertex address
    inc     hl                                  ;; [2] Advance to candidate X high byte
    inc     hl                                  ;; [2] Advance to candidate Y low byte
    ld      b,(hl)                              ;; [2] B = candidate Y
    ld      a,(currentY)                        ;; [4] Load current Y
    cp      b                                   ;; [1] Compare current Y with candidate Y
    ;; Cross a horizontal segment at the vertex by updating its X coordinate.
    jr      z,update_forward_horizontal         ;; [2/3] Candidate is on this horizontal segment
    ;; Candidate Y is below the current row, so it starts the next edge.
    jr      c,update_forward_next_edge          ;; [2/3] Candidate starts the next forward edge

    ;; Candidate Y is beyond bottom Y, therefore this chain becomes inactive
    xor     a                                   ;; [1] Select inactive chain state
    ld      (forwardActive),a                   ;; [4] Mark forward chain inactive
    ret                                         ;; [3] Finish forward-chain update

update_forward_horizontal:
    ;; Set this vertex as the new chain position
    ld      a,(candidateIndex)                  ;; [4] Load horizontal candidate index
    ld      (forwardVertex),a                   ;; [4] Move forward vertex past it
    call    getPoint                            ;; [5] Resolve candidate vertex address
    ld      e,(hl)                              ;; [2] E = LSB X
    inc     hl                                  ;; [2] Advance to X high byte
    ld      d,(hl)                              ;; [2] DE = X
    ld      (edgeForward),de                    ;; [6] Set current forward edge X
    ;; Continue seeking until a non-horizontal edge is found
    jr      update_forward_seek                 ;; [3] Continue searching for a non-horizontal edge

update_forward_next_edge:
    ;; Initialize the forward edge from the reached vertex to the candidate
    ld      a,(forwardVertex)                   ;; [4] Load reached forward vertex
    ld      (chainStart),a                      ;; [4] Set shared edge start
    ld      a,(candidateIndex)                  ;; [4] Load next forward vertex
    ld      (chainEnd),a                        ;; [4] Set shared edge end
    ld      (forwardVertex),a                   ;; [4] Advance forward chain position
    ld      hl,#edgeForward                     ;; [3] Select forward edge state
    ld      (setupState),hl                     ;; [5] Pass state pointer to setup
    ld      hl,#forwardEndY                     ;; [3] Select forward end-Y field
    ld      (setupEndY),hl                      ;; [5] Pass end-Y pointer to setup
    jp      polygonSetupEdge                    ;; [3] Initialize the next forward edge

updateBackwardChain:
    ;; No action is needed if this chain already ended
    ld      a,(backwardActive)                  ;; [4] Load backward active state
    or      a                                   ;; [1] Test whether it is zero
    ret     z                                   ;; [2/4] Return if the chain is inactive
    ld      a,(backwardEndY)                    ;; [4] Load backward edge end Y
    ld      b,a                                 ;; [1] Preserve end Y
    ld      a,(currentY)                        ;; [4] Load current scanline
    cp      b                                   ;; [1] Compare current Y with edge end Y
    ;; Keep the existing edge until the current row reaches its end Y
    ret     nz                                  ;; [2/4] Keep edge until current Y reaches end Y

update_backward_seek:
    ld      a,(backwardVertex)                  ;; [4] Load reached backward vertex
    call    nextBackwardIndex                   ;; [5] Get next counter-clockwise candidate
    ld      (candidateIndex),a                  ;; [4] Preserve candidate index
    call    getPoint                            ;; [5] Resolve candidate vertex address
    inc     hl                                  ;; [2] Advance to candidate X high byte
    inc     hl                                  ;; [2] Advance to candidate Y low byte
    ld      b,(hl)                              ;; [2] B = candidate Y
    ld      a,(currentY)                        ;; [4] Load current Y
    cp      b                                   ;; [1] Compare current Y with candidate Y
    ;; Cross a horizontal segment at the vertex by updating its X coordinate
    jr      z,update_backward_horizontal        ;; [2/3] Candidate is on this horizontal segment
    ;; Candidate Y is below the current row, so it starts the next edge
    jr      c,update_backward_next_edge         ;; [2/3] Candidate starts the next backward edge

    ;; Candidate Y is beyond bottom Y, therefore this chain becomes inactive
    xor     a                                   ;; [1] Select inactive chain state
    ld      (backwardActive),a                  ;; [4] Mark backward chain inactive
    ret                                         ;; [3] Finish backward-chain update

update_backward_horizontal:
    ;; Set this vertex as the new chain position.
    ld      a,(candidateIndex)                  ;; [4] Load horizontal candidate index
    ld      (backwardVertex),a                  ;; [4] Move backward vertex past it
    call    getPoint                            ;; [5] Resolve candidate vertex address
    ld      e,(hl)                              ;; [2] E = LSB X
    inc     hl                                  ;; [2] Advance to X high byte
    ld      d,(hl)                              ;; [2] DE = X
    ld      (edgeBackward),de                   ;; [6] Set current backward edge X
    ;; Continue seeking until a non-horizontal edge is found
    jr      update_backward_seek                ;; [3] Continue searching for a non-horizontal edge

update_backward_next_edge:
    ;; Initialize the backward edge from the reached vertex to the candidate
    ld      a,(backwardVertex)                  ;; [4] Load reached backward vertex
    ld      (chainStart),a                      ;; [4] Set shared edge start
    ld      a,(candidateIndex)                  ;; [4] Load next backward vertex
    ld      (chainEnd),a                        ;; [4] Set shared edge end
    ld      (backwardVertex),a                  ;; [4] Advance backward chain position
    ld      hl,#edgeBackward                    ;; [3] Select backward edge state
    ld      (setupState),hl                     ;; [5] Pass state pointer to setup
    ld      hl,#backwardEndY                    ;; [3] Select backward end-Y field
    ld      (setupEndY),hl                      ;; [5] Pass end-Y pointer to setup
    jp      polygonSetupEdge                    ;; [3] Initialize the next backward edge

;; Set up a Bresenham-style X edge from chainStart to chainEnd.
polygonSetupEdge:
    ;; Select whether this state belongs to the forward or backward contour
    ld      hl,(setupState)                     ;; [5] Load selected edge-state pointer
    ld      (edgeOut),hl                        ;; [5] Preserve it for setup writes

    ;; Read the start vertex X/Y pair
    ld      a,(chainStart)                      ;; [4] Load edge start vertex index
    call    getPoint                            ;; [5] Resolve start vertex address
    ld      e,(hl)                              ;; [2] E = LSB X
    inc     hl                                  ;; [2] Advance to start X high byte
    ld      d,(hl)                              ;; [2] DE = X
    ld      (currentX),de                       ;; [6] Initialize edge current X
    inc     hl                                  ;; [2] Advance to start Y low byte
    ld      a,(hl)                              ;; [2] Load start Y
    ld      (startY),a                          ;; [4] Store start Y

    ;; Read the end vertex X/Y pair
    ld      a,(chainEnd)                        ;; [4] Load edge end vertex index
    call    getPoint                            ;; [5] Resolve end vertex address
    ld      e,(hl)                              ;; [2] E = LSB X
    inc     hl                                  ;; [2] Advance to end X high byte
    ld      d,(hl)                              ;; [2] DE = X
    ld      (endX),de                           ;; [6] Store end X
    inc     hl                                  ;; [2] Advance to end Y low byte - Reset CF
    ld      a,(hl)                              ;; [2] Load end Y
    ld      (endY),a                            ;; [4] Store end Y

    ;; Calculate signed endX - startX to determine absolute delta and direction
    ld      hl,(endX)                           ;; [5] Load end X
    ld      de,(currentX)                       ;; [6] Load start X
    sbc     hl,de                               ;; [4] Calculate endX minus startX (CF= 0 due to previous inc hl)
    ld      a,h                                 ;; [1] Inspect the signed result high byte
    and     #0x80                               ;; [2] Test the sign bit of MSB
    jr      z,setup_positive_x                  ;; [2/3] Edge moves right or is vertical
    ld      a,#0x01                             ;; [2] Select leftward X step flag
    ld      (step),a                            ;; [4] Store signed step -1
    xor     a                                   ;; [1] Clear A for 16-bit negation
    sub     l                                   ;; [1] Negate low byte
    ld      l,a                                 ;; [1] Store negated low byte
    ld      a,#0                                ;; [2] Prepare high-byte negation
    sbc     a,h                                 ;; [1] Negate high byte with carry
    ld      h,a                                 ;; [1] HL = absolute X 
    jr      setup_store_dx                      ;; [3] Store the absolute X delta
setup_positive_x:
    ;; Positive or zero X delta moves the edge to the right
    xor     a                                   ;; [1] A = 0 = rightward X step
    ld      (step),a                            ;; [4] Store signed step +1
setup_store_dx:
    ld      (deltaX),hl                         ;; [5] Store absolute X delta

    ;; Calculate positive Y distance as a byte-sized value
    ld      a,(startY)                          ;; [4] Load edge start Y
    ld      b,a                                 ;; [1] Preserve start Y
    ld      a,(endY)                            ;; [4] Load edge end Y
    sub     b                                   ;; [1] Calculate endY minus startY
    ld      (deltaY),a                          ;; [4] Store the Y delta low byte

    ;; Reset the error accumulator and write the complete edge state
    xor     a                                   ;; [1] Select zero error
    ld      (geoError),a                        ;; [4] Reset Bresenham error low byte
    ld      hl,(edgeOut)                        ;; [5] Point to edge state offset zero
    ld      de,(currentX)                       ;; [6] Load initial current X
    ld      (hl),e                              ;; [2] Store current X low byte
    inc     hl                                  ;; [2] Advance to current X high byte
    ld      (hl),d                              ;; [2] Store current X high byte
    inc     hl                                  ;; [2] Advance to absolute X delta
    ld      de,(deltaX)                         ;; [6] Load absolute X delta
    ld      (hl),e                              ;; [2] Store delta X low byte
    inc     hl                                  ;; [2] Advance to delta X high byte
    ld      (hl),d                              ;; [2] Store delta X high byte
    inc     hl                                  ;; [2] Advance to Y delta
    ld      a,(deltaY)                          ;; [4] Load byte-sized Y delta
    ld      (hl),a                              ;; [2] Store delta Y low byte
    inc     hl                                  ;; [2] Advance to signed X step
    ld      a,(step)                            ;; [4] Load signed X step
    ld      (hl),a                              ;; [2] Store X step
    inc     hl                                  ;; [2] Advance to error low byte
    ld      a,(geoError)                        ;; [4] Load reset error
    ld      (hl),a                              ;; [2] Store error low byte
    ld      hl,(setupEndY)                      ;; [5] Point to chain end-Y field
    ld      a,(endY)                            ;; [4] Load edge end Y
    ;; Record the endpoint Y so chain update can detect edge completion
    ld      (hl),a                              ;; [2] Store edge end Y
    ret                                         ;; [3] Return with the edge fully initialized

;; A = point index; returns HL = pointer to its (x,y) words.
getPoint:
    ;; Four bytes per vertex: two bytes of X followed by two bytes of Y
    ld      l,a                                 ;; [1] Place index in HL low byte
    ld      h,#0                                ;; [2] Clear HL high byte
    add     hl,hl                               ;; [3] Multiply index by 2
    add     hl,hl                               ;; [3] Multiply again for a 4-byte vertex
    ld      de,(inputPtr)                       ;; [6] Load input-list base address
    add     hl,de                               ;; [3] Resolve absolute vertex address
    ret                                         ;; [3] Return HL at vertex X

;; A = index; returns the next/previous wrapped vertex index.
nextForwardIndex:
    ;; Add one and wrap to vertex zero after the final vertex
    inc     a                                   ;; [1] Increment clockwise vertex index
    ld      b,a                                 ;; [1] Preserve incremented index
    ld      a,(nbInput)                         ;; [4] Load the vertex count
    cp      b                                   ;; [1] Test whether index wrapped
    ld      a,b                                 ;; [1] Restore incremented index
    ret     nz                                  ;; [2/4] Return if it is still in range
    xor     a                                   ;; [1] Select wrapped index zero
    ret                                         ;; [3] Return wrapped vertex index

nextBackwardIndex:
    ;; Zero wraps to the final vertex; every other index decrements
    or      a                                   ;; [1] Test whether index is zero
    jr      z,next_backward_wrap                ;; [2/3] Wrap to the final vertex
    dec     a                                   ;; [1] Decrement counter-clockwise index
    ret                                         ;; [3] Return the previous vertex
next_backward_wrap:
    ld      a,(nbInput)                         ;; [4] Load the vertex count
    dec     a                                   ;; [1] Calculate final vertex index
    ret                                         ;; [3] Return the wrapped index

;; Advance the current edge by one scanline.
polygonAdvanceEdge:
    ;; Save the edge-state pointer and reload its absolute distances
    ld      (edgeOut),hl                        ;; [5] Preserve edge-state pointer
    inc     hl                                  ;; [2] Advance past current X low byte
    inc     hl                                  ;; [2] Advance past current X high byte
    ld      c,(hl)                              ;; [2] C = delta X LSB
    inc     hl                                  ;; [2] Advance to delta X high byte
    ld      b,(hl)                              ;; [2] BC = Delta X
    ld      (deltaX),bc                         ;; [6] Set absolute X delta for computation
    inc     hl                                  ;; [2] Advance to delta Y 
    ld      a,(hl)                              ;; [2] A = delta Y
    ld      (deltaY),a                          ;; [4] Set delta Y for computation
    inc     hl                                  ;; [2] Advance to signed X step
    inc     hl                                  ;; [2] Advance to error low byte
    ld      a,(hl)                              ;; [2] A = byte-sized error
    ld      (geoError),a                        ;; [4] Set error for computation

advance_edge_loop:
    ;; threshold = deltaY - error;
    ld      a,(geoError)                        ;; [4] A = byte-sized error
    ld      b,a                                 ;; [1] B = A
    ld      a,(deltaY)                          ;; [4] A = Delta Y
    sub     b                                   ;; [1] Compute threshold = delta Y - error
    ld      e,a                                 ;; [1] E = threshold
    xor     a                                   ;; [1] A = 0 , CF = 0
    ld      d,a                                 ;; [1] DE = Threshold (16bits)
    ld      hl,(deltaX)                         ;; [5] HL = absolute X delta
    sbc     hl,de                               ;; [4] Compare remaining X and threshold
    ;; If deltaX < threshold, only the error accumulator advances.
    jr      c,advance_error_only                ;; [2/3] No X step is required for this row

    ;; The major-axis threshold is crossed: consume it and adjust X
    ld      (deltaX),hl                         ;; [5] Store reduced X delta
    ld      hl,(edgeOut)                        ;; [5] Point to current edge X
    ld      e,(hl)                              ;; [2] Load current X low byte
    inc     hl                                  ;; [2] Advance to X high byte
    ld      d,(hl)                              ;; [2] DE = X
    ;; The signed X-step field is at offset 5 in the edge state
    inc     hl                                  ;; [2] Advance past delta X low byte
    inc     hl                                  ;; [2] Advance past delta X high byte
    inc     hl                                  ;; [2] Advance past delta Y
    inc     hl                                  ;; [2] Advance to signed X step
    ld      a,(hl)                              ;; [2] Load signed X step
    or      a                                   ;; [1] Test whether step is right
    jr      z,advance_x_right                   ;; [2/3] Increment X for rightward edge
    dec     de                                  ;; [2] Decrement X for leftward edge
    jr      advance_x_store                     ;; [3] Store adjusted X
advance_x_right:
    inc     de                                  ;; [2] Increment X for rightward edge
advance_x_store:
    ;; Store the new current X and reset the error accumulator
    ld      hl,(edgeOut)                        ;; [5] Point to edge current X
    ld      (hl),e                              ;; [2] Store adjusted X low byte
    inc     hl                                  ;; [2] Advance to X high byte
    ld      (hl),d                              ;; [2] Store adjusted X high byte
    xor     a                                   ;; [1] Select reset error
    ld      (geoError),a                        ;; [4] Reset Bresenham error low byte
    ;; Continue until this edge's one-row Bresenham decision is resolved
    jp      advance_edge_loop                   ;; [3] Continue same-row edge advancement

advance_error_only:
    ;; The no-step branch guarantees deltaX + error is less than deltaY.
    ld      a,(geoError)                        ;; [4] Load current byte-sized error
    ld      b,a                                 ;; [1] Store in B
    ld      a,(deltaX)                          ;; [4] Load byte-sized remainder
    add     a,b                                 ;; [1] Accumulate the error for this row
    ld      (geoError),a                        ;; [4] Store updated error low byte
    ld      hl,(edgeOut)                        ;; [5] Point to edge state
    ld      de,#6                               ;; [3] Select error-offset displacement
    add     hl,de                               ;; [3] Point to edge error field
    ;; Store the updated error accumulator in the edge state
    ld      (hl),a                              ;; [2] Store error low byte
    ret                                         ;; [3] Finish edge advancement for this row

drawSpan:
    ;; Pass the unordered horizontal endpoints to the Bayer line renderer
    ld      hl,(spanX0)                         ;; [5] Load left/right span endpoint X0
    ld      de,(spanX1)                         ;; [6] Load the opposite span endpoint X1
    ld      a,(currentY)                        ;; [4] Load current Bayer Y
    ld      bc,(bayer_screenY)                  ;; [6] Load current screen-row base
    call    cpct_bayerDrawHLineM1_asm           ;; [5] Draw this polygon scanline
    ret                                         ;; [3] Return to the row loop

.area _DATA
scanY:            .ds 1                         ;; (1) Y coordinate of the vertex being scanned
topIndex:         .ds 1                         ;; (1) Index of the topmost vertex
topMinX:          .ds 2                         ;; (2) Minimum X among vertices on the top scanline
topMaxX:          .ds 2                         ;; (2) Maximum X among vertices on the top scanline
spanX0:           .ds 2                         ;; (2) Left X endpoint of the span being drawn
spanX1:           .ds 2                         ;; (2) Right X endpoint of the span being drawn
forwardVertex:    .ds 1                         ;; (1) Current vertex index on the forward chain
backwardVertex:   .ds 1                         ;; (1) Current vertex index on the backward chain
candidateIndex:   .ds 1                         ;; (1) Candidate vertex index while advancing a chain
chainStart:       .ds 1                         ;; (1) First vertex index to consider on a chain
chainEnd:         .ds 1                         ;; (1) Last vertex index to consider on a chain
forwardActive:    .ds 1                         ;; (1) Nonzero while the forward edge is active
backwardActive:   .ds 1                         ;; (1) Nonzero while the backward edge is active
forwardEndY:      .ds 1                         ;; (1) End scanline of the forward edge
backwardEndY:     .ds 1                         ;; (1) End scanline of the backward edge
setupState:       .ds 2                         ;; (2) Pointer to the edge record currently being set up
setupEndY:        .ds 2                         ;; (2) End Y coordinate for the edge being set up
edgeForward:                                    ;; Forward-edge state
                  .ds 2                         ;; (2) Current X Coordinate (i16)
                  .ds 2                         ;; (2) Absolute X distance  (i16)
                  .ds 1                         ;; (1) Y Distance            (u8)
                  .ds 1                         ;; (1) X Step flag (0:Right 1:Left))
                  .ds 1                         ;; (1) Error accumulator     (u8)
edgeBackward:     .ds 7                         ;; (7) Backward-edge state using same layout
edgeOut:          .ds 2                         ;; (2) Pointer to the edge record being written (forward or backward)

bottomY:      .ds 1                             ;; (1) Lower vertical coordinate bound
topY:         .ds 1                             ;; (1) Upper vertical coordinate bound
currentX:     .ds 2                             ;; (2) Current horizontal coordinate
currentY:     .ds 2                             ;; (2) Current vertical coordinate
deltaX:       .ds 2                             ;; (2) Horizontal coordinate difference
deltaY:       .ds 2                             ;; (2) Vertical coordinate difference
endX:         .ds 2                             ;; (2) Ending horizontal coordinate
startY:       .ds 1                             ;; (1) Starting vertical coordinate
endY:         .ds 1                             ;; (1) Ending vertical coordinate
elemIndex:        .ds 1                         ;; (1) Index of the current element
step:         .ds 1                             ;; (1) Increment or direction used to advance
geoError:        .ds 2                          ;; (2) Accumulated intermediate error value
inputPtr:     .ds 2                             ;; (2) Pointer to input data
outPtr:    .ds 2                                ;; (2) A current Adress
nbInput:      .ds 1                             ;; (1) Number of input elements
