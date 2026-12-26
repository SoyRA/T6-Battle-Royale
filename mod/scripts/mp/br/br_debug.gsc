// =====================================================================
//  Battle Royale T6 - Debug: chat commands and developer dvars (br_debug 1)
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
#include scripts\mp\br\br_inventory;
#include scripts\mp\br\br_airdrop;
#include scripts\mp\br\br_hud;
#include scripts\mp\br\br_bots;
#include scripts\mp\br\br_lang;
#include scripts\mp\br\br_rules;
#include scripts\mp\br\br_tests;

// With br_debug 1, turns on the developer dvars in the player's game, for the errors of
// the client side. With lui_developer an error in the HUD only disconnects the player;
// without it the game closes. Both ways the console says the file and the line.
// They are not saved: they last until the game closes.
// The server's own have to be on its command line (tools\common.ps1).
br_clientdev()
{
    self endon( "disconnect" );
    if ( !level.br_debug || self is_bot() )
        return;
    // Client dvars sent during the connection can be lost: send them twice
    for ( i = 0; i < 2; i++ )
    {
        wait 2;
        self setclientdvars( "developer", "1", "developer_script", "1", "lui_developer", "1" );
    }
}

// =====================================================================
//  CHAT COMMANDS (only with br_debug 1; uses Plutonium's "say" notify)
//    pos                      your position and angles (screen and log)
//    drop [weapon or grenade] that item in front of you; without a name, random loot
//    drop specialist          the Specialist item (every perk)
//    drop reflex              an attachment, by its name in level.br_attachments
//    pair [attachment]        an AN-94 and an MP7 with the same attachment (reflex)
//    duptest [weapon]         the same weapon in the 5 rarities, in a row
//    airdrop [here]           a supply drop in the zone, or 150 units ahead of you
//    zone [radius]            the zone edge goes through you, facing out of it (600)
//    start                    ends the deploy countdown
//    nextmap                  loads the next map of the rotation
//    alert supply|zone|left3|left2    shows that alert to everybody
//    stormkill                kills you with storm damage
//    iconsize [n], iconheight [n]     item markers, live
//  To add bots, Plutonium has its own console command: spawnbot [n]
// =====================================================================
br_chatcommands()
{
    if ( !level.br_debug )
        return;
    for ( ;; )
    {
        level waittill( "say", message, player );
        // On a dedicated server nobody is host, so anyone can use them there
        if ( !isdefined( player ) || ( !player ishost() && !issubstr( getdvar( "dedicated" ), "dedicated" ) ) )
            continue;
        args = strtok( message, " " );
        if ( args.size == 0 )
            continue;
        switch ( args[0] )
        {
            case "pos":
                player iprintln( "pos " + player.origin + " ang " + player getplayerangles() );
                br_log( "pos;" + getdvar( "mapname" ) + ";" + player.origin + ";" + player getplayerangles() );
                break;
            case "drop":
                if ( args.size > 1 && isdefined( level.br_weapons[args[1]] ) )
                    br_spawnweaponitem( player br_debugdroppos(), args[1], 4, weaponclipsize( args[1] ), 60 );
                // "drop hatchet_mp", "drop willy_pete_mp"...: a lethal or tactical
                else if ( args.size > 1 && ( isdefined( level.br_lethals[args[1]] ) || isdefined( level.br_tacticals[args[1]] ) ) )
                    br_spawnthrowableitem( player br_debugdroppos(), args[1], 2 );
                else if ( args.size > 1 && args[1] == "specialist" )
                    br_spawnspecialistitem( player br_debugdroppos() );
                else if ( args.size > 1 && isdefined( level.br_attachments[args[1]] ) )
                    br_spawnattachmentitem( player br_debugdroppos(), args[1] );
                else
                    br_spawnrandomloot( player br_debugdroppos() );
                break;
            // To test that the inventory takes it off the weapon in hand
            case "pair":
                att = "reflex";
                if ( args.size > 1 )
                    att = args[1];
                if ( !isdefined( level.br_attachments[att] ) || !br_attachmentallowed( "an94_mp", att ) || !br_attachmentallowed( "mp7_mp", att ) )
                {
                    player iprintln( "pair: not for both weapons: " + att );
                    break;
                }
                br_droppair( player br_debugdroppos(), player getplayerangles()[1], att );
                break;
            // Common on the left, legendary on the right, plus another weapon at
            // the front: to test picking up a weapon you already carry
            case "duptest":
                w = "dsr50_mp";
                if ( args.size > 1 && isdefined( level.br_weapons[args[1]] ) )
                    w = args[1];
                ang = player getplayerangles();
                fwd = anglestoforward( ( 0, ang[1], 0 ) );
                right = anglestoright( ( 0, ang[1], 0 ) );
                for ( r = 0; r < 5; r++ )
                    br_spawnweaponitem( player.origin + fwd * 80 + right * ( ( r - 2 ) * 40 ), w, r, weaponclipsize( w ), 30 );
                other = "hamr_mp";
                if ( w == other )
                    other = "dsr50_mp";
                br_spawnweaponitem( player.origin + fwd * 140, other, 2, weaponclipsize( other ), 30 );
                break;
            case "iconheight":
                if ( args.size > 1 )
                    level.br_iconheight = int( args[1] );
                player iprintln( "iconheight " + level.br_iconheight );
                br_log( "iconheight;" + level.br_iconheight );
                break;
            case "iconsize":
                if ( args.size > 1 )
                {
                    level.br_iconsize = int( args[1] );
                    foreach ( p in level.players )
                    {
                        if ( isdefined( p.br_itemicons ) )
                        {
                            foreach ( icon in p.br_itemicons )
                            {
                                // setshader() turns the waypoint off, so set it again
                                icon setshader( "br_loot_icon", level.br_iconsize, level.br_iconsize );
                                icon setwaypoint( 1 );
                            }
                        }
                    }
                }
                player iprintln( "iconsize " + level.br_iconsize );
                br_log( "iconsize;" + level.br_iconsize );
                break;
            case "airdrop":
                if ( args.size > 1 && args[1] == "here" )
                    level thread br_airdrop( player.origin + anglestoforward( ( 0, player getplayerangles()[1], 0 ) ) * 150 );
                else
                    level thread br_airdrop();
                break;
            case "alert":
                key = "supply";
                if ( args.size > 1 )
                    key = args[1];
                sev = "bang";
                if ( key == "supply" )
                    sev = "info";
                else if ( key == "zone" )
                    sev = "warn";
                br_alertall( sev, "alert_" + key );
                break;
            case "stormkill":
                br_log( "stormkill;" + player.name );
                player.br_stormdamage = 1;
                player.br_lastdmgstorm = gettime();
                player br_stormhit( 1000 );
                if ( isdefined( player ) )
                    player.br_stormdamage = undefined;
                break;
            // Lasts until the zone starts closing: use a long br_storm_firstwait
            case "zone":
                if ( !isdefined( level.br_stormradius ) )
                    break;
                radius = 600;
                if ( args.size > 1 )
                    radius = int( args[1] );
                level.br_stormradius = radius;
                level.br_stormcenter = player.origin - anglestoforward( ( 0, player getplayerangles()[1], 0 ) ) * radius;
                br_updatestormfx();
                br_setzonemap( 1, 0, level.br_stormcenter, radius, level.br_stormcenter, radius );
                br_log( "zone;" + player.origin + ";radius=" + radius + ";smoke=" + level.br_wallfx.size );
                break;
            case "start":
                level.br_forcestart = 1;
                break;
            case "nextmap":
                br_log( "nextmap;" + player.name );
                exitlevel( 0 );
                break;
        }
    }
}

br_droppair( pos, yaw, att )
{
    side = anglestoright( ( 0, yaw, 0 ) ) * 30;
    br_spawnweaponitem( pos - side, "an94_mp+" + att, 1, 30, 60 );
    br_spawnweaponitem( pos + side, "mp7_mp+" + att, 2, 40, 80 );
}

// 60 units ahead, on the floor: looking down must not put the item under it. Against a
// wall it would end up at the player's feet, so it goes to a side or behind
br_debugdroppos()
{
    from = self.origin + ( 0, 0, 20 );
    best = from;
    foreach ( turn in strtok( "0 90 -90 180", " " ) )
    {
        fwd = anglestoforward( ( 0, self getplayerangles()[1] + int( turn ), 0 ) );
        ahead = playerphysicstrace( from, from + fwd * 60 );
        if ( distance( from, ahead ) > distance( from, best ) )
            best = ahead;
        if ( distance( from, best ) > 40 )
            break;
    }
    return playerphysicstrace( best, best - ( 0, 0, 8000 ) );
}
