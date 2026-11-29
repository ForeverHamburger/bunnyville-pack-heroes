import os
from PIL import Image

OUT = "/home/antigravity/PixelPackGodot/assets/sprites"

def hc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

INK = hc("#2b1812")
WHT = hc("#fffef7")

def new_c():
    return Image.new("RGBA", (32, 32), (0, 0, 0, 0))

def pset(px, x, y, c):
    if 0 <= x < 32 and 0 <= y < 32:
        px[x, y] = c

def rect(px, x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            pset(px, x, y, c)

def ellipse_fill(px, cx, cy, rx, ry, c):
    for y in range(int(cy - ry - 1), int(cy + ry + 2)):
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                pset(px, x, y, c)

def add_outline(im, outline_col=INK):
    """Add crisp 1px 4-neighbor pixel outline around non-transparent pixels."""
    src = im.copy()
    sp = src.load()
    dp = im.load()
    for y in range(32):
        for x in range(32):
            if sp[x, y][3] > 0:
                continue
            for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                nx, ny = x + dx, y + dy
                if 0 <= nx < 32 and 0 <= ny < 32 and sp[nx, ny][3] > 0:
                    dp[x, y] = outline_col
                    break

def draw_hero_frame(hero_idx, row):
    """
    Draw one crisp 32x32 Soul Knight Prequel pixel hero frame!
    hero_idx: 0=bunny_knight, 1=owl_mage, 2=fox_ranger, 3=red_panda, 4=cat_rogue, 5=lamb_oracle
    row: 0=idle, 1=blink/breath, 2=runA/hop, 3=runB/land, 4=windup, 5=strike+smear
    """
    im = new_c()
    px = im.load()

    # Pose kinematics (all integer 32x32 pixel offsets!)
    dx = 0
    dy = 0
    foot_l_dy = 0
    foot_r_dy = 0
    blink = (row == 1)
    windup = (row == 4)
    strike = (row == 5)
    cape_wave = 0

    if row == 1:
        dy = 1
        cape_wave = 1
    elif row == 2:
        dy = -2
        foot_l_dy = -1
        foot_r_dy = 0
        cape_wave = -1
    elif row == 3:
        dy = 0
        foot_l_dy = 0
        foot_r_dy = -1
        cape_wave = 1
    elif row == 4:
        dx = -2
        dy = 0
        cape_wave = 1
    elif row == 5:
        dx = 2
        dy = -1
        foot_l_dy = 0
        foot_r_dy = -1
        cape_wave = -2

    cx = 15 + dx
    by = 20 + dy  # body center y
    hy = 13 + dy  # head center y
    fy_l = by + 6 + foot_l_dy
    fy_r = by + 6 + foot_r_dy

    # =========================================================================
    # 0: BUNNY KNIGHT (白兔骑士)
    # =========================================================================
    if hero_idx == 0:
        fur_hi, fur_mid, fur_lo = hc("#ffffff"), hc("#f5ece4"), hc("#d1c2ba")
        ear_pk = hc("#ffa3b8")
        sc_hi, sc_mid, sc_lo = hc("#ff5c6c"), hc("#d92b45"), hc("#941932")
        sw_hi, sw_mid, sw_lo = hc("#ebfcff"), hc("#5cc8ff"), hc("#2675bd")
        sh_hi, sh_mid, sh_lo = hc("#d99a5b"), hc("#9e5e2e"), hc("#693a1a")
        gd_hi, gd_lo = hc("#ffe570"), hc("#c97e14")

        # Billowing crimson knight scarf tail (behind body)
        rect(px, cx - 9, by - 1 + cape_wave, cx - 5, by + 1 + cape_wave, sc_mid)
        rect(px, cx - 10, by + cape_wave, cx - 8, by + 2 + cape_wave, sc_lo)
        pset(px, cx - 8, by - 1 + cape_wave, sc_hi)

        # Tall perky bunny ears!
        ear_drop = 1 if blink else 0
        # Left ear
        rect(px, cx - 4, hy - 11 + ear_drop, cx - 2, hy - 5, fur_mid)
        pset(px, cx - 4, hy - 11 + ear_drop, fur_hi)
        rect(px, cx - 3, hy - 10 + ear_drop, cx - 3, hy - 6, ear_pk)
        # Right ear
        rect(px, cx + 2, hy - 11 + ear_drop, cx + 4, hy - 5, fur_mid)
        pset(px, cx + 2, hy - 11 + ear_drop, fur_hi)
        rect(px, cx + 3, hy - 10 + ear_drop, cx + 3, hy - 6, ear_pk)

        # Feet
        rect(px, cx - 4, fy_l, cx - 2, fy_l + 1, fur_lo)
        rect(px, cx + 2, fy_r, cx + 4, fy_r + 1, fur_lo)

        # Armored cute knight tunic body
        ellipse_fill(px, cx, by + 2, 5.2, 4.5, fur_mid)
        rect(px, cx - 4, by + 4, cx + 4, by + 5, fur_lo)
        rect(px, cx - 4, by - 2, cx + 4, by + 0, sc_mid)
        rect(px, cx - 3, by - 2, cx + 2, by - 2, sc_hi)
        rect(px, cx - 4, by + 0, cx + 4, by + 0, sc_lo)
        # Gold scarf clasp
        pset(px, cx, by - 1, gd_hi)

        # Head
        ellipse_fill(px, cx, hy, 5.6, 4.8, fur_mid)
        ellipse_fill(px, cx - 1, hy - 2, 4.0, 2.4, fur_hi)
        rect(px, cx - 4, hy + 3, cx + 4, hy + 4, fur_lo)

        # Face (expressive Soul Knight Prequel eyes + cheeks)
        if blink:
            rect(px, cx - 3, hy, cx - 2, hy, INK)
            rect(px, cx + 2, hy, cx + 3, hy, INK)
        else:
            rect(px, cx - 3, hy - 1, cx - 2, hy + 1, INK)
            pset(px, cx - 3, hy - 1, WHT)
            rect(px, cx + 2, hy - 1, cx + 3, hy + 1, INK)
            pset(px, cx + 2, hy - 1, WHT)
        pset(px, cx - 4, hy + 1, ear_pk)
        pset(px, cx + 4, hy + 1, ear_pk)
        pset(px, cx, hy + 1, hc("#ff8da6"))

        # Oak & Gold Round Buckler Shield (left/front-left)
        sx = cx - 6 if not strike else cx - 7
        sy = by + 2
        ellipse_fill(px, sx, sy, 3.3, 3.6, sh_mid)
        rect(px, sx - 2, sy - 2, sx, sy, sh_hi)
        rect(px, sx + 1, sy + 1, sx + 2, sy + 2, sh_lo)
        pset(px, sx, sy, gd_hi)
        pset(px, sx, sy + 1, gd_lo)

        # Gleaming Sky-Steel Broadsword (right hand, dramatic windup/strike!)
        if windup:
            # Pulled high behind head!
            for k in range(8):
                pset(px, cx + 3 + k // 2, hy - 4 - k, sw_mid)
                pset(px, cx + 2 + k // 2, hy - 4 - k, sw_hi)
            rect(px, cx + 2, hy - 3, cx + 5, hy - 3, gd_hi)
        elif strike:
            # Thrusting wide forward-right!
            for k in range(10):
                pset(px, cx + 4 + k, by - 1, sw_hi)
                pset(px, cx + 4 + k, by, sw_mid)
                pset(px, cx + 4 + k, by + 1, sw_lo)
            rect(px, cx + 4, by - 2, cx + 4, by + 2, gd_hi)
        else:
            # Heroic diagonal carry
            for k in range(8):
                pset(px, cx + 5 + k // 2, by + 1 - k, sw_mid)
                pset(px, cx + 4 + k // 2, by + 1 - k, sw_hi)
            rect(px, cx + 4, by + 1, cx + 7, by + 1, gd_hi)
            pset(px, cx + 5, by + 2, gd_lo)

    # =========================================================================
    # 1: OWL MAGE (猫头鹰法师)
    # =========================================================================
    elif hero_idx == 1:
        f_hi, f_mid, f_lo = hc("#fff7e0"), hc("#edd2a6"), hc("#bf986b")
        c_hi, c_mid, c_lo = hc("#6cc9ff"), hc("#2e8be6"), hc("#1b549e")
        gd_hi, gd_lo = hc("#ffe570"), hc("#c97e14")
        mg_hi, mg_mid = hc("#e6fffb"), hc("#38e8c5")
        st_col = hc("#8c522d")

        # Feet
        rect(px, cx - 3, fy_l, cx - 1, fy_l + 1, gd_lo)
        rect(px, cx + 1, fy_r, cx + 3, fy_r + 1, gd_lo)

        # Flowing Azure Wizard Cloak
        ellipse_fill(px, cx, by + 2, 6.2, 5.2, c_mid)
        rect(px, cx - 5, by - 1, cx - 2, by + 2, c_hi)
        rect(px, cx - 5, by + 4, cx + 5, by + 6, c_lo)
        # Gold trim on robe
        rect(px, cx - 4, by + 5, cx + 4, by + 5, gd_hi)

        # Cute Owl Face
        ellipse_fill(px, cx, hy + 1, 5.2, 4.4, f_mid)
        ellipse_fill(px, cx, hy, 4.2, 3.0, f_hi)
        # Pointed Wizard Hat with Gold Star Band!
        for k in range(7):
            hw = max(1, 6 - k)
            rect(px, cx - hw + (1 if k > 4 else 0), hy - 3 - k, cx + hw, hy - 3 - k, c_mid if k < 5 else c_hi)
        rect(px, cx - 6, hy - 3, cx + 6, hy - 2, c_lo)
        rect(px, cx - 4, hy - 4, cx + 4, hy - 4, gd_hi)
        pset(px, cx, hy - 4, WHT)

        # Expressive Owl Eyes + Golden Beak
        if blink:
            rect(px, cx - 3, hy + 1, cx - 2, hy + 1, INK)
            rect(px, cx + 2, hy + 1, cx + 3, hy + 1, INK)
        else:
            rect(px, cx - 3, hy, cx - 2, hy + 2, INK)
            pset(px, cx - 3, hy, WHT)
            rect(px, cx + 2, hy, cx + 3, hy + 2, INK)
            pset(px, cx + 2, hy, WHT)
        # Beak
        rect(px, cx, hy + 1, cx + 1, hy + 2, gd_hi)
        pset(px, cx, hy + 2, gd_lo)

        # Mint-Bolt Crystal Staff (right hand)
        sx = cx + 7 if not strike else cx + 9
        sy = by - 5 if not windup else by - 8
        rect(px, sx, sy + 2, sx + 1, by + 6, st_col)
        # Glowing lightning gem
        rect(px, sx - 1, sy - 2, sx + 2, sy + 1, mg_mid)
        rect(px, sx, sy - 1, sx + 1, sy, mg_hi)
        pset(px, sx, sy - 3, WHT)

    # =========================================================================
    # 2: FOX RANGER (狐狸游侠)
    # =========================================================================
    elif hero_idx == 2:
        fx_hi, fx_mid, fx_lo = hc("#ff9a42"), hc("#e86724"), hc("#a33c14")
        crm = hc("#fff5e0")
        hd_hi, hd_mid, hd_lo = hc("#6ec95b"), hc("#3c9440"), hc("#23632e")
        bw_hi, bw_mid, bw_lo = hc("#e6fcff"), hc("#48c9ff"), hc("#1e74b5")

        # Fluffy Bushy Fox Tail wagging behind!
        ty = by + 2 + cape_wave
        ellipse_fill(px, cx - 7, ty, 3.6, 2.6, fx_mid)
        rect(px, cx - 10, ty - 1, cx - 8, ty + 1, crm)
        pset(px, cx - 9, ty - 1, WHT)

        # Feet
        rect(px, cx - 3, fy_l, cx - 1, fy_l + 1, fx_lo)
        rect(px, cx + 1, fy_r, cx + 3, fy_r + 1, fx_lo)

        # Ranger Forest Cloak Body
        ellipse_fill(px, cx, by + 2, 5.2, 4.5, hd_mid)
        rect(px, cx - 4, by - 1, cx - 1, by + 2, hd_hi)
        rect(px, cx - 4, by + 4, cx + 4, by + 5, hd_lo)
        rect(px, cx - 1, by, cx + 1, by + 4, fx_mid)

        # Hooded Fox Head + Crisp Pointed Triangular Fox Ears!
        ellipse_fill(px, cx, hy, 5.8, 5.0, hd_mid)
        ellipse_fill(px, cx - 1, hy - 2, 4.2, 2.5, hd_hi)
        # Left pointed fox ear
        pset(px, cx - 5, hy - 8, fx_lo)
        rect(px, cx - 5, hy - 7, cx - 4, hy - 6, fx_mid)
        rect(px, cx - 5, hy - 5, cx - 3, hy - 4, fx_mid)
        pset(px, cx - 4, hy - 5, crm)
        # Right pointed fox ear
        pset(px, cx + 5, hy - 8, fx_lo)
        rect(px, cx + 4, hy - 7, cx + 5, hy - 6, fx_mid)
        rect(px, cx + 3, hy - 5, cx + 5, hy - 4, fx_mid)
        pset(px, cx + 4, hy - 5, crm)
        # Fox face inside hood
        ellipse_fill(px, cx, hy + 1, 4.2, 3.3, fx_mid)
        rect(px, cx - 3, hy + 2, cx + 3, hy + 4, crm)
        pset(px, cx - 1, hy - 1, fx_hi)
        if blink:
            rect(px, cx - 3, hy + 1, cx - 2, hy + 1, INK)
            rect(px, cx + 2, hy + 1, cx + 3, hy + 1, INK)
        else:
            rect(px, cx - 3, hy, cx - 2, hy + 1, INK)
            pset(px, cx - 3, hy, WHT)
            rect(px, cx + 2, hy, cx + 3, hy + 1, INK)
            pset(px, cx + 2, hy, WHT)
        pset(px, cx, hy + 2, INK)

        # Frost-Crystal Recurve Bow!
        bx = cx + 6 if not strike else cx + 8
        for k in range(-4, 5):
            curve = 2 if abs(k) < 3 else (1 if abs(k) == 3 else 0)
            pset(px, bx + curve, by + k, bw_mid)
            pset(px, bx + curve - 1, by + k, bw_hi if k < 0 else bw_lo)
        # Bowstring + glowing ice arrow!
        for k in range(-3, 4):
            pset(px, bx - 1, by + k, hc("#c9efff"))
        if windup or strike:
            ax = bx + (2 if strike else -2)
            rect(px, ax, by, ax + 5, by, bw_hi)
            pset(px, ax + 6, by, WHT)

    # =========================================================================
    # 3: RED PANDA ALCHEMIST (小熊猫炼金)
    # =========================================================================
    elif hero_idx == 3:
        rp_hi, rp_mid, rp_lo = hc("#f5813d"), hc("#cc4f1f"), hc("#7a2710")
        dk = hc("#4d2518")
        crm = hc("#fff3db")
        cl_hi, cl_mid, cl_lo = hc("#f5b971"), hc("#cc8343"), hc("#8c4f23")
        fl_hi, fl_mid, fl_lo = hc("#fffab0"), hc("#ffae24"), hc("#e64b24")

        # Striped Bushy Red Panda Tail!
        ty = by + 2 + cape_wave
        for k in range(6):
            tc = rp_mid if (k % 2 == 0) else dk
            rect(px, cx - 6 - k, ty - 1, cx - 6 - k, ty + 2, tc)

        # Dark paws/feet
        rect(px, cx - 4, fy_l, cx - 2, fy_l + 1, dk)
        rect(px, cx + 2, fy_r, cx + 4, fy_r + 1, dk)

        # Alchemist Mantle Body
        ellipse_fill(px, cx, by + 2, 5.5, 4.5, dk)
        rect(px, cx - 5, by - 2, cx + 5, by + 2, cl_mid)
        rect(px, cx - 4, by - 2, cx + 2, by - 1, cl_hi)
        rect(px, cx - 5, by + 2, cx + 5, by + 3, cl_lo)
        pset(px, cx, by, fl_mid)

        # Cute Red Panda Head + White-Rimmed Ears + Cheek Mask
        ellipse_fill(px, cx, hy, 5.6, 4.6, rp_mid)
        ellipse_fill(px, cx - 1, hy - 2, 3.8, 2.0, rp_hi)
        # White-edged ears
        rect(px, cx - 6, hy - 5, cx - 4, hy - 3, crm)
        pset(px, cx - 5, hy - 4, rp_lo)
        rect(px, cx + 4, hy - 5, cx + 6, hy - 3, crm)
        pset(px, cx + 5, hy - 4, rp_lo)
        # Cream brows + muzzle mask
        pset(px, cx - 3, hy - 2, crm); pset(px, cx + 3, hy - 2, crm)
        rect(px, cx - 4, hy + 1, cx + 4, hy + 3, crm)
        rect(px, cx - 2, hy + 3, cx + 2, hy + 4, dk)
        if blink:
            rect(px, cx - 3, hy, cx - 2, hy, INK)
            rect(px, cx + 2, hy, cx + 3, hy, INK)
        else:
            rect(px, cx - 3, hy - 1, cx - 2, hy + 1, INK)
            pset(px, cx - 3, hy - 1, WHT)
            rect(px, cx + 2, hy - 1, cx + 3, hy + 1, INK)
            pset(px, cx + 2, hy - 1, WHT)
        pset(px, cx, hy + 1, INK)

        # Bubbling Solar Fire Flask (right hand, lifted high on windup/strike!)
        fx_x = cx + 7 if not strike else cx + 9
        fx_y = by - 2 if not windup else by - 6
        ellipse_fill(px, fx_x, fx_y + 1, 2.8, 2.8, fl_lo)
        ellipse_fill(px, fx_x, fx_y, 2.0, 2.0, fl_mid)
        pset(px, fx_x - 1, fx_y - 1, fl_hi)
        rect(px, fx_x - 1, fx_y - 3, fx_x + 1, fx_y - 2, crm)
        pset(px, fx_x, fx_y - 4, fl_hi)

    # =========================================================================
    # 4: CAT ROGUE (香芋猫刺客)
    # =========================================================================
    elif hero_idx == 4:
        ct_hi, ct_mid, ct_lo = hc("#d4b8ff"), hc("#a67ee8"), hc("#6d46ab")
        sc_hi, sc_mid, sc_lo = hc("#8fffd8"), hc("#38cc9e"), hc("#1e8a6c")
        dg_hi, dg_mid, dg_lo = hc("#ffffff"), hc("#c4d8ff"), hc("#6d7db8")
        eye_y = hc("#ffe566")

        # Streaming Mint Ninja Scarf!
        for k in range(7):
            wy = by - 1 + (cape_wave if k > 2 else 0) + (1 if k > 4 else 0)
            pset(px, cx - 5 - k, wy, sc_mid)
            pset(px, cx - 5 - k, wy + 1, sc_lo)
        pset(px, cx - 6, by - 1, sc_hi)

        # Feet
        rect(px, cx - 4, fy_l, cx - 2, fy_l + 1, ct_lo)
        rect(px, cx + 2, fy_r, cx + 4, fy_r + 1, ct_lo)

        # Agile Assassin Body
        ellipse_fill(px, cx, by + 2, 4.8, 4.5, ct_mid)
        rect(px, cx - 4, by + 4, cx + 4, by + 5, ct_lo)
        rect(px, cx - 5, by - 2, cx + 5, by, sc_mid)
        rect(px, cx - 4, by - 2, cx + 3, by - 2, sc_hi)

        # Sleek Lavender Cat Head + Pointed Ears + Forehead Stripes
        ellipse_fill(px, cx, hy, 5.4, 4.5, ct_mid)
        ellipse_fill(px, cx - 1, hy - 2, 3.6, 2.0, ct_hi)
        # Cat ears
        rect(px, cx - 5, hy - 7, cx - 3, hy - 4, ct_mid)
        pset(px, cx - 4, hy - 5, hc("#ff9ec7"))
        rect(px, cx + 3, hy - 7, cx + 5, hy - 4, ct_mid)
        pset(px, cx + 4, hy - 5, hc("#ff9ec7"))
        # Tabby forehead stripes
        pset(px, cx, hy - 4, ct_lo); pset(px, cx - 2, hy - 3, ct_lo); pset(px, cx + 2, hy - 3, ct_lo)

        # Mischievous Cat Eyes + Cute ":3" smile
        if blink:
            rect(px, cx - 3, hy, cx - 2, hy, INK)
            rect(px, cx + 2, hy, cx + 3, hy, INK)
        else:
            rect(px, cx - 3, hy - 1, cx - 2, hy + 1, INK)
            pset(px, cx - 3, hy - 1, WHT); pset(px, cx - 2, hy + 1, eye_y)
            rect(px, cx + 2, hy - 1, cx + 3, hy + 1, INK)
            pset(px, cx + 2, hy - 1, WHT); pset(px, cx + 3, hy + 1, eye_y)
        pset(px, cx, hy + 1, hc("#ff8ab8"))

        # Twin Gleaming Silver Shadow Daggers!
        # Left reverse dagger
        rect(px, cx - 8, by + 2, cx - 5, by + 3, dg_mid)
        rect(px, cx - 8, by + 2, cx - 6, by + 2, dg_hi)
        # Right slashing dagger
        if strike:
            rect(px, cx + 5, by - 1, cx + 11, by, dg_hi)
            rect(px, cx + 5, by + 1, cx + 10, by + 1, dg_mid)
        else:
            for k in range(6):
                pset(px, cx + 5 + k, by + 2 - k // 2, dg_hi if k > 2 else dg_mid)
                pset(px, cx + 5 + k, by + 3 - k // 2, dg_lo)

    # =========================================================================
    # 5: LAMB ORACLE (花冠小羊 · 传说)
    # =========================================================================
    else:
        wl_hi, wl_mid, wl_lo = hc("#ffffff"), hc("#fff4dc"), hc("#d9c29e")
        sk_hi, sk_mid = hc("#ffe0c4"), hc("#e8b896")
        fl_pk, fl_gd, fl_lv = hc("#ff82b2"), hc("#ffe266"), hc("#78d669")
        st_hi, st_mid, st_lo = hc("#fffef0"), hc("#ffd447"), hc("#c97e14")

        # Hooves
        rect(px, cx - 3, fy_l, cx - 2, fy_l + 1, hc("#6b4632"))
        rect(px, cx + 2, fy_r, cx + 3, fy_r + 1, hc("#6b4632"))

        # Fluffy Cloud Wool Body
        ellipse_fill(px, cx, by + 2, 5.8, 5.0, wl_mid)
        ellipse_fill(px, cx - 2, by, 3.2, 2.8, wl_hi)
        rect(px, cx - 4, by + 5, cx + 4, by + 6, wl_lo)
        # Golden sacred ribbon
        rect(px, cx - 4, by - 1, cx + 4, by, st_mid)
        pset(px, cx, by, st_hi)

        # Drooping cute lamb ears
        rect(px, cx - 7, hy, cx - 5, hy + 2, sk_mid)
        rect(px, cx + 5, hy, cx + 7, hy + 2, sk_mid)

        # Face + Fluffy Wool Crown
        ellipse_fill(px, cx, hy + 1, 4.6, 3.8, sk_hi)
        ellipse_fill(px, cx, hy - 3, 5.4, 2.8, wl_hi)
        # Colorful Sakura & Gold Flower Wreath!
        for i_fl, fcol in enumerate([fl_pk, fl_gd, fl_lv, fl_pk, fl_gd, fl_pk]):
            rect(px, cx - 5 + i_fl * 2, hy - 4, cx - 4 + i_fl * 2, hy - 3, fcol)
            pset(px, cx - 5 + i_fl * 2, hy - 4, WHT if i_fl % 2 == 1 else fcol)

        # Gentle Oracle Eyes + Rosy Cheeks
        if blink:
            rect(px, cx - 3, hy + 1, cx - 2, hy + 1, INK)
            rect(px, cx + 2, hy + 1, cx + 3, hy + 1, INK)
        else:
            rect(px, cx - 3, hy, cx - 2, hy + 2, INK)
            pset(px, cx - 3, hy, WHT)
            rect(px, cx + 2, hy, cx + 3, hy + 2, INK)
            pset(px, cx + 2, hy, WHT)
        pset(px, cx - 4, hy + 2, fl_pk)
        pset(px, cx + 4, hy + 2, fl_pk)

        # Tall Golden Starlight Scepter!
        sx = cx + 7 if not strike else cx + 8
        sy = by - 6 if not windup else by - 9
        rect(px, sx, sy + 2, sx, by + 6, st_lo)
        pset(px, sx, sy + 3, st_mid)
        # Radiant 5x5 pixel star top!
        rect(px, sx - 1, sy - 1, sx + 1, sy + 1, st_mid)
        pset(px, sx, sy - 2, st_hi); pset(px, sx, sy + 2, st_mid)
        pset(px, sx - 2, sy, st_hi); pset(px, sx + 2, sy, st_mid)
        pset(px, sx, sy, WHT)

    # Apply crisp 1px warm-cocoa pixel outline around the whole character & weapon!
    add_outline(im, INK)

    # Add bright glowing pixel SMEAR ARC & ELEMENTAL GLINT (on top of outline so it shines like pixelfx!)
    smear_cols = [
        (hc("#ffffff"), hc("#5cc8ff")),  # 0: Sky blade arc
        (hc("#ffffff"), hc("#42f5cf")),  # 1: Mint bolt spark
        (hc("#ffffff"), hc("#66e0ff")),  # 2: Frost arrow flash
        (hc("#fff8b8"), hc("#ff8826")),  # 3: Solar flame burst
        (hc("#ffffff"), hc("#c48cff")),  # 4: Violet cross slash
        (hc("#ffffff"), hc("#ffd84d")),  # 5: Starlight halo
    ]
    sc_w, sc_c = smear_cols[hero_idx]
    if windup:
        # Crisp 1px charge star glint at weapon tip!
        gx, gy = min(29, cx + 6), max(2, hy - 5)
        pset(px, gx, gy, sc_w)
        pset(px, gx - 1, gy, sc_c); pset(px, gx + 1, gy, sc_c)
        pset(px, gx, gy - 1, sc_c); pset(px, gx, gy + 1, sc_c)
    elif strike:
        # Bold Soul Knight Prequel pixel smear arc right in front of weapon!
        for k in range(-5, 6):
            ax = min(30, cx + 11 - abs(k) // 2)
            ay = max(2, min(29, by - 1 + k))
            pset(px, ax, ay, sc_w if abs(k) < 3 else sc_c)
            pset(px, ax - 1, ay, sc_c)
        pset(px, min(31, cx + 12), by - 4, sc_w)
        pset(px, min(31, cx + 12), by + 3, sc_c)

    return im

# Build heroes_atlas.png (768x128 = 6 x 128x128, exact 4x Nearest of 32x32)
# and heroes_anim.png (768x768 = 6 cols x 6 rows x 128x128)
atlas = Image.new("RGBA", (768, 128), (0, 0, 0, 0))
anim = Image.new("RGBA", (768, 768), (0, 0, 0, 0))

for h_idx in range(6):
    for row in range(6):
        f32 = draw_hero_frame(h_idx, row)
        f128 = f32.resize((128, 128), Image.NEAREST)
        anim.paste(f128, (h_idx * 128, row * 128))
        if row == 0:
            atlas.paste(f128, (h_idx * 128, 0))

atlas.save(f"{OUT}/heroes_atlas.png")
anim.save(f"{OUT}/heroes_anim.png")
print("Generated ground-up 32x32 Soul Knight Prequel heroes_atlas.png & heroes_anim.png!")
