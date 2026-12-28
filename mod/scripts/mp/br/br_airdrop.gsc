// =====================================================================
//  Battle Royale T6 - Supply drop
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
#include scripts\mp\br\br_loot;
#include scripts\mp\br\br_pickup;
#include scripts\mp\br\br_inventory;
#include scripts\mp\br\br_hud;
#include scripts\mp\br\br_bots;
#include scripts\mp\br\br_lang;
#include scripts\mp\br\br_rules;
#include scripts\mp\br\br_debug;
#include scripts\mp\br\br_tests;

// at: optional drop point (chat command "airdrop here", br_debug.gsc)
br_airdrop( at )
{
    level endon( "game_ended" );
    br_dialogall( "kls_supply_used" );
    br_alertall( "info", "alert_supply" );

    ground = at;
    if ( !isdefined( ground ) )
        ground = br_droppos( level.br_stormcenter, level.br_stormradius );
    if ( !isdefined( ground ) )
    {
        br_log( "airdrop;no ground found" );
        return;
    }
    br_log( "airdrop;" + ground );

    // Spawn flag 1 makes it solid, like the game's own crates (_supplydrop.gsc)
    crate = spawn( "script_model", ground + ( 0, 0, 2500 ), 1 );
    crate setmodel( "t6_wpn_supply_drop_ally" );
    crate.angles = ( 0, randomint( 360 ), 0 );
    // The model's origin is not at its bottom, so moving it to the ground point
    // would sink it. Land it with its bottom on the floor under the drop point.
    bottom = crate getpointinbounds( 0, 0, -1 );
    lift = crate.origin[2] - bottom[2];
    trace = bullettrace( ground + ( 0, 0, 40 ), ground - ( 0, 0, 8000 ), 0, crate );
    if ( trace["fraction"] >= 1 )
    {
        // Nothing under the point (e.g. "airdrop here" while still in the air)
        br_log( "airdrop;no floor under " + ground );
        crate delete();
        return;
    }
    floor = trace["position"];
    ground = floor + ( 0, 0, lift );
    br_log( "airdrop;lift=" + lift + ";floor=" + floor );
    crate playloopsound( "veh_supply_drop" );
    crate moveto( ground, 5, 1, 0.5 );
    objid = maps\mp\gametypes\_gameobjects::getnextobjid();
    objective_add( objid, "active", ground );
    objective_icon( objid, "compass_supply_drop_green" );
    wait 5;     // moveto() does not wait: the time of the fall
    crate stoploopsound();
    crate playsound( "phy_impact_supply" );
    playfx( level.br_fx["impact"], ground );
    radiusdamage( ground + ( 0, 0, 20 ), 64, 500, 500 );

    crate.br_type = "crate";
    crate.br_floor = floor;     // the loot goes on the floor, not at the crate's center
    crate.br_namekey = "crate_name";
    crate.br_objid = objid;
    level.br_items[level.br_items.size] = crate;
}

// Where a supply drop lands in this circle. Undefined if no place was found.
br_droppos( center, radius )
{
    ground = undefined;
    for ( t = 0; t < 20 && !isdefined( ground ); t++ )
    {
        ang = randomint( 360 );
        off = anglestoforward( ( 0, ang, 0 ) ) * randomfloat( radius * 0.8 );
        // Walkable ground (bot navigation nodes nearby): plain ground traces
        // also accept roofs and areas outside the playable map
        ground = br_walkablepos( center + ( off[0], off[1], 0 ) );
    }
    if ( isdefined( ground ) || !isdefined( level.br_floors ) )
        return ground;

    // Mostly roofs, or out of the play area: one of the floors of the circle instead,
    // the first one found open to the sky. If there is none, one under a roof, which
    // the crate goes through: better than no supply drop.
    left = [];
    foreach ( f in level.br_floors )
    {
        if ( distance2d( f, center ) < radius * 0.8 )
            left[left.size] = f;
    }
    left = array_randomize( left );
    foreach ( f in left )
    {
        ground = br_groundpos( f );
        if ( isdefined( ground ) && abs( ground[2] - f[2] ) < 24 )
            return ground;
    }
    return br_randomfloor( center, radius * 0.8, level.br_floors );
}

br_opencrate( crate )
{
    self endon( "disconnect" );
    if ( isdefined( crate.br_opening ) )
        return;
    // The player, not a 1: if they leave the server in the middle it becomes undefined by
    // itself, and the others can open the crate
    crate.br_opening = self;
    // 3 s holding the key. The same time in the loop below and for bots (br_botloot)
    self br_sendopening( 3000 );
    self disableweapons();
    ok = 1;
    for ( t = 0; t < 30; t++ )
    {
        wait 0.1;
        if ( !isdefined( crate ) || !isalive( self ) || !self usebuttonpressed() || distance( self.origin, crate.origin ) > 110 )
        {
            ok = 0;
            break;
        }
    }
    self br_sendopening( 0 );
    self enableweapons();
    if ( !isdefined( crate ) )
        return;
    crate.br_opening = undefined;
    if ( !ok )
        return;

    origin = crate.br_floor;
    br_deleteitem( crate );
    playfx( level.br_fx["impact"], origin );
    br_cratecontents( origin );
}

br_cratecontents( origin )
{
    br_spawnarmoritem( origin, 100 );
    br_spawnhealthitem( br_sidepos( origin, 40 ) );
    base = undefined;
    while ( !isdefined( base ) || level.br_weapons[base].tier == 0 )
        base = level.br_weaponlist[randomint( level.br_weaponlist.size )];
    br_spawnweaponitem( br_sidepos( origin, 40 ), base, 4, weaponclipsize( base ), weaponclipsize( base ) * 2 );
    specialist = randomint( 100 ) < level.br_specialist;
    if ( specialist )
        br_spawnspecialistitem( br_sidepos( origin, 40 ) );
    br_log( "crate;" + base + ";specialist=" + specialist );
}
