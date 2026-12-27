// =====================================================================
//  Battle Royale for Plutonium T6 (Black Ops II) - FFA
//
//  This file is the entry point (Plutonium only runs scripts/mp/*.gsc, not
//  their subfolders). The rest of the mode lives in scripts/mp/br/*.gsc, one
//  module per topic; each module includes all the others, so functions are
//  called without a prefix. A new module goes in every #include list.
//
//  It is loaded as a mod (fs_game mods/mp_br): the HUD, the images and the
//  client script come in mod.ff and mp_br.iwd. Install and build: README.md.
//  It only runs in Free-for-All (g_gametype dm).
//
//  Player-facing texts: br/lang/br_text_<language>.gsc
//  Rules of a private match: br/br_rules.gsc
// =====================================================================
#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;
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
#include scripts\mp\br\br_debug;
#include scripts\mp\br\br_tests;

// =====================================================================
//  ENTRY POINTS
//  Plutonium calls both functions of every script in scripts\mp:
//    main()  before the game's own scripts start, for what they read or call
//            as they start: the match rules and the replaced functions
//    init()  once they are starting: the data of the mode and its threads
// =====================================================================
main()
{
    if ( !br_isffa() )
        return;
    br_initsettings();
    br_applyrules();
    br_replacefuncs();
}

init()
{
    if ( !br_isffa() )
        return;
    br_initgamevars();
    br_initcallbacks();
    br_initlang();          // texts first: the data tables use them
    br_precache();
    br_initweapontable();
    br_initdamage();
    br_initperktable();
    br_initmapdata();
    br_initstate();
    br_startthreads();
    br_loginit();
}

br_isffa()
{
    return getdvar( "g_gametype" ) == "dm";
}

// =====================================================================
//  BEFORE THE GAME'S SCRIPTS (main)
// =====================================================================
// The settings that more than one module uses. The others are read where they
// are used. The list for server owners is in README.md.
br_initsettings()
{
    level.br_debug        = getdvarintdefault( "br_debug", 0 );
    level.br_allowxp      = getdvarintdefault( "br_allowxp", 0 );
    level.br_lobbytime    = getdvarintdefault( "br_lobbytime", 30 );
    level.br_minplayers   = getdvarintdefault( "br_minplayers", 2 );
    // On the deploy map, players see the points the others have chosen
    level.br_showmarks    = getdvarintdefault( "br_showmarks", 1 );
    level.br_lootcount    = getdvarintdefault( "br_lootcount", 70 );
    level.br_firstwait    = getdvarintdefault( "br_storm_firstwait", 60 );
    level.br_shrinktime   = getdvarintdefault( "br_storm_shrinktime", 45 );
    level.br_stormscalar  = getdvarfloatdefault( "br_storm_scalar", 0.85 );
    // Countdown beeps (one a second) before each zone closing
    level.br_stormbeeps   = getdvarintdefault( "br_storm_beeps", 5 );
    // Chance (%) that a supply drop brings Specialist, every perk in one item
    level.br_specialist   = getdvarintdefault( "br_specialist", 25 );
    level.br_maxhealth    = 125;
    level.br_maxarmor     = 200;
    level.br_maxsticks    = 3;
    level.br_wallcount    = 25;    // models of the zone wall (tools/make_wall.py)

    // Camo per rarity (calcweaponoptions index): 0 = none, 15 = gold
    level.br_camo = [];
    level.br_camo[0] = 0;
    level.br_camo[1] = getdvarintdefault( "br_camo_uncommon", 0 );
    level.br_camo[2] = getdvarintdefault( "br_camo_rare", 0 );
    level.br_camo[3] = getdvarintdefault( "br_camo_epic", 0 );
    level.br_camo[4] = getdvarintdefault( "br_camo_legendary", 15 );
}

br_replacefuncs()
{
    // Kill feed: with any attacker or means of death, the game prints a storm
    // death as "<name>" plus a generic error text. br_obituary (br_damage.gsc)
    // prints our own line and keeps BO2's behavior for every other death.
    replacefunc( maps\mp\gametypes\_globallogic_player::playerkilled_obituary, ::br_obituary );
    // End screen: FFA shows VICTORY to the top 3; here only to the winner.
    replacefunc( maps\mp\gametypes\_hud_message::isintop, ::br_isintop );
    // ... and its 1st, 2nd and 3rd are the real places, not the order of who is left.
    replacefunc( maps\mp\gametypes\_hud_message::updateoutcome, ::br_updateoutcome );
    // No XP: the dedicated server is a public match for the engine, so the
    // builtins addrankxp / addrankxpvalue keep adding rank and weapon XP even
    // with level.rankedmatch = 0. Both only run when shouldaddrankxp says so
    // (each score event and the end of match bonus). br_allowxp 1 brings XP back.
    replacefunc( maps\mp\_scoreevents::shouldaddrankxp, ::br_shouldaddrankxp );
    // Without XP, no medal popups either (the engine calls this one)
    if ( !level.br_allowxp )
        replacefunc( maps\mp\_medals::codecallback_medal, ::br_nomedal );
}

// =====================================================================
//  WITH THE GAME'S SCRIPTS (init)
// =====================================================================
// The mode does not work without these, so they are set whatever the server's
// gamesettings say. The rest of the rules: server/gamesettings/br.cfg on a
// dedicated server, br/br_rules.gsc in a private match.
br_initgamevars()
{
    level.numlives = 1;
    level.playermaxhealth = level.br_maxhealth;
    level.playerhealthregentime = 0;
    level.healthregendisabled = 1;
    level.playerhealth_regularregendelay = 0;
    level.timelimit = 0;
    level.scorelimit = 0;
    setdvar( "scr_dm_timelimit", 0 );
    setdvar( "scr_dm_scorelimit", 0 );
    level.disableweapondrop = 1;
    // No free-for-all intro (faction popup and objective hint,
    // _globallogic_spawn::doinitialspawnmessaging)
    level.disableprematchmessages = 1;
    // Without XP, no "+100 KILL" popups either (score_event, sent by
    // _globallogic_score::giveplayermomentum). Killstreaks are off anyway.
    if ( !level.br_allowxp )
        level.disablemomentum = 1;
    makedvarserverinfo( "ui_gametype", "Battle Royale" );
}

// The functions the game calls through level variables
br_initcallbacks()
{
    level.br_orig_autoassign = level.autoassign;
    level.autoassign = ::br_autoassign;
    level.br_orig_teammenu = level.teammenu;
    level.teammenu = ::br_teammenu;
    level.graceperiodfunc = ::br_graceperiod;
    level.givecustomloadout = ::br_givecustomloadout;
    level.br_orig_onplayerdamage = level.onplayerdamage;
    level.onplayerdamage = ::br_onplayerdamage;
    level.br_orig_onplayerkilled = level.onplayerkilled;
    level.onplayerkilled = ::br_onplayerkilled;
    level.onoutcomenotify = ::br_outcomenotify;
    level.ononeleftevent = ::br_ononeleftevent;
    level.ondeadevent = ::br_ondeadevent;
}

br_precache()
{
    precacheshader( "white" );
    precacheshader( "br_loot_icon" );   // item markers (br_hud), from the mod's mod.ff
    precacheshader( "progress_bar_fill" );
    precacheshader( "br_deploy_pin" );               // chosen deploy point
    precacheshader( "br_hud_person" );               // the ones of the others
    precachelocationselector( "map_mortar_selector" );           // br_selector mortar
    precachelocationselector( "br_deploy_cursor" );              // default selector, from mod.ff
    precacheshader( "compass_supply_drop_green" );
    precachemodel( "tag_origin" );
    precachemodel( "t6_wpn_supply_drop_ally" );
    precachemodel( "p_glo_scavenger_pack" );   // ammo item
    precachemodel( "t6_wpn_tablet_world" );    // perk item
    precachemodel( "br_armor_plate" );         // armor and medkit items, from mod.ff
    precachemodel( "br_medkit_case" );
    for ( i = 0; i < level.br_wallcount; i++ )
        precachemodel( "br_zone_wall_" + i );  // edge of the zone (br_storm)

    level.br_fx = [];
    level.br_fx["impact"]     = loadfx( "explosions/fx_exp_equipment_lg" );  // airdrop landing
}

br_initstate()
{
    level.br_phase = "lobby";      // lobby -> deploy -> playing -> ended
    level.br_alive = [];
    level.br_items = [];
    level.br_startcount = 0;
    level.br_gameover = 0;
    level.br_invtime = 8;          // s without a key until the inventory closes
}

br_startthreads()
{
    level thread br_disablestats();
    level thread br_createserverhud();
    level thread br_spawnallloot();
    level thread br_mineswatch();
    level thread br_lobbyflow();
    level thread br_onplayerconnect();
    level thread br_chatcommands();
    br_testsinit();
}

br_loginit()
{
    if ( getdvar( "fs_game" ) != "" )
        br_log( "mod;fs_game=" + getdvar( "fs_game" ) + ";sv_wwwBaseURL=" + getdvar( "sv_wwwBaseURL" ) );
    br_log( "lang;" + level.br_lang + ";" + br_t( "zone_closing" ) + ";" + br_tf( "died_in_zone", "X", 3 ) );
    br_log( "init OK; map=" + getdvar( "mapname" ) );
}

// =====================================================================
//  XP AND STATS
// =====================================================================
// The mod's matches do not count for the player's real stats: no XP, no
// rank ups, no unlocks. Almost every XP and stat write in the game's
// scripts (_rank.gsc, _persistence.gsc) checks level.rankedmatch.
br_disablestats()
{
    ranked = "undefined";
    if ( isdefined( level.rankedmatch ) )
        ranked = level.rankedmatch;
    br_log( "stats;init;ranked=" + ranked + ";allowxp=" + level.br_allowxp );
    if ( level.br_allowxp )
        return;
    level.rankedmatch = 0;
    level.contractsenabled = 0;
    // Set again once the game scripts have finished starting, in case one of
    // them sets it back
    level waittill( "prematch_over" );
    br_log( "stats;prematch;ranked=" + level.rankedmatch );
    level.rankedmatch = 0;
}

// Replaces maps\mp\_scoreevents::shouldaddrankxp (same logic when br_allowxp is 1)
br_shouldaddrankxp( player )
{
    if ( !level.br_allowxp )
        return false;
    if ( !isdefined( level.rankcap ) || level.rankcap == 0 )
        return true;
    if ( player.pers["plevel"] > 0 || player.pers["rank"] > level.rankcap )
        return false;
    return true;
}

// Replaces maps\mp\_medals::codecallback_medal when br_allowxp is 0
br_nomedal( medalindex )
{
}

// =====================================================================
//  LOG
// =====================================================================
// Lines prefixed with "BR;" in games_mp.log; the test tools read them
br_log( msg )
{
    logprint( "BR;" + msg + "\n" );
}
