// =====================================================================
//  Battle Royale T6 - Loot: spawning items on the map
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
#include scripts\mp\br\br_pickup;
#include scripts\mp\br\br_inventory;
#include scripts\mp\br\br_airdrop;
#include scripts\mp\br\br_hud;
#include scripts\mp\br\br_bots;
#include scripts\mp\br\br_lang;
#include scripts\mp\br\br_rules;
#include scripts\mp\br\br_debug;
#include scripts\mp\br\br_tests;

// =====================================================================
//  LOOT: spawning
// =====================================================================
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
        if ( randomint( 100 ) < 40 )
            br_spawnrandomloot( points[i] );
        if ( i % 5 == 0 )
            wait 0.05;
    }
    br_log( "loot spawned; items=" + level.br_items.size + "; points=" + level.br_lootpoints.size );
    level.br_lootready = 1;
}

br_spawnrandomloot( point )
{
    pos = undefined;
    for ( t = 0; t < 4 && !isdefined( pos ); t++ )
    {
        p = point + ( randomintrange( -150, 150 ), randomintrange( -150, 150 ), 0 );
        pos = br_reachablepos( p );
    }
    if ( !isdefined( pos ) )
        pos = point;

    r = randomint( 100 );
    if ( r < 40 )
    {
        base = level.br_weaponlist[randomint( level.br_weaponlist.size )];
        rarity = br_rollrarity();
        if ( level.br_weapons[base].tier == 0 )
            rarity = 0;
        br_spawnweaponitem( pos, base, rarity, weaponclipsize( base ), 0 );
        // Ammo next to the weapon
        br_spawnammoitem( pos + ( 20, 20, 0 ), level.br_weapons[base].ammotype, level.br_ammoamount[level.br_weapons[base].ammotype] );
    }
    else if ( r < 52 )
    {
        types = getarraykeys( level.br_ammoamount );
        t = types[randomint( types.size )];
        br_spawnammoitem( pos, t, level.br_ammoamount[t] );
    }
    else if ( r < 64 )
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
    item.angles = ( 0, randomint( 360 ), 0 );
    item.br_type = type;
    item.br_namekey = namekey;
    item.br_namearg = namearg;
    item.br_nameargkey = argiskey;
    level.br_items[level.br_items.size] = item;
    return item;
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
    item physicslaunch( item.origin, ( randomintrange( -30, 30 ), randomintrange( -30, 30 ), 20 ) );
}
