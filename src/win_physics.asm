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
        .ELSEIF SDWORD PTR eax <= -12
            mov surgeX,-2
        .ENDIF
        .IF SDWORD PTR ecx >= 12
            mov surgeY,1
        .ELSEIF SDWORD PTR ecx <= -12
            mov surgeY,-1
        .ENDIF
        .IF surgeX != 0 || surgeY != 0
            mov swellTicks,12
        .ELSEIF swellTicks != 0
            dec swellTicks
        .ENDIF
    .ENDIF
    mov lastValid,1
    ret
noWindow:
    mov lastValid,0
    ret
SampleWindowMotion ENDP

UpdateWindow PROC USES ebx
    INVOKE GetConsoleScreenBufferInfo,tankOut,ADDR info
    test eax,eax
    jz windowDone
    movzx edx,info.srWindow.Left
    mov viewLeft,edx
    movzx eax,info.srWindow.Right
    sub eax,edx
    inc eax
    movzx edx,info.srWindow.Top
    mov viewTop,edx
    movzx ecx,info.srWindow.Bottom
    sub ecx,edx
    inc ecx
    xor ebx,ebx
    .IF eax != viewW || ecx != viewH
        mov ebx,1
        mov lastValid,0
        mov viewW,eax
        mov viewH,ecx
        mov playable,0
        .IF eax >= MIN_COLS && ecx >= MIN_ROWS
            mov playable,1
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
        .ENDIF
    .ENDIF
    call SampleWindowMotion
    .IF playable != 0
        .IF ebx != 0 || surgeX != 0 || surgeY != 0
            call ApplyWaterMotion
        .ENDIF
    .ENDIF
    mov eax,1
windowDone:
    ret
UpdateWindow ENDP
END
