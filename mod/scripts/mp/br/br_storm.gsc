// =====================================================================
//  Battle Royale T6 - Zone (storm): phases, red wall, damage outside the zone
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
    br_wallset();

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
        level thread br_wallshrink( startcenter, startradius, nextcenter, nextradius, steps );
        for ( s = 1; s <= steps; s++ )
        {
            frac = s / steps;
            level.br_stormcenter = startcenter + ( nextcenter - startcenter ) * frac;
            level.br_stormradius = startradius + ( nextradius - startradius ) * frac;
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

// =====================================================================
//  WALL AT THE EDGE OF THE ZONE
// =====================================================================
// One red sheet around the whole zone. A script cannot change the size of a model, so it is
// part of a very tall funnel, almost upright: going up 9000 units, the circle at the height
// of the ground gets 180 smaller. Then the next model, 180 smaller, takes its place. The
// numbers are the ones of tools/make_wall.py.

// Puts the wall at the current zone, still
br_wallset()
{
    // The circle has its exact size at one height: the average floor
    places = level.br_spawnorigins;
    if ( isdefined( level.br_floors ) && level.br_floors.size > 0 )
        places = level.br_floors;
    sum = 0;
    foreach ( p in places )
        sum += p[2];
    level.br_wallground = level.br_center[2];
    if ( places.size > 0 )
        level.br_wallground = sum / places.size;
    level.br_wallstart = undefined;
    if ( isdefined( level.br_wall ) )
        level.br_wall delete();
    if ( level.br_stormradius > 0 )
        level.br_wall = br_wallnew( level.br_stormcenter, level.br_stormradius, br_wallindex( level.br_stormradius ) );
}

// The model for a radius: number i goes from ( i + 1 ) * 180 down to i * 180
br_wallindex( radius )
{
    i = int( radius / 180 );
    if ( i * 180 >= radius && i > 0 )
        i--;
    if ( i >= level.br_wallcount )
        i = level.br_wallcount - 1;
    return i;
}

br_wallpos( center, radius, i )
{
    return ( center[0], center[1], level.br_wallground + 300 + ( ( i + 1 ) * 180 - radius ) * 50 );
}

br_wallnew( center, radius, i )
{
    wall = spawn( "script_model", br_wallpos( center, radius, i ) );
    wall setmodel( "br_zone_wall_" + i );
    wall notsolid();
    wall.br_index = i;
    return wall;
}

// Closes the wall in "time" seconds, one model after another
br_wallshrink( center, radius, nextcenter, nextradius, time )
{
    level endon( "game_ended" );
    // For br_walledge
    level.br_wallfrom = center;
    level.br_wallfromradius = radius;
    level.br_wallto = nextcenter;
    level.br_walltoradius = nextradius;
    level.br_walltime = time * 1000;
    level.br_wallstart = gettime();
    done = 0;
    while ( done < time && isdefined( level.br_wall ) )
    {
        now = radius + ( nextradius - radius ) * done / time;
        i = br_wallindex( now );
        // Until this model has to give way to the next one, or the end
        until = time;
        if ( i * 180 > nextradius )
            until = int( ( radius - i * 180 ) / ( radius - nextradius ) * time * 20 + 1 ) / 20;
        if ( until > time )
            until = time;
        if ( until - done < 0.05 )
            until = done + 0.05;
        if ( level.br_wall.br_index != i )
        {
            old = level.br_wall;
            level.br_wall = br_wallnew( center + ( nextcenter - center ) * done / time, now, i );
            old delete();
        }
        end = until / time;
        level.br_wall moveto( br_wallpos( center + ( nextcenter - center ) * end, radius + ( nextradius - radius ) * end, i ), until - done );
        wait until - done;
        done = until;
    }
    if ( nextradius <= 0 && isdefined( level.br_wall ) )
        level.br_wall delete();
}

// Center and radius of the wall as it is seen: it moves smoothly, and the zone
// (br_stormcenter, br_stormradius) once a second
br_walledge()
{
    edge = [];
    edge["center"] = level.br_stormcenter;
    edge["radius"] = level.br_stormradius;
    if ( isdefined( level.br_wallstart ) )
    {
        k = ( gettime() - level.br_wallstart ) / level.br_walltime;
        if ( k > 1 )
            k = 1;
        edge["center"] = level.br_wallfrom + ( level.br_wallto - level.br_wallfrom ) * k;
        edge["radius"] = level.br_wallfromradius + ( level.br_walltoradius - level.br_wallfromradius ) * k;
    }
    return edge;
}

// How far out of the wall the player is; negative inside
br_walldist()
{
    edge = br_walledge();
    return distance2d( self.origin, edge["center"] ) - edge["radius"];
}

// =====================================================================
//  OUTSIDE THE ZONE
// =====================================================================
br_stormplayerloop()
{
    self endon( "disconnect" );
    self endon( "death" );
    self.br_outside = 0;
    self.br_stormnexthit = 0;
    for ( ;; )
    {
        self br_stormtick();
        if ( level.br_gameover )
            return;
        if ( self.br_state != "alive" || !isdefined( level.br_stormradius ) )
            continue;
        d = self br_walldist();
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
            self.br_stormnexthit = gettime() + 1000;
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

// Waits for the next check of br_stormplayerloop: a second, or less when the player goes
// through the wall, so that the red screen and the hit come on touching it. Going in and
// out does not hurt more than once a second.
br_stormtick()
{
    end = gettime() + 1000;
    if ( self.br_outside && self.br_stormnexthit < end )
        end = self.br_stormnexthit;
    for ( ;; )
    {
        wait 0.05;
        if ( isdefined( level.br_stormradius ) && self.br_state == "alive" && !level.br_gameover )
        {
            out = self br_walldist() > 0;
            if ( out && !self.br_outside )
            {
                self.br_outside = 1;
                self.br_hud_stormoverlay.alpha = 0.25;
                end = self.br_stormnexthit;
            }
            else if ( !out && self.br_outside )
                return;
        }
        if ( gettime() >= end )
            return;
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
