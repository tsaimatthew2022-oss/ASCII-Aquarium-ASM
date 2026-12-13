INCLUDE Irvine32.inc
INCLUDE aquarium.inc

.data
readyText  BYTE "Aim + click to cast | RMB feed",0,0
castText   BYTE "Line out | Click/R to reel",0,0
biteText   BYTE "BITE! Click/R to pull",0,0
pullText   BYTE "PULL! Click/R once",0,0
holdText   BYTE "Good pull! Wait for next PULL",0,0
slackText  BYTE "SLACK - wait or tap to queue",0,0
queuedText BYTE "Pull queued for next PULL",0,0
reelText   BYTE "Reeling in...",0,0
landedText BYTE "Fish landed! | Click/R to cast",0,0
emptyText  BYTE "Empty hook | Click/R to cast",0,0
escapeText BYTE "Fish escaped | Click/R to cast",0,0
rodArt     BYTE "  _v",0," /",0,"@",0,0
tugMeter   BYTE "[---]",0,0
rodX DWORD 36
hookY DWORD 1
rodState DWORD ROD_READY
rodNotice DWORD OFFSET readyText
hooked DWORD 0
catchCount DWORD 0
.data?
keyRecord INPUT_RECORD <>
eventCount DWORD ?
ioCount DWORD ?
heldKeys BYTE 256 DUP(?)
mouseButtons DWORD ?
fightAge DWORD ?
pullCount DWORD ?
pullQueued DWORD ?
pulled DWORD ?

.code
DrawTackle PROC USES edi
    mov eax,rodX
    sub eax,3
    INVOKE Stamp,ADDR rodArt,eax,1,14
    cmp rodState,ROD_READY
    je tackleDone
    mov edi,rodX
    mov eax,viewW
    imul eax,WATER_TOP
    add edi,eax
    mov eax,frame
    lea edi,[eax+edi*4]
    mov edx,viewW
    shl edx,2
    mov ecx,hookY
    sub ecx,WATER_TOP
    jz drawHook
drawLine:
    mov DWORD PTR [edi],0007007Ch    ; vertical line '|'
    add edi,edx
    loop drawLine
drawHook:
    mov DWORD PTR [edi],000F004Ah    ; bright 'J' at the end of the line
    .IF rodState == TUGGING
        mov eax,floorY
        inc eax
        INVOKE Stamp,ADDR tugMeter,31,eax,11
    .ENDIF
tackleDone:
    ret
DrawTackle ENDP

OnBite PROC, fish:PTR FishState
    mov eax,fish
    mov hooked,eax
    mov rodState,FISH_BITES
    mov rodNotice,OFFSET biteText
    mov fightAge,0
    INVOKE SwimTo,fish,rodX,hookY,1
    ret
OnBite ENDP

EscapeFish PROC
    mov hooked,0
    mov rodState,ROD_READY
    mov rodNotice,OFFSET escapeText
    mov hookY,1
    ret
EscapeFish ENDP

; Apply one pull in the current window. The third starts automatic retrieval.
PullFish PROC
    mov pulled,1
    mov eax,pullCount
    mov BYTE PTR tugMeter[eax+1],'#'
    inc pullCount
    .IF pullCount == 3
        mov rodState,REELING
        mov rodNotice,OFFSET reelText
    .ELSE
        .IF hookY > WATER_TOP
            dec hookY
            INVOKE SwimTo,hooked,rodX,hookY,1
        .ENDIF
        mov rodNotice,OFFSET holdText
    .ENDIF
    ret
PullFish ENDP

UseRod PROC
    .IF rodState == ROD_READY
        mov rodState,LINE_OUT
        mov hookY,WATER_TOP
        mov rodNotice,OFFSET castText
    .ELSEIF rodState == FISH_BITES
        mov rodState,TUGGING
        mov fightAge,0
        mov pullCount,0
        mov pullQueued,0
        mov WORD PTR tugMeter[1],2D2Dh
        mov BYTE PTR tugMeter[3],'-'
        call PullFish
    .ELSEIF rodState == TUGGING
        test fightAge,8             ; second half of each cycle is slack
        .IF !ZERO?
            mov pullQueued,1
            mov rodNotice,OFFSET queuedText
        .ELSEIF pulled == 0
            call PullFish
        .ENDIF
    .ELSEIF rodState == LINE_OUT
        mov rodState,REELING
        mov rodNotice,OFFSET reelText
    .ENDIF
    ret
UseRod ENDP

AdvanceRod PROC USES esi
    .IF rodState == FISH_BITES || rodState == TUGGING
        inc fightAge
        .IF fightAge >= 128
            jmp fishEscapes
        .ENDIF
        .IF rodState == TUGGING
            mov eax,fightAge
            and eax,15
            .IF eax == 0
                mov pulled,0
                mov rodNotice,OFFSET pullText
                .IF pullQueued != 0
                    mov pullQueued,0
                    call PullFish
                    ret
                .ENDIF
            .ELSEIF eax == 8
                mov rodNotice,OFFSET slackText
                mov eax,hookLimit
                .IF pulled == 0 && hookY < eax
                    inc hookY
                    INVOKE SwimTo,hooked,rodX,hookY,1
                .ENDIF
            .ENDIF
        .ENDIF
    .ENDIF
    test tick,1
    jnz rodDone
    .IF rodState == LINE_OUT
        mov eax,hookLimit
        .IF hookY < eax
            inc hookY
        .ENDIF
    .ELSEIF rodState == REELING
        dec hookY
        mov esi,hooked
        .IF hookY < WATER_TOP
            mov rodState,ROD_READY
            mov rodNotice,OFFSET emptyText
            .IF esi != 0
                inc catchCount
                INVOKE AddToCollection,esi
                mov [esi].FishState.awayTicks,112
                mov hooked,0
                mov rodNotice,OFFSET landedText
            .ENDIF
        .ELSEIF esi != 0
            INVOKE SwimTo,esi,rodX,hookY,1
        .ENDIF
    .ENDIF
rodDone:
    ret
fishEscapes:
    call EscapeFish
    ret
AdvanceRod ENDP

; Mouse coordinates are relative to the console buffer, including scroll offsets.
HandleMouse PROC USES ebx edi
    mov ebx,keyRecord.Event.dwButtonState
    and ebx,3
    mov eax,mouseButtons
    mov mouseButtons,ebx
    not eax
    and ebx,eax                    ; newly pressed buttons only
    .IF paused != 0 || playable == 0
        ret
    .ENDIF
    movsx edi,keyRecord.Event.dwMousePosition.X
    sub edi,viewLeft
    movsx edx,keyRecord.Event.dwMousePosition.Y
    sub edx,viewTop
    mov ecx,floorY
    inc ecx                     ; the prompts are on the row below the water
    .IF edi < 1 || edi > rightEdge || edx < 1 || edx > ecx
        ret
    .ENDIF
    .IF edx == ecx
        .IF rodState != ROD_READY && (ebx & 1)
            call UseRod
        .ENDIF
        ret
    .ENDIF
    .IF rodState == ROD_READY
        mov eax,edi
        .IF eax < 4
            mov eax,4
        .ENDIF
        mov rodX,eax
    .ENDIF
    .IF ebx & 2
        INVOKE DropFood,edi
    .ENDIF
    .IF ebx & 1
        call UseRod
    .ENDIF
    ret
HandleMouse ENDP

PollKeys PROC
    INVOKE GetNumberOfConsoleInputEvents,consoleIn,ADDR eventCount
    test eax,eax
    jz inputError
nextEvent:
    cmp eventCount,0
    je noKeys
    dec eventCount
    INVOKE ReadConsoleInput,consoleIn,ADDR keyRecord,1,ADDR ioCount
    test eax,eax
    jz inputError
    .IF keyRecord.EventType == MOUSE_EVENT
        call HandleMouse
        jmp nextEvent
    .ELSEIF keyRecord.EventType == FOCUS_EVENT && keyRecord.Event.bSetFocus == 0
        mov mouseButtons,0
        push edi
        mov edi,OFFSET heldKeys
        mov ecx,64
        xor eax,eax
        cld
        rep stosd
        pop edi
        jmp nextEvent
    .ENDIF
    cmp keyRecord.EventType,KEY_EVENT
    jne nextEvent
    movzx eax,keyRecord.Event.wVirtualKeyCode
    cmp eax,255
    ja nextEvent
    cmp keyRecord.Event.bKeyDown,0
    je keyReleased
    cmp eax,25h                ; held arrows can repeat
    je aimRod
    cmp eax,27h
    je aimRod
    cmp heldKeys[eax],0
    jne nextEvent
    mov heldKeys[eax],1
    cmp eax,1Bh
    je quitKey
    cmp eax,'Q'
    je quitKey
    .IF eax == 'C'
        call ToggleCollection
    .ELSEIF eax == 'S'
        call SaveGame             ; manual save, including while paused
    .ELSEIF eax == 20h
        xor paused,1
    .ELSEIF paused == 0 && playable != 0
        .IF eax == 'F'
            INVOKE DropFood,rodX
        .ELSEIF eax == 'R'
            call UseRod
        .ENDIF
    .ENDIF
    jmp nextEvent
keyReleased:
    mov heldKeys[eax],0
    jmp nextEvent
aimRod:
    cmp playable,0
    je nextEvent
    cmp paused,0
    jne nextEvent
    cmp rodState,ROD_READY
    jne nextEvent
    movzx ecx,keyRecord.Event.wRepeatCount
    .IF eax == 25h
        sub rodX,ecx
        .IF SDWORD PTR rodX < 4
            mov rodX,4
        .ENDIF
    .ELSE
        add rodX,ecx
        mov edx,rightEdge
        .IF rodX > edx
            mov rodX,edx
        .ENDIF
    .ENDIF
    jmp nextEvent
quitKey:
    mov eax,1
    ret
noKeys:
    xor eax,eax
    ret
inputError:
    mov eax,-1
    ret
PollKeys ENDP
; The implementation is separate, but compiled inside fishing.obj.
; This avoids changing the teammates' existing build.bat.
INCLUDE collection.asm
; Persistence source is included here so build.bat still assembles five modules.
INCLUDE save_load.asm
END
