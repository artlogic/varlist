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

* Pointers to data
FNSTR          EQU   $D1E9          ; The location of the FN token string in memory  

* Applesoft routines
FOUT           EQU   $ED34          ; Convert FAC to string, return in Y (MSB), A (LSB)
STRLIT         EQU   $E3E7          ; Create a temp string in FAC 3, 4 pointed at by Y,A (null terminated)
STRLTX         EQU   STRLIT+2       ; like STRLIT, but specify the end delim in X
STRPRT         EQU   $DB3D          ; Print string in FAC 3, 4 (pointing at length + pointer)
GIVAYF         EQU   $E2F2          ; Convert the signed int in Y, A to a float in FAC
LOADFACFROMYA  EQU   $EAF9          ; Load FAC with the real pointed at by Y, A
OUTDO          EQU   $DB5C          ; Print the character in A
CRDO           EQU   $DAFB          ; Print CR

* Main program
               LDA   ARYTAB         ; Init HIGHTR to the end of simple variable space
               STA   HIGHTR
               LDA   ARYTAB+1
               STA   HIGHTR+1
               LDA   VARTAB         ; initialize LOWTR and HIGHDS with VARTAB
               LDX   VARTAB+1
LOOP           STX   LOWTR+1
               STX   HIGHDS+1       ; we need a copy for processing arrays
               STA   LOWTR
               STA   HIGHDS
               CMP   HIGHTR         ; see if we hit the end of VARTAB, an array, or ARYTAB
               BNE   DOLOOP
               CPX   HIGHTR+1
               BNE   DOLOOP

* Handle arrays
               CMP   STREND         ; at the end of arrays?
               BNE   ARYINIT
               CPX   STREND+1
               BNE   ARYINIT
               RTS                  ; we're done

ARYINIT        LDX   #2             ; set zp locations for increment (default to 2, for int)
               LDA   (HIGHDS)
               BMI   STOREIN        ; it's an int, we're done
               INX                  ; it's gotta be a string or real, so now 3
               LDY   #1
               LDA   (HIGHDS),Y
               BMI   STOREIN
               INX                  ; it's a real, so 5
               INX                  ; same efficiency but less bytes than CLC, ADC #2
STOREIN        STX   VALSIZE

               INY                  ; find the end of the array, store in HIGHTR
               LDA   (HIGHDS),Y
               CLC
               ADC   HIGHDS
               STA   HIGHTR
               INY
               LDA   (HIGHDS),Y
               ADC   HIGHDS+1
               STX   HIGHTR+1

               INY                  ; load the number of dims
               LDX   (HIGHDS),Y
               DEX                  ; subtract one so we end up two bytes before the first entry
               TXA                  ; this accounts for values not each having a name prior
               ASL                  ; multiply by 2
               ADC   HIGHDS         ; skip carry clear, ASL cleared it already (max dims < 128)
               STA   LOWTR
               BCC   DOLOOP
               INC   LOWTR+1

DOLOOP         LDY   #0             ; index for variable entry
               JSR   OUTCHAR        ; print first char of variable
               BPL   REALSTR        ; if high bit clear, it's a real or string
               JSR   OUTCHAR        ; print second char of func or int variable 
               BPL   DOFUNC         ; high bits 1, 0 - DEF FN
               BMI   DOINT          ; high bits 1, 1 - int (could be BRA on 65C02)
REALSTR        JSR   OUTCHAR        ; print second char of real or str variable
               BPL   DOREAL         ; high bits 0, 0 - real (otherwise string)

* Handle strings
               JSR   GETPTR
               STA   VPNT
               STY   VPNT+1
               LDA   #'$'
POUTPUT        JSR   OUTDO
               BNE   OUTPUT         ; always

* Handle functions - just print like so: A()=FN
DOFUNC         LDA   #<FNSTR        ; load the LSB of FNSTR
               LDY   #>FNSTR        ; and the MSB
               LDX   #'S'           ; and the end character of the next token
               JSR   STRLTX         ; jump into the middle of STRLIT
*               LDA   #'('           ; print the parenths
*               JSR   OUTDO
*               LDA   #')'
*               BNE   POUTPUT        ; let the string routine handle the last bit
               BRA   OUTPUT

* Handle integers
DOINT          LDA   (LOWTR),Y      ; get the MSB of the int
               TAX                  ; keep in X for now
               INY
               LDA   (LOWTR),Y      ; get the LSB of the int
               TAY                  ; Move into Y
               TXA                  ; Move the MSB back into A
               JSR   GIVAYF         ; convert to real
               LDA   #'%'
               JSR   OUTDO
               BNE   FP2STR         ; always branch to the real to string conversion

* Handle reals
DOREAL         JSR   GETPTR
               JSR   LOADFACFROMYA
FP2STR         JSR   FOUT
               JSR   STRLIT

* Output the value
OUTPUT         LDA   #'='
               JSR   OUTDO
               JSR   STRPRT
               JSR   CRDO

* Move to the next entry
               LDA   LOWTR          ; increment lowtr by VALSIZE
               LDX   LOWTR+1        ; and leave it in X, A
               CLC
               ADC   VALSIZE
               BCC   NOCARRY1
               INX
NOCARRY1       JMP   LOOP

* Puts the pointer to the variable data in Y, A
* Assumes LOWTR is pointing at the variable table entry
GETPTR         LDA   LOWTR
               LDY   LOWTR+1
               CLC
               ADC   #2
               BCC   NOCARRY
               INY
NOCARRY        RTS

* Outputs the character pointed at by (HIGHDS),Y
* OUTDO messes with A, so we preserve it in X
* Also increment Y
OUTCHAR        LDA   (HIGHDS),Y
               TAX
               JSR   OUTDO
               INY
               TXA
               RTS

VALSIZE        DFB   $07            ; default increment of 7 for simple vars


