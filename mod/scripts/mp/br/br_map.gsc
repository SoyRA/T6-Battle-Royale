// =====================================================================
//  Battle Royale T6 - Map data: loot points, map center, valid ground
//  Module of scripts/mp/_br.gsc (not run on its own: _br.gsc includes it)
// =====================================================================
#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;
#include scripts\mp\_br;
#include scripts\mp\br\br_data;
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
#include scripts\mp\br\br_debug;
#include scripts\mp\br\br_tests;

// =====================================================================
//  MAP DATA (automatic: the map's spawn points + map center)
// =====================================================================
br_initmapdata()
{
    points = [];
    classes = [];
    classes[0] = "mp_dm_spawn";
    classes[1] = "mp_tdm_spawn";
    classes[2] = "mp_tdm_spawn_allies_start";
    classes[3] = "mp_tdm_spawn_axis_start";
    foreach ( c in classes )
    {
        ents = getentarray( c, "classname" );
        foreach ( e in ents )
            points[points.size] = e.origin;
    }
    level.br_lootpoints = points;
    level.br_spawnorigins = points;    // only the map's spawns: safe ground to deploy on

    if ( isdefined( level.mapcenter ) )
        center = level.mapcenter;
    else
        center = ( 0, 0, 0 );

    maxdist = 0;
    maxz = -100000;
    minz = 100000;
    foreach ( p in points )
    {
        d = distance2d( p, center );
        if ( d > maxdist )
            maxdist = d;
        if ( p[2] > maxz )
            maxz = p[2];
        if ( p[2] < minz )
            minz = p[2];
    }
    if ( points.size == 0 )
    {
        maxz = center[2];
        minz = center[2];
        maxdist = 2500;
    }

    level.br_center = center;
    level.br_maxspawnz = maxz;
    level.br_minspawnz = minz;
    level.br_startradius = maxdist * 1.15 + 400;
    level.br_traceheight = maxz + 2500;
    level.br_wallz = minz;

    // Few spawns (e.g. 27 on Raid): add valid ground points near them
    br_addextralootpoints( points );
}

br_addextralootpoints( spawns )
{
    if ( spawns.size == 0 )
        return;
    wanted = level.br_lootcount - spawns.size;
    tries = 0;
    while ( wanted > 0 && tries < level.br_lootcount * 6 )
    {
        tries++;
        base = spawns[randomint( spawns.size )];
        ang = randomint( 360 );
        off = anglestoforward( ( 0, ang, 0 ) ) * randomfloatrange( 250, 700 );
        ground = br_reachablepos( base + ( off[0], off[1], 0 ) );
        if ( !isdefined( ground ) )
            continue;
        // Avoid roofs/out-of-bounds areas: height close to the source spawn
        if ( abs( ground[2] - base[2] ) > 300 )
            continue;
        level.br_lootpoints[level.br_lootpoints.size] = ground;
        wanted--;
    }
}

// Finds valid ground under (x,y). Returns undefined if there is none.
br_groundpos( pos )
{
    start = ( pos[0], pos[1], level.br_traceheight );
    trace = bullettrace( start, ( pos[0], pos[1], level.br_minspawnz - 1500 ), 0, undefined );
    if ( trace["fraction"] >= 1 )
        return undefined;
    ground = trace["position"];
    // Sky ceiling / outside the map / bottom (water, ravines)
    if ( ground[2] > level.br_maxspawnz + 600 )
        return undefined;
    if ( ground[2] < level.br_minspawnz - 250 )
        return undefined;
    // Kill volumes (water, out of bounds)
    if ( !isdefined( level.br_hurttriggers ) )
    {
        level.br_hurttriggers = getentarray( "trigger_hurt", "classname" );
        level.br_testent = spawn( "script_origin", ground );
    }
    // Not only the spot itself: from a point on the edge of a slope a player
    // slides down into a kill volume (Raid (3840, 2020, -120)). br_nearhazard
    // probes around and below the spot as well.
    if ( br_nearhazard( ground ) )
        return undefined;
    // Does a standing player fit?
    test = playerphysicstrace( ground + ( 0, 0, 60 ), ground + ( 0, 0, 1 ) );
    if ( distance( test, ground + ( 0, 0, 1 ) ) > 1 )
        return undefined;
    // Does the player stand on it? The bullet trace also stops on surfaces a
    // player falls through (water, foliage, grates). Drop the player hull from
    // just above: it must stop on the same ground.
    land = playerphysicstrace( ground + ( 0, 0, 20 ), ground - ( 0, 0, 120 ) );
    if ( land[2] < ground[2] - 12 )
        return undefined;
    return ground;
}

// Ground where a player can actually walk to, at this exact spot (loot).
// br_groundpos alone accepts roofs and ledges outside the play area. Require a
// path node (the bots' navigation mesh only covers playable ground) close by
// and at the same height. Unlike br_walkablepos, the point is not moved to the
// node.
br_reachablepos( pos )
{
    ground = br_groundpos( pos );
    if ( !isdefined( ground ) )
        return undefined;
    nodes = getnodesinradiussorted( ground, 200, 0, 48, "Path", 4 );
    if ( !isdefined( nodes ) )
        return undefined;
    // A node nearby is not enough: it can be on the other side of the map's
    // outer wall (Raid (153, 2197)). A standing player must be able to walk in a
    // straight line from a node to the point.
    foreach ( n in nodes )
    {
        from = n.origin + ( 0, 0, 18 );
        to = ground + ( 0, 0, 18 );
        if ( distance( playerphysicstrace( from, to ), to ) < 2 && br_nodeconnected( n ) )
        {
            // The point itself too: it can be down a ledge at the edge of the map
            if ( br_connected( ground ) )
                return ground;
            return undefined;
        }
    }
    return undefined;
}

// Walkable ground near (x,y): the bot navigation node closest to the ground
// found. Roofs and ledges have no nodes, so they are rejected.
br_walkablepos( pos )
{
    ground = br_groundpos( pos );
    if ( !isdefined( ground ) )
        return undefined;
    nodes = getnodesinradiussorted( ground, 384, 0, 128, "Path", 6 );
    if ( !isdefined( nodes ) )
        return undefined;
    foreach ( n in nodes )
    {
        g = br_nodeground( n );
        if ( isdefined( g ) )
            return g;
    }
    return undefined;
}

// Ground of a navigation node where a player can land. Undefined unless it passes
// the ground checks (kill volumes, player fits) and the node is at the height of
// the ground below it, not under a roof or on top of something.
br_nodeground( node )
{
    g = br_groundpos( node.origin );
    if ( isdefined( g ) && abs( g[2] - node.origin[2] ) < 24 && br_nodeconnected( node ) )
        return g;
    return undefined;
}

// Most maps have navigation nodes outside the play area (Cargo and Drone, many):
// there is ground, nothing kills the player and there is no way back. A node counts
// only with a path both to and from one of the map's spawns. Kept for each node.
br_nodeconnected( node )
{
    if ( !isdefined( level.br_nodeok ) )
        level.br_nodeok = [];
    key = "" + node.origin;
    if ( !isdefined( level.br_nodeok[key] ) )
        level.br_nodeok[key] = br_connected( node.origin );
    return level.br_nodeok[key];
}

// True if there is a path both to and from one of the map's spawns
br_connected( pos )
{
    if ( level.br_spawnorigins.size == 0 )
        return 1;
    if ( !isdefined( level.br_pathspawns ) )
        level.br_pathspawns = br_farspawns( 4 );
    foreach ( s in level.br_pathspawns )
    {
        if ( findpath( pos, s, undefined, 0, 1 ) && findpath( s, pos, undefined, 0, 1 ) )
            return 1;
    }
    return 0;
}

// n of the map's spawns, as far apart from each other as possible
br_farspawns( n )
{
    list = [];
    list[0] = level.br_spawnorigins[0];
    while ( list.size < n && list.size < level.br_spawnorigins.size )
    {
        far = undefined;
        fardist = -1;
        foreach ( s in level.br_spawnorigins )
        {
            near = 999999;
            foreach ( o in list )
                near = min( near, distance( o, s ) );
            if ( near > fardist )
            {
                far = s;
                fardist = near;
            }
        }
        list[list.size] = far;
    }
    return list;
}

// Random deploy point for whoever did not pick one (bots included)
br_randomdeploypos()
{
    if ( !isdefined( level.br_deployused ) )
        level.br_deployused = [];
    // Keep random deploys apart, or players start fighting the moment they land.
    // Take the first point at least 1200 units from every used one; otherwise
    // the candidate that is farthest from its nearest used point.
    best = undefined;
    bestdist = -1;
    for ( i = 0; i < 40; i++ )
    {
        p = br_randomlootpoint() + ( randomintrange( -300, 300 ), randomintrange( -300, 300 ), 0 );
        pos = br_walkablepos( p );
        if ( !isdefined( pos ) )
            continue;
        nearest = 999999;
        foreach ( u in level.br_deployused )
        {
            d = distance( u, pos );
            if ( d < nearest )
                nearest = d;
        }
        if ( nearest > bestdist )
        {
            best = pos;
            bestdist = nearest;
        }
        if ( nearest >= 1200 )
            break;
    }
    if ( !isdefined( best ) )
    {
        if ( level.br_spawnorigins.size > 0 )
            best = level.br_spawnorigins[randomint( level.br_spawnorigins.size )];
        else
            best = br_randomlootpoint();
    }
    level.br_deployused[level.br_deployused.size] = best;
    return best;
}

br_randomlootpoint()
{
    if ( level.br_lootpoints.size == 0 )
        return level.br_center;
    return level.br_lootpoints[randomint( level.br_lootpoints.size )];
}

// True if a kill volume (trigger_hurt) is within ~100 units of the ground
// point: around it, at standing height and below it
br_nearhazard( ground )
{
    if ( level.br_hurttriggers.size == 0 )
        return 0;
    // Kill volumes can be thin layers at ground level (Raid (3876, 2039)
    // sits on one): probe several heights, at the spot and 64 units around
    heights = [];
    heights[0] = 40;
    heights[1] = 20;
    heights[2] = 5;
    heights[3] = -10;
    heights[4] = -30;
    heights[5] = -60;
    rings = [];
    rings[0] = ( 0, 0, 0 );
    rings[1] = ( 64, 0, 0 );
    rings[2] = ( -64, 0, 0 );
    rings[3] = ( 0, 64, 0 );
    rings[4] = ( 0, -64, 0 );
    foreach ( r in rings )
    {
        foreach ( h in heights )
        {
            level.br_testent.origin = ground + r + ( 0, 0, h );
            foreach ( t in level.br_hurttriggers )
            {
                if ( level.br_testent istouching( t ) )
                    return 1;
            }
        }
    }
    return 0;
}
