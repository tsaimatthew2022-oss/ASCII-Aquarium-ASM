INCLUDE Irvine32.inc
INCLUDE aquarium.inc

.data
angelR  BYTE "    /\",0,"|\_/  \__",0,"| >))) o >",0,"|/ \___/",0,0
angelL  BYTE "    /\",0," __/  \_/|",0,"< o (((< |",0,"  \___/ \|",0,0
stripeR BYTE "     __",0,"|\__/  '-.",0,"| >==  o _>",0,"|/  '---'",0,0
stripeL BYTE "    __",0," .-'  \__/|",0,"<_ o  ==< |",0,"  '---'  \|",0,0
minnowR BYTE "><(((o>",0,0
minnowL BYTE "<o)))><",0,0
tetraR  BYTE "  __",0,"><_o>",0,0
tetraL  BYTE " __",0,"<o_><",0,0
; Dizzy artwork: same dimensions, only the eyes change.
angelDizzyR BYTE "    /\",0,"|\_/  \__",0,"| >))) x >",0,"|/ \___/",0,0
angelDizzyL BYTE "    /\",0," __/  \_/|",0,"< x (((< |",0,"  \___/ \|",0,0

stripeDizzyR BYTE "     __",0,"|\__/  '-.",0,"| >==  x _>",0,"|/  '---'",0,0
stripeDizzyL BYTE "    __",0," .-'  \__/|",0,"<_ x  ==< |",0,"  '---'  \|",0,0

minnowDizzyR BYTE "><(((x>",0,0
minnowDizzyL BYTE "<x)))><",0,0

tetraDizzyR BYTE "  __",0,"><_x>",0,0
tetraDizzyL BYTE " __",0,"<x_><",0,0

; x, lane, heading, speed, delay, width, color, art, mouth row, height, start row
school FishState <7,3,1,3,3,10,14, OFFSET angelL, OFFSET angelR,2,4,3>
       FishState <49,3,-1,2,1,7,11, OFFSET minnowL, OFFSET minnowR,0,1,3>
       FishState <57,5,-1,2,2,7,11, OFFSET minnowL, OFFSET minnowR,0,1,6>
       FishState <45,9,-1,4,3,11,13, OFFSET stripeL, OFFSET stripeR,2,4,10>
       FishState <11,9,1,3,2,5,12, OFFSET tetraL, OFFSET tetraR,1,2,9>
       FishState <26,14,1,2,1,5,14, OFFSET tetraL, OFFSET tetraR,1,2,14>
FISH_COUNT EQU (($ - school) / SIZEOF FishState)
fedCount DWORD 0
pellets Pellet PELLET_MAX DUP(<0,0,0>)

.code
DrawFood PROC USES esi
    mov esi,OFFSET pellets
    mov ecx,PELLET_MAX
foodSprite:
    mov eax,[esi].Pellet.waterY
    test eax,eax
    jz nextFoodSprite
    imul eax,viewW
    add eax,[esi].Pellet.colX
    mov edx,frame
    mov DWORD PTR [edx+eax*4],000E002Ah       ; yellow '*'
nextFoodSprite:
    add esi,SIZEOF Pellet
    loop foodSprite
    ret
DrawFood ENDP

DrawFish PROC USES esi edi
    mov esi,OFFSET school
    xor edi,edi
fishLoop:
    cmp [esi].FishState.awayTicks,0
    jne nextFishSprite
    mov edx,[esi].FishState.rightArt
    cmp [esi].FishState.stepX,0
    jg fishFacing
    mov edx,[esi].FishState.leftArt
fishFacing:
    ; Select dizzy artwork while the water is disturbed.
    .IF swellTicks != 0
        .IF edx == OFFSET angelR
            mov edx,OFFSET angelDizzyR
        .ELSEIF edx == OFFSET angelL
            mov edx,OFFSET angelDizzyL
        .ELSEIF edx == OFFSET stripeR
            mov edx,OFFSET stripeDizzyR
        .ELSEIF edx == OFFSET stripeL
            mov edx,OFFSET stripeDizzyL
        .ELSEIF edx == OFFSET minnowR
            mov edx,OFFSET minnowDizzyR
        .ELSEIF edx == OFFSET minnowL
            mov edx,OFFSET minnowDizzyL
        .ELSEIF edx == OFFSET tetraR
            mov edx,OFFSET tetraDizzyR
        .ELSEIF edx == OFFSET tetraL
            mov edx,OFFSET tetraDizzyL
        .ENDIF
    .ENDIF

    mov eax,[esi].FishState.swimY
    ; On retrieval the upper rows of a tall fish emerge from the water.
clipAtSurface:
    cmp eax,WATER_TOP
    jge paintFish
skipSpriteRow:
    cmp BYTE PTR [edx],0
    lea edx,[edx+1]
    jne skipSpriteRow
    inc eax
    jmp clipAtSurface
paintFish:
    INVOKE Stamp,edx,[esi].FishState.posX,eax,[esi].FishState.tint
nextFishSprite:
    add esi,SIZEOF FishState
    inc edi
    cmp edi,FISH_COUNT
    jb fishLoop
    ret
DrawFish ENDP

DropFood PROC USES esi, column:DWORD
    mov esi,OFFSET pellets
    mov ecx,PELLET_MAX
findSlot:
    cmp [esi].Pellet.waterY,0
    je dropHere
    add esi,SIZEOF Pellet
    loop findSlot
    ret
dropHere:
    mov eax,column
    mov [esi].Pellet.colX,eax
    mov [esi].Pellet.waterY,WATER_TOP
    mov [esi].Pellet.fallIn,SINK_TICKS
    ret
DropFood ENDP

AdvanceFood PROC USES esi
    mov esi,OFFSET pellets
    mov ecx,PELLET_MAX
sinkPellet:
    cmp [esi].Pellet.waterY,0
    je nextPellet
    dec [esi].Pellet.fallIn
    jnz nextPellet
    mov [esi].Pellet.fallIn,SINK_TICKS
    inc [esi].Pellet.waterY
    mov eax,floorY
    cmp [esi].Pellet.waterY,eax
    jb nextPellet
    mov [esi].Pellet.waterY,0
nextPellet:
    add esi,SIZEOF Pellet
    loop sinkPellet
    ret
AdvanceFood ENDP

StepToward PROC
    cmp eax,edx
    je stepDone
    jl stepUp
    dec eax
    ret
stepUp:
    inc eax
stepDone:
    ret
StepToward ENDP

TargetDistance PROC USES esi, fish:PTR FishState, aimX:DWORD, aimY:DWORD
    mov esi,fish
    mov eax,[esi].FishState.spanX
    shr eax,1
    add eax,[esi].FishState.posX
    sub eax,aimX
    cdq
    xor eax,edx
    sub eax,edx
    mov ecx,eax
    mov eax,[esi].FishState.swimY
    add eax,[esi].FishState.mouthRow
    sub eax,aimY
    cdq
    xor eax,edx
    sub eax,edx
    lea eax,[ecx+eax*2]
    ret
TargetDistance ENDP

FindFood PROC USES ebx esi edi, fish:PTR FishState
    mov ebx,22                 ; only consider pellets within reach
    xor edi,edi
    mov esi,OFFSET pellets
checkPellet:
    cmp [esi].Pellet.waterY,0
    je skipPellet
    INVOKE TargetDistance,fish,[esi].Pellet.colX,[esi].Pellet.waterY
    cmp eax,ebx
    jae skipPellet
    mov ebx,eax
    mov edi,esi
skipPellet:
    add esi,SIZEOF Pellet
    cmp esi,OFFSET pellets + PELLET_MAX * SIZEOF Pellet
    jb checkPellet
    mov eax,edi
    ret
FindFood ENDP

SwimTo PROC USES esi ebx, fish:PTR FishState, aimX:DWORD, aimY:DWORD, attached:DWORD
    mov esi,fish
    mov ebx,[esi].FishState.spanX
    shr ebx,1
    add ebx,[esi].FishState.posX
    mov edx,aimX
    cmp edx,ebx
    jl aimLeft
    mov [esi].FishState.stepX,1
    sub edx,[esi].FishState.spanX
    inc edx
    jmp boundX
aimLeft:
    mov [esi].FishState.stepX,-1
boundX:
    mov ebx,rightEdge
    inc ebx
    sub ebx,[esi].FishState.spanX
    .IF SDWORD PTR edx < 1
        mov edx,1
    .ELSEIF edx > ebx
        mov edx,ebx
    .ENDIF
    mov eax,edx
    .IF attached == 0
        mov eax,[esi].FishState.posX
        call StepToward
    .ENDIF
    mov [esi].FishState.posX,eax

    mov edx,aimY
    sub edx,[esi].FishState.mouthRow
    mov ebx,floorY
    sub ebx,[esi].FishState.artHeight
    .IF attached == 0 && SDWORD PTR edx < WATER_TOP
        mov edx,WATER_TOP
    .ELSEIF edx > ebx
        mov edx,ebx
    .ENDIF
    mov eax,edx
    .IF attached == 0
        mov eax,[esi].FishState.swimY
        call StepToward
    .ENDIF
    mov [esi].FishState.swimY,eax

    ; A one-cell tolerance accounts for adjacent ASCII characters touching.
    add eax,[esi].FishState.mouthRow
    sub eax,aimY
    inc eax
    cmp eax,2
    ja noBite
    mov eax,[esi].FishState.posX
    .IF [esi].FishState.stepX == 1
        add eax,[esi].FishState.spanX
        dec eax
    .ENDIF
    sub eax,aimX
    inc eax
    cmp eax,2
    ja noBite
    mov eax,1
    ret
noBite:
    xor eax,eax
    ret
SwimTo ENDP

AdvanceFish PROC USES esi edi ebx
    mov esi,OFFSET school
    xor edi,edi
moveLoop:
    .IF [esi].FishState.awayTicks != 0
        dec [esi].FishState.awayTicks
        jnz moveNext
        mov [esi].FishState.posX,1
        mov [esi].FishState.stepX,1
        mov [esi].FishState.swimY,WATER_TOP
    .ENDIF
    cmp esi,hooked
    je moveNext
    INVOKE FindFood,esi
    .IF eax != 0
        mov ebx,eax
        test tick,1
        jnz moveNext
        INVOKE SwimTo,esi,[ebx].Pellet.colX,[ebx].Pellet.waterY,0
        .IF eax != 0
            mov [ebx].Pellet.waterY,0
            inc fedCount
        .ENDIF
        jmp moveNext
    .ENDIF
    .IF rodState == LINE_OUT
        INVOKE TargetDistance,esi,rodX,hookY
        .IF eax <= 18
            test tick,1
            jnz moveNext
            INVOKE SwimTo,esi,rodX,hookY,0
            .IF eax != 0
                INVOKE OnBite,esi
            .ENDIF
            jmp moveNext
        .ENDIF
    .ENDIF
    ; With no target, ease back to the fish's normal swimming lane.
    test tick,1
    jnz cruiseX
    mov eax,[esi].FishState.laneY
    sub eax,WATER_TOP
    mov ecx,floorY
    sub ecx,[esi].FishState.artHeight
    sub ecx,WATER_TOP+1
    imul eax,ecx
    xor edx,edx
    mov ecx,16
    div ecx
    lea ecx,[eax+WATER_TOP]
    mov edx,tick
    shr edx,3
    add edx,edi
    shr edx,1
    and edx,1
    add edx,ecx
    mov eax,[esi].FishState.swimY
    call StepToward
    mov [esi].FishState.swimY,eax
cruiseX:
    dec [esi].FishState.countdown
    jnz moveNext
    mov eax,[esi].FishState.movePeriod
    mov [esi].FishState.countdown,eax
    mov eax,[esi].FishState.posX
    add eax,[esi].FishState.stepX
    cmp eax,1
    jl turnFish
    mov edx,rightEdge
    inc edx
    sub edx,[esi].FishState.spanX
    cmp eax,edx
    jle storeFish
turnFish:
    neg [esi].FishState.stepX
    mov eax,[esi].FishState.posX
    add eax,[esi].FishState.stepX
storeFish:
    mov [esi].FishState.posX,eax
moveNext:
    add esi,SIZEOF FishState
    inc edi
    cmp edi,FISH_COUNT
    jb moveLoop
    ret
AdvanceFish ENDP

; Clamp after a resize and displace free swimmers and pellets during a swell.
ApplyWaterMotion PROC USES esi edi ebx
    mov esi,OFFSET school
    mov edi,FISH_COUNT
waterFish:
    .IF esi == hooked
        INVOKE SwimTo,esi,rodX,hookY,1
    .ELSE
        mov eax,[esi].FishState.posX
        add eax,surgeX
        mov ebx,rightEdge
        inc ebx
        sub ebx,[esi].FishState.spanX
        .IF SDWORD PTR eax < 1
            mov eax,1
        .ELSEIF eax > ebx
            mov eax,ebx
        .ENDIF
        mov [esi].FishState.posX,eax
        mov eax,[esi].FishState.swimY
        add eax,surgeY
        mov ebx,floorY
        sub ebx,[esi].FishState.artHeight
        .IF SDWORD PTR eax < WATER_TOP
            mov eax,WATER_TOP
        .ELSEIF eax > ebx
            mov eax,ebx
        .ENDIF
        mov [esi].FishState.swimY,eax
    .ENDIF
    add esi,SIZEOF FishState
    dec edi
    jnz waterFish
    mov esi,OFFSET pellets
    mov edi,PELLET_MAX
waterPellet:
    .IF [esi].Pellet.waterY != 0
        mov eax,[esi].Pellet.colX
        add eax,surgeX
        .IF SDWORD PTR eax < 1
            mov eax,1
        .ELSEIF eax > rightEdge
            mov eax,rightEdge
        .ENDIF
        mov [esi].Pellet.colX,eax
        mov eax,[esi].Pellet.waterY
        add eax,surgeY
        .IF SDWORD PTR eax < WATER_TOP
            mov eax,WATER_TOP
        .ELSEIF eax > hookLimit
            mov eax,hookLimit
        .ENDIF
        mov [esi].Pellet.waterY,eax
    .ENDIF
    add esi,SIZEOF Pellet
    dec edi
    jnz waterPellet
    ret
ApplyWaterMotion ENDP
END
