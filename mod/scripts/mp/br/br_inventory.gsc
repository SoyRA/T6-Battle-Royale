// =====================================================================
//  Battle Royale T6 - Inventory: weapons, ammo, attachments, perks, medkits
//  Module of scripts/mp/_br.gsc (not run on its own: _br.gsc includes it)
// =====================================================================
#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;
#include scripts\mp\_br;
#include scripts\mp\br\br_data;
#include scripts\mp\br\br_map;
#include scripts\mp\br\br_flow;
#include scripts\mp\br\br_damage;
#include scripts\mp\br\br_storm;
#include scripts\mp\br\br_loot;
#include scripts\mp\br\br_pickup;
#include scripts\mp\br\br_airdrop;
#include scripts\mp\br\br_hud;
#include scripts\mp\br\br_bots;
#include scripts\mp\br\br_lang;
#include scripts\mp\br\br_rules;
#include scripts\mp\br\br_debug;
#include scripts\mp\br\br_tests;

// =====================================================================
//  INVENTORY
// =====================================================================
br_weaponbase( weapon )
{
    toks = strtok( weapon, "+" );
    return toks[0];
}

br_weaponattachments( weapon )
{
    toks = strtok( weapon, "+" );
    list = [];
    for ( i = 1; i < toks.size; i++ )
        list[list.size] = toks[i];
    return list;
}

br_ammotypeof( weapon )
{
    base = br_weaponbase( weapon );
    if ( isdefined( level.br_weapons[base] ) )
        return level.br_weapons[base].ammotype;
    return "ar";
}

br_slotof( weapon )
{
    for ( i = 0; i < 2; i++ )
    {
        if ( isdefined( self.br_slots[i] ) && br_sameweapon( self.br_slots[i], weapon ) )
            return i;
    }
    return -1;
}

// Same base and same attachments, in any order. The engine keeps attachments in
// its own order (scar_mp+silencer+reflex is held as scar_mp+reflex+silencer), so
// comparing getcurrentweapon() with the slot's name is not enough: a pickup would
// replace slot 0 instead of the weapon in hand.
br_sameweapon( a, b )
{
    if ( a == b )
        return 1;
    if ( br_weaponbase( a ) != br_weaponbase( b ) )
        return 0;
    la = br_weaponattachments( a );
    lb = br_weaponattachments( b );
    if ( la.size != lb.size )
        return 0;
    foreach ( x in la )
    {
        if ( !isinarray( lb, x ) )
            return 0;
    }
    return 1;
}

// The name the engine uses for a weapon this player holds
br_heldname( weapon )
{
    foreach ( w in self getweaponslistprimaries() )
    {
        if ( br_sameweapon( w, weapon ) )
            return w;
    }
    return weapon;
}

br_weaponoptions( rarity )
{
    return self calcweaponoptions( level.br_camo[rarity], 0, 0, 0, 0 );
}

br_giveweapon( weapon, rarity, clip, stock )
{
    // A slot whose weapon is no longer held must not count as full, or the
    // player is stuck with one weapon that each pickup swaps out
    for ( i = 0; i < 2; i++ )
    {
        if ( isdefined( self.br_slots[i] ) && !self hasweapon( self.br_slots[i] ) )
        {
            br_log( "slotfix;" + self.name + ";slot=" + i + ";w=" + self.br_slots[i] );
            self.br_slots[i] = undefined;
        }
    }
    // The same weapon again (same name, so same attachments): giveweapon would
    // not add a second one and both slots would point to it. The one held is
    // dropped (with its rarity and ammo) and the new one takes its slot, so a
    // common copy never silently replaces a legendary.
    same = self br_slotof( weapon );
    if ( same >= 0 )
        self br_dropweapon( weapon );

    if ( !isdefined( self.br_slots[0] ) )
        slot = 0;
    else if ( !isdefined( self.br_slots[1] ) )
        slot = 1;
    else
    {
        slot = self br_slotof( self getcurrentweapon() );
        if ( slot < 0 )
            slot = 0;
        self br_dropweapon( self.br_slots[slot] );
    }

    ammotype = br_ammotypeof( weapon );
    self giveweapon( weapon, 0, self br_weaponoptions( rarity ) );
    weapon = self br_heldname( weapon );
    self setweaponammoclip( weapon, clip );
    self setweaponammostock( weapon, stock + self.br_pool[ammotype] );
    self.br_pool[ammotype] = 0;
    self.br_slots[slot] = weapon;
    self.br_rarity[weapon] = rarity;
    self switchtoweapon( weapon );
    self playlocalsound( "fly_equipment_pickup_plr" );
}

br_dropweapon( weapon )
{
    if ( !isdefined( weapon ) || !self hasweapon( weapon ) )
        return;
    weapon = self br_heldname( weapon );     // rarity is kept under the engine's name
    clip = self getweaponammoclip( weapon );
    stock = self getweaponammostock( weapon );
    rarity = 0;
    if ( isdefined( self.br_rarity[weapon] ) )
        rarity = self.br_rarity[weapon];
    self takeweapon( weapon );
    slot = self br_slotof( weapon );
    if ( slot >= 0 )
        self.br_slots[slot] = undefined;
    self.br_rarity[weapon] = undefined;
    item = br_spawnweaponitem( self.origin + ( 0, 0, 30 ), weapon, rarity, clip, stock );
    br_tossitem( item );
}

br_addammo( ammotype, amount )
{
    for ( i = 0; i < 2; i++ )
    {
        w = self.br_slots[i];
        if ( isdefined( w ) && br_ammotypeof( w ) == ammotype )
        {
            self setweaponammostock( w, self getweaponammostock( w ) + amount );
            return;
        }
    }
    self.br_pool[ammotype] = self.br_pool[ammotype] + amount;
}

br_attachmentallowed( base, att )
{
    if ( !isdefined( level.br_allowedatt[base] ) )
        return 1;
    // The table uses variants ("silencer_smg", "extclip_sig"); the weapon name uses the prefix
    foreach ( a in level.br_allowedatt[base] )
    {
        toks = strtok( a, "_" );
        if ( toks[0] == att )
            return 1;
    }
    return 0;
}

// Two attachments go together when each lists the other in attachmentTable
// (extclip/dualclip, silencer/extbarrel and two sights do not)
br_attcompatible( a, b )
{
    if ( !isdefined( level.br_attcompat[a] ) || !isdefined( level.br_attcompat[b] ) )
        return 1;
    return isinarray( level.br_attcompat[a], b ) && isinarray( level.br_attcompat[b], a );
}

br_attorder( a, b, c )
{
    o = [];
    o[0] = a;
    o[1] = b;
    if ( isdefined( c ) )
        o[2] = c;
    return o;
}

// Every order of base+att1+att2(+att3): the engine wants one of them
br_attnames( base, list )
{
    orders = [];
    if ( list.size == 1 )
        orders[0] = list;
    else if ( list.size == 2 )
    {
        orders[0] = br_attorder( list[0], list[1] );
        orders[1] = br_attorder( list[1], list[0] );
    }
    else
    {
        orders[0] = br_attorder( list[0], list[1], list[2] );
        orders[1] = br_attorder( list[0], list[2], list[1] );
        orders[2] = br_attorder( list[1], list[0], list[2] );
        orders[3] = br_attorder( list[1], list[2], list[0] );
        orders[4] = br_attorder( list[2], list[0], list[1] );
        orders[5] = br_attorder( list[2], list[1], list[0] );
    }
    names = [];
    foreach ( o in orders )
    {
        name = base;
        foreach ( a in o )
            name = name + "+" + a;
        names[names.size] = name;
    }
    return names;
}

br_giveattachment( att )
{
    current = self getcurrentweapon();
    // br_selftest (br_tests.gsc): the weapon to use, which may not be in hand yet
    if ( isdefined( self.br_forcecurrent ) )
        current = self.br_forcecurrent;
    slot = self br_slotof( current );
    if ( slot < 0 )
    {
        self br_notice( "att_needprimary" );
        return 0;
    }
    base = br_weaponbase( current );
    if ( !br_attachmentallowed( base, att ) )
    {
        self br_notice( "att_incompatible" );
        return 0;
    }
    old = br_weaponattachments( current );
    list = [];
    removed = [];
    foreach ( a in old )
    {
        if ( a == att )
        {
            self br_notice( "att_already" );
            return 0;
        }
        // An attachment that does not go with the new one is swapped for it
        // and left on the ground
        if ( br_attcompatible( a, att ) )
            list[list.size] = a;
        else
            removed[removed.size] = a;
    }
    tier = 1;
    if ( isdefined( level.br_weapons[base] ) )
        tier = level.br_weapons[base].tier;
    if ( list.size >= level.br_maxatt[tier] )
    {
        if ( tier == 0 )
            self br_notice( "att_max_pistol" );
        else
            self br_notice( "att_max" );
        return 0;
    }
    list[list.size] = att;

    rarity = self.br_rarity[current];
    clip = self getweaponammoclip( current );
    stock = self getweaponammostock( current );

    // Attachment order in the name can matter: try every order
    candidates = br_attnames( base, list );

    // The result would be the weapon already in the other slot (two copies of a
    // weapon, one with the silencer, and the silencer put on the other one):
    // the engine cannot hold the same weapon twice, so refuse it.
    foreach ( c in candidates )
    {
        if ( self hasweapon( c ) )
        {
            self br_notice( "att_dupweapon" );
            return 0;
        }
    }

    self takeweapon( current );
    newweapon = undefined;
    foreach ( c in candidates )
    {
        self giveweapon( c, 0, self br_weaponoptions( rarity ) );
        if ( self hasweapon( c ) )
        {
            newweapon = c;
            break;
        }
    }
    if ( !isdefined( newweapon ) )
    {
        // Incompatible: give the original weapon back
        self giveweapon( current, 0, self br_weaponoptions( rarity ) );
        self setweaponammoclip( current, clip );
        self setweaponammostock( current, stock );
        self switchtoweapon( current );
        self br_notice( "att_incompatible" );
        return 0;
    }
    newweapon = self br_heldname( newweapon );
    self setweaponammoclip( newweapon, clip );
    self setweaponammostock( newweapon, stock );
    self.br_slots[slot] = newweapon;
    self.br_rarity[current] = undefined;
    self.br_rarity[newweapon] = rarity;
    self switchtoweapon( newweapon );
    self playlocalsound( "fly_equipment_pickup_plr" );
    foreach ( r in removed )
    {
        if ( isdefined( level.br_attachments[r] ) )
            br_tossitem( br_spawnattachmentitem( self.origin + ( 0, 0, 30 ), r ) );
    }
    return 1;
}

br_addspecialties( key )
{
    foreach ( s in level.br_perks[key].specialties )
        self setperk( s );
    self.br_perksowned[key] = 1;
}

// Specialist: every perk of the mode at once
br_givespecialist()
{
    foreach ( key in level.br_perklist )
        self br_addspecialties( key );
    self playlocalsound( "mpl_flag_pickup_plr" );
    self iprintln( self br_pt( "specialist_gained" ) );
    br_log( "specialist;" + self.name );
}

br_hasallperks()
{
    return self.br_perksowned.size >= level.br_perklist.size;
}

br_giveperk( key )
{
    self br_addspecialties( key );
    self playlocalsound( "mpl_flag_pickup_plr" );
    self iprintln( self br_ptf( "perk_gained", self br_pt( level.br_perks[key].name ) ) );
}

br_givethrowable( weapon, count )
{
    lethal = self br_heldthrowable( self.br_lethal );
    tactical = self br_heldthrowable( self.br_tactical );
    lcount = 0;
    tcount = 0;
    if ( isdefined( lethal ) )
        lcount = self getweaponammoclip( lethal );
    if ( isdefined( tactical ) )
        tcount = self getweaponammoclip( tactical );

    // What does not fit stays on the ground. Returns how many were taken.
    cap = br_throwablecap( weapon );
    if ( isdefined( level.br_lethals[weapon] ) )
    {
        if ( isdefined( lethal ) && lethal == weapon && lcount >= cap )
            return 0;
        // A different lethal is dropped on the ground; the same one adds up
        if ( isdefined( lethal ) && lethal != weapon )
        {
            self br_dropthrowable( lethal );
            lcount = 0;
        }
        take = cap - lcount;
        if ( count < take )
            take = count;
        lethal = weapon;
        lcount = lcount + take;
    }
    else
    {
        if ( isdefined( tactical ) && tactical == weapon && tcount >= cap )
            return 0;
        if ( isdefined( tactical ) && tactical != weapon )
        {
            self br_dropthrowable( tactical );
            tcount = 0;
        }
        take = cap - tcount;
        if ( count < take )
            take = count;
        tactical = weapon;
        tcount = tcount + take;
    }
    self br_setoffhands( lethal, lcount, tactical, tcount );
    self playlocalsound( "fly_equipment_pickup_plr" );
    return take;
}

// How many of this throwable fit in the hand. The engine cuts what goes over the
// weapon's clip without a word: the smoke grenade holds 1, the others 2 or more.
br_throwablecap( weapon )
{
    return int( min( level.br_maxthrowables, weaponclipsize( weapon ) ) );
}

br_heldthrowable( weapon )
{
    if ( isdefined( weapon ) && self hasweapon( weapon ) )
        return weapon;
    return undefined;
}

// Lethal on the lethal key and tactical on the tactical key, whatever the
// pickup order. Setting the offhand classes is not enough: the engine can still
// swap the keys. So every pickup rebuilds both slots the way _class.gsc gives a
// loadout: lethal first (class, give, switchtooffhand), then the tactical
// (class, give). _class.gsc always gives a lethal, even when the class has none
// (a frag); without one the engine can put the tactical on the lethal key. So
// with no lethal an empty frag holds that slot.
br_setoffhands( lethal, lcount, tactical, tcount )
{
    foreach ( w, name in level.br_lethals )
    {
        if ( self hasweapon( w ) )
            self takeweapon( w );
    }
    foreach ( w, name in level.br_tacticals )
    {
        if ( self hasweapon( w ) )
            self takeweapon( w );
    }
    primary = lethal;
    if ( !isdefined( primary ) )
    {
        primary = "frag_grenade_mp";
        lcount = 0;
    }
    self setoffhandprimaryclass( primary );
    self giveweapon( primary );
    self setweaponammoclip( primary, lcount );
    self switchtooffhand( primary );
    if ( isdefined( tactical ) )
    {
        self setoffhandsecondaryclass( tactical );
        self giveweapon( tactical );
        self setweaponammoclip( tactical, tcount );
    }
    self.br_lethal = lethal;
    self.br_tactical = tactical;
    if ( level.br_debug )
    {
        tname = "none";
        if ( isdefined( tactical ) )
            tname = tactical;
        br_log( "offhands;" + self.name + ";lethal=" + primary + "x" + lcount + ";tactical=" + tname + "x" + tcount );
        if ( !isdefined( self.br_offhandwatch ) )
        {
            self.br_offhandwatch = 1;
            self thread br_offhandwatch();
        }
    }
}

// br_debug: logs which grenade each key pulls, to check the slots in game
br_offhandwatch()
{
    self endon( "disconnect" );
    for ( ;; )
    {
        self waittill( "grenade_pullback", weapon );
        key = "lethal";
        if ( self secondaryoffhandbuttonpressed() )
            key = "tactical";
        br_log( "throw;" + self.name + ";" + weapon + ";key=" + key );
    }
}

br_dropthrowable( weapon )
{
    n = self getweaponammoclip( weapon );
    self takeweapon( weapon );
    if ( n > 0 )
        br_tossitem( br_spawnthrowableitem( self.origin + ( 0, 0, 30 ), weapon, n ) );
}

// Medkit: [{+actionslot 4}] (key 5 by default on PC)
br_healloop()
{
    self endon( "disconnect" );
    self endon( "death" );
    for ( ;; )
    {
        wait 0.05;
        if ( self.br_state != "alive" || !self actionslotfourbuttonpressed() )
            continue;
        if ( self.br_sticks <= 0 )
            continue;
        if ( self.health >= level.br_maxhealth )
        {
            self br_notice( "health_full" );
            wait 0.5;
            continue;
        }
        self br_usemedkit();
    }
}

// Uses one medkit: 1.5 s with weapons down, then +40 health
br_usemedkit()
{
    if ( isdefined( self.br_healing ) || self.br_sticks <= 0 )
        return;
    self.br_healing = 1;
    // LUI: green border on the medkit slot and the +40 filling the health bar
    self br_sendheal( 1500, 40 );
    self disableweapons();
    wait 1.5;
    self enableweapons();
    self.br_healing = undefined;
    if ( !isalive( self ) )
        return;
    self br_sendheal( 0, 0 );
    self.br_sticks--;
    self.health = self.health + 40;
    if ( self.health > level.br_maxhealth )
        self.health = level.br_maxhealth;
    self playlocalsound( "mpl_flag_pickup_plr" );
}

br_dropeverything()
{
    origin = self.origin + ( 0, 0, 30 );
    for ( i = 0; i < 2; i++ )
    {
        w = self.br_slots[i];
        if ( !isdefined( w ) )
            continue;
        clip = 0;
        stock = 0;
        if ( self hasweapon( w ) )
        {
            clip = self getweaponammoclip( w );
            stock = self getweaponammostock( w );
        }
        rarity = 0;
        if ( isdefined( self.br_rarity[w] ) )
            rarity = self.br_rarity[w];
        br_tossitem( br_spawnweaponitem( origin, w, rarity, clip, stock ) );
    }
    foreach ( t, n in self.br_pool )
    {
        if ( n > 0 )
            br_tossitem( br_spawnammoitem( origin, t, n ) );
    }
    if ( self.br_armor > 0 )
        br_tossitem( br_spawnarmoritem( origin, self.br_armor ) );
    for ( i = 0; i < self.br_sticks; i++ )
        br_tossitem( br_spawnhealthitem( origin ) );
    // All of them go in one item, not in a pile of nine
    if ( self br_hasallperks() )
        br_tossitem( br_spawnspecialistitem( origin ) );
    else
    {
        foreach ( key, v in self.br_perksowned )
            br_tossitem( br_spawnperkitem( origin, key ) );
    }
    if ( isdefined( self.br_lethal ) && self hasweapon( self.br_lethal ) && self getweaponammoclip( self.br_lethal ) > 0 )
        br_tossitem( br_spawnthrowableitem( origin, self.br_lethal, self getweaponammoclip( self.br_lethal ) ) );
    if ( isdefined( self.br_tactical ) && self hasweapon( self.br_tactical ) && self getweaponammoclip( self.br_tactical ) > 0 )
        br_tossitem( br_spawnthrowableitem( origin, self.br_tactical, self getweaponammoclip( self.br_tactical ) ) );

    self.br_slots = [];
    self.br_armor = 0;
    self.br_sticks = 0;
    self.br_perksowned = [];
    self.br_pool["ar"] = 0;
    self.br_pool["smg"] = 0;
    self.br_pool["shotgun"] = 0;
    self.br_pool["sniper"] = 0;
}
