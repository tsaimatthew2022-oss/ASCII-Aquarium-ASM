INCLUDE Irvine32.inc
INCLUDE aquarium.inc

.data
kelpA BYTE "    (",0," )   )",0,"(   (",0," ) /",0,"  Y",0,"  |",0,0
kelpB BYTE "     )",0,"(   (",0," )   )",0,"  \ /",0,"   Y",0,"   |",0,0
stone BYTE "   __",0," _/  \_",0,"/______\",0,0
crabA BYTE "\/ o o \/",0," /(_^_)\",0,0
crabB BYTE "\/ o o \/",0," \(_^_)/",0,0
wavePattern BYTE "_.-~~-._"
sandPattern BYTE ".  ,..  '  .  , "
SAND_LEN EQU ($ - sandPattern)
bubbleCols   BYTE 15,15,15, 39,39, 61,61,61
BUBBLE_COUNT EQU ($ - bubbleCols)
bubblePhases BYTE  0, 6,12,  2,11,   3, 8,15
bubbleDrift  SBYTE 0,1,1,0,0,-1,-1,0

topLine BYTE "+--[ ASCII QUARIUM ]",0,0
fedLabel BYTE "Fed",0,0
caughtLabel BYTE "Caught",0,0
controls BYTE "< > aim  F feed  R rod  SPC pause  Q/Esc quit",0,0
swellLabel BYTE "~ SWELL ~",0,0
liveLabel BYTE "* LIVE",0,0
pauseLabel BYTE "|| PAUSED",0,0
sizeNotice BYTE "Enlarge to 56x18",0,"Q / ESC  Quit",0,0
zeroCoord COORD <0,0>

.data?
frame DWORD ?
capacity DWORD ?
frameHeap DWORD ?
frameSize COORD <>
targetRect SMALL_RECT <>

.code
; Transparent, clipped sprite rendering. Strings end with an empty row.
Stamp PROC USES esi edi ebx, art:PTR BYTE, col:DWORD, rowNum:DWORD, ink:DWORD
    mov esi,art
    mov ebx,ink
    shl ebx,16
    mov edx,rowNum
stampRow:
    cmp edx,viewH
    jae stampDone
    mov edi,edx
    imul edi,viewW
    add edi,col
    shl edi,2
    add edi,frame
    mov ecx,col
stampChar:
    movzx eax,BYTE PTR [esi]
    inc esi
    test eax,eax
    jz stampNext
    .IF al != ' ' && ecx < viewW
        or eax,ebx
        mov [edi],eax
    .ENDIF
    inc ecx
    add edi,4
    jmp stampChar
stampNext:
    inc edx
    cmp BYTE PTR [esi],0
    jne stampRow
stampDone:
    ret
Stamp ENDP

DrawCount PROC USES esi ebx, amount:DWORD, col:DWORD
    LOCAL digits[12]:BYTE
    lea esi,digits[10]
    mov WORD PTR [esi],0
    mov ebx,10
    mov eax,amount
nextDigit:
    xor edx,edx
    div ebx
    add dl,'0'
    dec esi
    mov [esi],dl
    test eax,eax
    jnz nextDigit
    INVOKE Stamp,esi,col,0,14
    ret
DrawCount ENDP

DrawTank PROC USES esi edi ebx
    LOCAL bed:DWORD, statusRow:DWORD, footer:DWORD, stride:DWORD
    mov eax,viewW
    shl eax,2
    mov stride,eax
    mov eax,floorY
    lea edx,[eax+1]
    mov statusRow,edx
    inc edx
    mov footer,edx
    imul eax,stride
    add eax,frame
    mov bed,eax

    mov edi,frame
    mov ebx,rightEdge
    inc ebx
    shl ebx,2
    mov ecx,footer
tankWalls:
    mov DWORD PTR [edi],0003007Ch
    mov DWORD PTR [edi+ebx],0003007Ch
    add edi,stride
    loop tankWalls
    mov edi,frame
    mov DWORD PTR [edi+ebx],000B002Bh
    mov edi,bed
    add edi,stride
    mov DWORD PTR [edi],0003002Bh
    mov DWORD PTR [edi+ebx],0003002Bh
    INVOKE Stamp,ADDR topLine,0,0,11
    INVOKE Stamp,ADDR fedLabel,21,0,11
    INVOKE DrawCount,fedCount,25
    INVOKE Stamp,ADDR caughtLabel,36,0,11
    INVOKE DrawCount,catchCount,43
    INVOKE Stamp,rodNotice,2,statusRow,14

    ; --- Dynamic Physical Water Surface & Seabed ---
    mov esi,tick
    shr esi,2
    add esi,swellTicks
    xor ebx,ebx
    mov edi,1
waterAndSand:
    ; 1. Calculate water height offset relative to tank center based on waveTilt
    mov eax,rightEdge
    shr eax,1
    mov edx,edi
    sub edx,eax
    imul edx,waveTilt
    mov ecx,rightEdge
    inc ecx
    mov eax,edx
    cdq
    idiv ecx

    ; Add natural wave crest oscillation
    mov edx,esi
    and edx,7
    .IF edx == 3 || edx == 4
        dec eax
    .ENDIF

    ; 2. Draw crest foam on Row 1 or trough/surface on Row 2
    mov edx,frame
    add edx,stride
    mov ecx,edi
    shl ecx,2
    add edx,ecx                 ; edx points to Row 1, column edi
    .IF SDWORD PTR eax < 0
        .IF swellTicks > 6
            mov ecx,000F005Eh   ; Bright white wave peak '^'
        .ELSE
            mov ecx,000B007Eh   ; Bright cyan crest '~'
        .ENDIF
        mov [edx],ecx
        add edx,stride          ; Deep blue water fill on Row 2
        mov DWORD PTR [edx],0001007Eh
    .ELSEIF SDWORD PTR eax > 0
        add edx,stride          ; Trough drops to Row 2 '-'
        mov DWORD PTR [edx],0009002Dh
    .ELSE
        mov eax,esi
        and eax,7
        movzx eax,wavePattern[eax]
        or eax,00090000h
        mov [edx],eax
    .ENDIF

    ; 3. Draw seabed sand
    movzx eax,sandPattern[ebx]
    or eax,00060000h
    mov edx,bed
    mov ecx,edi
    shl ecx,2
    mov [edx+ecx],eax
    inc esi
    inc ebx
    .IF ebx == SAND_LEN
        xor ebx,ebx
    .ENDIF
    inc edi
    cmp edi,rightEdge
    jbe waterAndSand

    mov esi,OFFSET kelpA
    mov ebx,OFFSET kelpB
    test tick,8
    jz placeKelp
    xchg esi,ebx
placeKelp:
    mov edi,floorY
    sub edi,5
    INVOKE Stamp,esi,3,edi,10
    mov eax,viewW
    sub eax,21
    INVOKE Stamp,ebx,eax,edi,2
    mov eax,viewW
    sub eax,8
    INVOKE Stamp,esi,eax,edi,10
    add edi,3
    INVOKE Stamp,ADDR stone,9,edi,8
    mov eax,viewW
    sub eax,16
    INVOKE Stamp,ADDR stone,eax,edi,8
    mov eax,tick
    shr eax,2
    and eax,31
    .IF eax > 15
        neg eax
        add eax,31
    .ENDIF
    mov edx,viewW
    shr edx,1
    lea eax,[eax+edx-15]
    mov esi,OFFSET crabA
    test tick,4
    jz placeCrab
    mov esi,OFFSET crabB
placeCrab:
    inc edi
    INVOKE Stamp,esi,eax,edi,12
    INVOKE Stamp,ADDR controls,1,footer,7
    mov edi,viewW
    sub edi,10
    .IF swellTicks != 0
        INVOKE Stamp,ADDR swellLabel,edi,statusRow,11
    .ENDIF
    .IF paused == 0
        INVOKE Stamp,ADDR liveLabel,edi,footer,10
    .ELSE
        INVOKE Stamp,ADDR pauseLabel,edi,footer,14
    .ENDIF
    ret
DrawTank ENDP

DrawBubbles PROC USES esi edi ebx
    xor esi,esi
bubbleLoop:
    mov edi,tick
    shr edi,1
    movzx eax,bubblePhases[esi]
    add edi,eax
    and edi,15                ; age 0..15, bottom to surface
    mov eax,edi
    and eax,7
    movsx ebx,bubbleDrift[eax]
    movzx eax,bubbleCols[esi]
    imul eax,viewW
    xor edx,edx
    mov ecx,72
    div ecx
    add ebx,eax
    mov eax,floorY
    sub eax,4
    imul eax,edi
    shr eax,4
    mov ecx,floorY
    sub ecx,2
    sub ecx,eax
    mov eax,ecx
    imul eax,viewW
    add eax,ebx
    shl eax,2
    mov edx,0003002Eh          ; small, dim '.'
    cmp edi,5
    jb putBubble
    mov edx,000B006Fh          ; bright 'o'
    cmp edi,12
    jb putBubble
    mov edx,000B004Fh          ; large 'O'
putBubble:
    mov ecx,frame
    mov [ecx+eax],edx
    inc esi
    cmp esi,BUBBLE_COUNT
    jb bubbleLoop
    ret
DrawBubbles ENDP

; Keep the old allocation until a growing viewport's allocation succeeds.
Render PROC USES esi edi ebx
    LOCAL retries:DWORD, nowInfo:CONSOLE_SCREEN_BUFFER_INFO
    mov retries,3
renderPass:
    mov ebx,viewW
    imul ebx,viewH
    .IF ebx == 0
        mov eax,1
        jmp renderDone
    .ENDIF
    .IF ebx > capacity
        INVOKE GetProcessHeap
        mov frameHeap,eax
        mov edx,ebx
        shl edx,2
        INVOKE HeapAlloc,frameHeap,0,edx
        test eax,eax
        jz renderDone
        mov edi,eax
        call FreeFrame
        mov frame,edi
        mov capacity,ebx
    .ENDIF
    mov edi,frame
    mov ecx,ebx
    mov eax,00070020h
    cld
    rep stosd

    ; Clear reflowed overflow rows below the viewport when scrollback is present.
    .IF clearOverflow != 0
        mov clearOverflow,0
        INVOKE GetConsoleScreenBufferInfo,tankOut,ADDR nowInfo
        .IF eax != 0
            movzx ecx,nowInfo.dwSize.Y
            movzx esi,nowInfo.dwSize.X
            mov edx,viewTop
            add edx,viewH
            .IF edx < ecx && esi != 0
                mov eax,viewW
                mov frameSize.X,ax
                mov targetRect.Left,0
                .IF eax > esi
                    mov eax,esi
                .ENDIF
                dec eax
                mov targetRect.Right,ax
                mov eax,viewH
                mov frameSize.Y,ax
                mov targetRect.Top,dx
                add eax,edx
                .IF eax > ecx
                    mov eax,ecx
                .ENDIF
                dec eax
                mov targetRect.Bottom,ax
                INVOKE WriteConsoleOutputA,tankOut,frame,frameSize,zeroCoord,ADDR targetRect
            .ENDIF
        .ENDIF
    .ENDIF

    .IF playable != 0
        call DrawTank
        call DrawBubbles
        call DrawTackle
        call DrawFish
        call DrawFood
    .ELSE
        INVOKE Stamp,ADDR sizeNotice,0,0,14
    .ENDIF

    ; Re-check console dimensions right before output so a mid-frame shrink
    ; never triggers conhost's out-of-bounds stride shearing.
    INVOKE GetConsoleScreenBufferInfo,tankOut,ADDR nowInfo
    test eax,eax
    jz renderDone
    movzx edx,nowInfo.srWindow.Left
    movzx eax,nowInfo.srWindow.Right
    sub eax,edx
    inc eax
    movzx esi,nowInfo.srWindow.Top
    movzx ecx,nowInfo.srWindow.Bottom
    sub ecx,esi
    inc ecx
    .IF eax != viewW || ecx != viewH || edx != viewLeft || esi != viewTop
        .IF retries != 0
            dec retries
            call SyncViewport
            test eax,eax
            jz renderDone
            jmp renderPass
        .ENDIF
    .ENDIF

    movzx ecx,nowInfo.dwSize.X
    .IF ecx <= edx
        mov eax,1
        jmp renderDone
    .ENDIF
    mov eax,viewW
    mov frameSize.X,ax
    mov targetRect.Left,dx
    add eax,edx
    .IF eax > ecx
        mov eax,ecx
    .ENDIF
    dec eax
    mov targetRect.Right,ax

    movzx ecx,nowInfo.dwSize.Y
    .IF ecx <= esi
        mov eax,1
        jmp renderDone
    .ENDIF
    mov eax,viewH
    mov frameSize.Y,ax
    mov targetRect.Top,si
    add eax,esi
    .IF eax > ecx
        mov eax,ecx
    .ENDIF
    dec eax
    mov targetRect.Bottom,ax

    INVOKE WriteConsoleOutputA,tankOut,frame,frameSize,zeroCoord,ADDR targetRect
renderDone:
    ret
Render ENDP

FreeFrame PROC
    .IF frame != 0
        INVOKE HeapFree,frameHeap,0,frame
        mov frame,0
        mov capacity,0
    .ENDIF
    ret
FreeFrame ENDP
END
