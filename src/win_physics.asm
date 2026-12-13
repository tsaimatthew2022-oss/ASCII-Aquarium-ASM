INCLUDE Irvine32.inc
INCLUDE aquarium.inc

.data
viewW DWORD 0
viewH DWORD 0
viewLeft DWORD 0
viewTop DWORD 0
rightEdge DWORD 70
floorY DWORD 20
hookLimit DWORD 19
playable DWORD 0
surgeX SDWORD 0
surgeY SDWORD 0
swellTicks DWORD 0
waveTilt SDWORD 0
clearOverflow DWORD 0
lastValid DWORD 0

.data?
info CONSOLE_SCREEN_BUFFER_INFO <>
lastX SDWORD ?
lastY SDWORD ?

.code
; Screen coordinates are pixels. Counter-motion simulates water inertia.
; A non-visible pseudoconsole window has no usable desktop position.
SampleWindowMotion PROC
LOCAL rectPx[4]:SDWORD
mov surgeX,0
mov surgeY,0
INVOKE GetConsoleWindow
test eax,eax
jz noWindow
mov edx,eax
INVOKE GetWindowRect,edx,ADDR rectPx
test eax,eax
jz noWindow
mov ecx,rectPx[0]
mov edx,rectPx[4]
mov eax,lastX
sub eax,ecx
mov lastX,ecx
mov ecx,lastY
sub ecx,edx
mov lastY,edx
.IF lastValid != 0 && paused == 0 && playable != 0
.IF SDWORD PTR eax >= 12
mov surgeX,2
add waveTilt,6          ; Window moves left -> water surges right
.ELSEIF SDWORD PTR eax <= -12
mov surgeX,-2
sub waveTilt,6          ; Window moves right -> water surges left
.ENDIF
.IF SDWORD PTR ecx >= 12
mov surgeY,1
add waveTilt,4
.ELSEIF SDWORD PTR ecx <= -12
mov surgeY,-1
sub waveTilt,4
.ENDIF
; Clamp waveTilt between -12 and +12
.IF SDWORD PTR waveTilt > 12
mov waveTilt,12
.ELSEIF SDWORD PTR waveTilt < -12
mov waveTilt,-12
.ENDIF
.IF surgeX != 0 || surgeY != 0
mov swellTicks,16
.ELSEIF swellTicks != 0
dec swellTicks
.ENDIF
.ENDIF
; Damped sloshing oscillation every 2 ticks
.IF paused == 0 && waveTilt != 0
test tick,1
jnz skipSloshDecay
mov eax,waveTilt
.IF SDWORD PTR eax > 0
dec eax
neg eax                 ; Rebound to opposite side
.ELSE
inc eax
neg eax
.ENDIF
mov waveTilt,eax
skipSloshDecay:
.ENDIF
mov lastValid,1
ret
noWindow:
mov lastValid,0
ret
SampleWindowMotion ENDP

; Synchronize viewport origin and tank bounds without collapsing the GUI window.
; Returns: eax = 0 on error, 1 if unchanged, 2 if dimensions or origin changed.
SyncViewport PROC USES ebx esi
    LOCAL winRect:SMALL_RECT
    INVOKE GetConsoleScreenBufferInfo,tankOut,ADDR info
    test eax,eax
    jz syncFailed
    xor ebx,ebx
    movzx edx,info.srWindow.Left
    movzx eax,info.srWindow.Right
    sub eax,edx
    inc eax
    movzx esi,info.srWindow.Top
    movzx ecx,info.srWindow.Bottom
    sub ecx,esi
    inc ecx

    ; If conhost reflow scrolled the viewport away from (0,0), pin it back
    ; while preserving the exact width and height so mouse dragging is unharmed.
    .IF edx != 0 || esi != 0
        mov ebx,1
        .IF esi != 0
            mov clearOverflow,1
        .ENDIF
        mov winRect.Left,0
        mov winRect.Top,0
        dec eax
        mov winRect.Right,ax
        dec ecx
        mov winRect.Bottom,cx
        INVOKE SetConsoleWindowInfo,tankOut,TRUE,ADDR winRect
        INVOKE GetConsoleScreenBufferInfo,tankOut,ADDR info
        test eax,eax
        jz syncFailed
        movzx edx,info.srWindow.Left
        movzx eax,info.srWindow.Right
        sub eax,edx
        inc eax
        movzx esi,info.srWindow.Top
        movzx ecx,info.srWindow.Bottom
        sub ecx,esi
        inc ecx
    .ENDIF

    mov viewLeft,edx
    mov viewTop,esi
    .IF eax == viewW && ecx == viewH
        .IF ebx != 0
            mov eax,2
            ret
        .ENDIF
        mov eax,1
        ret
    .ENDIF

    mov clearOverflow,1
    mov lastValid,0
    mov viewW,eax
    mov viewH,ecx
    mov playable,0
    .IF eax >= MIN_COLS && ecx >= MIN_ROWS
        mov playable,1
        mov swellTicks,14           ; Trigger surface wave on window resize
        .IF SDWORD PTR waveTilt == 0
            mov waveTilt,6
        .ENDIF
        sub eax,2
        mov rightEdge,eax
        sub ecx,3
        mov floorY,ecx
        dec ecx
        mov hookLimit,ecx
        .IF rodX > eax
            mov rodX,eax
        .ENDIF
        .IF hookY > ecx
            mov hookY,ecx
        .ENDIF
        mov surgeX,0
        mov surgeY,0
        call ApplyWaterMotion
    .ENDIF
    mov eax,2
    ret
syncFailed:
    xor eax,eax
    ret
SyncViewport ENDP

UpdateWindow PROC
    call SyncViewport
    test eax,eax
    jz windowDone
    call SampleWindowMotion
    .IF playable != 0
        .IF surgeX != 0 || surgeY != 0
            call ApplyWaterMotion
        .ENDIF
    .ENDIF
    mov eax,1
windowDone:
    ret
UpdateWindow ENDP
END