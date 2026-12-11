; Fish Collection for ASCII Aquarium.
; This file is intentionally included by src\fishing.asm.
; It shares the same .obj, so the existing five-module build.bat still works.
; Do not assemble this file as a sixth object unless the include is removed.
;
; The order of fish in school in fish_ai.asm is:
; angel, minnow, minnow, stripe, tetra, tetra.
; Growth stages: 0 Small, 1 Medium, 2 Large.

.data
collectionVisible BYTE 0
catchBySpecies DWORD 12 DUP(0)   ; index = species * 3 + growthStage
fishSpeciesBySlot BYTE 0,1,1,2,3,3

collectionTitle BYTE "FISH COLLECTION  -  PRESS C TO CLOSE",0
collectionHeader BYTE "FISH TYPE         SMALL  MEDIUM  LARGE",0
collectionAngel BYTE "Angelfish",0
collectionMinnow BYTE "Minnow",0
collectionStripe BYTE "Striped Fish",0
collectionTetra BYTE "Tetra",0
collectionFooter BYTE "Feed  ->  Grow  ->  Catch  ->  Collect",0

.code

ToggleCollection PROC
    xor collectionVisible,1
    ret
ToggleCollection ENDP

; Called exactly once when a fish is successfully landed.
; Uses its original slot in 'school' to determine species (not sprite name).
AddToCollection PROC USES ebx ecx edx esi, fish:PTR FishState
    mov esi,fish
    mov eax,esi
    sub eax,OFFSET school
    jc collectionRecordDone
    xor edx,edx
    mov ecx,SIZEOF FishState
    div ecx
    test edx,edx
    jnz collectionRecordDone
    cmp eax,6
    jae collectionRecordDone

    movzx ebx,BYTE PTR fishSpeciesBySlot[eax]
    imul ebx,3
    mov eax,[esi].FishState.growthStage
    cmp eax,2
    jbe collectionValidStage
    mov eax,2
collectionValidStage:
    add ebx,eax
    inc DWORD PTR catchBySpecies[ebx*4]
collectionRecordDone:
    ret
AddToCollection ENDP

; Print a string to the existing CHAR_INFO framebuffer.
PutCollectionText PROC USES esi edi ebx edx, s:PTR BYTE, x:DWORD, y:DWORD, attr:DWORD
    mov eax,y
    imul eax,viewW
    add eax,x
    mov edi,frame
    lea edi,[edi+eax*4]
    mov esi,s
    mov ebx,attr
    shl ebx,16
collectionTextNext:
    movzx eax,BYTE PTR [esi]
    test eax,eax
    jz collectionTextDone
    or eax,ebx
    mov DWORD PTR [edi],eax
    add edi,4
    inc esi
    jmp collectionTextNext
collectionTextDone:
    ret
PutCollectionText ENDP

; Print a count as exactly three digits (000..999).
PutCollectionCount PROC USES ebx edx edi, number:DWORD, x:DWORD, y:DWORD
    mov eax,y
    imul eax,viewW
    add eax,x
    mov edi,frame
    lea edi,[edi+eax*4]

    mov eax,number
    cmp eax,999
    jbe collectionNumberOk
    mov eax,999
collectionNumberOk:
    xor edx,edx
    mov ebx,100
    div ebx
    add al,'0'
    mov BYTE PTR [edi],al
    add edi,4

    mov eax,edx
    xor edx,edx
    mov ebx,10
    div ebx
    add al,'0'
    mov BYTE PTR [edi],al
    add edi,4

    add dl,'0'
    mov BYTE PTR [edi],dl
    ret
PutCollectionCount ENDP

; Draw a modal-looking panel over the already-rendered aquarium.
; It does not pause the fish; press C again to close it.
DrawCollection PROC USES esi edi ebx ecx edx
    LOCAL originX:DWORD
    LOCAL originY:DWORD
    LOCAL speciesIndex:DWORD
    LOCAL rowNumber:DWORD

    .IF collectionVisible == 0 || playable == 0
        ret
    .ENDIF
    .IF viewW < 56 || viewH < 18 || frame == 0
        ret
    .ENDIF

    ; 46 x 11 character cells, centered within the window.
    mov eax,viewW
    sub eax,46
    shr eax,1
    mov originX,eax
    mov eax,viewH
    sub eax,11
    shr eax,1
    mov originY,eax

    ; Opaque dark-blue background: no underlying fish distracts from counts.
    mov esi,frame
    xor ebx,ebx
collectionPanelRow:
    mov eax,originY
    add eax,ebx
    imul eax,viewW
    add eax,originX
    lea edi,[esi+eax*4]
    mov eax,001F0020h       ; white-on-blue space
    mov ecx,46
    cld
    rep stosd
    inc ebx
    cmp ebx,11
    jb collectionPanelRow

    mov eax,originX
    add eax,3
    mov edx,originY
    inc edx
    INVOKE PutCollectionText,ADDR collectionTitle,eax,edx,01Eh

    mov eax,originX
    add eax,3
    mov edx,originY
    add edx,3
    INVOKE PutCollectionText,ADDR collectionHeader,eax,edx,01Fh

    ; Use independent coordinates for each name. PROC calls may overwrite EAX.
    mov eax,originX
    add eax,3
    mov edx,originY
    add edx,4
    INVOKE PutCollectionText,ADDR collectionAngel,eax,edx,01Fh

    mov eax,originX
    add eax,3
    mov edx,originY
    add edx,5
    INVOKE PutCollectionText,ADDR collectionMinnow,eax,edx,01Fh

    mov eax,originX
    add eax,3
    mov edx,originY
    add edx,6
    INVOKE PutCollectionText,ADDR collectionStripe,eax,edx,01Fh

    mov eax,originX
    add eax,3
    mov edx,originY
    add edx,7
    INVOKE PutCollectionText,ADDR collectionTetra,eax,edx,01Fh

    ; Four species x three sizes. 'school' indices map to these species.
    mov speciesIndex,0
collectionDrawSpecies:
    mov eax,speciesIndex
    add eax,4
    add eax,originY
    mov rowNumber,eax
    mov eax,speciesIndex
    imul eax,12           ; 3 stages * DWORD per species
    mov ebx,eax

    mov eax,originX
    add eax,21
    mov edx,rowNumber
    mov ecx,DWORD PTR catchBySpecies[ebx]
    INVOKE PutCollectionCount,ecx,eax,edx
    mov eax,originX
    add eax,29
    mov ecx,DWORD PTR catchBySpecies[ebx+4]
    INVOKE PutCollectionCount,ecx,eax,edx
    mov eax,originX
    add eax,37
    mov ecx,DWORD PTR catchBySpecies[ebx+8]
    INVOKE PutCollectionCount,ecx,eax,edx

    inc speciesIndex
    cmp speciesIndex,4
    jb collectionDrawSpecies

    mov eax,originX
    add eax,3
    mov edx,originY
    add edx,9
    INVOKE PutCollectionText,ADDR collectionFooter,eax,edx,01Eh
    ret
DrawCollection ENDP
