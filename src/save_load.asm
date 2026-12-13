; ASCII Aquarium Save & Load v1
; Included at the END of src/fishing.asm, after src/collection.asm.
; Save file: aquarium.sav in the current working directory (project root
; when launched through build.bat). Do NOT assemble separately.
;
; Format v1: 24-byte header, six 20-byte fish records, twelve DWORD counts,
; 4-byte integrity checksum. No process pointers are saved.
;
; Current game contains 6 fixed fish slots. When manual restock and variable
; species are added later, introduce a new save format version / migration.

SAVE_MAGIC        EQU 56415341h       ; little-endian ASCII: "ASAV"
SAVE_VERSION      EQU 1
SAVE_FISH_COUNT   EQU 6
SAVE_CATCH_BINS   EQU 12
SAVE_HEADER_SIZE  EQU 24
SAVE_FISH_SIZE    EQU 20
SAVE_CATCH_OFFSET EQU (SAVE_HEADER_SIZE + SAVE_FISH_COUNT * SAVE_FISH_SIZE)
SAVE_HASH_OFFSET  EQU (SAVE_CATCH_OFFSET + SAVE_CATCH_BINS * 4)
SAVE_FILE_SIZE    EQU (SAVE_HASH_OFFSET + 4)

.data
saveFileName BYTE "aquarium.sav",0

.data?
saveBuffer BYTE SAVE_FILE_SIZE DUP(?)
saveBytesIo DWORD ?

.code
; A lightweight integrity check, not a security or cryptographic hash.
; Hash all DWORDs other than the final checksum field.
SaveChecksum PROC USES esi ecx
    mov esi,OFFSET saveBuffer
    mov ecx,SAVE_HASH_OFFSET / 4
    xor eax,eax
saveChecksumNext:
    rol eax,5
    xor eax,DWORD PTR [esi]
    add esi,4
    loop saveChecksumNext
    ret
SaveChecksum ENDP

; Return EAX=1 on successful save, 0 on error.
SaveGame PROC USES ebx esi edi ecx edx
    mov DWORD PTR [saveBuffer+0],SAVE_MAGIC
    mov DWORD PTR [saveBuffer+4],SAVE_VERSION
    mov DWORD PTR [saveBuffer+8],SAVE_FILE_SIZE
    mov DWORD PTR [saveBuffer+12],SAVE_FISH_COUNT
    mov eax,fedCount
    mov DWORD PTR [saveBuffer+16],eax
    mov eax,catchCount
    mov DWORD PTR [saveBuffer+20],eax

    mov esi,OFFSET school
    mov edi,OFFSET saveBuffer + SAVE_HEADER_SIZE
    mov ecx,SAVE_FISH_COUNT
saveFishNext:
    mov eax,[esi].FishState.posX
    mov DWORD PTR [edi+0],eax
    mov eax,[esi].FishState.swimY
    mov DWORD PTR [edi+4],eax
    mov eax,[esi].FishState.stepX
    mov DWORD PTR [edi+8],eax
    mov eax,[esi].FishState.growthMeals
    mov DWORD PTR [edi+12],eax
    mov eax,[esi].FishState.awayTicks
    mov DWORD PTR [edi+16],eax
    add esi,SIZEOF FishState
    add edi,SAVE_FISH_SIZE
    loop saveFishNext

    cld
    mov esi,OFFSET catchBySpecies
    mov edi,OFFSET saveBuffer + SAVE_CATCH_OFFSET
    mov ecx,SAVE_CATCH_BINS
    rep movsd
    call SaveChecksum
    mov DWORD PTR [saveBuffer+SAVE_HASH_OFFSET],eax

    ; CREATE_ALWAYS overwrites the previous small save file.
    INVOKE CreateFile,ADDR saveFileName,GENERIC_WRITE,0,0,
        CREATE_ALWAYS,FILE_ATTRIBUTE_NORMAL,0
    cmp eax,INVALID_HANDLE_VALUE
    je saveError
    mov ebx,eax
    INVOKE WriteFile,ebx,ADDR saveBuffer,SAVE_FILE_SIZE,ADDR saveBytesIo,0
    mov esi,eax
    INVOKE CloseHandle,ebx
    test esi,esi
    jz saveError
    cmp saveBytesIo,SAVE_FILE_SIZE
    jne saveError
    mov eax,1
    ret
saveError:
    xor eax,eax
    ret
SaveGame ENDP

; Load a valid save. Missing/corrupt/incompatible files leave defaults intact.
; Returns EAX=1 if loaded, EAX=0 otherwise.
LoadGame PROC USES ebx esi edi ecx edx
    INVOKE CreateFile,ADDR saveFileName,GENERIC_READ,FILE_SHARE_READ,0,
        OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,0
    cmp eax,INVALID_HANDLE_VALUE
    je loadError
    mov ebx,eax
    INVOKE ReadFile,ebx,ADDR saveBuffer,SAVE_FILE_SIZE,ADDR saveBytesIo,0
    mov esi,eax
    INVOKE CloseHandle,ebx
    test esi,esi
    jz loadError
    cmp saveBytesIo,SAVE_FILE_SIZE
    jne loadError

    cmp DWORD PTR [saveBuffer+0],SAVE_MAGIC
    jne loadError
    cmp DWORD PTR [saveBuffer+4],SAVE_VERSION
    jne loadError
    cmp DWORD PTR [saveBuffer+8],SAVE_FILE_SIZE
    jne loadError
    cmp DWORD PTR [saveBuffer+12],SAVE_FISH_COUNT
    jne loadError
    call SaveChecksum
    cmp eax,DWORD PTR [saveBuffer+SAVE_HASH_OFFSET]
    jne loadError

    ; Validate ALL records before changing any running game data.
    mov esi,OFFSET saveBuffer + SAVE_HEADER_SIZE
    mov ecx,SAVE_FISH_COUNT
validateFishNext:
    mov eax,DWORD PTR [esi+8]
    cmp eax,1
    je validateDirectionOk
    cmp eax,0FFFFFFFFh
    jne loadError
validateDirectionOk:
    ; Growth can exceed six meals (Large fish can keep eating).
    ; Away duration is never longer than 112 ticks in the current game.
    cmp DWORD PTR [esi+16],112
    ja loadError
    add esi,SAVE_FISH_SIZE
    loop validateFishNext

    mov eax,DWORD PTR [saveBuffer+16]
    mov fedCount,eax
    mov eax,DWORD PTR [saveBuffer+20]
    mov catchCount,eax
    cld
    mov esi,OFFSET saveBuffer + SAVE_CATCH_OFFSET
    mov edi,OFFSET catchBySpecies
    mov ecx,SAVE_CATCH_BINS
    rep movsd

    mov esi,OFFSET saveBuffer + SAVE_HEADER_SIZE
    mov ebx,OFFSET school
    mov ecx,SAVE_FISH_COUNT
loadFishNext:
    ; Rebuild growth-stage sprites using current executable's sprite table.
    ; Never restore saved in-process art pointers.
    mov eax,DWORD PTR [esi+12]
    .IF eax >= 3
        mov [ebx].FishState.growthMeals,2
        INVOKE GrowFish,ebx       ; stage Small -> Medium
        mov eax,DWORD PTR [esi+12]
        .IF eax >= 6
            mov [ebx].FishState.growthMeals,5
            INVOKE GrowFish,ebx   ; stage Medium -> Large
        .ENDIF
    .ENDIF
    mov eax,DWORD PTR [esi+12]
    mov [ebx].FishState.growthMeals,eax
    mov eax,DWORD PTR [esi+0]
    mov [ebx].FishState.posX,eax
    mov eax,DWORD PTR [esi+4]
    mov [ebx].FishState.swimY,eax
    mov eax,DWORD PTR [esi+8]
    mov [ebx].FishState.stepX,eax
    mov eax,DWORD PTR [esi+16]
    mov [ebx].FishState.awayTicks,eax

    ; Viewport could be smaller than it was when saving.
    ; Clamp restored positions to avoid invalid framebuffer writes.
    mov eax,rightEdge
    inc eax
    sub eax,[ebx].FishState.spanX
    .IF SDWORD PTR eax < 1
        mov eax,1
    .ENDIF
    .IF SDWORD PTR [ebx].FishState.posX < 1
        mov [ebx].FishState.posX,1
    .ELSEIF [ebx].FishState.posX > eax
        mov [ebx].FishState.posX,eax
    .ENDIF
    mov eax,floorY
    sub eax,[ebx].FishState.artHeight
    .IF SDWORD PTR eax < WATER_TOP
        mov eax,WATER_TOP
    .ENDIF
    .IF SDWORD PTR [ebx].FishState.swimY < WATER_TOP
        mov [ebx].FishState.swimY,WATER_TOP
    .ELSEIF [ebx].FishState.swimY > eax
        mov [ebx].FishState.swimY,eax
    .ENDIF

    add ebx,SIZEOF FishState
    add esi,SAVE_FISH_SIZE
    dec ecx
    jnz loadFishNext
    mov eax,1
    ret
loadError:
    xor eax,eax
    ret
LoadGame ENDP
