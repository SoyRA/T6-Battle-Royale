// =====================================================================
//  Battle Royale T6 - Zone (storm): phases, smoke wall, damage outside the zone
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
//  STORM / CIRCLE
// =====================================================================
br_stormflow()
{
    level endon( "game_ended" );
    radii = br_zoneradii();
    level.br_stormcenter = level.br_center;
    level.br_stormradius = level.br_startradius;
    level.br_stormphase = 0;
    level.br_stormdmg = [];
    level.br_stormdmg[0] = 1;
    level.br_stormdmg[1] = 1;
    level.br_stormdmg[2] = 2;
    level.br_stormdmg[3] = 4;
    level.br_stormdmg[4] = 7;
    level.br_stormdmg[5] = 10;
    br_updatestormfx();
    level thread br_stormfxrefresh();

    waittime = level.br_firstwait;
    shrinktime = level.br_shrinktime;
    for ( i = 1; i < radii.size; i++ )
    {
        if ( level.br_gameover )
            return;
        level.br_stormphase = i;
        nextradius = level.br_startradius * radii[i];
        nextcenter = br_nextzone( level.br_stormcenter, level.br_stormradius, nextradius, level.br_floors );
        br_log( "storm;phase=" + i + ";radius=" + int( level.br_stormradius ) + ";wait=" + waittime + ";shrink=" + shrinktime + ";next=" + nextcenter );
        level.br_stormnextcenter = nextcenter;      // read by the bots (br_bots)
        level.br_stormnextradius = nextradius;
        br_setzonemap( 1, waittime, level.br_stormcenter, level.br_stormradius, nextcenter, nextradius );

        br_setstormlabel( "zone_closes_in" );
        br_setzonetimer( waittime, 1 );
        br_stormwait( waittime );

        br_dialogall( "timesup" );
        br_soundall( "mpl_minimap_beep" );
        br_alertall( "warn", "alert_zone" );
        br_setstormlabel( "zone_closing" );
        br_setzonetimer( shrinktime, 2 );
        br_setzonemap( 2, shrinktime, level.br_stormcenter, level.br_stormradius, nextcenter, nextradius );

        startcenter = level.br_stormcenter;
        startradius = level.br_stormradius;
        steps = int( shrinktime );
        if ( steps < 1 )
            steps = 1;
        for ( s = 1; s <= steps; s++ )
        {
            frac = s / steps;
            level.br_stormcenter = startcenter + ( nextcenter - startcenter ) * frac;
            level.br_stormradius = startradius + ( nextradius - startradius ) * frac;
            if ( s % 2 == 0 || s == steps )
                br_updatestormfx();
            wait 1;
        }

        // Supply drops: one always after the first shrink (many matches do not
        // get much further), and a 50% chance of another after the third
        if ( i == 1 || ( i == 3 && randomint( 2 ) == 1 ) )
            level thread br_airdrop();

        waittime = int( waittime * level.br_stormscalar );
        if ( waittime < 10 )
            waittime = 10;
        shrinktime = int( shrinktime * level.br_stormscalar );
        if ( shrinktime < 10 )
            shrinktime = 10;
    }
    br_setzonemap( 3, 0, level.br_stormcenter, 0, level.br_stormcenter, 0 );
    br_setstormlabel( "zone_closed" );
    br_setzonetimer( 0, 0 );
}

// Radius of the circle of each phase, as a part of level.br_startradius
br_zoneradii()
{
    radii = [];
    radii[0] = 1.0;
    radii[1] = 0.65;
    radii[2] = 0.42;
    radii[3] = 0.25;
    radii[4] = 0.12;
    radii[5] = 0.0;
    return radii;
}

// Center of the next circle, always whole inside the current one. It is random, but with
// floor a player can walk on ("floors", see br_findfloors) well inside, so the zone never
// closes out of the play area. The last one (radius 0) is one of those floors.
br_nextzone( center, radius, nextradius, floors )
{
    maxoff = radius - nextradius;
    for ( t = 0; t < 10; t++ )
    {
        off = anglestoforward( ( 0, randomint( 360 ), 0 ) ) * randomfloat( maxoff );
        next = center + ( off[0], off[1], 0 );
        // Without the floors (br_findfloors has not finished) any place will do
        if ( !isdefined( floors ) || floors.size == 0 )
            return next;
        if ( nextradius <= 0 )
            break;
        if ( isdefined( br_randomfloor( next, nextradius * 0.5, floors ) ) )
            return next;
    }
    // Towards a floor of the current circle, as far as the next one can move. If that is
    // not enough to center it there, the floor still ends up inside.
    floor = br_randomfloor( center, radius, floors );
    if ( !isdefined( floor ) )
        return next;
    off = ( floor[0] - center[0], floor[1] - center[1], 0 );
    if ( length( off ) > maxoff )
        off = vectornormalize( off ) * maxoff;
    return center + off;
}

// Waits until the zone starts closing, beeping once a second in the last
// br_stormbeeps seconds
br_stormwait( waittime )
{
    beeps = level.br_stormbeeps;
    if ( beeps > waittime )
        beeps = int( waittime );
    if ( waittime - beeps > 0 )
        wait( waittime - beeps );
    for ( b = 0; b < beeps; b++ )
    {
        if ( level.br_gameover )
            return;
        br_soundall( "uin_timer" );
        wait 1;
    }
}

br_soundall( alias )
{
    br_log( "sound;" + alias );
    foreach ( p in level.players )
        p playlocalsound( alias );
}

// The edge smoke is a one-shot effect that fades after a few seconds. While the
// zone is not moving, trigger it again so the edge stays visible.
br_stormfxrefresh()
{
    for ( ;; )
    {
        // Checked every second and triggered 4 s after the last time: any longer
        // and there are gaps without smoke
        wait 1;
        if ( level.br_gameover )
            return;
        if ( !isdefined( level.br_wallfx ) )
            continue;
        if ( isdefined( level.br_wallfxtime ) && gettime() - level.br_wallfxtime < 4000 )
            continue;
        foreach ( fx in level.br_wallfx )
            triggerfx( fx );
        level.br_wallfxtime = gettime();
    }
}

br_updatestormfx()
{
    level.br_wallfxtime = gettime();
    if ( isdefined( level.br_wallfx ) )
    {
        foreach ( fx in level.br_wallfx )
            fx delete();
    }
    level.br_wallfx = [];
    foreach ( pos in br_smokepoints( level.br_stormcenter, level.br_stormradius, level.br_floors ) )
    {
        fx = spawnfx( level.br_fx["wall"], pos );
        triggerfx( fx );
        level.br_wallfx[level.br_wallfx.size] = fx;
    }
}

// Where the smoke of a zone edge goes, 64 points at most: first every floor a player can
// walk on ("floors", see br_findfloors), under a roof or not, and with what is left the
// rest of the circle as seen from the sky (out of the play area, and roofs with no smoke
// under them).
br_smokepoints( center, radius, floors )
{
    points = [];
    if ( radius < 50 )
        return points;
    if ( isdefined( floors ) )
    {
        spots = br_smokefloors( center, radius, floors );
        // One point every ~90 units of edge (150 looks patchy), fewer if there are too many
        gap = 90;
        points = br_smokespread( spots, gap );
        while ( points.size > 64 )
        {
            gap = gap * 1.15;
            points = br_smokespread( spots, gap );
        }
    }

    count = int( 6.2832 * radius / 90 );
    if ( count < 12 )
        count = 12;
    step = 360 / count;
    sky = [];
    for ( i = 0; i < count; i++ )
    {
        pos = center + anglestoforward( ( 0, step * i, 0 ) ) * radius;
        // On the real ground at that point: a fixed height would leave it buried
        // or floating depending on the area
        trace = bullettrace( ( pos[0], pos[1], level.br_maxspawnz + 600 ), ( pos[0], pos[1], level.br_wallz - 300 ), 0, undefined );
        if ( trace["fraction"] < 1 )
            pos = trace["position"];
        else
            pos = ( pos[0], pos[1], level.br_wallz );
        if ( !br_smokenear( points, pos, 90 ) && !br_smokebelow( points, pos, 150 ) )
            sky[sky.size] = pos;
    }
    left = 64 - points.size;
    if ( left > sky.size )
        left = sky.size;
    for ( i = 0; i < left; i++ )
        points[points.size] = sky[int( i * sky.size / left )];
    return points;
}

// The points of the edge next to the given floors, each on its own floor
br_smokefloors( center, radius, floors )
{
    spots = [];
    foreach ( f in floors )
    {
        d = distance2d( f, center );
        if ( d < 1 || abs( d - radius ) > 150 )
            continue;
        k = radius / d;
        edge = ( center[0] + ( f[0] - center[0] ) * k, center[1] + ( f[1] - center[1] ) * k, f[2] );
        // Past a wall it is another place, with its own floors
        if ( br_wallfree( f + ( 0, 0, 40 ), edge + ( 0, 0, 40 ) ) < 1 )
            continue;
        trace = bullettrace( edge + ( 0, 0, 40 ), edge - ( 0, 0, 100 ), 0, undefined );
        if ( trace["fraction"] > 0 && trace["fraction"] < 1 )
            spots[spots.size] = trace["position"];
    }
    return spots;
}

// Leaves out the spots closer than "gap" to another one on the same floor
br_smokespread( spots, gap )
{
    points = [];
    foreach ( s in spots )
    {
        if ( !br_smokenear( points, s, gap ) )
            points[points.size] = s;
    }
    return points;
}

br_smokenear( points, pos, dist )
{
    foreach ( p in points )
    {
        if ( abs( p[2] - pos[2] ) < 96 && distance2d( p, pos ) < dist )
            return 1;
    }
    return 0;
}

// A roof over smoke that is already in the room below needs none of its own
br_smokebelow( points, pos, dist )
{
    foreach ( p in points )
    {
        if ( pos[2] - p[2] >= 96 && distance2d( p, pos ) < dist )
            return 1;
    }
    return 0;
}

br_stormplayerloop()
{
    self endon( "disconnect" );
    self endon( "death" );
    self.br_outside = 0;
    for ( ;; )
    {
        wait 1;
        if ( level.br_gameover )
            return;
        if ( self.br_state != "alive" || !isdefined( level.br_stormradius ) )
            continue;
        d = distance2d( self.origin, level.br_stormcenter ) - level.br_stormradius;
        if ( d > 0 )
        {
            if ( !self.br_outside )
            {
                self.br_outside = 1;
                self.br_hud_stormoverlay.alpha = 0.25;
            }
            // Heartbeat on every storm hit, not only when leaving the zone
            self playlocalsound( "mpl_player_heartbeat" );
            self br_sendoutside( int( d / 39.37 ) );
            // Damage per second by phase (level.br_stormdmg). The engine scales
            // it x1.25 because playermaxhealth is 125.
            dmg = level.br_stormdmg[level.br_stormphase];
            self.br_stormdamage = 1;
            self.br_lastdmgstorm = gettime();
            self br_stormhit( dmg );
            self.br_stormdamage = undefined;
            if ( level.br_debug )
                br_log( "stormdmg;" + self.name + ";dmg=" + dmg + ";health=" + self.health );
        }
        else if ( self.br_outside )
        {
            self.br_outside = 0;
            self.br_hud_stormoverlay.alpha = 0;
            self br_sendoutside( "" );
        }
    }
}

// Applies storm damage, credited to a map trigger_hurt (see br_stormattacker).
// The kill feed line of a storm death is replaced by br_obituary (br_damage.gsc),
// which knows it by self.br_stormdamage.
br_stormhit( dmg )
{
    hazard = br_stormattacker();
    self dodamage( dmg, self.origin, hazard, hazard, "none", "MOD_TRIGGER_HURT", 0, "none" );
}

// Entity credited with storm damage: dodamage() with an undefined attacker plus
// a means of death applies no damage at all. BO2's own map hazards (lava,
// gondola, water) pass the hazard trigger as attacker; do the same with one of
// the map's trigger_hurt entities, or a script_origin if the map has none.
br_stormattacker()
{
    if ( isdefined( level.br_stormhazard ) )
        return level.br_stormhazard;
    triggers = getentarray( "trigger_hurt", "classname" );
    if ( triggers.size > 0 )
        level.br_stormhazard = triggers[0];
    else
        level.br_stormhazard = spawn( "script_origin", level.br_center );
    return level.br_stormhazard;
}
