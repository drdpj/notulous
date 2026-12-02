\ ******************************************************************
\ NOTULOUS - a god game for the BBC Master 128
\ Terrain, walkers, settlements, nana and a rival deity
\ Copyright (C) 2026 drdpj
\ This program is free software: you can redistribute it and/or modify
\ it under the terms of the GNU General Public License as published by
\ the Free Software Foundation, either version 3 of the License, or (at
\ your option) any later version. See LICENSE.
\ ******************************************************************

CPU 1                       \ 65C02

\ ---- OS / hardware -------------------------------------------------
OSCLI   = &FFF7
OSWRCH  = &FFEE
OSWORD  = &FFF1
OSBYTE  = &FFF4
OCC     = &3000             \ last walker seen per cell (main RAM, never cleared)
CRTC_REG = &FE00
CRTC_DAT = &FE01
ROMSEL  = &FE30
ROMSEL_COPY = &F4
ACCCON  = &FE34

\ ---- memory map ----------------------------------------------------
\ &0000-&008F  zero page
\ &0400-&07FF  walker and building tables
\ &0E00-&0FFF  view buffers
\ &1000-&1FFF  height map, 64x64 corners
\ &2000-&2FFF  cell contents (bit7 building, bits 0-3 population)
\ &2E00-&2FFF  loader (discarded once the game runs)
\ &3000-&417F  load buffer for CODE, unused afterwards
\ &4180-&7FFF  screen: main RAM = buffer 0, shadow RAM = buffer 1
\ &8000-&BFFF  sideways RAM bank SWBANK: all code and graphics
SWBANK   = 4
MAP      = &1000
CONT     = &2000
SCREEN   = &4180
SCR_ROWS = 25               \ 25 character rows = 200 lines
SCR_LINES = SCR_ROWS * 8
HUD_LINE = 184

MAPW     = 64
MAXH     = 7
VIEW     = 8                \ cells across the view
VIEW_X0  = 40               \ screen byte column of the view's north corner
VIEW_Y0  = 40               \ screen line of the view's north corner (h=0)

MAXW     = 80               \ walkers, both sides
MAXB     = 128              \ buildings
SIM_CS   = 8                \ centiseconds per simulation step
RAISE_COST = 1
TREE_COST = 30
SKIN_T   = 16               \ effect lengths, in growth ticks (~1.3s)
SEA_T    = 10
ECL_T    = 20
HVN      = 10               \ status values tracked for redraw
KEY_DELAY = 25              \ key auto-repeat: first repeat after (cs)
KEY_RATE = 5                \ then one repeat per this many cs
GROW_MASK = 7               \ a building grows on 1 tick in GROW_MASK+1
SPLIT_MIN = 8               \ only settlements with room for this many send people out
GORILLA_STR = 40            \ a new gorilla's strength; it loses 1 a round
NPOW     = 8                \ powers
RALLY    = 2                \ with a tree up, walkers settle this near it
NANA_DIV = 32               \ a side earns 1 nana per this many settled
MINI_COL = 64               \ minimap: byte column and line of its top left
MINI_LINE = 12
MINIBUF  = &BC00            \ 16 x 32 bytes of minimap terrain (not saved)
ERN      = 32               \ back-row sprites remembered per buffer

\ ---- zero page -----------------------------------------------------
ORG &00
.acc_base   SKIP 1          \ ACCCON bits we preserve
.disp       SKIP 1          \ displayed buffer: 0 main, 1 shadow
.src        SKIP 2          \ sprite source
.scr        SKIP 2          \ screen pointer
.coff       SKIP 2          \ column offset (bytes*8)
.line       SKIP 1          \ current screen line
.cnt        SKIP 1
.tmp        SKIP 1
.tmp2       SKIP 1
.tmp3       SKIP 1
.sw         SKIP 1          \ sprite width bytes
.sh         SKIP 1          \ sprite height lines
.sidx       SKIP 1
.k          SKIP 1
.mptr       SKIP 2          \ -> MAP(px,py)
.cptr       SKIP 2          \ -> CONT(px,py)
.px         SKIP 1          \ map point / cell
.py         SKIP 1
.pt         SKIP 1          \ target height
.ox         SKIP 1
.oy         SKIP 1
.cx         SKIP 1          \ view cell loop counters
.cy         SKIP 1
.ci         SKIP 1
.vi         SKIP 1
.base       SKIP 1
.shape      SKIP 1
.viewx      SKIP 1          \ map coords of the view's top-left corner
.viewy      SKIP 1
.vx4        SKIP 1          \ viewx*4, viewy*4 (walker units)
.vy4        SKIP 1
.curx       SKIP 1          \ cursor map point
.cury       SKIP 1
.oldcx      SKIP 1
.oldcy      SKIP 1
.seed       SKIP 2
.n          SKIP 1
.spn        SKIP 2          \ tile run table pointer
.hs         SKIP 1          \ screen half-row (4 lines) index
.q          SKIP 1          \ tile quarter 0..4
.tbase      SKIP 2          \ tile data start
.vdirty     SKIP 1          \ renders that still need the view cleared
.changed    SKIP 1          \ something visible changed: render + flip
.w          SKIP 1          \ current walker
.wcur       SKIP 1
.rx         SKIP 1
.ry         SKIP 1
.dir        SKIP 1
.tries      SKIP 1
.nb         SKIP 1          \ buildings in use
.bi         SKIP 1
.bpop       SKIP 1
.cap        SKIP 1
.grow       SKIP 1          \ building pass: 1 grow, 0 only check
.simt       SKIP 1
.lastclk    SKIP 1
.nana_lo    SKIP 2          \ per side: 0 player, 1 rival
.nana_hi    SKIP 2
.pop_lo     SKIP 2
.pop_hi     SKIP 2
.hv         SKIP HVN        \ status values now / last drawn
.hud_last   SKIP HVN
.own        SKIP 1          \ side being worked on
.gameover   SKIP 1          \ 0 playing, 1 won, 2 lost
.aiact      SKIP 1
.optr       SKIP 2          \ -> OCC(px,py)
.treeon     SKIP 2          \ per side: banana tree planted?
.treex      SKIP 2          \ its cell
.treey      SKIP 2
.force      SKIP 1          \ redraw (and clear) next frame
.cost       SKIP 1
.numlo      SKIP 1
.numhi      SKIP 1
.dig        SKIP 4
.clkbuf     SKIP 5
.hcol       SKIP 1          \ HUD column being drawn
.tptr       SKIP 2
.sea        SKIP 1          \ sea level: 0, or 2 in a monsoon
.seat       SKIP 1          \ monsoon ticks left
.skint      SKIP 2          \ per caster: banana skins ticks left
.skinx      SKIP 2
.skiny      SKIP 2
.eclt       SKIP 2          \ per side: eclipsed ticks left
.foe        SKIP 1
.pw         SKIP 1
.costhi     SKIP 1
.fl         SKIP 1
.bar        SKIP 1
.zp_end
ASSERT zp_end <= &90

\ ---- tables in main RAM -------------------------------------------
ORG &0400
.wstate     SKIP MAXW       \ 0 free, 1 walking, 2 gorilla
.wx         SKIP MAXW       \ position in quarter cells
.wy         SKIP MAXW
.wtx        SKIP MAXW       \ target
.wty        SKIP MAXW
.wstr       SKIP MAXW       \ followers carried
.wnext      SKIP MAXW       \ per-frame view bucket chain
.wown       SKIP MAXW       \ side
.wdir       SKIP MAXW       \ heading when wandering
.bx         SKIP MAXB
.by         SKIP MAXB
.pacc_lo    SKIP 2          \ population being totalled this round
.pacc_hi    SKIP 2
.nacc       SKIP 2          \ settled people towards the next nana
.cmoved     SKIP 1          \ the cursor moved this loop
.skipped    SKIP 1          \ the last loop skipped the simulation
.wfull      SKIP 1          \ every walker slot taken this round
.phase      SKIP 1          \ which sixteenth of the buildings to grow
.recon      SKIP 1          \ remember sprites drawn now (back rows)
.scol       SKIP 1          \ byte column of the sprite being drawn
.ebuf       SKIP 1          \ buffer being drawn: 0 main, 1 shadow
.ebase      SKIP 1          \ ebuf * ERN
.ecnt       SKIP 1
.eline      SKIP 1
.elines     SKIP 1
.ew8        SKIP 1
.mline      SKIP 1          \ minimap: next line to refresh
.mneed      SKIP 2          \ per buffer: minimap needs copying to it
.mh         SKIP 1
.mcolor     SKIP 1
.mpx        SKIP 1
.mln        SKIP 1
.ovx        SKIP 1          \ view position the minimap last showed
.ovy        SKIP 1
.sblk       SKIP 14         \ SOUND / ENVELOPE parameter block
.march      SKIP 1          \ decide: walking to our tree, not settling yet
ASSERT P% <= &0800

ORG &0E00
.vh         SKIP (VIEW+1) * (VIEW+1)    \ corner heights in view
.vc         SKIP VIEW * VIEW            \ cell contents in view
.vhead      SKIP VIEW * VIEW            \ first walker per view cell
.er_n       SKIP 2                      \ per buffer: sprites to erase, &FF = all
.er_col     SKIP ERN * 2
.er_line    SKIP ERN * 2
.er_w       SKIP ERN * 2
.er_h       SKIP ERN * 2
ASSERT P% <= MAP

\ ==================================================================
\ Sideways RAM: code and graphics
\ ==================================================================
ORG &8000
GUARD &C000

INKEY_SPACE = -99

MACRO KEYTEST k
    lda #&81 : ldx #LO(k) : ldy #&FF : jsr OSBYTE
    cpx #&FF
ENDMACRO

.code_start

.game_start
{
    ldx #&FF : txs
    sei
    lda ACCCON : and #&F0 : sta acc_base   \ MOS ROM at &C000, not HAZEL
    sta ACCCON              \ main RAM to CPU, display main
    cli

    lda #229 : ldx #1 : ldy #0 : jsr OSBYTE     \ ESCAPE is just a key
    lda #4 : ldx #1 : ldy #0 : jsr OSBYTE       \ cursor keys give codes
    lda #11 : ldx #KEY_DELAY : ldy #0 : jsr OSBYTE  \ auto-repeat delay
    lda #12 : ldx #KEY_RATE : ldy #0 : jsr OSBYTE   \ and rate
    lda #15 : ldx #1 : jsr OSBYTE                   \ empty the buffer
    jsr set_envelopes

    \ 200-line display starting at SCREEN
    ldx #0
.crtc
    lda crtc_tab,x : sta CRTC_REG
    lda crtc_tab+1,x : sta CRTC_DAT
    inx : inx : cpx #crtc_tab_end - crtc_tab : bne crtc

    \ clear both buffers
    stz disp
    lda acc_base : sta ACCCON : jsr clear_all
    lda acc_base : ora #4 : sta ACCCON : jsr clear_all
    lda acc_base : sta ACCCON

    \ clear game state
    ldx #0
.zs stz wstate,x : inx : cpx #MAXW : bne zs
    stz nb
    stz gameover
    stz treeon : stz treeon+1
    stz sea : stz seat
    stz pacc_lo : stz pacc_lo+1 : stz pacc_hi : stz pacc_hi+1
    stz nacc : stz nacc+1 : stz wfull : stz skipped
    lda #&FF : sta er_n : sta er_n+1
    stz skint : stz skint+1 : stz eclt : stz eclt+1
    ldx #1
.zn lda #50 : sta nana_lo,x : stz nana_hi,x
    stz pop_lo,x : stz pop_hi,x
    dex : bpl zn
    lda #&FF : ldx #HVN-1
.zh sta hud_last,x : dex : bpl zh

    jsr read_clock : sta seed           \ a new world every game
    lda clkbuf+1 : ora #1 : sta seed+1
    jsr gen_map
    jsr place_walkers
    stz mline
    ldx #16
.mm phx : jsr mini_update : plx : dex : bne mm

    lda #28 : sta viewx : sta viewy
    lda #32 : sta curx : sta cury
    lda #2 : sta vdirty
    lda #&FF : sta oldcx
    jsr read_clock : sta lastclk
}
.main_loop
{
    jsr read_keys
    lda gameover : bne over
    \ the cursor comes first: on a loop where it moved, draw it straight
    \ away and let the simulation wait (but never two loops running)
    lda cmoved : beq sim
    lda skipped : bne sim
    inc skipped
    bra play
.sim
    stz skipped
    jsr sim_sched
    bra play
.over
    KEYTEST INKEY_SPACE : bne play
    jmp game_start
.play
    stz changed
    jsr render
    lda #19 : jsr OSBYTE        \ wait for vsync
    lda changed : beq same
    lda disp : eor #1 : sta disp
.same
    lda disp : ora acc_base : sta ACCCON \ show the newest frame; CPU on main RAM
    jmp main_loop
}

.crtc_tab
    EQUB 6, SCR_ROWS
    EQUB 7, 31
    EQUB 12, HI(SCREEN DIV 8)
    EQUB 13, LO(SCREEN DIV 8)
.crtc_tab_end

\ ------------------------------------------------------------------
\ clear_all: zero SCREEN..&7FFF in whichever RAM the CPU sees
.clear_all
{
    lda #0 : tax
.lp
    FOR p, 0, (&8000 - SCREEN) DIV 256 - 1
      sta SCREEN + p * 256, x
    NEXT
    inx : beq tail : jmp lp
.tail
    ldx #((&8000 - SCREEN) MOD 256) - 1
.tl
    sta &8000 - ((&8000 - SCREEN) MOD 256), x
    dex : cpx #&FF : bne tl
    rts
}

\ clear_view: zero byte columns 8..71 of character rows 1..21 (lines
\ 8..175): in each row that is two contiguous 256-byte blocks
.clear_view
{
    lda #0 : tax
.lp
    FOR r, 1, 21
      sta SCREEN + r * 640 + 64, x
      sta SCREEN + r * 640 + 64 + 256, x
    NEXT
    inx : beq dn : jmp lp
.dn rts
}

\ ------------------------------------------------------------------
\ Random: 16-bit galois LFSR, returns A
.random
{
    lda seed : asl a : rol seed+1 : bcc nx
    eor #&2D
.nx sta seed
    lda seed+1 : eor seed
    rts
}

\ read_clock: low byte of the OS centisecond clock in A
.read_clock
{
    lda #1 : ldx #LO(clkbuf) : ldy #HI(clkbuf) : jsr OSWORD
    lda clkbuf
    rts
}

\ ------------------------------------------------------------------
\ map_addr: mptr = MAP + py*64 + px, cptr = CONT + py*64 + px
\ (leaves X alone)
.map_addr
{
    lda py : asl a : asl a : asl a : asl a : asl a : asl a
    ora px : sta mptr : sta cptr
    sta optr
    lda py : lsr a : lsr a : tay
    ora #HI(MAP) : sta mptr+1
    tya : ora #HI(CONT) : sta cptr+1
    tya : ora #HI(OCC) : sta optr+1
    rts
}

\ cell_flat: cell (px,py) -> A = its height if all four corners match,
\ else &FF; 0 if it is under the sea (level sea). Leaves X alone.
.cell_flat
{
    jsr map_addr
    lda (mptr) : sta tmp
    ldy #1 : lda (mptr),y : cmp tmp : bne no
    ldy #64 : lda (mptr),y : cmp tmp : bne no
    ldy #65 : lda (mptr),y : cmp tmp : bne no
    lda tmp : cmp sea : beq wet : bcc wet
    rts
.wet lda #0 : rts
.no                                 \ sloped: water only if all under the sea
    lda sea : beq ff
    lda (mptr) : cmp sea : beq n1 : bcs ff
.n1 ldy #1 : lda (mptr),y : cmp sea : beq n2 : bcs ff
.n2 ldy #64 : lda (mptr),y : cmp sea : beq n3 : bcs ff
.n3 ldy #65 : lda (mptr),y : cmp sea : beq wet : bcs ff
    bra wet
.ff lda #&FF : rts
}

\ raise_to: make map(px,py) >= pt, pushing neighbours up to keep slopes legal
.raise_to
{
    jsr map_addr
    lda (mptr) : cmp pt : bcs done
    lda pt : sta (mptr)
    cmp #2 : bcc done
    ldx #7
.dl
    lda px : pha : lda py : pha : lda pt : pha : phx
    lda px : clc : adc dxtab,x : cmp #MAPW : bcs skip : sta px
    lda py : clc : adc dytab,x : cmp #MAPW : bcs skip : sta py
    dec pt
    jsr raise_to
.skip
    plx : pla : sta pt : pla : sta py : pla : sta px
    dex : bpl dl
.done
    rts
}

\ lower_to: make map(px,py) <= pt
.lower_to
{
    jsr map_addr
    lda pt : cmp (mptr) : bcs done
    sta (mptr)
    cmp #MAXH - 1 : bcs done
    ldx #7
.dl
    lda px : pha : lda py : pha : lda pt : pha : phx
    lda px : clc : adc dxtab,x : cmp #MAPW : bcs skip : sta px
    lda py : clc : adc dytab,x : cmp #MAPW : bcs skip : sta py
    inc pt
    jsr lower_to
.skip
    plx : pla : sta pt : pla : sta py : pla : sta px
    dex : bpl dl
.done
    rts
}

\ neighbour offsets: 0 E(+x), 2 S(+y), 4 W(-x), 6 N(-y), odd = diagonals
.dxtab EQUB 1, 1, 0, &FF, &FF, &FF, 0, 1
.dytab EQUB 0, 1, 1, 1, 0, &FF, &FF, &FF

\ raise / lower the point (px,py) by one level
.raise_point
{
    jsr map_addr
    lda (mptr) : cmp #MAXH : bcs no
    inc a : sta pt
    jmp raise_to
.no rts
}
.lower_point
{
    jsr map_addr
    lda (mptr) : beq no
    dec a : sta pt
    jmp lower_to
.no rts
}

\ ------------------------------------------------------------------
\ gen_map: flat sea, then islands built by random walks that raise land
.gen_map
{
    lda #HI(MAP) : sta mptr+1 : stz mptr
    ldx #32 : lda #0 : tay          \ MAP and CONT are contiguous
.cl sta (mptr),y : iny : bne cl
    inc mptr+1 : dex : bne cl

    lda #14 : sta n
.island
    jsr random : and #31 : clc : adc #16 : sta px    \ start near the middle
    jsr random : and #31 : clc : adc #16 : sta py
    lda #90 : sta k
.walk
    jsr random : and #7 : tax
    lda px : clc : adc dxtab,x : cmp #60 : bcs stay : cmp #4 : bcc stay : sta px
.stay
    lda py : clc : adc dytab,x : cmp #60 : bcs stay2 : cmp #4 : bcc stay2 : sta py
.stay2
    lda px : pha : lda py : pha
    jsr map_addr
    lda (mptr) : cmp #4 : bcs high      \ keep islands fairly low
    jsr raise_point
.high
    pla : sta py : pla : sta px
    dec k : bne walk
    dec n : bne island
    rts
}

\ place_walkers: a dozen followers each, the player's in the start square
\ at (16,16) and the rival's at (32,32)
.place_walkers
{
    stz own : lda #16 : jsr place_side
    lda #1 : sta own : lda #32
    \ fall through
}
.place_side                         \ A = corner of a 16x16 start square
{
    sta ox
    lda #12 : sta n
    stz tries
.try
    dec tries : beq done
    jsr random : and #15 : clc : adc ox : sta px
    jsr random : and #15 : clc : adc ox : sta py
    jsr cell_flat : cmp #0 : beq try        \ not in the sea
    lda #1 : jsr spawn_walker
    dec n : bne try
.done
    rts
}

\ read_keys: arrows move the cursor (map axes), A raises, Z lowers
.read_keys
{
    \ every key comes through the MOS keyboard buffer: its interrupt
    \ catches every press and auto-repeats at a fixed rate however busy
    \ we are, so handle everything queued since the last loop
    stz cmoved
.kq lda #&81 : ldx #0 : ldy #0 : jsr OSBYTE   \ INKEY(0)
    cpy #0 : beq got
    jmp keysdone                                \ buffer empty
.got
    txa : sec : sbc #136 : cmp #4 : bcs notcur
    tax : inc cmoved                            \ a cursor key
    lda kdx,x : clc : adc curx : cmp #MAPW : bcs cy0 : sta curx
.cy0 lda kdy,x : clc : adc cury : cmp #MAPW : bcs kq : sta cury
    bra kq
.notcur
    lda gameover : bne kq                       \ only SPACE once it is over
    txa : and #&DF                              \ either case
    cmp #'A' : beq raise
    cmp #'Z' : beq lower
    cmp #'B' : beq tree
    cmp #'S' : beq snd
    txa : sec : sbc #'1' : cmp #NPOW : bcs kq   \ keys 1-8 cast powers
    jsr player_cast
    bra kq
.tree
    jsr plant_tree
    bra kq
.snd
    lda #210 : ldx #1 : ldy #&FF : jsr OSBYTE   \ sound off / on
    bra kq
.raise
    lda curx : sta px : lda cury : sta py
    jsr map_addr : lda (mptr) : cmp #MAXH : bcs kj    \ already the top
    ldy #0 : lda #RAISE_COST : jsr pay : bcs kj
    jsr raise_point
    jsr check_buildings
    lda #SFX_RAISE : jsr sfx
.kj jmp kq
.lower
    lda curx : sta px : lda cury : sta py
    jsr map_addr : lda (mptr) : beq kj                \ already sea bed
    ldy #0 : lda #RAISE_COST : jsr pay : bcs kj
    jsr lower_point
    jsr check_buildings
    lda #SFX_LOWER : jsr sfx
    jmp kq
.keysdone
    \ keep the cursor inside the view, scrolling the view if needed
    lda curx : sec : sbc viewx : bcs x1
    lda curx : sta viewx : bra x2
.x1 cmp #VIEW+1 : bcc x2
    lda curx : sec : sbc #VIEW : sta viewx
.x2 lda cury : sec : sbc viewy : bcs y1
    lda cury : sta viewy : bra y2
.y1 cmp #VIEW+1 : bcc y2
    lda cury : sec : sbc #VIEW : sta viewy
.y2 lda viewx : asl a : asl a : sta vx4
    lda viewy : asl a : asl a : sta vy4
    rts
}

\ plant_tree: move our banana tree to the cell at the cursor
.plant_tree
{
    lda curx : cmp #MAPW-1 : bcc x1 : lda #MAPW-2
.x1 sta px
    lda cury : cmp #MAPW-1 : bcc y1 : lda #MAPW-2
.y1 sta py
    lda treeon : beq new
    lda px : cmp treex : bne new
    lda py : cmp treey : bne new
    stz treeon                           \ B on our tree pulls it up
    lda #1 : sta force
    lda #SFX_LOWER : jmp sfx
.new
    ldy #0 : lda #TREE_COST : jsr pay : bcs done
    lda px : sta treex : lda py : sta treey
    lda #1 : sta treeon : sta force
    lda #SFX_TREE : jsr sfx
.done
    rts
}

\ pay: side Y spends A nana (pay16: A low, costhi high); carry set if
\ it cannot
.kdx EQUB &FF, 1, 0, 0                   \ codes 136-139: left right down up
.kdy EQUB 0, 0, 1, &FF

.pay
    stz costhi
.pay16
{
    sta cost
    lda nana_lo,y : sec : sbc cost : tax
    lda nana_hi,y : sbc costhi : bcc no
    sta nana_hi,y : txa : sta nana_lo,y
    clc : rts
.no cpy #0 : bne ai
    lda #SFX_NOPE : jsr sfx             \ the player can't afford it
.ai sec : rts
}

\ ------------------------------------------------------------------
\ Powers. cast: power A for side own, centred on cell (ox,oy). Carry set
\ if the side cannot afford it.
.cast
{
    sta pw : tax
    lda pcost_hi,x : sta costhi
    lda pcost_lo,x
    ldy own : jsr pay16 : bcs no
    lda own : eor #1 : sta foe
    lda #1 : sta force
    ldx pw
    lda psnd2,x : bmi one : jsr sfx
.one lda pw : clc : adc #SFX_POWER : jsr sfx
    lda pw : asl a : tax
    jmp (pjump,x)
.no rts
}
\ powers in order of cost: the keys, the bar, POWER_ICONS and the power
\ sounds in sfxtab all follow this order
ECLIPSE = 7                             \ its icon also marks an eclipse
.psnd2  EQUB &FF, &FF, &FF, &FF, SFX_GOR2, SFX_VOLC2, &FF, SFX_ECL2   \ second voice
.pjump  EQUW p_quake, p_skins, p_termites, p_monsoon, p_gorilla, p_volcano, p_harvest, p_eclipse
.pcost_lo EQUB LO(50), LO(80), LO(150), LO(250), LO(300), LO(400), LO(600), LO(1000)
.pcost_hi EQUB HI(50), HI(80), HI(150), HI(250), HI(300), HI(400), HI(600), HI(1000)

\ Gorilla: a gorilla appears at the centre (on land) and hunts the foe.
\ If there is no room for it, the Nana is given back.
.p_gorilla
{
    lda ox : sta px : lda oy : sta py
    jsr cell_flat : cmp #0 : beq refund
    lda #GORILLA_STR : jsr spawn_walker : bcs refund
    lda #2 : sta wstate,x
    rts
.refund
    ldy own : ldx pw
    lda nana_lo,y : clc : adc pcost_lo,x : sta nana_lo,y
    lda nana_hi,y : adc pcost_hi,x : sta nana_hi,y
    rts
}

\ player_cast: power A at the cursor
.player_cast
{
    pha
    stz own
    lda curx : cmp #MAPW-1 : bcc x1 : lda #MAPW-2
.x1 sta ox
    lda cury : cmp #MAPW-1 : bcc y1 : lda #MAPW-2
.y1 sta oy
    pla : jmp cast
}

\ Quake: shake the land up and down around the centre
.p_quake
{
    lda #24 : sta n
.q  jsr random : and #7 : cmp #7 : bcs q
    clc : adc ox : sec : sbc #3 : cmp #MAPW : bcs qn : sta px
.q2 jsr random : and #7 : cmp #7 : bcs q2
    clc : adc oy : sec : sbc #3 : cmp #MAPW : bcs qn : sta py
    jsr random : bmi dn
    jsr raise_point : bra qn
.dn jsr lower_point
.qn dec n : bne q
    jmp check_buildings
}

\ Banana skins: for a while, enemy walkers near the centre slip about
.p_skins
{
    ldx own
    lda #SKIN_T : sta skint,x
    lda ox : sta skinx,x : lda oy : sta skiny,x
    rts
}

\ Termites: enemy buildings near the centre lose half their people;
\ empty ones fall down
.p_termites
{
    stz bi
.l  ldy bi : cpy nb : bcs done
    lda bx,y : sta px : sec : sbc ox : clc : adc #3 : cmp #7 : bcs nx
    lda by,y : sta py : sec : sbc oy : clc : adc #3 : cmp #7 : bcs nx
    jsr map_addr
    lda (cptr) : and #&40 : beq o0 : lda #1
.o0 cmp foe : bne nx
    lda (cptr) : and #15 : lsr a : beq kill
    sta tmp : lda (cptr) : and #&F0 : ora tmp : sta (cptr)
.nx inc bi : bra l
.kill
    lda #0 : sta (cptr)
    jsr remove_building             \ the last building moves into slot bi
    bra l
.done
    rts
}

\ Monsoon: the sea rises two levels for a while
.p_monsoon
{
    lda #2 : sta sea
    lda #SEA_T : sta seat
    jmp check_buildings
}

\ Volcano: a mountain bursts up at the centre
.p_volcano
{
    lda ox : sta px : lda oy : sta py
    lda #MAXH : sta pt : jsr raise_to
    lda #8 : sta n
.r  jsr random : and #3 : clc : adc ox : dec a : cmp #MAPW : bcs rn : sta px
    jsr random : and #3 : clc : adc oy : dec a : cmp #MAPW : bcs rn : sta py
    jsr raise_point
.rn dec n : bne r
    jmp check_buildings
}

\ Harvest festival: every one of our settlements fills up
.p_harvest
{
    stz bi
.l  ldy bi : cpy nb : bcs done
    lda bx,y : sta px : lda by,y : sta py
    jsr map_addr : lda (cptr) : and #&40 : beq o0 : lda #1
.o0 cmp own : bne nx
    jsr capacity
    jsr map_addr
    lda cap : jsr clamp15 : sta tmp
    lda (cptr) : and #&C0 : ora tmp : sta (cptr)
.nx inc bi : bra l
.done
    rts
}

\ Eclipse: the enemy earns no nana and its people wander aimlessly
.p_eclipse
{
    ldx foe
    lda #ECL_T : sta eclt,x
    rts
}

\ tick_effects: run down the timed powers, once per growth tick
.tick_effects
{
    ldx #1
.t  lda skint,x : beq s
    dec skint,x : bne s
    lda #1 : sta force
.s  lda eclt,x : beq e : dec eclt,x
.e  dex : bpl t
    lda seat : beq m
    dec seat : bne m
    stz sea : lda #1 : sta force
.m  rts
}

\ ------------------------------------------------------------------
\ Simulation
\ sim_sched: run one step per SIM_CS centiseconds of real time
.sim_sched
{
    jsr read_clock
    sec : sbc lastclk
    cmp #SIM_CS : bcc done
    cmp #SIM_CS * 2 : bcc keep
    lda clkbuf : sta lastclk          \ behind: let the world slow down
    jmp sim_step                      \ rather than the controls
.keep
    lda lastclk : clc : adc #SIM_CS : sta lastclk
    jmp sim_step
.done
    rts
}

.sim_step
{
    inc simt
    ldx #MAXW-1
.wl
    lda wstate,x : beq next
    stx w
    jsr walker_step
    ldx w
.next
    dex : bpl wl
    \ a sixteenth of the buildings grow each step
    lda #1 : sta grow
    lda simt : and #15 : sta phase
    jsr building_pass
    jsr mini_update
    lda phase : bne done
    jsr tick_effects
    jsr ai_tick
.done
    rts
}

.ownbit EQUB 0, &40

\ clamp15: A = min(A, 15)
.clamp15
{
    cmp #16 : bcc ok : lda #15
.ok rts
}

\ walker_step: X = walker. Head for the target; at the target decide.
\ Then fight any enemy walker in the same cell.
.walker_step
{
    lda wx,x : cmp wtx,x : bne move
    lda wy,x : cmp wty,x : bne move
    lda wstate,x : cmp #2 : beq ape
    jsr decide
    bra decided
.ape
    jsr gorilla_decide
.decided
    ldx w
    lda wstate,x : bne meet
    rts
.move
    lda wx,x : cmp wtx,x : beq my : bcc incx
    dec wx,x : bra my
.incx inc wx,x
.my lda wy,x : cmp wty,x : beq chk : bcc incy
    dec wy,x : bra chk
.incy inc wy,x
.chk                                \ drown if the ground went under water
    lda wx,x : lsr a : lsr a : sta px
    lda wy,x : lsr a : lsr a : sta py
    jsr cell_flat : cmp #0 : bne meet2
    stz wstate,x
    rts
.meet
    lda wx,x : lsr a : lsr a : sta px
    lda wy,x : lsr a : lsr a : sta py
    jsr map_addr
.meet2
    \ OCC holds the last walker seen here, if it is still here
    lda (optr) : beq claim
    dec a : tay
    cpy #MAXW : bcs claim
    cpy w : beq claim
    lda wstate,y : beq claim
    lda wx,y : lsr a : lsr a : cmp px : bne claim
    lda wy,y : lsr a : lsr a : cmp py : bne claim
    lda wown,y : cmp wown,x : beq friend
    jsr battle : bcc claim
    rts
.claim
    txa : inc a : sta (optr)
    rts
.friend                             \ friends meeting at their tree join up
    lda wstate,x : cmp #2 : beq claim   \ (not gorillas)
    lda wstate,y : cmp #2 : beq claim
    phy
    lda wown,x : tay
    lda treeon,y : beq nomerge
    lda treex,y : cmp px : bne nomerge
    lda treey,y : cmp py : bne nomerge
    ply
    lda wstr,x : clc : adc wstr,y : bcc sum : lda #255
.sum sta wstr,x
    lda #0 : sta wstate,y
    jmp claim
.nomerge
    ply
    jmp claim
}

\ decide: X = walker standing at a cell centre.
\ Attack an enemy building here or next door; settle on flat empty land
\ here or next door; otherwise keep walking the same way.
.decide
{
    lda wown,x : sta own
    lda wx,x : lsr a : lsr a : sta px : sta ox
    lda wy,x : lsr a : lsr a : sta py : sta oy
    jsr cell_flat : sta fl
    cmp #0 : bne dry
    stz wstate,x                    \ the sea came up over us
    rts
.dry
    \ on the enemy's banana skins: slide off somewhere at random
    lda own : eor #1 : tay
    lda skint,y : beq noslip
    lda ox : sec : sbc skinx,y : clc : adc #2 : cmp #5 : bcs noslip
    lda oy : sec : sbc skiny,y : clc : adc #2 : cmp #5 : bcs noslip
    jsr random : and #7 : sta dir : tax
    lda ox : clc : adc dxtab,x : cmp #MAPW-1 : bcs stuck : sta px
    lda oy : clc : adc dytab,x : cmp #MAPW-1 : bcs stuck : sta py
    jmp gow
.stuck
    rts
.noslip
    ldy own : lda eclt,y : beq awake
    jmp wander                      \ eclipsed: just wander
.awake
    jsr skirmish : bcc calm
    rts
.calm
    \ with our tree up, walkers rally to it: they settle only near it
    stz march
    ldy own : lda treeon,y : beq home
    lda treex,y : sec : sbc ox : bcs t1 : eor #&FF : inc a
.t1 cmp #RALLY+1 : bcs far
    lda treey,y : sec : sbc oy : bcs t2 : eor #&FF : inc a
.t2 cmp #RALLY+1 : bcc home
.far inc march
.home
    lda ox : sta px : lda oy : sta py : jsr map_addr   \ skirmish moved cptr
    lda fl
    cmp #&FF : beq look
    lda march : bne mlook
    lda (cptr) : bne occupied
    lda nb : cmp #MAXB : bcs look
    \ settle
    lda wstr,x : jsr clamp15
    ora #&80 : ldy own : ora ownbit,y : sta (cptr)
    ldy nb : lda px : sta bx,y : lda py : sta by,y
    inc nb
    stz wstate,x
    lda own : bne quiet
    lda #SFX_SETTLE : jsr sfx
.quiet
    rts
.mlook
    lda (cptr)                      \ marching: still attack what we pass
    bpl look
.occupied
    sta tmp2
    and #&40 : beq o0 : lda #1
.o0 cmp own : beq look
    jmp attack
.look
    \ an enemy building next door?
    ldx #7
.e1
    lda ox : clc : adc dxtab,x : cmp #MAPW-1 : bcs e2 : sta px
    lda oy : clc : adc dytab,x : cmp #MAPW-1 : bcs e2 : sta py
    jsr map_addr : lda (cptr) : bpl e2
    and #&40 : beq e3 : lda #1
.e3 cmp own : beq e2
    jmp go
.e2 dex : bpl e1
    lda march : bne totree
    \ flat empty land next door?
    jsr random : and #7 : sta dir
    lda #8 : sta tries
.try
    ldx dir
    lda ox : clc : adc dxtab,x : cmp #MAPW-1 : bcs nxt : sta px
    lda oy : clc : adc dytab,x : cmp #MAPW-1 : bcs nxt : sta py
    jsr cell_flat : cmp #&FF : beq nxt : cmp #0 : beq nxt
    lda (cptr) : bne nxt
    jmp go
.nxt
    lda dir : inc a : and #7 : sta dir
    dec tries : bne try
    \ homeless: head for our banana tree, if we have one
.totree
    ldy own : lda treeon,y : beq wander
    lda treex,y : sec : sbc ox : jsr sign3 : sta tmp2
    lda treey,y : sec : sbc oy : jsr sign3
    sta tmp3 : asl a : adc tmp3 : adc tmp2 : tax   \ (dy+1)*3 + (dx+1)
    lda towards,x : bmi stay                     \ we are at the tree
    sta dir : tax
    lda ox : clc : adc dxtab,x : sta px
    lda oy : clc : adc dytab,x : sta py
    jsr cell_flat : cmp #0 : beq wander          \ sea in the way
    jmp gow
.stay
    rts
.wander
    \ keep going the way we were, turning when the sea is in the way
    ldx w : lda wdir,x : sta dir
    lda #6 : sta tries
.rt
    ldx dir
    lda ox : clc : adc dxtab,x : cmp #MAPW-1 : bcs turn : sta px
    lda oy : clc : adc dytab,x : cmp #MAPW-1 : bcs turn : sta py
    jsr cell_flat : cmp #0 : bne gow
.turn
    jsr random : and #7 : sta dir
    dec tries : bne rt
    rts
.gow
    ldx w : lda dir : sta wdir,x
.go
    ldx w
    lda px : asl a : asl a : ora #2 : sta wtx,x
    lda py : asl a : asl a : ora #2 : sta wty,x
    rts
}

\ battle: walkers X and Y (enemies) fight. The stronger survives,
\ weakened by the loser. Carry set if X died. Keeps X.
.battle
{
    lda #SFX_FIGHT : jsr sfx
    lda wstr,x : cmp wstr,y : beq both : bcc lose
    sec : sbc wstr,y : sta wstr,x
    lda #0 : sta wstate,y
    clc : rts
.lose
    lda wstr,y : sec : sbc wstr,x : sta wstr,y
    stz wstate,x
    sec : rts
.both
    stz wstate,x
    lda #0 : sta wstate,y
    sec : rts
}

\ skirmish: walker w at cell (ox,oy), side own: fight an enemy walker in
\ a cell next door, if there is one. Carry set if there was a fight.
\ Leaves X = w; changes px, py and the map pointers.
.skirmish
{
    ldx #7
.d  lda ox : clc : adc dxtab,x : cmp #MAPW-1 : bcs nx : sta px
    lda oy : clc : adc dytab,x : cmp #MAPW-1 : bcs nx : sta py
    jsr map_addr
    lda (optr) : beq nx
    dec a : tay
    cpy #MAXW : bcs nx
    lda wstate,y : beq nx
    lda wown,y : cmp own : beq nx
    lda wx,y : lsr a : lsr a : cmp px : bne nx
    lda wy,y : lsr a : lsr a : cmp py : bne nx
    ldx w : jsr battle
    sec : rts
.nx dex : bpl d
    ldx w
    clc : rts
}

\ gorilla_decide: gorilla w at a cell centre. Fight enemy walkers next
\ door, smash an enemy building here or next door, or head for the
\ nearest one (or the enemy's banana tree).
.gorilla_decide
{
    lda wown,x : sta own : eor #1 : sta foe
    lda wx,x : lsr a : lsr a : sta px : sta ox
    lda wy,x : lsr a : lsr a : sta py : sta oy
    jsr cell_flat : cmp #0 : bne dry
    stz wstate,x                    \ gorillas can't swim
    rts
.dry
    jsr skirmish : bcc calm
    rts
.calm
    \ an enemy building here or next door: smash it
    ldx #8
.s  lda ox : cpx #8 : beq s1 : clc : adc dxtab,x
.s1 cmp #MAPW-1 : bcs sn : sta px
    lda oy : cpx #8 : beq s2 : clc : adc dytab,x
.s2 cmp #MAPW-1 : bcs sn : sta py
    jsr map_addr
    lda (cptr) : bpl sn
    and #&40 : beq s3 : lda #1
.s3 cmp foe : bne sn
    \ the people inside fight back: it costs the gorilla one strength each
    lda #SFX_SMASH : jsr sfx
    lda #1 : sta force
    lda (cptr) : and #15 : sta bpop
    ldx w
    lda wstr,x : cmp bpop : beq spent : bcc spent
    sbc bpop : sta wstr,x
    lda #0 : sta (cptr)
    jmp remove_building
.spent                                  \ too many: the gorilla is beaten
    lda bpop : sec : sbc wstr,x : sta tmp
    lda (cptr) : and #&F0 : ora tmp : sta (cptr)
    stz wstate,x
    rts
.sn dex : bpl s
    \ hunt: the nearest enemy building
    lda #&FF : sta tmp3             \ best distance so far
    stz bi
.h  ldy bi : cpy nb : bcs hunted
    lda bx,y : sta px : lda by,y : sta py
    jsr map_addr
    lda (cptr) : and #&40 : beq h0 : lda #1
.h0 cmp foe : bne hn
    lda px : sec : sbc ox : bcs h1 : eor #&FF : inc a
.h1 sta tmp
    lda py : sec : sbc oy : bcs h2 : eor #&FF : inc a
.h2 cmp tmp : bcs h3 : lda tmp      \ distance: the larger of the two
.h3 cmp tmp3 : bcs hn
    sta tmp3
    lda px : sta rx : lda py : sta ry
.hn inc bi : bra h
.hunted
    lda tmp3 : cmp #&FF : bne head
    ldy foe : lda treeon,y : beq roam  \ nothing left but the tree
    lda treex,y : sta rx : lda treey,y : sta ry
.head
    lda rx : sec : sbc ox : jsr sign3 : sta tmp2
    lda ry : sec : sbc oy : jsr sign3
    sta tmp3 : asl a : adc tmp3 : adc tmp2 : tax   \ (dy+1)*3 + (dx+1)
    lda towards,x : bmi roam
    sta dir : jsr step : bcc moved
.roam
    jsr random : and #7 : sta dir
    jsr step
.moved
    ldx w
    rts

\ step: aim gorilla w one cell in direction dir, unless that is sea or
\ off the map. Carry set if it can't.
.step
    ldx dir
    lda ox : clc : adc dxtab,x : cmp #MAPW-1 : bcs no : sta px
    lda oy : clc : adc dytab,x : cmp #MAPW-1 : bcs no : sta py
    jsr cell_flat : cmp #0 : beq no
    ldx w
    lda dir : sta wdir,x
    lda px : asl a : asl a : ora #2 : sta wtx,x
    lda py : asl a : asl a : ora #2 : sta wty,x
    clc : rts
.no sec : rts
}

\ attack: walker w meets enemy building at (px,py), content in tmp2,
\ cptr pointing at it. The walker is spent either way.
\ sign3: A = signed difference -> 0 (negative), 1 (zero), 2 (positive)
.sign3
{
    cmp #0 : beq z : bmi n
    lda #2 : rts
.z  lda #1 : rts
.n  lda #0 : rts
}
\ direction (dxtab index) for (dy+1)*3 + (dx+1); &FF = no move
.towards EQUB 5, 6, 7, 4, &FF, 0, 3, 2, 1

.attack
{
    ldx w
    stz wstate,x
    lda tmp2 : and #15 : sta bpop
    lda wstr,x : cmp bpop : beq tie : bcc weaker
    sec : sbc bpop : jsr clamp15        \ stronger: take it over
    ora #&80 : ldy own : ora ownbit,y : sta (cptr)
    lda #SFX_CAPTURE : jmp sfx
.weaker
    lda bpop : sec : sbc wstr,x : sta tmp
    lda tmp2 : and #&C0 : ora tmp : sta (cptr)
    rts
.tie
    lda #0 : sta (cptr)
    \ fall through
}
\ remove_building: drop (px,py) from the building list
.remove_building
{
    ldy #0
.f  cpy nb : bcs done
    lda bx,y : cmp px : bne nx
    lda by,y : cmp py : bne nx
    dec nb : ldx nb
    lda bx,x : sta bx,y : lda by,x : sta by,y
.done
    rts
.nx iny : bra f
}

\ spawn_walker: A = followers, side own, at the centre of cell (px,py).
\ Carry set if every walker slot is taken. Uses X.
.spawn_walker
{
    sta tmp3
    ldx #MAXW-1
.f  lda wstate,x : beq got
    dex : bpl f
    sec : rts
.got
    lda #1 : sta wstate,x
    lda tmp3 : sta wstr,x
    lda own : sta wown,x
    lda seed : and #7 : sta wdir,x
    lda px : asl a : asl a : ora #2 : sta wx,x : sta wtx,x
    lda py : asl a : asl a : ora #2 : sta wy,x : sta wty,x
    clc : rts
}

\ check_buildings: knock down buildings whose land is no longer flat
.check_buildings
    stz grow
    \ fall through
\ building_pass: for each building, collapse it if its cell is not flat
\ land; if grow, add a follower up to its capacity, send out half when
\ full, pay its side nana, total the populations and see who has won.
.building_pass
{
    stz bi
    lda grow : beq bl
    lda phase : sta bi : bne bl
    \ a new round
    stz pacc_lo : stz pacc_lo+1 : stz pacc_hi : stz pacc_hi+1
    stz wfull
.bl
    ldy bi : cpy nb : bcc go : jmp bdone
.go
    lda bx,y : sta px : lda by,y : sta py
    jsr cell_flat : sta tmp2
    lda (cptr) : and #15 : sta bpop
    lda (cptr) : and #&40 : beq o0 : lda #1
.o0 sta own
    lda tmp2 : cmp #&FF : beq gone : cmp #0 : bne land
.gone jmp destroy
.land
    lda grow : beq nextb
    jsr capacity
    lda bpop : cmp cap : bcs full
    jsr random : and #GROW_MASK : bne store    \ a new follower now and then
    inc bpop : bra store
.full
    lda cap : cmp #SPLIT_MIN : bcc store    \ too cramped to send anyone
    lda bpop
    lsr a : sta tmp2                \ half of them leave
    lda wfull : bne store           \ no room for walkers this round
    jsr spawn_walker : bcc left
    lda #1 : sta wfull : bra store
.left
    lda bpop : sec : sbc tmp2 : sta bpop
.store
    jsr map_addr
    lda bpop : ora #&80 : ldy own : ora ownbit,y : sta (cptr)
    ldx own
    lda bpop : clc : adc pacc_lo,x : sta pacc_lo,x
    bcc p1 : inc pacc_hi,x
.p1 lda eclt,x : bne nextb          \ eclipsed: no nana
    lda nacc,x : clc : adc bpop     \ 1 nana per NANA_DIV settled people
    cmp #NANA_DIV : bcc nn
    sbc #NANA_DIV
    inc nana_lo,x : bne nn : inc nana_hi,x
.nn sta nacc,x
.nextb
    lda grow : beq n1
    lda bi : clc : adc #16 : sta bi : jmp bl
.n1 inc bi : jmp bl
.destroy
    lda #0 : sta (cptr)
    lda tmp2 : beq s2                \ drowned: nobody escapes
    lda wfull : bne s2
    lda bpop : bne s1 : lda #1
.s1 jsr spawn_walker
.s2 dec nb
    ldx nb : ldy bi
    lda bx,x : sta bx,y : lda by,x : sta by,y
    jmp bl
.bdone
    lda grow : beq done
    lda phase : cmp #15 : bne done
    \ end of a round: settled people plus walkers make the population
    ldx #1
.cp lda pacc_lo,x : sta pop_lo,x : lda pacc_hi,x : sta pop_hi,x
    dex : bpl cp
    ldx #MAXW-1
.wp lda wstate,x : beq wn
    cmp #2 : bne folk
    dec wstr,x : bne wn                 \ a hungry gorilla wastes away
    stz wstate,x : bra wn
.folk
    ldy wown,x
    lda wstr,x : clc : adc pop_lo,y : sta pop_lo,y
    bcc wn
    lda pop_hi,y : inc a : sta pop_hi,y
.wn dex : bpl wp
    \ cap nana at 9999
    ldx #1
.cl lda nana_hi,x : cmp #HI(9999) : bcc cn : bne clamp
    lda nana_lo,x : cmp #LO(9999) + 1 : bcc cn
.clamp
    lda #LO(9999) : sta nana_lo,x : lda #HI(9999) : sta nana_hi,x
.cn dex : bpl cl
    \ has a side been wiped out?
    lda pop_lo+1 : ora pop_hi+1 : bne ralive
    lda #1 : sta gameover               \ the rival is gone
    lda #SFX_WIN : jmp jingle
.ralive
    lda pop_lo : ora pop_hi : bne done
    lda #2 : sta gameover               \ we are gone
    lda #SFX_LOSE : jmp jingle
.done
    rts
}

\ capacity: cap = 4 + 2 per flat land cell beside (px,py)
.capacity
{
    lda #4 : sta cap
    lda px : sta ox : lda py : sta oy
    ldx #6
.lp
    lda ox : clc : adc dxtab,x : cmp #MAPW-1 : bcs nx : sta px
    lda oy : clc : adc dytab,x : cmp #MAPW-1 : bcs nx : sta py
    jsr cell_flat : cmp #&FF : beq nx : cmp #0 : beq nx
    inc cap : inc cap
.nx dex : dex : bpl lp
    lda ox : sta px : lda oy : sta py
    rts
}

\ ------------------------------------------------------------------
\ The rival deity: a few times a tick it levels a corner near one of its
\ settlements (or walkers) towards that settlement's height, to make
\ room to grow. Its level ground is never touched; anyone else's may be.
.ai_tick
{
    lda #1 : sta own
    jsr ai_tree
    jsr ai_power
    lda #1 : sta own
    lda #3 : sta aiact
.act
    jsr ai_pick : bcs done
    lda ox : sta px : lda oy : sta py
    jsr map_addr : lda (mptr) : beq next   \ nothing to level to at sea
    sta tmp3
.rp jsr random : and #7 : cmp #5 : bcs rp
    clc : adc ox : sec : sbc #2 : cmp #MAPW : bcs next : sta px
.rq jsr random : and #7 : cmp #5 : bcs rq
    clc : adc oy : sec : sbc #2 : cmp #MAPW : bcs next : sta py
    jsr map_addr : lda (mptr) : cmp tmp3 : beq next
    php
    ldy #1 : lda #RAISE_COST : jsr pay : bcs nopay
    plp : bcc up
    jsr lower_point : bra next
.up jsr raise_point : bra next
.nopay
    plp : bra done
.next
    dec aiact : bne act
.done
    jmp check_buildings
}

\ ai_tree: now and then, if the rival outnumbers us, it moves its banana
\ tree onto one of our settlements so its homeless walkers go raiding
.ai_tree
{
    lda simt : and #63 : bne done
    lda pop_hi+1 : cmp pop_hi : bcc done : bne more
    lda pop_lo+1 : cmp pop_lo : bcc done : beq done
.more
    jsr ai_target : bcs done
    ldy #1 : lda #TREE_COST : jsr pay : bcs done
    lda ox : sta treex+1 : lda oy : sta treey+1
    lda #1 : sta treeon+1
.done
    rts
}

\ ai_power: now and then the rival casts a random power at one of our
\ settlements, if it can afford it
.ai_power
{
    lda simt : and #127 : cmp #64 : bne done
    jsr ai_target : bcs done
    jsr random : and #7                 \ any of the eight powers
    ldx #1 : stx own
    jmp cast
.done
    rts
}

\ ai_target: ox,oy = one of the player's settlements; carry set if none
.ai_target
{
    lda #16 : sta tries
.t  jsr random : and #127 : cmp nb : bcs n
    tay : lda bx,y : sta px : lda by,y : sta py
    jsr map_addr : lda (cptr) : bpl n : and #&40 : bne n
    lda px : sta ox : lda py : sta oy
    clc : rts
.n  dec tries : bne t
    sec : rts
}

\ ai_pick: ox,oy = cell of a random rival settlement, or failing that a
\ rival walker. Carry set if it has neither.
.ai_pick
{
    lda #8 : sta tries
.b  lda nb : beq w
    jsr random : and #127 : cmp nb : bcs bn
    tay : lda bx,y : sta px : lda by,y : sta py
    jsr map_addr : lda (cptr) : and #&40 : beq bn
    lda px : sta ox : lda py : sta oy
    clc : rts
.bn dec tries : bne b
.w  lda #16 : sta tries
.wl jsr random : and #127 : cmp #MAXW : bcs wn
    tax : lda wstate,x : beq wn
    lda wown,x : beq wn
    lda wx,x : lsr a : lsr a : sta ox
    lda wy,x : lsr a : lsr a : sta oy
    clc : rts
.wn dec tries : bne wl
    sec : rts
}

\ ------------------------------------------------------------------
\ render: draw the view into the hidden buffer if anything changed
.render
{
    \ corner heights (9x9) and cell contents (8x8), noting changes
    stz vi
    lda viewy : sta py
    lda #VIEW+1 : sta cy
.row
    lda viewx : sta px
    jsr map_addr
    ldy #0 : ldx vi
.col
    lda (mptr),y : cmp sea : bcs dry : lda sea
.dry cmp vh,x : beq same
    sta vh,x
    lda #2 : sta vdirty : sta changed   \ terrain under the view changed
.same
    inx : iny : cpy #VIEW+1 : bne col
    stx vi
    inc py
    dec cy : bne row

    stz vi
    lda viewy : sta py
    lda #VIEW : sta cy
.crow
    lda viewx : sta px
    jsr map_addr
    ldy #0 : ldx vi
.ccol
    lda (cptr),y : cmp vc,x : beq csame
    sta vc,x
    lda #1 : sta changed
.csame
    inx : iny : cpy #VIEW : bne ccol
    stx vi
    inc py
    dec cy : bne crow

    \ walkers in view, chained per view cell
.buckets
    lda force : beq nf
    sta changed : stz force
    lda #2 : sta vdirty
.nf
    ldx #VIEW*VIEW - 1 : lda #&FF
.hc sta vhead,x : dex : bpl hc
    ldx #MAXW-1
.wb
    lda wstate,x : beq wn
    lda wx,x : lsr a : lsr a : sec : sbc viewx : cmp #VIEW : bcs wn
    sta tmp
    lda wy,x : lsr a : lsr a : sec : sbc viewy : cmp #VIEW : bcs wn
    sta tmp2
    asl a : asl a : asl a : ora tmp : tay
    lda vhead,y : sta wnext,x
    txa : sta vhead,y
    lda #1 : sta changed
.wn dex : bpl wb

    \ cursor moved?
    lda curx : cmp oldcx : bne moved
    lda cury : cmp oldcy : beq nomove
.moved
    lda #1 : sta changed
    lda curx : sta oldcx : lda cury : sta oldcy
.nomove
    lda viewx : cmp ovx : bne vmove
    lda viewy : cmp ovy : beq vsame
.vmove
    lda viewx : sta ovx : lda viewy : sta ovy
    lda #1 : sta mneed : sta mneed+1
.vsame
    lda mneed : ora mneed+1 : beq nomini
    lda #1 : sta changed
.nomini
    \ status line changed?
    lda nana_lo : sta hv : lda nana_hi : sta hv+1
    lda pop_lo : sta hv+2 : lda pop_hi : sta hv+3
    lda pop_lo+1 : sta hv+4 : lda pop_hi+1 : sta hv+5
    lda gameover : sta hv+6
    lda eclt : beq e0 : lda #1
.e0 sta hv+7
    lda eclt+1 : beq e1 : lda #1
.e1 sta hv+8
    stz hv+9                        \ powers we can afford
    ldx #NPOW-1
.af lda nana_lo : cmp pcost_lo,x : lda nana_hi : sbc pcost_hi,x : rol hv+9
    dex : bpl af
    ldx #HVN-1
.hc2 lda hv,x : cmp hud_last,x : bne hudch
    dex : bpl hc2
    bra nohud
.hudch
    lda #1 : sta changed
.nohud
    lda changed : bne draw
    rts                             \ nothing to do: keep showing this frame
.draw
    \ CPU to the hidden buffer
    lda disp : bne tomain
    lda acc_base : ora #4 : sta ACCCON : bra go     \ draw shadow, show main
.tomain
    lda acc_base : ora #1 : sta ACCCON              \ draw main, show shadow
.go
    ldx #0 : lda disp : bne b0 : inx    \ ebuf: the buffer being drawn
.b0 stx ebuf : lda ebtab,x : sta ebase
    lda vdirty : beq erase
    dec vdirty
    jsr clear_view
    ldx ebuf : stz er_n,x
    lda #1 : sta mneed,x            \ the clear took part of the minimap
    bra noclear
.erase
    jsr erase_old                   \ just where sprites stuck out before
.noclear
    jsr draw_terrain
    jsr draw_cursor
    jsr mini_blit
    jmp draw_hud
}

.ebtab EQUB 0, ERN

\ erase_old: blank the back-row sprites last drawn into this buffer (or
\ the whole view if there were too many to remember)
.erase_old
{
    ldx ebuf : lda er_n,x : beq done
    stz er_n,x
    cmp #&FF : bne some
    jmp clear_view
.some
    sta ecnt
    ldx ebase
.ent
    lda er_line,x : sta eline
    lda er_h,x : sta elines
    lda er_w,x : asl a : asl a : asl a : sta ew8
    ldy er_col,x
    lda col8_lo,y : sta coff : lda col8_hi,y : sta coff+1
.ln ldy eline : cpy #SCR_LINES : bcs nl
    lda line_lo,y : clc : adc coff : sta scr
    lda line_hi,y : adc coff+1 : sta scr+1
    lda ew8 : sec : sbc #8 : tay
.by lda #0 : sta (scr),y
    tya : sec : sbc #8 : tay : bcs by
.nl inc eline
    dec elines : bne ln
    inx
    dec ecnt : bne ent
.done
    rts
}

\ record: if recon, remember the sprite about to be drawn (scol, line,
\ sw, sh) so erase_old can blank it when this buffer is next drawn
.record
{
    lda recon : beq done
    ldx ebuf : lda er_n,x : cmp #ERN : bcs over
    inc er_n,x
    clc : adc ebase : tax
    lda scol : sta er_col,x
    lda line : sta er_line,x
    lda sw : sta er_w,x
    lda sh : sta er_h,x
.done
    rts
.over
    lda #&FF : sta er_n,x           \ too many: clear it all next time
    rts
}

.draw_terrain
{
    stz cy : stz vi
.cyl
    stz cx
.cxl
    ldx vi
    \ base = min of the four corners
    lda vh,x
    cmp vh+1,x : bcc m1 : lda vh+1,x
.m1 cmp vh+VIEW+1,x : bcc m2 : lda vh+VIEW+1,x
.m2 cmp vh+VIEW+2,x : bcc m3 : lda vh+VIEW+2,x
.m3 sta base
    \ shape bits N E S W
    stz shape
    lda vh,x : cmp base : beq s1 : lda #8 : tsb shape
.s1 lda vh+1,x : cmp base : beq s2 : lda #4 : tsb shape
.s2 lda vh+VIEW+2,x : cmp base : beq s3 : lda #2 : tsb shape
.s3 lda vh+VIEW+1,x : cmp base : beq s4 : lda #1 : tsb shape
.s4
    ldy shape
    bne land
    lda base : cmp sea : bne land
    ldy #16                         \ flat at sea level: water
.land
    lda tile_lo,y : sta tbase
    lda tile_hi,y : sta tbase+1
    lda run_lo,y : sta spn
    lda run_hi,y : sta spn+1
    \ column = VIEW_X0 - 4 + (cx-cy)*4
    lda cx : sec : sbc cy : asl a : asl a : clc : adc #VIEW_X0 - 4
    tax
    lda col8_lo,x : sta coff
    lda col8_hi,x : sta coff+1
    \ line = VIEW_Y0 - 4 + (cx+cy)*8 - base*4
    lda base : asl a : asl a : sta tmp
    lda cx : clc : adc cy : asl a : asl a : asl a
    clc : adc #VIEW_Y0 - 4 : sec : sbc tmp
    sta line
    jsr plot_tile
    jsr cell_objects

    inc vi
    inc cx : lda cx : cmp #VIEW : beq rowdone : jmp cxl
.rowdone
    inc vi                          \ skip the last corner of the row
    inc cy : lda cy : cmp #VIEW : beq alldone : jmp cyl
.alldone
    rts
}

\ cell_objects: building and walkers on view cell (cx,cy), whose tile
\ has just been drawn with its lowest corner at height base
.cell_objects
{
    stz recon                       \ only the back rows can stick out
    lda cx : cmp #2 : bcc rb
    lda cy : cmp #2 : bcs rf
.rb inc recon
.rf
    ldy #1                          \ banana skins lie on the ground
.pl lda skint,y : beq pn
    lda cx : clc : adc viewx : sec : sbc skinx,y : clc : adc #2 : cmp #5 : bcs pn
    sta tmp
    lda cy : clc : adc viewy : sec : sbc skiny,y : clc : adc #2 : cmp #5 : bcs pn
    sta tmp3 : asl a : asl a : adc tmp3 : adc tmp : tax
    lda peelpat,x : beq pn
    lda #LO(gfx_peels) : sta src : lda #HI(gfx_peels) : sta src+1
    lda #3 : sta sh
    phy : jsr cell_sprite : ply
.pn dey : bpl pl
    lda cy : asl a : asl a : asl a : ora cx : sta ci
    tax : lda vc,x : bpl nob
    sta tmp2
    ldx #0
    and #&40 : beq side0 : ldx #3       \ rival sprites follow ours
.side0
    lda tmp2 : and #15
    cmp #4 : bcc pick : inx
    cmp #9 : bcc pick : inx
.pick
    lda bld_lo,x : sta src
    lda bld_hi,x : sta src+1
    lda bld_h,x : sta sh
    jsr cell_sprite
.nob
    ldy #1                          \ banana trees
.tr lda treeon,y : beq tn
    lda treex,y : sec : sbc viewx : cmp cx : bne tn
    lda treey,y : sec : sbc viewy : cmp cy : bne tn
    lda tree_lo,y : sta src
    lda tree_hi,y : sta src+1
    lda #12 : sta sh
    phy : jsr cell_sprite : ply
.tn dey : bpl tr
    ldx ci : lda vhead,x
.wl cmp #&FF : bne wmore
    jmp done
.wmore
    sta wcur : tax
    lda wx,x : sec : sbc vx4 : sta rx
    lda wy,x : sec : sbc vy4 : sta ry
    \ stand at the height of the nearest corner
    lda wx,x : clc : adc #2 : lsr a : lsr a : sta px
    lda wy,x : clc : adc #2 : lsr a : lsr a : sta py
    jsr map_addr : lda (mptr) : cmp sea : bcs wdry : lda sea
.wdry asl a : asl a : sta tmp
    lda rx : sec : sbc ry : clc : adc #VIEW_X0 - 1
    tax : stx scol
    lda col8_lo,x : sta coff
    lda col8_hi,x : sta coff+1
    lda rx : clc : adc ry : asl a
    clc : adc #VIEW_Y0 - 7 : sec : sbc tmp
    sta line
    ldx wcur : ldy wown,x
    lda wstate,x : cmp #2 : beq big
    lda wlk_lo,y : sta src
    lda wlk_hi,y : sta src+1
    lda #2 : sta sw
    lda #8 : sta sh
    bra plot
.big
    lda gor_lo,y : sta src
    lda gor_hi,y : sta src+1
    lda #3 : sta sw
    lda #9 : sta sh
    dec line
.plot
    jsr plot_sprite
    ldx wcur : lda wnext,x
    jmp wl
.done
    rts
}
\ cell_sprite: 4-byte wide sprite src, sh lines, standing on the centre
\ of view cell (cx,cy) whose lowest corner is at height base
.cell_sprite
{
    lda sh : sta tmp
    lda #4 : sta sw
    lda cx : sec : sbc cy : asl a : asl a : clc : adc #VIEW_X0 - 2
    tax : stx scol
    lda col8_lo,x : sta coff
    lda col8_hi,x : sta coff+1
    \ bottom two lines below the cell centre
    lda base : asl a : asl a : clc : adc tmp : sta tmp
    lda cx : clc : adc cy : asl a : asl a : asl a
    clc : adc #VIEW_Y0 + 10 : sec : sbc tmp
    sta line
    jmp plot_sprite
}
.peelpat
    EQUB 1, 0, 1, 0, 1
    EQUB 0, 0, 0, 0, 0
    EQUB 1, 0, 1, 0, 1
    EQUB 0, 0, 0, 0, 0
    EQUB 1, 0, 1, 0, 1
.tree_lo EQUB LO(gfx_tree_p), LO(gfx_tree_r)
.tree_hi EQUB HI(gfx_tree_p), HI(gfx_tree_r)
.bld_lo EQUB LO(gfx_hut_p), LO(gfx_house_p), LO(gfx_hall_p)
       EQUB LO(gfx_hut_r), LO(gfx_house_r), LO(gfx_hall_r)
.bld_hi EQUB HI(gfx_hut_p), HI(gfx_house_p), HI(gfx_hall_p)
       EQUB HI(gfx_hut_r), HI(gfx_house_r), HI(gfx_hall_r)
.bld_h  EQUB 7, 10, 12, 7, 10, 12
.wlk_lo EQUB LO(gfx_walker_p), LO(gfx_walker_r)
.wlk_hi EQUB HI(gfx_walker_p), HI(gfx_walker_r)
.gor_lo EQUB LO(gfx_gorilla_p), LO(gfx_gorilla_r)
.gor_hi EQUB HI(gfx_gorilla_p), HI(gfx_gorilla_r)

.draw_cursor
{
    lda curx : sec : sbc viewx : sta cx
    lda cury : sec : sbc viewy : sta cy
    stz recon
    lda cx : cmp #2 : bcc rb
    lda cy : cmp #2 : bcs rf
.rb inc recon
.rf lda cy
    \ vh index = cy*9 + cx
    asl a : asl a : asl a : clc : adc cy : clc : adc cx : tax
    lda vh,x : asl a : asl a : sta tmp
    lda cx : sec : sbc cy : asl a : asl a : clc : adc #VIEW_X0 - 1
    tax : stx scol
    lda col8_lo,x : sta coff
    lda col8_hi,x : sta coff+1
    lda cx : clc : adc cy : asl a : asl a : asl a
    clc : adc #VIEW_Y0 - 2 : sec : sbc tmp
    sta line
    lda #LO(gfx_cursor) : sta src
    lda #HI(gfx_cursor) : sta src+1
    lda #2 : sta sw
    lda #4 : sta sh
    jmp plot_sprite
}

\ ------------------------------------------------------------------
\ Status line: nana and population
HUD = SCREEN + (HUD_LINE DIV 8) * 640
.draw_hud
{
    stz recon
    ldx #HVN-1
.cp lda hv,x : sta hud_last,x : dex : bpl cp
    lda #0 : tax
.cl sta HUD,x : sta HUD+256,x : sta SCREEN,x : sta SCREEN+256,x : inx : bne cl
    ldx #127
.cl2 sta HUD+512,x : sta SCREEN+512,x : dex : bpl cl2

    lda gameover : beq stats
    tax
    lda msg_lo-1,x : sta tptr : lda msg_hi-1,x : sta tptr+1
    lda #26 : sta hcol
.tl lda (tptr) : bmi tdone
    ldx hcol : jsr hud_char
    inc hcol : inc hcol
    inc tptr : bne tl : inc tptr+1 : bra tl
.tdone
    rts
.stats
    jsr draw_bar
    lda #LO(gfx_icon_nana) : ldy #HI(gfx_icon_nana) : ldx #4
    jsr hud_glyph
    lda nana_lo : sta numlo : lda nana_hi : sta numhi
    ldx #7 : jsr hud_number

    lda #LO(gfx_icon_pop_p) : ldy #HI(gfx_icon_pop_p) : ldx #30
    jsr hud_glyph
    lda pop_lo : sta numlo : lda pop_hi : sta numhi
    ldx #33 : jsr hud_number

    lda #LO(gfx_icon_pop_r) : ldy #HI(gfx_icon_pop_r) : ldx #56
    jsr hud_glyph
    lda pop_lo+1 : sta numlo : lda pop_hi+1 : sta numhi
    ldx #59
    jmp hud_number
}
\ draw_bar: keys 1-7 across the top, each with its power's icon if we
\ can afford it; an eclipse mark beside an eclipsed side's population
.draw_bar
{
    stz bar
.b  ldx bar
    lda #1 : sta line
    inx : ldy font_hi,x : lda font_lo,x : pha   \ digit bar+1
    ldx bar : lda barcol,x : tax : pla
    jsr glyph_at
    lda #1 : sta line
    ldx bar : lda bitmask,x : and hv+9 : beq poor
    ldy pico_hi,x : lda pico_lo,x : bra pic
.poor
    ldy pdim_hi,x : lda pdim_lo,x               \ dimmed: can't afford it
.pic pha
    lda barcol,x : clc : adc #3 : tax : pla
    jsr glyph_at
.nx inc bar : lda bar : cmp #NPOW : bne b
    lda hv+7 : beq e1
    lda #HUD_LINE : sta line
    lda #LO(gfx_powers + ECLIPSE * 14) : ldy #HI(gfx_powers + ECLIPSE * 14) : ldx #42 : jsr glyph_at
.e1 lda hv+8 : beq e2
    lda #HUD_LINE : sta line
    lda #LO(gfx_powers + ECLIPSE * 14) : ldy #HI(gfx_powers + ECLIPSE * 14) : ldx #68 : jsr glyph_at
.e2 rts
}
.barcol  EQUB 2, 12, 22, 32, 42, 52, 62, 72
.bitmask EQUB 1, 2, 4, 8, 16, 32, 64, 128
.pico_lo FOR i, 0, NPOW-1 : EQUB LO(gfx_powers + i * 14) : NEXT
.pico_hi FOR i, 0, NPOW-1 : EQUB HI(gfx_powers + i * 14) : NEXT
.pdim_lo FOR i, 0, NPOW-1 : EQUB LO(gfx_powers_dim + i * 14) : NEXT
.pdim_hi FOR i, 0, NPOW-1 : EQUB HI(gfx_powers_dim + i * 14) : NEXT

\ ------------------------------------------------------------------
\ Sound. sfx: play sound A from sfxtab (an 8-byte SOUND block); keeps X
\ and Y. Most sounds flush their channel, so they never wait for a queue.
\ S toggles the MOS sound suppression flag (*FX210).
SFX_RAISE = 0 : SFX_LOWER = 1 : SFX_NOPE = 2 : SFX_TREE = 3
SFX_SETTLE = 4 : SFX_FIGHT = 5 : SFX_CAPTURE = 6
SFX_POWER = 7                           \ 7-14: the powers, in pjump order
SFX_VOLC2 = 15 : SFX_ECL2 = 16
SFX_WIN = 17 : SFX_LOSE = 21            \ four notes each
SFX_GOR2 = 25 : SFX_SMASH = 26
SFX_COUNT = 27

.sfx
{
    phx : phy
    asl a : asl a : asl a : tax
    ldy #0
.c  lda sfxtab,x : sta sblk,y
    inx : iny : cpy #8 : bne c
    lda #7 : ldx #LO(sblk) : ldy #HI(sblk) : jsr OSWORD
    ply : plx
    rts
}

\ jingle: sounds A to A+3, queued one after another
.jingle
{
    sta tmp
    FOR i, 0, 3
      lda tmp : clc : adc #i : jsr sfx
    NEXT
    rts
}

\ set_envelopes: define envelopes 1-4 (OSWORD 8)
.set_envelopes
{
    ldx #0
.e  ldy #0
.c  lda envtab,x : sta sblk,y
    inx : iny : cpy #14 : bne c
    phx
    lda #8 : ldx #LO(sblk) : ldy #HI(sblk) : jsr OSWORD
    plx
    cpx #4 * 14 : bne e
    rts
}

\ n, T, PI1-3, PN1-3, AA, AD, AS, AR, ALA, ALD
.envtab
    EQUB 1, &81, 0, 0, 0, 0, 0, 0, 126, -8 AND 255, 0, -8 AND 255, 126, 0        \ blip
    EQUB 2, &81, 2, 0, 0, 30, 0, 0, 126, -4 AND 255, 0, -8 AND 255, 126, 40      \ rising
    EQUB 3, &81, -2 AND 255, 0, 0, 30, 0, 0, 126, -4 AND 255, 0, -8 AND 255, 126, 40 \ falling
    EQUB 4, &84, 0, 0, 0, 0, 0, 0, 126, -2 AND 255, 0, -4 AND 255, 126, 60       \ rumble

\ channel (&10 + n flushes), amplitude (-15..0, or envelope 1-4),
\ pitch (53 = middle C, 4 a semitone; noise 4-6 = white noise), duration
MACRO SND c, a, p, d
    EQUW c, a AND &FFFF, p, d
ENDMACRO
.sfxtab
    SND &11, 1, 149, 2          \ raise
    SND &11, 1, 117, 2          \ lower
    SND &11, -10, 9, 4          \ can't afford it: a low buzz
    SND &12, 2, 117, 8          \ banana tree
    SND &13, 1, 197, 1          \ one of ours settles
    SND &10, 1, 5, 2            \ a fight
    SND &13, 3, 160, 4          \ a building captured
    SND &10, 4, 6, 30           \ quake
    SND &11, 3, 180, 6          \ banana skins
    SND &10, 1, 4, 8            \ termites
    SND &10, 4, 5, 40           \ monsoon
    SND &10, 1, 6, 3            \ gorilla: a thump
    SND &10, 4, 6, 25           \ volcano
    SND &12, 2, 129, 10         \ harvest festival
    SND &13, 3, 137, 16         \ eclipse
    SND &11, 3, 89, 10          \ volcano, second voice
    SND &12, 3, 125, 16         \ eclipse, second voice
    SND &11, -12, 101, 4        \ victory
    SND 1, -12, 117, 4
    SND 1, -12, 129, 4
    SND 1, -12, 149, 12
    SND &11, -12, 117, 6        \ defeat
    SND 1, -12, 105, 6
    SND 1, -12, 97, 6
    SND 1, -12, 81, 16
    SND &11, 3, 45, 8           \ gorilla, second voice: a low growl
    SND &10, 4, 4, 6            \ a building smashed
ASSERT P% - sfxtab = SFX_COUNT * 8

\ ------------------------------------------------------------------
\ Minimap: the whole island as a diamond in the top right corner, turned
\ like the main view. Minimap pixel (p, l), p and l in 0..31, shows map
\ cell x = 2p + h - 31, y = h + 31 - 2p, where h = 2l + 1.

\ mini_update: work out two lines of MINIBUF; after all 32, every buffer
\ needs the new picture
.mini_update
{
    lda #2 : sta k
.ln lda mline : asl a                         \ src = MINIBUF + mline * 16
    asl a : asl a : asl a : sta src
    lda mline : lsr a : lsr a : lsr a : lsr a : clc : adc #HI(MINIBUF) : sta src+1
    lda mline : asl a : ina : sta mh         \ h = 2l + 1
    ldx #0
.bl txa : asl a : jsr sample                 \ left pixel p = 2b
    tay : lda lefttab,y : sta tmp3
    txa : asl a : ina : jsr sample           \ right pixel p = 2b + 1
    tay : lda righttab,y : ora tmp3
    phx : ply : sta (src),y
    inx : cpx #16 : bne bl
    lda mline : ina : and #31 : sta mline
    bne nx
    lda #1 : sta mneed : sta mneed+1
.nx dec k : bne ln
    rts

\ sample: A = p -> A = colour of minimap pixel (p, mline). Keeps X.
.sample
    asl a : sta tmp2                         \ 2p
    clc : adc mh : sec : sbc #31 : cmp #MAPW-1 : bcs out : sta px
    lda mh : clc : adc #31 : sec : sbc tmp2 : cmp #MAPW-1 : bcs out : sta py
    jsr map_addr
    lda (mptr) : cmp sea : beq wet : bcc wet
    cmp #4 : bcs high
    lda #2 : rts                             \ low land: green
.high lda #3 : rts                           \ high land: yellow
.wet lda #4 : rts                            \ sea: blue
.out lda #0 : rts
}

\ mini_blit: copy the minimap into the buffer being drawn, then dot in
\ the settlements and an outline of the view
.mini_blit
{
    ldx ebuf : lda mneed,x : bne go
    rts
.go stz mneed,x
    lda #LO(MINIBUF) : sta src : lda #HI(MINIBUF) : sta src+1
    lda #MINI_LINE : sta line
    lda #32 : sta cnt
.l  ldy line
    lda line_lo,y : clc : adc #LO(MINI_COL * 8) : sta scr
    lda line_hi,y : adc #HI(MINI_COL * 8) : sta scr+1
    FOR b, 0, 15
      ldy #b : lda (src),y : ldy #b * 8 : sta (scr),y
    NEXT
    lda src : clc : adc #16 : sta src : bcc nc : inc src+1
.nc inc line
    dec cnt : beq bld : jmp l
.bld
    \ settlements: white for ours, red for the rival's
    stz bi
.bb ldy bi : cpy nb : bcs view
    lda bx,y : sta px : lda by,y : sta py
    jsr map_addr
    lda (cptr) : and #&40 : beq b0 : lda #1 : bra bc
.b0 lda #7
.bc jsr mini_dot
    inc bi : bra bb
.view
    \ the view: dots along its four edges, in magenta
    stz tmp3
.vl lda viewx : clc : adc tmp3 : sta px : lda viewy : sta py
    lda #5 : jsr mini_dot
    lda viewy : clc : adc #VIEW : sta py
    lda #5 : jsr mini_dot
    lda viewy : clc : adc tmp3 : sta py : lda viewx : sta px
    lda #5 : jsr mini_dot
    lda viewx : clc : adc #VIEW : sta px
    lda #5 : jsr mini_dot
    lda tmp3 : clc : adc #2 : sta tmp3 : cmp #VIEW+1 : bcc vl
    rts
}

\ mini_dot: plot colour A at the minimap pixel for map cell (px, py)
.mini_dot
{
    sta mcolor
    lda px : sec : sbc py : clc : adc #62 : lsr a : lsr a : sta mpx
    lda px : clc : adc py : lsr a : lsr a : cmp #32 : bcs off
    clc : adc #MINI_LINE : tay
    lda line_lo,y : clc : adc #LO(MINI_COL * 8) : sta scr
    lda line_hi,y : adc #HI(MINI_COL * 8) : sta scr+1
    lda mpx : cmp #32 : bcs off
    lsr a : php                              \ carry: the right pixel
    asl a : asl a : asl a : tay
    ldx mcolor
    plp : bcs right
    lda (scr),y : and #&55 : ora lefttab,x : sta (scr),y
.off rts
.right
    lda (scr),y : and #&AA : ora righttab,x : sta (scr),y
    rts
}

\ MODE 2 byte bits for logical colour c as the left / right pixel
.lefttab  FOR c, 0, 15 : EQUB ((c AND 8) * 16) OR ((c AND 4) * 8) OR ((c AND 2) * 4) OR ((c AND 1) * 2) : NEXT
.righttab FOR c, 0, 15 : EQUB ((c AND 8) * 8) OR ((c AND 4) * 4) OR ((c AND 2) * 2) OR (c AND 1) : NEXT

\ hud_number: numlo/numhi as four digits starting at byte column X
.hud_number
{
    stx hcol
    ldy #0
.pl ldx #0
.sl lda numlo : sec : sbc p10lo,y : sta tmp
    lda numhi : sbc p10hi,y : bcc dn
    sta numhi : lda tmp : sta numlo
    inx : bra sl
.dn txa : sta dig,y
    iny : cpy #3 : bne pl
    lda numlo : sta dig+3
    stz n
.dl ldy n : lda dig,y
    ldx hcol : jsr hud_char
    inc hcol : inc hcol
    inc n : lda n : cmp #4 : bne dl
    rts
.p10lo EQUB LO(1000), LO(100), LO(10)
.p10hi EQUB HI(1000), HI(100), HI(10)
}
\ hud_char: font glyph A at byte column X
.hud_char
{
    tay
    lda font_lo,y : pha
    lda font_hi,y : tay
    pla
    \ fall through
}
\ hud_glyph: 2-byte x 7-line glyph at A/Y, byte column X, on the HUD line
.hud_glyph
    pha : lda #HUD_LINE : sta line : pla
\ glyph_at: the same at screen line line
.glyph_at
{
    sta src : sty src+1
    lda col8_lo,x : sta coff
    lda col8_hi,x : sta coff+1
    lda #2 : sta sw
    lda #7 : sta sh
    jmp plot_sprite
}

\ ------------------------------------------------------------------
\ plot_tile: 8-byte x 20-line tile at (coff, line); line is a multiple of 4.
\ tbase = tile in screen layout (64-byte character rows), spn = 40 run
\ bytes, one per 4-line quarter per byte column (see mkgfx.py RUNS).
\ Per quarter, scr points at the screen line where the quarter starts and
\ src at the tile's matching line, so Y = column*8 + line serves both and
\ each column run is a straight lda/sta/iny chain. No masking: edge
\ bytes are widened to whole bytes by the generator.
COL_SIZE = 36                       \ bytes of code per COLUMN
COL_CHAIN = 16                      \ offset of the chain within it

MACRO COLUMN c
    ldy #c : lda (spn),y : beq skip
    tax : lda run_j0,x : ora #c*8 : tay
    jmp (run_ent + c*22,x)
    lda (src),y : sta (scr),y : iny
    lda (src),y : sta (scr),y : iny
    lda (src),y : sta (scr),y : iny
    lda (src),y : sta (scr),y : iny
.skip
ENDMACRO

.plot_tile
    lda line : lsr a : lsr a : sta hs
    stz q
.pt_qloop
    lda hs : lsr a : tax
    lda hs : and #1 : beq pt_h0 : lda #4
.pt_h0 clc : adc coff : sta scr
    lda coff+1 : adc #0 : sta scr+1
    lda scr : clc : adc row_lo,x : sta scr
    lda scr+1 : adc row_hi,x : sta scr+1
    ldx q
    lda tbase : clc : adc pt_qoff,x : sta src
    lda tbase+1 : adc #0 : sta src+1
.plot_tile_cols
    COLUMN 0
    COLUMN 1
    COLUMN 2
    COLUMN 3
    COLUMN 4
    COLUMN 5
    COLUMN 6
    COLUMN 7
.plot_tile_cols_end
    lda spn : clc : adc #8 : sta spn
    bcc pt_nc : inc spn+1
.pt_nc inc hs : inc q
    lda q : cmp #5 : beq pt_done : jmp pt_qloop
.pt_done
    rts
.pt_qoff EQUB 0, 4, 64, 68, 128
ASSERT plot_tile_cols_end - plot_tile_cols = 8 * COL_SIZE

\ run k (x = 2k): first line and entry into the 4-long chain
.run_j0
    EQUB 0, 0,  0, 0,  0, 0,  0, 0,  0, 0,  1, 0,  1, 0,  1, 0,  2, 0,  2, 0,  3, 0
.run_ent
FOR c, 0, 7
    base = plot_tile_cols + c * COL_SIZE + COL_CHAIN
    EQUW 0
    EQUW base + 15, base + 10, base + 5, base     \ j0=0, n=1..4
    EQUW base + 15, base + 10, base + 5           \ j0=1, n=1..3
    EQUW base + 15, base + 10                     \ j0=2, n=1..2
    EQUW base + 15                                \ j0=3, n=1
NEXT

\ plot_sprite: masked sprite sw bytes x sh lines at (coff, line) from src.
\ Lines outside the screen are skipped.
.plot_sprite
{
    jsr record
    stz sidx
.lp
    ldy line : cpy #SCR_LINES : bcs offscr
    lda line_lo,y : clc : adc coff : sta scr
    lda line_hi,y : adc coff+1 : sta scr+1
    lda sw : sta cnt
    stz k
.bl
    ldy sidx : lda (src),y : beq skip
    sta tmp : tax
    ldy k : lda (scr),y : and masktab,x : ora tmp : sta (scr),y
.skip
    inc sidx
    lda k : clc : adc #8 : sta k
    dec cnt : bne bl
.nextl
    inc line
    dec sh : bne lp
    rts
.offscr
    lda sidx : clc : adc sw : sta sidx
    bra nextl
}

\ ------------------------------------------------------------------
\ tables
ALIGN &100
.masktab                \ keep screen pixels where the sprite pixel is 0
FOR i, 0, 255
    EQUB ((i AND &AA) = 0 AND &AA) OR ((i AND &55) = 0 AND &55)
NEXT
.line_lo
FOR y, 0, SCR_LINES - 1
    EQUB LO(SCREEN + (y DIV 8) * 640 + (y MOD 8))
NEXT
.line_hi
FOR y, 0, SCR_LINES - 1
    EQUB HI(SCREEN + (y DIV 8) * 640 + (y MOD 8))
NEXT
.col8_lo
FOR x, 0, 79 : EQUB LO(x * 8) : NEXT
.col8_hi
FOR x, 0, 79 : EQUB HI(x * 8) : NEXT
.tile_lo
FOR t, 0, 16 : EQUB LO(tiles + t * 192) : NEXT
.tile_hi
FOR t, 0, 16 : EQUB HI(tiles + t * 192) : NEXT
.run_lo
FOR t, 0, 16 : EQUB LO(runs + t * 40) : NEXT
.run_hi
FOR t, 0, 16 : EQUB HI(runs + t * 40) : NEXT
.row_lo
FOR r, 0, SCR_ROWS - 1 : EQUB LO(SCREEN + r * 640) : NEXT
.row_hi
FOR r, 0, SCR_ROWS - 1 : EQUB HI(SCREEN + r * 640) : NEXT

.tiles          INCBIN "build/tiles.bin"
.runs           INCBIN "build/runs.bin"
.gfx_cursor     INCBIN "build/cursor.bin"
.gfx_walker_p   INCBIN "build/walker_p.bin"
.gfx_walker_r   INCBIN "build/walker_r.bin"
.gfx_gorilla_p  INCBIN "build/gorilla_p.bin"
.gfx_gorilla_r  INCBIN "build/gorilla_r.bin"
.gfx_hut_p      INCBIN "build/hut_p.bin"
.gfx_hut_r      INCBIN "build/hut_r.bin"
.gfx_house_p    INCBIN "build/house_p.bin"
.gfx_house_r    INCBIN "build/house_r.bin"
.gfx_hall_p     INCBIN "build/hall_p.bin"
.gfx_hall_r     INCBIN "build/hall_r.bin"
.gfx_font       INCBIN "build/font.bin"
.gfx_tree_p     INCBIN "build/tree_p.bin"
.gfx_tree_r     INCBIN "build/tree_r.bin"
.gfx_powers     INCBIN "build/powers.bin"
.gfx_powers_dim INCBIN "build/powers_dim.bin"
.gfx_peels      INCBIN "build/peels.bin"
.gfx_icon_nana  INCBIN "build/icon_nana.bin"
.gfx_icon_pop_p INCBIN "build/icon_pop_p.bin"
.gfx_icon_pop_r INCBIN "build/icon_pop_r.bin"
.font_lo FOR i, 0, 23 : EQUB LO(gfx_font + i * 14) : NEXT
.font_hi FOR i, 0, 23 : EQUB HI(gfx_font + i * 14) : NEXT

INCLUDE "build/font.inc"
.msg_win  EQUS "VICTORY  SPACE" : EQUB &FF
.msg_lose EQUS "DEFEAT  SPACE" : EQUB &FF
.msg_lo EQUB LO(msg_win), LO(msg_lose)
.msg_hi EQUB HI(msg_win), HI(msg_lose)
INCLUDE "build/font_reset.inc"           \ plain ASCII again

.code_end
ASSERT code_end <= MINIBUF
SAVE "CODE", code_start, code_end, game_start
PRINT "Sideways code+data: ", ~code_start, "-", ~code_end, " (", &C000 - code_end, " bytes free)"

\ ==================================================================
\ Loader, in main RAM: load CODE, copy it to sideways RAM, set the
\ screen mode, start the game
\ ==================================================================
LOADBUF = &3000
CODE_PAGES = (code_end - code_start + 255) DIV 256
ASSERT LOADBUF + CODE_PAGES * 256 <= &7C00     \ below the MODE 7 screen

ORG &2E00
GUARD &3000
.loader
{
    ldx #LO(loadcmd) : ldy #HI(loadcmd) : jsr OSCLI
    sei
    lda #SWBANK : sta ROMSEL_COPY : sta ROMSEL
    lda #LO(LOADBUF) : sta src : lda #HI(LOADBUF) : sta src+1
    lda #LO(code_start) : sta scr : lda #HI(code_start) : sta scr+1
    ldx #CODE_PAGES : ldy #0
.cp lda (src),y : sta (scr),y : iny : bne cp
    inc src+1 : inc scr+1 : dex : bne cp
    cli
    \ MODE 2, cursor off, steady colours 8-15 (8 = opaque black)
    ldx #0
.vdu
    lda vdu_init,x : jsr OSWRCH
    inx : cpx #vdu_init_end - vdu_init : bne vdu
    jmp game_start
.loadcmd EQUS "LOAD CODE ", STR$~(LOADBUF), 13
.vdu_init
    EQUB 22, 2
    EQUB 23, 1, 0, 0, 0, 0, 0, 0, 0, 0
    FOR c, 8, 15
      EQUB 19, c, c - 8, 0, 0, 0
    NEXT
.vdu_init_end
}
.loader_end
SAVE "NOTUL", loader, loader_end, loader
