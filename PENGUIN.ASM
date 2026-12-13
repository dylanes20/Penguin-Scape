; =========================================================
; PENGUIN ESCAPE - Intel 8086 / MASM / DOSBox

; =========================================================
; DOCUMENTED VERSION - same executable logic as module 7.
; Convention: X increases to the right; Y increases downward.
; Numbers with an h suffix are hexadecimal; all others are decimal.
; No global register preservation convention: see each procedure.
; DB=byte, DW=16-bit word; EQU=assembly-time constant.

;

; 1024-byte stack: CALL/RET return addresses, PUSH/POP, and interrupts.
; PARA aligns the segment to 16 bytes. ? reserves space without a required initial value.
STACK SEGMENT PARA STACK 'STACK'
    DB 1024 DUP (?);define bytes of 1024
STACK ENDS

; Game data. OFFSET obtains displacements within this segment.
; ASSUME informs the assembler; DS is initialized in MAIN.
DATA SEGMENT PARA 'DATA'
    WINDOW_WIDTH       DW 320  ; Screen width in pixels.
    WINDOW_HEIGHT      DW 200  ; Screen height in pixels.
    PLAY_TOP           DW 56     ; reserves the upper display area
    TIME_AUX           DB 0  ; Last observed DOS hundredths-of-a-second value (0..99).
    GAME_EXIT          DB 0  ; In-game exit flag: 1=ESC.
    ; Game states (constants, occupy no storage).
    STATE_MENU         EQU 0
    STATE_PLAY         EQU 1
    STATE_LOSE         EQU 2
    STATE_WIN          EQU 3
    STATE_EXIT         EQU 4
    GAME_STATE         DB STATE_MENU  ; Current state of the state machine.

    ; The ball waits on the paddle before each serve.
    BALL_READY         DB 1  ; 1=waiting for serve; 0=moving. bandera de software
    BALL_X             DW 158  ; Upper-left corner, horizontal axis. solo de la esquina superior izq
    BALL_Y             DW 180  ; Upper-left corner, vertical axis.
    BALL_PREVIOUS_X    DW 158  ; Previous X for resolving impacts.
    BALL_PREVIOUS_Y    DW 180  ; Previous Y for detecting crossings.
    BALL_SIZE          DW 4  ; Width and height of both balls.
    BALL_VELOCITY_X    DW 3  ; Signed X displacement per update.
    BALL_VELOCITY_Y    DW -3  ; Signed Y displacement; negative moves upward.

    PADDLE_X           DW 136  ; Left edge of the paddle.
    PADDLE_Y           DW 184  ; Top edge of the paddle.
    PADDLE_WIDTH       DW 48  ; Variable width: 48 normal, 80 with W.
    PADDLE_HEIGHT      DW 4  ; Fixed height.
    PADDLE_SPEED       DW 10  ; Pixels per arrow-key event.
    PADDLE_STEP        DW 0  ; Requested signed displacement.

    ; Grid geometry (assembly-time constants).
    BRICK_ROWS         EQU 3 ; quantity of blocks
    BRICK_COLS         EQU 10 ;
    BRICK_COUNT        EQU BRICK_ROWS * BRICK_COLS
    BRICK_START_X      EQU 10; Horizontal start
    BRICK_START_Y      EQU 64; vertical start 
    BRICK_WIDTH        EQU 27; Width(ancho) each block
    BRICK_HEIGHT       EQU 9; Height of each block
    BRICK_STEP_X       EQU 30; distance between each blocks rows
    BRICK_STEP_Y       EQU 12 ; distance between each blocks columns

    ; One byte per brick: 1=intact, 2=cracked, 0=destroyed.
    BRICKS             DB BRICK_COUNT DUP (1); reserve 30 consecutive blocks, initialized in one 
    REMAINING_BLOCKS   DB BRICK_COUNT  ; Number of surviving bricks, including intact and cracked ones.
    LIVES              DB 3  ; Remaining lives (0..3).
    SCORE              DW 0  ; Accumulated score (0..300).
    HIT_INDEX          DW 0  ; save the index of the last destroyed brick,to crack the blocks around them
    HIT_X              DW 0  ; X coordinate of the impact, used to spawn the token, save the coordinate of the crack block 

    ; Second ball: shares the MOVE_BALL routine with the first. (flags)
    BALL_LOST          DB 0  ; 1 if the current ball fell below the screen; 0 if the ball is lost
    BALL2_ACTIVE       DB 0  ; 1 if the second ball exists.
    BALL2_LOST         DB 0  ; Loss flag for the second ball context; second ball not lost, first ball lost
    BALL2_X            DW 0
    BALL2_Y            DW 0
    BALL2_PREVIOUS_X   DW 0
    BALL2_PREVIOUS_Y   DW 0
    BALL2_VELOCITY_X   DW 0
    BALL2_VELOCITY_Y   DW 0

    ; Power-ups: only one falling token or one active effect.
    POWER_NONE         EQU 0; nothing power
    POWER_WIDE         EQU 1; width plataform(plataforma ancha)
    POWER_DOUBLE       EQU 2; double ball
    POWER_WIDTH        EQU 12; width of the falling power
    POWER_HEIGHT       EQU 9; altitude of the object
    POWER_SPEED        EQU 2
    POWER_TICKS        EQU 273   ; 273 BIOS ticks ~= 15 seconds( duration of effects)
    POWER_DROP         DB POWER_NONE  ; Falling token type (0,1,2).
    POWER_ACTIVE       DB POWER_NONE  ; Active effect type (0,1,2).
    POWER_X            DW 0  ; Token X coordinate.
    POWER_Y            DW 0  ; Token Y coordinate.
    POWER_START        DW 0  ; Low 16 bits of the clock when the power is activated.
    POWER_SECONDS      DB 0  ; Remaining seconds for the HUD.
    RNG_STATE          DW 1  ; 16-bit state of the pseudorandom generator.(random geneartor for the powers)
	STATUS_LAST        DB 255  ; Last message type drawn; 255 forces a refresh.
    STATUS_LAST_SEC    DB 255  ; Last displayed second; 255 forces a refresh.

    ; Contiguous string terminated by '$' for INT 21h/09h.
    HUD_TEXT           DB 'SCORE: '
    SCORE_DIGITS       DB '000'
                       DB '       LIVES: '
    LIFE_DIGIT         DB '3','$'
    MENU_TITLE          DB 'PENGUIN ESCAPE','$'
    MENU_PLEA           DB 'PLEASE, HELP MY MAMA PENGUIN!','$'
    MENU_GOAL           DB 'BREAK THE ICE TO FREE HER!','$'
    MENU_START          DB 'PRESS K TO START','$'
    MENU_CONTROLS       DB 'ARROWS: MOVE   SPACE: SERVE','$'
    SERVE_HINT          DB 'SPACE: SERVE','$'
    SERVE_BLANK         DB '            ','$'
    CATCH_W_TEXT        DB 'CATCH W!    ','$'
    CATCH_D_TEXT        DB 'CATCH D!    ','$'
    WIDE_TEXT           DB 'WIDE: '
    WIDE_DIGITS         DB '15','s   ','$'
    DOUBLE_TEXT         DB 'DOUBLE: '
    DOUBLE_DIGITS       DB '15','s ','$'
    POWER_W_GLYPH       DB '10001','10001','10101','10101','01010';forma la w de nuestro poder
    POWER_D_GLYPH       DB '11100','10010','10010','10010','11100'
    MENU_EXIT           DB 'ESC TO EXIT','$'
    MENU_POWERS         DB 'CATCH W: WIDE / D: DOUBLE','$'
    WIN_TEXT            DB 'MAMA PENGUIN IS FREE!','$'
    LOSE_TEXT           DB 'GAME OVER','$'
    WIN_SUBTEXT         DB 'THANK YOU FOR SAVING MY MAMA!','$'
    LOSE_SUBTEXT        DB 'MAMA PENGUIN STILL NEEDS YOU!','$'
    END_RESTART         DB 'PRESS R TO PLAY AGAIN','$'
    END_MENU            DB 'PRESS M FOR MENU','$'
    END_EXIT            DB 'PRESS ESC TO EXIT','$'
    FINAL_SCORE_TEXT   DB 'FINAL SCORE: '
    FINAL_SCORE_DIGITS DB '000','$'

    ; 15x13 sprite based on the reference drawing.
    ; 0=black/background, 1=cyan, 2=magenta, 3=white.
    ; Cyan outline distinguishes the black body from the background.
    ; Each cell is drawn as a 7x7-pixel square.
    BABY_X             EQU 107; coordinate x of baby penguin
    BABY_Y             EQU 40; coordinate y of baby penguin
    BABY_COLS          EQU 15; quantity of matrix columns
    BABY_ROWS          EQU 13; quantity of matrix rows
    BABY_SCALE         EQU 7
    BABY_SPRITE LABEL BYTE; directive of baby penguin; LABEL asigne a name of memory position
                       DB '000001111100000'
                       DB '000010000010000'
                       DB '000100000001000'
                       DB '001003333300100'
                       DB '001033333330100'
                       DB '001030323030100'
                       DB '001013222310100'
                       DB '010013333310010'
                       DB '100033333330001'
                       DB '011033333330110'
                       DB '000103333301000'
                       DB '000220000022000'
                       DB '000001111100000'

    ; Mother in profile: 2 frames per direction, 15x13 cells.
    ; Scale 2: 30x26 visible pixels, with 2 padding pixels.
    ; Each row uses 8 bytes: 4 CGA pixels per byte.
    ; Left-facing sprites mirror the right-facing sprites.
    MAMA_X              DW 20  ; Profile sprite X coordinate, a multiple of 4.
    MAMA_DIR            DW 4  ; Signed horizontal step.(move +4 or -4)
    MAMA_LAST           DW 0  ; Time reference for the last movement.
    MAMA_FRAME          DB 0    ; 0=first step, 1=second step.
    MAMA_FRAME_LAST     DW 0    ; Last frame change.
    MAMA_FRAME_TICKS    EQU 4   ; 4 BIOS ticks ~220 ms (4.55 changes/s).
    CAGE_OPEN           DB 0  ; 1 skips the last cage bar.
    MAMA_MIN            EQU 20; left limit
    MAMA_MAX            EQU 204; right limit during game
    CAGE_RIGHT          EQU 240; last cage of the jail(carel)
    BABY_HUD_X          EQU 276; baby penguin position
    MAMA_EXIT_X         EQU BABY_HUD_X - 28 ; Contact between sprite bounding boxes.
    MAMA_Y              EQU 20
    MAMA_HEIGHT         EQU 26
    MAMA_RIGHT_1 LABEL BYTE
                        DB 000h,000h,005h,055h,050h,000h,000h,000h ; 000001111000000
                        DB 000h,000h,050h,000h,005h,000h,000h,000h ; 000010000100000
                        DB 000h,005h,000h,000h,000h,050h,000h,000h ; 000100000010000
                        DB 000h,005h,000h,00Fh,0FFh,0F5h,000h,000h ; 000100033331000
                        DB 000h,005h,000h,00Fh,00Fh,0FAh,0AAh,000h ; 000100030332220
                        DB 000h,005h,000h,000h,0FFh,05Ah,0A0h,000h ; 000100003312200
                        DB 000h,005h,000h,000h,00Fh,0F5h,000h,000h ; 000100000331000
                        DB 000h,050h,000h,000h,00Fh,0FFh,050h,000h ; 001000000333100
                        DB 000h,050h,005h,000h,00Fh,0FFh,050h,000h ; 001001000333100
                        DB 005h,000h,005h,000h,0FFh,0FFh,050h,000h ; 010001003333100
                        DB 005h,050h,000h,055h,0FFh,0F5h,000h,000h ; 011000113331000
                        DB 000h,005h,050h,000h,005h,050h,000h,000h ; 000110000110000
                        DB 000h,000h,00Ah,0AAh,00Ah,0AAh,000h,000h ; 000002220222000

    MAMA_RIGHT_2 LABEL BYTE
                        DB 000h,000h,005h,055h,050h,000h,000h,000h ; 000001111000000
                        DB 000h,000h,050h,000h,005h,000h,000h,000h ; 000010000100000
                        DB 000h,005h,000h,000h,000h,050h,000h,000h ; 000100000010000
                        DB 000h,005h,000h,00Fh,0FFh,0F5h,000h,000h ; 000100033331000
                        DB 000h,005h,000h,00Fh,00Fh,0FAh,0AAh,000h ; 000100030332220
                        DB 000h,005h,000h,000h,0FFh,05Ah,0A0h,000h ; 000100003312200
                        DB 000h,005h,000h,000h,00Fh,0F5h,000h,000h ; 000100000331000
                        DB 000h,050h,000h,000h,00Fh,0FFh,050h,000h ; 001000000333100
                        DB 000h,050h,000h,050h,00Fh,0FFh,050h,000h ; 001000100333100
                        DB 005h,000h,005h,000h,0FFh,0FFh,050h,000h ; 010001003333100
                        DB 005h,050h,055h,000h,0FFh,0F5h,000h,000h ; 011011003331000
                        DB 000h,005h,050h,000h,005h,050h,000h,000h ; 000110000110000
                        DB 000h,00Ah,0AAh,00Ah,0A0h,000h,000h,000h ; 000222022000000

    MAMA_LEFT_1 LABEL BYTE
                        DB 000h,000h,000h,055h,055h,000h,000h,000h ; 000000111100000
                        DB 000h,000h,005h,000h,000h,050h,000h,000h ; 000001000010000
                        DB 000h,000h,050h,000h,000h,005h,000h,000h ; 000010000001000
                        DB 000h,005h,0FFh,0FFh,000h,005h,000h,000h ; 000133330001000
                        DB 00Ah,0AAh,0FFh,00Fh,000h,005h,000h,000h ; 022233030001000
                        DB 000h,0AAh,05Fh,0F0h,000h,005h,000h,000h ; 002213300001000
                        DB 000h,005h,0FFh,000h,000h,005h,000h,000h ; 000133000001000
                        DB 000h,05Fh,0FFh,000h,000h,000h,050h,000h ; 001333000000100
                        DB 000h,05Fh,0FFh,000h,005h,000h,050h,000h ; 001333000100100
                        DB 000h,05Fh,0FFh,0F0h,005h,000h,005h,000h ; 001333300100010
                        DB 000h,005h,0FFh,0F5h,050h,000h,055h,000h ; 000133311000110
                        DB 000h,000h,055h,000h,000h,055h,000h,000h ; 000011000011000
                        DB 000h,00Ah,0AAh,00Ah,0AAh,000h,000h,000h ; 000222022200000

    MAMA_LEFT_2 LABEL BYTE
                        DB 000h,000h,000h,055h,055h,000h,000h,000h ; 000000111100000
                        DB 000h,000h,005h,000h,000h,050h,000h,000h ; 000001000010000
                        DB 000h,000h,050h,000h,000h,005h,000h,000h ; 000010000001000
                        DB 000h,005h,0FFh,0FFh,000h,005h,000h,000h ; 000133330001000
                        DB 00Ah,0AAh,0FFh,00Fh,000h,005h,000h,000h ; 022233030001000
                        DB 000h,0AAh,05Fh,0F0h,000h,005h,000h,000h ; 002213300001000
                        DB 000h,005h,0FFh,000h,000h,005h,000h,000h ; 000133000001000
                        DB 000h,05Fh,0FFh,000h,000h,000h,050h,000h ; 001333000000100
                        DB 000h,05Fh,0FFh,000h,050h,000h,050h,000h ; 001333001000100
                        DB 000h,05Fh,0FFh,0F0h,005h,000h,005h,000h ; 001333300100010
                        DB 000h,005h,0FFh,0F0h,005h,050h,055h,000h ; 000133300110110
                        DB 000h,000h,055h,000h,000h,055h,000h,000h ; 000011000011000
                        DB 000h,000h,000h,0AAh,00Ah,0AAh,000h,000h ; 000000220222000

    ; Baby in the playfield: 4 expressions, increasing priority.
    ; Expressions last for BIOS clock ticks, not game frames.
    MOOD_WORRIED        EQU 0
    MOOD_HAPPY          EQU 1
    MOOD_SURPRISE       EQU 2
    MOOD_SAD            EQU 3
    BABY_MOOD           DB MOOD_WORRIED  ; Current expression; higher value means higher priority.
    BABY_MOOD_START     DW 0  ; Tick when the expression began.
    BABY_MOOD_DURATION  DW 0  ; Duration in BIOS ticks.
    BABY_HUD_WORRIED LABEL BYTE
                        DB 000h,000h,005h,055h,055h,000h,000h,000h ; 000001111100000
                        DB 000h,005h,050h,000h,000h,055h,000h,000h ; 000110000011000
                        DB 000h,050h,000h,000h,000h,000h,050h,000h ; 001000000000100
                        DB 005h,000h,0FFh,000h,00Fh,0F0h,005h,000h ; 010033000330010
                        DB 005h,00Fh,00Fh,0FFh,0FFh,00Fh,005h,000h ; 010303333303010
                        DB 005h,00Fh,0F0h,0FFh,0F0h,0FFh,005h,000h ; 010330333033010
                        DB 005h,00Fh,0FFh,0AAh,0AFh,0FFh,005h,000h ; 010333222333010
                        DB 055h,00Fh,05Fh,0FFh,0FFh,05Fh,005h,050h ; 110313333313011
                        DB 050h,00Fh,0FFh,0FFh,0FFh,0FFh,000h,050h ; 100333333333001
                        DB 005h,05Fh,0FFh,0FFh,0FFh,0FFh,055h,000h ; 011333333333110
                        DB 000h,050h,0FFh,0FFh,0FFh,0F0h,050h,000h ; 001033333330100
                        DB 000h,005h,000h,000h,000h,005h,000h,000h ; 000100000001000
                        DB 000h,00Ah,0AAh,055h,05Ah,0AAh,000h,000h ; 000222111222000

    BABY_HUD_HAPPY LABEL BYTE
                        DB 000h,000h,005h,055h,055h,000h,000h,000h ; 000001111100000
                        DB 000h,005h,050h,000h,000h,055h,000h,000h ; 000110000011000
                        DB 000h,050h,000h,000h,000h,000h,050h,000h ; 001000000000100
                        DB 005h,000h,0FFh,000h,00Fh,0F0h,005h,000h ; 010033000330010
                        DB 005h,00Fh,00Fh,0FFh,0FFh,00Fh,005h,000h ; 010303333303010
                        DB 005h,000h,0F0h,0FFh,0F0h,0F0h,005h,000h ; 010030333030010
                        DB 005h,00Fh,0FFh,0AAh,0AFh,0FFh,005h,000h ; 010333222333010
                        DB 055h,00Fh,0FFh,0FFh,0FFh,0FFh,005h,050h ; 110333333333011
                        DB 050h,00Fh,0FFh,0FFh,0FFh,0FFh,000h,050h ; 100333333333001
                        DB 005h,05Fh,0FFh,0FFh,0FFh,0FFh,055h,000h ; 011333333333110
                        DB 000h,050h,0FFh,0FFh,0FFh,0F0h,050h,000h ; 001033333330100
                        DB 000h,005h,000h,000h,000h,005h,000h,000h ; 000100000001000
                        DB 000h,00Ah,0AAh,055h,05Ah,0AAh,000h,000h ; 000222111222000

    BABY_HUD_SURPRISE LABEL BYTE
                        DB 000h,000h,005h,055h,055h,000h,000h,000h ; 000001111100000
                        DB 000h,005h,050h,000h,000h,055h,000h,000h ; 000110000011000
                        DB 000h,050h,000h,000h,000h,000h,050h,000h ; 001000000000100
                        DB 005h,000h,0FFh,000h,00Fh,0F0h,005h,000h ; 010033000330010
                        DB 005h,00Fh,000h,0FFh,0F0h,00Fh,005h,000h ; 010300333003010
                        DB 005h,00Fh,000h,0FFh,0F0h,00Fh,005h,000h ; 010300333003010
                        DB 005h,00Fh,0FFh,0A0h,0AFh,0FFh,005h,000h ; 010333202333010
                        DB 055h,00Fh,0FFh,0AAh,0AFh,0FFh,005h,050h ; 110333222333011
                        DB 050h,00Fh,0FFh,0FFh,0FFh,0FFh,000h,050h ; 100333333333001
                        DB 005h,05Fh,0FFh,0FFh,0FFh,0FFh,055h,000h ; 011333333333110
                        DB 000h,050h,0FFh,0FFh,0FFh,0F0h,050h,000h ; 001033333330100
                        DB 000h,005h,000h,000h,000h,005h,000h,000h ; 000100000001000
                        DB 000h,00Ah,0AAh,055h,05Ah,0AAh,000h,000h ; 000222111222000

    BABY_HUD_SAD LABEL BYTE
                        DB 000h,000h,005h,055h,055h,000h,000h,000h ; 000001111100000
                        DB 000h,005h,050h,000h,000h,055h,000h,000h ; 000110000011000
                        DB 000h,050h,000h,000h,000h,000h,050h,000h ; 001000000000100
                        DB 005h,000h,0FFh,000h,00Fh,0F0h,005h,000h ; 010033000330010
                        DB 005h,00Fh,00Fh,0FFh,0FFh,00Fh,005h,000h ; 010303333303010
                        DB 005h,00Fh,0F0h,0FFh,0F0h,0FFh,005h,000h ; 010330333033010
                        DB 005h,00Fh,05Fh,0AAh,0AFh,05Fh,005h,000h ; 010313222313010
                        DB 055h,00Fh,05Fh,0FFh,0FFh,05Fh,005h,050h ; 110313333313011
                        DB 050h,005h,0FFh,0FFh,0FFh,0F5h,000h,050h ; 100133333331001
                        DB 005h,05Fh,0FFh,0FFh,0FFh,0FFh,055h,000h ; 011333333333110
                        DB 000h,050h,0FFh,0FFh,0FFh,0F0h,050h,000h ; 001033333330100
                        DB 000h,005h,000h,000h,000h,005h,000h,000h ; 000100000001000
                        DB 000h,00Ah,0AAh,055h,05Ah,0AAh,000h,000h ; 000222111222000

    ; Final front-facing artwork: same family, different scales.
    HAPPY_PAIR_SPRITE LABEL BYTE
                        DB '000001111100000'
                        DB '000110000011000'
                        DB '001000000000100'
                        DB '010033000330010'
                        DB '010303333303010'
                        DB '010030333030010'
                        DB '010333222333010'
                        DB '110333333333011'
                        DB '100333333333001'
                        DB '011333333333110'
                        DB '001033333330100'
                        DB '000100000001000'
                        DB '000222111222000'

    ; PC Speaker: PIT channel 2, nonblocking timer.
    SOUND_ACTIVE        DB 0  ; 1 if a tone is playing.
    SOUND_START         DW 0  ; Tick when the tone began.
    SOUND_DURATION      DW 0  ; Requested duration in BIOS ticks.
    TONE_BOUNCE         EQU 1705  ; approx. 700 Hz
    TONE_ICE            EQU 994   ; approx. 1200 Hz
    TONE_LOSS           EQU 4545  ; approx. 262 Hz
    TONE_POWER          EQU 795   ; approx. 1500 Hz
    TONE_WIN            EQU 1193  ; approx. 1000 Hz
DATA ENDS

CODE SEGMENT PARA 'CODE'
    ASSUME CS:CODE, DS:DATA, SS:STACK


    ; ============================================================
    ; 01 - MAIN CONTROL AND GAME LOOP
    ; ============================================================
    ; Contract / guide: MAIN
    ; EXE entry point. DOS initializes SS:SP; DS is loaded with DATA.
    ; Dispatches menu, gameplay, result, and exit using GAME_STATE.
    ; The loop uses DL from INT 21h/2Ch: one update per observed change.
    ; This is not a fixed FPS clock: slow drawing does not recover missed steps.
    ; Frame order: read, update timers, erase, move, draw.
    ; Victory runs RESCUE_MAMA first, then displays the result.
    MAIN PROC FAR; PROC declares the procedure and FAR declares the type 
        MOV AX, DATA; AX is a intermediary register of 2 bytes
        MOV DS, AX; permite the access to DATA variables
        ; Menu state; key input is blocking.
        SHOW_MENU_ENTRY: ; tag to identify the program flow 
            MOV GAME_STATE, STATE_MENU; stablish the sate in 0 
            CALL SOUND_STOP; turn off the speaker
            CALL SHOW_MENU; show the menu 
            CALL WAIT_MENU_KEY; wait the push confirmation to start the game
            CMP GAME_STATE, STATE_PLAY; compare the value of game state, If si equal the game start
            JE NEW_GAME_ENTRY;Jump if are equal and start the game
            JMP EXIT_GAME; exit game

        ; Initialize a complete game and draw the scene and objects.
		; se construye el escenario
        NEW_GAME_ENTRY:
        CALL START_NEW_GAME
        CALL CLEAR_SCREEN
        CALL DRAW_HUD
        CALL DRAW_SERVE_HINT
        CALL DRAW_PLAY_BORDER
        CALL DRAW_CAGE
        CALL DRAW_MAMA_BAND
        CALL DRAW_BRICKS
        MOV AL, 1; use AL those a imput parameter to choose the the color
		;in this case is Cian (00-BLACK; 01-Cian; 10-Magenta; 11-White)
        CALL DRAW_PADDLE
        MOV AL, 3
        CALL DRAW_BALL
		; AH-input; CH-output hours; CL- output minutes; DH-output seconds; DL- outputs hundredths of  asecond
        MOV AH, 2Ch; with the function 2Ch request the time of the system
        INT 21h; interruption of the system
        MOV TIME_AUX, DL

        ; Busy-wait until the DOS hundredths-of-a-second value changes.
		; the function is synchronize with the external devices
		;compare the both times if the same is 1
        CHECK_TIME:
            MOV AH, 2Ch; request the time of the system
            INT 21h; interruption
            CMP DL, TIME_AUX; compare wirh timeaux
            JE CHECK_TIME; jump if equal 
            MOV TIME_AUX, DL

            CALL READ_INPUT;lecture of keyboard input
            CMP GAME_EXIT, 1
            JNE GAME_CONTINUE; jump if not equal 
            JMP EXIT_GAME
        ; Timers and animation before updating physics.
        GAME_CONTINUE:
            CALL SOUND_UPDATE ;verify if the sounds should end
            CALL UPDATE_BABY_MOOD; change the emotions of baby penguin
            CALL UPDATE_MAMA; update the frame of mama pinguin

            ; Erase moving objects before updating positions.
			; put in black 
            MOV AL, 0; 
            CALL DRAW_BALL
            CMP BALL2_ACTIVE, 1
            JNE FRAME_ERASE_DROP; skip deleting of the second ball when its not active
            MOV AL, 0
            CALL DRAW_BALL2
        ; Erase the previous token to avoid trails.
        FRAME_ERASE_DROP:
            CALL ERASE_POWERUP; erase the powerup
            CALL MOVE_PADDLE; erase the previos paddle coordinates and uptade it
            CALL UPDATE_POWER_TIMER; update the power time
            CMP BALL_READY, 0; verify that the ball is launch
            JE FRAME_MOVE_BALL; if is equal jumpo to frame-move-ball with this the ball is moving
            CALL ATTACH_BALL; keep the ball centeres on the platform
            JMP FRAME_AFTER_BALL; updated the frame ball 
        ; Update physics only after the ball has been served.
        FRAME_MOVE_BALL:
            CALL UPDATE_BALLS
        ; Check the state before continuing with power-ups and drawing.
        FRAME_AFTER_BALL:; indicate that finish the update ball

            CMP GAME_STATE, STATE_PLAY; compare between the state game with the game status
            JNE SHOW_RESULT; if the game is not active , jump to the results
            CALL MOVE_POWERUP; move the powerup and check if it is capture
            CALL DRAW_SERVE_HINT; update the messsage of information about powers

            MOV AL, 1; select the cian color
            CALL DRAW_PADDLE; draw the plataform in the actual position
            CALL DRAW_POWERUP; draw the powerup, If it is exist 
            MOV AL, 3; select hte white color 
            CALL DRAW_BALL; draw the ball
            CMP BALL2_ACTIVE, 1; check if the ball 2 is active
            JNE FRAME_DONE; if is different; jump to the final cycle
            MOV AL, 2           ; Additional magenta ball.
            CALL DRAW_BALL2; draw ball 2 with magenta
        ; Return to the clock check; this is not a recursive call.
        FRAME_DONE:; final update cycle 
            JMP CHECK_TIME ; check the time to start another game cycle

        ; Victory first runs the rescue sequence.
        SHOW_RESULT:
            CMP GAME_STATE, STATE_WIN;check if the player win 
            JNE RESULT_SCREEN; if he not win, jump to the results screen
            CALL RESCUE_MAMA; open the bars,and animate the reunion between the pinguins
        ; Show result and play the final tone.
        RESULT_SCREEN:;game state(R-1; m-0; ESC- 4)
            CALL SHOW_END_SCREEN; write the screen of victory or defeat
            CMP GAME_STATE, STATE_WIN; check if the player win
            JNE RESULT_LOSS_SOUND; if they not equal, jump to the configuration of the defeat sound
            MOV AX, TONE_WIN;take the 1193 divisor to produce a tone of 1000 Hz 
            MOV BX, 5; duration of the sound
            JMP RESULT_PLAY_SOUND; omit the configuration of defeat sound
        RESULT_LOSS_SOUND:; tag of defeat sound
            MOV AX, TONE_LOSS; take the 4545 divisor to porduce a 262 Hz tone
            MOV BX, 4; duration of the sound
        RESULT_PLAY_SOUND:; tag to reproduce the sound
            CALL SOUND_PLAY; reproduce the sound use AX that divisor and BX that duration
            CALL WAIT_END_KEY; wait the selection of the user(R, M,ESC) and modify game_state
            CMP GAME_STATE, STATE_PLAY;check if the user choose reset
            JNE CHECK_END_MENU; If not choose reset, check if the user wants to back of the menu
            JMP NEW_GAME_ENTRY; start a new game
        CHECK_END_MENU: ; tag to check the option to back of the menu
            CMP GAME_STATE, STATE_MENU; check if the user choose 0 (menu)
            JNE EXIT_GAME; if not choose zero, jump ti the exit 
            JMP SHOW_MENU_ENTRY; return to the main menu

        ; Turn off speaker, restore text mode, and terminate through DOS.
        EXIT_GAME:; configuration of the secuence exit
            CALL SOUND_STOP; turn off the speakers
            MOV GAME_STATE, STATE_EXIT; stablish the game state in 4
            MOV AX, 0003h; prepare the BIOS to restore the text mode
            INT 10h; execute the video mode
            MOV AX, 4C00h; prepare the DOS service to finish the program
            INT 21h; finish the process, return the control DOS 
    MAIN ENDP

    ; -----------------------------------------------------
    ; BIOS keyboard: poll without blocking and read if a key is available.
    ; -----------------------------------------------------

    ; ============================================================
    ; 02 - INPUT AND MOVEMENT
    ; ============================================================
    ; Contract / guide: READ_INPUT
    ; No parameters. Memory outputs: PADDLE_STEP, BALL_READY, GAME_EXIT.
    ; INT 16h AH=01h checks ZF without removing the key from the buffer.
    ; AH=00h removes the key; AL holds ASCII and AH the scan code.
    ; Processes one key per call; holding an arrow depends on BIOS key repeat.
    READ_INPUT PROC NEAR; start the  keyboard lecture process 
        MOV PADDLE_STEP, 0; restart the request displacement of the plataform(---)
        MOV AH, 01h; select the BIOS keyboard consultation service 
        INT 16h; check if exist a key pending reading
        JZ END_READ_INPUT; if not exist any key pendind( ZF=1), jumpo to the finish process
        MOV AH, 00h ;select the read server of keyboard
		;scan code(ESC,SPACE, ->, <-)
        INT 16h; read and quit the key of the bufer, return the result in ACII in Al y scand mode in AH
        CMP AL, 1Bh; compare with exit
        JE INPUT_EXIT
        CMP AL, 20h          ; SPACE ASCII code.
        JE INPUT_SERVE
        CMP AH, 4Bh; compare with <-
        JE INPUT_LEFT
        CMP AH, 4Dh
        JE INPUT_RIGHT ; compare with ->
        JMP END_READ_INPUT
        INPUT_LEFT:; tag to  configure the left arrow <-
            MOV AX, PADDLE_SPEED; load the velocity of the platform (10)
            NEG AX; convert this value in negative (-10)
            MOV PADDLE_STEP, AX; save the requested shift to the left
            JMP END_READ_INPUT; finish the keyboard lecture
        INPUT_RIGHT: ; tag to  configure the right arrow ->
            MOV AX, PADDLE_SPEED; load the velocity (10)
            MOV PADDLE_STEP, AX; save the request shift to the right
            JMP END_READ_INPUT
        INPUT_SERVE:; tag to configure the bal i nthe paddle
            CMP BALL_READY, 1 ; Check if the ball is waiting to be launched.
            JNE END_READ_INPUT ; If not, ignore SPACE and finish reading the keyboard.
            MOV BALL_READY, 0 ; Allow the ball to move.
            CALL DRAW_SERVE_HINT ; Remove the SPACE message from the screen.
            JMP END_READ_INPUT ; Jump to the end so we do not exit the game.
        INPUT_EXIT: ; Section for the ESC key.
            MOV GAME_EXIT, 1 ; Set the exit flag to 1.
        END_READ_INPUT: ; End of keyboard reading.
        RET ; Return to MAIN.
    READ_INPUT ENDP ; End of the keyboard procedure.

    ; About MOVE_PADDLE
    ; Your gol is to move the platform without allwing it to leave the Screen
	
    MOVE_PADDLE PROC NEAR ; Move the paddle and keep it inside the screen.
        CMP PADDLE_STEP, 0 ; Check if the player wants to move the paddle.
        JE END_MOVE_PADDLE ; If the step is 0, finish the procedure.
        MOV AL, 0 ; Select black to erase the old paddle.
        CALL DRAW_PADDLE ; Draw the old paddle in black to erase it.
        MOV AX, PADDLE_STEP ; Load the step (-10 or +10).
        ADD PADDLE_X, AX ; Add the step to the paddle X position.
        CMP PADDLE_X, 0 ; Check if the paddle X is negative.
        JGE CHECK_PADDLE_RIGHT ; If X is 0 or more, check the right side.
        MOV PADDLE_X, 0 ; Set X to 0 if the paddle goes past the left wall.
        CHECK_PADDLE_RIGHT: ; Check the right side of the screen.
            MOV AX, WINDOW_WIDTH ; Load the screen width (320 pixels).
            SUB AX, PADDLE_WIDTH ; Find the maximum X: 320 - paddle width.
            CMP PADDLE_X, AX ; Compare new left edge against maximum X.
            JLE END_MOVE_PADDLE ; If X <= maximum (signed), no correction is needed.
            MOV PADDLE_X, AX ; Set X to the maximum so the paddle stays inside.
        END_MOVE_PADDLE: ; End of the procedure.
        RET ; Return; MAIN draws the new position.
    MOVE_PADDLE ENDP ; End paddle movement procedure.

    ; -----------------------------------------------------
    ; Movement by axis. On a brick collision, get back
    ; the previous position on that axis and change the sign of its speed.
    ; -----------------------------------------------------
    ; About MOVE_BALL
    ;This procedure contains the physics of a ball. We divide its operation into four parts.
	
	
    MOVE_BALL PROC NEAR ; Move one ball and check its collisions.
        MOV BALL_LOST, 0 ; Clear the loss flag for this update.
        MOV AX, BALL_X ; Read old X before motion.
        MOV BALL_PREVIOUS_X, AX ; Save the old X in case the ball hits a brick.
        MOV AX, BALL_Y ; Read old Y before motion.
        MOV BALL_PREVIOUS_Y, AX ; Save the old Y in case the ball hits a brick.

        ; X axis
        MOV AX, BALL_VELOCITY_X ; Load signed X speed.
        ADD BALL_X, AX ; Move the ball on X only.
        CMP BALL_X, 0 ; Test left wall at X=0, limit of the left wall
        JG CHECK_RIGHT_WALL ; If X > 0 (signed), check right wall.
        MOV BALL_X, 0 ; Put the ball at X = 0.
        NEG BALL_VELOCITY_X ; Reverse horizontal direction.
        CALL SOUND_WALL ; Request a bounce sound.
        JMP CHECK_BRICK_X ; Continue to brick test without checking the other wall.
        CHECK_RIGHT_WALL: ; Right-wall test.
            MOV AX, WINDOW_WIDTH ; Load screen width.
            SUB AX, BALL_SIZE ; Calculate maximum left edge: 320-4=316.
            CMP BALL_X, AX ; Compare ball X with right limit.
            JL CHECK_BRICK_X ; If X < maximum (signed), skip wall comprobation.
            MOV BALL_X, AX ; Put the ball at the right limit.
            NEG BALL_VELOCITY_X ; Reverse horizontal speed.
            CALL SOUND_WALL ; Request a bounce sound.
        CHECK_BRICK_X: ; Horizontal brick test after X motion.
            CALL CHECK_BRICK_COLLISION ; Check if the ball hits a brick; CF = 1 if it does.
            JNC MOVE_BALL_Y ; If CF = 0, continue moving on Y.
            MOV AX, BALL_PREVIOUS_X ; Load the previous X position.
            MOV BALL_X, AX ; Put the ball back at its old X.
            NEG BALL_VELOCITY_X ; Change the sign of X speed to bounce.
            CMP GAME_STATE, STATE_PLAY ; Check whether that brick ended the game.
            JE MOVE_BALL_Y ; If still playing, move Y.
            RET ; Return early after a winning hit.

        ; Y axis
        MOVE_BALL_Y: ; Vertical movement start after horizontal handling.
            MOV AX, BALL_VELOCITY_Y ; Load signed Y speed.
            ADD BALL_Y, AX ; Move Y while keeping updated X.
            MOV AX, PLAY_TOP ; Load upper game area limit (56).
            CMP BALL_Y, AX ; Compare ball top with the upper limit.
            JG CHECK_BRICK_Y ; If Y > limit (signed), skip top-wall bounce.
            MOV BALL_Y, AX ; Put the ball at Y = 56.
            NEG BALL_VELOCITY_Y ; Reverse vertical speed.
            CALL SOUND_WALL ; Request a bounce sound.
        CHECK_BRICK_Y: ; Vertical brick test after Y motion.
            CALL CHECK_BRICK_COLLISION ; Check for a brick hit; CF reports result.
            JNC CHECK_PADDLE ; CF=0: proceed to paddle test.
            MOV AX, BALL_PREVIOUS_Y ; Get back previous Y.
            MOV BALL_Y, AX ; Put the ball back at its old Y.
            NEG BALL_VELOCITY_Y ; Change the sign of Y speed to bounce.
            RET ; Return after the brick hit; skip paddle and bottom tests.

        CHECK_PADDLE: ; Paddle and bottom limit checks.
            CALL CHECK_PADDLE_COLLISION ; Test downward crossing of the paddle and bounce if hit.
            MOV AX, WINDOW_HEIGHT ; Load screen height (200).
            SUB AX, BALL_SIZE ; Find the bottom limit: 200 - 4 = 196.
            CMP BALL_Y, AX ; Compare ball Y with the bottom limit.
            JL END_MOVE_BALL ; If Y < 196 (signed), ball remains in play.
            ; UPDATE_BALLS decides whether a life is actually lost.
            MOV BALL_LOST, 1 ; Mark ball lost; UPDATE_BALLS decides whether a life is lost.
        END_MOVE_BALL: ; Common exit for surviving and lost ball.
        RET ; Return to the ball manager.
    MOVE_BALL ENDP ; End single-ball physics procedure.

    ; -----------------------------------------------------
    ; AABB collision with each active brick.
    ; Output: CF=1 if a brick was destroyed, CF=0 otherwise.
    ; SI=index; BX/DX=position; CX/DI=counters.
    ; Modifies AX,BX,CX,DX,SI,DI.
    ; -----------------------------------------------------

    ; ============================================================
    ; 03 - COLLISIONS, SCORE, AND LIVES
    ; ============================================================
  
    CHECK_BRICK_COLLISION PROC NEAR ; Check if the ball hits any brick.
        ; Avoid checking beyond the grid height.
        MOV AX, BALL_Y ; Read ball top edge.
        CMP AX, BRICK_START_Y + (BRICK_ROWS-1)*BRICK_STEP_Y + BRICK_HEIGHT ; Check the bottom of the last brick row (Y = 97).
        JL BRICK_CHECK_ABOVE ; If above grid bottom, check grid top.
        CLC ; CF=0: no brick overlap possible.
        RET ; Return without checking bricks.
        BRICK_CHECK_ABOVE: ; Check if ball is entirely above the grid.
            ADD AX, BALL_SIZE ; Find the ball bottom: Y + size.
            CMP AX, BRICK_START_Y ; Compare with first brick top (64).
            JG BRICK_SCAN_START ; If bottom > grid top, check bricks.
            CLC ; CF=0: ball is above or just touching grid.
            RET ; Return with no hit.
        BRICK_SCAN_START: ; Start checking the bricks.
            XOR SI, SI ; Start at array index 0.
            MOV DX, BRICK_START_Y ; Start at first row Y=64.
            MOV DI, BRICK_ROWS ; Count three rows.
        BRICK_SCAN_ROW: ; Begin a new grid row.
            MOV BX, BRICK_START_X ; Reset X to first column (10).
            MOV CX, BRICK_COLS ; Count ten columns in this row.
        BRICK_SCAN_COL: ; Inspect current brick.
            CMP BRICKS[SI], 0 ; Check whether brick is already destroyed.
            JE BRICK_SCAN_NEXT ; Skip collision tests for an empty cell.

            ; No collision if the rectangles are separated.
			; check the left side
            MOV AX, BALL_X ; Load ball left edge.
            ADD AX, BALL_SIZE ; Find the ball right side: X + size.(+4)
            CMP AX, BX ; Compare ball right edge with brick left edge.
            JLE BRICK_SCAN_NEXT ; Skip if ball is completely to the left or only touches.
            MOV AX, BX ; Load brick left edge.
            ADD AX, BRICK_WIDTH ; Find the brick right side: X + width.
            CMP BALL_X, AX ; Compare ball left with brick right edge.
            JGE BRICK_SCAN_NEXT ; Skip if ball is completely to the right or only touches.
            MOV AX, BALL_Y ; Load ball top edge.
            ADD AX, BALL_SIZE ; Find the ball bottom: Y + size.
            CMP AX, DX ; Compare ball bottom with brick top.
            JLE BRICK_SCAN_NEXT ; Skip if ball is completely above or only touches.
            MOV AX, DX ; Load brick top edge.
            ADD AX, BRICK_HEIGHT ; Find the brick bottom: Y + height.
            CMP BALL_Y, AX ; Compare ball top with brick bottom.
            JGE BRICK_SCAN_NEXT ; Skip if ball lies completely below or only touches.

            ; All four limit tests pass: an impact occurred.
			;destroy the block
            MOV HIT_INDEX, SI ; Save index for later neighbor cracking.
            MOV HIT_X, BX ; Save the brick X to create a possible power there.
            MOV BRICKS[SI], 0 ; Mark this brick destroyed (state 0).
            DEC REMAINING_BLOCKS ; Subtract one surviving brick.
            ADD SCORE, 10 ; Award ten points.

            ; Erase only the destroyed brick.
            MOV CX, BX ; Load brick X in CX; DX already holds brick Y.
			;because DRAW_RECTANGULE recieve the x coordinates in CX
            MOV SI, BRICK_WIDTH ; Load brick width.
            MOV DI, BRICK_HEIGHT ; Load brick height.
            MOV AL, 0 ; Select black to erase the destroyed brick.
            CALL DRAW_RECTANGLE ; Paint only the destroyed brick area.
            CALL CRACK_NEIGHBORS ; Mark and draw cracks on valid intact neighbors.
            MOV AL, MOOD_HAPPY ; Request happy baby mood.
            CALL SET_BABY_MOOD ; Apply mood if its priority permits.
            CALL DRAW_HUD ; Refresh score and lives on screen.
            MOV AX, TONE_ICE ; Load ice-hit tone divisor.
            MOV BX, 1 ; Set sound duration to one BIOS tick.
            CALL SOUND_PLAY ; Start the ice-hit sound.

            CMP REMAINING_BLOCKS, 0 ; Check if any brick remains.
            JNE BRICK_TRY_POWER ; If some remain, try to generate a power-up.
            MOV GAME_STATE, STATE_WIN ; Set victory state after the last brick.
            JMP BRICK_HIT_RETURN ; Skip power generation on victory.
        BRICK_TRY_POWER: ; Section to create a power-up.
            CALL TRY_SPAWN_POWER ; Try to create a power-up.
        BRICK_HIT_RETURN: ; Common return after a hit.
            STC ; Set CF=1 explicitly, after helper calls.
			; communicate that collision ocurred
            RET ; Return hit result to MOVE_BALL.

        BRICK_SCAN_NEXT: ; Go to the next brick, check if the blocks is destroyed
            INC SI ; Move to next byte in BRICKS.
            ADD BX, BRICK_STEP_X ; Move X by one column spacing. 
			; Add 30 to get the coordinate of the next block
            DEC CX ; Decrease columns remaining.
            JZ BRICK_NEXT_ROW ; If row completed, move to next row.
            JMP BRICK_SCAN_COL ; Otherwise test next brick.
        BRICK_NEXT_ROW: ; Move to next grid row.
            ADD DX, BRICK_STEP_Y ; Move Y by one row spacing.
			; add 12 to DX to get the coordinate y of the next row
            DEC DI ; Decrease rows remaining.
            JZ BRICK_SCAN_END ; If all rows scanned, finish with no hit.
            JMP BRICK_SCAN_ROW ; Start checking the next row.
        BRICK_SCAN_END: ; Return when there is no hit.
            CLC ; Clear CF to report no destroyed brick.
            RET ; Return to procedure that called it.
    CHECK_BRICK_COLLISION ENDP ; End brick collision procedure.

    ; -----------------------------------------------------
    ; Bounce off the top face of the paddle.
    ; The part of the paddle that is hit changes the X speed.
    ; -----------------------------------------------------
    ; About CHECK_PADDLE_COLLISION
    ; detect if the ball hits the platform and determine where it should bounce
    CHECK_PADDLE_COLLISION PROC NEAR ; Test downward crossing and choose bounce direction.
        CMP BALL_VELOCITY_Y, 0		; Test vertical speed: only descending balls can land.
        ; to check if the ball is upper or not 
		JLE PADDLE_MISS ; Skip if VY <= 0 (signed).
		; finish without produce a rebound VY=-3 UP; VY=-3 DOWN
        MOV AX, BALL_PREVIOUS_Y ; Load old ball top.
        ADD AX, BALL_SIZE ; Calculate old bottom edge. (+4)
        CMP AX, PADDLE_Y ; Compare old bottom with paddle top.(184)
        JG PADDLE_MISS ; Skip if ball was already below paddle top.
        MOV AX, BALL_Y ; Load updated ball top.
        ADD AX, BALL_SIZE ; Calculate new bottom edge.
        CMP AX, PADDLE_Y ; Compare new bottom with paddle top.
        JL PADDLE_MISS ; Skip if ball has not reached the paddle.
        MOV AX, BALL_X ; Load ball left edge.
        ADD AX, BALL_SIZE ; Calculate ball right edge.
        CMP AX, PADDLE_X ; Compare with paddle left edge.
        JLE PADDLE_MISS ; Skip if ball is entirely left or only touches.
        MOV AX, PADDLE_X ; Load paddle left edge.
        ADD AX, PADDLE_WIDTH ; Calculate paddle right edge.
        CMP BALL_X, AX ; Compare ball left edge with paddle right edge.
		;if is <=of AX theres not impact
        JGE PADDLE_MISS ; Skip if ball is entirely right or only touches.

        JMP PADDLE_BOUNCE ; All crossing/overlap tests passed: bounce.
		;if not pase PADDLE_MISS
        PADDLE_MISS: ; No collision path.
            RET ; Return without changing the ball direction.
        PADDLE_BOUNCE: ; Bounce start.
        MOV AX, PADDLE_Y ; Load paddle top.
        SUB AX, BALL_SIZE ; Subtract ball height to place it just above paddle.
        MOV BALL_Y, AX ; Put the ball just above the paddle.
        NEG BALL_VELOCITY_Y ; Reverse VY so the ball travels upward.
        MOV AX, TONE_BOUNCE ; Load bounce tone divisor.
        MOV BX, 1 ; Set time to one BIOS tick.
        CALL SOUND_PLAY ; Play bounce tone.

        ; Difference between the ball and paddle centers.
        MOV AX, BALL_X ; Start with ball left edge.
        MOV BX, BALL_SIZE ; Load ball side length.
        SHR BX, 1 ; Divide by two to obtain half the ball width.
        ADD AX, BX ; Calculate ball center X.
        SUB AX, PADDLE_X ; Subtract paddle left edge.
        MOV BX, PADDLE_WIDTH ; Load current paddle width.
        SHR BX, 1 ; Divide by two to obtain half paddle width.
        SUB AX, BX ; AX = ball center minus paddle center.
        CMP AX, -12 ; Check if the ball hits far to the left of center.
        JL PADDLE_FAR_LEFT ; If difference < -12 (signed), use strong left bounce.
        CMP AX, 12 ; Check if the ball hits far to the right of center.
        JG PADDLE_FAR_RIGHT ; If difference > 12 (signed), use strong right bounce.
        CMP AX, 0 ; Compare the distance from the paddle center with 0.
        JL PADDLE_NEAR_LEFT ; If negative, bounce slightly to the left.
        MOV BALL_VELOCITY_X, 1 ; Set VX=+1 for center/right contact.
        JMP NO_PADDLE_COLLISION ; Skip the other speed assignments.
        PADDLE_NEAR_LEFT: ; Gentle left bounce branch.
            MOV BALL_VELOCITY_X, -1 ; Set VX=-1.
            JMP NO_PADDLE_COLLISION ; Skip remaining assignments.
        PADDLE_FAR_LEFT: ; Strong left bounce branch.
            MOV BALL_VELOCITY_X, -3 ; Set VX=-3.
            JMP NO_PADDLE_COLLISION ; Skip remaining assignments.
        PADDLE_FAR_RIGHT: ; Strong right bounce branch.
            MOV BALL_VELOCITY_X, 3 ; Set VX=+3.
        NO_PADDLE_COLLISION: ; Common return after choosing bounce speed.
        RET ; Return to MOVE_BALL.
    CHECK_PADDLE_COLLISION ENDP ; End paddle collision procedure.

    ; About LOSE_LIFE
    ; Cancels powers and subtracts one life. Preserves score and destroyed ice.
    ; With zero lives sets STATE_LOSE; otherwise prepares a new serve.
    LOSE_LIFE PROC NEAR ; Deduct a life, cancel powers and reset serve or end game.
        MOV AL, MOOD_SAD ; Request sad mood after a life loss.
        CALL SET_BABY_MOOD ; Apply sad expression.
        CALL CANCEL_POWER ; Cancel powers and remove extra ball.
        MOV AX, TONE_LOSS ; Load low-pitched loss tone divisor.
        MOV BX, 3 ; Set time to three BIOS ticks.
        CALL SOUND_PLAY ; Start loss tone.
        DEC LIVES ; Deduct exactly one life.
        CALL DRAW_HUD ; Update displayed lives.
        CMP LIVES, 0 ; Check whether lives reached zero.
        JNE LIFE_RESTART ; If lives remain, prepare another serve.
        MOV GAME_STATE, STATE_LOSE ; Set defeat state.
        RET ; Return without resetting ball.
        LIFE_RESTART: ; Lives remain: restart serve only.
            CALL RESET_BALL_POSITION ; Reset ball position and velocities.
            CALL DRAW_SERVE_HINT ; Show the SPACE instruction.
        RET ; Return; retain score and broken bricks.
    LOSE_LIFE ENDP ; End life-loss procedure.

    ; About RESET_BALL_POSITION
    ; Resets serve and initial velocities (+3,-3).
    ; Does not reset score or bricks; calls ATTACH_BALL.
    RESET_BALL_POSITION PROC NEAR ; Restore launch state and initial speed.
        MOV BALL_READY, 1 ; Set wait-for-serve flag.
        MOV BALL_LOST, 0 ; Clear loss flag for the next ball.
        MOV BALL_VELOCITY_X, 3 ; Restore initial VX=+3.
        MOV BALL_VELOCITY_Y, -3 ; Restore initial VY=-3.
        CALL ATTACH_BALL ; Place the ball above the current paddle.
        RET ; Return without changing score or bricks.
    RESET_BALL_POSITION ENDP ; End serve reset procedure.

    ; Center the ball on the paddle while waiting for serve.
    ; X = PADDLE_X + (PADDLE_WIDTH - BALL_SIZE) / 2
    ; Y = PADDLE_Y - BALL_SIZE
    ; About ATTACH_BALL
    ; Updates X/Y and their previous copies. SHR divides the positive width by two.
    ; The ball is centered and BALL_SIZE above the paddle.
    ATTACH_BALL PROC NEAR ; Center the waiting ball above the paddle.
        MOV AX, PADDLE_WIDTH ; Load current paddle width.(AX=48)
        SUB AX, BALL_SIZE ; Subtract ball width to find available centering space.(48-4=44)
        SHR AX, 1 ; Divide by two (unsigned logical shift).AX=44/2=22 to center in the middle
        ADD AX, PADDLE_X ; Add paddle left edge to get centered ball X.
        MOV BALL_X, AX ; Store current ball X.
        MOV BALL_PREVIOUS_X, AX ; Match previous X to avoid stale collision data.
        MOV AX, PADDLE_Y ; Load paddle top Y. (AX=184)
        SUB AX, BALL_SIZE ; Subtract ball height to position it above paddle.(AX=184-4=180)
        MOV BALL_Y, AX ; Store current ball Y.
        MOV BALL_PREVIOUS_Y, AX ; Match previous Y to current Y.
        RET ; Return; ball remains waiting until SPACE.
    ATTACH_BALL ENDP ; End attachment procedure.

    ; Serve/power status: 12 characters (columns 27-38).
    ; Only rewritten when the message or seconds change.

    ; ============================================================
    ; 04 - HUD AND SCENE DRAWING
    ; ============================================================
    ; About DRAW_SERVE_HINT
    ; It is responsible for displaying the launch message, warning that a power is falling, and showing the remaining seconds of an active power.
    
	
	DRAW_SERVE_HINT PROC NEAR ; Refresh serve or power status only when changed.
        XOR BX, BX ; Clear BX; BL=0 means blank status by default.
        CMP BALL_READY, 1 ; Check whether serve is pending.
        JNE STATUS_CHECK_DROP ; If not waiting, look for a falling power-up.
        MOV BL, 1 ; Select status 1: SPACE to serve.(SPACE: SERVE)
        JMP STATUS_COMPARE ; Skip lower-priority status checks. Check if we need to change the message
    STATUS_CHECK_DROP: ; Check for a falling power power-up.
        CMP POWER_DROP, POWER_NONE ; Compare power-up type with zero.
        JE STATUS_CHECK_ACTIVE ; If none is falling, check active effect.
        MOV BL, POWER_DROP ; Load power-up type (1=W or 2=D).
        INC BL ; Map power-up type to status 2 or 3.
        JMP STATUS_COMPARE ; Skip active-power status selection.
    STATUS_CHECK_ACTIVE: ; Check whether a power effect is active.
        CMP POWER_ACTIVE, POWER_NONE ; Compare active type with zero.
        JE STATUS_COMPARE ; If none, keep blank status.
        MOV BL, POWER_ACTIVE ; Load active power type.(1 or 2)
        ADD BL, 3 ; Map active type to status 4 or 5, to difference the active power with the pawers that are falling
    STATUS_COMPARE: ; Compare chosen status and displayed timer.
        CMP BL, STATUS_LAST ; Compare new status to cached status.
        JNE STATUS_REFRESH ; Refresh when message type changes.
        MOV AL, POWER_SECONDS ; Load current displayed seconds.
        CMP AL, STATUS_LAST_SEC ; Compare with cached seconds.
        JNE STATUS_REFRESH ; Refresh when seconds change.
        RET ; No visible change: return without drawing.
    STATUS_REFRESH: ; Update the message on the screen.
        MOV STATUS_LAST, BL ; Cache new status code.
        MOV AL, POWER_SECONDS ; Load timer for ASCII conversion.
        MOV STATUS_LAST_SEC, AL ; Cache new timer value.
        ; Convert seconds (0..15) to two ASCII characters.
        XOR AH, AH ; Clear high byte so AX holds the unsigned seconds.
        MOV DL, 10 ; Set divisor to ten.
        DIV DL ; AL=seconds/10; AH=seconds modulo 10.
        ADD AL, '0' ; Convert tens to ASCII.
        ADD AH, '0' ; Convert units to ASCII.
        MOV BYTE PTR WIDE_DIGITS, AL ; Update W timer tens digit. BYTE PTR means that Whe are working with operation(8 bits)
        MOV BYTE PTR WIDE_DIGITS+1, AH ; Update W timer units digit.
        MOV BYTE PTR DOUBLE_DIGITS, AL ; Update D timer tens digit.
        MOV BYTE PTR DOUBLE_DIGITS+1, AH ; Update D timer units digit.
        MOV DX, 001Bh ; Set text position: row 0, column 27.
        CALL SET_CURSOR ; Position BIOS cursor.
        MOV DX, OFFSET SERVE_BLANK ; Default to blank text to erase stale status.
		; in DX direction the memory address of the space string like default option
        CMP STATUS_LAST, 1 ; Check for serve status 1.
        JNE STATUS_NOT_SERVE ; If not, test falling W status. 
        MOV DX, OFFSET SERVE_HINT ; Point DX to SPACE: SERVE text. (SPACE: SERVE)
        JMP STATUS_PRINT ; Jump to print the selected message.
    STATUS_NOT_SERVE: ; Next status test. Check if power W is falling
        CMP STATUS_LAST, 2 ; Check for falling W status 2.
        JNE STATUS_NOT_W_DROP ; If not, test falling D status.
        MOV DX, OFFSET CATCH_W_TEXT ; Point DX to CATCH W text.
        JMP STATUS_PRINT ; Print chosen message.
    STATUS_NOT_W_DROP: ; Next status test. Check if power D is falling
        CMP STATUS_LAST, 3 ; Check for falling D status 3.
        JNE STATUS_NOT_D_DROP ; If not, test active W status.
        MOV DX, OFFSET CATCH_D_TEXT ; Point DX to CATCH D text.
        JMP STATUS_PRINT ; Print chosen message.
    STATUS_NOT_D_DROP: ; Next status test. check if power W is active
        CMP STATUS_LAST, 4 ; Check for active W status 4.
        JNE STATUS_NOT_W_ACTIVE ; If not, test active D status.
        MOV DX, OFFSET WIDE_TEXT ; Point DX to WIDE timer string.
        JMP STATUS_PRINT ; Print chosen message.
    STATUS_NOT_W_ACTIVE: ; Final status test.
        CMP STATUS_LAST, 5 ; Check for active D status 5.
        JNE STATUS_PRINT ; If not, retain blank default.
        MOV DX, OFFSET DOUBLE_TEXT ; Point DX to DOUBLE timer string.
    STATUS_PRINT: ; Common status printing point.
        CALL PRINT_TEXT ; Print chosen dollar-terminated string.
        RET ; Return after HUD refresh.
    DRAW_SERVE_HINT ENDP ; End status procedure.

    ; -----------------------------------------------------
    ; Draw fixed scene once at the start.
    ; -----------------------------------------------------
    ; About DRAW_PLAY_BORDER
    ; Draws the cyan line at Y=PLAY_TOP-1. Separates HUD and physics.
    DRAW_PLAY_BORDER PROC NEAR ; Draw the cyan separator above the game area.
        MOV CX, 0 ; Load X=0, the left screen edge.
        MOV DX, PLAY_TOP ; Load DX with upper physics limit (56).
        DEC DX ; Decrement DX by one (CF unchanged).(55)
        MOV SI, WINDOW_WIDTH ; Load SI with screen width (320).
        MOV DI, 1 ; Set separator height to one pixel.
        MOV AL, 1 ; Select cyan drawing color.
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        RET ; Return to the next instruction after CALL.
    DRAW_PLAY_BORDER ENDP ; End DRAW_PLAY_BORDER procedure.

    ; About DRAW_BRICKS
    ; BP counts rows, DI columns, BX/DX go through positions.
    ; This procedure draws all 30 ice blocks when starting a game.
	
    DRAW_BRICKS PROC NEAR ; Draw all bricks at their initial grid positions.
        MOV BP, BRICK_ROWS ; Load BP with number of brick rows (3).
        MOV DX, BRICK_START_Y ; Load DX with first brick Y (64). Vetical position of first row
        DRAW_BRICKS_ROW: ; Start a new brick row
            MOV BX, BRICK_START_X ; Load BX with first brick X (10).horizontal position of first block
            MOV DI, BRICK_COLS ; Load DI with number of columns (10), to count the pending columns
        DRAW_BRICKS_COL: ; Draw next brick in the current row. Draws the blocks
            CALL DRAW_ICE_BRICK ; Paint one cyan brick with white highlights.
            ADD BX, BRICK_STEP_X ; Add column spacing (30) to BX, the next block is in 30+ position
            DEC DI ; Decrement DI by one (CF unchanged), decremend the number of pending columns
            JNZ DRAW_BRICKS_COL ; Jump to DRAW_BRICKS_COL if ZF=0 (not zero).
            ADD DX, BRICK_STEP_Y ; Add row spacing (12) to DX.
            DEC BP ; Decrement BP by one (CF unchanged).
            JNZ DRAW_BRICKS_ROW ; Jump to DRAW_BRICKS_ROW if ZF=0 (not zero).
        RET ; Return to the next instruction after CALL.
    DRAW_BRICKS ENDP ; End DRAW_BRICKS procedure.

    ; Input BX=x, DX=y. Preserves counters and coordinates.
    ; About DRAW_ICE_BRICK
    ; Input BX=X, DX=Y; DI is saved because it counts columns in the procedure that called it.
    ; Paints cyan and then two white edges to give an ice-like appearance.
    ; Does not change the BRICKS array state.
    DRAW_ICE_BRICK PROC NEAR ; Paint one cyan brick with white highlights.
	;for the appearance of ice 
        PUSH DI ; Save DI on the stack.
        MOV CX, BX ; Load brick left edge in CX for drawing.
        MOV SI, BRICK_WIDTH ; Load SI with brick width (27).
        MOV DI, BRICK_HEIGHT ; Load DI with brick height (9).
        MOV AL, 1 ; Select cyan drawing color.
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        ; Draw white borders.
        MOV DI, 1 ; Set top highlight height to one pixel.
        MOV AL, 3 ; Select white drawing color.
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        ; White highlight on the left edge.
        MOV SI, 1 ; Set left highlight width to one pixel.
        MOV DI, BRICK_HEIGHT ; Load DI with brick height (9).
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        POP DI ; Get DI back from the stack. Recover the columns counter
        RET ; Return to the next instruction after CALL.
    DRAW_ICE_BRICK ENDP ; End DRAW_ICE_BRICK procedure.

    ; -----------------------------------------------------
    ; HUD: convert score to three ASCII digits.
    ; DIV BX divides DX:AX by BX: AX=division result, DX=remainder.
    ; -----------------------------------------------------
    ; About DRAW_HUD
    ; Converts SCORE into three characters from right to left using DIV BX.
    ; Clears DX before dividing the unsigned DX:AX value.
    ; Updates both SCORE_DIGITS and FINAL_SCORE_DIGITS; LIVES is one digit.
    ; Prints HUD_TEXT at row 0, column 0.
    DRAW_HUD PROC NEAR ; Convert score and lives to ASCII and print the HUD.
        MOV AX, SCORE ; Load numeric score for decimal conversion.
        MOV BX, 10 ; Use divisor ten to extract digits.
		;OFFSET returns the memory adress(offset) wherea a variable is stored
        MOV SI, OFFSET SCORE_DIGITS ; Point SI to start of HUD score characters.
        ADD SI, 2 ; Move SI to the rightmost digit, target the last of the three characters
        MOV DI, OFFSET FINAL_SCORE_DIGITS ; Point DI to final score characters.
        ADD DI, 2 ; Move DI to the rightmost digit.
        MOV CX, 3 ; Convert exactly three digits.
        HUD_DIGIT_LOOP: ; Digit extraction loop (right to left).
            XOR DX, DX ; Clear high half of unsigned dividend DX:AX.
            DIV BX ; Divide by 10: AX = result, DX = remainder.
            ADD DL, '0' ; Convert remainder digit to ASCII.
			; saves the contents of DL in memory located at that address
            MOV [SI], DL ; Write digit into HUD score string.
			; The square brackets indicate that we are accesing the contents of the memory
            MOV [DI], DL ; Write same digit into final score string.
            DEC DI ; Move final-score address one character left.
            DEC SI ; Move HUD-score address one character left.
            LOOP HUD_DIGIT_LOOP ; Decrement CX and repeat until three digits written.
        MOV AL, LIVES ; Read numeric lives count.
        ADD AL, '0' ; Convert life count to ASCII.
        MOV LIFE_DIGIT, AL ; Store the display character.

        ; Row 0, column 0. DH=0 AND DL=0
        XOR DX, DX ; Clear DX to zero (ZF=1; CF=OF=0).
        CALL SET_CURSOR ; Set BIOS text cursor using DH=row and DL=column.
        MOV DX, OFFSET HUD_TEXT ; Load the address of HUD_TEXT into DX.
        CALL PRINT_TEXT ; Print the DOS string at DS:DX up to its dollar terminator.
        RET ; Return to the next instruction after CALL.
    DRAW_HUD ENDP ; End DRAW_HUD procedure.

    ; DH=row, DL=column in the CGA text grid.
    ; About SET_CURSOR
    ; Input DH=row, DL=column; BH=0 selects the video page.
    ; INT 10h/AH=02h positions the text cursor.
    SET_CURSOR PROC NEAR ; Set BIOS text cursor using DH=row and DL=column.
        MOV AH, 02h ; Select BIOS set-cursor service (02h).
        MOV BH, 0 ; Select video page 0.
        INT 10h ; Set text cursor at DH=row, DL=column, BH=page. Run video interrupt
        RET ; Return to the next instruction after CALL.
    SET_CURSOR ENDP ; End SET_CURSOR procedure.

    ; DS:DX points to a '$'-terminated string.
    ; About PRINT_TEXT
    ; Input DS:DX points to $-terminated text. Does not print the delimiter.
    ; INT 21h/AH=09h uses DOS standard result, here the screen.
    PRINT_TEXT PROC NEAR ; Print the DOS string at DS:DX up to its dollar terminator.
        MOV AH, 09h ; Select DOS print-string service (09h).
        INT 21h ; Print dollar-terminated string at DS:DX (AH=09h).
        RET ; Return to the next instruction after CALL.
    PRINT_TEXT ENDP ; End PRINT_TEXT procedure.

    ; -----------------------------------------------------
    ; Start menu: 40-column text and enlarged sprite.
    ; Keyboard blocks here because gameplay has not started.
    ; -----------------------------------------------------

    ; ============================================================
    ; 05 - MENU, RESTART, AND END SCREENS
    ; ============================================================
    ; About SHOW_MENU
    ; Clears screen, positions messages, and draws the enlarged baby.
    ; Text coordinates are encoded as DH:DL (row:column).
    SHOW_MENU PROC NEAR ; Clear screen and display title, baby and controls.
        CALL CLEAR_SCREEN ; Set CGA mode and choose the four-color palette.
        MOV DX, 010Dh ; Prepare cursor row 1, column 13 in DH:DL.
        CALL SET_CURSOR ; Set BIOS text cursor using DH=row and DL=column.
		;load the text PENGUIN SCAPE
        MOV DX, OFFSET MENU_TITLE ; Load the address of MENU_TITLE into DX.
        CALL PRINT_TEXT ; Print the DOS string at DS:DX up to its dollar terminator.
        MOV DX, 0305h ; Prepare cursor row 3, column 5 in DH:DL.
        CALL SET_CURSOR ; Set BIOS text cursor using DH=row and DL=column.
        MOV DX, OFFSET MENU_PLEA ; Load the address of MENU_PLEA into DX.
        CALL PRINT_TEXT ; Print the DOS string at DS:DX up to its dollar terminator.
        CALL DRAW_BABY_PENGUIN ; Draw the enlarged ASCII baby sprite.
        MOV DX, 1107h ; Prepare cursor row 17, column 7 in DH:DL.
        CALL SET_CURSOR ; Set BIOS text cursor using DH=row and DL=column.
        MOV DX, OFFSET MENU_GOAL ; Load the address of MENU_GOAL into DX.
        CALL PRINT_TEXT ; Print the DOS string at DS:DX up to its dollar terminator.
        MOV DX, 130Ch ; Prepare cursor row 19, column 12 in DH:DL.
        CALL SET_CURSOR ; Set BIOS text cursor using DH=row and DL=column.
        MOV DX, OFFSET MENU_START ; Load the address of MENU_START into DX.
        CALL PRINT_TEXT ; Print the DOS string at DS:DX up to its dollar terminator.
        MOV DX, 1506h ; Prepare cursor row 21, column 6 in DH:DL.
        CALL SET_CURSOR ; Set BIOS text cursor using DH=row and DL=column.
        MOV DX, OFFSET MENU_CONTROLS ; Load the address of MENU_CONTROLS into DX.
        CALL PRINT_TEXT ; Print the DOS string at DS:DX up to its dollar terminator.
        MOV DX, 1607h ; Prepare cursor row 22, column 7 in DH:DL.
        CALL SET_CURSOR ; Set BIOS text cursor using DH=row and DL=column.
        MOV DX, OFFSET MENU_POWERS ; Load the address of MENU_POWERS into DX.
        CALL PRINT_TEXT ; Print the DOS string at DS:DX up to its dollar terminator.
        MOV DX, 170Eh ; Prepare cursor row 23, column 14 in DH:DL.
        CALL SET_CURSOR ; Set BIOS text cursor using DH=row and DL=column.
        MOV DX, OFFSET MENU_EXIT ; Load the address of MENU_EXIT into DX.
        CALL PRINT_TEXT ; Print the DOS string at DS:DX up to its dollar terminator.
        RET ; Return to the next instruction after CALL.
    SHOW_MENU ENDP ; End SHOW_MENU procedure.

    ; About WAIT_MENU_KEY
    ; Blocking BIOS read: waits for K/k to play or ESC to exit.
    ; Returns the result in GAME_STATE, not in a register.
    WAIT_MENU_KEY PROC NEAR ; Wait for K/k or ESC and set the game state.
        MENU_KEY_LOOP: ; Wait for a valid menu key
            MOV AH, 00h ; Select waiting for a key BIOS keyboard read (00h).
            INT 16h ; Read BIOS keyboard (AH=00h): AL=ASCII, AH=scan code.
            CMP AL, 1Bh ; Check if the key is ESC.
            JE MENU_KEY_EXIT ; Jump to MENU_KEY_EXIT if ZF=1 (equal).
            CMP AL, 'K' ; Check for uppercase K.
            JE MENU_KEY_START ; Jump to MENU_KEY_START if ZF=1 (equal).
            CMP AL, 'k' ; Check for lowercase k.
            JNE MENU_KEY_LOOP ; Jump to MENU_KEY_LOOP if ZF=0 (not equal).
        MENU_KEY_START: ; Set playing state for K or k
            MOV GAME_STATE, STATE_PLAY ; Store playing state (1) in game state.
            RET ; Return to the next instruction after CALL.
        MENU_KEY_EXIT: ; Set exit state for ESC
            MOV GAME_STATE, STATE_EXIT ; Store exit state (4) in game state.
            RET ; Return to the next instruction after CALL.
    WAIT_MENU_KEY ENDP ; End WAIT_MENU_KEY procedure.

    ; Resets all changeable game data.
    ; About START_NEW_GAME
    ; This procedure recovers the initial values ​​of the video game. 
	;It is executed both when starting a game from the menu and when 
	;pressing R to restart.
	
    START_NEW_GAME PROC NEAR ; Reset gameplay, timers, bricks, score and lives.
        CALL SOUND_STOP ; Disable the PC speaker and clear its active flag.
        MOV MAMA_X, MAMA_MIN ; Store left movement limit in mother X.
        MOV MAMA_DIR, 4 ; Store 4 in signed mother movement step.
        MOV MAMA_FRAME, 0 ; Store 0 in mother animation frame (0 or 1).
        MOV CAGE_OPEN, 0 ; Store 0 in door-open flag.
        MOV BABY_MOOD, MOOD_WORRIED ; Store default worried mood (0) in current baby mood priority.
        MOV BABY_MOOD_DURATION, 0 ; Store 0 in mood time in ticks.
        MOV AH, 00h ; Select BIOS clock read (00h).
        INT 1Ah ; Read BIOS clock ticks in CX:DX (AH=00h).
        MOV MAMA_LAST, DX ; Store DX in last mother movement tick.
        MOV MAMA_FRAME_LAST, DX ; Store DX in last animation change tick.
        MOV BABY_MOOD_START, DX ; Store DX in mood starting tick.
        MOV GAME_STATE, STATE_PLAY ; Store playing state (1) in game state.
        MOV GAME_EXIT, 0 ; Store 0 in exit request flag.
        MOV LIVES, 3 ; Store 3 in remaining lives.
        MOV SCORE, 0 ; Store 0 in score.
        MOV REMAINING_BLOCKS, BRICK_COUNT ; Store total bricks (30) in surviving brick count.
        MOV PADDLE_X, 136 ; Store 136 in paddle left edge.
        MOV PADDLE_WIDTH, 48 ; Store 48 in current paddle width.
        MOV PADDLE_STEP, 0 ; Store 0 in requested signed paddle step.
        MOV BALL2_ACTIVE, 0 ; Store 0 in second ball active flag.
        MOV BALL2_LOST, 0 ; Store 0 in second ball loss flag.
        MOV POWER_DROP, POWER_NONE ; Store no power (0) in falling power-up type.
        MOV POWER_ACTIVE, POWER_NONE ; Store no power (0) in active power type.
        MOV POWER_SECONDS, 0 ; Store 0 in remaining whole displayed seconds.
        MOV STATUS_LAST, 255 ; Store 255 in last displayed status code.
        MOV STATUS_LAST_SEC, 255 ; Store 255 in last displayed seconds.
        ; Variable seed: ticks passed since midnight.
        MOV AH, 00h ; Select BIOS clock read (00h).
        INT 1Ah ; Read BIOS clock ticks in CX:DX (AH=00h).
        MOV RNG_STATE, DX ; Use the BIOS clock value as the starting number for the random generator.
        XOR SI, SI ; Clear SI to zero (ZF=1; CF=OF=0).
        MOV CX, BRICK_COUNT ; Load CX with total bricks (30).
        RESET_BRICKS_LOOP: ; Initialize next byte of the ice array
            MOV BRICKS[SI], 1 ; Store 1 in brick state at index SI.
            INC SI ; Move SI by one (CF unchanged).
            LOOP RESET_BRICKS_LOOP ; Decrement CX and repeat at RESET_BRICKS_LOOP while CX is not zero; FLAGS unchanged.
        CALL RESET_BALL_POSITION ; Restore launch state and initial speed.
        RET ; Return to the next instruction after CALL.
    START_NEW_GAME ENDP ; End START_NEW_GAME procedure.

    ; -----------------------------------------------------
    ; Sprite: BX points to the next cell; BP counts rows.
    ; CX/DX are coordinates; SI/DI are width and height (7x7).
    ; DRAW_RECTANGLE keeps the input registers.
    ; -----------------------------------------------------
    ; About DRAW_BABY_PENGUIN
    ; Reads 195 ASCII characters from BABY_SPRITE in row order.
    ; SUB AL,0x30 (ASCII for 0) converts the character to index 0..3.
    ; Skips black on a clean background and scales other colors to 7x7.
    DRAW_BABY_PENGUIN PROC NEAR ; Draw the enlarged ASCII baby sprite.
        MOV BX, OFFSET BABY_SPRITE ; Load the address of BABY_SPRITE into BX.
        MOV BP, BABY_ROWS ; Load BP with menu sprite row count.
        MOV DX, BABY_Y ; Load DX with menu sprite origin Y.
        BABY_DRAW_ROW: ; Begin the next enlarged sprite row
            MOV CX, BABY_X ; Load CX with menu sprite origin X.
        BABY_DRAW_CELL: ; Process one original character
            MOV AL, [BX] ; Read next ASCII sprite/letter drawing byte from DS:BX into AL.
            INC BX ; Move BX by one (CF unchanged).
            SUB AL, '0' ; ASCII to CGA color index.
            JZ BABY_NEXT_CELL ; Black background: no need to draw.
            MOV SI, BABY_SCALE ; Load SI with menu cell scale (7).
            MOV DI, BABY_SCALE ; Load DI with menu cell scale (7).
            CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        BABY_NEXT_CELL: ; Move to next cell even when black is skipped
            ADD CX, BABY_SCALE ; Add menu cell scale (7) to CX.
            CMP CX, BABY_X + BABY_COLS*BABY_SCALE ; Compare CX with BABY_X + BABY_COLS*BABY_SCALE.
            JB BABY_DRAW_CELL ; Jump to BABY_DRAW_CELL if unsigned below (CF=1).
            ADD DX, BABY_SCALE ; Add menu cell scale (7) to DX, to go down to the next row
            DEC BP ; Decrement BP by one (CF unchanged).
            JNZ BABY_DRAW_ROW ; Jump to BABY_DRAW_ROW if ZF=0 (not zero).
        RET ; Return to the next instruction after CALL.
    DRAW_BABY_PENGUIN ENDP ; End DRAW_BABY_PENGUIN procedure.

    ; -----------------------------------------------------
    ; End screens: keep SCORE and LIVES until
    ; the player decides to restart or exit.
    ; -----------------------------------------------------
    ; About SHOW_END_SCREEN
    ; This procedure draws the victory or defeat screen without resetting the score or lives.
    SHOW_END_SCREEN PROC NEAR ; Display victory or defeat with final score and options.
        CALL CLEAR_SCREEN ; Set CGA mode and choose the four-color palette.
        CALL DRAW_HUD ; Convert score and lives to ASCII and print the HUD.
        CMP GAME_STATE, STATE_WIN ; Compare game state with victory state (3).
        JE SHOW_WIN_TEXT ; Jump to SHOW_WIN_TEXT if ZF=1 (equal).
        MOV DX, 050Fh ; Prepare cursor row 5, column 15 in DH:DL.
        CALL SET_CURSOR ; Set BIOS text cursor using DH=row and DL=column.
        MOV DX, OFFSET LOSE_TEXT ; Load the address of LOSE_TEXT into DX.
        CALL PRINT_TEXT ; Print the DOS string at DS:DX up to its dollar terminator.
        MOV DX, 0805h ; Prepare cursor row 8, column 5 in DH:DL.
        CALL SET_CURSOR ; Set BIOS text cursor using DH=row and DL=column.
        MOV DX, OFFSET LOSE_SUBTEXT ; Load the address of LOSE_SUBTEXT into DX.
        CALL PRINT_TEXT ; Print the DOS string at DS:DX up to its dollar terminator.
        JMP SHOW_FINAL_SCORE ; Continue at SHOW_FINAL_SCORE without pushing a return address.
        SHOW_WIN_TEXT: ; Display victory text and happy sprites
        MOV DX, 020Ah ; Prepare cursor row 2, column 10 in DH:DL.
        CALL SET_CURSOR ; Set BIOS text cursor using DH=row and DL=column.
        MOV DX, OFFSET WIN_TEXT ; Load the address of WIN_TEXT into DX.
        CALL PRINT_TEXT ; Print the DOS string at DS:DX up to its dollar terminator.
        MOV DX, 0405h ; Prepare cursor row 4, column 5 in DH:DL.
        CALL SET_CURSOR ; Set BIOS text cursor using DH=row and DL=column.
        MOV DX, OFFSET WIN_SUBTEXT ; Load the address of WIN_SUBTEXT into DX.
        CALL PRINT_TEXT ; Print the DOS string at DS:DX up to its dollar terminator.
        CALL DRAW_HAPPY_PAIR ; Draw both happy penguins and their ground line.
        MOV DX, 0F0Ch ; Prepare cursor row 15, column 12 in DH:DL.
        JMP END_SCORE_CURSOR ; Continue at END_SCORE_CURSOR without pushing a return address.
        SHOW_FINAL_SCORE: ; Select score position for defeat screen
        MOV DX, 0C0Ch ; Prepare cursor row 12, column 12 in DH:DL.
        END_SCORE_CURSOR: ; Common score and end-option drawing start
        CALL SET_CURSOR ; Set BIOS text cursor using DH=row and DL=column.
        MOV DX, OFFSET FINAL_SCORE_TEXT ; Load the address of FINAL_SCORE_TEXT into DX.
        CALL PRINT_TEXT ; Print the DOS string at DS:DX up to its dollar terminator.
        MOV DX, 1109h ; Prepare cursor row 17, column 9 in DH:DL.
        CALL SET_CURSOR ; Set BIOS text cursor using DH=row and DL=column.
        MOV DX, OFFSET END_RESTART ; Load the address of END_RESTART into DX.
        CALL PRINT_TEXT ; Print the DOS string at DS:DX up to its dollar terminator.
        MOV DX, 130Ch ; Prepare cursor row 19, column 12 in DH:DL.
        CALL SET_CURSOR ; Set BIOS text cursor using DH=row and DL=column.
        MOV DX, OFFSET END_MENU ; Load the address of END_MENU into DX.
        CALL PRINT_TEXT ; Print the DOS string at DS:DX up to its dollar terminator.
        MOV DX, 150Bh ; Prepare cursor row 21, column 11 in DH:DL.
        CALL SET_CURSOR ; Set BIOS text cursor using DH=row and DL=column.
        MOV DX, OFFSET END_EXIT ; Load the address of END_EXIT into DX.
        CALL PRINT_TEXT ; Print the DOS string at DS:DX up to its dollar terminator.
        RET ; Return to the next instruction after CALL.
    SHOW_END_SCREEN ENDP ; End SHOW_END_SCREEN procedure.

    ; About WAIT_END_KEY
    ; Polls keyboard without waiting for a key so the last sound can be stopped.
    ; R/r restarts; M/m returns to menu; ESC exits. Output: GAME_STATE.
    WAIT_END_KEY PROC NEAR ; Poll R/M/ESC while keeping the sound timer updated.
        END_KEY_LOOP: ; Poll result-screen keyboard and update sound
            CALL SOUND_UPDATE ; Stop an active tone when its time ends.
            MOV AH, 01h ; Select without stopping the game BIOS keyboard check (01h).
            INT 16h ; Poll BIOS keyboard (AH=01h): ZF=1 when no key is pending.
            JZ END_KEY_LOOP ; Jump to END_KEY_LOOP if ZF=1 (zero).
            MOV AH, 00h ; Select waiting for a key BIOS keyboard read (00h).
            INT 16h ; Read BIOS keyboard (AH=00h): AL=ASCII, AH=scan code.
            CMP AL, 1Bh ; Check if the key is ESC.
            JE END_KEY_EXIT ; Jump to END_KEY_EXIT if ZF=1 (equal).
            CMP AL, 'R' ; Check for uppercase R.
            JE END_KEY_RESTART ; Jump to END_KEY_RESTART if ZF=1 (equal).
            CMP AL, 'r' ; Check for lowercase r.
            JE END_KEY_RESTART ; Jump to END_KEY_RESTART if ZF=1 (equal).
            CMP AL, 'M' ; Check for uppercase M.
            JE END_KEY_MENU ; Jump to END_KEY_MENU if ZF=1 (equal).
            CMP AL, 'm' ; Check for lowercase m.
            JNE END_KEY_LOOP ; Jump to END_KEY_LOOP if ZF=0 (not equal).
        END_KEY_MENU: ; Set menu state for M or m
            MOV GAME_STATE, STATE_MENU ; Store menu state (0) in game state.
            RET ; Return to the next instruction after CALL.
        END_KEY_RESTART: ; Set playing state for R or r
            MOV GAME_STATE, STATE_PLAY ; Store playing state (1) in game state.
            RET ; Return to the next instruction after CALL.
        END_KEY_EXIT: ; Set exit state for ESC
            MOV GAME_STATE, STATE_EXIT ; Store exit state (4) in game state.
            RET ; Return to the next instruction after CALL.
    WAIT_END_KEY ENDP ; End WAIT_END_KEY procedure.

    ; =====================================================
    ; CRACKS: direct neighbors (without accidentally connecting rows).
    ; A crack changes only the drawing, not brick durability.
    ; =====================================================

    ; ============================================================
    ; 06 - ICE CRACKS
    ; ============================================================
    ; About CRACK_NEIGHBORS
    ; HIT_INDEX / BRICK_COLS yields row (AX) and column (DX).
    ; Checks limits before using index +/-1 and +/-BRICK_COLS.
    ; MARK_CRACK keeps AX/DX for next checks.
    CRACK_NEIGHBORS PROC NEAR ; Mark valid adjacent ice bricks as cracked.
        MOV AX, HIT_INDEX ; Load destroyed brick index (0..29).
        XOR DX, DX ; Clear high half of dividend. clear DX to realize the division
        MOV BX, BRICK_COLS ; Load number of columns (10).
        DIV BX ; AX=row and DX=column after division.
        CMP DX, 0 ; Check first column limit.
        JE CRACK_SKIP_LEFT ; Skip left neighbor in column zero.
        MOV SI, HIT_INDEX ; Reload destroyed brick index.
        DEC SI ; Index-1 is the left neighbor.
        CALL MARK_CRACK ; Mark that neighbor if intact.
    CRACK_SKIP_LEFT: ; Continue with right neighbor test.
        CMP DX, BRICK_COLS-1 ; Check last column limit.
        JE CRACK_SKIP_RIGHT ; Skip right neighbor in column nine.
        MOV SI, HIT_INDEX ; Reload destroyed brick index.
        INC SI ; Index+1 is the right neighbor.
        CALL MARK_CRACK ; Mark that neighbor if intact.
    CRACK_SKIP_RIGHT: ; Continue with upper neighbor test.
        CMP AX, 0 ; Check whether brick is in first row.
        JE CRACK_SKIP_UP ; Skip upper neighbor in row zero.
        MOV SI, HIT_INDEX ; Reload destroyed brick index.
        SUB SI, BRICK_COLS ; Index-10 is the upper neighbor.
        CALL MARK_CRACK ; Mark that neighbor if intact.
    CRACK_SKIP_UP: ; Continue with lower neighbor test.
        CMP AX, BRICK_ROWS-1 ; Check whether brick is in last row.
        JE CRACK_NEIGHBORS_DONE ; Skip lower neighbor in row two.
        MOV SI, HIT_INDEX ; Reload destroyed brick index.
        ADD SI, BRICK_COLS ; Index+10 is the lower neighbor.
        CALL MARK_CRACK ; Mark that neighbor if intact.
    CRACK_NEIGHBORS_DONE: ; Common neighbor processing exit.
        RET ; Return without wrapping across grid edges.
    CRACK_NEIGHBORS ENDP ; End neighbor procedure.

    ; Input SI=valid index. Preserves all registers.
    ; About MARK_CRACK
    ; SI=valid index. Only changes state 1 to 2; ignores 0 and 2.
    ; Reconstructs X and Y from row and column and draws the crack.
    ; Saves and gets back used general registers; flags may change.
    MARK_CRACK PROC NEAR ; Mark an intact brick and draw its visual crack.
        CMP BRICKS[SI], 1 ; Check if the brick is intact (1).
        JE MARK_CRACK_NEW ; Jump to MARK_CRACK_NEW if ZF=1 (equal). if is intact, jump to  crack
        RET ; Destroyed or already cracked.
    MARK_CRACK_NEW: ; Change intact brick to cracked and draw it
        MOV BRICKS[SI], 2 ; Store 2 in brick state at index SI.
        PUSH AX ; Save AX on the stack. To calculate the row, column and neighbor coordinates.
        PUSH BX ; Save BX on the stack. To store the divisors and multipliers: 10, 12 and 30.
        PUSH CX ; Save CX on the stack. To store the X coordinate when drawing.
        PUSH DX ; Save DX on the stack. To save residues of divisions and the Y coordinate.
        PUSH SI ; Save SI on the stack. To set the width of the rectangle that draws the crack.
        PUSH DI ; Save DI on the stack. To set the height of the rectangle.
       ;Get neighbor's row and column
	   MOV AX, SI ; Copy brick index into AX for row/column division.
        XOR DX, DX ; Clear DX to zero (ZF=1; CF=OF=0).
        MOV BX, BRICK_COLS ; Load BX with number of columns (10).
        DIV BX ; AX=row, DX=column.
        PUSH DX ; Save DX on the stack.
		;Y=64+(fila x 12)
        MOV BX, BRICK_STEP_Y ; Load BX with row spacing (12).
        MUL BX ; Unsigned AX times BX; 32-bit result in DX:AX.
        ADD AX, BRICK_START_Y ; Add first brick Y (64) to AX.
        MOV CX, AX ; Keep calculated brick Y in CX while computing X.
		;x=10+(3 x 30) 
        POP AX ; Column.
        MOV BX, BRICK_STEP_X ; Load BX with column spacing (30).
        MUL BX ; Unsigned AX times BX; 32-bit result in DX:AX.
        ADD AX, BRICK_START_X ; Add first brick X (10) to AX.
        MOV DX, CX ; Load saved brick Y in DX.
        MOV CX, AX ; Load calculated brick X in CX.
        CALL DRAW_CRACK ; Paint the black branching crack inside a brick.
        POP DI ; Get DI back from the stack.
        POP SI ; Get SI back from the stack.
        POP DX ; Get DX back from the stack.
        POP CX ; Get CX back from the stack.
        POP BX ; Get BX back from the stack.
        POP AX ; Get AX back from the stack.
        RET ; Return to the next instruction after CALL.
    MARK_CRACK ENDP ; End MARK_CRACK procedure.

    ; CX/DX=brick corner. Jagged, branching black line.
    ; About DRAW_CRACK
    ; Input CX=X, DX=Y of the brick. Draws a black line with two branches.
    ; Modifies drawing coordinates and dimensions, not the score.
    DRAW_CRACK PROC NEAR ; Paint the black branching crack inside a brick.
        MOV SI, 1 ; Set crack segment width to one pixel.
        MOV DI, 1 ; Set crack segment height to one pixel.
        MOV AL, 0 ; Select black drawing color.
        ADD CX, 13 ; Add 13 to CX, to be located near the center of the block
        INC DX ; Move DX by one (CF unchanged).
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        DEC CX ; Decrement CX by one (CF unchanged).
        INC DX ; Move DX by one (CF unchanged).
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        DEC CX ; Decrement CX by one (CF unchanged).
        INC DX ; Move DX by one (CF unchanged).
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        INC CX ; Move CX by one (CF unchanged).
        INC DX ; Move DX by one (CF unchanged).
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        INC CX ; Move CX by one (CF unchanged).
        INC DX ; Move DX by one (CF unchanged).
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        INC CX ; Move CX by one (CF unchanged).
        INC DX ; Move DX by one (CF unchanged).
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        DEC CX ; Decrement CX by one (CF unchanged).
        INC DX ; Move DX by one (CF unchanged).
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        DEC CX ; Decrement CX by one (CF unchanged).
        INC DX ; Move DX by one (CF unchanged).
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        ; Two side branches; the white edge remains visible.
        SUB DX, 5 ; Subtract 5 from DX.
        SUB CX, 3 ; Subtract 3 from CX.
        MOV SI, 4 ; Draw a four-pixel horizontal branch.
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        ADD DX, 2 ; Add 2 to DX.
        ADD CX, 4 ; Add 4 to CX.
        MOV SI, 5 ; Draw a five-pixel horizontal branch.
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        RET ; Return to the next instruction after CALL.
    DRAW_CRACK ENDP ; End DRAW_CRACK procedure.

    ; =====================================================
    ; POWER-UPS: 16-bit linear congruential generator.
    ; New seed = (25173*seed + 13849) mod 65536.
    ; Take high byte and remainder modulo 10: 0=W, 1=D, otherwise none.
    ; =====================================================

    ; ============================================================
    ; 07 - POWER-UP GENERATION AND CONTROL
    ; ============================================================
    ; About TRY_SPAWN_POWER
    ; Generates a power-up only if none is falling and no power is active.
    ; MUL yields DX:AX; ADD on AX keeps the result modulo 65536.
    ; Divides the high byte by ten; remainder 0/1 yields W/D (~20%).
    ; Initial position is below all bricks, not over surviving ice.
    TRY_SPAWN_POWER PROC NEAR ; Try to generate a falling W or D using the PRNG.
        CMP POWER_DROP, POWER_NONE ; Check whether a power-up is already falling.
        JNE SPAWN_DONE ; If yes, do not create another power-up.
        CMP POWER_ACTIVE, POWER_NONE ; Check whether a power is already active.
        JNE SPAWN_DONE ; If yes, do not create another power-up.
        ; S_new = (25173 * S_previous + 13849) mod 65536
		MOV AX, RNG_STATE ; Load old 16-bit PRNG state.
        MOV BX, 25173 ; Load LCG multiplier 25173.
        MUL BX ; Multiply AX by BX; result is in DX:AX.
        ADD AX, 13849 ; Add 13849 to AX; keep only the low 16 bits.
        MOV RNG_STATE, AX ; Save updated PRNG state.
        ;Select whether W or D appears
		MOV AL, AH ; Copy high byte of new state into AL.
        XOR AH, AH ; Clear AH so AX is the high-byte value (0..255).
        XOR DX, DX ; Clear DX to prepare unsigned division.
        MOV BX, 10 ; Load divisor ten.
        DIV BX ; Divide by 10; DX holds the remainder.
        CMP DX, 2 ; Compare remainder with 2.
        JAE SPAWN_DONE ; If the remainder is 2 or more, do not create a power.
        INC DL ; Add 1 to get power type 1 (W) or 2 (D).
        MOV POWER_DROP, DL ; Store falling power-up type.
        ; Spawns below the grid in the impact column.
        ; This prevents covering or erasing intact ice while falling.
        MOV AX, HIT_X ; Load the destroyed brick left edge.
		; (27-12)/2=7 to center the power i nthe middle of the brick
        ADD AX, (BRICK_WIDTH-POWER_WIDTH)/2 ; Add 7 pixels to center the power below the brick.
        MOV POWER_X, AX ; Store power-up X.
		;calculate the vertical position of the power in Y
        MOV POWER_Y, BRICK_START_Y+(BRICK_ROWS-1)*BRICK_STEP_Y+BRICK_HEIGHT+1 ; Spawn below final brick row at Y=98.
    SPAWN_DONE: ; Common spawn return.
        RET ; Return whether or not a power-up was created.
    TRY_SPAWN_POWER ENDP ; End spawn procedure.

    ; About ERASE_POWERUP
    ; If POWER_DROP is not zero, paints the old rectangle black.
    ERASE_POWERUP PROC NEAR ; Erase the falling power-up at its old coordinates.
        CMP POWER_DROP, POWER_NONE ; Check whether a falling power-up exists.
        JE ERASE_POWER_DONE ; If absent, skip drawing.
        MOV CX, POWER_X ; Load old power-up X.
        MOV DX, POWER_Y ; Load old power-up Y.
        MOV SI, POWER_WIDTH ; Load width (12 pixels).
        MOV DI, POWER_HEIGHT ; Load height (9 pixels).
        XOR AL, AL ; Set AL=0 (black).
        CALL DRAW_RECTANGLE ; Draw a black rectangle over the old power.
    ERASE_POWER_DONE: ; Common exit when absent or erased.
        RET ; Return to MAIN.
    ERASE_POWERUP ENDP ; End power-up erasing procedure.

    ; Magenta power-up with a white 5x5-pixel W or D.
    ; About DRAW_POWERUP
    ; Paints a magenta power-up and a white 5x5 letter from ASCII data.
    ; BX goes through the letter drawing, BP counts rows, DI counts columns.
    DRAW_POWERUP PROC NEAR ; Draw the falling power and the white W or D.
        CMP POWER_DROP, POWER_NONE ; Check if there is a falling power.
        JNE DRAW_POWER_PRESENT ; Jump to DRAW_POWER_PRESENT if ZF=0 (not equal).
        RET ; Return to the next instruction after CALL.
    DRAW_POWER_PRESENT: ; Draw the power if it exists.
        MOV CX, POWER_X ; Load power-up X.
        MOV DX, POWER_Y ; Load power-up Y.
        MOV SI, POWER_WIDTH ; Load power-up width.
        MOV DI, POWER_HEIGHT ; Load power-up height.
        MOV AL, 2 ; Select magenta.
        CALL DRAW_RECTANGLE ; Draw power-up background.
        MOV BX, OFFSET POWER_W_GLYPH ; Load the address of the W drawing.
        CMP POWER_DROP, POWER_WIDE ; Check whether power-up is W.
        JE DRAW_POWER_GLYPH ; If it is W, keep that drawing.
        MOV BX, OFFSET POWER_D_GLYPH ; Otherwise use the D drawing.
    DRAW_POWER_GLYPH: ; Begin letter drawing drawing.
        ADD DX, 2 ; Move 2 pixels down inside the power.
        MOV BP, 5 ; Count five letter drawing rows.
    POWER_GLYPH_ROW: ; Start a letter drawing row.
        MOV CX, POWER_X ; Reload power-up left edge. retorn the left position of the power
        ADD CX, 3 ; Move 3 pixels right inside the power.
        MOV DI, 5 ; Count five letter drawing columns.
    POWER_GLYPH_COL: ; Label where each cell of the matrix begins.
        MOV AL, [BX] ; Read one ASCII letter drawing character.
        INC BX ; Move to the next byte of the letter drawing.
        CMP AL, '1' ; Test for a filled cell (ASCII 1).
        JNE POWER_GLYPH_NEXT ; Skip empty letter drawing cells.
		;If it is different, it skips drawing that pixel.
        PUSH DI ; Save the column counter before drawing.
        MOV SI, 1 ; Set pixel width to one.
        MOV DI, 1 ; Set pixel height to one.
        MOV AL, 3 ; Select white.
        CALL DRAW_RECTANGLE ; Draw one letter drawing pixel.
        POP DI ; Get the column counter back from the stack.
    POWER_GLYPH_NEXT: ; Next letter drawing cell.
        INC CX ; Move one pixel horizontally.
        DEC DI ; Decrement column count.
        JNZ POWER_GLYPH_COL ; Repeat until five columns are processed.
		;If there are any columns left, process another character again.
        INC DX ; Move one pixel vertically.
        DEC BP ; Decrement row count.
        JNZ POWER_GLYPH_ROW ; Repeat until five rows are processed.
		;If any rows remain, it returns to POWER_GLYPH_ROW, where CX and DI are reset.
        RET ; Return after drawing power-up.
    DRAW_POWERUP ENDP ; End power-up drawing procedure.

    ; The power falls and is caught when it reaches the paddle.
    ; If collected, calls ACTIVATE_POWERUP; if it falls below, removes it.
    MOVE_POWERUP PROC NEAR ; Move the power-up, test paddle capture and remove missed tokens.
        CMP POWER_DROP, POWER_NONE ; Check for a falling power-up.
        JE POWER_MOVE_DONE ; No power-up: If it doesn't exist, skip to the end.
        MOV AX, POWER_Y ; Load old power-up top edge left.
        ADD AX, POWER_HEIGHT ; Calculate old bottom edge.(+9)
        ADD POWER_Y, POWER_SPEED ; Move power-up Y by two pixels.
        CMP AX, PADDLE_Y ; Compare old bottom with paddle top.
        JG POWER_CHECK_BOTTOM ; If already below of the paddle, check bottom of screen.
        ADD AX, POWER_SPEED ; Add two to AX to get the new bottom border.
        CMP AX, PADDLE_Y ; Compare updated bottom with paddle top.
        JL POWER_CHECK_BOTTOM ; If not yet reached top, check screen bottom.
        ;Check horizontal collision
		MOV AX, POWER_X ; Load power-up left edge.
        ADD AX, POWER_WIDTH ; Calculate power-up right edge.
        CMP AX, PADDLE_X ; Compare with paddle left edge.
        JLE POWER_CHECK_BOTTOM ; No overlap on left: check screen bottom.
		;Jump if the power is on the left and we do not capture it.
        MOV AX, PADDLE_X ; Load paddle left edge.
        ADD AX, PADDLE_WIDTH ; Calculate paddle right edge.
        CMP POWER_X, AX ; Compare power-up left edge with paddle right edge.
        JGE POWER_CHECK_BOTTOM ; No overlap on right: check screen bottom.
		;Jump if the power is on the right and we do not capture it.
        CALL ACTIVATE_POWERUP ; The paddle caught the power; activate it.
        RET ; Return after activation.
    POWER_CHECK_BOTTOM: ; Missed paddle: test screen bottom.
        MOV AX, WINDOW_HEIGHT ; Load screen height.(200)
        SUB AX, POWER_HEIGHT ; Find the bottom limit: 200 - 9 = 191.
        CMP POWER_Y, AX ; Compare power-up Y with limit.
        JL POWER_MOVE_DONE ; If Y < limit, keep falling.
        MOV POWER_DROP, POWER_NONE ; Clear power-up type when it reaches bottom.
    POWER_MOVE_DONE: ; Common movement return.
        RET ; Return to MAIN.
    MOVE_POWERUP ENDP ; End power-up movement procedure.

    ; About ACTIVATE_POWERUP
    ; This procedure is executed when the platform captures a power.
    ACTIVATE_POWERUP PROC NEAR ; Start the captured effect and apply W or D.
        MOV AL, MOOD_SURPRISE ; Request surprised baby expression.
        CALL SET_BABY_MOOD ; Apply expression if priority permits.
        MOV AX, TONE_POWER ; Load power capture sound divisor.
        MOV BX, 3 ; Set time to three BIOS ticks.
        CALL SOUND_PLAY ; Play capture tone.
        MOV AL, POWER_DROP ; Read captured power-up type.
        MOV POWER_ACTIVE, AL ; Transfer power-up type to active effect.
        MOV POWER_DROP, POWER_NONE ; Remove falling power-up.
		;Set POWER_DROP to zero to stop it from dropping and drawing.
        MOV POWER_SECONDS, 15 ; Initialize displayed time to 15 seconds.
        MOV AH, 00h ; Select BIOS clock service.
        INT 1Ah ; Read current clock ticks.
        MOV POWER_START, DX ; We save DX in POWER_START to remember when we capture the power.
        CMP POWER_ACTIVE, POWER_WIDE ; Check whether effect is W.
        JNE ACTIVATE_DOUBLE ; If D, create second ball.
        ; Erase old paddle and widen around its center.
        MOV AL, 0 ; Select black.
        CALL DRAW_PADDLE ; Erase normal paddle before changing its geometry.
        MOV PADDLE_WIDTH, 80 ; Increase paddle width to 80 pixels.
        SUB PADDLE_X, 16 ; Shift left 16 pixels to keep center where possible.
        CMP PADDLE_X, 0 ; Check for negative left edge.
        JGE WIDE_CHECK_RIGHT ; If valid, check right edge.
        MOV PADDLE_X, 0 ; Set paddle X to 0 if it is negative.
    WIDE_CHECK_RIGHT: ; Check right edge of widened paddle.
        MOV AX, WINDOW_WIDTH ; Load screen width.
        SUB AX, PADDLE_WIDTH ; Calculate new maximum X (240).
        CMP PADDLE_X, AX ; Compare paddle X with new maximum.
        JLE WIDE_DONE ; If within bounds, finish.
        MOV PADDLE_X, AX ; Set paddle X to the right limit.
    WIDE_DONE: ; Wide-power return point.
        RET ; Return to MAIN.
    ACTIVATE_DOUBLE: ; Double-ball activation branch.
        CALL SPAWN_SECOND_BALL ; Initialize extra ball.
        RET ; Return after creating extra ball.
    ACTIVATE_POWERUP ENDP ; End activation procedure.

    ; Real BIOS timer: clock moves at about 18.2 Hz.
    ; Modular DX subtraction tolerates normal 16-bit wraparound.
    ; At midnight, the power may expire early.
    ; About UPDATE_POWER_TIMER
    ; Uses difference using 16 bits of the low 16 bits of the BIOS clock.
    ; At POWER_TICKS cancels; otherwise calculates seconds rounded upward.
    ; Independent of drawn frame count; midnight is an edge case.
    UPDATE_POWER_TIMER PROC NEAR ; Check end of the time and calculate displayed remaining seconds.
        CMP POWER_ACTIVE, POWER_NONE ; Check whether an effect is active.
        JNE TIMER_ACTIVE ; If active, measure passed time.
        RET ; No effect: return immediately.
    TIMER_ACTIVE: ; Active power timer start.
        MOV AH, 00h ; Select BIOS read-clock service.
        INT 1Ah ; Read ticks in CX:DX; use low word DX.
        SUB DX, POWER_START ; Calculate passed ticks modulo 65536.
        CMP DX, POWER_TICKS ; Compare passed ticks with 273.
		;We compare the elapsed ticks to 273, which is approximately equivalent to 15 seconds
        JB TIMER_REMAINING ; If passed < time (unsigned), calculate remaining seconds.
        CALL CANCEL_POWER ; Cancel expired power.
        RET ; Return after cancellation.
    TIMER_REMAINING: ; Remaining-time calculation.
        MOV AX, POWER_TICKS ; Load full time (273 ticks).
        SUB AX, DX ; Subtract passed ticks.
        ; ceil(remaining_ticks * 10 / 182), maximum 15 seconds.
        MOV BX, 10 ; Load multiplier ten.
        MUL BX ; Multiply remaining ticks by ten (DX:AX).
        ADD AX, 181 ; Add 181 so the seconds are rounded up.
        XOR DX, DX ; Clear DX; numerator fits in 16 bits.
        MOV BX, 182 ; Load scaled tick rate (182).
        DIV BX ; Divide numerator by 182; AX=rounded-up seconds.
        MOV POWER_SECONDS, AL ; Save the seconds left in POWER_SECONDS.
        RET ; Return to MAIN.
    UPDATE_POWER_TIMER ENDP ; End power timer.

    ; Deactivates the effect and any power-up. Call after erasing objects.
    ; About CANCEL_POWER
    ; Restores 48-pixel paddle if W was active and removes power-up/second ball.
    ; Called after moving objects are erased in a normal frame.
    CANCEL_POWER PROC NEAR ; Remove power effects and get back normal paddle width.
        CMP POWER_ACTIVE, POWER_WIDE ; Check whether the wide effect is active.(1)
        JNE CANCEL_CLEAR ; If not, skip paddle width restoration.
        MOV AL, 0 ; Select black.
        CALL DRAW_PADDLE ; Erase widened paddle at its old position.
        MOV PADDLE_WIDTH, 48 ; Restore normal width (48 pixels).
        ADD PADDLE_X, 16 ; Shift right 16 pixels to keep its center.
    CANCEL_CLEAR: ; Common power cleanup.
        MOV POWER_ACTIVE, POWER_NONE ; Clear active effect type.
        MOV POWER_DROP, POWER_NONE ; Remove any falling power-up.
        MOV POWER_SECONDS, 0 ; Clear displayed timer.
        MOV BALL2_ACTIVE, 0 ; Deactivate second ball.
        RET ; Return after cancelling all power state.
    CANCEL_POWER ENDP ; End cancellation procedure.

    ; The second ball launches upward from the paddle, separated from the
    ; first. Chooses the opposite side of the horizontal position.
    ; About SPAWN_SECOND_BALL
    ; Creates ball 2 above the paddle, address 12 pixels from center.
    ; Chooses side from BALL_X, changes the sign of main VX, and assigns VY=-3.
    ; Initializes previous positions and sets BALL2_ACTIVE.
    SPAWN_SECOND_BALL PROC NEAR ; Initialize the extra ball above the paddle.
        MOV AX, PADDLE_WIDTH ; Load paddle width.(48)
        SUB AX, BALL_SIZE ; Subtract ball width.(48-44)
        SHR AX, 1 ; Divide by 2 to center the ball.44/2=22
        ADD AX, PADDLE_X ; Add paddle X to get centered launch X. 136+22=158
        CMP BALL_X, AX ; Compare main ball X with the center launch X.
        JL SPAWN_SECOND_RIGHT ; If main is left, spawn extra to the right.
        SUB AX, 12 ; Otherwise choose position 12 pixels left of center.
        JMP SPAWN_SECOND_POSITION ; Skip the right-side placement.
    SPAWN_SECOND_RIGHT: ; Right-side launch branch.
        ADD AX, 12 ; Choose position 12 pixels right of center.
    SPAWN_SECOND_POSITION: ; Store chosen launch coordinates.
        MOV BALL2_X, AX ; Initialize extra ball X.
        MOV BALL2_PREVIOUS_X, AX ; Match previous X.
        MOV AX, PADDLE_Y ; Load paddle top Y. AX=184
        SUB AX, BALL_SIZE ; Subtract ball height. AX=184-4=180
        MOV BALL2_Y, AX ; Initialize extra ball Y above paddle.
        MOV BALL2_PREVIOUS_Y, AX ; Match previous Y.
        MOV AX, BALL_VELOCITY_X ; Read main horizontal speed.
        NEG AX ; Reverse its sign for extra ball.
        MOV BALL2_VELOCITY_X, AX ; Set extra ball VX.
        MOV BALL2_VELOCITY_Y, -3 ; Launch extra ball upward at VY=-3.
        MOV BALL2_LOST, 0 ; Clear extra ball loss flag.
        MOV BALL2_ACTIVE, 1 ; Activate extra ball.
        RET ; Return to procedure that called it.
    SPAWN_SECOND_BALL ENDP ; End extra ball initialization.

    ; =====================================================
    ; TWO BALLS: reuse MOVE_BALL without duplicating physics.
    ; XCHG exchanges registers with variables of the other ball.
    ; =====================================================

    ; ============================================================
    ; 08 - TWO-BALL PHYSICS
    ; ============================================================
    ; Allows MOVE_BALL to operate on the second ball without duplicating the algorithm.
    SWAP_BALLS PROC NEAR ; Swap the values of ball 1 and ball 2.
        MOV AX, BALL_X ; Load main ball X into temporary AX.
        XCHG AX, BALL2_X ; Exchange AX with second ball X.
		;XCHG stands for Exchange and exchanges the contents of two operands.
        MOV BALL_X, AX ; Store original second ball X as main X.
        MOV AX, BALL_Y ; Load main ball Y.
        XCHG AX, BALL2_Y ; Exchange with second ball Y.
        MOV BALL_Y, AX ; Store original second ball Y as main Y.
        MOV AX, BALL_PREVIOUS_X ; Load main previous X.
        XCHG AX, BALL2_PREVIOUS_X ; Exchange with second previous X.
        MOV BALL_PREVIOUS_X, AX ; Store exchanged previous X.
        MOV AX, BALL_PREVIOUS_Y ; Load main previous Y.
        XCHG AX, BALL2_PREVIOUS_Y ; Exchange with second previous Y.
        MOV BALL_PREVIOUS_Y, AX ; Store exchanged previous Y.
        MOV AX, BALL_VELOCITY_X ; Load main VX.
        XCHG AX, BALL2_VELOCITY_X ; Exchange horizontal velocities.
        MOV BALL_VELOCITY_X, AX ; Store exchanged VX.
        MOV AX, BALL_VELOCITY_Y ; Load main VY.
        XCHG AX, BALL2_VELOCITY_Y ; Exchange vertical velocities.
        MOV BALL_VELOCITY_Y, AX ; Store exchanged VY.
        MOV AL, BALL_LOST ; Load main loss flag into AL.
        XCHG AL, BALL2_LOST ; Exchange both loss flags.
        MOV BALL_LOST, AL ; Store exchanged loss flag.
        RET ; Return with both balls swapped.
    SWAP_BALLS ENDP ; End swap procedure.

    ; About UPDATE_BALLS
    ; Move ball 1; swap the ball data, move ball 2, then swap back.
    ; If only one falls, keeps the survivor as main ball and cancels D.
    ; If both (or the only ball) fall, calls LOSE_LIFE. Victory takes priority.
    ; If both survive, checks for a collision between them.
    UPDATE_BALLS PROC NEAR ; Update active balls and handle losses or ball collisions.
        CALL MOVE_BALL ; Update main ball physics first.
        CMP GAME_STATE, STATE_PLAY ; Check whether the main ball won the game.
        JNE UPDATE_BALLS_DONE ; If no longer playing, return immediately.
        CMP BALL2_ACTIVE, 1 ; Check if extra ball exists.
        JNE UPDATE_ONE_BALL ; If not, handle single-ball loss.
        CALL SWAP_BALLS ; Swap the ball data so MOVE_BALL can move ball 2.
		;exchange the information of both balls
        CALL MOVE_BALL ; Reuse same physics on ball 2.
        CALL SWAP_BALLS ; Restore original main/extra identities.
        CMP GAME_STATE, STATE_PLAY ; Check whether ball 2 won the game.
        JNE UPDATE_BALLS_DONE ; If no longer playing, return.
        CMP BALL_LOST, 0 ; Check main ball loss flag.
        JE UPDATE_PRIMARY_ALIVE ; If main survives, check extra ball.
        CMP BALL2_LOST, 0 ; Main lost: check if extra ball also fell.
        JNE UPDATE_BOTH_LOST ; If both fell, deduct a life.
        ; Main ball lost: promote second ball without deducting a life.
        MOV AL, MOOD_SAD ; Request sad mood despite surviving extra ball.
        CALL SET_BABY_MOOD ; Apply sad mood.
        CALL SWAP_BALLS ; Make the surviving ball the main ball.
        CALL CANCEL_POWER ; Cancel double-ball effect without deducting life.
        RET ; Return with surviving ball as main.
    UPDATE_PRIMARY_ALIVE: ; Main ball survives branch.
        CMP BALL2_LOST, 0 ; Check extra ball loss flag.
        JE UPDATE_BOTH_ALIVE ; If extra survives, test ball-ball collision.
		;If the second is also lost, we jump to deducting a life.
        MOV AL, MOOD_SAD ; Request sad mood for extra ball loss.
        CALL SET_BABY_MOOD ; Apply sad expression.
        CALL CANCEL_POWER ; Remove extra ball and cancel D.
        RET ; Return without deducting life.
    UPDATE_BOTH_ALIVE: ; Both balls survive branch.
        CALL CHECK_BALLS_COLLISION ; Test and resolve overlap between both balls.
        RET ; Return after collision check.
    UPDATE_BOTH_LOST: ; Both balls lost branch.
        CALL LOSE_LIFE ; Deduct a single life.
        RET ; Return after life handling.
    UPDATE_ONE_BALL: ; Single-ball branch.
        CMP BALL_LOST, 0 ; Check main ball loss flag.
        JE UPDATE_BALLS_DONE ; If main survives, return.
        CALL LOSE_LIFE ; Deduct a life when the only ball is lost.
    UPDATE_BALLS_DONE: ; Common manager return.
        RET ; Return to MAIN.
    UPDATE_BALLS ENDP ; End ball manager.

    ; AABB collision: compare distances between upper-left corners.
    ; Choose the start axis (or least overlap at a corner).
    ; Exchange velocities only if the balls were approaching on that axis.
    ; Restoring previous positions prevents overlap.
    ; About CHECK_BALLS_COLLISION
    ; Discrete AABB model: both absolute distances must be < BALL_SIZE.
    ; Previous positions help choose the impact axis; compare relative speed.
    ; Exchange the X or Y component if approaching, not the perpendicular one.
    ; Restores previous positions. This is not a continuous physics solver.
    CHECK_BALLS_COLLISION PROC NEAR ; Test ball overlap and exchange the X or Y speed.
        MOV AX, BALL_X ; Load main ball left edge.
        SUB AX, BALL2_X ; Calculate signed X difference between ball origins.
        JNS BALLS_ABS_X ; If the difference is 0 or positive (SF=0), skip NEG.
        NEG AX ; Negate negative difference to get absolute distance.
    BALLS_ABS_X: ; Absolute X distance ready.
		; first ball=200, second ball- 102 (100-102=-2)
		; NEG AX -> 2
		; 2<4 overlap
        CMP AX, BALL_SIZE ; Compare distance to 4-pixel ball size.
        JB BALLS_TEST_Y ; If distance < size (unsigned), test Y.
        RET ; Otherwise no horizontal overlap; return.
    BALLS_TEST_Y: ; Vertical overlap test.
        MOV BX, BALL_Y ; Load main ball top edge.
        SUB BX, BALL2_Y ; Calculate signed Y difference.
        JNS BALLS_ABS_Y ; If the difference is 0 or positive, skip NEG.
        NEG BX ; Negate negative difference.
    BALLS_ABS_Y: ; Absolute Y distance ready.
        CMP BX, BALL_SIZE ; Compare distance with ball size.
        JB BALLS_OVERLAP ; If distance < size, both axes overlap.
        RET ; Otherwise return without collision.
    BALLS_OVERLAP: ; Current rectangles overlap.
        ; AX=current X distance, BX=current Y distance.
        MOV CX, BALL_PREVIOUS_X ; Load previous main X.
        SUB CX, BALL2_PREVIOUS_X ; Calculate signed old X difference in CX.
        MOV DX, BALL_PREVIOUS_Y ; Load previous main Y.
        SUB DX, BALL2_PREVIOUS_Y ; Calculate signed old Y difference in DX.
        MOV SI, CX ; Copy old signed X difference to SI.
        CMP SI, 0 ; Check sign of copied difference.
        JGE BALLS_OLD_X_ABS ; If the difference is 0 or positive, skip NEG.
        NEG SI ; Convert SI to absolute old X distance.
    BALLS_OLD_X_ABS: ; Old X distance ready.
        MOV DI, DX ; Copy old signed Y difference to DI.
        CMP DI, 0 ; Check sign of copied difference.
        JGE BALLS_OLD_Y_ABS ; If the difference is 0 or positive, skip NEG.
        NEG DI ; Convert DI to absolute old Y distance.
    BALLS_OLD_Y_ABS: ; Old Y distance ready.
        CMP SI, BALL_SIZE ; Compare old horizontal distance with ball size. Compare with 4
        JB BALLS_OLD_X_CLOSE ; If it was less than 4, it means that they were previously superimposed on X.
        CMP DI, BALL_SIZE ; If they were separated by X, check the previous vertical distance.
        JB BALLS_HIT_X ; If previously close on Y, start was along X.
        JMP BALLS_CHOOSE_AXIS ; Otherwise choose axis by current overlap.
		;If they were already overlapping in Y, it means that the impact occurred horizontally.
    BALLS_OLD_X_CLOSE: ; Old X was already overlapping.
        CMP DI, BALL_SIZE ; Compare old Y distance to ball size.
        JAE BALLS_HIT_Y ; If old Y was separated, start was along Y.
		;If it was greater than or equal to 4, they were separated vertically. That's why the impact occurred at Y.
    BALLS_CHOOSE_AXIS: ; Choose the axis when the previous positions do not give a clear answer.
        CMP AX, BX ; Compare current absolute X and Y distances.
        JAE BALLS_HIT_X ; If AX is greater than or equal to BX, select horizontal impact
        JMP BALLS_HIT_Y ; Otherwise resolve along Y.
    BALLS_HIT_X: ; Handle the collision on X.
        MOV AX, BALL_VELOCITY_X ; Load main horizontal speed.
        SUB AX, BALL2_VELOCITY_X ; Calculate difference between X speeds.
        CMP CX, 0 ; Check old signed horizontal separation.
		;Compare CX with zero to find out where the first ball was previously compared to the second
        JL BALLS_LEFT_APPROACH ; If CX is negative, the first one was on the left. Jump to check that case.
        CMP AX, 0 ;If it was to the right or aligned, compare the relative velocity with zero..
        JGE BALLS_RESTORE ; If not approaching, skip speed exchange.
        JMP BALLS_SWAP_X ; Otherwise exchange X speeds.
		;that condition is true and it jumps to exchanging speeds
    BALLS_LEFT_APPROACH: ; Main ball was previously left of extra.
        CMP AX, 0 ; Test relative X speed.
        JLE BALLS_RESTORE ;If it is less than or equal to zero, they are not approaching and skip the exchange.
    BALLS_SWAP_X: ; Swap X speeds.
        MOV AX, BALL_VELOCITY_X ; Load main VX.
        XCHG AX, BALL2_VELOCITY_X ; Swap AX with ball 2 X speed.
        MOV BALL_VELOCITY_X, AX ;Keep in the first ball the speed that the second had
        JMP BALLS_RESTORE ; Restore previous positions after exchange.
    BALLS_HIT_Y: ; Handle the Y collision.
        MOV AX, BALL_VELOCITY_Y ; Load main vertical speed.
        SUB AX, BALL2_VELOCITY_Y ; Calculate difference between Y speeds.
        CMP DX, 0 ; Check old signed vertical separation.
        JL BALLS_UP_APPROACH ; If main was above extra, use upward-side test.
        CMP AX, 0 ; Main was below or aligned: test relative speed.
        JGE BALLS_RESTORE ; If not approaching, skip speed exchange.
        JMP BALLS_SWAP_Y ; Otherwise exchange Y speeds.
    BALLS_UP_APPROACH: ; Main was previously above extra.
        CMP AX, 0 ; Test relative Y speed.
        JLE BALLS_RESTORE ; If not approaching from above, skip exchange.
    BALLS_SWAP_Y: ; Swap Y speeds.
        MOV AX, BALL_VELOCITY_Y ; Load main VY.
        XCHG AX, BALL2_VELOCITY_Y ; Swap AX with ball 2 Y speed.
        MOV BALL_VELOCITY_Y, AX ; Store extra old VY as main VY.
    BALLS_RESTORE: ; Restore both old positions to avoid overlap.
        MOV AX, BALL_PREVIOUS_X ; Load main old X.
        MOV BALL_X, AX ; Restore main X.
        MOV AX, BALL_PREVIOUS_Y ; Load main old Y.
        MOV BALL_Y, AX ; Restore main Y.
        MOV AX, BALL2_PREVIOUS_X ; Load extra old X.
        MOV BALL2_X, AX ; Restore extra X.
        MOV AX, BALL2_PREVIOUS_Y ; Load extra old Y.
        MOV BALL2_Y, AX ; Restore extra Y.
        RET ; Return after resolving overlap.
    CHECK_BALLS_COLLISION ENDP ; End ball-ball collision procedure.

    ; About DRAW_BALL2
    ; AL=color. Loads BALL2_* coordinates and size for DRAW_RECTANGLE.
    DRAW_BALL2 PROC NEAR ; Draw the extra ball using AL as color.
        MOV CX, BALL2_X ; Load CX with second ball X.
        MOV DX, BALL2_Y ; Load DX with second ball Y.
        MOV SI, BALL_SIZE ; Load SI with ball side length (4 pixels).
        MOV DI, BALL_SIZE ; Load DI with ball side length (4 pixels).
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        RET ; Return to the next instruction after CALL.
    DRAW_BALL2 ENDP ; End DRAW_BALL2 procedure.

    ; -----------------------------------------------------
    ; Graphics engine: CGA mode 04h and BIOS pixel drawing.
    ; -----------------------------------------------------

    ; ============================================================
    ; 09 - BIOS GRAPHICS ENGINE
    ; ============================================================
    ; About CLEAR_SCREEN
    ; INT 10h/AX=0004h selects CGA 320x200, 4 colors.
    ; INT 10h/AH=0Bh, BH=1, BL=1 selects cyan/magenta/white palette.
    CLEAR_SCREEN PROC NEAR ; Set CGA mode and choose the four-color palette.
        MOV AX, 0004h ; AH=00h sets mode; AL=04h selects CGA 320x200.
        INT 10h ; Set CGA graphics mode.
        MOV AH, 0Bh ; Select BIOS palette service (0Bh).
        MOV BH, 01h ; Select CGA palette-selection subfunction (BH=1).
        MOV BL, 01h ; Select cyan/magenta/white CGA palette (BL=1).
        INT 10h ; Apply chosen CGA palette.
        RET ; Return to the next instruction after CALL.
    CLEAR_SCREEN ENDP ; End CLEAR_SCREEN procedure.

    ; About DRAW_BALL
    ; AL=color. Loads BALL_X/Y and BALL_SIZE dimensions for DRAW_RECTANGLE.
    DRAW_BALL PROC NEAR ; Draw the current ball using AL as color.
        MOV CX, BALL_X ; Load CX with ball left edge (X).
        MOV DX, BALL_Y ; Load DX with ball top edge (Y).
        MOV SI, BALL_SIZE ; Load SI with ball side length (4 pixels).
        MOV DI, BALL_SIZE ; Load DI with ball side length (4 pixels).
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        RET ; Return to the next instruction after CALL.
    DRAW_BALL ENDP ; End DRAW_BALL procedure.

    ; About DRAW_PADDLE
    ; AL=color. Uses dynamic PADDLE_WIDTH: 48 or 80 pixels.
    DRAW_PADDLE PROC NEAR ; Draw the paddle using AL as color.
        MOV CX, PADDLE_X ; Load CX with paddle left edge.
        MOV DX, PADDLE_Y ; Load DX with paddle top edge.
        MOV SI, PADDLE_WIDTH ; Load SI with current paddle width.
        MOV DI, PADDLE_HEIGHT ; Load DI with paddle height.
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        RET ; Return to the next instruction after CALL.
    DRAW_PADDLE ENDP ; End DRAW_PADDLE procedure.

    ; AX=BIOS AND COLOR, BX=page of video, CX=x, DX=y, SI=width, DI=height, AL=color.
    ; Preserves input registers and counters.
    ; About DRAW_RECTANGLE
    ; Input AL=color, CX=X, DX=Y, SI=width, DI=height.
    ; If either dimension is zero, returns without painting.
    ; AH=0Ch, BH=0: INT 10h writes one pixel per iteration.
    ; BP counts pixels per row; DI counts rows; CX is restored at each new row.
    ; PUSH/POP protects general registers and counters across BIOS calls.
    ; Does not clip coordinates: callers must keep them within screen bounds.
    DRAW_RECTANGLE PROC NEAR ; Paint a rectangle pixel by pixel with BIOS video calls.
        PUSH AX ; Save AX on the stack.
        PUSH BX ; Save BX on the stack.
        PUSH CX ; Save CX on the stack.
        PUSH DX ; Save DX on the stack.
        PUSH SI ; Save SI on the stack.
        PUSH DI ; Save DI on the stack.
        PUSH BP ; Save BP on the stack.
        CMP SI, 0 ; Check zero rectangle width.
        JE RECT_DONE ; Zero width: get back registers and return.
        CMP DI, 0 ; Check zero rectangle height.
        JE RECT_DONE ; Zero height: get back registers and return.
        MOV AH, 0Ch ; Select BIOS pixel write service (AH=0Ch).
        MOV BH, 0 ; Select video page zero.
        RECT_ROW: ; Start a rectangle row.
            PUSH CX ; Save row start X for the next row.
            MOV BP, SI ; Use BP as remaining pixel count for this row.
        RECT_PIXEL: ; Start one pixel iteration.
            PUSH AX ; Save AX on the stack.
            PUSH BX ; Save BX on the stack.
            PUSH CX ; Save CX on the stack.
            PUSH DX ; Save DX on the stack.
            PUSH SI ; Save SI on the stack.
            PUSH DI ; Save DI on the stack.
            PUSH BP ; Save BP on the stack.
            INT 10h ; Write pixel at CX,DX with color AL (BIOS AH=0Ch).
            POP BP ; Restore pixel counter after BIOS call.
            POP DI ; Restore row counter.
            POP SI ; Restore width.
            POP DX ; Restore Y coordinate.
            POP CX ; Restore X coordinate.
            POP BX ; Restore video page register.
            POP AX ; Restore pixel service and color.
            INC CX ; Move to next X pixel.
            DEC BP ; Decrease pixel count.
            JNZ RECT_PIXEL ; Repeat while pixels remain in row.
            POP CX ; Restore original row start X.
            INC DX ; Move to next Y row.
            DEC DI ; Decrease rows remaining.
            JNZ RECT_ROW ; Repeat while rows remain.
        RECT_DONE: ; End of drawing; get the saved registers back.
        POP BP ; Get BP back from the stack.
        POP DI ; Get DI back from the stack.
        POP SI ; Get SI back from the stack.
        POP DX ; Get DX back from the stack.
        POP CX ; Get CX back from the stack.
        POP BX ; Get BX back from the stack.
        POP AX ; Get AX back from the stack.
        RET ; Return to the next instruction after CALL.
    DRAW_RECTANGLE ENDP ; End DRAW_RECTANGLE procedure.

    ; Input AL=mood. A lower-priority event does not interrupt a higher-priority one.
    ; Preserves registers; the band is recomposed on the next step.

    ; ============================================================
    ; 10 - MOODS AND FINAL ARTWORK
    ; ============================================================
    ; About SET_BABY_MOOD
    ; AL=new mood. A lower value does not replace a higher-priority state.
    ; Records time in ticks and starting time using INT 1Ah.
    ; worried=0, happy= 1, surprise=2, sad=3
    SET_BABY_MOOD PROC NEAR ; Accept a mood by priority and set its timer.
        PUSH AX ; Save AX, which contains the requested emotion in AL.
        PUSH CX ; Save CX before reading the BIOS clock.
        PUSH DX ; Save DX before reading the BIOS clock.
        CMP AL, BABY_MOOD ; Compare the new emotion with the current emotion.
        ;JB=the first number of a CMP is less than the second in unsigned numbers
		JB BABY_MOOD_SET_DONE ; Reject lower-priority events (unsigned CF=1).
        MOV BABY_MOOD, AL ; Accept new mood priority and expression.
        MOV BABY_MOOD_DURATION, 14 ; happy ~0.77 s
        CMP AL, MOOD_SURPRISE ; Compare AL with surprised mood (2).
        JNE BABY_TEST_SAD ; Jump to BABY_TEST_SAD if ZF=0 (not equal).
        MOV BABY_MOOD_DURATION, 25 ; surprised ~1.37 s
    BABY_TEST_SAD: ; Check whether longer sad time is needed
        CMP AL, MOOD_SAD ; Compare AL with sad mood (3).
        JNE BABY_STORE_TIME ; Jump to BABY_STORE_TIME if ZF=0 (not equal).
        MOV BABY_MOOD_DURATION, 36 ; sad ~1.98 s
    BABY_STORE_TIME: ; Read clock and record mood start
        MOV AH, 00h ; Select BIOS clock read (00h).
        INT 1Ah ; Read BIOS clock ticks in CX:DX (AH=00h).
        MOV BABY_MOOD_START, DX ; Store DX in mood starting tick.
    BABY_MOOD_SET_DONE: ; Restore saved registers and return
        POP DX ; Get DX back from the stack.
        POP CX ; Get CX back from the stack.
        POP AX ; Get AX back from the stack.
        RET ; Return to the next instruction after CALL.
    SET_BABY_MOOD ENDP ; End SET_BABY_MOOD procedure.

    ; About UPDATE_BABY_MOOD
    ; If the mood is not the default, compares passed ticks with time.
    ; On end of the time, gets back BABY_MOOD to MOOD_WORRIED.
    UPDATE_BABY_MOOD PROC NEAR ; Restore the default mood after its time.
        CMP BABY_MOOD, MOOD_WORRIED ; Check if the default worried expression is already active.
        JE BABY_MOOD_UPDATE_DONE ; Default expression needs no timeout; return.
        MOV AH, 00h ; Select BIOS clock read (00h).
        INT 1Ah ; Read BIOS clock ticks in CX:DX (AH=00h).
        SUB DX, BABY_MOOD_START ; Calculate ticks passed since mood began.
        CMP DX, BABY_MOOD_DURATION ; Compare passed ticks with mood time.
        JB BABY_MOOD_UPDATE_DONE ; If not expired (unsigned CF=1), retain current expression.
        MOV BABY_MOOD, MOOD_WORRIED ; Store default worried mood (0) in current baby mood priority.
    BABY_MOOD_UPDATE_DONE: ; Return without further mood changes
        RET ; Return to the next instruction after CALL.
    UPDATE_BABY_MOOD ENDP ; End UPDATE_BABY_MOOD procedure.

    ; Returns SI without changing AX (row index).
    ; About SELECT_BABY_SPRITE
    ; Returns SI=OFFSET of the CGA sprite chosen by BABY_MOOD.
    ; Preserves AX so the procedure that called it can add the row index.
    SELECT_BABY_SPRITE PROC NEAR ; Choose the baby drawing and return its address in SI.
        MOV SI, OFFSET BABY_HUD_WORRIED ; Load the address of BABY_HUD_WORRIED into SI.
        CMP BABY_MOOD, MOOD_HAPPY ; Compare current baby mood priority with happy mood (1).
        JNE BABY_SELECT_SURPRISE ; Jump to BABY_SELECT_SURPRISE if ZF=0 (not equal).
        MOV SI, OFFSET BABY_HUD_HAPPY ; Load the address of BABY_HUD_HAPPY into SI.
        RET ; Return to the next instruction after CALL.
    BABY_SELECT_SURPRISE: ; Test surprised mood after happy check
        CMP BABY_MOOD, MOOD_SURPRISE ; Compare current baby mood priority with surprised mood (2).
        JNE BABY_SELECT_SAD ; Jump to BABY_SELECT_SAD if ZF=0 (not equal).
        MOV SI, OFFSET BABY_HUD_SURPRISE ; Load the address of BABY_HUD_SURPRISE into SI.
        RET ; Return to the next instruction after CALL.
    BABY_SELECT_SAD: ; Test sad mood after surprised check
        CMP BABY_MOOD, MOOD_SAD ; Compare current baby mood priority with sad mood (3).
        JNE BABY_SELECT_DONE ; Jump to BABY_SELECT_DONE if ZF=0 (not equal).
        MOV SI, OFFSET BABY_HUD_SAD ; Load the address of BABY_HUD_SAD into SI.
    BABY_SELECT_DONE: ; Return chosen baby sprite address
        RET ; Return to the next instruction after CALL.
    SELECT_BABY_SPRITE ENDP ; End SELECT_BABY_SPRITE procedure.

    ; Final screen: two happy sprites standing on the same ground line.
    ; About DRAW_HAPPY_PAIR
    ; Uses the same ASCII matrix for mother (scale 6) and baby (scale 4).
    ; Both figures end at Y=118; then draws a cyan ground line.
    DRAW_HAPPY_PAIR PROC NEAR ; Draw both happy penguins and their ground line.
        MOV BX, OFFSET HAPPY_PAIR_SPRITE ; Load the address of HAPPY_PAIR_SPRITE into BX.
        MOV CX, 76 ; Mother sprite origin X=76.
        MOV DX, 40 ; Mother sprite origin Y=40.
        MOV SI, 6 ; Scale mother cells to 6x6 pixels.
        CALL DRAW_SCALED_PAIR_SPRITE ; Draw the ASCII matrix at the requested scale.
        MOV BX, OFFSET HAPPY_PAIR_SPRITE ; Load the address of HAPPY_PAIR_SPRITE into BX.
        MOV CX, 166 ; Baby sprite origin X=166.
        MOV DX, 66 ; Baby sprite origin Y=66.
        MOV SI, 4 ; Scale baby cells to 4x4 pixels.
        CALL DRAW_SCALED_PAIR_SPRITE ; Draw the ASCII matrix at the requested scale.
        ;Draw the floor
		MOV CX, 72 ; Ground line starts at X=72.
        MOV DX, 118 ; Ground line Y=118, beneath both sprites.
        MOV SI, 158 ; Ground line width is 158 pixels.
        MOV DI, 1 ; Ground line height is one pixel.
        MOV AL, 1 ; Select cyan drawing color.
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        RET ; Return to the next instruction after CALL.
    DRAW_HAPPY_PAIR ENDP ; End DRAW_HAPPY_PAIR procedure.

    ; BX=15x13 ASCII matrix, CX/DX=origin, SI=scale.
    ; Black cells are skipped on the already cleared screen.
    ; About DRAW_SCALED_PAIR_SPRITE
    ; BX=matrix origin, CX/DX=position, SI=scale.
    ; BP serves as outer and inner counter, saving its value on the stack.
    ; Draws only nonblack colors; called on a cleared screen.
    DRAW_SCALED_PAIR_SPRITE PROC NEAR ; Draw the ASCII matrix at the requested scale.
        MOV BP, 13 ; Count 13 original rows.
    PAIR_ROW: ; Label to start a row.
        PUSH CX ; Save CX on the stack, Save the initial X coordinate.
        PUSH BP ; Save BP on the stack.
        MOV BP, 15 ; Count 15 original columns in this row.
    PAIR_CELL: ; Read and draw the next cell
        MOV AL, [BX] ; Reads the ASCII character stored at the BX address.
        INC BX ; Move BX by one (CF unchanged).
        SUB AL, '0' ; Convert ASCII character to numeric color index.
        JZ PAIR_NEXT ; Jump to PAIR_NEXT if ZF=1 (zero), If the color is black, skip the drawing.
        MOV DI, SI ;Set the height equal to the width to form a square.
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
    PAIR_NEXT: ; Move to next cell
        ADD CX, SI ;Add the scale to CX to move horizontally.
        DEC BP ; Subtract one from the column counter.
        JNZ PAIR_CELL ;If columns remain, repeat the cycle. ZF=0 (not zero).
        POP BP ; Recover the row counter in BP.
        POP CX ; Retrieves the initial X coordinate.
        ADD DX, SI ; Add SI to DX, Add the scale to DX to go down to the next row
        DEC BP ; Decrement BP by one (CF unchanged).
        JNZ PAIR_ROW ;If there are any rows left, repeat the outer loop. ZF=0 (not zero).
        RET ; Return to the next instruction after CALL.
    DRAW_SCALED_PAIR_SPRITE ENDP ; End DRAW_SCALED_PAIR_SPRITE procedure.

    ; =====================================================
    ; MOTHER AND CAGE: visual area independent of physics.
    ; =====================================================

    ; ============================================================
    ; 11 - CGA ANIMATION AND RESCUE
    ; ============================================================
    ; About DRAW_CAGE
    ; White upper cage border and continuous ground line to the baby.
    ; Interior bars are composed by DRAW_MAMA_BAND.
    DRAW_CAGE PROC NEAR ; Draw the fixed cage roof and ground line.
        ; Fixed borders. Bars are composed with the sprite.
        MOV CX, 16 ; Start cage roof at X=16.
        MOV DX, 18 ; Roof Y=18, above sprite band.
        MOV SI, CAGE_RIGHT - 16 + 1 ; Roof width includes both endpoints X=16 and X=240.
		;240−16+1=225
        MOV DI, 1 ; Draw a one-pixel-high roof.
        MOV AL, 3 ; Select white drawing color.
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        ; Continuous ground line from cage to baby.
        MOV DX, 46 ; Place the ground line at Y=46.
        MOV SI, 296 ; Extend ground line across cage and baby area.
        CALL DRAW_RECTANGLE ; Paint a rectangle pixel by pixel with BIOS video calls.
        RET ; Return to the next instruction after CALL.
    DRAW_CAGE ENDP ; End DRAW_CAGE procedure.

    ; About UPDATE_MAMA
    ; Every two observed ticks, adds MAMA_DIR (+4/-4) to MAMA_X.
    ; Clamps X and changes the sign of direction at endpoints; does not affect ball physics.
    ; Updates animation frame and draws again the upper band.
    UPDATE_MAMA PROC NEAR ; Move mother at timed intervals and redraw the band.
        MOV AH, 00h ; Select BIOS clock service.
        INT 1Ah ; Gets the current ticks.
        MOV AX, DX ; Copy the current BIOS tick from DX to AX.
        SUB AX, MAMA_LAST ; Calculate ticks passed since last movement.
        CMP AX, 2 ; Check two-tick movement interval.
        JB MAMA_UPDATE_DONE ; If too early, return without changing X.
        MOV MAMA_LAST, DX ; Save current tick as last movement.
        MOV AX, MAMA_DIR ; Load the movement direction into AX, which can be +4 or −4.
        ADD MAMA_X, AX ; Move mother horizontally.
        CMP MAMA_X, MAMA_MAX ;Compare its position with the right limit (204).
        JL MAMA_TEST_LEFT ; If it is still below 204, skip to checking the left limit.
        MOV MAMA_X, MAMA_MAX ; If it reached or exceeded 204, it sets its position to 204.
        MOV MAMA_DIR, -4 ; Reverse direction to left (-4).
        JMP MAMA_REDRAW ; Proceed to animation redraw.
    MAMA_TEST_LEFT: ; Left-limit check.
        CMP MAMA_X, MAMA_MIN ; Compare the position with the minimum (20)
        JG MAMA_REDRAW ; If X is greater than 20, keep the address and jump to redraw
        MOV MAMA_X, MAMA_MIN ; If it reached or exceeded the limit to the left, set X=20.
        MOV MAMA_DIR, 4 ; Reverse direction to right (+4).
    MAMA_REDRAW: ; Redraw start after movement.
        CALL UPDATE_MAMA_FRAME ; Update the walking frame if due.
        CALL DRAW_MAMA_BAND ; Draw mama, baby and the cage again.
    MAMA_UPDATE_DONE: ; End of the procedure.
        RET ; Return to MAIN.
    UPDATE_MAMA ENDP ; End movement procedure.

    ; Input DX=current BIOS tick. Alternates step every four ticks.
    ; Animation is independent of horizontal step.
    ; Preserves AX and DX. Only changes MAMA_FRAME and its clock.
    ; About UPDATE_MAMA_FRAME
    ; DX=current BIOS tick. After four ticks, toggles 0/1 with XOR.
    ; Preserves AX/DX; does not try to get back missed animation frames.
    UPDATE_MAMA_FRAME PROC NEAR ; Toggle animation frame after four BIOS ticks.
        PUSH AX ; Save AX on the stack,contains the direction of movement of the mother +4 or −4.
        MOV AX, DX ; Copy current tick from DX.
        SUB AX, MAMA_FRAME_LAST ; Calculate ticks passed since frame change.
        CMP AX, MAMA_FRAME_TICKS ;Compare the result with 4 ticks.
        JB MAMA_FRAME_DONE ;If less than 4 ticks have passed, it skips to the end keeping the current image.
        MOV MAMA_FRAME_LAST, DX ; Record new frame-change time.
        XOR MAMA_FRAME, 1 ; Toggle frame bit: 0 becomes 1 and 1 becomes 0.
    MAMA_FRAME_DONE: ; Common animation return.
        POP AX ; Get AX back from the stack.
        RET ; Return with DX unchanged.
    UPDATE_MAMA_FRAME ENDP ; End animation timer.

    ; Returns the appropriate sprite address in DATA through SI.
    ; Sign of MAMA_DIR selects profile; FRAME selects step.
    ; About SELECT_MAMA_SPRITE
    ; SI receives sprite address based on sign of MAMA_DIR and MAMA_FRAME.
    ; Left-facing versions are already mirrored in DATA; no runtime mirroring.
    SELECT_MAMA_SPRITE PROC NEAR ; Return the appropriate mother profile/frame in SI.
        CMP MAMA_DIR, 0 ; Compare signed mother movement step with 0.
        JL MAMA_SELECT_LEFT ; Jump to MAMA_SELECT_LEFT if signed less (SF differs from OF).
        MOV SI, OFFSET MAMA_RIGHT_1 ; Load the address of MAMA_RIGHT_1 into SI.
        CMP MAMA_FRAME, 0 ; Compare mother animation frame (0 or 1) with 0.
        JE MAMA_SELECT_DONE ; Jump to MAMA_SELECT_DONE if ZF=1 (equal).
        MOV SI, OFFSET MAMA_RIGHT_2 ;If the frame is 1, change SI to point to the second image..
        RET ; Return to the next instruction after CALL.
    MAMA_SELECT_LEFT: ; Label we arrive at if the direction is negative.
        MOV SI, OFFSET MAMA_LEFT_1 ; Load the direction of the first image to the left in YES.
        CMP MAMA_FRAME, 0 ; Compare mother animation frame (0 or 1) with 0.
        JE MAMA_SELECT_DONE ; If it is 0, it jumps to the end keeping the first image.
        MOV SI, OFFSET MAMA_LEFT_2 ; Load the address of MAMA_LEFT_2 into SI.
		;If it is 1, select the second image.
    MAMA_SELECT_DONE: ; Return the chosen frame address in SI
        RET ; Return to the next instruction after CALL.
    SELECT_MAMA_SPRITE ENDP ; End SELECT_MAMA_SPRITE procedure.

    ; Draw screen rows 19 to 45 without touching the HUD or game area.
    ; CGA 04h: 80 bytes per row; even/odd banks at 0000h/2000h.
    ; Offset = (y/2)*80 + (y MOD 2)*2000h + x/4.
    ; Mother's X is always a multiple of 4, allowing whole-byte copies.
    ; ES=B800h (video memory), DS still points to DATA.
    ; About DRAW_MAMA_BAND
    ; Writes directly to video: ES=B800h, DS=DATA, DF=0 during copy.
    ; BP goes through Y=19..45. Even/odd rows are in banks separated by 2000h.
    ; REP STOSW clears 80 bytes per row (320 pixels / 4).
    ; REP MOVSB copies 8 bytes per sprite row; each row in the drawing is repeated twice.
    ; OR 0C0h sets first pixel's bits in each byte to 11 for the bars.
    ; PUSHF/POPF gets back flags (including DF); ES and registers are restored.
    DRAW_MAMA_BAND PROC NEAR ; Draw the penguins and cage directly in CGA memory.
        PUSH AX ; Save AX on the stack.
        PUSH BX ; Save BX on the stack.
        PUSH CX ; Save CX on the stack.
        PUSH DX ; Save DX on the stack.
        PUSH SI ; Save SI on the stack.
        PUSH DI ; Save DI on the stack.
        PUSH BP ; Save BP on the stack.
        PUSH ES ; Save ES on the stack. Save the original extra segment.
        PUSHF ; Save FLAGS, including the direction flag.
        CLD ; Set DF=0 so SI and DI move forward during string instructions.
		;CLD sets the Direction Flag to zero, allowing you to advance to the next directions during copies.
        MOV AX, 0B800h ; Load CGA video segment B800h (physical B8000h).
        MOV ES, AX ; Point ES to CGA video memory for direct writes.
        MOV BP, 19 ; Start at screen row Y=19.
    MAMA_BAND_ROW: ; Draw the next screen row.
        MOV AX, BP ; Copy the Y coordinate into AX.
        SHR AX, 1 ; Divide Y by 2, dropping the fraction.
        MOV BX, 80 ; Load 80 in BX because each row occupies 80 bytes.
        MUL BX ; Calculate the row address: (Y / 2) * 80.
        MOV BX, AX ; Keep calculated row base in BX. 
        TEST BP, 1 ; Test bit 0 to identify odd Y. Check if BP is even or odd.
        JZ MAMA_EVEN_ROW ; If Y is even, use the first CGA memory area.
        ADD BX, 2000h ; If Y is odd, add 2000h for the second memory area.
		;We already have the initial offset of the row in BX.
    MAMA_EVEN_ROW: ; Video row address now ready.
        ; Black row background, 40 words = 80 bytes.
        MOV DI, BX ; DI receives the initial offset of the row.
        XOR AX, AX ; Set AX=0000h (eight black pixels per word).
        MOV CX, 40 ; Clear 40 words = 80 bytes.
        REP STOSW ; Write AX 40 times to ES:DI to clear 80 bytes.
        CMP BP, MAMA_Y ; Check whether current row is above sprites.
		;Compares the current row with Y=20.
        JB MAMA_BAR_ROW ; Skip sprite copies for the top empty row.
        ; Each sprite row is repeated twice vertically.
		;If we are at Y=19, omit the penguins and move on to drawing the bars.
        MOV AX, BP ; Copy screen Y.
        SUB AX, MAMA_Y ; Subtract 20, which is where the penguin image begins.
        SHR AX, 1 ; Divide by two: row in the drawing repeated twice.
        SHL AX, 1 ; Multiply row in the drawing by two.
        SHL AX, 1 ; Multiply again by two.
        SHL AX, 1 ; Multiply again by two: row in the drawing index times eight.
        CALL SELECT_MAMA_SPRITE ; Choose the mama drawing; SI holds its address.
        ADD SI, AX ; Add the row position to the drawing address to locate the specific row of the image.
        ;draw the mama penguin
		MOV DI, MAMA_X ; Load mother X coordinate.
        SHR DI, 1 ; Divide X by two.
        SHR DI, 1 ; Divide by 2 again to get X / 4 (byte position).
        ADD DI, BX ; Add current video row base.
        MOV CX, 8 ; Copy 8 bytes, which represent 32 pixels.
        REP MOVSB ; Copy bytes from DS:SI to ES:DI Copy the sprite row directly to video memory.
        ; Fixed baby: same height and CGA format as the mother.
        MOV AX, BP ; Copy screen Y for baby row in the drawing.
        SUB AX, MAMA_Y ; We subtract MAMA_Y (20) to get the row relative to the image.
        SHR AX, 1 ; Divide by two for vertical scaling.
        SHL AX, 1 ; Multiply row in the drawing by two.
        SHL AX, 1 ; Multiply again by two.
        SHL AX, 1 ; Multiply again by two (8 bytes per row in the drawing).
        CALL SELECT_BABY_SPRITE ; Choose the baby drawing; SI holds its address.
        ADD SI, AX ; Add the row position to the drawing address.
        MOV DI, BX ;We copy to DI the starting address of the video row that we keep in BX.
        ADD DI, BABY_HUD_X / 4 ; Add baby X/4 byte address.
        MOV CX, 8 ; Copy eight CGA bytes.
        REP MOVSB ; Transfer baby row to CGA memory.
    MAMA_BAR_ROW: ; Draw the cage bars over the penguins.
        ; White bars at x=16,32,...,240.
        ; OR changes only the two bits of the first pixel in each byte.
        MOV DI, BX ; Set DI to row base.
        ADD DI, 4 ; Add four bytes to reach x=16.
        MOV CX, 15 ; Prepare 15 bars from x=16 through x=240.
        CMP CAGE_OPEN, 0 ; Check if the cage is still closed.
        JE MAMA_BAR_LOOP ; If closed, draw all 15 bars.
        DEC CX ; If open, draw only 14 bars.
    MAMA_BAR_LOOP: ; Start next bar.
        OR BYTE PTR ES:[DI], 0C0h ; Set the first pixel in this byte to white (bits 11).
		;Draw a white pixel on the bar.
        ADD DI, 4 ; Move four bytes (16 pixels) to next bar.
        LOOP MAMA_BAR_LOOP ; Decrement CX and repeat until all bars drawn.
        INC BP ; Move screen row Y.
        CMP BP, MAMA_Y + MAMA_HEIGHT ; Check if Y reached 46, the end of the drawing area.
		;We compare BP with 20+26=46.
        JAE MAMA_BAND_DONE ; If Y >= 46 (unsigned), finish band draw.
        JMP MAMA_BAND_ROW ; Otherwise draw next row.
    MAMA_BAND_DONE: ; Finish drawing and restore the saved registers.
        POPF ; Restore FLAGS, including original DF.
        POP ES ; Get ES back from the stack.
        POP BP ; Get BP back from the stack.
        POP DI ; Get DI back from the stack.
        POP SI ; Get SI back from the stack.
        POP DX ; Get DX back from the stack.
        POP CX ; Get CX back from the stack.
        POP BX ; Get BX back from the stack.
        POP AX ; Get AX back from the stack.
        RET ; Return to the next instruction after CALL.
    DRAW_MAMA_BAND ENDP ; End DRAW_MAMA_BAND procedure.

    ; Victory: freeze physics, open door, and walk out.
    ; One step per BIOS tick; finishes without a key press.
    ; About RESCUE_MAMA
    ; Victory only. Opens last bar, makes baby happy and mother face right.
    ; Waits for BIOS clock changes; adds 8 pixels per step up to MAMA_EXIT_X.
    ; Ends at approximate bounding-box contact, without an additional pause.
    ; MAIN shows the final screen next; GAME_STATE is not changed here.
    RESCUE_MAMA PROC NEAR ; Open the cage and animate mother walking to the baby.
        CALL SOUND_STOP ; Stop any previous gameplay tone.
        MOV CAGE_OPEN, 1 ; Open cage door (skip last bar).
        MOV BABY_MOOD, MOOD_HAPPY ; Set baby to happy expression for reunion.
        MOV MAMA_DIR, 4 ; Face mother toward right-hand exit.
        CALL DRAW_MAMA_BAND ; Draw the opened cage and happy baby.
        MOV AH, 00h ; Select BIOS clock service.
        INT 1Ah ; Read clock ticks.
        MOV MAMA_LAST, DX ; Store current tick as rescue reference.
    RESCUE_WAIT: ; Wait for a new clock tick.
        MOV AH, 00h ; Select BIOS clock read service.
        INT 1Ah ; Read current clock ticks.
        CMP DX, MAMA_LAST ; Compare current low word with last step time.
        JE RESCUE_WAIT ; If unchanged, continue waiting.
        MOV MAMA_LAST, DX ; Record time of new rescue step.
        ;move mama penguin to baby penguin
		ADD MAMA_X, 8 ; Move mother eight pixels toward baby.
        CMP MAMA_X, MAMA_EXIT_X ; Compare your position with the meeting point.
        JB RESCUE_STEP ; If not yet there, draw this intermediate step.
        MOV MAMA_X, MAMA_EXIT_X ; Set mama X to the meeting point.
    RESCUE_STEP: ; Draw the current rescue step.
        CALL UPDATE_MAMA_FRAME ; Move walking frame if due.
        CALL DRAW_MAMA_BAND ; Draw the penguins and the open cage again.
        CMP MAMA_X, MAMA_EXIT_X ; Check if the mother arrived at the meeting point.
        JB RESCUE_WAIT ; If not, wait for next tick.
        ; When the sprite boxes meet, move without delay
        ; to the victory screen (no floating pause).
        RET ; Return to MAIN for victory screen.
    RESCUE_MAMA ENDP ; End rescue procedure.

    ; =====================================================
    ; PC SPEAKER: PIT 8253/8254 channel 2, no waiting for a key wait.
    ; Input AX=divisor, BX=time in BIOS ticks (~55 ms).
    ; Preserves registers; new events replace the tone.
    ; =====================================================

    ; ============================================================
    ; 12 - SOUND VIA I/O PORTS
    ; ============================================================
    ; About SOUND_PLAY
    ; AX=PIT divisor, BX=time in BIOS ticks.
    ; 43h receives B6h: channel 2, low/high byte, square wave (mode 3), binary.
    ; 42h receives BL first and then BH. 61h enables bits 0 and 1.
    ; Returns immediately; hardware continues the tone and SOUND_UPDATE stops it.
    ; A new sound can replace the previous one.
	;use PIT= Programmable Interval Timer, with channel 2 to generate de frecuency
    SOUND_PLAY PROC NEAR ; Start PIT channel 2 tone with AX divisor and BX time.
        PUSH AX ; Save AX on the stack.
        PUSH BX ; Save BX on the stack.
        PUSH CX ; Save CX on the stack.
        PUSH DX ; Save DX on the stack.
        MOV SOUND_DURATION, BX ; Save sound duration in BIOS ticks.
        PUSH AX ; Save AX again, which contains the divisor.
        MOV AH, 00h ; Select BIOS clock service.
        INT 1Ah ; Read BIOS ticks in CX:DX, Gets the current ticks.
        MOV SOUND_START, DX ; Save low 16 bits of the starting tick.
        POP AX ; Get back original divisor in AX.
        MOV BX, AX ; Copy divisor to BX so BL/BH survive changes to AL.
        ;set pit
		MOV AL, 0B6h ; Prepare PIT control byte B6h (channel 2, low byte/high byte, mode 3, binary).
        OUT 43h, AL ; Write control byte to PIT port 43h.
		; send the divisor
        MOV AL, BL ; Load divisor low byte.
        OUT 42h, AL ; Write low byte to PIT channel 2 data port 42h.
        MOV AL, BH ; Load divisor high byte.
        OUT 42h, AL ; Write high byte to same port 42h.
		;turn on the speaker
        IN AL, 61h ; Read current speaker control port 61h.
        OR AL, 03h ; Set bits 0 and 1; keep other bits.
        OUT 61h, AL ; Write enabled speaker control back to port 61h.
        MOV SOUND_ACTIVE, 1 ; Record that a tone is active.
        POP DX ; Get DX back from the stack.
        POP CX ; Get CX back from the stack.
        POP BX ; Get BX back from the stack.
        POP AX ; Get AX back from the stack.
        RET ; Return to the next instruction after CALL.
    SOUND_PLAY ENDP ; End SOUND_PLAY procedure.

    ; About SOUND_WALL
    ; Short bounce only if no other sound is active, to avoid interruption.
    SOUND_WALL PROC NEAR ; Play a short bounce tone only when no tone is active.
        CMP SOUND_ACTIVE, 0 ; Check if a sound is playing.
        JNE WALL_SOUND_DONE ; Jump to WALL_SOUND_DONE if ZF=0 (not equal).
        PUSH AX ; Save AX on the stack before modify
        PUSH BX ; Save BX on the stack before modify
        MOV AX, TONE_BOUNCE ; Load AX with bounce divisor (about 700 Hz).
        MOV BX, 1 ; Set bounce time to one BIOS tick.
        CALL SOUND_PLAY ; Start PIT channel 2 tone with AX divisor and BX time.
        POP BX ; Get BX back from the stack, restore the registers
        POP AX ; Get AX back from the stack, resotre the registers
    WALL_SOUND_DONE: ; Return without interrupting an active sound
        RET ; Return to the next instruction after CALL.
    SOUND_WALL ENDP ; End SOUND_WALL procedure.

    ; About SOUND_UPDATE
    ;This procedure checks whether the sound duration has expired.
	
    SOUND_UPDATE PROC NEAR ; Stop an active tone when its time ends.
        CMP SOUND_ACTIVE, 0 ; Check if a sound is playing.
        JE SOUND_UPDATE_DONE ; Jump to SOUND_UPDATE_DONE if ZF=1 (equal).
        PUSH AX ; Save AX on the stack.
        PUSH CX ; Save CX on the stack.
        PUSH DX ; Save DX on the stack.
        MOV AH, 00h ; Select BIOS clock read (00h).
        INT 1Ah ; Read BIOS clock ticks in CX:DX (AH=00h).
		;Calculates the ticks elapsed since the sound started.
        SUB DX, SOUND_START ; Calculate ticks passed since the tone began.
        CMP DX, SOUND_DURATION ; Check whether the requested tone time is over.
        JB SOUND_STILL_ON ; If passed < time (unsigned), leave tone active.
        CALL SOUND_STOP ; Disable the PC speaker and clear its active flag.
    SOUND_STILL_ON: ; Restore saved registers whether the sound ended or not
        POP DX ; Get DX back from the stack.
        POP CX ; Get CX back from the stack.
        POP AX ; Get AX back from the stack.
    SOUND_UPDATE_DONE: ; Return when tone is absent or checked
        RET ; Return to the next instruction after CALL.
    SOUND_UPDATE ENDP ; End SOUND_UPDATE procedure.

    ; About SOUND_STOP
    ; Reads port 61h, clears bits 0 and 1 with AND FCh, and writes back.
    ; Preserves the other port bits. SOUND_ACTIVE becomes zero.
    SOUND_STOP PROC NEAR ; Disable the PC speaker and clear its active flag.
        PUSH AX ; Save AX on the stack.
        IN AL, 61h ; Read speaker control byte from port 61h.
        AND AL, 0FCh ; Clear bits 0 and 1 only (FCh mask).
		;Turn off bits 0 and 1 using AND.
        OUT 61h, AL ; Write the byte back to port 61h to turn off the speaker.
        MOV SOUND_ACTIVE, 0 ; Clear software tone-active flag.
        POP AX ; Get AX back from the stack.
        RET ; Return to procedure that called it.
    SOUND_STOP ENDP ; End speaker stop procedure.

CODE ENDS ; End code segment.
END MAIN ; End assembly module and declare MAIN as start point.
