INCLUDE Irvine32.inc
INCLUDE aquarium.inc

.data
tick DWORD 0
paused BYTE 0
cursorOff CONSOLE_CURSOR_INFO <25,0>
errorMsg BYTE "ASCII Quarium needs an interactive Windows console.",13,10
ERROR_LEN EQU ($ - errorMsg)
; One auto-save approximately every 29.4 seconds of unpaused simulation.
saveIntervalTicks DWORD 0

.data?
consoleIn DWORD ?
tankOut DWORD ?
originalOut DWORD ?
originalMode DWORD ?
ioCount DWORD ?
nextTick DWORD ?
screenInfo CONSOLE_SCREEN_BUFFER_INFO <>

.code
main PROC
    INVOKE GetStdHandle,STD_INPUT_HANDLE
    mov consoleIn,eax
    INVOKE GetConsoleMode,consoleIn,ADDR originalMode
    test eax,eax
    jz failed
    INVOKE GetStdHandle,STD_OUTPUT_HANDLE
    mov originalOut,eax
    INVOKE GetConsoleScreenBufferInfo,originalOut,ADDR screenInfo
    test eax,eax
    jz failed
    INVOKE CreateConsoleScreenBuffer,GENERIC_READ OR GENERIC_WRITE,
        FILE_SHARE_READ OR FILE_SHARE_WRITE,0,1,0
    cmp eax,INVALID_HANDLE_VALUE
    je failed
    mov tankOut,eax
    ; Extended flags turn off Quick Edit so the console delivers mouse events.
    mov eax,originalMode
    and eax,NOT 40h
    or eax,80h OR ENABLE_MOUSE_INPUT OR ENABLE_WINDOW_INPUT
    INVOKE SetConsoleMode,consoleIn,eax
    test eax,eax
    jz closeFailed
    INVOKE SetConsoleMode,tankOut,0
    INVOKE SetConsoleCursorInfo,tankOut,ADDR cursorOff
    call UpdateWindow
    test eax,eax
    jz restoreMode
    ; Load fish growth, positions, catch records and counters if a valid save exists.
    ; The window is initialized before LoadGame, so positions can be clamped.
    call LoadGame
    call Render
    test eax,eax
    jz restoreMode
    INVOKE SetConsoleActiveScreenBuffer,tankOut
    test eax,eax
    jz restoreMode
    INVOKE GetTickCount
    add eax,FRAME_MS
    mov nextTick,eax
animate:
    INVOKE GetTickCount
    mov ecx,nextTick
    sub ecx,eax
    .IF SDWORD PTR ecx > 0
        push ecx
        INVOKE WaitForSingleObject,consoleIn,ecx
        pop ecx
        .IF eax != 0 && eax != 102h
            INVOKE Sleep,ecx
        .ENDIF
    .ENDIF
    call PollKeys
    cmp eax,1
    je finished
    test eax,eax
    jnz restoreFailed

    INVOKE GetTickCount
    mov ecx,eax
    sub ecx,nextTick
    .IF SDWORD PTR ecx < 0
        call SyncViewport
        test eax,eax
        jz restoreFailed
        .IF eax == 2
            call Render
            test eax,eax
            jz restoreFailed
        .ENDIF
        jmp animate
    .ENDIF

    mov edx,nextTick
    add edx,FRAME_MS
    mov ecx,eax
    sub ecx,edx
    .IF SDWORD PTR ecx >= 0
        lea edx,[eax+FRAME_MS]
    .ENDIF
    mov nextTick,edx

    call UpdateWindow
    test eax,eax
    jz restoreFailed
    .IF paused == 0 && playable != 0
        inc tick
        call AdvanceFood
        call AdvanceRod
        call AdvanceFish
        inc saveIntervalTicks
        .IF saveIntervalTicks >= 420
            mov saveIntervalTicks,0
            call SaveGame
        .ENDIF
    .ENDIF
    call Render
    test eax,eax
    jnz animate
restoreFailed:
    INVOKE SetConsoleActiveScreenBuffer,originalOut
restoreMode:
    INVOKE SetConsoleMode,consoleIn,originalMode
closeFailed:
    call FreeFrame
    INVOKE CloseHandle,tankOut
failed:
    INVOKE GetStdHandle,STD_ERROR_HANDLE
    INVOKE WriteFile,eax,ADDR errorMsg,ERROR_LEN,ADDR ioCount,0
    INVOKE ExitProcess,1
finished:
    ; Save also when the user exits with Q / Esc, including while paused.
    call SaveGame
    INVOKE SetConsoleActiveScreenBuffer,originalOut
    INVOKE SetConsoleMode,consoleIn,originalMode
    call FreeFrame
    INVOKE CloseHandle,tankOut
    INVOKE ExitProcess,0
main ENDP
END main
