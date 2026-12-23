// =====================================================================
//  Battle Royale T6 - Match rules of a private match
//  Module of scripts/mp/_br.gsc (not run on its own: _br.gsc includes it)
//
//  A dedicated server takes these rules from server/gamesettings/br.cfg. A
//  private match started from the game has no such file, so the mod sets the
//  same rules here.
//
//  KEEP BOTH IN SYNC: one br_rule() line per rule, same name and value as the
//  "gts <name> <value>" line of br.cfg. tools/check_rules.py compares them and
//  build_mod.ps1 stops if they differ.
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
#include scripts\mp\br\br_debug;
#include scripts\mp\br\br_tests;

// Called from main() in _br.gsc: the game scripts read the rules when they start.
// br_rules 1 also applies them on a dedicated server (to test them there).
br_applyrules()
{
    if ( isdedicated() && getdvarintdefault( "br_rules", 0 ) != 1 )
        return;

    // --- Start of the match ---
    br_rule( "prematchperiod", 15 );               // seconds before the deploy map opens
    br_rule( "preroundperiod", 5 );

    // --- One life, one winner, no limits: the zone ends the match ---
    br_rule( "playerNumLives", 1 );
    br_rule( "playerMaxHealth", 125 );
    br_rule( "timelimit", 0 );
    br_rule( "scorelimit", 0 );
    br_rule( "teamCount", 1 );
    br_rule( "allowInGameTeamChange", 0 );

    // --- Loadout: everything comes from the loot ---
    br_rule( "disableCAC", 1 );
    br_rule( "disableClassSelection", 1 );
    br_rule( "loadoutKillstreaksEnabled", 0 );
    br_rule( "disableTacInsert", 1 );
    br_rule( "roundStartExplosiveDelay", 0 );
    br_rule( "roundStartKillstreakDelay", 0 );

    // --- Spectating: the dead watch the living ---
    br_rule( "allowSpectating", 0 );
    br_rule( "spectateType", 1 );
    br_rule( "disableThirdPersonSpectating", 1 );
    br_rule( "allowFinalKillcam", 1 );

    // --- No points for kills: the scoreboard shows the placement (br_damage.gsc) ---
    br_rule( "teamScorePerKill", 0 );
    br_rule( "teamScorePerDeath", 0 );
    br_rule( "teamScorePerHeadshot", 0 );
    br_rule( "pointsPerWeaponKill", 0 );
    br_rule( "pointsPerMeleeKill", 0 );
    br_rule( "pointsPerPrimaryKill", 0 );
    br_rule( "pointsPerSecondaryKill", 0 );
    br_rule( "pointsPerPrimaryGrenadeKill", 0 );
    br_rule( "killEventScoreMultiplier", 0 );
    br_rule( "leaderBonus", 0 );
    br_rule( "deathPointLoss", 0 );
}

br_rule( name, value )
{
    before = getgametypesetting( name );
    setgametypesetting( name, value );
    br_log( "rule;" + name + ";" + br_str( before ) + " -> " + br_str( getgametypesetting( name ) ) );
}
