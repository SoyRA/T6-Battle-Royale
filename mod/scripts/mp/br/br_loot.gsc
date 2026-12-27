// =====================================================================
//  Battle Royale T6 - Loot: spawning items on the map
//  Module of scripts/mp/_br.gsc (not run on its own: _br.gsc includes it)
// =====================================================================
#include common_scripts\utility;
#include maps\mp\_utility;
#include scripts\mp\_br;
#include scripts\mp\br\br_data;
#include scripts\mp\br\br_map;
#include scripts\mp\br\br_flow;
#include scripts\mp\br\br_damage;
#include scripts\mp\br\br_storm;
#include scripts\mp\br\br_pickup;
#include scripts\mp\br\br_inventory;
#include scripts\mp\br\br_airdrop;
#include scripts\mp\br\br_hud;
#include scripts\mp\br\br_bots;
#include scripts\mp\br\br_lang;
#include scripts\mp\br\br_rules;
#include scripts\mp\br\br_debug;
#include scripts\mp\br\br_tests;

br_spawnallloot()
{
    wait 0.1;
    br_picklootpoints();
    points = array_randomize( level.br_lootpoints );
    count = level.br_lootcount;
    if ( count > points.size )
        count = points.size;
    for ( i = 0; i < count; i++ )
    {
        br_spawnrandomloot( points[i] );
        // 40% of the places have a second item
        if ( randomint( 100 ) < 40 )
            br_spawnrandomloot( points[i] );
        // Spread over several frames: every item needs many traces to find its spot
        if ( i % 5 == 0 )
            wait 0.05;
    }
    br_log( "loot spawned; items=" + level.br_items.size + "; points=" + level.br_lootpoints.size );
    level.br_lootready = 1;
    br_findfloors();
}

br_spawnrandomloot( point )
{
    pos = undefined;
    for ( t = 0; t < 4; t++ )
    {
        p = br_reachablepos( point + ( randomintrange( -150, 150 ), randomintrange( -150, 150 ), 0 ) );
        if ( !isdefined( p ) )
            continue;
        pos = p;
        if ( br_roomforitem( p ) )
            break;
    }
    if ( !isdefined( pos ) )
        pos = point;

    // Out of 100: weapon 32, ammo 12, armor 16, medkit 16, perk 8, attachment 8, grenade 8
    r = randomint( 100 );
    if ( r < 32 )
    {
        base = level.br_weaponlist[randomint( level.br_weaponlist.size )];
        rarity = br_rollrarity();
        if ( level.br_weapons[base].tier == 0 )
            rarity = 0;
        br_spawnweaponitem( pos, base, rarity, weaponclipsize( base ), 0 );
        // Ammo next to the weapon
        br_spawnammoitem( br_sidepos( pos, 28 ), level.br_weapons[base].ammotype, level.br_ammoamount[level.br_weapons[base].ammotype] );
    }
    else if ( r < 44 )
    {
        types = getarraykeys( level.br_ammoamount );
        t = types[randomint( types.size )];
        br_spawnammoitem( pos, t, level.br_ammoamount[t] );
    }
    else if ( r < 60 )
    {
        values = [];
        values[0] = 15;
        values[1] = 30;
        values[2] = 60;
        values[3] = 100;
        br_spawnarmoritem( pos, values[randomint( values.size )] );
    }
    else if ( r < 76 )
        br_spawnhealthitem( pos );
    else if ( r < 84 )
        br_spawnperkitem( pos, level.br_perklist[randomint( level.br_perklist.size )] );
    else if ( r < 92 )
        br_spawnattachmentitem( pos, level.br_attachmentlist[randomint( level.br_attachmentlist.size )] );
    else
    {
        list = level.br_lethals;
        if ( randomint( 2 ) == 1 )
            list = level.br_tacticals;
        keys = getarraykeys( list );
        weapon = keys[randomint( keys.size )];
        br_spawnthrowableitem( pos, weapon, br_throwablecap( weapon ) );
    }
}

// Out of 100: common 46, uncommon 25, rare 15, epic 10, legendary 4
br_rollrarity()
{
    r = randomint( 100 );
    if ( r > 95 )
        return 4;
    if ( r > 85 )
        return 3;
    if ( r > 70 )
        return 2;
    if ( r > 45 )
        return 1;
    return 0;
}

// The name is a text key plus an optional argument, translated for each player
// by br_itemname(). argiskey: the argument is a text key too (a perk name).
br_newitem( pos, model, type, namekey, namearg, argiskey )
{
    item = spawn( "script_model", pos + ( 0, 0, 8 ) );
    item setmodel( model );
    item.br_type = type;
    br_freeyaw( item );
    item.br_namekey = namekey;
    item.br_namearg = namearg;
    item.br_nameargkey = argiskey;
    level.br_items[level.br_items.size] = item;
    return item;
}

// Turns the item at random, but not through a wall: a player's hull fits where it is,
// and a rifle is longer than that. In a tight spot, the turn that fits best.
br_freeyaw( item )
{
    start = randomint( 360 );
    best = start;
    bestfree = -1;
    for ( i = 0; i < 8; i++ )
    {
        yaw = ( start + i * 45 ) % 360;
        item.angles = ( 0, yaw, 0 );
        free = br_itemfree( item );
        if ( free >= 1 )
            return;
        if ( free > bestfree )
        {
            best = yaw;
            bestfree = free;
        }
    }
    item.angles = ( 0, best, 0 );
}

// How much of the model is out of the walls (1: all of it), from its center to its
// four ends
br_itemfree( item )
{
    ends = br_itemends( item );
    free = 1;
    for ( i = 1; i < 5; i++ )
        free = min( free, br_wallfree( ends[0], ends[i], item ) );
    return free;
}

// Center of the model and its four ends. getpointinbounds() follows the size and the
// angles of each model. The box is taller than small models: with the item upside
// down its center is under the floor, hence the lift.
br_itemends( item )
{
    ends = [];
    ends[0] = item getpointinbounds( 0, 0, 0 );
    ends[1] = item getpointinbounds( 1, 0, 0 );
    ends[2] = item getpointinbounds( -1, 0, 0 );
    ends[3] = item getpointinbounds( 0, 1, 0 );
    ends[4] = item getpointinbounds( 0, -1, 0 );
    lift = item.origin[2] + 2 - ends[0][2];
    if ( lift > 0 )
    {
        for ( i = 0; i < 5; i++ )
            ends[i] = ends[i] + ( 0, 0, lift );
    }
    return ends;
}

// Slides an item that stopped partly inside a wall out of it, if there is room
br_pushout( item )
{
    ends = br_itemends( item );
    shift = ( 0, 0, 0 );
    for ( i = 1; i < 5; i++ )
    {
        free = br_wallfree( ends[0], ends[i], item );
        if ( free < 1 )
            // The part inside the wall and a bit more, so that it does not touch it
            shift = shift - ( ends[i] - ends[0] ) * ( 1.05 - free );
    }
    shift = ( shift[0], shift[1], 0 );
    if ( br_wallfree( ends[0], ends[0] + shift, item ) < 1 )
        return;
    old = item.origin;
    item.origin = old + shift;
    if ( br_itemfree( item ) < 1 )
        item.origin = old;
}

br_spawnweaponitem( pos, weapon, rarity, clip, stock )
{
    base = br_weaponbase( weapon );
    name = level.br_raritycolors[rarity] + level.br_weapons[base].name;
    item = br_newitem( pos, getweaponmodel( weapon ), "weapon", "plain", name );
    item.br_weapon = weapon;
    item.br_rarity = rarity;
    item.br_clip = clip;
    item.br_stock = stock;
    // No light beam or effect over it, on purpose: the item marker (br_hud)
    // already shows the rarity color
    return item;
}

br_spawnammoitem( pos, ammotype, amount )
{
    item = br_newitem( pos, level.br_itemmodel["ammo"], "ammo", level.br_ammonames[ammotype] );
    item.br_ammotype = ammotype;
    item.br_amount = amount;
    return item;
}

br_spawnarmoritem( pos, value )
{
    item = br_newitem( pos, level.br_itemmodel["armor"], "armor", "armor_item", value );
    item.br_amount = value;
    return item;
}

br_spawnhealthitem( pos )
{
    return br_newitem( pos, level.br_itemmodel["health"], "health", "medkit_item" );
}

br_spawnperkitem( pos, perk )
{
    item = br_newitem( pos, level.br_itemmodel["perk"], "perk", "perk_item", level.br_perks[perk].name, 1 );
    item.br_perk = perk;
    return item;
}

// Every perk in one item, only from supply drops
br_spawnspecialistitem( pos )
{
    return br_newitem( pos, level.br_itemmodel["perk"], "specialist", "specialist_item" );
}

br_spawnattachmentitem( pos, attachment )
{
    item = br_newitem( pos, level.br_itemmodel["attachment"], "attachment", level.br_attachments[attachment] );
    item.br_attachment = attachment;
    return item;
}

br_spawnthrowableitem( pos, weapon, count )
{
    if ( isdefined( level.br_lethals[weapon] ) )
        name = level.br_lethals[weapon];
    else
        name = level.br_tacticals[weapon];
    item = br_newitem( pos, getweaponmodel( weapon ), "throwable", name );
    item.br_weapon = weapon;
    item.br_amount = count;
    return item;
}

br_deleteitem( item )
{
    arrayremovevalue( level.br_items, item );
    if ( isdefined( item.br_objid ) )
    {
        objective_delete( item.br_objid );
        maps\mp\gametypes\_gameobjects::releaseobjid( item.br_objid );
    }
    item delete();
}

// Drops an item with a small push
br_tossitem( item )
{
    // Where a player stands under it. Not a bullettrace: other items would stop it.
    stand = playerphysicstrace( item.origin, item.origin - ( 0, 0, 8000 ) );
    item physicslaunch( item.origin, ( randomintrange( -30, 30 ), randomintrange( -30, 30 ), 20 ) );
    item.br_tossed = 1;
    item thread br_tosscheck( stand );
}

// A thrown item can roll off the map or end up behind a thin wall. If nobody can pick
// it up where it stops, or it never stops (a steep slope), it goes back to the spot it
// fell from. Falling to a lower floor is fine.
// An item at rest can still be knocked away by the next one that lands on it, through a
// wall or down to another floor: it is watched for as long as it lies there.
br_tosscheck( stand )
{
    self endon( "death" );
    for ( ;; )
    {
        step = 1000;
        for ( t = 0; t < 12 && step > 0.1; t++ )
        {
            last = self.origin;
            wait 0.25;
            step = distance( last, self.origin );
        }
        stopped = step < 2;     // items in a pile never lie quite still
        if ( stopped && br_itemfree( self ) < 1 )
            br_pushout( self );
        if ( !stopped || !( br_itemseenfrom( self, stand ) || br_itemreachable( self ) ) )
            break;
        rest = self.origin;
        while ( distance( rest, self.origin ) < 5 )
            wait 1;
    }
    br_log( "tossback;" + self.br_type + ";" + self.origin + ";" + stand );
    self.origin = br_sidepos( stand, 28 ) + ( 0, 0, 8 );
    br_freeyaw( self );
    self.br_tossed = undefined;     // placed over the floor, like the map's loot
}

// Can a player standing there pick the item up?
br_itemseenfrom( item, stand )
{
    return distance( stand, item.origin ) <= 110 && item br_itemseen( stand + ( 0, 0, 60 ), item );
}

// Is there a place next to the item where a player can walk to and pick it up?
br_itemreachable( item )
{
    // Everything a dead player had lands at once: not all of it in the same frame
    wait randomfloat( 0.5 );
    foreach ( d in strtok( "0 28 50", " " ) )
    {
        for ( yaw = 0; yaw < 360; yaw = yaw + 45 )
        {
            stand = br_reachablepos( item.origin + anglestoforward( ( 0, yaw, 0 ) ) * int( d ) );
            if ( isdefined( stand ) && br_itemseenfrom( item, stand ) )
                return 1;
            if ( d == "0" )
                break;
        }
    }
    return 0;
}
