// =====================================================================
//  Battle Royale T6 - Server HUD and per-player HUD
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
#include scripts\mp\br\br_bots;
#include scripts\mp\br\br_lang;
#include scripts\mp\br\br_rules;
#include scripts\mp\br\br_debug;
#include scripts\mp\br\br_tests;

// =====================================================================
//  HUD
// =====================================================================
br_createserverhud()
{
    // The zone panel is drawn by the client (LUI, br_zonepanel.lua in
    // mod/raw/ui_mp/t6/hud/br). The server only sends each player its data as
    // client dvars (br_hz_*), with the texts already in the player's language.
    level.br_stormlabelkey = "";
    level.br_ztimerseq = 0;
    level.br_ztimermode = 0;    // 0 hidden, 1 white (waiting), 2 red (closing)
    level.br_ztimerms = 0;
    level.br_ztimerstart = 0;
    level.br_hplast = "";
    level.br_hplog = 0;
    level.br_zmseq = 0;
    level.br_zmmode = 0;
    level.br_zmdata = "0 0 0 0 0 0";
    level.br_zmms = 0;
    level.br_zmstart = 0;
    level.br_mapcorners = br_minimapcorners();
    // br_hud_key tells the client's HUD this match's data from the last one's
    // (client dvars outlive the match). The number (server dvar br_hudgen)
    // changes with each map_restart, the random part with each server restart.
    gen = getdvarint( "br_hudgen" ) + 1;
    setdvar( "br_hudgen", gen );
    level.br_hudkey = gen + "_" + randomint( 1000000 );
    level.br_hudsendseq = 0;
    level thread br_hploop();
}

// The zone on the minimap and on the ESC map, drawn by the client (LUI,
// br_zonemap.lua). The client moves the hole by itself while the zone closes, so this
// is sent only when a phase starts or the zone starts closing.
//   br_zm "seq mode ms_left ms_total sx sy sr nx ny nr"
//     mode 0 hidden, 1 waiting (hole = s, line = n), 2 closing (the hole goes
//     from s to n), 3 closed (no hole); s = zone now, n = next circle
//   br_mm "nwx nwy sex sey northyaw": world corners of the map image
br_setzonemap( mode, secs, start, startr, next, nextr )
{
    level.br_zmseq++;
    level.br_zmmode = mode;
    level.br_zmms = int( secs * 1000 );
    level.br_zmstart = gettime();
    level.br_zmdata = int( start[0] ) + " " + int( start[1] ) + " " + int( startr ) + " " + int( next[0] ) + " " + int( next[1] ) + " " + int( nextr );
    foreach ( p in level.players )
        p br_sendzonemap();
}

br_sendzonemap()
{
    if ( self is_bot() )
        return;
    left = level.br_zmms - ( gettime() - level.br_zmstart );
    if ( left < 0 )
        left = 0;
    self setclientdvar( "br_zm", level.br_zmseq + " " + level.br_zmmode + " " + left + " " + level.br_zmms + " " + level.br_zmdata );
}

// The minimap image's world corners, worked out like maps\mp\_compass::setupminimap
// (which hands them to the engine with setminimap and keeps nothing): the image's
// top left is the north-west corner and north is up. "" if the map has no corners.
br_minimapcorners()
{
    corners = getentarray( "minimap_corner", "targetname" );
    if ( corners.size != 2 )
        return "";
    corner0 = ( corners[0].origin[0], corners[0].origin[1], 0 );
    corner1 = ( corners[1].origin[0], corners[1].origin[1], 0 );
    cornerdiff = corner1 - corner0;
    north = ( cos( getnorthyaw() ), sin( getnorthyaw() ), 0 );
    west = ( 0 - north[1], north[0], 0 );
    if ( vectordot( cornerdiff, west ) > 0 )
    {
        if ( vectordot( cornerdiff, north ) > 0 )
        {
            northwest = corner1;
            southeast = corner0;
        }
        else
        {
            side = north * vectordot( cornerdiff, north );
            northwest = corner1 - side;
            southeast = corner0 + side;
        }
    }
    else if ( vectordot( cornerdiff, north ) > 0 )
    {
        side = north * vectordot( cornerdiff, north );
        northwest = corner0 + side;
        southeast = corner1 - side;
    }
    else
    {
        northwest = corner0;
        southeast = corner1;
    }
    aspect = getdvarfloat( "scr_RequiredMapAspectratio" );
    if ( aspect > 0 )
    {
        northportion = vectordot( northwest - southeast, north );
        westportion = vectordot( northwest - southeast, west );
        mapaspect = westportion / northportion;
        if ( mapaspect < aspect )
            addvec = west * ( westportion * ( aspect / mapaspect - 1 ) * 0.5 );
        else
            addvec = north * ( northportion * ( mapaspect / aspect - 1 ) * 0.5 );
        northwest = northwest + addvec;
        southeast = southeast - addvec;
    }
    s = int( northwest[0] ) + " " + int( northwest[1] ) + " " + int( southeast[0] ) + " " + int( southeast[1] ) + " " + getnorthyaw();
    br_log( "minimap;" + s );
    return s;
}

// Player panel, medkit and inventory slots (LUI): health, armor, medkits, the
// rarity of the weapon in hand and its attachments of every player by client
// number ("h a m r n h a m r n ...", r -1 when the weapon has none), so a
// spectator sees the player being watched. A living player only gets its own
// numbers and zeros for the rest: client dvars can be read in the console, and
// the health of the others is an advantage.
// Polled, so every change (damage, medkit, armor, storm, spawn) gets sent
// without hooking each one; only sent when it changes.
br_hploop()
{
    level endon( "game_ended" );
    for ( ;; )
    {
        wait 0.1;
        vals = br_hpvalues();
        list = br_hpjoin( vals, -1 );
        if ( list != level.br_hplast && level.br_debug && gettime() - level.br_hplog > 5000 )
        {
            level.br_hplog = gettime();
            br_log( "hplist;" + list );
        }
        level.br_hplast = list;
        foreach ( p in level.players )
        {
            if ( p is_bot() )
                continue;
            // Compared per player: dying or spawning changes what it gets, too
            own = p br_hplistfor( vals, list );
            if ( isdefined( p.br_hpsent ) && p.br_hpsent == own )
                continue;
            p.br_hpsent = own;
            p setclientdvar( "br_hp_list", own );
        }
    }
}

// What a player gets: only its own numbers while alive, everyone's when not
br_hplistfor( vals, list )
{
    if ( isalive( self ) && self.sessionstate == "playing" )
        return br_hpjoin( vals, self getentitynumber() );
    return list;
}

// "h a m r n" of every player, by client number
br_hpvalues()
{
    vals = [];
    foreach ( p in level.players )
    {
        n = p getentitynumber();
        h = 0;
        a = 0;
        m = 0;
        r = -1;
        t = 0;
        if ( isalive( p ) && p.sessionstate == "playing" )
        {
            h = p.health;
            if ( h < 0 )
                h = 0;
            if ( isdefined( p.br_armor ) )
                a = p.br_armor;
            if ( isdefined( p.br_sticks ) )
                m = p.br_sticks;
            w = p getcurrentweapon();
            if ( isdefined( p.br_rarity ) && isdefined( p.br_rarity[w] ) )
            {
                r = p.br_rarity[w];
                t = br_weaponattachments( w ).size;
            }
        }
        vals[n] = h + " " + a + " " + m + " " + r + " " + t;
    }
    return vals;
}

// The list the HUD reads; only: the client number to include, -1 for all
br_hpjoin( vals, only )
{
    top = only;
    if ( only < 0 )
    {
        foreach ( n, v in vals )
        {
            if ( n > top )
                top = n;
        }
    }
    s = "";
    for ( i = 0; i <= top; i++ )
    {
        if ( i > 0 )
            s += " ";
        if ( isdefined( vals[i] ) && ( only < 0 || i == only ) )
            s += vals[i];
        else
            s += "0 0 0 -1 0";
    }
    return s;
}

// Per-player zone panel data, sent on connect. Bots do not need it.
br_createlanghud()
{
    // A new player reuses a client number: clear its old kills on every panel
    br_sendkilllist();
    if ( self is_bot() )
        return;
    if ( !isdefined( self.br_kills ) )
        self.br_kills = 0;
    self thread br_hzinit();
}

br_hzinit()
{
    self endon( "disconnect" );
    // Client dvars sent during the connection can be lost, and the HUD shows
    // defaults until the first send arrives: send at once and again a few
    // times, so a lost one costs half a second
    waits = [];
    waits[0] = 0.05;
    waits[1] = 0.45;
    waits[2] = 0.5;
    waits[3] = 1;
    waits[4] = 4;
    foreach ( w in waits )
    {
        wait w;
        self br_refreshlanghud();
    }
    // The LUI HUD writes scr_br_lui ("ok b<builds>" or the error) when it is built
    self thread br_luiresponse();
    self getclientdvar( "scr_br_lui" );
}

br_luiresponse()
{
    self endon( "disconnect" );
    for ( ;; )
    {
        self waittill( "get_client_dvar_response", name, value );
        if ( name != "scr_br_lui" )
            continue;
        if ( !isdefined( value ) )
            value = "";
        br_log( "lui;" + self.name + ";" + value );
        return;
    }
}

// Text before the zone timer, for every player
br_setstormlabel( key )
{
    level.br_stormlabelkey = key;
    foreach ( p in level.players )
    {
        if ( !p is_bot() )
            p setclientdvar( "br_hz_label", p br_pt( key ) );
    }
}

// Zone countdown: the client counts down by itself from the time left, so it
// is sent only when it starts. mode: 0 hidden, 1 white, 2 red.
br_setzonetimer( secs, mode )
{
    level.br_ztimerseq++;
    level.br_ztimerms = int( secs * 1000 );
    level.br_ztimerstart = gettime();
    level.br_ztimermode = mode;
    foreach ( p in level.players )
        p br_sendzonetimer();
}

// "seq ms_left ms_total mode"
br_sendzonetimer()
{
    if ( self is_bot() )
        return;
    left = level.br_ztimerms - ( gettime() - level.br_ztimerstart );
    if ( left < 0 )
        left = 0;
    self setclientdvar( "br_hz_timer", level.br_ztimerseq + " " + left + " " + level.br_ztimerms + " " + level.br_ztimermode );
}

br_alivetext()
{
    if ( level.br_phase == "lobby" || level.br_phase == "deploy" || level.br_startcount < 1 )
        return self br_ptf( "alive_lobby", level.players.size );
    return self br_ptf( "alive", level.br_alive.size, level.br_startcount );
}

br_sendkills()
{
    if ( !self is_bot() )
        self setclientdvar( "br_hz_kills", self br_ptf( "kills", self.br_kills ), "br_hz_kfmt", self br_ptf( "kills", "#" ), "br_hz_klist", br_killlist() );
}

// Kills of every player by client number ("0 3 0 1 ..."), so a spectator's
// panel shows the kills of the player being watched, not its own
br_killlist()
{
    kills = [];
    top = -1;
    foreach ( p in level.players )
    {
        n = p getentitynumber();
        k = 0;
        if ( isdefined( p.br_kills ) )
            k = p.br_kills;
        kills[n] = k;
        if ( n > top )
            top = n;
    }
    s = "";
    for ( i = 0; i <= top; i++ )
    {
        if ( i > 0 )
            s += " ";
        if ( isdefined( kills[i] ) )
            s += kills[i];
        else
            s += "0";
    }
    return s;
}

br_sendkilllist()
{
    list = br_killlist();
    foreach ( p in level.players )
    {
        if ( !p is_bot() )
            p setclientdvar( "br_hz_klist", list );
    }
}

// Sends again every text of the player's HUD (on connect and when the language
// changes). Not for bots.
br_refreshlanghud()
{
    on = "1";
    if ( level.br_gameover )
        on = "0";
    vals = br_hpvalues();
    self.br_hpsent = self br_hplistfor( vals, br_hpjoin( vals, -1 ) );
    self setclientdvars( "br_hp_me", self getentitynumber(), "br_hp_name", self.name, "br_hp_max", level.br_maxhealth + " " + level.br_maxarmor, "br_hp_list", self.br_hpsent );
    self setclientdvars( "br_hz_on", on, "br_hz_label", self br_pt( level.br_stormlabelkey ), "br_hz_alive", self br_alivetext(), "br_hz_kills", self br_ptf( "kills", self.br_kills ), "br_hz_kfmt", self br_ptf( "kills", "#" ), "br_hz_klist", br_killlist() );
    self br_sendzonetimer();
    self br_sendzonemap();
    self setclientdvar( "br_mm", level.br_mapcorners );
    // Client dvars outlive the connection: a notice left on when the server
    // stopped (outside the zone, the pickup prompt) would show again on the
    // next join, before the match. The storm and pickup loops send them
    // again if needed.
    self setclientdvars( "br_out", "", "br_hint", "" );
    self br_sendinventory();
    self br_sendplacesto( br_placelist() );
    self.br_lookitem = undefined;

    names = "";
    for ( i = 0; i < level.br_raritynames.size; i++ )
    {
        if ( i > 0 )
            names += "|";
        names += br_plain( self br_pt( level.br_raritynames[i] ) );
    }
    self setclientdvars( "br_rar_names", names, "br_out_t", br_plain( self br_pt( "outside_zone" ) ), "br_out_fmt", br_plain( self br_ptf( "outside_dist", "#" ) ), "br_dep", br_plain( self br_pt( "deploy_key" ) ) + "|" + br_plain( self br_pt( "deploy_hint" ) ) );
    // Last: the client takes everything above as this match's
    level.br_hudsendseq++;
    self setclientdvar( "br_hud_key", level.br_hudkey + " " + level.br_hudsendseq );
}

// For the TAB scoreboard: "title|alive|place place ...|mode|description" by client number. 0: still
// alive; -1: not in this match (lobby, joined late).
br_sendplaces()
{
    list = br_placelist();
    foreach ( p in level.players )
        p br_sendplacesto( list );
}

br_sendplacesto( list )
{
    if ( !self is_bot() )
        self setclientdvar( "br_sb", br_plain( self br_pt( "sb_place" ) ) + "|" + br_plain( self br_pt( "sb_alive" ) ) + "|" + list + "|" + br_plain( self br_pt( "sb_mode" ) ) + "|" + br_plain( self br_pt( "sb_about" ) ) );
}

br_placelist()
{
    places = [];
    top = -1;
    foreach ( p in level.players )
    {
        n = p getentitynumber();
        places[n] = -1;
        if ( isdefined( p.br_place ) )
            places[n] = p.br_place;
        else if ( isdefined( p.br_state ) && p.br_state == "alive" )
            places[n] = 0;
        if ( n > top )
            top = n;
    }
    s = "";
    for ( i = 0; i <= top; i++ )
    {
        if ( i > 0 )
            s += " ";
        if ( isdefined( places[i] ) )
            s += places[i];
        else
            s += "-1";
    }
    return s;
}

br_updatealivecount()
{
    br_refreshplacement();
    foreach ( p in level.players )
    {
        if ( !p is_bot() )
            p setclientdvar( "br_hz_alive", p br_alivetext() );
    }
}

br_createplayerhud()
{
    self.br_hud_created = 1;

    // Everything else on screen is LUI (brhud.lua and its modules), from client
    // dvars: the player panel (br_hp_list), medkit in use (br_heal), pickup prompt
    // (br_hint), outside the zone (br_out) and one-line notices (br_note)

    // Outside the zone: red tint (the notice itself is LUI)
    self.br_hud_stormoverlay = newclienthudelem( self );
    self.br_hud_stormoverlay.x = 0;
    self.br_hud_stormoverlay.y = 0;
    self.br_hud_stormoverlay.horzalign = "fullscreen";
    self.br_hud_stormoverlay.vertalign = "fullscreen";
    self.br_hud_stormoverlay setshader( "white", 640, 480 );
    self.br_hud_stormoverlay.color = ( 0.6, 0.05, 0.05 );
    self.br_hud_stormoverlay.alpha = 0;
    self.br_hud_stormoverlay.sort = -10;
    self.br_hud_stormoverlay.hidewheninmenu = 1;

    // Bots do not need the item markers; br_itemiconsbots 1 gives them too, to
    // test the loop without players
    if ( !self is_bot() || getdvarint( "br_itemiconsbots" ) )
        self thread br_itemiconloop();
    // The same for the blood; br_bloodtest 1 gives it to them
    if ( !self is_bot() || getdvarint( "br_bloodtest" ) )
        self thread br_bloodloop();
}

// =====================================================================
//  BLOOD ON THE SCREEN
// =====================================================================
// Opacity by the health, like the bar of the HUD (br_player.lua): a lot while the bar is
// red, a little up to twice that health, nothing above
br_bloodlevel( health )
{
    part = health / level.br_maxhealth;
    if ( part <= 0.3 )
        return 0.9;
    if ( part <= 0.6 )
        return 0.25;
    return 0;
}

// The game's own rules need health that comes back: the blood starts under 66% and stays
// until 90%. With pulseStart 1 and pulseStop 0 the client only fades it to
// phaseEnd_toAlpha. With pulseStart 0 it leaves it as it is, so that goes a second later:
// these dvars last until the game is closed, and a player who left hurt would otherwise
// carry the blood to the next server.
br_bloodloop()
{
    self endon( "disconnect" );
    self.br_blood = -1;
    resttime = 0;
    for ( ;; )
    {
        want = 0;
        // Nothing while dead or watching others, nor once the match is over
        if ( isalive( self ) && self.sessionstate == "playing" && !level.br_gameover )
            want = br_bloodlevel( self.health );
        if ( want != self.br_blood )
        {
            self.br_blood = want;
            resttime = gettime() + 1000;
            self setclientdvars( "hud_healthOverlay_pulseStart", 1, "hud_healthOverlay_pulseStop", 0, "hud_healthOverlay_phaseEnd_pulseDuration", 400, "hud_healthOverlay_phaseEnd_toAlpha", want );
        }
        else if ( resttime > 0 && gettime() >= resttime )
        {
            resttime = 0;
            self setclientdvars( "hud_healthOverlay_pulseStart", 0, "hud_healthOverlay_pulseStop", 0.9, "hud_healthOverlay_phaseEnd_pulseDuration", 700, "hud_healthOverlay_phaseEnd_toAlpha", 0 );
        }
        wait 0.1;
    }
}

// End of match: the zone timer, the alive counter and every player's HUD would
// otherwise stay on screen over the victory screen and the final killcam
br_hideallhud()
{
    foreach ( p in level.players )
    {
        p br_hideplayerhud();
        if ( !p is_bot() )
            p setclientdvar( "br_hz_on", "0" );
        if ( isdefined( p.br_itemicons ) )
        {
            foreach ( icon in p.br_itemicons )
                icon.alpha = 0;
        }
    }
}

br_hideplayerhud()
{
    if ( isdefined( self.br_hud_stormoverlay ) )
        self.br_hud_stormoverlay.alpha = 0;
    if ( !self is_bot() )
        self setclientdvars( "br_hint", "", "br_out", "", "br_inv", "", "br_heal", br_nextseq() + " 0 0" );
}

// Pickup prompt for the item in view ("r g b|line|name|subline|low"), "" to hide.
// The line keeps [{+activate}]: the client puts the player's key there.
br_sendhint( item )
{
    if ( self is_bot() )
        return;
    if ( !isdefined( item ) )
    {
        self setclientdvar( "br_hint", "" );
        return;
    }
    if ( item.br_type == "crate" )
        line = self br_pt( "hold_open_crate" );
    else
        line = self br_pt( "press_pickup" );
    sub = "";
    if ( item.br_type == "weapon" && isdefined( item.br_rarity ) )
        sub = br_plain( self br_pt( level.br_raritynames[item.br_rarity] ) );
    self setclientdvar( "br_hint", br_colorstr( br_itemcolor( item ) ) + "|" + br_plain( line ) + "|" + br_plain( self br_itemname( item ) ) + "|" + sub + "|" + self.br_hintlow );
}

// Is one of the game's own prompts within reach? "Pick up" on the player's explosives,
// "destroy" on somebody else's. A bit farther than they show, so ours moves first.
br_gamehintnear()
{
    foreach ( p in level.players )
    {
        if ( !isdefined( p.weaponobjectwatcherarray ) )
            continue;
        foreach ( watcher in p.weaponobjectwatcherarray )
        {
            if ( !isdefined( watcher.objectarray ) )
                continue;
            foreach ( object in watcher.objectarray )
            {
                if ( !isdefined( object ) || distancesquared( self.origin, object.origin ) > 130 * 130 )
                    continue;
                if ( p == self && isdefined( object.pickuptrigger ) )
                    return 1;
                if ( p != self && isdefined( object.enemytrigger ) )
                    return 1;
            }
        }
    }
    return 0;
}

// Supply crate being opened: the client fills a bar for ms. 0 = stopped.
br_sendopening( ms )
{
    if ( self is_bot() )
        return;
    self setclientdvar( "br_open", br_nextseq() + " " + ms );
}

// One-line notice under the pickup prompt (medkits full, armor full...)
br_notice( key )
{
    if ( self is_bot() )
        return;
    self setclientdvar( "br_note", br_nextseq() + " " + br_plain( self br_pt( key ) ) );
}

// Alert next to the minimap: "seq severity|title|line". Severity
// info / warn / bang picks the icon and color in the LUI. Texts are the keys
// <key>_t and <key>_l in the player's language.
br_alert( severity, key )
{
    if ( self is_bot() )
        return;
    self setclientdvar( "br_alert", br_nextseq() + " " + severity + "|" + br_plain( self br_pt( key + "_t" ) ) + "|" + br_plain( self br_pt( key + "_l" ) ) );
}

br_alertall( severity, key )
{
    br_log( "alert;" + key );
    foreach ( p in level.players )
        p br_alert( severity, key );
}

// Medkit in use: the client fills the health bar in green for ms, then the
// server adds the health. ms 0 = stopped.
br_sendheal( ms, amount )
{
    if ( self is_bot() )
        return;
    self setclientdvar( "br_heal", br_nextseq() + " " + ms + " " + amount );
}

// Distance to the zone in meters, or "" when inside
br_sendoutside( meters )
{
    if ( self is_bot() )
        return;
    self setclientdvar( "br_out", meters );
}

// The inventory list: "selected|weapon|next|drop|close|attachment|attachment..."
// (selected from 0; the three words go next to their keys), "" to hide it
br_sendinventory()
{
    if ( self is_bot() )
        return;
    self setclientdvar( "br_inv", self br_inventorytext() );
}

br_inventorytext()
{
    if ( !self.br_invopen )
        return "";
    s = self.br_invsel + "|" + br_plain( level.br_weapons[br_weaponbase( self.br_invweapon )].name );
    foreach ( key in strtok( "inv_next inv_drop inv_close", " " ) )
        s = s + "|" + br_plain( self br_pt( key ) );
    foreach ( a in br_weaponattachments( self.br_invweapon ) )
        s = s + "|" + br_plain( self br_attachmentname( a ) );
    return s;
}

br_attachmentname( att )
{
    if ( isdefined( level.br_attachments[att] ) )
        return self br_pt( level.br_attachments[att] );
    return att;
}

// Counter so the client sees the same notice twice as a new one
br_nextseq()
{
    if ( !isdefined( level.br_dvarseq ) )
        level.br_dvarseq = 0;
    level.br_dvarseq++;
    return level.br_dvarseq;
}

br_colorstr( c )
{
    return c[0] + " " + c[1] + " " + c[2];
}

br_raritycolor( r )
{
    c = [];
    c[0] = ( 1, 1, 1 );
    c[1] = ( 0.3, 1, 0.3 );
    c[2] = ( 0.3, 0.8, 1 );
    c[3] = ( 0.85, 0.4, 1 );
    c[4] = ( 1, 0.85, 0.1 );
    return c[r];
}

// Text without ^ color codes (the LUI panels color it themselves)
br_plain( s )
{
    out = "";
    i = 0;
    while ( i < s.size )
    {
        if ( s[i] == "^" && i + 1 < s.size )
        {
            i += 2;
            continue;
        }
        out += s[i];
        i++;
    }
    return out;
}

// =====================================================================
//  ITEM MARKERS: a colored dot over the nearest items, per player
// =====================================================================
// Some item models are tiny and hard to see on the floor, so each player gets a
// small pool of world waypoints placed over the nearest items. Colors:
// br_itemcolor().
br_itemiconloop()
{
    self endon( "disconnect" );
    count = getdvarintdefault( "br_itemicons", 8 );
    if ( count <= 0 )
        return;
    range = getdvarintdefault( "br_itemiconrange", 400 );
    self.br_itemicons = [];
    if ( !isdefined( level.br_iconsize ) )
    {
        // Tunable live with the chat commands "iconsize" and "iconheight"
        // (br_debug.gsc)
        level.br_iconsize = 3;
        // Height over the item's center (getcentroid): a weapon's origin is at
        // one end of the model. Above the center it looks detached from the item.
        level.br_iconheight = -8;
    }
    for ( i = 0; i < count; i++ )
    {
        icon = newclienthudelem( self );
        icon.archived = 0;
        icon.hidewheninmenu = 1;
        icon.alpha = 0;
        // World waypoints ignore partial alpha: br_loot_icon (mod.ff) has the
        // transparency in its image, and is white so icon.color tints it
        icon setshader( "br_loot_icon", level.br_iconsize, level.br_iconsize );
        // Like the Domination flags (_objpoints.gsc): the engine fades it while
        // aiming at it; br_iconvisible() also hides it outright
        icon.fadewhentargeted = 1;
        icon setwaypoint( 1 );
        self.br_itemicons[i] = icon;
    }
    for ( ;; )
    {
        // Short wait: hiding the icon the player aims at has to feel immediate
        wait 0.15;
        show = isdefined( self.br_state ) && self.br_state == "alive" && !level.br_gameover;
        if ( show )
        {
            eye = self geteye();
            fwd = anglestoforward( self getplayerangles() );
        }
        near = [];
        dists = [];
        if ( show )
        {
            // Keep the "count" nearest items inside the range (insertion sort)
            foreach ( item in level.br_items )
            {
                if ( !isdefined( item ) )
                    continue;
                d = distance( self.origin, item.origin );
                if ( d > range )
                    continue;
                if ( near.size == count && d >= dists[count - 1] )
                    continue;
                pos = near.size;
                if ( pos == count )
                    pos = count - 1;
                while ( pos > 0 && dists[pos - 1] > d )
                {
                    near[pos] = near[pos - 1];
                    dists[pos] = dists[pos - 1];
                    pos--;
                }
                near[pos] = item;
                dists[pos] = d;
            }
        }
        for ( i = 0; i < count; i++ )
        {
            icon = self.br_itemicons[i];
            if ( i >= near.size )
            {
                if ( icon.alpha != 0 )
                    icon.alpha = 0;
                icon.br_item = undefined;
                continue;
            }
            item = near[i];
            c = br_iconpos( item );
            if ( !isdefined( icon.br_item ) || icon.br_item != item || icon.x != c[0] || icon.y != c[1] || icon.z != c[2] )
            {
                icon.br_item = item;
                icon.x = c[0];
                icon.y = c[1];
                icon.z = c[2];
                icon.color = br_itemcolor( item );
            }
            if ( getdvarint( "br_itemiconsbots" ) && i == 0 && randomint( 40 ) == 0 )
                br_log( "itemicon;" + self.name + ";shown=" + near.size + ";nearest=" + item.br_type + ";dist=" + int( dists[0] ) + ";center-origin=" + ( c - item.origin ) );
            // alpha only shows or hides it (see br_loot_icon above)
            a = 0;
            if ( self br_iconvisible( eye, fwd, c, item ) )
                a = 1;
            if ( icon.alpha != a )
                icon.alpha = a;
        }
    }
}

// Center of the model, not its origin (a weapon's origin is at one end)
br_iconpos( item )
{
    if ( item.br_type == "crate" )
        return item getpointinbounds( 0, 0, 1 ) + ( 0, 0, 8 );     // over the solid crate
    c = item getcentroid() + ( 0, 0, level.br_iconheight );
    // Thrown items lie on the floor, many of them flat: that height would be under
    // it, and the icon hidden (br_iconvisible)
    if ( isdefined( item.br_tossed ) && c[2] < item.origin[2] )
        c = ( c[0], c[1], item.origin[2] );
    return c;
}

// Only icons in plain sight, and none near the crosshair while aiming down the
// sights (like the Domination flags; from the hip they always show).
// self = the player.
br_iconvisible( eye, fwd, pos, item )
{
    // Aiming down the sights, within about 8 degrees of the crosshair
    if ( self playerads() > 0.5 && vectordot( fwd, vectornormalize( pos - eye ) ) > 0.99 )
        return 0;
    // Behind a wall. The solid crate must not hide its own icon (it does from
    // the ground, lying prone): the trace ignores it.
    if ( item.br_type == "crate" )
        return sighttracepassed( eye, item getcentroid(), 0, item );
    return sighttracepassed( eye, pos + ( 0, 0, 4 ), 0, self );
}

br_itemcolor( item )
{
    switch ( item.br_type )
    {
        case "weapon":
            return br_raritycolor( item.br_rarity );
        case "ammo":
            return ( 0.95, 0.9, 0.5 );
        case "armor":
            return ( 0.2, 0.5, 1 );
        case "health":
            return ( 0.2, 0.9, 0.2 );
        case "perk":
            return ( 1, 0.55, 0.1 );
        case "specialist":
            return br_raritycolor( 4 );
        case "attachment":
            return ( 0.2, 1, 1 );
        case "throwable":
            return ( 1, 0.25, 0.25 );
        case "crate":
            return ( 1, 0.8, 0 );
    }
    return ( 1, 1, 1 );
}
