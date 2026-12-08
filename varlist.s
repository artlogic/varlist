**********************************
* List Applesoft Variables       *
**********************************
* Use CTRL-S to halt the display *
*                                *
* Lists variables in order of    *
* creation - simple variables    *
* first, then arrays             *
**********************************

               DSK   VARLIST#060300  ; Type = 06 (bin), Aux = 0300 (org)
               TYP   BIN
               ORG   $300           ; Must be 208 or fewer bytes

* Zero page locations
VARTAB         EQU   $0069
ARYTAB         EQU   $006B
STREND         EQU   $006D
LOWTR          EQU   $009B          ; Temp pointer
VPNT           EQU   $00A0          ; FAC+3
HIGHDS         EQU   $0094          ; Pointer to start of the current array
HIGHTR         EQU   $0096          ; Pointer to either ARYTAB, STREND, or the end of the current array

* Applesoft routines
FOUT           EQU   $ED34          ; Convert FAC to string, return in Y (MSB), A (LSB)
STRLIT         EQU   $E3E7          ; Create a temp string in FAC 3, 4 pointed at by Y,A (null terminated)
STRLTX         EQU   STRLIT+2       ; like STRLIT, but specify the end delim in X
STRPRT         EQU   $DB3D          ; Print string in FAC 3, 4 (pointing at length + pointer)
GIVAYF         EQU   $E2F2          ; Convert the signed int in Y, A to a float in FAC
LOADFACFROMYA  EQU   $EAF9          ; Load FAC with the real pointed at by Y, A
OUTDO          EQU   $DB5C          ; Print the character in A
CRDO           EQU   $DAFB          ; Print CR

* Main program init
               LDA   ARYTAB         ; Init HIGHTR to the end of simple var space
               STA   HIGHTR
               LDA   ARYTAB+1
               STA   HIGHTR+1
               LDA   VARTAB         ; initialize LOWTR and HIGHDS with VARTAB
               LDX   VARTAB+1

* Main loop
LOOP           CMP   HIGHTR         ; is it the end of VARTAB, an array, or ARYTAB
               BNE   VARINIT
               CPX   HIGHTR+1
               BNE   VARINIT

* Handle arrays
               CMP   STREND         ; at the end of arrays?
               BNE   ARYINIT
               CPX   STREND+1
               BNE   ARYINIT
               RTS                  ; we're done

ARYINIT        ASL   ARYMODE        ; shift the high bit out, now it's always 0
               STA   HIGHDS         ; always points at the var name with arrays
               STX   HIGHDS+1

* Determine the type
               LDX   #2             ; set increment (default to 2, for int)
               LDA   (HIGHDS)
               BMI   STOREIN        ; it's an int, we're done
               INX                  ; it's gotta be a string or real, so now 3
               LDY   #1
               LDA   (HIGHDS),Y
               BMI   STOREIN
               INX                  ; it's a real, so 5
               INX                  ; less bytes than CLC, ADC #2
STOREIN        STX   VALSIZE+1      ; rewrite the ADC with the new value

* Find the end of the array, store in HIGHTR
               INY                  ; now 2
               LDA   (HIGHDS),Y     ; get the LSB of the length
               CLC
               ADC   HIGHDS         ; add to the start
               STA   HIGHTR         ; store in the end
               INY                  ; repeat (now 3)
               LDA   (HIGHDS),Y
               ADC   HIGHDS+1
               STA   HIGHTR+1

* Find where the data starts and set LOWTR
               INY                  ; load the number of dims (now 4)
               LDA   (HIGHDS),Y
               ASL                  ; multiply by 2
               ADC   #5             ; add 5 so we end up right at the first entry
               ADC   HIGHDS         ; no CLC, ASL already cleared (max dims < 128)
               LDX   LOWTR+1
               BCC   VARINIT
               INX

* Simple variable init - also triggered when in the midst of an array
VARINIT        BIT   ARYMODE        ; are we in array mode?
               BPL   DOLOOP         ; if so, don't do special simple var stuff
               STA   HIGHDS         ; HIGHDS moves with LOWTR in simple mode
               STX   HIGHDS+1       ; and always points at the var name
               CLC
               ADC   #2             ; LOWTR points at the data
               BCC   DOLOOP
               INX

* Main variable processing loop
DOLOOP         STA   LOWTR          ; store the new LOWTR
               STX   LOWTR+1
               LDY   #0
               JSR   OUTCHAR        ; print first char of variable
               BPL   REALSTR        ; if high bit clear, it's a real or string
               JSR   OUTCHAR        ; print second char of func or int variable 
               BPL   DOFUNC         ; high bits 1, 0 - DEF FN
               BMI   DOINT          ; high bits 1, 1 - int (BRA on 65C02)
REALSTR        JSR   OUTCHAR        ; print second char of real or str variable
               BPL   DOREAL         ; high bits 0, 0 - real (otherwise string)

* Handle strings
               LDA   LOWTR
               LDY   LOWTR+1
               STA   VPNT
               STY   VPNT+1
               LDA   #'$'
               JSR   OUTDO
               BNE   OUTPUT         ; always

* Handle functions - just print like so: "A(" - no equals sign or further info
DOFUNC         LDA   #'('
               JSR   OUTDO
               BNE   CROUT          ;always

* Handle integers
DOINT          LDA   (LOWTR)        ; get the MSB of the int
               TAX                  ; keep in X for now
               DEY                  ; Y was set to 2 after two calls to OUTCHAR
               LDA   (LOWTR),Y      ; get the LSB of the int
               TAY                  ; Move into Y
               TXA                  ; Move the MSB back into A
               JSR   GIVAYF         ; convert to real
               LDA   #'%'
               JSR   OUTDO
               BNE   FP2STR         ; always branch to the real to str conversion

* Handle reals
DOREAL         LDA   LOWTR
               LDY   LOWTR+1
               JSR   LOADFACFROMYA
FP2STR         JSR   FOUT
               JSR   STRLIT

* Output the value
OUTPUT         LDA   #'='
               JSR   OUTDO
               JSR   STRPRT
CROUT          JSR   CRDO

* Move to the next entry
               LDA   LOWTR          ; increment LOWTR
               LDX   LOWTR+1        ; and leave it in X, A
               CLC
VALSIZE        ADC   #5             ; we rewrite this value in ARYINIT
               BCC   NOCARRY
               INX
NOCARRY        JMP   LOOP           ; TODO: can we reorganize to avoid this?

* Outputs the character pointed at by (HIGHDS),Y
* OUTDO messes with A, so we preserve it in X
* Also increment Y
OUTCHAR        LDA   (HIGHDS),Y
               TAX
               JSR   OUTDO
               INY
               TXA
               RTS

ARYMODE        DFB   $80            ; $80 for simple vars, $00 for arrays

