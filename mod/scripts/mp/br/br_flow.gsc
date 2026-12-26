// =====================================================================
//  Battle Royale T6 - Flow: lobby, deploy selector, deploy, match start
//  Module of scripts/mp/_br.gsc (not run on its own: _br.gsc includes it)
// =====================================================================
#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;
#include scripts\mp\_br;
#include scripts\mp\br\br_data;
#include scripts\mp\br\br_map;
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
//  FLOW: lobby -> deploy -> playing
// =====================================================================
br_graceperiod()
{
    // Keeps the grace period (players can still join) until the deploy
    while ( level.br_phase == "lobby" )
        wait 0.5;
    wait 5;
}

// Teams mean nothing in Free-for-All, but changing team kills the player, and
// the native spawnbot command asks for a random one just after each bot spawns:
// about half of the bots died. The rule allowInGameTeamChange does not prevent
// it in a private match, so whoever already has a team keeps it.
br_autoassign( comingfrommenu )
{
    if ( self br_hasteam() )
        self maps\mp\gametypes\_globallogic_ui::closemenus();
    else
        self [[ level.br_orig_autoassign ]]( comingfrommenu );
}

br_teammenu( team )
{
    if ( self br_hasteam() )
        self maps\mp\gametypes\_globallogic_ui::closemenus();
    else
        self [[ level.br_orig_teammenu ]]( team );
}

// Players join as "spectator" until the game gives them a team
br_hasteam()
{
    return isdefined( self.pers["team"] ) && self.pers["team"] != "spectator";
}

br_lobbyflow()
{
    level endon( "game_ended" );
    level waittill( "prematch_over" );
    // Marked here, not by the players: after a map_restart nobody may be
    // connected when the prematch ends, and whoever joins later would wait for
    // a "prematch_over" that has already gone (and never see the deploy map)
    level.br_prematchdone = 1;

    br_setstormlabel( "choose_deploy" );
    remaining = level.br_lobbytime;
    if ( remaining > 0 )
        br_setzonetimer( remaining, 1 );
    while ( remaining > 0 || br_countlobbyplayers() < level.br_minplayers )
    {
        if ( isdefined( level.br_forcestart ) )
            break;
        wait 1;
        if ( remaining > 0 )
            remaining--;
        if ( remaining == 0 && br_countlobbyplayers() < level.br_minplayers )
        {
            br_setstormlabel( "waiting_players" );
            br_setzonetimer( 0, 0 );
        }
    }

    level.br_phase = "deploy";
    foreach ( p in level.players )
        p.br_place = undefined;
    br_log( "deploy; players=" + br_countlobbyplayers() );
    // Reserve every point a player picked on the map first, so the random
    // points (bots and players who did not pick) land away from them
    level.br_deployused = [];
    foreach ( p in level.players )
    {
        if ( isdefined( p.br_state ) && p.br_state == "lobby" && isdefined( p.br_spawnpos ) )
            level.br_deployused[level.br_deployused.size] = p.br_spawnpos;
    }
    foreach ( p in level.players )
    {
        if ( isdefined( p.br_state ) && p.br_state == "lobby" )
            p thread br_deploy();
    }
    wait 5.5;
    level.br_phase = "playing";
    br_updatealivecount();
    br_dialogall( "generic_boost" );
    level thread br_stormflow();
    br_testsplaying();
    // Somebody may have left or died on the way down
    br_checkwinner();
}

br_countlobbyplayers()
{
    n = 0;
    foreach ( p in level.players )
    {
        if ( isdefined( p.br_state ) && p.br_state == "lobby" )
            n++;
    }
    return n;
}

br_onplayerconnect()
{
    for ( ;; )
    {
        level waittill( "connected", player );
        player.br_state = "none";
        player.br_slots = [];
        player.br_rarity = [];
        player.br_pool = [];
        player.br_pool["ar"] = 0;
        player.br_pool["smg"] = 0;
        player.br_pool["shotgun"] = 0;
        player.br_pool["sniper"] = 0;
        player.br_armor = 0;
        player.br_sticks = 0;
        player.br_perksowned = [];
        player.br_invopen = 0;
        player.br_lethal = undefined;
        player.br_tactical = undefined;
        player thread br_onplayerspawned();
        player thread br_onplayerdisconnect();
        player thread br_detectlang();
        player thread br_clientdev();
        player br_createlanghud();
    }
}

br_onplayerdisconnect()
{
    for ( ;; )
    {
        // Remember the marks: after "disconnect" self can no longer be read
        own = self.br_spawnobj;
        shared = self.br_sharedobj;
        msg = self waittill_any_return( "disconnect", "br_spawnobj_changed" );
        // Undefined when the player dies: waittill_any_return ends there
        if ( isdefined( msg ) && msg == "disconnect" )
            break;
    }
    if ( isdefined( own ) )
        br_releaseobjective( own );
    if ( isdefined( shared ) )
        br_releaseobjective( shared );
    arrayremovevalue( level.br_alive, self );
    br_updatealivecount();
    br_checkwinner();
}

br_onplayerspawned()
{
    self endon( "disconnect" );
    for ( ;; )
    {
        self waittill( "spawned_player" );
        if ( !isdefined( self.br_hud_created ) )
            self br_createplayerhud();

        if ( level.br_phase == "lobby" )
        {
            self.br_state = "lobby";
            self thread br_lobbyplayer();
        }
        else if ( level.br_phase == "deploy" )
        {
            self.br_state = "lobby";
            self thread br_deploy();
        }
        else
        {
            // Joined late: spectator
            self.br_state = "dead";
            self br_setspectatetext( "late_spectating" );
        }
    }
}

br_givecustomloadout( takeallweapons, alreadyspawned )
{
    self maps\mp\gametypes\_wager::setupblankrandomplayer( 1, 1, "knife_mp" );
    self giveweapon( "knife_mp" );
    self.br_slots = [];
    self.br_lethal = undefined;
    self.br_tactical = undefined;
    return undefined;
}

br_lobbyplayer()
{
    self endon( "disconnect" );
    self endon( "br_deploying" );
    self freezecontrols( 1 );
    self disableweapons();
    self enableinvulnerability();
    self.br_spawnpos = undefined;

    if ( !isdefined( level.br_prematchdone ) )
        level waittill( "prematch_over" );
    wait 0.5;
    br_log( "lobby;ready;" + self.name );
    // The end of the prematch unfreezes everybody, and bots would walk up to the
    // players choosing a point and knife them. Freeze bots again until the deploy.
    if ( self is_bot() )
    {
        self freezecontrols( 1 );
        return;
    }

    // Map point selector. It stays open until the deploy, without closing and
    // reopening after each click: every valid click moves the marker (objective).
    self thread br_selectorwatch();
    for ( ;; )
    {
        self br_beginselector();
        self.selectinglocation = 1;
        for ( ;; )
        {
            self waittill( "confirm_location", location );
            // Closed by br_selectorbitsreader to reopen it: it is open again
            // already; closing it here too would hide the map for about 1 s
            if ( !isdefined( location ) && isdefined( self.br_selreopen ) && gettime() - self.br_selreopen < 500 )
                continue;
            if ( !isdefined( location ) )
                break;
            ground = br_deploypos( location );
            if ( isdefined( ground ) )
            {
                self.br_spawnpos = ground;
                self br_setspawnmarker( ground );
                self playlocalsound( "uin_alert_lockon_start" );
                self br_selectormsg( "ok" );
            }
            else
                self br_selectormsg( "bad" );
        }
        self endlocationselection();
        self.selectinglocation = undefined;
        wait 0.5;
    }
}

// If the scoreboard (TAB) or a menu is open when the selector opens, the client
// never draws the map: the server still takes clicks, but the player sees
// nothing. The client's HUD bits (scr_br_bits, written by br_visibility.lua) do say
// SELECTING_LOCATION after TAB is released, with no map drawn, so that bit
// alone is not enough. The selector is opened again whenever the scoreboard or
// a menu closes while choosing a point, and when SELECTING_LOCATION is missing
// for 1 s with nothing open.
br_selectorwatch()
{
    self endon( "disconnect" );
    self endon( "br_deploying" );
    self thread br_selectorbitsreader();
    for ( ;; )
    {
        self getclientdvar( "scr_br_bits" );
        wait 0.25;
    }
}

br_selectorbitsreader()
{
    self endon( "disconnect" );
    self endon( "br_deploying" );
    last = "";
    missing = 0;
    covered = 0;    // the scoreboard or a menu was open since the last (re)open
    lastreopen = 0;
    for ( ;; )
    {
        self waittill( "get_client_dvar_response", name, value );
        if ( name != "scr_br_bits" )
            continue;
        if ( !isdefined( value ) )
            value = "";
        if ( value != last )
        {
            br_log( "selbits;" + self.name + ";" + value );
            last = value;
        }
        if ( value == "" )
            continue;
        toks = strtok( value, " " );
        if ( isinarray( toks, "SCOREBOARD_OPEN" ) || isinarray( toks, "UI_ACTIVE" ) )
        {
            covered = 1;
            missing = 0;
            continue;
        }
        if ( !isdefined( self.selectinglocation ) )
        {
            missing = 0;
            continue;
        }
        reason = undefined;
        if ( covered )
            reason = "uiclosed";
        else if ( !isinarray( toks, "SELECTING_LOCATION" ) )
        {
            missing++;
            if ( missing >= 4 && gettime() - lastreopen >= 2000 )
                reason = "nobit";
        }
        else
            missing = 0;
        if ( !isdefined( reason ) )
            continue;
        covered = 0;
        missing = 0;
        lastreopen = gettime();
        self.br_selreopen = lastreopen;
        br_log( "selreopen;" + self.name + ";" + reason + ";" + value );
        self endlocationselection();
        wait 0.05;
        self br_beginselector();
    }
}

// The game's plain selector, with a cursor of our own: the HUD writes the text
// (br_deploy.lua), as the ones of the killstreaks bring theirs. br_selector
// "mortar": the mortar team selector, which draws 3 marks.
br_beginselector()
{
    if ( getdvar( "br_selector" ) == "mortar" )
        self beginlocationmortarselection( "map_mortar_selector", 800 );
    else
        self beginlocationselection( "br_deploy_cursor", 1500 );
}

// Selector message without flooding the chat: only if the result changed or 3 s passed
br_selectormsg( kind )
{
    now = gettime();
    if ( isdefined( self.br_lastselmsg ) && self.br_lastselmsg == kind && now - self.br_lastselmsgtime < 3000 )
        return;
    self.br_lastselmsg = kind;
    self.br_lastselmsgtime = now;
    if ( kind == "ok" )
        self iprintln( self br_pt( "deploy_chosen" ) );
    else
        self iprintln( self br_pt( "deploy_invalid" ) );
}

// Marks of the chosen point, objectives of the compass and the map: one that only this
// player sees, and another one, with a different icon, that only the rest see
// (br_showmarks). The game has 32 objectives, not enough for two each with more than 16
// players choosing: a player's own mark comes first.
br_setspawnmarker( pos )
{
    if ( !isdefined( self.br_spawnobj ) )
    {
        if ( br_objectivesfree() <= 0 )
            br_freesharedmark();
        self.br_spawnobj = maps\mp\gametypes\_gameobjects::getnextobjid();
        objective_add( self.br_spawnobj, "active", pos );
        objective_icon( self.br_spawnobj, "br_deploy_pin" );
        objective_setinvisibletoall( self.br_spawnobj );
        objective_setvisibletoplayer( self.br_spawnobj, self );
        self notify( "br_spawnobj_changed" );
    }
    else
        objective_position( self.br_spawnobj, pos );

    if ( isdefined( self.br_sharedobj ) )
        objective_position( self.br_sharedobj, pos );
    else if ( level.br_showmarks && br_objectivesfree() > 0 )
    {
        self.br_sharedobj = maps\mp\gametypes\_gameobjects::getnextobjid();
        objective_add( self.br_sharedobj, "active", pos );
        objective_icon( self.br_sharedobj, "br_hud_person" );
        objective_setinvisibletoplayer( self.br_sharedobj, self );
        self notify( "br_spawnobj_changed" );
    }
}

br_clearspawnmarker()
{
    if ( !isdefined( self.br_spawnobj ) )
        return;
    br_releaseobjective( self.br_spawnobj );
    self.br_spawnobj = undefined;
    self br_clearsharedmark();
    self notify( "br_spawnobj_changed" );
}

br_clearsharedmark()
{
    if ( isdefined( self.br_sharedobj ) )
        br_releaseobjective( self.br_sharedobj );
    self.br_sharedobj = undefined;
}

// Takes the shared mark from somebody, to have an objective for another player's own one
br_freesharedmark()
{
    foreach ( p in level.players )
    {
        if ( isdefined( p.br_sharedobj ) )
        {
            p br_clearsharedmark();
            p notify( "br_spawnobj_changed" );
            return;
        }
    }
}

br_releaseobjective( id )
{
    objective_delete( id );
    maps\mp\gametypes\_gameobjects::releaseobjid( id );
}

// Past the last one, getnextobjid() gives the same objective to everybody
br_objectivesfree()
{
    return 32 - level.numgametypereservedobjectives + level.releasedobjectives.size;
}

// Closes the deploy map and ends the lobby threads of the player
br_leavelobby()
{
    self notify( "br_deploying" );
    if ( isdefined( self.selectinglocation ) )
    {
        self endlocationselection();
        self.selectinglocation = undefined;
    }
    self br_clearspawnmarker();
}

br_deploy()
{
    self endon( "disconnect" );
    self br_leavelobby();

    pos = self.br_spawnpos;
    if ( !isdefined( pos ) )
        pos = br_randomdeploypos();

    self.br_state = "deploying";
    level.br_startcount++;
    mover = spawn( "script_model", pos + ( 0, 0, 1200 ) );
    mover setmodel( "tag_origin" );
    self setorigin( mover.origin );
    self setplayerangles( ( 0, randomint( 360 ), 0 ) );
    self playerlinkto( mover );
    self freezecontrols( 0 );
    mover moveto( pos + ( 0, 0, 5 ), 5, 0.5, 1.5 );
    wait 5.05;
    self unlink();
    mover delete();
    // Died on the way down (br_onplayerkilled): do not count a spectator as alive
    if ( self.br_state != "deploying" )
        return;

    self disableinvulnerability();
    self enableweapons();
    self.health = level.br_maxhealth;
    self.maxhealth = level.br_maxhealth;
    self.br_state = "alive";
    level.br_alive[level.br_alive.size] = self;
    br_log( "deployed;" + self.name + ";" + self.origin );
    br_updatealivecount();
    self thread br_usablesloop();
    self thread br_healloop();
    if ( !self is_bot() )
        self thread br_inventoryloop();
    self thread br_stormplayerloop();
    testing = self br_testsdeployed();
    if ( self is_bot() && !testing )
        self thread br_botthink();
}
