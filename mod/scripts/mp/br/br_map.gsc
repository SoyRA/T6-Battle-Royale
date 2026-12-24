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
    level.br_lootpoints = points;      // until br_picklootpoints() replaces them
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
}

// Picks br_lootcount places for loot among the bots' navigation nodes: they cover
// every floor, so rooms and tunnels get loot like the open air does. The places are
// random and spread out: each one is at least "gap" from the others, and the gap
// shrinks when no node is that far from all of them. Takes several frames.
br_picklootpoints()
{
    nodes = [];
    near = [];      // distance from each node to the nearest place already picked
    foreach ( n in getallnodes() )
    {
        if ( n.type != "Path" )
            continue;
        nodes[nodes.size] = n;
        near[near.size] = 999999;
    }
    picked = [];
    gap = 1500;
    work = 0;
    while ( picked.size < level.br_lootcount && gap > 60 )
    {
        far = [];
        for ( i = 0; i < nodes.size; i++ )
        {
            if ( near[i] >= gap )
                far[far.size] = i;
        }
        work++;
        if ( work % 4 == 0 )
            wait 0.05;
        if ( far.size == 0 )
        {
            gap = gap * 0.85;
            continue;
        }
        k = far[randomint( far.size )];
        pos = undefined;
        if ( br_nodeconnected( nodes[k] ) )
            pos = br_nodefloor( nodes[k] );
        // Loot falls back to this exact spot when nothing around it is valid
        if ( !isdefined( pos ) || !isdefined( br_reachablepos( pos ) ) )
        {
            near[k] = -1;       // not a valid place: never again
            continue;
        }
        picked[picked.size] = pos;
        for ( i = 0; i < nodes.size; i++ )
        {
            // Another floor is another place, however close it is on the map
            if ( abs( nodes[i].origin[2] - pos[2] ) < 96 )
                near[i] = min( near[i], distance2d( nodes[i].origin, pos ) );
        }
    }
    if ( picked.size > 0 )
        level.br_lootpoints = picked;
    br_log( "lootpoints;" + picked.size + ";nodes=" + nodes.size + ";gap=" + int( gap ) );
}

// Every place the bots' navigation reaches, on all floors: where the zone smoke has to be
// seen (br_smokepoints) and where bots can walk to (br_floorinside). Takes a few seconds,
// spread over many frames.
br_findfloors()
{
    floors = [];
    work = 0;
    foreach ( n in getallnodes() )
    {
        if ( n.type != "Path" )
            continue;
        if ( br_nodeconnected( n ) )
            floors[floors.size] = n.origin;
        work++;
        if ( work % 10 == 0 )
            wait 0.05;
    }
    level.br_floors = floors;
    br_log( "floors;" + floors.size + ";nodes=" + work );
}

// Finds valid ground under the open sky at (x,y): where a player can land.
// Returns undefined if there is none.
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
    if ( !br_checkground( ground, 60, 20 ) )
        return undefined;
    return ground;
}

// Floor of a navigation node, with or without a roof above. A few nodes hang over a
// hole: what is far below them is another place, maybe out of the play area.
br_nodefloor( node )
{
    pos = br_floorpos( node.origin );
    if ( isdefined( pos ) && abs( pos[2] - node.origin[2] ) < 48 )
        return pos;
    return undefined;
}

// Like br_groundpos, but on the floor pos is on, with or without a roof above.
// pos: on that floor or a little above or below it.
br_floorpos( pos )
{
    trace = bullettrace( pos + ( 0, 0, 60 ), pos - ( 0, 0, 120 ), 0, undefined );
    if ( trace["fraction"] >= 1 )
        return undefined;
    ground = trace["position"];
    // Checked from just above the floor: in a tunnel, a player standing a few
    // units higher would already be inside the ceiling
    if ( !br_checkground( ground, 6, 6 ) )
        return undefined;
    return ground;
}

// Can a player stand on this ground? The player's hull is dropped on it twice,
// from "fit" and "drop" units above.
br_checkground( ground, fit, drop )
{
    // Kill volumes (water, out of bounds)
    br_inithazards();
    // Not only the spot itself: from a point on the edge of a slope a player
    // slides down into a kill volume (Raid (3840, 2020, -120)). br_nearhazard
    // probes around and below the spot as well.
    if ( br_nearhazard( ground ) )
        return 0;
    // Does a standing player fit?
    test = playerphysicstrace( ground + ( 0, 0, fit ), ground + ( 0, 0, 1 ) );
    if ( distance( test, ground + ( 0, 0, 1 ) ) > 1 )
        return 0;
    // Does the player stand on it? The bullet trace also stops on surfaces a
    // player falls through (water, foliage, grates). Drop the player hull from
    // just above: it must stop on the same ground.
    land = playerphysicstrace( ground + ( 0, 0, drop ), ground - ( 0, 0, 120 ) );
    return land[2] >= ground[2] - 12;
}

// The map's kill volumes and the entity that probes them (br_nearhazard)
br_inithazards()
{
    if ( isdefined( level.br_hurttriggers ) )
        return;
    level.br_hurttriggers = getentarray( "trigger_hurt", "classname" );
    level.br_testent = spawn( "script_origin", level.br_center );
}

// Ground where a player can actually walk to, at this exact spot and on the floor
// pos is on (loot). br_floorpos alone accepts ledges outside the play area. Require
// a path node (the bots' navigation mesh only covers playable ground) close by
// and at the same height. Unlike br_walkablepos, the point is not moved to the
// node.
br_reachablepos( pos )
{
    ground = br_floorpos( pos );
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
        if ( br_clearwalk( n.origin, ground ) && br_nodeconnected( n ) )
        {
            // The point itself too: it can be down a ledge at the edge of the map
            if ( br_connected( ground ) )
                return ground;
            return undefined;
        }
    }
    return undefined;
}

// Can a standing player go from one point to the other in a straight line? At the
// height of a step, or lower where the ceiling leaves no room for that.
br_clearwalk( from, to )
{
    foreach ( h in strtok( "18 4", " " ) )
    {
        up = ( 0, 0, int( h ) );
        if ( distance( playerphysicstrace( from + up, to + up ), to + up ) < 2 )
            return 1;
    }
    return 0;
}

// How much of the way from one point to the other is free of walls (1: all of it).
// The floor is not a wall, and neither are the items lying around, which stop
// bullettrace but not sighttracepassed.
br_wallfree( from, to, ignore )
{
    trace = bullettrace( from, to, 0, ignore );
    if ( trace["fraction"] >= 1 || trace["normal"][2] > 0.6 )
        return 1;
    if ( isdefined( trace["entity"] ) && isdefined( trace["entity"].br_type ) )
        return sighttracepassed( from, to, 0, ignore );
    return trace["fraction"];
}

// Can the longest weapon lie here in some direction without going through a wall?
br_roomforitem( pos )
{
    pos = pos + ( 0, 0, 10 );
    for ( yaw = 0; yaw < 180; yaw = yaw + 45 )
    {
        end = anglestoforward( ( 0, yaw, 0 ) ) * 27;
        if ( br_wallfree( pos, pos + end ) >= 1 && br_wallfree( pos, pos - end ) >= 1 )
            return 1;
    }
    return 0;
}

// Floor "dist" units to a random side of pos, for an item next to another one: with no
// wall in between, in sight of a player standing on pos and not on top of another
// item. pos itself if no side will do.
br_sidepos( pos, dist )
{
    up = ( 0, 0, 12 );
    start = randomint( 360 );
    for ( i = 0; i < 8; i++ )
    {
        dir = anglestoforward( ( 0, start + i * 45, 0 ) );
        // 15 more: the item has a size too
        if ( br_wallfree( pos + up, pos + up + dir * ( dist + 15 ) ) < 1 )
            continue;
        side = pos + dir * dist;
        trace = bullettrace( side + ( 0, 0, 18 ), side - ( 0, 0, 18 ), 0, undefined );
        if ( trace["fraction"] >= 1 || trace["fraction"] <= 0 )
            continue;
        side = trace["position"];
        if ( br_itemnear( side, 24 ) || !sighttracepassed( pos + ( 0, 0, 60 ), side + ( 0, 0, 5 ), 0, undefined ) )
            continue;
        return side;
    }
    return pos;
}

br_itemnear( pos, dist )
{
    foreach ( item in level.br_items )
    {
        if ( isdefined( item ) && distance( item.origin, pos ) < dist )
            return 1;
    }
    return 0;
}

// Where a player who clicks on the map lands: the very point if it is open to the sky
// and can be walked to, else the nearest node that is
br_deploypos( pos )
{
    ground = br_groundpos( pos );
    if ( isdefined( ground ) )
    {
        exact = br_reachablepos( ground );
        if ( isdefined( exact ) && abs( exact[2] - ground[2] ) < 12 )
            return exact;
    }
    return br_walkablepos( pos );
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

// Where somebody at "from" can walk to, on any floor, to get inside a circle: well inside
// it, on their side and preferably at their height. With no floor that far in (a tiny
// circle, or one out of the play area), the closest one to its center. Unlike
// br_walkablepos, a roof over the circle does not matter.
br_floorinside( center, radius, from )
{
    ideal = vectornormalize( ( from[0] - center[0], from[1] - center[1], 0 ) ) * ( radius * 0.4 );
    ideal = ( center[0] + ideal[0], center[1] + ideal[1], from[2] );
    if ( !isdefined( level.br_floors ) || level.br_floors.size == 0 )
    {
        // br_findfloors has not finished
        pos = br_walkablepos( ideal );
        if ( !isdefined( pos ) )
            pos = br_walkablepos( center );
        return pos;
    }
    scores = [];
    foreach ( f in level.br_floors )
    {
        d = distance2d( f, center );
        if ( d < radius * 0.5 )
            scores[scores.size] = distance( f, ideal );
        else
            scores[scores.size] = 100000 + d;
    }
    first = undefined;
    for ( t = 0; t < 8 && t < scores.size; t++ )
    {
        best = 0;
        for ( i = 1; i < scores.size; i++ )
        {
            if ( scores[i] < scores[best] )
                best = i;
        }
        node = level.br_floors[best];
        if ( !isdefined( first ) )
            first = node;
        // Next to a kill volume, or no path from here: try the next one
        pos = br_floorpos( node );
        if ( isdefined( pos ) && abs( pos[2] - node[2] ) < 48 && findpath( from, pos, undefined, 0, 1 ) )
            return pos;
        scores[best] = 999999;
    }
    // None passed (there is no path from the air, for example). Every floor has a path
    // from the map's spawns, so the best one will do.
    return first;
}

// One of the floors closer than "radius" to the center, where a player can stand
// and walk to. Undefined if there is none.
br_randomfloor( center, radius, floors )
{
    near = [];
    foreach ( f in floors )
    {
        if ( distance2d( f, center ) < radius )
            near[near.size] = f;
    }
    for ( left = near.size; left > 0; left-- )
    {
        k = randomint( left );
        if ( isdefined( br_reachablepos( near[k] ) ) )
            return near[k];
        near[k] = near[left - 1];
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
