; Shared interfaces for the five 32-bit stdcall modules.
CreateConsoleScreenBuffer PROTO, accessFlags:DWORD, shareFlags:DWORD,
    security:DWORD, bufferType:DWORD, reserved:DWORD
SetConsoleActiveScreenBuffer PROTO, bufferHandle:DWORD
WriteConsoleOutputA PROTO, bufferHandle:DWORD, cells:PTR DWORD,
    dimensions:COORD, origin:COORD, region:PTR SMALL_RECT
GetConsoleWindow PROTO
GetWindowRect PROTO, hwnd:DWORD, rectangle:PTR DWORD
WaitForSingleObject PROTO, objectHandle:DWORD, timeoutMs:DWORD
GetTickCount PROTO

MIN_COLS EQU 56
MIN_ROWS EQU 18
FRAME_MS   EQU 70
WATER_TOP  EQU 2
PELLET_MAX EQU 12
SINK_TICKS EQU 6
ROD_READY  EQU 0
LINE_OUT   EQU 1
FISH_BITES EQU 2
REELING    EQU 3
TUGGING EQU 4
FishState STRUCT
    posX       DWORD ?
    laneY      DWORD ?
    stepX      SDWORD ?
    movePeriod DWORD ?
    countdown  DWORD ?
    spanX      DWORD ?
    tint       DWORD ?
    leftArt    DWORD ?
    rightArt   DWORD ?
    mouthRow   DWORD ?        ; mouth's row relative to the sprite's top
    artHeight  DWORD ?
    swimY      DWORD ?        ; actual top row, shared by drawing and collisions
    awayTicks  DWORD 0        ; time until a landed fish is replaced

    ; Per-fish growth (stage 0=original, 1=medium, 2=large).
    growthMeals DWORD 0       ; number of pellets eaten by this fish
    growthStage DWORD 0

    ; Original appearance is remembered on the first meal for respawn.
    baseSpanX   DWORD 0
    baseHeight  DWORD 0
    baseMouth   DWORD 0
    baseLeft    DWORD 0
    baseRight   DWORD 0
FishState ENDS

Pellet STRUCT
    colX   DWORD ?
    waterY DWORD 0            ; zero marks a free slot
    fallIn DWORD ?
Pellet ENDS

; Owners define storage once. Other objects import the same symbol.
EXTERNDEF tick:DWORD, paused:BYTE, consoleIn:DWORD, tankOut:DWORD
EXTERNDEF viewW:DWORD, viewH:DWORD, viewLeft:DWORD, viewTop:DWORD
EXTERNDEF rightEdge:DWORD, floorY:DWORD, hookLimit:DWORD, playable:DWORD
EXTERNDEF surgeX:SDWORD, surgeY:SDWORD, swellTicks:DWORD, waveTilt:SDWORD, clearOverflow:DWORD
EXTERNDEF frame:DWORD
EXTERNDEF rodX:DWORD, hookY:DWORD, rodState:DWORD, hooked:DWORD
EXTERNDEF rodNotice:DWORD, fedCount:DWORD, catchCount:DWORD
; School array is owned by fish_ai.asm, used to identify a caught fish.
EXTERNDEF school:FishState

Stamp PROTO, art:PTR BYTE, col:DWORD, rowNum:DWORD, ink:DWORD
DrawCount PROTO, amount:DWORD, col:DWORD
DrawTank PROTO
DrawBubbles PROTO
Render PROTO
FreeFrame PROTO
DrawFood PROTO
DrawFish PROTO
DropFood PROTO, column:DWORD
AdvanceFood PROTO
AdvanceFish PROTO
StepToward PROTO
TargetDistance PROTO, fish:PTR FishState, aimX:DWORD, aimY:DWORD
FindFood PROTO, fish:PTR FishState
SwimTo PROTO, fish:PTR FishState, aimX:DWORD, aimY:DWORD, attached:DWORD
ApplyWaterMotion PROTO
; Used when restoring growth artwork from the save file.
GrowFish PROTO, fish:PTR FishState
; Collection source is included in fishing.asm (no build.bat changes needed).
AddToCollection PROTO, fish:PTR FishState
ToggleCollection PROTO
DrawCollection PROTO
; Save/load is included into the fishing object (not a sixth build module).
SaveGame PROTO
LoadGame PROTO
DrawTackle PROTO
UseRod PROTO
AdvanceRod PROTO
OnBite PROTO, fish:PTR FishState
EscapeFish PROTO
HandleMouse PROTO
PollKeys PROTO
SyncViewport PROTO
UpdateWindow PROTO
SampleWindowMotion PROTO
