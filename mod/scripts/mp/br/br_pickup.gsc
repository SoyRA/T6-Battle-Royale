// =====================================================================
//  Battle Royale T6 - Loot: nearby item detection and pickup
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
#include scripts\mp\br\br_inventory;
#include scripts\mp\br\br_airdrop;
#include scripts\mp\br\br_hud;
#include scripts\mp\br\br_bots;
#include scripts\mp\br\br_lang;
#include scripts\mp\br\br_rules;
#include scripts\mp\br\br_debug;
#include scripts\mp\br\br_tests;

// =====================================================================
//  LOOT: detection and pickup
// =====================================================================
br_usablesloop()
{
    self endon( "disconnect" );
    self endon( "death" );
    usewas = 0;
    self.br_hintlow = 0;
    for ( ;; )
    {
        wait 0.1;
        if ( self.br_state != "alive" )
            continue;

        // With the inventory open the use key is its own (br_inventoryloop)
        item = undefined;
        if ( !self.br_invopen )
            item = self br_finditeminview();
        if ( isdefined( item ) )
        {
            low = self br_gamehintnear();
            if ( !isdefined( self.br_lookitem ) || self.br_lookitem != item || self.br_hintlow != low )
            {
                self.br_lookitem = item;
                self.br_hintlow = low;
                self br_sendhint( item );
            }
        }
        else if ( isdefined( self.br_lookitem ) )
        {
            self.br_lookitem = undefined;
            self br_sendhint( undefined );
        }

        usenow = self usebuttonpressed();
        if ( !usenow )
            self.br_invused = undefined;
        if ( usenow && !usewas && isdefined( item ) && !isdefined( self.br_invused ) )
        {
            self br_pickup( item );
            self.br_lookitem = undefined;
            self br_sendhint( undefined );
        }
        usewas = usenow;
    }
}

br_finditeminview()
{
    eye = self geteye();
    fwd = anglestoforward( self getplayerangles() );
    best = undefined;
    bestscore = -1;
    foreach ( item in level.br_items )
    {
        if ( !isdefined( item ) )
            continue;
        d = distance( self.origin, item.origin );
        if ( d > 110 )
            continue;
        dir = vectornormalize( item.origin - eye );
        dot = vectordot( fwd, dir );
        if ( dot < 0.8 && d > 45 )
            continue;
        if ( dot <= bestscore )
            continue;
        // Not through walls
        if ( !br_itemseen( eye, item ) )
            continue;
        bestscore = dot;
        best = item;
    }
    return best;
}

// Seen from eye, not through a wall. The crate is solid and a trace to it would
// hit the crate itself, so the trace ignores it.
br_itemseen( eye, item )
{
    if ( item.br_type == "crate" )
        return sighttracepassed( eye, item getcentroid(), 0, item );
    // The centroid of a small item lying upside down is under the floor
    target = item getcentroid();
    if ( target[2] < item.origin[2] )
        target = ( target[0], target[1], item.origin[2] );
    return sighttracepassed( eye, target + ( 0, 0, 4 ), 0, self );
}

// While a weapon is being raised, the current weapon (the one a full inventory
// swaps out) is not settled yet. With a free slot there is nothing to swap, so no
// need to wait for the raise animation.
br_swapnotready()
{
    return self isswitchingweapons() && isdefined( self.br_slots[0] ) && isdefined( self.br_slots[1] );
}

// Everybody picks items up here, bots included. No wait between the start and
// br_deleteitem(): two players pressing the key on the same frame would both
// get the item (br_racetest checks it).
br_pickup( item )
{
    switch ( item.br_type )
    {
        case "weapon":
            if ( self br_swapnotready() )
                return;
            self br_giveweapon( item.br_weapon, item.br_rarity, item.br_clip, item.br_stock );
            br_deleteitem( item );
            break;
        case "ammo":
            self br_addammo( item.br_ammotype, item.br_amount );
            self playlocalsound( "fly_equipment_pickup_plr" );
            self iprintln( "+" + item.br_amount + " " + self br_pt( level.br_ammonames[item.br_ammotype] ) );
            br_deleteitem( item );
            break;
        case "armor":
            if ( self.br_armor >= level.br_maxarmor )
            {
                self br_notice( "armor_max" );
                return;
            }
            self.br_armor = self.br_armor + item.br_amount;
            if ( self.br_armor > level.br_maxarmor )
                self.br_armor = level.br_maxarmor;
            self playlocalsound( "fly_equipment_pickup_plr" );
            br_deleteitem( item );
            break;
        case "health":
            if ( self.br_sticks >= level.br_maxsticks )
            {
                self br_notice( "medkits_max" );
                return;
            }
            self.br_sticks++;
            self playlocalsound( "fly_equipment_pickup_plr" );
            br_deleteitem( item );
            break;
        case "perk":
            if ( isdefined( self.br_perksowned[item.br_perk] ) )
            {
                self br_notice( "perk_owned" );
                return;
            }
            self br_giveperk( item.br_perk );
            br_deleteitem( item );
            break;
        case "specialist":
            if ( self br_hasallperks() )
            {
                self br_notice( "specialist_owned" );
                return;
            }
            self br_givespecialist();
            br_deleteitem( item );
            break;
        case "attachment":
            if ( self br_giveattachment( item.br_attachment ) )
                br_deleteitem( item );
            break;
        case "throwable":
            taken = self br_givethrowable( item.br_weapon, item.br_amount );
            if ( taken <= 0 )
            {
                self br_notice( "throw_max" );
                return;
            }
            if ( taken < item.br_amount )
                item.br_amount = item.br_amount - taken;
            else
                br_deleteitem( item );
            break;
        case "crate":
            self thread br_opencrate( item );
            break;
    }
}
