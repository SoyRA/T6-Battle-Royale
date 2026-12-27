// =====================================================================
//  Battle Royale T6 - Damage, death, winner and end of match
//  Module of scripts/mp/_br.gsc (not run on its own: _br.gsc includes it)
// =====================================================================
#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;
#include scripts\mp\_br;
#include scripts\mp\br\br_data;
#include scripts\mp\br\br_map;
#include scripts\mp\br\br_flow;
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
//  DAMAGE / DEATH / END
// =====================================================================
br_onplayerdamage( einflictor, eattacker, idamage, idflags, smeansofdeath, sweapon, vpoint, vdir, shitloc, psoffsettime )
{
    // br_dmgtest (br_tests.gsc): the test bots log every hit and take no damage
    if ( isdefined( self.br_dmgtest ) )
        return br_dmgtestrecord( einflictor, eattacker, idamage, smeansofdeath, sweapon, shitloc );

    if ( !isdefined( self.br_state ) || self.br_state != "alive" || level.br_gameover )
        return 0;

    if ( level.br_orig_onplayerdamage != maps\mp\gametypes\_globallogic::blank )
    {
        mod = [[ level.br_orig_onplayerdamage ]]( einflictor, eattacker, idamage, idflags, smeansofdeath, sweapon, vpoint, vdir, shitloc, psoffsettime );
        if ( isdefined( mod ) )
            idamage = mod;
    }

    if ( isdefined( self.br_stormdamage ) )
        return idamage;

    // br_hazardtest (br_tests.gsc): log what hurts the bot and keep it alive
    if ( isdefined( self.br_hazardtest ) )
    {
        cls = "none";
        if ( isdefined( eattacker ) && isdefined( eattacker.classname ) )
            cls = eattacker.classname;
        br_log( "hazard;" + self.br_hazardtest + ";" + self.origin + ";by=" + cls + ";mod=" + smeansofdeath + ";dmg=" + idamage );
        return 0;
    }

    if ( smeansofdeath == "MOD_FALLING" )
        return idamage;

    // Reduced damage: longer fights
    idamage = self br_reducedamage( einflictor, eattacker, idamage, smeansofdeath, sweapon );

    // Armor absorbs 75%
    if ( self.br_armor > 0 )
    {
        absorbed = int( idamage * 0.75 );
        if ( absorbed > self.br_armor )
            absorbed = self.br_armor;
        self.br_armor = self.br_armor - absorbed;
        idamage = idamage - absorbed;
        if ( self.br_armor <= 0 )
        {
            self playlocalsound( "wpn_riotshield_destroy" );
            if ( isdefined( eattacker ) && isplayer( eattacker ) && eattacker != self )
                eattacker playlocalsound( "wpn_riotshield_destroy" );
        }
        if ( idamage < 1 )
            idamage = 1;
    }

    // br_dmgtest 2 (br_tests.gsc): count the shots, and note the kill instead of dying
    if ( isdefined( self.br_killtest ) )
        return br_killtestrecord( idamage, shitloc );

    return idamage;
}

// Reduced damage of a hit (tables in br_data::br_initdamage). idamage comes from
// the game with distance, body part and perks already applied.
br_reducedamage( einflictor, eattacker, idamage, smeansofdeath, sweapon )
{
    if ( smeansofdeath == "MOD_MELEE" )
        return level.br_meleedamage;
    if ( sweapon == "hatchet_mp" && smeansofdeath == "MOD_IMPACT" )
        return level.br_hatchetdamage;
    if ( isdefined( level.br_explosives[sweapon] ) && smeansofdeath != "MOD_IMPACT" )
    {
        // The game's centre..edge (linear with distance) onto ours
        e = level.br_explosives[sweapon];
        flak = self hasperk( "specialty_flakjacket" ) && !( isdefined( einflictor ) && self maps\mp\gametypes\_class::grenadestuck( einflictor ) );
        raw = idamage;
        if ( flak )
            raw = idamage / level.br_flakscale;
        c = level.br_explosivecenter;
        edge = level.br_explosiveedge;
        if ( raw >= e.edge )
            out = edge + ( raw - e.edge ) * ( c - edge ) / ( e.center - e.edge );
        else
            out = raw * edge / e.edge;   // partly covered: below the edge value
        if ( out > c )
            out = c;
        // Never more than the game: semtex and claymore end at 50 there
        if ( out > raw )
            out = raw;
        if ( flak )
            out = out * level.br_flakscale;
        return br_dmgint( out );
    }
    if ( smeansofdeath == "MOD_PISTOL_BULLET" || smeansofdeath == "MOD_RIFLE_BULLET" || smeansofdeath == "MOD_HEAD_SHOT" )
    {
        base = br_weaponbase( sweapon );
        if ( isdefined( level.br_dmgfactor[base] ) )
            return br_dmgint( idamage * level.br_dmgfactor[base][br_attackerrarity( eattacker, sweapon )] * getdvarfloat( "br_dmgscale" ) );
    }
    return idamage;
}

br_dmgint( x )
{
    n = int( x + 0.5 );
    if ( n < 1 )
        n = 1;
    return n;
}

// Rarity of the gun that hit: 0 (common) if it is not known
br_attackerrarity( attacker, sweapon )
{
    if ( isdefined( attacker ) && isplayer( attacker ) && isdefined( attacker.br_rarity ) && isdefined( attacker.br_rarity[sweapon] ) )
        return attacker.br_rarity[sweapon];
    return 0;
}

br_onplayerkilled( einflictor, attacker, idamage, smeansofdeath, sweapon, vdir, shitloc, psoffsettime, deathanimduration )
{
    if ( isdefined( level.br_orig_onplayerkilled ) )
        self thread [[ level.br_orig_onplayerkilled ]]( einflictor, attacker, idamage, smeansofdeath, sweapon, vdir, shitloc, psoffsettime, deathanimduration );

    // Died before landing: out of the match, with no place and nothing to drop
    if ( isdefined( self.br_state ) && ( self.br_state == "lobby" || self.br_state == "deploying" ) )
    {
        br_log( "killed;" + self.name + ";before landing;state=" + self.br_state );
        self.br_state = "dead";
        self br_leavelobby();
        self br_hideplayerhud();
        br_checkwinner();
        return;
    }
    if ( !isdefined( self.br_state ) || self.br_state != "alive" )
        return;

    self.br_state = "dead";
    attackername = "world";
    if ( isdefined( attacker ) && isplayer( attacker ) )
    {
        attackername = attacker.name;
        if ( attacker != self )
        {
            if ( !isdefined( attacker.br_kills ) )
                attacker.br_kills = 0;
            attacker.br_kills++;
            attacker br_sendkills();
            br_sendkilllist();
        }
    }
    br_log( "killed;" + self.name + ";by=" + attackername + ";mod=" + smeansofdeath + ";alive=" + ( level.br_alive.size - 1 ) );
    self br_dropeverything();
    self br_hideplayerhud();

    rank = level.br_alive.size;
    self.br_place = rank;
    arrayremovevalue( level.br_alive, self );
    br_updatealivecount();

    // No placement or "spectating" text on death, on purpose. The place still
    // goes to the end screen (br_place).
    bystorm = !( isdefined( attacker ) && isplayer( attacker ) ) && isdefined( self.br_lastdmgstorm ) && gettime() - self.br_lastdmgstorm < 1500;
    // Only storm deaths get our line: br_obituary suppresses the game's one for
    // them. Any other death already has the game's kill feed line (killer,
    // weapon, victim), and the alive count is on the HUD.
    if ( bystorm )
    {
        foreach ( p in level.players )
            p iprintln( p br_ptf( "died_in_zone", self.name, level.br_alive.size ) );
    }

    self br_dialog( "mission_fail" );
    self playlocalsound( "mpl_wager_bankrupt" );
    if ( level.br_alive.size == 2 || level.br_alive.size == 3 )
    {
        foreach ( p in level.br_alive )
            p br_dialog( "winning" );
        // Everybody gets the alert, spectators too
        if ( level.br_alive.size == 3 )
            br_alertall( "bang", "alert_left3" );
        else
            br_alertall( "bang", "alert_left2" );
    }
    br_checkwinner();
}

br_ononeleftevent( team )
{
    br_checkwinner();
}

br_ondeadevent( team )
{
    br_checkwinner();
}

br_checkwinner()
{
    if ( level.br_phase != "playing" || level.br_gameover )
        return;
    // Solo test match: do not end it
    if ( level.br_startcount < 2 )
        return;
    if ( level.br_alive.size > 1 )
        return;
    // Somebody who joined late is still on the way down
    foreach ( p in level.players )
    {
        if ( isdefined( p.br_state ) && p.br_state == "deploying" )
            return;
    }

    level.br_gameover = 1;
    level.br_phase = "ended";
    winner = undefined;
    if ( level.br_alive.size == 1 )
        winner = level.br_alive[0];

    if ( isdefined( winner ) )
    {
        winner br_dialog( "mission_success" );
        winner playlocalsound( "mus_victory_st6" );
        br_log( "winner;" + winner.name );
    }
    level thread br_endgame( winner );
}

br_endgame( winner )
{
    br_log( "endgame;winner=" + isdefined( winner ) );
    if ( isdefined( winner ) )
        winner.br_place = 1;
    br_setplacementscores();
    wait 2;
    // Our HUD hides on the same frame as the game's: endgame() sets GAME_ENDED
    // and the LUI panels hide with it
    br_hideallhud();
    thread maps\mp\gametypes\_globallogic::endgame( winner, game["strings"]["enemies_eliminated"] );
}

// Announcer line: key is the alias without the faction prefix
// (vox_<faction>_<key>). The faction comes from the map (game["voice"]).
// game["dialog"] is not used: some of its MP keys (lastalive, new_positions)
// point to aliases that do not exist.
br_dialog( key )
{
    team = self.pers["team"];
    if ( !isdefined( team ) || !isdefined( game["voice"][team] ) )
        team = "allies";
    if ( !isdefined( game["voice"][team] ) )
        return;
    self playlocalsound( game["voice"][team] + key );
}

br_dialogall( key )
{
    br_log( "vox;" + key );
    foreach ( p in level.players )
        p br_dialog( key );
}

// The first three by their place, with a hole where that player has left the server.
// Without a winner, the game's own list.
br_podium()
{
    podium = [];
    foreach ( p in level.players )
    {
        if ( isdefined( p.br_place ) && p.br_place <= 3 )
            podium[p.br_place - 1] = p;
    }
    if ( !isdefined( podium[0] ) )
        return level.placement["all"];
    return podium;
}

// End screen. The game numbers level.placement["all"] in order, so with the 2nd gone
// it would show the 3rd as 2nd. outcomenotify reads the list before its first wait
// (none left once doingnotify is off), so it gets ours only for that moment.
br_outcomenotify( winner, isroundend, endreasontext )
{
    self endon( "disconnect" );
    while ( self.doingnotify )
        wait 0.05;
    all = level.placement["all"];
    level.placement["all"] = br_podium();
    self thread maps\mp\gametypes\_hud_message::outcomenotify( winner, isroundend, endreasontext );
    level.placement["all"] = all;
}

// Replaces _hud_message::updateoutcome: somebody left with the end screen up. The game
// moves everybody below one place up; here only the name of who left goes away.
br_updateoutcome( firsttitle, secondtitle, thirdtitle )
{
    self endon( "disconnect" );
    self endon( "reset_outcome" );
    for ( ;; )
    {
        self waittill( "update_outcome" );
        podium = br_podium();
        if ( isdefined( firsttitle ) && !isdefined( podium[0] ) )
            firsttitle.alpha = 0;
        if ( isdefined( secondtitle ) && !isdefined( podium[1] ) )
            secondtitle.alpha = 0;
        if ( isdefined( thirdtitle ) && !isdefined( podium[2] ) )
            thirdtitle.alpha = 0;
    }
}

// Replaces _hud_message::isintop, only used by outcomenotify to pick
// VICTORY (top 3 in FFA) or DEFEAT. In the battle royale only 1st wins:
// level.placement["all"] follows br_setplacementscores, so [0] is the winner.
br_isintop( players, topn )
{
    return isdefined( players[0] ) && self == players[0];
}

// BO2's FFA lists 1st/2nd/3rd by points, which come from kills, so a player who
// died early could end up 2nd. Here the points (pointstowin) are the battle
// royale placement: 1st = br_startcount, last = 1. The players still alive share
// the top value; late joiners and the lobby get 0.
br_placementscore()
{
    if ( isdefined( self.br_place ) )
        return level.br_startcount - self.br_place + 1;
    if ( isdefined( self.br_state ) && self.br_state == "alive" )
        return level.br_startcount;
    return 0;
}

// FFA placement (1st/2nd/3rd and the scoreboard order) sorts by pointstowin,
// the scoreboard's points column, not by score. Set it directly:
// setpointstowin() would also check the score limit. Called with every alive
// count change (start, deaths, disconnects), so the TAB scoreboard is sorted by
// placement during the match too; it overwrites the +1 a kill gives in dm.gsc.
br_refreshplacement()
{
    line = "";
    foreach ( p in level.players )
    {
        score = p br_placementscore();
        p.pers["pointstowin"] = score;
        p.pointstowin = score;
        line = line + ";" + p.name + "=" + score;
    }
    if ( level.br_startcount > 0 )
        br_log( "pts" + line );
    br_sendplaces();
}

br_setplacementscores()
{
    br_refreshplacement();
    foreach ( p in level.players )
    {
        // Who joined with the match already going has no place
        place = "none";
        if ( isdefined( p.br_place ) )
            place = p.br_place;
        br_log( "place;" + p.name + ";place=" + place + ";score=" + p.pointstowin );
    }
    // Same sort the end screen uses: log its top 3 to check the order
    maps\mp\gametypes\_globallogic::updateplacement();
    top = "";
    for ( i = 0; i < level.placement["all"].size && i < 3; i++ )
        top = top + ";" + level.placement["all"][i].name;
    br_log( "endscreen" + top );
}

// Replacement of maps\mp\gametypes\_globallogic_player::playerkilled_obituary
// (set in _br.gsc). A storm death gets no line from the game (it would be
// a generic error text); br_onplayerkilled prints "<name> died in the storm" to
// everyone instead. Any other death: what BO2's function does in free-for-all.
br_obituary( attacker, einflictor, sweapon, smeansofdeath )
{
    if ( isdefined( self.br_stormdamage ) )
    {
        br_log( "obituary;storm;" + self.name );
        return;
    }
    if ( !isplayer( attacker ) || self isenemyplayer( attacker ) == 0 || isdefined( sweapon ) && maps\mp\killstreaks\_killstreaks::iskillstreakweapon( sweapon ) )
    {
        level notify( "reset_obituary_count" );
        level.lastobituaryplayercount = 0;
        level.lastobituaryplayer = undefined;
    }
    else
    {
        if ( isdefined( level.lastobituaryplayer ) && level.lastobituaryplayer == attacker )
            level.lastobituaryplayercount++;
        else
        {
            level notify( "reset_obituary_count" );
            level.lastobituaryplayer = attacker;
            level.lastobituaryplayercount = 1;
        }
        level thread maps\mp\_scoreevents::decrementlastobituaryplayercountafterfade();
        if ( level.lastobituaryplayercount >= 4 )
        {
            level notify( "reset_obituary_count" );
            level.lastobituaryplayercount = 0;
            level.lastobituaryplayer = undefined;
            self thread maps\mp\_scoreevents::uninterruptedobitfeedkills( attacker, sweapon );
        }
    }
    overrideentitycamera = maps\mp\killstreaks\_killstreaks::shouldoverrideentitycameraindemo( attacker, sweapon );
    obituary( self, attacker, sweapon, smeansofdeath );
    maps\mp\_demo::bookmark( "kill", gettime(), self, attacker, 0, einflictor, overrideentitycamera );
}
