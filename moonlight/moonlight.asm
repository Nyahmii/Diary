; =====================================================================
;  MOONLIGHT DIARY v3  -  Silver Millennium cyberdeck journal for KolibriOS
;  Pure FASM, no libraries. Includes EB Garamond (SIL OFL), 16 color
;  inline emojis (emojis.bin), and 90s Sailor Moon cameos.
;
;  Files:   Saves standard Markdown YYYY-MM-DD.MD (also reads legacy .TXT!)
;           with real UTF-8 emojis and Markdown styling.
;
;  Keys:    Ctrl+S save  |  Ctrl+T today  |  Ctrl+F expand/cozy
;           Ctrl+B **bold**  |  Ctrl+I *italic*  |  Ctrl+U __underline__
;           Ctrl+X ~~strike~~  |  Ctrl+Y ==highlight==  |  Ctrl+E emojis
;           Ctrl+D theme (Ivory / Night / Sakura / Moonstone)
;           Ctrl+G cameo gallery (7 Sailor Moon lockets + Silver Crystal)
;           Ctrl+K timestamp  |  Ctrl+Z undo/redo  |  Ctrl+P prompts
;           Ctrl+L lock / set PIN  |  Ctrl+O manage PIN (when unlocked)
; =====================================================================

        use32
        org     0

        db      'MENUET01'
        dd      1
        dd      START
        dd      I_END
        dd      MEM_END
        dd      STACK_TOP
        dd      params
        dd      app_path

; ------------------------------ layout ------------------------------
MAX_W      = 1280               ; framebuffer stride (supports up to 1280x800)
MAX_H      = 800
W_INIT     = 720                ; default cozy window client size
H_INIT     = 440
LEFT_W     = 256                ; night-sky side
PX         = 264                ; paper page left/top
PY         = 10
TX         = PX+36              ; text margin on the page
BAR_Y      = PY+86              ; formatting & emoji ribbon
TRAY_Y     = PY+108             ; floating 16-emoji picker tray
TY         = PY+110             ; first writing line
LINE_H     = 21
EMOJI_SZ   = 14
EMOJI_CNT  = 16
FILE_MAX   = TEXT_MAX*4+64
LCX        = LEFT_W/2
CAL_X      = 23
CAL_Y      = 246
CELL_W     = 30
CELL_H     = 21
CHARM_STEP = 42
MOTH_X equ 76.0
CAMEO_SIZE = 96
CAMEO_COUNT = 7                 ; 7 Sailor Moon lockets + #7 Silver Crystal = 8 modes
THEME_COUNT = 4                 ; Ivory, Night, Sakura, Moonstone
BTN_W      = 58
BTN_L      = TX
TEXT_MAX   = 12000
HEAD_LEN   = 10                 ; "charm: N",13,10

; ------------------------------ colours -----------------------------
C_IVORY    = 0xFDF6F0
C_RULE     = 0xEFE0E4
C_INK      = 0x2E2448
C_SOFTINK  = 0x8C7E9E
C_GOLD     = 0xF0CE86
C_GOLD_D   = 0xC49448
C_ROSE     = 0xC96B92
C_PINK     = 0xF69EC4
C_MIST     = 0xB8ACD8
C_NIGHT    = 0x1E163D
C_WARN     = 0xC43B5E

; midnight starlight paper palette (theme 1)
C_DK_PAPER = 0x1A1533
C_DK_RULE  = 0x2F2656
C_DK_INK   = 0xF5ECF9
C_DK_SOFT  = 0xB2A2CC
C_DK_DATE  = 0xF5A4C8
C_DK_WARN  = 0xFF7B9E
C_DK_HINT  = 0x7A6C99

; sakura blossom paper palette (theme 2)
C_SK_PAPER = 0xFCECF3
C_SK_RULE  = 0xEED0DF
C_SK_INK   = 0x3A2146
C_SK_SOFT  = 0x9B7298
C_SK_DATE  = 0xC85284
C_SK_WARN  = 0xC43558
C_SK_HINT  = 0xBF9BB6

; silver moonstone paper palette (theme 3)
C_MN_PAPER = 0xEEF0FA
C_MN_RULE  = 0xD6DAEE
C_MN_INK   = 0x24264A
C_MN_SOFT  = 0x787EA0
C_MN_DATE  = 0x8C62AA
C_MN_WARN  = 0xBC3D60
C_MN_HINT  = 0x9CA2BE

; ------------------------------ shapes ------------------------------
S_ELLIPSE  = 0
S_SPARK    = 1
S_GLOW     = 2
S_RING     = 3
S_KITE     = 4
S_MOON     = 5
S_LEAF     = 6                  ; pointed at both ends
S_EGG      = 7                  ; wide at one end
S_DROP     = 8                  ; round at one end, pointed at the other
S_CRESCENT = 9                  ; Sailor Moon golden crescent

macro mcall a,b,c,d,e,f {
  if ~ f eq
        mov     edi, f
  end if
  if ~ e eq
        mov     esi, e
  end if
  if ~ d eq
        mov     edx, d
  end if
  if ~ c eq
        mov     ecx, c
  end if
  if ~ b eq
        mov     ebx, b
  end if
  if ~ a eq
        mov     eax, a
  end if
        int     0x40
}

; shape type, cx, cy, rx, ry, angle, colour, alpha(0..256)
macro shape t,x,y,rx,ry,ang,col,al {
        push    dword al
        push    dword col
        push    dword ang
        push    dword ry
        push    dword rx
        push    dword y
        push    dword x
        push    dword t
        call    draw_shape
}

macro frame_box x,y,w,h,col,al {
        push    dword al
        push    dword col
        push    dword h
        push    dword w
        push    dword y
        push    dword x
        call    draw_frame_box
}

; a hairline that fades out at both ends
macro fade_rule x,y,w,col,al {
        push    dword al
        push    dword col
        push    dword w
        push    dword y
        push    dword x
        call    draw_fade_rule
}

macro rect x,y,w,h,col,al {
        push    dword al
        push    dword col
        push    dword h
        push    dword w
        push    dword y
        push    dword x
        call    fill_rect
}

F_TITLE    = 0
F_BODY     = 1
F_SMALL    = 2

; text font, x, y, colour, string        ctext centres it on x
macro text f,x,y,col,str {
        mov     edx, str
        mov     edi, x
        mov     ebx, y
        mov     ecx, col
        mov     eax, f
        call    put_text
}
macro ctext f,x,y,col,str {
        mov     edx, str
        mov     edi, x
        mov     ebx, y
        mov     ecx, col
        mov     eax, f
        call    put_centred
}

; =====================================================================
START:
        mov     edi, BSS_START          ; clean working memory
        mov     ecx, (BSS_END-BSS_START)/4
        xor     eax, eax
        cld
        rep stosd
        fninit
        mcall   40, 0xC0000027          ; redraw, key, button, mouse
        mcall   66, 1, 0                ; ASCII keys
        mov     [cur_w], W_INIT
        mov     [cur_h], H_INIT
        call    recalc_layout
        mov     dword [layer], MAX_W
        mov     eax, [cur_h]
        mov     dword [layer+4], eax
        call    apply_theme
        call    init_storage
        call    load_seal_pin
        call    read_today
        mov     eax, [today_y]
        mov     [cur_y], eax
        mov     eax, [today_m]
        mov     [cur_m], eax
        mov     eax, [today_d]
        mov     [cur_d], eax
        mov     [mood_drawn], -1
        call    font_setup
        call    paint_backdrop
        call    scan_month
        call    load_day
        call    paint_all
        call    compose
        call    draw_window

main_loop:
        mcall   23, 9                   ; about 11 frames a second
        test    eax, eax
        jz      on_tick
        cmp     eax, 1
        je      on_redraw
        cmp     eax, 2
        je      on_key
        cmp     eax, 3
        je      on_button
        cmp     eax, 6
        je      on_mouse
        jmp     main_loop

on_redraw:
        call    draw_window
        jmp     main_loop

on_button:
        mcall   17
        cmp     ah, 1
        jne     main_loop
quit:
        cmp     [dirty], 0
        je      .bye
        call    save_day
        test    eax, eax
        jz      .bye
        cmp     [close_warned], 0       ; could not save: warn once, then
        jne     .bye                    ; let a second click close anyway
        mov     [close_warned], 1
        mov     [status], st_closefail
        call    refresh_page
        jmp     main_loop
.bye:
        mcall   -1

on_tick:
        call    animate
        jmp     main_loop

; the timeout only fires when nothing else happens, so key and mouse
; handling calls this too, to keep the moth moving
animate:
        mcall   26, 9
        mov     ecx, eax
        sub     ecx, [last_frame]
        cmp     ecx, 8
        jb      .ret
        mov     [last_frame], eax
        inc     [frame]
        cmp     [burst], 0
        je      @f
        dec     [burst]
@@:
        cmp     [usb_ready], 0          ; watch for a late-plugged USB stick
        jne     .usb_ok
        inc     [usb_poll]
        cmp     [usb_poll], 12          ; roughly once a second
        jb      .noauto
        mov     [usb_poll], 0
        call    check_late_usb
        jmp     .noauto
.usb_ok:
        cmp     [status], st_usb_save   ; wait for user confirmation before overwriting
        je      .noauto
        cmp     [dirty], 0              ; autosave after 8 quiet seconds
        je      .noauto
        sub     eax, [last_edit]
        cmp     eax, 800
        jb      .noauto
        mcall   26, 9
        mov     [last_edit], eax        ; retry later if this one fails
        call    save_day
        test    eax, eax
        jz      @f
        cmp     [close_warned], 0       ; keep the "close again" message
        je      @f
        mov     [status], st_closefail
@@:
        call    refresh_page
.noauto:
        test    [frame], 7
        jnz     @f
        cmp     [sealed], 0
        jne     @f
        call    paint_caret
@@:
        call    compose
        call    show_left
        mcall   26, 9
        mov     [last_frame], eax
.ret:
        ret

; ----------------------------- keyboard ------------------------------
on_key:
        mcall   2
        cmp     al, 1
        je      .done
        test    al, al
        jnz     on_key
        mov     ecx, eax
        shr     ecx, 16                 ; cl = scancode
        movzx   eax, ah
        cmp     cl, 0x3B                ; F1..F10, F11, F12 look like
        jb      @f                      ; letters in ASCII mode: skip
        cmp     cl, 0x44
        jbe     on_key
        cmp     cl, 0x57
        je      on_key
        cmp     cl, 0x58
        je      on_key
@@:
        call    handle_key
        mov     [keys_seen], 1
        jmp     on_key
.done:
        cmp     [keys_seen], 0
        je      @f
        mov     [keys_seen], 0
        call    refresh_page
@@:
        call    animate
        jmp     main_loop

handle_key:                             ; eax = character
        cmp     [sealed], 0
        jne     handle_seal_key
        cmp     al, 27                  ; Esc closes emoji tray
        jne     @f
        mov     [emoji_open], 0
        ret
@@:
        cmp     al, 19                  ; Ctrl+S  save
        je      save_with_sparkle
        cmp     al, 20                  ; Ctrl+T  today
        je      go_today
        cmp     al, 2                   ; Ctrl+B  **bold**
        je      fmt_bold
        cmp     al, 9                   ; Ctrl+I  *italic*
        je      fmt_italic
        cmp     al, 21                  ; Ctrl+U  __underline__
        je      fmt_under
        cmp     al, 24                  ; Ctrl+X  ~~strikethrough~~
        je      fmt_strike
        cmp     al, 25                  ; Ctrl+Y  ==highlight==
        je      fmt_hilite
        cmp     al, 5                   ; Ctrl+E  toggle emoji picker tray
        je      toggle_emoji
        cmp     al, 4                   ; Ctrl+D  cycle 4 Sailor Moon themes
        je      toggle_dark
        cmp     al, 6                   ; Ctrl+F  expand / cozy window
        je      toggle_full
        cmp     al, 7                   ; Ctrl+G  cycle Sailor Moon cameo / crystal
        je      toggle_mascot
        cmp     al, 11                  ; Ctrl+K  insert current time stamp
        je      stamp_time
        cmp     al, 16                  ; Ctrl+P  cycle nightly prompt
        je      cycle_prompt
        cmp     al, 12                  ; Ctrl+L  Moon Seal lock / set PIN
        je      toggle_seal
        cmp     al, 15                  ; Ctrl+O  manage PIN (when unlocked)
        je      open_pin_mgr
        cmp     al, 26                  ; Ctrl+Z  undo / redo last edit
        je      do_undo
        cmp     al, 183
        je      next_day
        cmp     al, 184
        je      prev_day
        cmp     al, 8
        je      key_backspace
        cmp     al, 182
        je      key_delete
        cmp     al, 13
        je      .enter
        cmp     al, 176
        je      key_left
        cmp     al, 179
        je      key_right
        cmp     al, 178
        je      key_up
        cmp     al, 177
        je      key_down
        cmp     al, 180
        je      key_home
        cmp     al, 181
        je      key_end
        cmp     al, 185
        je      .no
        cmp     al, 32
        jb      .no
        cmp     al, 127
        je      .no
        jmp     insert_char
.enter:
        mov     al, 10
        jmp     insert_char
.no:
        ret

; ----------------- cyberdeck toggles & Moon Seal ---------------------
recalc_layout:
        pushad
        mov     eax, [cur_w]
        sub     eax, PX+10
        mov     [cur_pw], eax
        mov     ebx, eax
        shr     ebx, 1
        add     ebx, PX
        mov     [cur_pcx], ebx
        mov     [ix], ebx
        fild    [ix]
        fstp    [cur_pcx_f]
        lea     edx, [ebx-139]
        mov     [bar_x], edx
        lea     edx, [ebx-148]
        mov     [tray_x], edx
        lea     edx, [ebx-66]
        mov     [seal_btn_x], edx
        sub     ebx, 84
        mov     [cur_charm_x], ebx
        sub     ebx, 20
        mov     [cur_charm_x20], ebx
        sub     eax, 72
        mov     [cur_tw], eax
        add     eax, 20
        mov     [cur_tw20], eax
        mov     eax, [cur_tw]
        add     eax, TX-BTN_W
        mov     [cur_btn_r], eax
        mov     eax, PX
        add     eax, [cur_pw]
        sub     eax, 24
        mov     [ix], eax
        fild    [ix]
        fstp    [cur_scroll_x]
        sub     eax, 34
        mov     [cur_full_x], eax

        mov     eax, [cur_h]
        mov     [ix], eax
        fild    [ix]
        fstp    [cur_h_f]
        add     eax, 120
        mov     [ix], eax
        fild    [ix]
        fstp    [cur_hill1_y]
        add     eax, 10
        mov     [ix], eax
        fild    [ix]
        fstp    [cur_hill2_y]
        mov     eax, [cur_h]
        sub     eax, 32
        mov     [ix], eax
        fild    [ix]
        fstp    [cur_fly_y]

        mov     eax, [cur_h]
        sub     eax, 20
        mov     [cur_ph], eax
        mov     ebx, eax
        shr     ebx, 1
        add     ebx, PY-28
        mov     [cur_seal_y], ebx
        mov     [ix], ebx
        fild    [ix]
        fstp    [cur_seal_yf]

        add     eax, PY-52
        mov     [cur_charm_y], eax
        mov     [ix], eax
        fild    [ix]
        fstp    [cur_charm_yf]
        lea     ebx, [eax-13]
        mov     [cur_charm_y13], ebx
        lea     ebx, [eax+14]
        mov     [cur_charm_y14], ebx
        lea     ebx, [eax-19]
        mov     [cur_charm_y19], ebx

        sub     eax, TY+22
        xor     edx, edx
        mov     ecx, LINE_H
        div     ecx
        cmp     eax, 8
        jae     @f
        mov     eax, 8
@@:
        mov     [cur_rows], eax
        imul    eax, LINE_H
        mov     [cur_rows_px], eax
        add     eax, TY-10
        mov     [ix], eax
        fild    [ix]
        fstp    [cur_scroll_y]
        popad
        ret

apply_theme:
        mov     eax, [dark_mode]
        cmp     eax, 1
        je      .dark
        cmp     eax, 2
        je      .sakura
        cmp     eax, 3
        je      .moon
        mov     [col_paper], C_IVORY
        mov     [col_rule], C_RULE
        mov     [col_ink], C_INK
        mov     [col_soft], C_SOFTINK
        mov     [col_date], C_ROSE
        mov     [col_warn], C_WARN
        mov     [col_hint], 0xB8A5BA
        mov     [col_hilite], 0xFBE498
        mov     [ink_pal_ptr], ink_pal_light
        mov     [col_btn_save], C_NIGHT
        mov     [col_caret_xor], C_IVORY xor C_INK
        ret
.dark:
        mov     [col_paper], C_DK_PAPER
        mov     [col_rule], C_DK_RULE
        mov     [col_ink], C_DK_INK
        mov     [col_soft], C_DK_SOFT
        mov     [col_date], C_DK_DATE
        mov     [col_warn], C_DK_WARN
        mov     [col_hint], C_DK_HINT
        mov     [col_hilite], 0x5E4A24
        mov     [ink_pal_ptr], ink_pal_dark
        mov     [col_btn_save], 0x46265C
        mov     [col_caret_xor], C_DK_PAPER xor C_DK_INK
        ret
.sakura:
        mov     [col_paper], C_SK_PAPER
        mov     [col_rule], C_SK_RULE
        mov     [col_ink], C_SK_INK
        mov     [col_soft], C_SK_SOFT
        mov     [col_date], C_SK_DATE
        mov     [col_warn], C_SK_WARN
        mov     [col_hint], C_SK_HINT
        mov     [col_hilite], 0xF9DE92
        mov     [ink_pal_ptr], ink_pal_light
        mov     [col_btn_save], 0x5C2858
        mov     [col_caret_xor], C_SK_PAPER xor C_SK_INK
        ret
.moon:
        mov     [col_paper], C_MN_PAPER
        mov     [col_rule], C_MN_RULE
        mov     [col_ink], C_MN_INK
        mov     [col_soft], C_MN_SOFT
        mov     [col_date], C_MN_DATE
        mov     [col_warn], C_MN_WARN
        mov     [col_hint], C_MN_HINT
        mov     [col_hilite], 0xF5E096
        mov     [ink_pal_ptr], ink_pal_light
        mov     [col_btn_save], 0x262858
        mov     [col_caret_xor], C_MN_PAPER xor C_MN_INK
        ret

; ----------------- rich Markdown formatting & emojis -----------------
fmt_bold:
        mov     esi, s_md_bold
        mov     ecx, 2
        jmp     insert_pair
fmt_italic:
        mov     esi, s_md_ital
        mov     ecx, 1
        jmp     insert_pair
fmt_under:
        mov     esi, s_md_under
        mov     ecx, 2
        jmp     insert_pair
fmt_strike:
        mov     esi, s_md_strike
        mov     ecx, 2
        jmp     insert_pair
fmt_hilite:
        mov     esi, s_md_hilite
        mov     ecx, 2
; insert ASCIIZ string esi at caret, then move caret back ecx chars
insert_pair:
        push    ecx
        call    save_undo
.ins:
        lodsb
        test    al, al
        jz      .back
        push    esi
        call    insert_char
        pop     esi
        jmp     .ins
.back:
        pop     ecx
        sub     [caret], ecx
        jns     @f
        mov     [caret], 0
@@:
        call    follow_caret
        ret

; eax = color index 0..5 -> insert {color}{/} with caret inside
insert_color_tag:
        mov     esi, [color_tags+eax*4]
        mov     ecx, 3                  ; step back over "{/}"
        jmp     insert_pair

toggle_emoji:
        xor     [emoji_open], 1
        ret

insert_emoji_byte:                      ; al = 0x80..0x8F
        mov     [emoji_open], 0
        push    eax
        call    save_undo
        pop     eax
        jmp     insert_char

toggle_dark:
        inc     [dark_mode]
        cmp     [dark_mode], THEME_COUNT
        jb      @f
        mov     [dark_mode], 0
@@:
        call    apply_theme
        mov     [mood_drawn], -1
        call    paint_paper_backdrop
        jmp     refresh_page

toggle_full:
        pushad
        cmp     [cur_w], W_INIT+40
        ja      .to_cozy
        cmp     [cur_h], H_INIT+40
        ja      .to_cozy
        ; expand to fill KolibriOS desktop working area!
        mcall   48, 5                   ; eax = left<<16|right, ebx = top<<16|bottom
        mov     ecx, ebx
        mov     edx, eax
        shr     edx, 16                 ; left
        and     eax, 0xFFFF             ; right
        sub     eax, edx                ; w - 1
        mov     esi, ecx
        shr     esi, 16                 ; top
        and     ecx, 0xFFFF             ; bottom
        sub     ecx, esi                ; h - 1
        mov     ebx, edx
        mov     edx, eax
        mov     eax, esi
        mov     esi, ecx
        mov     ecx, eax
        mcall   67
        popad
        ret
.to_cozy:
        mcall   48, 4                   ; skin height
        lea     esi, [H_INIT+4+eax]
        mcall   67, 60, 40, W_INIT+9
        popad
        ret

toggle_mascot:
        inc     [mascot]
        cmp     [mascot], CAMEO_COUNT+1
        jb      @f
        mov     [mascot], 0
@@:
        mov     [burst], BURST_LEN
        ret

; insert a cozy 12-hour timestamp like " -- 11:24 PM -- " at the caret (Ctrl+K)
stamp_time:
        call    save_undo
        mcall   3                       ; al=hour BCD, ah=min BCD
        mov     ebx, eax
        call    bcd                     ; eax = 0..23
        mov     edx, 'AM'
        cmp     eax, 12
        jb      @f
        mov     edx, 'PM'
@@:
        cmp     eax, 12
        jbe     @f
        sub     eax, 12
@@:
        test    eax, eax
        jnz     @f
        mov     eax, 12
@@:
        mov     edi, tmp
        mov     dword [edi], ' -- '
        add     edi, 4
        mov     ecx, 2
        cmp     eax, 10
        jae     @f
        dec     ecx
@@:
        call    put_dec
        mov     al, ':'
        stosb
        mov     eax, ebx
        shr     eax, 8
        call    bcd
        mov     ecx, 2
        call    put_dec
        mov     al, ' '
        stosb
        mov     ax, dx
        stosw
        mov     dword [edi], ' -- '
        add     edi, 4
        mov     byte [edi], 0
        mov     esi, tmp
.ins:
        lodsb
        test    al, al
        jz      .done
        push    esi
        call    insert_char
        pop     esi
        jmp     .ins
.done:
        ret

save_undo:
        pushad
        mov     eax, [text_len]
        mov     [undo_len], eax
        mov     eax, [caret]
        mov     [undo_caret], eax
        mov     esi, textbuf
        mov     edi, undo_buf
        mov     ecx, [text_len]
        rep movsb
        mov     [undo_valid], 1
        popad
        ret

do_undo:
        cmp     [undo_valid], 0
        je      .ret
        pushad
        ; swap textbuf <-> undo_buf so Ctrl+Z also works as Redo!
        mov     esi, textbuf
        mov     edi, filebuf
        mov     ecx, [text_len]
        rep movsb
        mov     eax, [text_len]
        mov     ebx, [caret]

        mov     esi, undo_buf
        mov     edi, textbuf
        mov     ecx, [undo_len]
        mov     [text_len], ecx
        rep movsb
        mov     ecx, [undo_caret]
        mov     [caret], ecx

        mov     esi, filebuf
        mov     edi, undo_buf
        mov     [undo_len], eax
        mov     [undo_caret], ebx
        mov     ecx, eax
        rep movsb
        popad
        jmp     mark_dirty
.ret:
        ret

cycle_prompt:
        inc     [prompt_idx]
        cmp     [prompt_idx], PROMPT_COUNT
        jb      @f
        mov     [prompt_idx], 0
@@:
        ret

toggle_seal:
        mov     [emoji_open], 0
        mov     [sealed], 1             ; 1 = locked / veiled
        mov     [pin_entered], 0
        mov     [seal_err], 0
        ret

open_pin_mgr:
        mov     [emoji_open], 0
        mov     [pin_entered], 0
        mov     [seal_err], 0
        cmp     [pin_len], 0
        je      .start_setup
        mov     [sealed], 4             ; 4 = manage PIN (Change / Remove)
        ret
.start_setup:
        mov     [sealed], 2             ; 2 = enter new 4-digit PIN
        ret

handle_seal_key:
        cmp     al, 27                  ; Esc cancels setup/manage modes (2,3,4)
        jne     .not_esc
        cmp     [sealed], 1
        je      .ret
        mov     [sealed], 0
        mov     [pin_entered], 0
        mov     [seal_err], 0
        ret
.not_esc:
        cmp     [sealed], 4
        je      .ret
        cmp     [sealed], 1
        jne     .pin_mode
        cmp     [pin_len], 0
        jne     .pin_mode
        cmp     al, 12                  ; Ctrl+L unseals when no PIN is set
        jne     .ret
        mov     [sealed], 0
        mov     [burst], BURST_LEN
        ret
.pin_mode:
        cmp     al, 8                   ; Backspace
        jne     .digit
        cmp     [pin_entered], 0
        je      .ret
        dec     [pin_entered]
        mov     [seal_err], 0
        ret
.digit:
        cmp     al, '0'
        jb      .ret
        cmp     al, '9'
        ja      .ret
        mov     [seal_err], 0
        mov     ecx, [pin_entered]
        cmp     ecx, 4
        jae     .ret
        mov     [pin_in+ecx], al
        inc     ecx
        mov     [pin_entered], ecx
        cmp     ecx, 4
        jb      .ret
        ; four digits entered! branch by seal mode (1=unlock, 2=new1, 3=confirm)
        mov     eax, dword [pin_in]
        cmp     [sealed], 2
        je      .got_new1
        cmp     [sealed], 3
        je      .got_new2
        ; mode 1: unlock
        cmp     eax, dword [pin_buf]
        jne     .bad_pin
        mov     [sealed], 0
        mov     [pin_entered], 0
        mov     [burst], BURST_LEN
        ret
.got_new1:
        mov     dword [pin_tmp], eax
        mov     [pin_entered], 0
        mov     [sealed], 3             ; confirm PIN
        ret
.got_new2:
        cmp     eax, dword [pin_tmp]
        jne     .mismatch
        mov     dword [pin_buf], eax
        mov     [pin_len], 4
        call    save_seal_pin
        mov     [sealed], 0
        mov     [pin_entered], 0
        mov     [burst], BURST_LEN
        ret
.mismatch:
        mov     [sealed], 2
        mov     [pin_entered], 0
        mov     [seal_err], 2
        ret
.bad_pin:
        mov     [pin_entered], 0
        mov     [seal_err], 1
.ret:
        ret

insert_char:                            ; al = character
        cmp     al, ' '
        je      .snap
        cmp     al, 10
        jne     .nosnap
.snap:
        push    eax
        call    save_undo
        pop     eax
.nosnap:
        cmp     [text_len], TEXT_MAX
        jae     .full
        mov     ecx, [text_len]
        sub     ecx, [caret]
        mov     esi, textbuf
        add     esi, [text_len]
        mov     edi, esi
        dec     esi
        std
        rep movsb
        cld
        mov     ecx, [caret]
        mov     [textbuf+ecx], al
        inc     [caret]
        inc     [text_len]
        jmp     mark_dirty
.full:
        mov     [status], st_full
        ret

key_backspace:
        cmp     [caret], 0
        je      key_none
        dec     [caret]
key_delete:
        mov     ecx, [text_len]
        sub     ecx, [caret]
        jz      key_none
        dec     ecx
        mov     edi, textbuf
        add     edi, [caret]
        lea     esi, [edi+1]
        rep movsb
        dec     [text_len]
mark_dirty:
        mov     [dirty], 1
        mov     [close_warned], 0
        mov     eax, st_edit
        cmp     [usb_ready], 0
        jne     @f
        mov     eax, st_nousb
@@:
        mov     [status], eax
        mcall   26, 9
        mov     [last_edit], eax
        call    wrap_text
        jmp     follow_caret
key_none:
        ret

key_left:
        cmp     [caret], 0
        je      key_none
        dec     [caret]
        jmp     follow_caret
key_right:
        mov     eax, [caret]
        cmp     eax, [text_len]
        jae     key_none
        inc     [caret]
        jmp     follow_caret
key_up:
        call    caret_px                ; eax = line, edx = pixels
        test    eax, eax
        jz      key_none
        dec     eax
        call    px_to_col
        jmp     caret_to
key_down:
        call    caret_px
        inc     eax
        cmp     eax, [line_count]
        jae     key_none
        call    px_to_col
        jmp     caret_to

key_home:
        call    caret_line
        xor     edx, edx
        jmp     caret_to
key_end:
        call    caret_line
        mov     edx, 9999
; put the caret on line eax, column edx (clamped to that line)
caret_to:
        mov     ecx, [line_start+eax*4]
        inc     eax
        cmp     eax, [line_count]
        jae     .last
        mov     ebx, [line_start+eax*4]
        dec     ebx                     ; newline or the wrapping space
        jmp     .have
.last:
        mov     ebx, [text_len]
.have:
        add     ecx, edx
        cmp     ecx, ebx
        jbe     @f
        mov     ecx, ebx
@@:
        mov     [caret], ecx
follow_caret:
        call    caret_line
        cmp     eax, [top_line]
        jae     @f
        mov     [top_line], eax
@@:
        mov     ecx, [cur_rows]
        dec     ecx
        sub     eax, ecx
        jle     .ret
        cmp     eax, [top_line]
        jbe     .ret
        mov     [top_line], eax
.ret:
        ret

; -> eax = line holding the caret, edx = column
caret_line:
        mov     eax, [line_count]
        mov     ecx, [caret]
.next:
        dec     eax
        jz      .found
        cmp     ecx, [line_start+eax*4]
        jb      .next
.found:
        mov     edx, ecx
        sub     edx, [line_start+eax*4]
        ret

; word-wrap textbuf into line_start[] / line_count
wrap_text:
        pushad
        xor     esi, esi                ; position
        xor     edi, edi                ; line number
.line:
        mov     [line_start+edi*4], esi
        inc     edi
        xor     ecx, ecx                ; width so far
        mov     edx, -1                 ; last space
.scan:
        cmp     esi, [text_len]
        jae     .end
        movzx   eax, [textbuf+esi]
        cmp     al, 10
        je      .newline
        movzx   ebx, [body_adv+eax]
        cmp     al, ' '
        jne     .notspace
        mov     edx, esi                ; a space may hang past the edge
        inc     esi
        add     ecx, ebx
        cmp     ecx, [cur_tw]
        jae     .line
        jmp     .scan
.notspace:
        add     ecx, ebx
        cmp     ecx, [cur_tw]
        ja      .break
        inc     esi
        jmp     .scan
.break:
        cmp     edx, -1
        je      .line                   ; one very long word: cut it here
        lea     esi, [edx+1]
        jmp     .line
.newline:
        inc     esi
        jmp     .line
.end:
        mov     [line_count], edi
        popad
        ret

; -> eax = line holding the caret, edx = its distance from the margin
caret_px:
        call    caret_line
        push    ebx esi
        mov     esi, [line_start+eax*4]
        xor     edx, edx
@@:
        cmp     esi, [caret]
        jae     @f
        movzx   ebx, [textbuf+esi]
        movzx   ebx, [body_adv+ebx]
        add     edx, ebx
        inc     esi
        jmp     @b
@@:
        pop     esi ebx
        ret

; line eax, edx pixels from the margin -> edx = nearest column
px_to_col:
        push    ebx ecx esi
        mov     esi, [line_start+eax*4]
        xor     ecx, ecx                ; left edge of this letter, doubled
        add     edx, edx
.next:
        cmp     esi, [text_len]
        jae     .stop
        movzx   ebx, [textbuf+esi]
        cmp     bl, 10
        je      .stop
        movzx   ebx, [body_adv+ebx]
        add     ecx, ebx
        cmp     edx, ecx                ; left of the letter's middle?
        jl      .stop
        add     ecx, ebx
        inc     esi
        jmp     .next
.stop:
        mov     edx, esi
        sub     edx, [line_start+eax*4]
        pop     esi ecx ebx
        ret

; ------------------------------- mouse -------------------------------
on_mouse:
        mcall   37, 3
        mov     esi, eax
        test    eax, 0x8000             ; wheel
        jz      .nowheel
        mcall   37, 7
        movsx   eax, ax
        add     eax, [top_line]
        jns     @f
        xor     eax, eax
@@:
        mov     ecx, [line_count]
        dec     ecx
        cmp     eax, ecx
        jbe     @f
        mov     eax, ecx
@@:
        mov     [top_line], eax
        call    refresh_page
.nowheel:
        test    esi, 0x100              ; left button went down
        jz      .out
        mcall   37, 1
        movsx   edx, ax                 ; y
        sar     eax, 16                 ; x
        mov     [mx], eax
        mov     [my], edx
        call    click
.out:
        call    animate
        jmp     main_loop

; carry clear when the click is inside the box
macro inside x,y,w,h,target {
  local .skip
        mov     eax, [mx]
        sub     eax, x
        cmp     eax, w
        jae     .skip
        mov     eax, [my]
        sub     eax, y
        cmp     eax, h
        jb      target
  .skip:
}

click:
        cmp     [sealed], 0
        jne     .sealed_click
        cmp     [emoji_open], 0
        je      .no_tray
        inside  [tray_x], TRAY_Y, 296, 26, .pick_emoji
        mov     [emoji_open], 0
        jmp     refresh_page
.no_tray:
        inside  20, 60, 114, 108, .mascot
        inside  CAL_X-4, CAL_Y-50, 34, 26, prev_month
        inside  CAL_X+180, CAL_Y-50, 34, 26, next_month
        inside  CAL_X, CAL_Y, CELL_W*7, CELL_H*6, .day
        inside  PX+18, PY+16, 38, 20, .lock_btn
        inside  PX+64, PY+16, 36, 20, .pin_btn
        inside  [cur_full_x], PY+16, 46, 20, .expand
        inside  [bar_x], BAR_Y, 278, 20, .ribbon
        inside  [cur_charm_x20], [cur_charm_y19], CHARM_STEP*5, 38, .charm
        inside  BTN_L, [cur_charm_y13], BTN_W, 26, .today
        inside  BTN_L, [cur_charm_y14], BTN_W, 18, .theme
        inside  [cur_btn_r], [cur_charm_y13], BTN_W, 26, .save
        inside  TX-10, TY, [cur_tw20], [cur_rows_px], .text
        ret
.pick_emoji:
        mov     eax, [mx]
        sub     eax, [tray_x]
        sub     eax, 4
        js      .close_tray
        xor     edx, edx
        mov     ecx, 18
        div     ecx
        cmp     eax, EMOJI_CNT
        jae     .close_tray
        add     eax, 0x80
        call    insert_emoji_byte
        jmp     refresh_page
.close_tray:
        mov     [emoji_open], 0
        jmp     refresh_page
.lock_btn:
        call    toggle_seal
        jmp     refresh_page
.pin_btn:
        call    open_pin_mgr
        jmp     refresh_page
.ribbon:
        mov     eax, [mx]
        sub     eax, [bar_x]
        cmp     eax, 100
        jb      .fmt_btn
        cmp     eax, 214
        jb      .col_btn
        cmp     eax, 220
        jb      .ret
        call    toggle_emoji
        jmp     refresh_page
.fmt_btn:
        xor     edx, edx
        mov     ecx, 20
        div     ecx
        cmp     eax, 0
        je      .do_b
        cmp     eax, 1
        je      .do_i
        cmp     eax, 2
        je      .do_u
        cmp     eax, 3
        je      .do_s
        call    fmt_hilite
        jmp     refresh_page
.do_b:  call    fmt_bold
        jmp     refresh_page
.do_i:  call    fmt_italic
        jmp     refresh_page
.do_u:  call    fmt_under
        jmp     refresh_page
.do_s:  call    fmt_strike
        jmp     refresh_page
.col_btn:
        sub     eax, 106
        js      .ret
        xor     edx, edx
        mov     ecx, 18
        div     ecx
        cmp     eax, 6
        jae     .ret
        call    insert_color_tag
        jmp     refresh_page
.expand:
        jmp     toggle_full
.sealed_click:
        cmp     [sealed], 4             ; Manage PIN screen (only reachable unlocked)
        je      .mgr_click
        cmp     [sealed], 1
        jne     .ret
        cmp     [pin_len], 0
        jne     .ret
        ; Check "Set 4-digit PIN" button first, then anywhere else unseals
        mov     ebx, [cur_seal_y]
        add     ebx, 134
        inside  [seal_btn_x], ebx, 132, 24, .start_pin_setup
        inside  PX+40, PY+40, [cur_pw], [cur_ph], .unseal
        ret
.start_pin_setup:
        mov     [sealed], 2
        mov     [pin_entered], 0
        mov     [seal_err], 0
        jmp     refresh_page
.mgr_click:
        mov     ebx, [cur_seal_y]
        add     ebx, 104
        inside  [seal_btn_x], ebx, 132, 24, .start_pin_setup
        add     ebx, 32
        inside  [seal_btn_x], ebx, 132, 24, .remove_pin
        add     ebx, 32
        inside  [seal_btn_x], ebx, 132, 24, .unseal_quiet
        ret
.remove_pin:
        call    delete_seal_pin
        mov     [pin_len], 0
        mov     [sealed], 0
        jmp     refresh_page
.unseal_quiet:
        mov     [sealed], 0
        jmp     refresh_page
.unseal:
        mov     [sealed], 0
        mov     [burst], BURST_LEN
        jmp     refresh_page
.mascot:
        call    toggle_mascot
        call    compose
        jmp     show_left
.theme:
        jmp     toggle_dark
.today:
        call    go_today
        jmp     refresh_page
.save:
        call    save_with_sparkle
        jmp     refresh_page
.day:
        mov     eax, [my]
        sub     eax, CAL_Y
        xor     edx, edx
        mov     ecx, CELL_H
        div     ecx
        imul    ebx, eax, 7
        mov     eax, [mx]
        sub     eax, CAL_X
        xor     edx, edx
        mov     ecx, CELL_W
        div     ecx
        add     eax, ebx
        sub     eax, [first_col]
        inc     eax
        cmp     eax, 1
        jl      .ret
        cmp     eax, [month_len]
        jg      .ret
        push    eax
        call    leave_day
        pop     eax
        jc      refresh_page
        mov     [cur_d], eax
        jmp     enter_day
.charm:
        mov     eax, [mx]
        sub     eax, [cur_charm_x20]
        xor     edx, edx
        mov     ecx, CHARM_STEP
        div     ecx
        inc     eax
        cmp     eax, [mood]             ; click again to take it off
        jne     @f
        xor     eax, eax
@@:
        mov     [mood], eax
        call    mark_dirty
        jmp     refresh_page
.text:
        mov     eax, [my]
        sub     eax, TY
        xor     edx, edx
        mov     ecx, LINE_H
        div     ecx
        add     eax, [top_line]
        mov     ecx, [line_count]
        dec     ecx
        cmp     eax, ecx
        jbe     @f
        mov     eax, ecx
@@:
        mov     edx, [mx]
        sub     edx, TX
        call    px_to_col
        call    caret_to
        jmp     refresh_page
.ret:
        ret

; ------------------------- moving between days -----------------------
; carry set = the page could not be saved, so stay on it
leave_day:
        cmp     [dirty], 0
        je      .ok
        call    save_day
        test    eax, eax
        jnz     .stay
.ok:
        clc
        ret
.stay:
        stc
        ret

go_today:
        call    leave_day
        jc      key_none
        call    read_today
        mov     eax, [today_y]
        mov     [cur_y], eax
        mov     eax, [today_m]
        mov     [cur_m], eax
        mov     eax, [today_d]
        mov     [cur_d], eax
        jmp     new_month

next_day:
        call    leave_day
        jc      key_none
        mov     eax, [cur_d]
        cmp     eax, [month_len]
        jae     .wrap
        inc     [cur_d]
        jmp     enter_day
.wrap:
        mov     [cur_d], 1
        call    step_month_up
        jmp     new_month

prev_day:
        call    leave_day
        jc      key_none
        cmp     [cur_d], 1
        jbe     .wrap
        dec     [cur_d]
        jmp     enter_day
.wrap:
        cmp     [cur_y], 2000           ; the clock only knows 2000-2099
        jne     @f
        cmp     [cur_m], 1
        je      key_none
@@:
        call    step_month_down
        mov     [cur_d], 31
        jmp     new_month

next_month:
        call    leave_day
        jc      refresh_page
        call    step_month_up
        jmp     new_month
prev_month:
        call    leave_day
        jc      refresh_page
        call    step_month_down
        jmp     new_month

step_month_up:
        inc     [cur_m]
        cmp     [cur_m], 12
        jbe     .ok
        mov     [cur_m], 1
        inc     [cur_y]
        cmp     [cur_y], 2099
        jbe     .ok
        mov     [cur_y], 2099
        mov     [cur_m], 12
.ok:
        ret
step_month_down:
        dec     [cur_m]
        jnz     .ok
        mov     [cur_m], 12
        dec     [cur_y]
        cmp     [cur_y], 2000
        jae     .ok
        mov     [cur_y], 2000
        mov     [cur_m], 1
.ok:
        ret

new_month:
        call    scan_month
        mov     eax, [cur_d]
        cmp     eax, [month_len]
        jbe     enter_day
        mov     eax, [month_len]
        mov     [cur_d], eax
enter_day:
        call    load_day
        call    paint_all
        call    compose
        jmp     show_all

; ------------------------------ calendar -----------------------------
read_today:
        mcall   29                      ; 0x00DDMMYY, BCD
        mov     ebx, eax
        call    bcd
        add     eax, 2000
        mov     [today_y], eax
        mov     eax, ebx
        shr     eax, 8
        call    bcd
        mov     [today_m], eax
        mov     eax, ebx
        shr     eax, 16
        call    bcd
        mov     [today_d], eax
        ret
bcd:                                    ; al BCD -> eax
        movzx   eax, al
        mov     ecx, eax
        shr     eax, 4
        and     ecx, 15
        lea     eax, [eax+eax*4]
        lea     eax, [ecx+eax*2]
        ret

; Julian day number of cur_y / cur_m / day in eax -> eax
julian:
        push    ebx esi edi
        mov     edi, eax
        mov     esi, [cur_y]
        mov     ecx, [cur_m]
        cmp     ecx, 2                  ; count from March
        ja      @f
        add     ecx, 12
        dec     esi
@@:
        sub     ecx, 3
        imul    eax, ecx, 153
        add     eax, 2
        xor     edx, edx
        mov     ecx, 5
        div     ecx
        add     edi, eax
        imul    eax, esi, 365
        add     edi, eax
        mov     eax, esi
        shr     eax, 2
        add     edi, eax
        mov     eax, esi
        xor     edx, edx
        mov     ecx, 100
        div     ecx
        sub     edi, eax
        shr     eax, 2
        add     edi, eax
        lea     eax, [edi+1721119]
        pop     edi esi ebx
        ret

; month length, first weekday, and which days already have a page
scan_month:
        mov     eax, [cur_m]
        movzx   eax, byte [month_days+eax-1]
        cmp     [cur_m], 2
        jne     @f
        test    [cur_y], 3              ; good for 2000..2099
        jnz     @f
        inc     eax
@@:
        mov     [month_len], eax
        mov     eax, 1
        call    julian                  ; JDN mod 7: 0 = Monday
        xor     edx, edx
        mov     ecx, 7
        div     ecx
        mov     [first_col], edx
        mov     edi, has_page
        mov     ecx, 8
        xor     eax, eax
        rep stosd
        cmp     [usb_ready], 0
        je      .done
        mov     esi, 1
.day:
        mov     eax, esi
        call    make_path               ; try YYYY-MM-DD.MD first
        mov     dword [headbuf], 0
        mov     dword [headbuf+4], 0
        mov     dword [headbuf+8], 0
        mov     [req.op], 0
        mov     [req.size], HEAD_LEN
        mov     [req.buf], headbuf
        mcall   70, req
        test    eax, eax
        jz      .have
        cmp     eax, 6
        je      .have
        mov     eax, esi
        call    make_path_txt           ; backwards-compatible .TXT check
        mov     dword [headbuf], 0
        mov     dword [headbuf+4], 0
        mov     dword [headbuf+8], 0
        mov     [req.op], 0
        mov     [req.size], HEAD_LEN
        mov     [req.buf], headbuf
        mcall   70, req
        xor     ecx, ecx
        test    eax, eax
        jz      .have
        cmp     eax, 6                  ; shorter than the header is fine
        jne     .store
.have:
        mov     cl, 6                   ; 6 = a page without a charm
        call    parse_charm
        jc      .store
        test    eax, eax
        jz      .store
        mov     ecx, eax
.store:
        mov     [has_page+esi], cl
        inc     esi
        cmp     esi, 31
        jbe     .day
.done:
        ret

; "charm: N" at headbuf -> eax = N, carry set when it is not there
parse_charm:
        cmp     dword [headbuf], 'char'
        jne     .no
        cmp     dword [headbuf+3], 'rm: '
        jne     .no
        movzx   eax, byte [headbuf+7]
        sub     eax, '0'
        cmp     eax, 5
        ja      .no
        clc
        ret
.no:
        stc
        ret

; ------------------------------- files -------------------------------
init_storage:
        mov     edi, folder
        cmp     byte [params], ' '
        jbe     .usb_default
        mov     [usb_mode], 0
        mov     esi, params             ; folder given on the command line
.copy:
        lodsb
        cmp     al, 32
        jb      .end
        stosb
        jmp     .copy
.end:
        cmp     edi, folder
        jbe     .done_param
        cmp     byte [edi-1], ' '       ; trailing spaces, then slash
        jne     @f
        dec     edi
        jmp     .end
@@:
        cmp     byte [edi-1], '/'
        jne     .done_param
        dec     edi
.done_param:
        mov     byte [edi], 0
        mov     [folder_end], edi
        jmp     ensure_folder
.usb_default:
        mov     [usb_mode], 1
        jmp     probe_storage

; check whether a folder path at [folder] is mounted/readable
; returns carry clear if accessible, carry set if not
dir_exists:
        push    ebx edi
        mov     [req.op], 1             ; read folder
        mov     [req.size], 1
        mov     [req.buf], probe_buf
        mcall   70, req
        pop     edi ebx
        test    eax, eax
        jz      .ok
        cmp     eax, 6                  ; empty folder (EOF) still exists
        je      .ok
        stc
        ret
.ok:
        clc
        ret

; ensure the folder in [folder..folder_end] exists and is accessible
ensure_folder:
        push    ebx edi
        mov     edi, [folder_end]
        mov     byte [edi], 0
        mov     [req.op], 9             ; create folder if missing
        mov     [req.size], 0
        mov     [req.buf], 0
        mcall   70, req
        pop     edi ebx
        call    dir_exists
        jc      .nope
        mov     [usb_ready], 1
        ret
.nope:
        mov     [usb_ready], 0
        ret

; find the first mounted USB FAT partition and prepare its /diary folder
probe_storage:
        push    ebx ebp esi edi
        cmp     [usb_mode], 0
        jne     .scan_usb
        call    ensure_folder
        pop     edi esi ebp ebx
        ret
.scan_usb:
        mov     ebp, usb_roots
.next_root:
        mov     esi, [ebp]
        test    esi, esi
        jz      .not_found
        mov     edi, folder
        call    str_copy
        mov     byte [edi], 0
        call    dir_exists
        jc      .advance
        mov     al, '/'
        stosb
        mov     esi, s_folder
        mov     ecx, 5
        rep movsb
        mov     byte [edi], 0
        mov     [folder_end], edi
        call    ensure_folder
        cmp     [usb_ready], 0
        jne     .found
.advance:
        add     ebp, 4
        jmp     .next_root
.not_found:
        mov     edi, folder
        mov     esi, u0
        call    str_copy
        mov     al, '/'
        stosb
        mov     esi, s_folder
        mov     ecx, 5
        rep movsb
        mov     byte [edi], 0
        mov     [folder_end], edi
        mov     [usb_ready], 0
.found:
        pop     edi esi ebp ebx
        ret

; called periodically while waiting for the USB stick to be plugged in
check_late_usb:
        call    probe_storage
        cmp     [usb_ready], 0
        je      .ret
        call    load_seal_pin
        call    scan_month
        cmp     [dirty], 0
        jne     .has_draft
        call    load_day
        jmp     .redraw
.has_draft:
        mov     eax, [cur_d]
        cmp     [has_page+eax], 0
        jne     .conflict
        call    save_with_sparkle
        jmp     .redraw
.conflict:
        mov     [status], st_usb_save
.redraw:
        call    paint_all
        call    compose
        jmp     show_all
.ret:
        ret

; optional 4-digit PIN in diary/SEAL.TXT on the USB stick
load_seal_pin:
        mov     [pin_len], 0
        cmp     [usb_ready], 0
        je      .ret
        mov     edi, [folder_end]
        mov     esi, s_sealfile
        call    str_copy
        mov     byte [edi], 0
        mov     dword [headbuf], 0
        mov     [req.op], 0
        mov     [req.size], 4
        mov     [req.buf], headbuf
        mcall   70, req
        test    eax, eax
        jz      .got
        cmp     eax, 6
        jne     .ret
.got:
        cmp     ebx, 4
        jb      .ret
        xor     ecx, ecx
.chk:
        mov     al, [headbuf+ecx]
        cmp     al, '0'
        jb      .ret
        cmp     al, '9'
        ja      .ret
        inc     ecx
        cmp     ecx, 4
        jb      .chk
        mov     eax, dword [headbuf]
        mov     dword [pin_buf], eax
        mov     [pin_len], 4
.ret:
        ret

save_seal_pin:
        cmp     [usb_ready], 0
        je      .ret
        mov     edi, [folder_end]
        mov     byte [edi], 0
        mov     [req.op], 9
        mov     [req.size], 0
        mov     [req.buf], 0
        mcall   70, req
        mov     edi, [folder_end]
        mov     esi, s_sealfile
        call    str_copy
        mov     byte [edi], 0
        mov     [req.op], 2
        mov     [req.size], 4
        mov     [req.buf], pin_buf
        mcall   70, req
.ret:
        ret

delete_seal_pin:
        cmp     [usb_ready], 0
        je      .ret
        mov     edi, [folder_end]
        mov     esi, s_sealfile
        call    str_copy
        mov     byte [edi], 0
        mov     [req.op], 8
        mov     [req.size], 0
        mov     [req.buf], 0
        mcall   70, req
.ret:
        ret

; day in eax -> folder/YYYY-MM-DD.MD (primary Markdown format)
make_path:
        push    eax
        mov     edi, [folder_end]
        mov     al, '/'
        stosb
        mov     eax, [cur_y]
        mov     ecx, 4
        call    put_dec
        mov     al, '-'
        stosb
        mov     eax, [cur_m]
        mov     ecx, 2
        call    put_dec
        mov     al, '-'
        stosb
        pop     eax
        mov     ecx, 2
        call    put_dec
        mov     byte [edi], '.'
        mov     word [edi+1], 'MD'
        mov     byte [edi+3], 0
        ret

; day in eax -> folder/YYYY-MM-DD.TXT (legacy fallback reader)
make_path_txt:
        push    eax
        mov     edi, [folder_end]
        mov     al, '/'
        stosb
        mov     eax, [cur_y]
        mov     ecx, 4
        call    put_dec
        mov     al, '-'
        stosb
        mov     eax, [cur_m]
        mov     ecx, 2
        call    put_dec
        mov     al, '-'
        stosb
        pop     eax
        mov     ecx, 2
        call    put_dec
        mov     eax, '.TXT'
        stosd
        mov     byte [edi], 0
        ret

; eax as ecx digits at edi
put_dec:
        push    ebx
        mov     ebx, ecx
        push    ebx
.digit:
        dec     ebx
        xor     edx, edx
        mov     ecx, 10
        div     ecx
        add     dl, '0'
        mov     [edi+ebx], dl
        test    ebx, ebx
        jnz     .digit
        pop     ebx
        add     edi, ebx
        pop     ebx
        ret

load_day:
        xor     eax, eax
        mov     [text_len], eax
        mov     [top_line], eax
        mov     [mood], eax
        mov     [dirty], eax
        mov     [close_warned], eax
        mov     dword [headbuf], eax
        mov     dword [headbuf+4], eax
        mov     dword [filebuf], eax
        cmp     [usb_ready], 0
        jne     .try_read
        mov     [status], st_nousb
        jmp     .done
.try_read:
        mov     eax, [cur_d]
        call    make_path               ; try .MD first
        mov     [status], st_blank
        mov     [req.op], 0
        mov     [req.size], FILE_MAX
        mov     [req.buf], filebuf
        mcall   70, req
        test    eax, eax
        jz      .read
        cmp     eax, 6
        je      .read
        mov     eax, [cur_d]
        call    make_path_txt           ; fallback to legacy .TXT
        mov     [req.op], 0
        mov     [req.size], FILE_MAX
        mov     [req.buf], filebuf
        mcall   70, req
        test    eax, eax
        jz      .read
        cmp     eax, 6
        jne     .done                   ; no page yet
.read:
        cmp     ebx, FILE_MAX
        ja      .done
        mov     [status], st_loaded
        lea     edx, [filebuf+ebx]      ; end of data
        mov     byte [edx], 0
        mov     esi, filebuf
        cmp     ebx, 8
        jb      .body
        mov     eax, dword [filebuf]
        mov     dword [headbuf], eax
        mov     eax, dword [filebuf+4]
        mov     dword [headbuf+4], eax
        call    parse_charm
        jc      .body
        mov     [mood], eax
        add     esi, 8
        cmp     byte [esi], 13
        jne     @f
        inc     esi
@@:
        cmp     byte [esi], 10
        jne     .body
        inc     esi
.body:
        mov     edi, textbuf
.copy:
        cmp     esi, edx
        jae     .copied
        movzx   eax, byte [esi]
        cmp     al, 0xE2                ; possible UTF-8 emoji sequence?
        je      .try_emoji
        cmp     al, 0xF0
        je      .try_emoji
.plain_byte:
        inc     esi
        cmp     al, 13                  ; CR LF -> LF
        je      .copy
        cmp     al, 9
        jne     @f
        mov     al, ' '
@@:
        cmp     edi, textbuf+TEXT_MAX
        jae     .copied
        stosb
        jmp     .copy
.try_emoji:
        call    match_utf8_emoji        ; carry clear: al=0x80..0x8F, esi advanced
        jc      .plain_byte
        cmp     edi, textbuf+TEXT_MAX
        jae     .copied
        stosb
        jmp     .copy
.copied:
        sub     edi, textbuf
        mov     [text_len], edi
.done:
        mov     eax, [text_len]
        mov     [caret], eax
        call    save_undo
        call    wrap_text
        jmp     follow_caret

; check if [esi..edx) starts with one of our 16 UTF-8 emojis
; if matched: carry clear, al = 0x80+idx, esi advanced past UTF-8 (and optional FE0F)
match_utf8_emoji:
        push    ebx ecx ebp
        xor     ebx, ebx
        mov     ebp, emoji_utf8
.next:
        movzx   ecx, byte [ebp]         ; byte length (3 or 4)
        lea     eax, [esi+ecx]
        cmp     eax, edx
        ja      .no
        push    esi ecx
        lea     eax, [ebp+1]
.cmp:
        mov     cl, [esi]
        cmp     cl, [eax]
        jne     .diff
        inc     esi
        inc     eax
        dec     dword [esp]
        jnz     .cmp
        add     esp, 8                  ; matched! esi is now past the UTF-8 sequence
        ; skip optional UTF-8 variation selector U+FE0F (EF B8 8F)
        lea     eax, [esi+3]
        cmp     eax, edx
        ja      .matched
        cmp     byte [esi], 0xEF
        jne     .matched
        cmp     byte [esi+1], 0xB8
        jne     .matched
        cmp     byte [esi+2], 0x8F
        jne     .matched
        add     esi, 3
.matched:
        lea     eax, [ebx+0x80]
        pop     ebp ecx ebx
        clc
        ret
.diff:
        pop     ecx esi
.no:
        add     ebp, 5                  ; each table row is 5 bytes: len + 4 bytes
        inc     ebx
        cmp     ebx, EMOJI_CNT
        jb      .next
        movzx   eax, byte [esi]
        pop     ebp ecx ebx
        stc
        ret

; -> eax = 0 or the file system's error code
save_day:
        cmp     [usb_ready], 0
        jne     .folder_ok
        call    probe_storage
        cmp     [usb_ready], 0
        jne     .just_found
        mov     [status], st_nousb
        mov     eax, 5
        ret
.just_found:
        call    scan_month
.folder_ok:
        mov     edi, [folder_end]
        mov     byte [edi], 0
        mov     [req.op], 9             ; ensure /diary exists on the stick
        mov     [req.size], 0
        mov     [req.buf], 0
        mcall   70, req
        mov     eax, [cur_d]
        call    make_path
        mov     eax, [text_len]
        or      eax, [mood]
        jnz     .write
        mov     eax, [cur_d]            ; nothing on the page any more
        cmp     [has_page+eax], 0
        je      .cleared
        mov     [req.op], 8
        mov     [req.size], 0
        mov     [req.buf], 0
        mcall   70, req                 ; delete .MD (if present)
        mov     eax, [cur_d]
        call    make_path_txt
        mov     [req.op], 8
        mov     [req.size], 0
        mov     [req.buf], 0
        mcall   70, req                 ; also delete legacy .TXT (if present)
.cleared:
        mov     [status], st_blank
        xor     ecx, ecx
        jmp     .ok
.write:
        mov     edi, filebuf
        mov     esi, s_charm
        mov     ecx, 7
        rep movsb
        mov     al, byte [mood]
        add     al, '0'
        stosb
        mov     ax, 0x0A0D
        stosw
        ; copy textbuf -> filebuf, expanding 0x80..0x8F into real UTF-8 emojis!
        mov     esi, textbuf
        mov     edx, [text_len]
.wloop:
        test    edx, edx
        jz      .wdone
        movzx   eax, byte [esi]
        inc     esi
        dec     edx
        cmp     al, 0x80
        jb      .wbyte
        cmp     al, 0x80+EMOJI_CNT-1
        ja      .wbyte
        sub     eax, 0x80
        imul    eax, 5
        push    esi edx
        lea     esi, [emoji_utf8+eax]
        movzx   ecx, byte [esi]
        inc     esi
        rep movsb
        pop     edx esi
        jmp     .wloop
.wbyte:
        stosb
        jmp     .wloop
.wdone:
        sub     edi, filebuf
        mov     [req.op], 2
        mov     [req.size], edi
        mov     [req.buf], filebuf
        mcall   70, req
        test    eax, eax
        jnz     .fail
        cmp     ebx, edi                ; all of it on disk?
        mov     eax, 8
        jne     .fail
        mov     [status], st_saved
        mov     ecx, [mood]
        test    ecx, ecx
        jnz     .ok
        mov     cl, 6
.ok:
        mov     eax, [cur_d]
        mov     [has_page+eax], cl
        mov     [dirty], 0
        call    paint_left              ; the calendar dot
        xor     eax, eax
        ret
.fail:
        mov     [usb_ready], 0          ; re-watch for USB if unplugged mid-session
        push    eax
        mov     edi, st_fail_no
        mov     ecx, 2
        call    put_dec
        mov     [status], st_fail
        call    paint_left              ; update USB crystal gem immediately
        pop     eax
        ret

save_with_sparkle:
        call    save_day
        test    eax, eax
        jnz     @f
        cmp     [status], st_saved
        jne     @f
        mov     [burst], BURST_LEN
@@:
        ret

; =====================================================================
;  Painting.  "backdrop" holds the fixed scenery, "layer" everything but
;  the animation, "screen" is what is sent to the window.
; =====================================================================
draw_window:
        mcall   12, 1
        mcall   48, 4                   ; skin height
        lea     ecx, [40*65536+H_INIT+4+eax]
        mcall   0, 60*65536+W_INIT+9, , 0x73000000+C_NIGHT, 0, title
        ; query live client area (supports Maximize, Resize, and Ctrl+F!)
        mcall   9, proc_info, -1
        mov     eax, dword [proc_info+62]
        inc     eax
        mov     ebx, dword [proc_info+66]
        inc     ebx
        cmp     eax, W_INIT
        jae     @f
        mov     eax, W_INIT
@@:
        cmp     eax, MAX_W
        jbe     @f
        mov     eax, MAX_W
@@:
        cmp     ebx, H_INIT
        jae     @f
        mov     ebx, H_INIT
@@:
        cmp     ebx, MAX_H
        jbe     @f
        mov     ebx, MAX_H
@@:
        cmp     eax, [cur_w]
        jne     .resized
        cmp     ebx, [cur_h]
        je      .paint
.resized:
        mov     [cur_w], eax
        mov     [cur_h], ebx
        mov     dword [layer+4], ebx
        call    recalc_layout
        mov     [mood_drawn], -1
        call    paint_backdrop
        call    wrap_text
        call    follow_caret
        call    paint_all
        call    compose
.paint:
        call    show_all
        mcall   12, 2
        ret

show_all:
        mov     ecx, [cur_w]
        shl     ecx, 16
        or      ecx, [cur_h]
        xor     edx, edx
        mov     ebx, screen
        mov     ebp, MAX_W
        sub     ebp, [cur_w]
        shl     ebp, 2
        jmp     blit
show_left:
        mov     ecx, LEFT_W*65536
        or      ecx, [cur_h]
        xor     edx, edx
        mov     ebx, screen
        mov     ebp, (MAX_W-LEFT_W)*4
        jmp     blit
blit:
        xor     edi, edi
        mcall   65, , , , 32
        ret

show_page:
        mov     ebx, screen+PX*4+PY*MAX_W*4
        mov     ecx, [cur_pw]
        shl     ecx, 16
        or      ecx, [cur_ph]
        mov     edx, PX*65536+PY
        mov     ebp, MAX_W
        sub     ebp, [cur_pw]
        shl     ebp, 2
        jmp     blit

refresh_page:
        call    paint_page
        call    copy_page
        jmp     show_page

copy_page:
        mov     esi, pixels+(PY*MAX_W+PX)*4
        mov     edi, screen+(PY*MAX_W+PX)*4
        mov     edx, [cur_ph]
        mov     ebx, MAX_W
        sub     ebx, [cur_pw]
        shl     ebx, 2
.row:
        mov     ecx, [cur_pw]
        rep movsd
        add     esi, ebx
        add     edi, ebx
        dec     edx
        jnz     .row
        ret

paint_all:
        pushad
        mov     esi, backdrop
        mov     edi, pixels
        mov     edx, [cur_h]
        mov     ebx, MAX_W
        sub     ebx, [cur_w]
        shl     ebx, 2
.r1:
        mov     ecx, [cur_w]
        rep movsd
        add     esi, ebx
        add     edi, ebx
        dec     edx
        jnz     .r1
        call    paint_left
        call    paint_page
        mov     esi, pixels
        mov     edi, screen
        mov     edx, [cur_h]
.r2:
        mov     ecx, [cur_w]
        rep movsd
        add     esi, ebx
        add     edi, ebx
        dec     edx
        jnz     .r2
        popad
        ret

; text goes through the kernel's own font into our buffer
; string edx, font eax, x edi, top ebx, colour ecx
put_centred:
        push    eax ecx
        call    str_len
        mov     esi, eax
        mov     eax, [esp+4]
        call    text_width
        shr     eax, 1
        sub     edi, eax
        pop     ecx eax
put_text:
        push    eax
        call    str_len
        mov     esi, eax
        pop     eax
; the same, with the length in esi
draw_run:
        pushad
        mov     [run_x], edi
        mov     [run_col], ecx
        mov     eax, [font+eax*4]
        add     eax, font
        mov     [run_font], eax
.char:
        test    esi, esi
        jz      .done
        movzx   eax, byte [edx]
        cmp     eax, 32
        jb      .foreign
        cmp     eax, 126
        ja      .foreign
        mov     ebp, [run_font]
        lea     ebp, [ebp+4+(eax-32)*8]
        push    edx esi ebx
        movzx   ecx, byte [ebp+3]       ; rows
        test    ecx, ecx
        jz      .drawn
        movzx   eax, byte [ebp+5]
        add     eax, ebx
        imul    eax, MAX_W
        movsx   edi, byte [ebp+4]
        add     edi, [run_x]
        add     edi, eax
        shl     edi, 2
        add     edi, [target]
        movzx   esi, word [ebp]
        add     esi, [run_font]
        add     esi, 4+95*8             ; two pixels to a byte
        xor     ebx, ebx                ; pixel number
.row:
        push    ecx edi
        movzx   ebp, byte [ebp+2]
        mov     [run_w], ebp
.px:
        mov     ecx, ebx
        shr     ecx, 1
        movzx   ecx, byte [esi+ecx]
        test    ebx, 1
        jz      @f
        shr     ecx, 4
@@:
        inc     ebx
        and     ecx, 15
        jz      @f
        imul    ecx, 17
        mov     eax, [edi]
        mov     edx, [run_col]
        call    blend
        mov     [edi], eax
@@:
        add     edi, 4
        dec     ebp
        jnz     .px
        pop     edi ecx
        add     edi, MAX_W*4
        mov     ebp, [run_w]
        dec     ecx
        jz      .drawn
        push    ecx edi
        jmp     .px
.drawn:
        pop     ebx esi edx
        movzx   eax, byte [edx]
        mov     ebp, [run_font]
        movzx   eax, byte [ebp+4+(eax-32)*8+6]
        jmp     .step
.foreign:                               ; not in our font: borrow the
        pushad                          ; system's (only on the page layer)
        mov     ecx, [run_x]
        shl     ecx, 16
        lea     ebx, [ecx+ebx+3]
        mov     ecx, [run_col]
        or      ecx, 0x18000000
        mcall   4, , , , 1, layer
        popad
        mov     eax, 8
.step:
        add     [run_x], eax
        inc     edx
        dec     esi
        jmp     .char
.done:
        popad
        ret

; font eax, string edx, length esi -> eax pixels
text_width:
        push    ebx ecx edx esi
        mov     ecx, [font+eax*4]
        add     ecx, font
        xor     ebx, ebx
.next:
        test    esi, esi
        jz      .done
        movzx   eax, byte [edx]
        cmp     eax, 32
        jb      .foreign
        cmp     eax, 126
        ja      .foreign
        movzx   eax, byte [ecx+4+(eax-32)*8+6]
        jmp     .add
.foreign:
        mov     eax, 8
.add:
        add     ebx, eax
        inc     edx
        dec     esi
        jmp     .next
.done:
        mov     eax, ebx
        pop     esi edx ecx ebx
        ret

; widths of the body font, one byte per character (plus 17px for inline emojis)
font_setup:
        mov     edi, body_adv
        mov     ecx, 256
        mov     al, 8
        rep stosb
        mov     esi, [font+F_BODY*4]
        add     esi, font+4+6
        mov     edi, body_adv+32
        mov     ecx, 95
@@:
        mov     al, [esi]
        stosb
        add     esi, 8
        loop    @b
        mov     edi, body_adv+0x80
        mov     ecx, EMOJI_CNT
        mov     al, 17
        rep stosb
        ret

; ------------------ live Markdown style parser -----------------------
; fills style_buf[0..text_len-1]:
;   bit 0 = bold (**), bit 1 = italic (*), bit 2 = underline (__),
;   bit 3 = strike (~~), bit 4 = highlight (==), bits 5..7 = color (0..6, 7=marker)
compute_styles:
        pushad
        xor     esi, esi                ; index in textbuf
        mov     ebp, [text_len]
        xor     ebx, ebx                ; bl = active style bitmask
.loop:
        cmp     esi, ebp
        jae     .done
        movzx   eax, byte [textbuf+esi]
        cmp     al, 10                  ; reset active style on newline
        jne     .not_nl
        xor     ebx, ebx
        mov     byte [style_buf+esi], 0
        inc     esi
        jmp     .loop
.not_nl:
        cmp     al, '*'
        je      .star
        cmp     al, '_'
        je      .under
        cmp     al, '~'
        je      .tilde
        cmp     al, '='
        je      .equal
        cmp     al, '{'
        je      .brace
.plain:
        mov     byte [style_buf+esi], bl
        inc     esi
        jmp     .loop

.star:
        lea     ecx, [esi+1]
        cmp     ecx, ebp
        jae     .ital
        cmp     byte [textbuf+ecx], '*'
        jne     .ital
        xor     bl, 1                   ; ** toggles bold
        mov     byte [style_buf+esi], 0xE0
        mov     byte [style_buf+ecx], 0xE0
        add     esi, 2
        jmp     .loop
.ital:
        xor     bl, 2                   ; * toggles italic
        mov     byte [style_buf+esi], 0xE0
        inc     esi
        jmp     .loop

.under:
        lea     ecx, [esi+1]
        cmp     ecx, ebp
        jae     .plain
        cmp     byte [textbuf+ecx], '_'
        jne     .plain
        xor     bl, 4                   ; __ toggles underline
        mov     byte [style_buf+esi], 0xE0
        mov     byte [style_buf+ecx], 0xE0
        add     esi, 2
        jmp     .loop

.tilde:
        lea     ecx, [esi+1]
        cmp     ecx, ebp
        jae     .plain
        cmp     byte [textbuf+ecx], '~'
        jne     .plain
        xor     bl, 8                   ; ~~ toggles strikethrough
        mov     byte [style_buf+esi], 0xE0
        mov     byte [style_buf+ecx], 0xE0
        add     esi, 2
        jmp     .loop

.equal:
        lea     ecx, [esi+1]
        cmp     ecx, ebp
        jae     .plain
        cmp     byte [textbuf+ecx], '='
        jne     .plain
        xor     bl, 16                  ; == toggles highlight
        mov     byte [style_buf+esi], 0xE0
        mov     byte [style_buf+ecx], 0xE0
        add     esi, 2
        jmp     .loop

.brace:
        ; check {/} first (3 bytes)
        lea     ecx, [esi+3]
        cmp     ecx, ebp
        ja      .chk_colors
        cmp     byte [textbuf+esi+1], '/'
        jne     .chk_colors
        cmp     byte [textbuf+esi+2], '}'
        jne     .chk_colors
        and     bl, 0x1F                ; clear color bits back to default ink
        mov     byte [style_buf+esi], 0xE0
        mov     byte [style_buf+esi+1], 0xE0
        mov     byte [style_buf+esi+2], 0xE0
        add     esi, 3
        jmp     .loop
.chk_colors:
        ; check {pink}, {blue}, {red}, {green}, {gold}, {purple}
        xor     edx, edx
.cnext:
        mov     edi, [color_open_names+edx*4]
        movzx   ecx, byte [edi]         ; length of tag including braces
        lea     eax, [esi+ecx]
        cmp     eax, ebp
        ja      .cskip
        push    esi ecx edx
        inc     edi
.ccmp:
        mov     al, [textbuf+esi]
        cmp     al, [edi]
        jne     .cdiff
        inc     esi
        inc     edi
        dec     ecx
        jnz     .ccmp
        pop     edx ecx esi
        ; matched color edx (0..5) -> color id = edx+1
        inc     edx
        shl     edx, 5
        and     bl, 0x1F
        or      bl, dl
.mark_tag:
        mov     byte [style_buf+esi], 0xE0
        inc     esi
        dec     ecx
        jnz     .mark_tag
        jmp     .loop
.cdiff:
        pop     edx ecx esi
.cskip:
        inc     edx
        cmp     edx, 6
        jb      .cnext
        jmp     .plain
.done:
        popad
        ret

; draw a styled line from textbuf[edx..edx+esi-1] at (edi, ebx)
draw_styled_run:
        pushad
        mov     [run_x], edi
        mov     eax, [font+F_BODY*4]
        add     eax, font
        mov     [run_font], eax
.char:
        test    esi, esi
        jz      .done
        movzx   eax, byte [textbuf+edx]
        movzx   ecx, byte [style_buf+edx]
        mov     [cur_style], ecx
        movzx   ebp, byte [body_adv+eax]
        mov     [cur_adv], ebp

        ; 1. Highlight background behind character?
        test    ecx, 16
        jz      .no_hi
        lea     edi, [ebx+2]
        rect    [run_x], edi, ebp, 17, [col_hilite], 150
.no_hi:
        ; 2. Resolve ink color (0=default, 1..6=jewel color, 7=subtle marker)
        mov     edi, ecx
        shr     edi, 5
        cmp     edi, 0
        je      .c_def
        cmp     edi, 7
        je      .c_dim
        dec     edi
        mov     ecx, [ink_pal_ptr]
        mov     ecx, [ecx+edi*4]
        jmp     .have_col
.c_def:
        mov     ecx, [col_ink]
        jmp     .have_col
.c_dim:
        mov     ecx, [col_hint]
.have_col:
        mov     [run_col], ecx

        ; 3. Inline color emoji (0x80..0x8F) or styled EB Garamond glyph
        cmp     eax, 0x80
        jb      .is_text
        cmp     eax, 0x80+EMOJI_CNT-1
        ja      .is_text
        sub     eax, 0x80
        mov     edi, [run_x]
        inc     edi
        push    ebx
        add     ebx, 3
        call    draw_emoji
        pop     ebx
        jmp     .deco

.is_text:
        cmp     eax, 32
        jb      .deco
        cmp     eax, 126
        ja      .deco
        ; draw glyph (with optional italic slant)
        mov     edi, [run_x]
        call    draw_glyph_styled
        ; bold: draw a crisp +1px double-strike!
        test    dword [cur_style], 1
        jz      .deco
        mov     edi, [run_x]
        inc     edi
        call    draw_glyph_styled

.deco:
        ; 4. Underline (bit 2) and Strikethrough (bit 3)
        test    dword [cur_style], 4
        jz      .no_ul
        lea     edi, [ebx+18]
        rect    [run_x], edi, [cur_adv], 1, [run_col], 220
.no_ul:
        test    dword [cur_style], 8
        jz      .step
        lea     edi, [ebx+11]
        rect    [run_x], edi, [cur_adv], 1, [run_col], 220
.step:
        mov     eax, [cur_adv]
        add     [run_x], eax
        inc     edx
        dec     esi
        jmp     .char
.done:
        popad
        ret

; draw glyph eax (32..126) at (edi, ebx) with [run_font], [run_col], italic if cur_style&2
draw_glyph_styled:
        pushad
        mov     ebp, [run_font]
        lea     ebp, [ebp+4+(eax-32)*8]
        movzx   ecx, byte [ebp+3]       ; rows
        test    ecx, ecx
        jz      .done
        movzx   eax, byte [ebp+5]       ; y offset
        mov     [glyph_yo], eax
        movsx   edx, byte [ebp+4]       ; x offset
        add     edx, edi                ; base_x
        mov     [glyph_bx], edx
        mov     [glyph_by], ebx
        movzx   esi, word [ebp]
        add     esi, [run_font]
        add     esi, 4+95*8
        movzx   eax, byte [ebp+2]
        mov     [run_w], eax
        xor     ebx, ebx                ; nibble index
        xor     edx, edx                ; row index r = 0..rows-1
.row:
        mov     eax, [glyph_yo]
        add     eax, edx                ; y_in_line
        mov     edi, [glyph_bx]
        test    dword [cur_style], 2    ; italic lean?
        jz      .no_slant
        push    ecx
        mov     ecx, 16
        sub     ecx, eax
        sar     ecx, 2                  ; +(16 - y_in_line)/4 px (~14 deg lean)
        add     edi, ecx
        pop     ecx
.no_slant:
        add     eax, [glyph_by]         ; screen y
        test    eax, eax
        js      .skip_row
        cmp     eax, [cur_h]
        jae     .skip_row
        imul    eax, MAX_W
        add     edi, eax
        shl     edi, 2
        add     edi, [target]
        push    ecx edx
        mov     ebp, [run_w]
.px:
        mov     ecx, ebx
        shr     ecx, 1
        movzx   ecx, byte [esi+ecx]
        test    ebx, 1
        jz      @f
        shr     ecx, 4
@@:
        inc     ebx
        and     ecx, 15
        jz      @f
        imul    ecx, 17
        mov     eax, [edi]
        mov     edx, [run_col]
        call    blend
        mov     [edi], eax
@@:
        add     edi, 4
        dec     ebp
        jnz     .px
        pop     edx ecx
        inc     edx
        dec     ecx
        jnz     .row
        jmp     .done
.skip_row:
        add     ebx, [run_w]
        inc     edx
        dec     ecx
        jnz     .row
.done:
        popad
        ret

; alpha-blend 14x14 color emoji eax (0..15) at (edi=x, ebx=y) into [target]
draw_emoji:
        pushad
        imul    eax, EMOJI_SZ*EMOJI_SZ*4
        lea     esi, [emojis+eax]
        xor     ebp, ebp                ; row 0..13
.row:
        mov     eax, ebx
        add     eax, ebp
        test    eax, eax
        js      .next_row
        cmp     eax, [cur_h]
        jae     .next_row
        imul    eax, MAX_W
        add     eax, edi
        shl     eax, 2
        add     eax, [target]
        push    edi
        mov     edi, eax
        mov     ecx, EMOJI_SZ
.col:
        mov     edx, [esi]              ; 0xAARRGGBB
        add     esi, 4
        push    ecx
        mov     ecx, edx
        shr     ecx, 24                 ; alpha 0..255
        test    ecx, ecx
        jz      .skip
        and     edx, 0x00FFFFFF
        cmp     ecx, 255
        jae     .opaque
        mov     eax, [edi]
        call    blend
        mov     [edi], eax
        jmp     .skip
.opaque:
        mov     [edi], edx
.skip:
        pop     ecx
        add     edi, 4
        dec     ecx
        jnz     .col
        pop     edi
        inc     ebp
        cmp     ebp, EMOJI_SZ
        jb      .row
        popad
        ret
.next_row:
        add     esi, EMOJI_SZ*4
        inc     ebp
        cmp     ebp, EMOJI_SZ
        jb      .row
        popad
        ret

; ------------------------ fixed scenery ------------------------------
paint_backdrop:
        pushad
        mov     [seed], 20240607        ; deterministic starfield across resizes
        mov     [target], backdrop
        ; Silver Millennium twilight gradient across [cur_w] x [cur_h]
        xor     esi, esi
        mov     ebp, [cur_h]
        shr     ebp, 1                  ; half height
.row:
        mov     ecx, esi
        cmp     ecx, ebp
        jae     .low
        mov     eax, 0x0C0A28
        mov     edx, 0x291E56
        jmp     .mix
.low:
        sub     ecx, ebp
        mov     eax, 0x291E56
        mov     edx, 0x5E386E
.mix:
        imul    ecx, 256
        push    eax edx
        mov     eax, ecx
        xor     edx, edx
        div     ebp
        mov     ecx, eax
        pop     edx eax
        call    blend                   ; eax towards edx by ecx/256
        mov     edi, esi
        imul    edi, MAX_W*4
        add     edi, backdrop
        mov     ecx, [cur_w]
        rep stosd
        inc     esi
        cmp     esi, [cur_h]
        jb      .row

        ; far stars, soft pearl and pastel pink stardust
        mov     ebx, 110
.star:
        call    random
        xor     edx, edx
        mov     ecx, [cur_w]
        div     ecx
        mov     [ix], edx
        call    random
        xor     edx, edx
        mov     ecx, 240
        div     ecx
        mov     [iy], edx
        fild    [ix]
        fstp    [fx]
        fild    [iy]
        fstp    [fy]
        call    random
        and     eax, 127
        add     eax, 55
        mov     edx, 0xFFF4E6
        test    ebx, 3
        jnz     @f
        mov     edx, 0xFFCCE6
@@:
        shape   S_ELLIPSE, [fx], [fy], 0.9, 0.9, 0.0, edx, eax
        dec     ebx
        jnz     .star

        ; garden: velvet plum-indigo hills anchored to the bottom of the window
        shape   S_ELLIPSE, 40.0, [cur_hill1_y], 280.0, 150.0, 0.0, 0x3A2558, 256
        shape   S_ELLIPSE, 320.0, [cur_hill2_y], 380.0, 146.0, 0.0, 0x261B48, 256
        shape   S_ELLIPSE, 760.0, [cur_hill2_y], 520.0, 146.0, 0.0, 0x1B143A, 256
        mov     ebx, 76
.blade:
        call    random
        xor     edx, edx
        mov     ecx, LEFT_W+6
        div     ecx
        mov     [ix], edx
        fild    [ix]
        fstp    [gx]
        call    random
        and     eax, 13
        add     eax, 8
        mov     [ix], eax
        fild    [ix]
        fstp    [stem_h]
        call    random
        and     eax, 63
        sub     eax, 32
        mov     [ix], eax
        fild    [ix]
        fmul    [f001]
        fstp    [stem_t]
        mov     [stem_w], 1.3
        mov     [stem_col], 0x161133
        call    draw_stem
        dec     ebx
        jnz     .blade
        mov     esi, garden
.flower:
        cmp     dword [esi], 0
        je      .hairlines
        mov     eax, [esi]
        mov     [gx], eax
        mov     eax, [esi+4]
        mov     [stem_h], eax
        mov     eax, [esi+8]
        mov     [stem_t], eax
        mov     [stem_w], 0.8
        mov     [stem_col], 0x7A5E98
        call    draw_stem
        mov     eax, [f1]               ; the tip
        mov     [gx], eax
        mov     eax, [f2]
        mov     [gy], eax
        push    esi
        mov     esi, blossom
        mov     [g_alpha], 240
        call    draw_plain
        pop     esi
        add     esi, 12
        jmp     .flower

.hairlines:
        ; hairlines above and below the calendar
        fade_rule 24, CAL_Y-54, 208, C_GOLD, 210
        fade_rule 24, CAL_Y+130, 208, C_GOLD, 210
        ; paper drop shadow
        mov     eax, [cur_pw]
        add     eax, 6
        mov     ebx, [cur_ph]
        add     ebx, 8
        rect    PX-3, PY-1, eax, ebx, 0x070516, 36
        sub     eax, 2
        sub     ebx, 3
        rect    PX-2, PY, eax, ebx, 0x070516, 46
        sub     eax, 2
        sub     ebx, 2
        rect    PX-1, PY, eax, ebx, 0x070516, 60
        popad

paint_paper_backdrop:
        pushad
        mov     [target], backdrop
        rect    PX, PY, [cur_pw], [cur_ph], [col_paper], 256
        mov     eax, [cur_pw]
        sub     eax, 18
        mov     ebx, [cur_ph]
        sub     ebx, 18
        frame_box PX+9, PY+9, eax, ebx, C_GOLD, 230
        sub     eax, 6
        sub     ebx, 6
        frame_box PX+12, PY+12, eax, ebx, C_PINK, 115
        ; dynamic four corner stars
        mov     eax, PX+9
        mov     [ix], eax
        fild    [ix]
        fadd    [f05]
        fstp    [fx]                    ; left x
        mov     eax, PX
        add     eax, [cur_pw]
        sub     eax, 10
        mov     [ix], eax
        fild    [ix]
        fadd    [f05]
        fstp    [f1]                    ; right x
        mov     eax, PY+9
        mov     [iy], eax
        fild    [iy]
        fadd    [f05]
        fstp    [fy]                    ; top y
        mov     eax, PY
        add     eax, [cur_ph]
        sub     eax, 10
        mov     [iy], eax
        fild    [iy]
        fadd    [f05]
        fstp    [f2]                    ; bottom y
        shape   S_ELLIPSE, [fx], [fy], 8.0, 8.0, 0.0, [col_paper], 256
        shape   S_SPARK, [fx], [fy], 11.0, 11.0, 0.0, C_GOLD_D, 256
        shape   S_ELLIPSE, [f1], [fy], 8.0, 8.0, 0.0, [col_paper], 256
        shape   S_SPARK, [f1], [fy], 11.0, 11.0, 0.0, C_GOLD_D, 256
        shape   S_ELLIPSE, [fx], [f2], 8.0, 8.0, 0.0, [col_paper], 256
        shape   S_SPARK, [fx], [f2], 11.0, 11.0, 0.0, C_GOLD_D, 256
        shape   S_ELLIPSE, [f1], [f2], 8.0, 8.0, 0.0, [col_paper], 256
        shape   S_SPARK, [f1], [f2], 11.0, 11.0, 0.0, C_GOLD_D, 256

        mov     eax, [cur_pcx]
        sub     eax, 120
        fade_rule eax, PY+81, 240, C_GOLD_D, 256
        shape   S_ELLIPSE, [cur_pcx_f], 91.5, 7.2, 7.2, 0.0, [col_paper], 256
        shape   S_CRESCENT, [cur_pcx_f], 91.5, 5.2, 5.2, -1.5708, C_GOLD_D, 256

        mov     ebx, TY+LINE_H-1
        mov     esi, [cur_rows]
.rule:
        rect    TX, ebx, [cur_tw], 1, [col_rule], 256
        add     ebx, LINE_H
        dec     esi
        jnz     .rule
        frame_box BTN_L, [cur_charm_y13], BTN_W, 26, C_GOLD_D, 185
        rect    [cur_btn_r], [cur_charm_y13], BTN_W, 26, [col_btn_save], 256
        mov     eax, [cur_btn_r]
        add     eax, 2
        mov     ebx, [cur_charm_y13]
        add     ebx, 2
        frame_box eax, ebx, BTN_W-4, 22, C_GOLD, 180
        mov     ebx, [cur_charm_y]
        sub     ebx, 10
        ctext   F_SMALL, BTN_L+BTN_W/2, ebx, [col_ink], s_today
        mov     edi, [cur_btn_r]
        add     edi, BTN_W/2
        ctext   F_SMALL, edi, ebx, C_IVORY, s_save
        popad
        ret

; grass or stem rooted at gx on the bottom edge of the window
draw_stem:
        fld     [stem_h]
        fmul    [stem_t]
        fld     st0
        fmul    [f05]
        fadd    [gx]
        fstp    [f3]
        fadd    [gx]
        fstp    [f1]
        fld     [stem_h]
        fmul    [f05]
        fld     st0
        fadd    [f05]
        fstp    [f4v]                   ; half the length
        fsubr   [cur_h_f]
        fstp    [fy]
        fld     [cur_h_f]
        fsub    [stem_h]
        fstp    [f2]
        fld     [stem_t]
        fsub    [f_quarter]
        fstp    [fx]
        shape   S_LEAF, [f3], [fy], [f4v], [stem_w], [fx], [stem_col], 256
        ret

; a list of shapes around gx,gy; each is type, dx, dy, rx, ry, angle,
; colour, alpha, and the list ends with -1
draw_plain:
        mov     [g_side], 1.0
        mov     [g_unside], 1.0
draw_group:
        cmp     dword [esi], -1
        je      .done
        fld     dword [esi+4]
        fmul    [g_side]                ; mirrored and squeezed for wings
        fadd    [gx]
        fstp    [f1]
        fld     dword [esi+8]
        fadd    [gy]
        fstp    [f2]
        mov     eax, [esi+28]
        imul    eax, [g_alpha]
        shr     eax, 8
        mov     ecx, [g_unside]
        mov     [x_scale], ecx
        shape   [esi], [f1], [f2], [esi+12], [esi+16], [esi+20], [esi+24], eax
        mov     [x_scale], 1.0
        add     esi, 32
        jmp     draw_group
.done:
        ret

; ---------------------- sky, moon and calendar -----------------------
paint_left:
        pushad
        mov     [target], pixels
        mov     esi, backdrop           ; fresh scenery
        mov     edi, pixels
        mov     edx, [cur_h]
.row:
        mov     ecx, LEFT_W
        rep movsd
        add     esi, (MAX_W-LEFT_W)*4
        add     edi, (MAX_W-LEFT_W)*4
        dec     edx
        jnz     .row

        ctext   F_TITLE, LCX, 9, 0xF3E3C0, s_title
        fade_rule 48, 57, 160, C_GOLD, 170

        ; the moon inside its month: eight marks, and a star for today
        call    moon_phase
        shape   S_GLOW, 186.0, 110.0, 70.0, 70.0, 0.0, 0xF6E7C2, 95
        shape   S_RING, 186.0, 110.0, 41.0, 41.0, 0.0, C_GOLD, 110
        xor     ebx, ebx
.mark:
        mov     [ix], ebx
        fild    [ix]
        fdiv    [f8]
        call    moon_mark
        shape   S_ELLIPSE, [f1], [f2], 1.6, 1.6, 0.0, C_GOLD, 220
        inc     ebx
        cmp     ebx, 8
        jb      .mark
        shape   S_ELLIPSE, 186.0, 110.0, 29.0, 29.0, 0.0, 0x35406A, 256
        shape   S_MOON, 186.0, 110.0, 29.0, 29.0, 0.0, 0xF7EED6, 256
        shape   S_ELLIPSE, 177.0, 102.0, 8.0, 6.5, 0.3, 0x7C7A8C, 34
        shape   S_ELLIPSE, 183.0, 95.0, 6.0, 4.0, -0.2, 0x7C7A8C, 26
        shape   S_ELLIPSE, 194.0, 117.0, 9.0, 7.0, -0.5, 0x7C7A8C, 30
        shape   S_ELLIPSE, 180.0, 122.0, 5.0, 3.6, 0.4, 0x7C7A8C, 26
        fld     [phase]
        call    moon_mark
        shape   S_GLOW, [f1], [f2], 9.0, 9.0, 0.0, 0xFFF3CF, 200
        shape   S_SPARK, [f1], [f2], 9.0, 9.0, 0.0, 0xFFF8E4, 256
        mov     eax, [phase_no]
        ctext   F_SMALL, 186, 159, C_GOLD, [phase_names+eax*4]

        ; month and year
        mov     edi, tmp
        mov     eax, [cur_m]
        mov     esi, [month_names+eax*4-4]
        call    str_copy
        mov     al, ' '
        stosb
        mov     eax, [cur_y]
        mov     ecx, 4
        call    put_dec
        mov     byte [edi], 0
        ctext   F_BODY, LCX, CAL_Y-48, 0xF3E3C0, tmp
        ctext   F_BODY, CAL_X+13, CAL_Y-48, C_GOLD, s_prev
        ctext   F_BODY, CAL_X+197, CAL_Y-48, C_GOLD, s_next
        xor     esi, esi
.week:
        imul    edi, esi, CELL_W
        add     edi, CAL_X+CELL_W/2
        lea     edx, [s_week+esi*3]
        mov     ebx, CAL_Y-22
        mov     ecx, C_MIST
        mov     eax, F_SMALL
        push    esi
        call    put_centred
        pop     esi
        inc     esi
        cmp     esi, 7
        jb      .week

        mov     esi, 1
.day:
        mov     eax, esi
        add     eax, [first_col]
        dec     eax
        xor     edx, edx
        mov     ecx, 7
        div     ecx
        imul    edx, CELL_W
        add     edx, CAL_X
        mov     [ix], edx               ; cell corner
        imul    eax, CELL_H
        add     eax, CAL_Y
        mov     [iy], eax
        fild    [ix]
        fadd    [f15]
        fstp    [fx]
        fild    [iy]
        fadd    [f9]
        fstp    [fy]
        mov     [day_col], 0xE4E3EC
        cmp     esi, [cur_d]
        jne     .notsel
        shape   S_ELLIPSE, [fx], [fy], 10.4, 10.4, 0.0, C_GOLD, 256
        mov     [day_col], C_INK
.notsel:
        cmp     esi, [today_d]
        jne     .nottoday
        mov     eax, [cur_m]
        cmp     eax, [today_m]
        jne     .nottoday
        mov     eax, [cur_y]
        cmp     eax, [today_y]
        jne     .nottoday
        shape   S_RING, [fx], [fy], 10.8, 10.8, 0.0, C_GOLD, 220
.nottoday:
        movzx   eax, [has_page+esi]
        test    eax, eax
        jz      .nodot
        mov     eax, [charm_cols+eax*4-4]
        fld     [fx]
        fadd    [f11]
        fstp    [f1]
        fld     [fy]
        fsub    [f6]
        fstp    [f2]
        shape   S_ELLIPSE, [f1], [f2], 2.2, 2.2, 0.0, eax, 256
.nodot:
        mov     edi, tmp
        mov     eax, esi
        mov     ecx, 2
        cmp     eax, 10
        jae     @f
        dec     ecx
@@:
        call    put_dec
        mov     byte [edi], 0
        mov     edi, [ix]
        add     edi, CELL_W/2
        mov     ebx, [iy]
        sub     ebx, 1
        push    esi
        ctext   F_BODY, edi, ebx, [day_col], tmp
        pop     esi
        inc     esi
        cmp     esi, [month_len]
        jbe     .day

        ; Silver Crystal USB status gem below the calendar
        cmp     [usb_ready], 0
        je      .usb_wait
        shape   S_GLOW, 84.0, 396.0, 13.0, 13.0, 0.0, 0xFFE8B0, 175
        shape   S_KITE, 84.0, 396.0, 5.2, 6.8, 0.0, 0xFFF8FF, 256
        shape   S_SPARK, 84.0, 396.0, 8.5, 8.5, 0.0, 0xFFF4D4, 210
        text    F_SMALL, 96, 387, 0xF7E4B8, s_usb_ok
        jmp     .left_done
.usb_wait:
        shape   S_GLOW, 84.0, 396.0, 9.0, 9.0, 0.0, 0xD9789C, 90
        shape   S_KITE, 84.0, 396.0, 4.6, 6.0, 0.0, 0x9C7290, 220
        text    F_SMALL, 96, 387, 0xE6A4BC, s_usb_wait
.left_done:
        popad
        ret

; st0 = place in the lunar month (0..1) -> f1, f2 on the ring
moon_mark:
        fldpi
        fmulp   st1, st0
        fadd    st0, st0
        fsincos                         ; new moon at the top, clockwise
        fmul    [f41]
        fsubr   [f110]
        fstp    [f2]
        fmul    [f41]
        fadd    [f186]
        fstp    [f1]
        ret

; age of the moon on this day -> phase (0..1) and phase_no (0..7)
moon_phase:
        mov     eax, [cur_d]
        call    julian
        mov     [ix], eax
        fild    [ix]
        fsub    [new_moon]              ; a known new moon, 6 Jan 2000
        fdiv    [synodic]
        fld     st0
        frndint
        fsubp   st1, st0                ; -0.5 .. 0.5
        ftst
        fstsw   ax
        sahf
        jae     @f
        fld1
        faddp   st1, st0
@@:
        fst     [phase]
        fmul    [f8]
        fistp   [phase_no]
        and     [phase_no], 7
        ; how far the edge of the shadow is from the middle
        fld     [phase]
        fldpi
        fmulp   st1, st0
        fadd    st0, st0
        fcos
        fstp    [phase_cos]
        ret

; ---------------------------- diary page -----------------------------
paint_page:
        pushad
        mov     eax, [mood]             ; charms change rarely: keep them
        cmp     eax, [mood_drawn]       ; in the backdrop
        je      @f
        mov     [mood_drawn], eax
        mov     [target], backdrop
        rect    [cur_charm_x20], [cur_charm_y19], CHARM_STEP*5, 38, [col_paper], 256
        call    paint_charms
@@:
        mov     [target], pixels
        mov     esi, backdrop+(PY*MAX_W+PX)*4
        mov     edi, pixels+(PY*MAX_W+PX)*4
        mov     edx, [cur_ph]
        mov     ebx, MAX_W
        sub     ebx, [cur_pw]
        shl     ebx, 2
.row:
        mov     ecx, [cur_pw]
        rep movsd
        add     esi, ebx
        add     edi, ebx
        dec     edx
        jnz     .row

        cmp     [sealed], 0
        jne     paint_seal_page

        ; weekday, large, then the date and what is happening to the page
        mov     eax, [cur_d]
        call    julian
        xor     edx, edx
        mov     ecx, 7
        div     ecx
        ctext   F_TITLE, [cur_pcx], PY+15, [col_ink], [day_names+edx*4]

        ; subtle Lock & PIN buttons in top-left of page, Expand/Cozy in top-right
        text    F_SMALL, PX+22, PY+19, [col_soft], s_lock
        text    F_SMALL, PX+68, PY+19, [col_soft], s_pin_btn
        mov     edx, s_full
        cmp     [cur_w], W_INIT+40
        jbe     @f
        mov     edx, s_cozy
@@:
        mov     edi, [cur_full_x]
        add     edi, 20
        ctext   F_SMALL, edi, PY+19, [col_soft], edx

        mov     edi, tmp
        mov     eax, [cur_d]
        mov     ecx, 2
        cmp     eax, 10
        jae     @f
        dec     ecx
@@:
        call    put_dec
        mov     al, ' '
        stosb
        mov     eax, [cur_m]
        mov     esi, [month_names+eax*4-4]
        call    str_copy
        mov     al, ' '
        stosb
        mov     eax, [cur_y]
        mov     ecx, 4
        call    put_dec
        mov     byte [edi], 0
        mov     edx, tmp
        call    str_len
        mov     esi, eax
        mov     eax, F_SMALL
        call    text_width
        mov     ebp, eax                ; width of the date
        mov     edx, [status]
        call    str_len
        mov     esi, eax
        mov     eax, F_SMALL
        call    text_width
        lea     edi, [eax+ebp+22]
        shr     edi, 1
        neg     edi
        add     edi, [cur_pcx]
        push    edi
        text    F_SMALL, edi, PY+58, [col_date], tmp
        pop     edi
        lea     edi, [edi+ebp+11]
        mov     [ix], edi
        fild    [ix]
        fstp    [fx]
        push    edi
        shape   S_KITE, [fx], 79.5, 2.6, 2.6, 0.0, C_GOLD_D, 256
        pop     edi
        add     edi, 11
        mov     edx, [status]
        mov     ecx, [col_soft]
        cmp     edx, st_fail
        je      .warn
        cmp     edx, st_closefail
        je      .warn
        cmp     edx, st_nousb
        je      .warn
        cmp     edx, st_usb_save
        je      .warn
        cmp     edx, st_full
        jne     @f
.warn:
        mov     ecx, [col_warn]
@@:
        mov     ebx, PY+58
        mov     eax, F_SMALL
        call    put_text

        mov     ebx, [cur_charm_y]
        add     ebx, 17
        mov     eax, [mood]
        ctext   F_SMALL, [cur_pcx], ebx, [col_soft], [charm_names+eax*4]

        ; subtle theme cycle under Today, and live word count under Save
        mov     eax, [dark_mode]
        ctext   F_SMALL, BTN_L+BTN_W/2, ebx, [col_soft], [theme_names+eax*4]
        call    format_words
        mov     edi, [cur_btn_r]
        add     edi, BTN_W/2
        ctext   F_SMALL, edi, ebx, [col_soft], tmp

        ; Formatting & Emoji Ribbon right below the divider
        call    paint_ribbon
        call    compute_styles

        ; the words (or nightly Sailor Moon reflection prompt)
        cmp     [text_len], 0
        jne     .words
        mov     eax, [prompt_idx]
        text    F_SMALL, TX, TY+1, [col_hint], [prompts+eax*4]
.words:
        xor     esi, esi                ; row
.line:
        mov     eax, [top_line]
        add     eax, esi
        cmp     eax, [line_count]
        jae     .lines_done
        mov     edx, [line_start+eax*4]
        inc     eax
        mov     ecx, [text_len]
        cmp     eax, [line_count]
        jae     @f
        mov     ecx, [line_start+eax*4]
@@:
        sub     ecx, edx
        jz      .next
        cmp     byte [textbuf+edx+ecx-1], 10
        jne     @f
        dec     ecx
@@:
        test    ecx, ecx
        jz      .next
        push    esi
        imul    ebx, esi, LINE_H
        add     ebx, TY
        mov     esi, ecx
        mov     edi, TX
        call    draw_styled_run
        pop     esi
.next:
        inc     esi
        cmp     esi, [cur_rows]
        jb      .line
.lines_done:
        ; floating 16-emoji picker tray when open (Ctrl+E or Emoji button)
        cmp     [emoji_open], 0
        je      @f
        call    paint_emoji_tray
@@:
        ; scroll marks
        cmp     [top_line], 0
        je      @f
        shape   S_KITE, [cur_scroll_x], 126.0, 3.0, 5.0, 0.0, C_GOLD_D, 256
@@:
        mov     eax, [top_line]
        add     eax, [cur_rows]
        cmp     eax, [line_count]
        jae     @f
        shape   S_KITE, [cur_scroll_x], [cur_scroll_y], 3.0, 5.0, 0.0, C_GOLD_D, 256
@@:
        popad
        jmp     draw_caret

; Sleek formatting & jewel-color & emoji ribbon at ([bar_x], BAR_Y)
paint_ribbon:
        pushad
        mov     edi, [bar_x]
        add     edi, 9
        ctext   F_SMALL, edi, BAR_Y+1, [col_soft], s_btn_b
        add     edi, 20
        ctext   F_SMALL, edi, BAR_Y+1, [col_soft], s_btn_i
        add     edi, 20
        ctext   F_SMALL, edi, BAR_Y+1, [col_soft], s_btn_u
        add     edi, 20
        ctext   F_SMALL, edi, BAR_Y+1, [col_soft], s_btn_s
        add     edi, 20
        ctext   F_SMALL, edi, BAR_Y+1, [col_soft], s_btn_h

        ; 6 clickable jewel ink-color dots
        xor     ebx, ebx
.dot:
        imul    eax, ebx, 18
        add     eax, [bar_x]
        add     eax, 114
        mov     [ix], eax
        fild    [ix]
        fstp    [fx]
        mov     edx, [ink_pal_ptr]
        mov     edx, [edx+ebx*4]
        shape   S_ELLIPSE, [fx], 105.0, 4.6, 4.6, 0.0, edx, 235
        shape   S_RING, [fx], 105.0, 4.8, 4.8, 0.0, C_GOLD_D, 140
        inc     ebx
        cmp     ebx, 6
        jb      .dot

        ; Emoji picker toggle button (+222, w=56)
        mov     eax, [bar_x]
        add     eax, 222
        frame_box eax, BAR_Y+1, 56, 17, C_GOLD_D, 150
        add     eax, 4
        mov     edi, eax
        mov     ebx, BAR_Y+2
        xor     eax, eax                ; moon emoji icon
        call    draw_emoji
        add     edi, 16
        text    F_SMALL, edi, BAR_Y+1, [col_soft], s_btn_em
        popad
        ret

; Floating 16-emoji palette tray at ([tray_x], TRAY_Y, w=296, h=26)
paint_emoji_tray:
        pushad
        rect    [tray_x], TRAY_Y, 296, 26, [col_paper], 252
        frame_box [tray_x], TRAY_Y, 296, 26, C_GOLD_D, 230
        xor     ebx, ebx
.em:
        imul    edi, ebx, 18
        add     edi, [tray_x]
        add     edi, 6
        mov     eax, ebx
        push    ebx
        mov     ebx, TRAY_Y+6
        call    draw_emoji
        pop     ebx
        inc     ebx
        cmp     ebx, EMOJI_CNT
        jb      .em
        popad
        ret

; Moon Seal privacy veil & in-app 4-digit PIN setup (modes 1..4)
paint_seal_page:
        mov     eax, [cur_pw]
        sub     eax, 28
        mov     ebx, [cur_ph]
        sub     ebx, 28
        rect    PX+14, PY+14, eax, ebx, 0x161130, 256
        sub     eax, 16
        sub     ebx, 16
        frame_box PX+22, PY+22, eax, ebx, C_GOLD, 180
        shape   S_GLOW, [cur_pcx_f], [cur_seal_yf], 68.0, 68.0, 0.0, 0xF69EC4, 105
        shape   S_RING, [cur_pcx_f], [cur_seal_yf], 44.0, 44.0, 0.0, C_GOLD, 190
        shape   S_CRESCENT, [cur_pcx_f], [cur_seal_yf], 26.0, 26.0, -1.5708, 0xFFE284, 256
        fld     [cur_seal_yf]
        fsub    [f8]
        fstp    [f2]
        shape   S_GLOW, [cur_pcx_f], [f2], 18.0, 18.0, 0.0, 0xFFF2FF, 200
        shape   S_KITE, [cur_pcx_f], [f2], 8.5, 11.5, 0.0, 0xFFFFFF, 256
        shape   S_SPARK, [cur_pcx_f], [f2], 14.0, 14.0, 0.0, 0xFFD9EE, 220
        mov     ebx, [cur_seal_y]
        add     ebx, 50
        ctext   F_TITLE, [cur_pcx], ebx, 0xF5E4BE, s_seal_title
        add     ebx, 54

        cmp     [sealed], 4
        je      .mgr_ui
        cmp     [sealed], 2
        je      .setup1_ui
        cmp     [sealed], 3
        je      .setup2_ui
        cmp     [pin_len], 0
        jne     .pin_ui

        ; Mode 1 (no PIN set): click/Ctrl+L to unlock OR click "Set 4-digit PIN"
        ctext   F_SMALL, [cur_pcx], ebx, C_MIST, s_seal_unlock
        mov     ebx, [cur_seal_y]
        add     ebx, 134
        rect    [seal_btn_x], ebx, 132, 24, 0x2A1F4E, 256
        frame_box [seal_btn_x], ebx, 132, 24, C_GOLD, 210
        add     ebx, 4
        ctext   F_SMALL, [cur_pcx], ebx, 0xF5E4BE, s_set_pin
        popad
        ret

.mgr_ui:
        ; Mode 4 (Manage PIN — only reachable when already unlocked)
        mov     ebx, [cur_seal_y]
        add     ebx, 104
        rect    [seal_btn_x], ebx, 132, 24, 0x2A1F4E, 256
        frame_box [seal_btn_x], ebx, 132, 24, C_GOLD, 210
        lea     eax, [ebx+4]
        ctext   F_SMALL, [cur_pcx], eax, 0xF5E4BE, s_chg_pin
        add     ebx, 32
        rect    [seal_btn_x], ebx, 132, 24, 0x3E1E38, 256
        frame_box [seal_btn_x], ebx, 132, 24, C_PINK, 200
        lea     eax, [ebx+4]
        ctext   F_SMALL, [cur_pcx], eax, 0xFFD6E8, s_rem_pin
        add     ebx, 32
        frame_box [seal_btn_x], ebx, 132, 24, C_MIST, 140
        lea     eax, [ebx+4]
        ctext   F_SMALL, [cur_pcx], eax, C_MIST, s_cancel
        popad
        ret

.setup1_ui:
        mov     edx, s_pin_new1
        mov     ecx, C_MIST
        cmp     [seal_err], 2
        jne     .draw_dots
        mov     edx, s_pin_nomatch
        mov     ecx, C_DK_WARN
        jmp     .draw_dots
.setup2_ui:
        mov     edx, s_pin_new2
        mov     ecx, C_MIST
        jmp     .draw_dots
.pin_ui:
        mov     edx, s_seal_pin
        mov     ecx, C_MIST
        cmp     [seal_err], 0
        je      .draw_dots
        mov     edx, s_seal_bad
        mov     ecx, C_DK_WARN
.draw_dots:
        ctext   F_SMALL, [cur_pcx], ebx, ecx, edx
        add     ebx, 38
        mov     [iy], ebx
        fild    [iy]
        fstp    [fy]
        xor     ebx, ebx
.pdot:
        imul    eax, ebx, 24
        add     eax, [cur_pcx]
        sub     eax, 36
        mov     [ix], eax
        fild    [ix]
        fstp    [fx]
        mov     edx, 0x4A3C72
        cmp     ebx, [pin_entered]
        jae     @f
        mov     edx, 0xFFE284
@@:
        shape   S_KITE, [fx], [fy], 5.5, 5.5, 0.0, edx, 256
        inc     ebx
        cmp     ebx, 4
        jb      .pdot
        popad
        ret

; count words in textbuf -> formatted in tmp ("0 words", "1 word", "42 words")
format_words:
        push    ebx ecx edx esi edi
        xor     eax, eax                ; word count
        xor     edx, edx                ; in_word flag
        mov     esi, textbuf
        mov     ecx, [text_len]
.loop:
        test    ecx, ecx
        jz      .fmt
        movzx   ebx, byte [esi]
        inc     esi
        dec     ecx
        cmp     ebx, 32
        jbe     .space
        test    edx, edx
        jnz     .loop
        inc     eax
        mov     edx, 1
        jmp     .loop
.space:
        xor     edx, edx
        jmp     .loop
.fmt:
        mov     edi, tmp
        push    eax
        call    put_uint
        pop     eax
        mov     esi, s_words
        cmp     eax, 1
        jne     @f
        mov     esi, s_word
@@:
        call    str_copy
        mov     byte [edi], 0
        pop     edi esi edx ecx ebx
        ret

; unsigned integer in eax -> decimal digits at edi (no leading zeros)
put_uint:
        push    ebx ecx edx
        mov     ecx, 10
        xor     ebx, ebx
.div:
        xor     edx, edx
        div     ecx
        add     dl, '0'
        push    edx
        inc     ebx
        test    eax, eax
        jnz     .div
.out:
        pop     eax
        stosb
        dec     ebx
        jnz     .out
        pop     edx ecx ebx
        ret

; the five charms you can pin to a day
paint_charms:
        mov     ebx, 1
.next:
        imul    eax, ebx, CHARM_STEP
        add     eax, [cur_charm_x]
        sub     eax, CHARM_STEP
        mov     [ix], eax
        fild    [ix]
        fstp    [gx]
        mov     eax, [cur_charm_yf]
        mov     [gy], eax
        mov     [g_alpha], 140          ; resting charms are faint
        cmp     ebx, [mood]
        jne     .plain
        mov     [g_alpha], 256
        shape   S_RING, [gx], [gy], 17.0, 17.0, 0.0, C_GOLD_D, 256
.plain:
        mov     esi, [charm_art+ebx*4-4]
        call    draw_plain
        inc     ebx
        cmp     ebx, 5
        jbe     .next
        ret

; the caret is drawn by inverting a thin bar, so drawing twice removes it
paint_caret:
        call    draw_caret
        call    copy_page
        jmp     show_page

draw_caret:
        call    caret_px
        sub     eax, [top_line]
        jb      .ret
        cmp     eax, [cur_rows]
        jae     .ret
        mov     ecx, [cur_tw]
        add     ecx, 4
        cmp     edx, ecx
        jbe     @f
        mov     edx, ecx
@@:
        imul    eax, LINE_H
        add     eax, TY+1
        imul    eax, MAX_W
        lea     eax, [eax+edx+TX]
        lea     edi, [pixels+eax*4]
        mov     ecx, 18
        mov     edx, [col_caret_xor]
.row:
        xor     dword [edi], edx
        add     edi, MAX_W*4
        dec     ecx
        jnz     .row
.ret:
        ret

; ---------------------------- animation ------------------------------
; copy the left side, then draw what moves on top of it
compose:
        pushad
        mov     esi, pixels
        mov     edi, screen
        mov     edx, [cur_h]
.row:
        mov     ecx, LEFT_W
        rep movsd
        add     esi, (MAX_W-LEFT_W)*4
        add     edi, (MAX_W-LEFT_W)*4
        dec     edx
        jnz     .row
        mov     [target], screen

        ; twinkling Sailor Moon starlight (alternating gold & pastel pink)
        mov     esi, twinkle
        xor     ebx, ebx
.star:
        cmp     dword [esi], 0
        je      .stars_done
        fild    [frame]
        fmul    dword [esi+12]
        fadd    dword [esi]
        fsin
        fmul    [f03]
        fadd    [f07]
        fmul    dword [esi+8]
        fstp    [f1]
        mov     edx, 0xFFF3CF
        test    ebx, 1
        jz      @f
        mov     edx, 0xFFCCE8
@@:
        shape   S_SPARK, [esi], [esi+4], [f1], [f1], 0.0, edx, 235
        add     esi, 16
        inc     ebx
        jmp     .star
.stars_done:
        ; floating pink & gold stardust fireflies over the garden
        xor     ebx, ebx
.fly:
        mov     [ix], ebx
        fild    [frame]
        fmul    [f_slow]
        fild    [ix]
        fmul    [f17]
        faddp   st1, st0
        fld     st0
        fsin
        fmul    [f22]
        fild    [ix]
        fmul    [f60]
        faddp   st1, st0
        fadd    [f38]
        fstp    [fx]
        fmul    [f13]
        fcos
        fmul    [f9]
        fadd    [cur_fly_y]
        fstp    [fy]
        mov     edx, 0xFFE6A4
        test    ebx, 1
        jz      @f
        mov     edx, 0xFFB4DC
@@:
        shape   S_GLOW, [fx], [fy], 9.0, 9.0, 0.0, edx, 135
        shape   S_ELLIPSE, [fx], [fy], 1.2, 1.2, 0.0, 0xFFF9F0, 256
        inc     ebx
        cmp     ebx, 4
        jb      .fly

        call    draw_guardian
        cmp     [burst], 0
        je      @f
        call    draw_burst
@@:
        popad
        ret

; Sailor Moon Cameo Gallery (0..6 = real 90s anime lockets, 7 = Legendary Silver Crystal)
draw_guardian:
        fild    [frame]
        fmul    [f_bob]
        fld     st0
        fsin
        fmul    [f2c]
        fadd    [f114]
        fst     [moth_y]
        fstp    [gy]
        fstp    st0
        mov     [gx], MOTH_X
        mov     [g_alpha], 256
        cmp     [mascot], CAMEO_COUNT
        jae     .silver_crystal

        ; --- Real 90s Sailor Moon circular gold locket cameo ---
        shape   S_GLOW, MOTH_X, [gy], 58.0, 58.0, 0.0, 0xF6A4D4, 92
        mov     eax, [mascot]
        fld     [gy]
        fistp   [iy]
        mov     ebx, 76                 ; center x
        mov     ecx, [iy]               ; center y
        call    draw_cameo
        ; double rose-gold locket frame + delicate golden crescent crown
        shape   S_RING, MOTH_X, [gy], 45.2, 45.2, 0.0, C_PINK, 210
        shape   S_RING, MOTH_X, [gy], 46.8, 46.8, 0.0, C_GOLD, 256
        fld     [gy]
        fsub    [f47]
        fstp    [f2]
        shape   S_ELLIPSE, MOTH_X, [f2], 6.5, 6.5, 0.0, 0x261B48, 230
        shape   S_CRESCENT, MOTH_X, [f2], 5.5, 5.5, -1.5708, 0xFFE684, 256
        ; gentle pulsing starlight sparkle on the locket rim
        fild    [frame]
        fmul    [f016]
        fsin
        fmul    [f2c]
        fadd    [f5]
        fstp    [f1]
        fld     [gy]
        fsub    [f33]
        fstp    [f2]
        shape   S_SPARK, 109.0, [f2], [f1], [f1], 0.0, 0xFFF8E0, 240
        ret

.silver_crystal:
        ; --- Legendary Silver Crystal (Ginzuishou lotus over golden crescent) ---
        mov     esi, silver_crystal_art
        call    draw_plain
        ; pulsing radiant Silver Crystal star core
        fild    [frame]
        fmul    [f016]
        fsin
        fmul    [f3c]
        fadd    [f15]
        fstp    [f1]
        fld     [gy]
        fsub    [f5]
        fstp    [f2]
        shape   S_GLOW, MOTH_X, [f2], [f1], [f1], 0.0, 0xFFFFFF, 200
        shape   S_SPARK, MOTH_X, [f2], 12.0, 12.0, 0.0, 0xFFFFFF, 256
        ret

; Blit circular 96x96 indexed cameo eax centered at (ebx, ecx) into [target]
draw_cameo:
        pushad
        ; each cameo record = 1024-byte palette + 9216-byte pixels = 10240 bytes
        imul    eax, 10240
        lea     esi, [cameos+12+eax]    ; esi = 256-entry 32-bit palette
        lea     edx, [esi+1024]         ; edx = pixel indices (96x96)
        sub     ebx, 48                 ; top-left x
        sub     ecx, 48                 ; top-left y
        xor     ebp, ebp                ; row = 0..95
.row:
        mov     eax, ecx
        add     eax, ebp
        test    eax, eax
        js      .next_row
        cmp     eax, [cur_h]
        jae     .next_row
        imul    edi, eax, MAX_W
        add     edi, ebx
        shl     edi, 2
        add     edi, [target]

        ; dy2 = (2*ebp - 95)^2
        lea     eax, [ebp+ebp-95]
        imul    eax, eax
        mov     [ix], eax               ; save dy2

        push    ebx ecx edx
        xor     ecx, ecx                ; col = 0..95
.col:
        lea     eax, [ecx+ecx-95]
        imul    eax, eax
        add     eax, [ix]               ; (2*dx)^2 + (2*dy)^2
        cmp     eax, 8281               ; (2 * 45.5)^2 = 8281
        ja      .skip_px
        mov     eax, ebx
        add     eax, ecx
        test    eax, eax
        js      .skip_px
        cmp     eax, [cur_w]
        jae     .skip_px
        movzx   eax, byte [edx+ecx]
        mov     eax, [esi+eax*4]
        mov     [edi+ecx*4], eax
.skip_px:
        inc     ecx
        cmp     ecx, CAMEO_SIZE
        jb      .col
        pop     edx ecx ebx
.next_row:
        add     edx, CAMEO_SIZE
        inc     ebp
        cmp     ebp, CAMEO_SIZE
        jb      .row
        popad
        ret

; Moon Prism Transformation save burst: double pink/gold rings + 5-Senshi sparkles
BURST_LEN = 22
draw_burst:
        mov     eax, BURST_LEN
        sub     eax, [burst]
        mov     [ix], eax
        fild    [ix]
        fmul    [f5]
        fadd    [f16]
        fstp    [burst_r]
        mov     eax, [burst]            ; fade
        imul    eax, 256
        xor     edx, edx
        mov     ecx, BURST_LEN
        div     ecx
        mov     [burst_a], eax
        shape   S_RING, MOTH_X, [moth_y], [burst_r], [burst_r], 0.0, 0xFF9ED4, [burst_a]
        fld     [burst_r]
        fmul    [f07]
        fstp    [f3]
        shape   S_RING, MOTH_X, [moth_y], [f3], [f3], 0.0, C_GOLD, [burst_a]
        xor     ebx, ebx
.spark:
        mov     [iy], ebx
        fild    [iy]
        fmul    [f_step]
        fild    [ix]
        fmul    [f_slow]
        faddp   st1, st0
        fsincos
        fmul    [burst_r]
        fadd    [moth_x]
        fstp    [f1]
        fmul    [burst_r]
        fadd    [moth_y]
        fstp    [f2]
        mov     eax, ebx
        xor     edx, edx
        mov     ecx, 6
        div     ecx
        mov     ecx, [spark_cols+edx*4]
        shape   S_SPARK, [f1], [f2], 8.5, 8.5, 0.0, ecx, [burst_a]
        inc     ebx
        cmp     ebx, 12
        jb      .spark
        ret

; =====================================================================
;  Drawing engine
; =====================================================================
; One anti-aliased shape. Every pixel in the bounding box gets a
; coverage value from 0 to 1, computed on the FPU, and is blended in.
draw_shape:                             ; type,cx,cy,rx,ry,angle,col,alpha
        push    ebp
        mov     ebp, esp
        sub     esp, 52
        pushad
.type   equ ebp+8
.cx     equ ebp+12
.cy     equ ebp+16
.rx     equ ebp+20
.ry     equ ebp+24
.ang    equ ebp+28
.col    equ ebp+32
.alpha  equ ebp+36
.cos    equ ebp-4
.sin    equ ebp-8
.x0     equ ebp-12
.x1     equ ebp-16
.y1     equ ebp-20
.tmp    equ ebp-24
.small  equ ebp-28
.u      equ ebp-32
.v      equ ebp-36
.dy     equ ebp-40
        fld     dword [.ang]
        fsincos
        fstp    dword [.cos]
        fstp    dword [.sin]
        ; bounding box from the larger radius
        fld     dword [.rx]
        fld     dword [.ry]
        fcomi   st0, st1
        jae     @f
        fxch    st1
@@:
        fxch    st1                     ; st0 = small, st1 = big
        fstp    dword [.small]
        fld1
        faddp   st1, st0                ; one pixel for the soft edge
        fld     dword [.cx]
        fsub    st0, st1
        fistp   dword [.x0]
        fld     dword [.cx]
        fadd    st0, st1
        fistp   dword [.x1]
        fld     dword [.cy]
        fsub    st0, st1
        fistp   dword [.tmp]
        fadd    dword [.cy]
        fistp   dword [.y1]
        cmp     dword [.x0], 0
        jge     @f
        mov     dword [.x0], 0
@@:
        mov     eax, [cur_w]
        dec     eax
        cmp     dword [.x1], eax
        jle     @f
        mov     dword [.x1], eax
@@:
        mov     eax, [cur_h]
        dec     eax
        cmp     dword [.y1], eax
        jle     @f
        mov     dword [.y1], eax
@@:
        mov     esi, [.tmp]             ; esi = y
        test    esi, esi
        jns     .row
        xor     esi, esi
.row:
        cmp     esi, [.y1]
        jg      .done
        mov     [.tmp], esi
        fild    dword [.tmp]
        fsub    dword [.cy]
        fstp    dword [.dy]
        mov     ebx, [.x0]              ; ebx = x
        imul    edi, esi, MAX_W
        add     edi, ebx
        shl     edi, 2
        add     edi, [target]
.pixel:
        cmp     ebx, [.x1]
        jg      .row_done
        ; into the shape's own axes
        mov     [.tmp], ebx
        fild    dword [.tmp]
        fsub    dword [.cx]
        fmul    [x_scale]
        fld     st0
        fmul    dword [.cos]
        fld     dword [.dy]
        fmul    dword [.sin]
        faddp   st1, st0
        fstp    dword [.u]              ; u = dx*cos + dy*sin
        fmul    dword [.sin]
        fchs
        fld     dword [.dy]
        fmul    dword [.cos]
        faddp   st1, st0
        fstp    dword [.v]              ; v = dy*cos - dx*sin
        mov     eax, [.type]
        jmp     dword [shape_table+eax*4]

.moon:
.ellipse:
.ring:
.glow:
        fld     dword [.u]
        fdiv    dword [.rx]
        fmul    st0, st0
        fld     dword [.v]
        fdiv    dword [.ry]
        fmul    st0, st0
        faddp   st1, st0
        fsqrt                           ; 1.0 on the outline
        cmp     eax, S_GLOW
        je      .is_glow
        fld1
        fsubrp  st1, st0
        fmul    dword [.small]          ; distance inside, in pixels
        cmp     eax, S_RING
        je      .is_ring
        fadd    [f05]
        cmp     eax, S_MOON
        jne     .cover
        ; lit part: right of the shadow edge while waxing, left if waning
        fld1
        fld     dword [.v]
        fdiv    dword [.ry]
        fmul    st0, st0
        fsubp   st1, st0
        fabs
        fsqrt
        fmul    dword [.rx]             ; half width of the disc here
        fmul    [phase_cos]
        fld     dword [.u]
        fld     [phase]
        fcomp   [f05]
        fstsw   ax
        sahf
        jb      @f
        fchs
@@:
        fsubrp  st1, st0                ; u - edge
        fadd    [f05]
        fcomi   st0, st1                ; keep the smaller of the two
        jbe     @f
        fxch    st1
@@:
        fstp    st1
        jmp     .cover
.is_ring:
        fabs
        fld     [f095]
        fsubrp  st1, st0
        jmp     .cover
.is_glow:
        fld1
        fsubrp  st1, st0
        ftst
        fstsw   ax
        sahf
        jbe     .cover
        fmul    st0, st0
        jmp     .cover
.leaf:
.egg:
.drop:                                  ; |v| < ry * profile(u/rx)
        fld     dword [.u]
        fdiv    dword [.rx]             ; t, -1 .. 1 along the shape
        fld     st0
        fabs
        fld1
        fcomip  st0, st1
        fstp    st0
        jb      .outside
        cmp     eax, S_DROP
        je      .is_drop
        fld     st0
        fmul    st0, st0
        fld1
        fsubrp  st1, st0                ; 1 - t*t
        cmp     eax, S_LEAF
        jne     @f
        fstp    st1
        jmp     .have_profile
@@:
        fabs
        fsqrt
        fxch    st1
        fmul    [f055]
        fld1
        fsubrp  st1, st0
        fmulp   st1, st0
        jmp     .have_profile
.is_drop:
        fld     st0
        fld1
        faddp   st1, st0
        fabs
        fsqrt
        fxch    st1
        fld1
        fsubrp  st1, st0
        fmulp   st1, st0
        fmul    [f092]
.have_profile:
        fmul    dword [.ry]
        fld     dword [.v]
        fabs
        fsubp   st1, st0
        fadd    [f05]
        jmp     .cover
.outside:
        fchs                            ; anything negative: not covered
        fabs
        fchs
        jmp     .cover
.kite:                                  ; |u|/rx + |v|/ry < 1
        fld     dword [.u]
        fabs
        fdiv    dword [.rx]
        fld     dword [.v]
        fabs
        fdiv    dword [.ry]
        faddp   st1, st0
        fld1
        fsubrp  st1, st0
        fmul    dword [.small]
        fadd    [f05]
        jmp     .cover
.spark:                                 ; sqrt|u| + sqrt|v| < sqrt r
        fld     dword [.u]
        fabs
        fdiv    dword [.rx]
        fsqrt
        fld     dword [.v]
        fabs
        fdiv    dword [.ry]
        fsqrt
        faddp   st1, st0
        fld1
        fsubrp  st1, st0
        fmul    dword [.small]
        fmul    [f07]
        fadd    [f03]
        jmp     .cover
.crescent:                              ; outer disc minus offset inner disc
        fld     dword [.u]
        fmul    st0, st0
        fld     dword [.v]
        fmul    st0, st0
        faddp   st1, st0
        fsqrt
        fld     dword [.rx]
        fsubrp  st1, st0                ; d_out = rx - r
        fld     dword [.rx]
        fmul    [f038]
        fsubr   dword [.u]              ; u - 0.38*rx
        fmul    st0, st0
        fld     dword [.v]
        fmul    st0, st0
        faddp   st1, st0
        fsqrt
        fld     dword [.rx]
        fmul    [f080]
        fsubp   st1, st0                ; d_cut = dist_cut - 0.80*rx
        fcomi   st0, st1
        jbe     @f
        fxch    st1
@@:
        fstp    st1
        fadd    [f05]
.cover:
        fmul    [f256]
        fistp   dword [.tmp]
        mov     ecx, [.tmp]
        test    ecx, ecx
        jle     .next
        cmp     ecx, 256
        jle     @f
        mov     ecx, 256
@@:
        imul    ecx, [.alpha]
        shr     ecx, 8
        mov     eax, [edi]
        mov     edx, [.col]
        call    blend
        mov     [edi], eax
.next:
        add     edi, 4
        inc     ebx
        jmp     .pixel
.row_done:
        inc     esi
        jmp     .row
.done:
        popad
        leave
        ret     32

; eax moved towards edx by ecx/256 -> eax   (all else preserved)
blend:
        push    ebx esi edi
        mov     esi, eax
        mov     edi, edx
        and     esi, 0xFF00FF
        and     edi, 0xFF00FF
        mov     ebx, 256
        sub     ebx, ecx
        imul    esi, ebx
        imul    edi, ecx
        add     esi, edi
        shr     esi, 8
        and     esi, 0xFF00FF
        and     eax, 0x00FF00
        mov     edi, edx
        and     edi, 0x00FF00
        shr     eax, 8
        shr     edi, 8
        imul    eax, ebx
        imul    edi, ecx
        add     eax, edi
        and     eax, 0xFF00
        or      eax, esi
        pop     edi esi ebx
        ret

fill_rect:                              ; x,y,w,h,col,alpha
        push    ebp
        mov     ebp, esp
        pushad
        imul    edi, [ebp+12], MAX_W
        add     edi, [ebp+8]
        shl     edi, 2
        add     edi, [target]
        mov     esi, [ebp+20]
        test    esi, esi
        jle     .done
.row:
        mov     ebx, [ebp+16]
        test    ebx, ebx
        jle     .done
        push    edi
.px:
        mov     eax, [edi]
        mov     edx, [ebp+24]
        mov     ecx, [ebp+28]
        call    blend
        stosd
        dec     ebx
        jnz     .px
        pop     edi
        add     edi, MAX_W*4
        dec     esi
        jnz     .row
.done:
        popad
        leave
        ret     24

draw_frame_box:                         ; x,y,w,h,col,alpha
        push    ebp
        mov     ebp, esp
        pushad
        mov     eax, [ebp+8]            ; x
        mov     ebx, [ebp+12]           ; y
        mov     ecx, [ebp+16]           ; w
        mov     edx, [ebp+20]           ; h
        mov     esi, [ebp+24]           ; col
        mov     edi, [ebp+28]           ; al
        rect    eax, ebx, ecx, 1, esi, edi
        push    ebx
        lea     ebx, [ebx+edx-1]
        rect    eax, ebx, ecx, 1, esi, edi
        pop     ebx
        inc     ebx
        sub     edx, 2
        rect    eax, ebx, 1, edx, esi, edi
        lea     eax, [eax+ecx-1]
        rect    eax, ebx, 1, edx, esi, edi
        popad
        leave
        ret     24

draw_fade_rule:                         ; x,y,w,col,alpha
        push    ebp
        mov     ebp, esp
        pushad
        mov     esi, [ebp+16]           ; w
        mov     edi, esi
        imul    edi, esi                ; w*w
        xor     ebx, ebx
.next:
        mov     eax, esi
        sub     eax, ebx
        imul    eax, ebx
        shl     eax, 2
        imul    eax, [ebp+24]           ; 4*al
        xor     edx, edx
        div     edi
        mov     ecx, [ebp+8]
        add     ecx, ebx
        rect    ecx, [ebp+12], 1, 1, [ebp+20], eax
        inc     ebx
        cmp     ebx, esi
        jb      .next
        popad
        leave
        ret     20

random:                                 ; -> eax, 0..32767
        mov     eax, [seed]
        imul    eax, 1103515245
        add     eax, 12345
        mov     [seed], eax
        shr     eax, 16
        and     eax, 0x7FFF
        ret

str_len:                                ; edx -> eax
        xor     eax, eax
@@:
        cmp     byte [edx+eax], 0
        je      @f
        inc     eax
        jmp     @b
@@:
        ret
str_copy:                               ; esi -> edi, without the zero
        lodsb
        test    al, al
        jz      .ret
        stosb
        jmp     str_copy
.ret:
        ret

; =====================================================================
;  Data
; =====================================================================
align 4
shape_table     dd draw_shape.ellipse, draw_shape.spark, draw_shape.glow
                dd draw_shape.ring, draw_shape.kite, draw_shape.moon
                dd draw_shape.leaf, draw_shape.egg, draw_shape.drop
                dd draw_shape.crescent

req:                                    ; file system request block
.op             dd 0
.offs           dd 0, 0
.size           dd 0
.buf            dd 0
                db 0
                dd folder

align 4
seed            dd 20240607
new_moon        dq 2451550.1
synodic         dq 29.530588853
moth_x          dd MOTH_X

f016 dd 0.16
f03  dd 0.3
f05  dd 0.5
f065 dd 0.65
f07  dd 0.7
f084 dd 0.84
f085 dd 0.85
f1c  dd 1.0
f13  dd 1.3
f17  dd 1.7
f2c  dd 2.0
f3c  dd 3.0
f4   dd 4.0
f5   dd 5.0
f6   dd 6.0
f65  dd 6.5
f7   dd 7.0
f8   dd 8.0
f9   dd 9.0
f11  dd 11.0
f15  dd 15.0
f16  dd 16.0
f22  dd 22.0
f24  dd 24.0
f38  dd 38.0
f60  dd 60.0
f104 dd 104.0
f256 dd 256.0
f402 dd 408.0
f_slow dd 0.05
f_bob  dd 0.14
f_step dd 0.5235988

f001 dd 0.01
f012 dd 0.12
f038 dd 0.38
f055 dd 0.55
f080 dd 0.80
f088 dd 0.88
f092 dd 0.92
f095 dd 0.95
f33  dd 33.0
f41  dd 41.0
f47  dd 47.0
f110 dd 110.0
f114 dd 114.0
f186 dd 186.0
f_quarter dd 1.5707963
x_scale dd 1.0

align 4
; Legendary Silver Crystal (Ginzuishou) lotus over golden crescent
silver_crystal_art:
                dd S_GLOW, 0.0, -2.0, 56.0, 56.0, 0.0, 0xEAD6FF, 115
                dd S_GLOW, 0.0, -4.0, 36.0, 36.0, 0.0, 0xFFC8E8, 120
                dd S_GLOW, 0.0, 14.0, 28.0, 20.0, 0.0, 0xFFE694, 110
                dd S_CRESCENT, 0.0, 11.5, 22.0, 22.0, -1.5708, 0xF6D478, 256
                dd S_CRESCENT, 0.0, 11.0, 20.5, 20.5, -1.5708, 0xFFF0B4, 130
                dd S_DROP, -19.0, 1.5, 16.0, 6.2, -2.82, 0xC8D8FF, 205
                dd S_DROP, 19.0, 1.5, 16.0, 6.2, -0.32, 0xFFD0EC, 205
                dd S_DROP, -14.5, -8.5, 17.5, 6.8, -2.35, 0xDCF2FF, 225
                dd S_DROP, 14.5, -8.5, 17.5, 6.8, -0.79, 0xFFE0F4, 225
                dd S_DROP, -7.5, -15.5, 17.0, 6.8, -1.92, 0xF0E6FF, 240
                dd S_DROP, 7.5, -15.5, 17.0, 6.8, -1.22, 0xFFF0FA, 240
                dd S_DROP, 0.0, -18.5, 18.0, 7.2, -1.5708, 0xFFFFFF, 256
                dd S_DROP, -12.0, -4.5, 11.5, 4.6, -2.40, 0xE8F8FF, 230
                dd S_DROP, 12.0, -4.5, 11.5, 4.6, -0.74, 0xFFEBF6, 230
                dd S_DROP, -5.5, -9.5, 11.5, 4.8, -1.90, 0xFFFFFF, 245
                dd S_DROP, 5.5, -9.5, 11.5, 4.8, -1.24, 0xFFFFFF, 245
                dd S_KITE, 0.0, -4.0, 12.0, 14.5, 0.0, 0xE6D8FF, 256
                dd S_KITE, -2.5, -5.5, 7.5, 10.0, 0.0, 0xD2F4FF, 200
                dd S_KITE, 2.5, -3.0, 7.5, 10.0, 0.0, 0xFFD6EE, 200
                dd S_KITE, 0.0, -4.5, 8.2, 10.5, 0.0, 0xFFFFFF, 256
                dd S_DROP, -7.5, 4.0, 10.0, 4.4, -2.55, 0xF6EAFF, 235
                dd S_DROP, 7.5, 4.0, 10.0, 4.4, -0.59, 0xFFE8F6, 235
                dd S_DROP, 0.0, 5.5, 9.5, 4.5, -1.5708, 0xFFFFFF, 245
                dd S_SPARK, -22.0, -18.0, 5.5, 5.5, 0.0, 0xFFE89E, 230
                dd S_SPARK, 23.0, -15.0, 6.0, 6.0, 0.0, 0xFFCCE8, 235
                dd S_SPARK, -18.0, 16.0, 4.5, 4.5, 0.0, 0xB8F0FF, 220
                dd S_SPARK, 19.0, 15.0, 5.0, 5.0, 0.0, 0xFFF4D4, 225
                dd -1

blossom:
                dd S_GLOW, 0.000, -3.000, 13.00, 13.00, 0.0000, 0xF7B8DC, 115
                dd S_DROP, -3.408, -3.658, 6.50, 2.70, -2.3208, 0xDF96C4, 256
                dd S_DROP, 0.000, -5.000, 6.50, 2.70, -1.5708, 0xDF96C4, 256
                dd S_DROP, 3.408, -3.658, 6.50, 2.70, -0.8208, 0xDF96C4, 256
                dd S_DROP, 0.000, -4.500, 6.00, 1.90, -1.5708, 0xFFEAF5, 256
                dd S_ELLIPSE, 0.000, -0.500, 1.70, 1.70, 0.0000, 0xFFE084, 256
                dd -1

; Five Inner Senshi mood charms
art1:           ; Sailor Moon - golden crescent & star
                dd S_GLOW, 0.0, 0.0, 13.0, 13.0, 0.0, 0xFFE48C, 130
                dd S_CRESCENT, -1.0, 0.5, 10.5, 10.5, -0.45, 0xE8B238, 256
                dd S_SPARK, 7.5, -6.5, 5.8, 5.8, 0.0, 0xF6CE58, 256
                dd -1
art2:           ; Sailor Mercury - serene aqua crystal drop & bubble
                dd S_GLOW, 0.0, 0.0, 13.0, 13.0, 0.0, 0x8EE4FF, 135
                dd S_RING, 0.0, 1.0, 11.0, 11.0, 0.0, 0x6CCCEB, 175
                dd S_DROP, 0.0, 0.5, 9.5, 5.5, -1.5708, 0x3BAAD6, 256
                dd S_LEAF, -2.0, 3.0, 3.2, 0.9, 1.2, 0xE4F8FF, 240
                dd -1
art3:           ; Sailor Mars - crimson sacred flame
                dd S_GLOW, 0.0, 1.0, 13.0, 13.0, 0.0, 0xFF7B98, 130
                dd S_DROP, 0.0, 0.0, 11.5, 7.0, -1.5708, 0xD63858, 256
                dd S_DROP, 0.0, 3.0, 6.8, 3.6, -1.5708, 0xFFB954, 256
                dd S_SPARK, 0.0, -7.5, 5.0, 5.0, 0.0, 0xFF7D9A, 220
                dd -1
art4:           ; Sailor Jupiter - emerald leaves & pink rose
                dd S_LEAF, -6.5, 4.5, 7.5, 3.0, 0.65, 0x3E9E66, 256
                dd S_LEAF, 6.5, 4.5, 7.5, 3.0, -0.65, 0x3E9E66, 256
                dd S_DROP, 0.0, -5.5, 6.2, 3.6, -1.5708, 0xDC6892, 256
                dd S_DROP, 5.0, -1.8, 6.2, 3.6, -0.31, 0xDC6892, 256
                dd S_DROP, -5.0, -1.8, 6.2, 3.6, -2.83, 0xDC6892, 256
                dd S_ELLIPSE, 0.0, -1.2, 3.2, 3.2, 0.0, 0xF7ACC8, 256
                dd -1
art5:           ; Sailor Venus - radiant sunlit star & golden heart gem
                dd S_GLOW, 0.0, 0.0, 14.0, 14.0, 0.0, 0xFFCC68, 160
                dd S_SPARK, 0.0, 0.0, 13.5, 13.5, 0.0, 0xEE8E32, 256
                dd S_KITE, 0.0, 0.0, 5.5, 5.5, 0.0, 0xFFE58A, 256
                dd -1

charm_art       dd art1, art2, art3, art4, art5
corners         dd 273.5, 19.5, 700.5, 19.5, 273.5, 420.5, 700.5, 420.5

; x, y, size, speed
twinkle         dd 22.0, 72.0, 6.0, 0.11
                dd 238.0, 26.0, 7.0, 0.09
                dd 124.0, 72.0, 4.5, 0.14
                dd 128.0, 144.0, 5.5, 0.10
                dd 240.0, 74.0, 4.5, 0.13
                dd 20.0, 26.0, 5.0, 0.16
                dd 18.0, 164.0, 4.5, 0.12
                dd 0

; x at the ground, height, lean (spaced to leave center clear for USB crystal)
garden          dd 18.0, 34.0, -0.10
                dd 36.0, 24.0, 0.14
                dd 58.0, 22.0, -0.06
                dd 198.0, 26.0, 0.08
                dd 220.0, 36.0, -0.12
                dd 244.0, 30.0, 0.06
                dd 0

; 5 Inner Senshi + Silver Crystal sparkle colors
spark_cols      dd 0xFF9ED4, 0x76E4FF, 0xFF6684, 0x72DF9C, 0xFFD262, 0xFFFFFF
; Calendar dot colors for charms 1..5 (and 6 = uncharmed gold)
charm_cols      dd 0xFFE076, 0x72DEFF, 0xFF6888, 0x70DC9B, 0xFFB658, C_GOLD

month_days      db 31,28,31,30,31,30,31,31,30,31,30,31
align 4
month_names     dd m1,m2,m3,m4,m5,m6,m7,m8,m9,m10,m11,m12
day_names       dd d1,d2,d3,d4,d5,d6,d7
phase_names     dd p0,p1,p2,p3,p4,p5,p6,p7
charm_names     dd c0,c1,c2,c3,c4,c5

m1  db 'January',0
m2  db 'February',0
m3  db 'March',0
m4  db 'April',0
m5  db 'May',0
m6  db 'June',0
m7  db 'July',0
m8  db 'August',0
m9  db 'September',0
m10 db 'October',0
m11 db 'November',0
m12 db 'December',0
d1  db 'Monday',0
d2  db 'Tuesday',0
d3  db 'Wednesday',0
d4  db 'Thursday',0
d5  db 'Friday',0
d6  db 'Saturday',0
d7  db 'Sunday',0
p0  db 'New moon',0
p1  db 'Waxing crescent',0
p2  db 'First quarter',0
p3  db 'Waxing gibbous',0
p4  db 'Full moon',0
p5  db 'Waning gibbous',0
p6  db 'Last quarter',0
p7  db 'Waning crescent',0
c0  db 'Choose a Senshi charm',0
c1  db 'Moonlit  (Moon)',0
c2  db 'Serene  (Mercury)',0
c3  db 'Fiery  (Mars)',0
c4  db 'Blooming  (Jupiter)',0
c5  db 'Radiant  (Venus)',0

title           db 'Moonlight - Silver Millennium Diary',0
s_title         db 'Moonlight',0
s_prev          db '<',0
s_next          db '>',0
s_week          db 'Mo',0,'Tu',0,'We',0,'Th',0,'Fr',0,'Sa',0,'Su',0
s_today         db 'Today',0
s_save          db 'Save',0
s_full          db 'Expand',0
s_cozy          db 'Cozy',0
s_lock          db 'Lock',0
s_pin_btn       db 'PIN',0
s_btn_b         db 'B',0
s_btn_i         db 'I',0
s_btn_u         db 'U',0
s_btn_s         db 'S',0
s_btn_h         db 'H',0
s_btn_em        db 'Emoji',0
s_set_pin       db 'Set 4-digit PIN',0
s_chg_pin       db 'Change PIN',0
s_rem_pin       db 'Remove PIN',0
s_cancel        db 'Cancel',0
s_pin_new1      db 'Choose a 4-digit PIN (Esc cancels)',0
s_pin_new2      db 'Confirm your 4-digit PIN',0
s_pin_nomatch   db 'PINs did not match - try again',0

s_md_bold       db '****',0
s_md_ital       db '**',0
s_md_under      db '____',0
s_md_strike     db '~~~~',0
s_md_hilite     db '====',0

align 4
color_tags      dd ct_pink, ct_blue, ct_red, ct_green, ct_gold, ct_purple
ct_pink         db '{pink}{/}',0
ct_blue         db '{blue}{/}',0
ct_red          db '{red}{/}',0
ct_green        db '{green}{/}',0
ct_gold         db '{gold}{/}',0
ct_purple       db '{purple}{/}',0

align 4
color_open_names dd co_pink, co_blue, co_red, co_green, co_gold, co_purple
co_pink         db 6, '{pink}'
co_blue         db 6, '{blue}'
co_red          db 5, '{red}'
co_green        db 7, '{green}'
co_gold         db 6, '{gold}'
co_purple       db 8, '{purple}'

; 6 jewel ink colors: Pink, Blue, Red, Green, Gold, Purple (light vs dark themes)
align 4
ink_pal_light   dd 0xD24486, 0x2674BC, 0xC4344C, 0x288450, 0xB4781A, 0x7642B4
ink_pal_dark    dd 0xFF8CC4, 0x76D4FF, 0xFF728C, 0x6CE09C, 0xFFD466, 0xC698FF

; 16 UTF-8 emoji sequences (5 bytes per row: length, b0, b1, b2, b3)
emoji_utf8:
                db 4, 0xF0, 0x9F, 0x8C, 0x99    ; 0x80 moon
                db 3, 0xE2, 0x9C, 0xA8, 0       ; 0x81 sparkles
                db 4, 0xF0, 0x9F, 0x92, 0x96    ; 0x82 sparkling heart
                db 4, 0xF0, 0x9F, 0x8C, 0xB8    ; 0x83 cherry blossom
                db 3, 0xE2, 0xAD, 0x90, 0       ; 0x84 star
                db 4, 0xF0, 0x9F, 0x90, 0xB1    ; 0x85 cat
                db 4, 0xF0, 0x9F, 0xA6, 0x8B    ; 0x86 butterfly/moth
                db 3, 0xE2, 0x98, 0x80, 0       ; 0x87 sun
                db 4, 0xF0, 0x9F, 0x8C, 0xA7    ; 0x88 rain
                db 3, 0xE2, 0x98, 0x81, 0       ; 0x89 cloud
                db 3, 0xE2, 0x98, 0x95, 0       ; 0x8A coffee/tea
                db 4, 0xF0, 0x9F, 0x8E, 0xB5    ; 0x8B music
                db 4, 0xF0, 0x9F, 0x98, 0x8A    ; 0x8C smile
                db 4, 0xF0, 0x9F, 0xA5, 0xBA    ; 0x8D pleading/soft
                db 4, 0xF0, 0x9F, 0x98, 0xB4    ; 0x8E sleepy
                db 4, 0xF0, 0x9F, 0x92, 0x8E    ; 0x8F crystal gem

align 4
theme_names     dd s_th_ivory, s_th_night, s_th_sakura, s_th_moon
s_th_ivory      db 'Ivory',0
s_th_night      db 'Night',0
s_th_sakura     db 'Sakura',0
s_th_moon       db 'Moon',0
s_word          db ' word',0
s_words         db ' words',0
s_usb_ok        db 'USB docked',0
s_usb_wait      db 'insert USB',0
s_seal_title    db 'Moon Seal',0
s_seal_unlock   db 'Press Ctrl+L or click to unseal',0
s_seal_pin      db 'Enter 4-digit Moon Seal PIN',0
s_seal_bad      db 'Seal rejected - try again',0
s_sealfile      db '/SEAL.TXT',0
s_folder        db 'diary'
s_charm         db 'charm: '

PROMPT_COUNT = 8
align 4
prompts         dd pr0, pr1, pr2, pr3, pr4, pr5, pr6, pr7
pr0 db 'In the name of the Moon, what happened today?',0
pr1 db 'What little spark made you smile tonight?',0
pr2 db 'What wish would you seal in the Silver Crystal?',0
pr3 db 'Who were your guardians or allies today?',0
pr4 db 'What felt heavy that you can set down tonight?',0
pr5 db 'What quiet magic did you notice today?',0
pr6 db 'Write a note to your future self under this moon.',0
pr7 db 'What are you grateful for as the stars come out?',0

st_blank        db 'new page',0
st_loaded       db 'saved page',0
st_edit         db 'writing...',0
st_saved        db 'saved',0
st_full         db 'this page is full',0
st_fail         db 'not saved, disk error '
st_fail_no      db '00',0
st_closefail    db 'not saved! close again to quit',0
st_nousb        db 'insert USB stick to save',0
st_usb_save     db 'USB found - press Save',0

align 4
usb_roots       dd u0, u1, u2, u3, u4, u5, 0
u0              db '/usbhd0/1',0
u1              db '/usbhd1/1',0
u2              db '/usbhd2/1',0
u3              db '/usbhd3/1',0
u4              db '/usbhd0/2',0
u5              db '/usbhd1/2',0

align 4
font:           file 'mothlight_font.bin'
align 4
emojis:         file 'emojis.bin'
align 4
cameos:         file 'moonlight_cameos.bin'

align 4
I_END:
; ------------------------- uninitialised data ------------------------
params          rb 1024                 ; filled by the kernel at start
app_path        rb 4096
align 4
BSS_START:
target          rd 1
frame           rd 1
last_frame      rd 1
last_edit       rd 1
burst           rd 1
burst_a         rd 1
burst_r         rd 1
dirty           rd 1
close_warned    rd 1
keys_seen       rd 1
status          rd 1
today_y         rd 1
today_m         rd 1
today_d         rd 1
cur_y           rd 1
cur_m           rd 1
cur_d           rd 1
month_len       rd 1
first_col       rd 1
phase           rd 1
phase_cos       rd 1
phase_no        rd 1
mood            rd 1
mood_drawn      rd 1
text_len        rd 1
caret           rd 1
top_line        rd 1
line_count      rd 1
folder_end      rd 1
usb_mode        rd 1
usb_ready       rd 1
usb_poll        rd 1
dark_mode       rd 1
mascot          rd 1
prompt_idx      rd 1
sealed          rd 1
pin_len         rd 1
pin_entered     rd 1
seal_err        rd 1
col_paper       rd 1
col_rule        rd 1
col_ink         rd 1
col_soft        rd 1
col_date        rd 1
col_warn        rd 1
col_hint        rd 1
col_hilite      rd 1
ink_pal_ptr     rd 1
col_btn_save    rd 1
col_caret_xor   rd 1
emoji_open      rd 1
bar_x           rd 1
tray_x          rd 1
seal_btn_x      rd 1
cur_style       rd 1
cur_adv         rd 1
glyph_yo        rd 1
glyph_bx        rd 1
glyph_by        rd 1
pin_tmp         rb 8
cur_w           rd 1
cur_h           rd 1
cur_pw          rd 1
cur_ph          rd 1
cur_tw          rd 1
cur_tw20        rd 1
cur_pcx         rd 1
cur_pcx_f       rd 1
cur_charm_x     rd 1
cur_charm_x20   rd 1
cur_charm_y     rd 1
cur_charm_y13   rd 1
cur_charm_y14   rd 1
cur_charm_y19   rd 1
cur_charm_yf    rd 1
cur_btn_r       rd 1
cur_rows        rd 1
cur_rows_px     rd 1
cur_h_f         rd 1
cur_hill1_y     rd 1
cur_hill2_y     rd 1
cur_fly_y       rd 1
cur_scroll_x    rd 1
cur_scroll_y    rd 1
cur_seal_y      rd 1
cur_seal_yf     rd 1
cur_full_x      rd 1
undo_valid      rd 1
undo_len        rd 1
undo_caret      rd 1
pin_buf         rb 8
pin_in          rb 8
gx              rd 1
gy              rd 1
g_side          rd 1
g_unside        rd 1
g_alpha         rd 1
stem_h          rd 1
stem_t          rd 1
stem_w          rd 1
stem_col        rd 1
run_x           rd 1
run_w           rd 1
run_col         rd 1
run_font        rd 1
body_adv        rb 256
mx              rd 1
my              rd 1
ix              rd 1
iy              rd 1
fx              rd 1
fy              rd 1
f1              rd 1
f2              rd 1
f3              rd 1
f4v             rd 1
flap            rd 1
moth_y          rd 1
day_col         rd 1
has_page        rb 32
headbuf         rb 16
tmp             rb 64
folder          rb 5200
probe_buf       rb 1024
proc_info       rb 1024
line_start      rd TEXT_MAX+2
textbuf         rb TEXT_MAX+4
style_buf       rb TEXT_MAX+4
undo_buf        rb TEXT_MAX+4
filebuf         rb FILE_MAX+64
align 4
BSS_END:
backdrop        rd MAX_W*MAX_H
layer           rd 2                    ; size header for text output
pixels          rd MAX_W*MAX_H
screen          rd MAX_W*MAX_H
                rb 8192
align 16
STACK_TOP:
MEM_END:
