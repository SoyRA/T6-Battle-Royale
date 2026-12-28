// =====================================================================
//  Battle Royale T6 - Tests: automatic checks with bots (br_debug 1)
//  Module of scripts/mp/_br.gsc (not run on its own: _br.gsc includes it)
//
//  Dvars (set them before the map loads, together with br_debug 1):
//    br_testbots N        adds N bots; br_testbotsdelay S: S seconds after the map loads (3)
//    br_selftest 1        a player gets every weapon, attachment, perk and throwable
//    br_swaptest 1        weapon swap when the held one has attachments
//    br_invtest 1         takes the attachments off every weapon, and uses the inventory's keys
//    br_racetest 1        two bots pick up the same weapon on the same frame
//    br_marktest 1        bots choose where to land and change it, like players (2: one of them
//                         is kicked, and the marks are checked)
//    br_perktest 1        Specialist: chance in supply drops, pickup and death (2 bots)
//    br_loottest 1        can every item be picked up, on the map and dropped next to walls?
//    br_walltest 1        does the red wall follow the zone until it closes, and hurt on touch?
//    br_bloodtest 1       is the blood on the screen the one of each health? (bots get it too)
//    br_zonetest 1        do bots always find a place to walk to inside the zone?
//    br_circletest 1      does the zone always close on ground a player can reach?
//    br_deploytest 1      how far from the click does a player land?
//    br_testairdrops N    N supply drops right after the deploy
//    br_hazardtest 1      looks for kill volumes at loot and deploy points (2: whole map)
//    br_dmgtest 1         real damage of every weapon and throwable (needs 2 bots)
//                         2: shots to kill with every gun, rarity, distance and armor
//    br_dmgtestpart 1-4   only a part of it, to run them at once on several servers:
//                         1 and 2 guns, 3 melee and dropped grenades, 4 used throwables
//                         (br_dmgtest 2: parts 1 to 8, an eighth of the guns each)
//    br_dumpmap 1         map data for tools/draw_map.py
//    br_bottrace 1        what drives each bot, twice a second
//    br_itemiconsbots 1   bots get the item markers too
//    br_rules 1           the rules of a private match on a dedicated server (br_rules.gsc)
//  Results go to games_mp.log ("BR;..."). tools/compile_test.ps1 runs them.
// =====================================================================
#include common_scripts\utility;
#include maps\mp\_utility;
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
#include scripts\mp\br\br_debug;

// =====================================================================
//  START
// =====================================================================
// From init() in _br.gsc
br_testsinit()
{
    if ( !level.br_debug )
        return;
    level thread br_statswatchall();
    level thread br_testbots();
    if ( getdvarint( "br_dumpmap" ) )
        level thread br_dumpmap();
    if ( getdvarintdefault( "br_marktest", 0 ) )
        level thread br_marktest();
    if ( getdvarintdefault( "br_zonetest", 0 ) )
        level thread br_zonetest();
    if ( getdvarintdefault( "br_circletest", 0 ) )
        level thread br_circletest();
    if ( getdvarintdefault( "br_deploytest", 0 ) )
        level thread br_deploytest();
}

// From br_lobbyflow(), once everybody has landed
br_testsplaying()
{
    if ( !level.br_debug )
        return;
    if ( getdvarintdefault( "br_racetest", 0 ) )
        level thread br_racetest();
    if ( getdvarintdefault( "br_invtest", 0 ) )
        level thread br_invtest();
    if ( getdvarintdefault( "br_hazardtest", 0 ) )
        level thread br_hazardtest();
    if ( getdvarintdefault( "br_perktest", 0 ) )
        level thread br_perktest();
    if ( getdvarintdefault( "br_loottest", 0 ) )
        level thread br_loottest();
    if ( getdvarintdefault( "br_walltest", 0 ) )
        level thread br_walltest();
    if ( getdvarintdefault( "br_bloodtest", 0 ) )
        level thread br_bloodtest();
    if ( getdvarintdefault( "br_dmgtest", 0 ) )
        level thread br_dmgtest();
    if ( getdvarintdefault( "br_testairdrops", 0 ) > 0 )
        level thread br_testairdrops( getdvarintdefault( "br_testairdrops", 0 ) );
}

// From br_deploy(), for each player that lands. Returns 1 when a test moves
// this bot, so it gets no loot AI.
br_testsdeployed()
{
    if ( !level.br_debug )
        return 0;
    busy = 0;
    if ( self is_bot() && getdvarintdefault( "br_swaptest", 0 ) && !isdefined( level.br_swaptestrunning ) )
    {
        level.br_swaptestrunning = 1;
        self thread br_swaptest();
        busy = 1;
    }
    else if ( getdvarintdefault( "br_invtest", 0 ) || getdvarintdefault( "br_racetest", 0 ) || getdvarintdefault( "br_perktest", 0 ) || getdvarintdefault( "br_dmgtest", 0 ) || getdvarintdefault( "br_loottest", 0 ) )
        busy = 1;
    if ( getdvarintdefault( "br_selftest", 0 ) && !isdefined( level.br_selftestrunning ) )
    {
        level.br_selftestrunning = 1;
        self thread br_selftest();
    }
    return busy;
}

// =====================================================================
//  BOTS
// =====================================================================
br_testbots()
{
    n = getdvarintdefault( "br_testbots", 0 );
    if ( n <= 0 )
        return;
    // The delay can go past the prematch, to join like a late player
    wait getdvarintdefault( "br_testbotsdelay", 3 );
    for ( i = 0; i < n; i++ )
    {
        ok = maps\mp\bots\_bot::spawn_bot( "autoassign" );
        if ( isdefined( ok ) && ok )
            br_log( "testbot added" );
        else
            br_log( "testbot FAILED" );
        wait 0.5;
    }
}

// One line per bot and tick (br_botthink) with what drives it
br_bottrace()
{
    t = "none";
    if ( isdefined( self.br_bottarget ) )
        t = self.br_bottarget.br_type + "@" + int( distance( self.origin, self.br_bottarget.origin ) );
    e = "none";
    if ( self br_bothasenemy() )
        e = self.bot.threat.entity.name + "@" + int( distance( self.origin, self.bot.threat.entity.origin ) );
    near = 0;
    foreach ( item in level.br_items )
    {
        if ( isdefined( item ) && distance( self.origin, item.origin ) < 300 )
            near++;
    }
    zone = "-";
    if ( isdefined( self.br_botzonetime ) )
        zone = "walk";
    br_log( "bottrace;" + self.name + ";pos=" + self.origin + ";armed=" + self br_botarmed() + ";cur=" + self getcurrentweapon() + ";target=" + t + ";prio=" + self.br_botgoalprio + ";enemy=" + e + ";zone=" + zone + ";near300=" + near + ";skip=" + self.br_botskip.size + ";goals=" + self hasgoal( "br_loot" ) + self hasgoal( "br_zone" ) + self hasgoal( "enemy_patrol" ) + self hasgoal( "cover" ) + self hasgoal( "flee" ) );
}

// =====================================================================
//  STATS: the mod must not change the player's saved XP or rank
// =====================================================================
br_statswatchall()
{
    for ( ;; )
    {
        level waittill( "connected", player );
        player thread br_statswatch();
    }
}

// Logs each change of a player's saved XP (RANKXP), rank and score
br_statswatch()
{
    self endon( "disconnect" );
    last = "";
    for ( ;; )
    {
        wait 0.5;
        if ( !isdefined( self.pers["rank"] ) )
            continue;
        cur = "dstat=" + self getdstat( "playerstatslist", "RANKXP", "StatValue" ) + ";persxp=" + br_str( self.pers["rankxp"] ) + ";rank=" + self.pers["rank"] + ";plevel=" + br_str( self.pers["plevel"] ) + ";score=" + br_str( self.pers["score"] ) + ";ranked=" + level.rankedmatch;
        if ( cur != last )
            br_log( "stats;xp;" + self.name + ";" + cur );
        last = cur;
    }
}

// =====================================================================
//  INVENTORY
// =====================================================================
// The first deployed player gets every weapon, attachment, perk and throwable,
// and the result is logged
br_selftest()
{
    self endon( "disconnect" );
    wait 2;
    // Bots shoot each other: the tested one could die, or the match end before the test
    foreach ( p in level.br_alive )
        p enableinvulnerability();
    br_log( "selftest;start;" + self.name );
    br_testbaseline();
    foreach ( base in level.br_weaponlist )
    {
        self br_giveweapon( base, 4, weaponclipsize( base ), 10 );
        br_log( "selftest;weapon;" + base + ";has=" + self hasweapon( base ) + ";class=" + weaponclass( base ) + ";stock=" + self getweaponammostock( base ) + ";model=" + getweaponmodel( base ) );
        wait 0.1;
        allowed = "?";
        if ( isdefined( level.br_allowedatt[base] ) )
        {
            allowed = "";
            foreach ( a in level.br_allowedatt[base] )
                allowed = allowed + a + " ";
        }
        br_log( "selftest;allowed;" + base + ";" + allowed );
        foreach ( att in level.br_attachmentlist )
        {
            self br_dropweapon( self br_findslotweapon( base ) );
            self br_giveweapon( base, 4, weaponclipsize( base ), 10 );
            self.br_forcecurrent = self br_findslotweapon( base );
            ok = self br_giveattachment( att );
            now = self br_findslotweapon( base );
            br_log( "selftest;attach;" + base + "+" + att + ";ok=" + ok + ";now=" + now + ";clip=" + weaponclipsize( now ) );
            self.br_forcecurrent = undefined;
            br_selftestcleanup();
            wait 0.05;
        }
        self br_dropweapon( self br_findslotweapon( base ) );
        self br_giveweapon( base, 4, weaponclipsize( base ), 10 );
        self.br_forcecurrent = self br_findslotweapon( base );
        self br_giveattachment( "silencer" );
        self.br_forcecurrent = self br_findslotweapon( base );
        ok = self br_giveattachment( "extclip" );
        br_log( "selftest;attach2;" + base + ";ok=" + ok + ";now=" + self br_findslotweapon( base ) );
        // Try every other attachment on top: the third fits (3 on
        // primaries, 2 on pistols), the next ones are refused or swap out an
        // incompatible one
        foreach ( att in level.br_attachmentlist )
        {
            if ( att == "silencer" || att == "extclip" )
                continue;
            self.br_forcecurrent = self br_findslotweapon( base );
            ok = self br_giveattachment( att );
            if ( ok )
                br_log( "selftest;attach3;" + base + "+" + att + ";now=" + self br_findslotweapon( base ) );
        }
        br_log( "selftest;attachend;" + base + ";now=" + self br_findslotweapon( base ) );
        self.br_forcecurrent = undefined;
        self br_dropweapon( self br_findslotweapon( base ) );
        br_selftestcleanup();
        wait 0.05;
    }
    foreach ( key in level.br_perklist )
    {
        self br_giveperk( key );
        has = "";
        foreach ( sp in level.br_perks[key].specialties )
            has = has + sp + "=" + self hasperk( sp ) + " ";
        br_log( "selftest;perk;" + key + ";" + has );
    }
    foreach ( w, n in level.br_lethals )
    {
        // first must be the same as ammo, and second 0 (nothing is lost)
        first = self br_givethrowable( w, 2 );
        second = self br_givethrowable( w, 2 );
        br_log( "selftest;lethal;" + w + ";first=" + first + ";second=" + second + ";has=" + self hasweapon( w ) + ";ammo=" + self getweaponammoclip( w ) );
    }
    foreach ( w, n in level.br_tacticals )
    {
        // first must be the same as ammo, and second 0 (nothing is lost)
        first = self br_givethrowable( w, 2 );
        second = self br_givethrowable( w, 2 );
        br_log( "selftest;tactical;" + w + ";first=" + first + ";second=" + second + ";has=" + self hasweapon( w ) + ";ammo=" + self getweaponammoclip( w ) );
    }
    foreach ( att, list in level.br_attcompat )
        br_log( "selftest;compat;" + att + ";" + list.size );
    foreach ( key, m in level.br_itemmodel )
        br_log( "selftest;itemmodel;" + key + ";" + m );
    br_log( "selftest;done" );
}

// The first deployed bot (without its loot AI) holds a legendary SCAR and a
// common SCAR with two attachments, in hand, and picks up an AN-94: the common
// one must go. The engine reorders the attachments in the name (br_sameweapon).
br_swaptest()
{
    self endon( "disconnect" );
    self enableinvulnerability();   // another bot may shoot it
    wait 2;
    orders = [];
    orders[0] = "silencer reflex";
    orders[1] = "reflex silencer";
    orders[2] = "extclip";
    orders[3] = "grip acog";
    br_testbaseline();
    foreach ( o in orders )
    {
        for ( i = 0; i < 2; i++ )
            self br_dropweapon( self.br_slots[i] );
        self br_giveweapon( "scar_mp", 4, 20, 40 );
        wait 0.5;
        common = "scar_mp";
        foreach ( a in strtok( o, " " ) )
            common = common + "+" + a;
        self giveweapon( common, 0, self br_weaponoptions( 1 ) );
        self.br_slots[1] = common;
        self.br_rarity[common] = 1;
        self switchtoweapon( common );
        wait 2;
        br_log( "swaptest;given=" + common + ";has=" + self hasweapon( common ) + ";current=" + self getcurrentweapon() + ";slots=" + self.br_slots[0] + "," + self.br_slots[1] + ";list=" + br_swaptestlist( self getweaponslistprimaries() ) );
        self br_giveweapon( "an94_mp", 0, 30, 30 );
        wait 1;
        br_log( "swaptest;after;slots=" + self.br_slots[0] + "," + self.br_slots[1] + ";rarity0=" + self.br_rarity[self.br_slots[0]] + ";rarity1=" + self.br_rarity[self.br_slots[1]] );
        br_selftestcleanup();
    }
    br_log( "swaptest;end" );
}

// Every weapon with all the attachments that fit: takes them off one by one and
// checks that ammo and rarity stay and that each one is left on the ground. Then the
// inventory's keys on one weapon. Ends with "invtest;done;checks=;bad=".
br_invtest()
{
    level endon( "game_ended" );
    wait 2;
    bot = undefined;
    foreach ( p in level.br_alive )
    {
        if ( p is_bot() )
            bot = p;
    }
    if ( !isdefined( bot ) )
    {
        br_log( "invtest;done;no bot" );
        return;
    }
    bot freezecontrols( 1 );
    br_testbaseline();
    level.br_invchecks = 0;
    level.br_invbad = 0;
    // The others stay where they are: one with a knife would kill it, or stand in the way
    foreach ( p in level.players )
    {
        if ( p != bot )
            p thread br_invfreeze();
    }
    foreach ( base in level.br_weaponlist )
    {
        bot br_dropeverything();
        bot takeallweapons();
        bot br_giveweapon( base, 3, weaponclipsize( base ), 10 );
        foreach ( att in level.br_attachmentlist )
        {
            bot.br_forcecurrent = bot.br_slots[0];
            bot br_giveattachment( att );
        }
        bot.br_forcecurrent = undefined;
        br_selftestcleanup();
        weapon = bot.br_slots[0];
        list = br_weaponattachments( weapon );
        bot setweaponammoclip( weapon, weaponclipsize( weapon ) );
        while ( list.size > 0 )
        {
            ammo = bot getweaponammoclip( weapon ) + bot getweaponammostock( weapon );
            att = list[randomint( list.size )];
            now = bot br_removeattachment( weapon, att );
            br_invcheck( isdefined( now ) && bot hasweapon( now ), weapon + " without " + att );
            if ( !isdefined( now ) )
                break;
            left = br_weaponattachments( now );
            br_invcheck( left.size == list.size - 1 && !isinarray( left, att ), now + ";was=" + weapon );
            br_invcheck( bot getweaponammoclip( now ) + bot getweaponammostock( now ) == ammo, now + ";ammo=" + ammo + ";now=" + bot getweaponammoclip( now ) + "+" + bot getweaponammostock( now ) );
            br_invcheck( bot.br_rarity[now] == 3 && bot.br_slots[0] == now, now + ";rarity" );
            item = level.br_items[level.br_items.size - 1];
            br_invcheck( item.br_type == "attachment" && item.br_attachment == att, now + ";item=" + item.br_type );
            weapon = now;
            list = left;
        }
        br_selftestcleanup();
        wait 0.1;
    }

    // The keys, with two copies of a weapon: one of them ends up like the other
    bot freezecontrols( 0 );        // frozen, it would not change weapons
    bot br_dropeverything();
    bot takeallweapons();
    bot br_giveweapon( "an94_mp", 0, 30, 30 );
    bot br_inventorypress( "toggle" );
    br_invcheck( !bot.br_invopen, "opened with no attachments" );
    foreach ( att in strtok( "silencer reflex", " " ) )
    {
        bot.br_forcecurrent = bot.br_slots[0];
        bot br_giveattachment( att );
    }
    bot.br_forcecurrent = undefined;
    bot br_giveweapon( "an94_mp", 1, 30, 30 );
    bot switchtoweapon( bot.br_slots[0] );
    bot br_invsettle();
    br_invcheck( bot getcurrentweapon() == bot.br_slots[0], "in hand " + bot getcurrentweapon() );
    bot br_inventorypress( "use" );
    bot br_inventorypress( "next" );
    br_invcheck( br_weaponattachments( bot.br_slots[0] ).size == 2, "keys while closed" );
    bot br_inventorypress( "toggle" );
    br_log( "invtest;list;" + bot br_inventorytext() );
    bot br_inventorypress( "next" );
    br_invcheck( bot.br_invopen && bot.br_invsel == 1, "next" );
    bot br_inventorypress( "next" );
    br_invcheck( bot.br_invsel == 0, "next, around" );
    bot br_refreshinventory();
    br_invcheck( bot.br_invopen, "refresh" );
    bot br_inventorypress( "use" );
    br_invcheck( bot.br_invopen && br_weaponattachments( bot.br_slots[0] ).size == 1, "drop" );
    bot br_invsettle();
    bot br_refreshinventory();
    br_log( "invtest;list;" + bot br_inventorytext() );
    bot br_inventorypress( "use" );
    br_invcheck( bot.br_invopen && br_weaponattachments( bot.br_slots[0] ).size == 1, "same as the other slot" );
    bot br_dropweapon( bot.br_slots[1] );
    bot br_giveweapon( "mp7_mp", 0, 30, 30 );
    bot br_invsettle();
    bot br_refreshinventory();
    br_invcheck( !bot.br_invopen, "the other weapon, with none; in hand " + bot getcurrentweapon() + ";slots=" + bot.br_slots[0] + "," + bot.br_slots[1] + ";switching=" + bot isswitchingweapons() );
    bot switchtoweapon( bot.br_slots[0] );
    bot br_dropweapon( bot.br_slots[1] );
    bot br_invsettle();
    bot br_inventorypress( "toggle" );
    bot br_inventorypress( "toggle" );
    br_invcheck( !bot.br_invopen, "close; in hand " + bot getcurrentweapon() );
    bot br_inventorypress( "toggle" );
    bot br_inventorypress( "use" );
    br_invcheck( !bot.br_invopen && bot.br_slots[0] == "an94_mp", "last one" );

    // Two weapons with the same attachment, changed with the inventory open: it must
    // come off the one in hand
    bot br_dropeverything();
    bot takeallweapons();
    foreach ( base in strtok( "an94_mp mp7_mp", " " ) )
    {
        bot br_giveweapon( base, 0, 30, 30 );
        bot.br_forcecurrent = bot br_findslotweapon( base );
        bot br_giveattachment( "reflex" );
        bot.br_forcecurrent = undefined;
    }
    bot switchtoweapon( bot.br_slots[0] );
    bot br_invsettle();
    first = bot.br_slots[0];
    second = bot.br_slots[1];
    bot br_inventorypress( "toggle" );
    br_invcheck( bot.br_invopen && bot.br_invweapon == first, "two alike: open" );
    bot switchtoweapon( second );
    for ( i = 0; i < 60; i++ )
    {
        wait 0.05;
        // A bot may go back to the weapon it had
        if ( i % 20 == 19 && !bot isswitchingweapons() )
            bot switchtoweapon( second );
        // Same order as br_inventoryloop
        bot br_refreshinventory();
        if ( bot getcurrentweapon() == second && !bot isswitchingweapons() )
            break;
        if ( !bot isswitchingweapons() )
            br_invcheck( bot.br_invweapon == bot getcurrentweapon(), "two alike: list of " + bot.br_invweapon );
    }
    br_log( "invtest;alike;ticks=" + i + ";list=" + bot.br_invweapon + ";hand=" + bot getcurrentweapon() );
    bot br_inventorypress( "use" );
    br_invcheck( bot.br_slots[0] == first && bot.br_slots[1] == "mp7_mp", "two alike: " + bot.br_slots[0] + "," + bot.br_slots[1] );
    // The chat's "pair": both weapons as they come off the floor
    bot br_dropeverything();
    bot takeallweapons();
    before = level.br_items.size;
    br_droppair( bot.origin, 0, "reflex" );
    br_invcheck( level.br_items.size == before + 2, "pair: " + ( level.br_items.size - before ) );
    foreach ( base in strtok( "an94_mp mp7_mp", " " ) )
    {
        bot br_giveweapon( base + "+reflex", 1, 30, 60 );
        br_invcheck( bot br_findslotweapon( base ) == base + "+reflex", "pair: " + base );
    }
    // The chat's "drop", looking at the floor and all around
    for ( yaw = 0; yaw < 360; yaw += 45 )
    {
        bot setplayerangles( ( 85, yaw, 0 ) );
        pos = bot br_debugdroppos();
        br_invcheck( abs( pos[2] - bot.origin[2] ) < 40 && distance2d( pos, bot.origin ) < 62 && bullettracepassed( bot geteye(), pos + ( 0, 0, 8 ), 0, bot ), "drop at " + pos + " from " + bot.origin );
    }
    br_log( "invtest;places;" + br_placelist() );
    br_log( "invtest;done;checks=" + level.br_invchecks + ";bad=" + level.br_invbad );
}

br_invfreeze()
{
    self endon( "disconnect" );
    for ( ;; )
    {
        self freezecontrols( 1 );
        wait 0.5;
    }
}

// Until the weapon is up: a bot climbing or in the middle of a change has "none"
br_invsettle()
{
    wait 2.5;
    for ( i = 0; i < 100 && ( self getcurrentweapon() == "none" || self isswitchingweapons() ); i++ )
        wait 0.05;
    if ( i > 0 )
        br_log( "invtest;settle;ticks=" + i + ";hand=" + self getcurrentweapon() + ";alive=" + isalive( self ) );
}

br_invcheck( ok, what )
{
    level.br_invchecks++;
    if ( ok )
        return;
    level.br_invbad++;
    br_log( "invtest;BAD;" + what );
}

br_swaptestlist( list )
{
    s = "";
    foreach ( w in list )
        s = s + w + " ";
    return s;
}

br_findslotweapon( base )
{
    for ( i = 0; i < 2; i++ )
    {
        if ( isdefined( self.br_slots[i] ) && br_weaponbase( self.br_slots[i] ) == base )
            return self.br_slots[i];
    }
    return "none";
}

// Items that exist when a test starts: br_selftestcleanup keeps them
br_testbaseline()
{
    foreach ( item in level.br_items )
        item.br_baseline = 1;
}

// The self-test drops hundreds of weapons: delete them at once, or the game
// runs out of entities ("G_Spawn: no free entities")
br_selftestcleanup()
{
    // Delete everything that did not exist when the test started (br_baseline)
    todelete = [];
    foreach ( item in level.br_items )
    {
        if ( isdefined( item ) && !isdefined( item.br_baseline ) )
            todelete[todelete.size] = item;
    }
    foreach ( item in todelete )
        br_deleteitem( item );
}

// Two bots stand on the same weapon and press use on the same frame, through the
// normal pickup loop (br_usablesloop), like two players pressing the key together.
// Logs how many of them got the weapon: it must always be exactly 1.
br_racetest()
{
    level endon( "game_ended" );
    wait 4;
    bots = [];
    foreach ( p in level.br_alive )
    {
        if ( isdefined( p ) && isalive( p ) && p is_bot() )
            bots[bots.size] = p;
    }
    if ( bots.size < 2 )
    {
        br_log( "racetest;skipped;bots=" + bots.size );
        return;
    }
    a = bots[0];
    b = bots[1];
    pos = a.origin;
    tests = [];
    tests[0] = "as50_mp";
    tests[1] = "dsr50_mp";
    tests[2] = "ballista_mp";
    tests[3] = "svu_mp";
    tests[4] = "ksg_mp";
    a freezecontrols( 1 );
    b freezecontrols( 1 );
    br_testbaseline();
    foreach ( n, base in tests )
    {
        if ( !isalive( a ) || !isalive( b ) )
            break;
        // The weapon swapped out in the last trial is at their feet: they would take it
        br_selftestcleanup();
        before = br_racecount( base );
        br_spawnweaponitem( pos + ( 0, 0, 8 ), base, 2, weaponclipsize( base ), 10 );
        a setorigin( pos + ( 20, 0, 0 ) );
        b setorigin( pos + ( -20, 0, 0 ) );
        wait 0.3;
        a pressusebutton( 0.3 );
        b pressusebutton( 0.3 );
        wait 1;
        got = a hasweapon( base ) + b hasweapon( base );
        left = br_racecount( base ) - before;
        br_log( "racetest;trial=" + n + ";weapon=" + base + ";a=" + a hasweapon( base ) + ";b=" + b hasweapon( base ) + ";owners=" + got + ";testitemleft=" + left );
    }
    if ( isalive( a ) )
        a freezecontrols( 0 );
    if ( isalive( b ) )
        b freezecontrols( 0 );
    br_log( "racetest;done" );
}

br_racecount( base )
{
    n = 0;
    foreach ( it in level.br_items )
    {
        if ( isdefined( it ) && isdefined( it.br_weapon ) && br_weaponbase( it.br_weapon ) == base )
            n++;
    }
    return n;
}

// Items of a type that did not exist when the test started
br_countnew( type )
{
    n = 0;
    foreach ( item in level.br_items )
    {
        if ( isdefined( item ) && !isdefined( item.br_baseline ) && item.br_type == type )
            n++;
    }
    return n;
}

br_missingspecialties()
{
    missing = "";
    foreach ( key in level.br_perklist )
    {
        foreach ( s in level.br_perks[key].specialties )
        {
            if ( !self hasperk( s ) )
                missing = missing + s + " ";
        }
    }
    return missing;
}

// Every 2 s each bot in the lobby chooses a point, or leaves it as it is
br_marktest()
{
    kick = getdvarintdefault( "br_marktest", 0 ) == 2;
    first = level.numgametypereservedobjectives - level.releasedobjectives.size;
    round = 0;
    while ( level.br_phase == "lobby" )
    {
        wait 2;
        if ( !isdefined( level.br_prematchdone ) || !isdefined( level.br_lootready ) )
            continue;
        bots = [];
        foreach ( p in level.players )
        {
            if ( p is_bot() && isdefined( p.br_state ) && p.br_state == "lobby" )
                bots[bots.size] = p;
        }
        foreach ( bot in bots )
        {
            if ( isdefined( bot.br_spawnpos ) && randomint( 2 ) )
                continue;
            pos = br_randomdeploypos();
            if ( level.br_phase != "lobby" || !isdefined( bot ) || !isdefined( pos ) )
                break;
            bot.br_spawnpos = pos;
            bot br_setspawnmarker( pos );
            wait 0.05;
        }
        br_marklog( "round" + round, first );
        round++;
        if ( kick && round == 4 && bots.size > 0 )
        {
            kick( bots[0] getentitynumber() );
            wait 1;
            br_marklog( "kicked", first );
        }
    }
    wait 1;
    br_marklog( "deployed", first );
    br_log( "marktest;done" );
}

br_marklog( when, first )
{
    own = 0;
    shared = 0;
    repeated = 0;
    ids = [];
    foreach ( p in level.players )
    {
        if ( isdefined( p.br_spawnobj ) )
        {
            own++;
            repeated = repeated + isinarray( ids, p.br_spawnobj );
            ids[ids.size] = p.br_spawnobj;
        }
        if ( isdefined( p.br_sharedobj ) )
        {
            shared++;
            repeated = repeated + isinarray( ids, p.br_sharedobj );
            ids[ids.size] = p.br_sharedobj;
        }
    }
    used = level.numgametypereservedobjectives - level.releasedobjectives.size - first;
    br_log( "marktest;" + when + ";players=" + level.players.size + ";own=" + own + ";shared=" + shared + ";repeated=" + repeated + ";used=" + used + ";before=" + first + ";free=" + br_objectivesfree() );
}

// Supply drops with a chance of 0, the one of the server and 100; then a bot that already
// has one perk picks Specialist up and dies, and another one dies with all the perks but one
br_perktest()
{
    level endon( "game_ended" );
    wait 4;
    a = level.br_alive[0];
    b = level.br_alive[1];
    a freezecontrols( 1 );
    b freezecontrols( 1 );
    br_testbaseline();
    chance = level.br_specialist;
    foreach ( c in strtok( "0 " + chance + " 100", " " ) )
    {
        level.br_specialist = int( c );
        found = 0;
        armor = 0;
        for ( i = 0; i < 200; i++ )
        {
            br_cratecontents( a.origin );
            found = found + br_countnew( "specialist" );
            armor = armor + br_countnew( "armor" );
            br_selftestcleanup();
            if ( i % 5 == 0 )
                wait 0.05;
        }
        br_log( "perktest;chance=" + c + ";crates=200;specialist=" + found + ";armor=" + armor );
    }
    level.br_specialist = chance;

    a br_giveperk( level.br_perklist[0] );
    br_log( "perktest;before;owned=" + a.br_perksowned.size + ";wants=" + a br_botwants( br_spawnspecialistitem( a.origin ) ) + ";missing=" + a br_missingspecialties() );
    br_selftestcleanup();
    a br_pickup( br_spawnspecialistitem( a.origin ) );
    wait 0.1;
    br_log( "perktest;after;owned=" + a.br_perksowned.size + "/" + level.br_perklist.size + ";missing=" + a br_missingspecialties() + ";left=" + br_countnew( "specialist" ) );
    item = br_spawnspecialistitem( a.origin );
    perk = br_spawnperkitem( a.origin, level.br_perklist[1] );
    wants = a br_botwants( item ) + a br_botwants( perk );
    a br_pickup( item );
    a br_pickup( perk );
    wait 0.1;
    br_log( "perktest;again;wants=" + wants + ";refused=" + ( br_countnew( "specialist" ) + br_countnew( "perk" ) ) );
    br_selftestcleanup();

    for ( i = 1; i < level.br_perklist.size; i++ )
        b br_giveperk( level.br_perklist[i] );
    b br_dropeverything();
    br_log( "perktest;dropall_but_one;specialist=" + br_countnew( "specialist" ) + ";perks=" + br_countnew( "perk" ) + "/" + ( level.br_perklist.size - 1 ) );
    br_selftestcleanup();
    a br_dropeverything();
    br_log( "perktest;drop_all;specialist=" + br_countnew( "specialist" ) + ";perks=" + br_countnew( "perk" ) + ";owned=" + a.br_perksowned.size );
    br_log( "perktest;done" );
}

// =====================================================================
//  MAP
// =====================================================================
br_testairdrops( n )
{
    level endon( "game_ended" );
    wait 3;
    for ( i = 0; i < n; i++ )
    {
        level thread br_airdrop();
        wait 1;
    }
}

// One bot is moved onto every loot item and every deploy point used, and whatever
// hurts it there is logged ("hazard;...", br_onplayerdamage): kill volumes outside
// the map, etc. The bot takes no damage. Ends with "hazardtest done;checked=N".
br_hazardtest()
{
    wait 3;
    bot = undefined;
    foreach ( p in level.br_alive )
    {
        if ( p is_bot() )
        {
            bot = p;
            break;
        }
    }
    if ( !isdefined( bot ) )
    {
        br_log( "hazardtest;no bot" );
        return;
    }
    // The others too: with only one left, the match would end before the test does. The
    // tested one is not invulnerable, or nothing that hurts it would be logged.
    foreach ( p in level.br_alive )
    {
        p freezecontrols( 1 );
        if ( p != bot )
            p enableinvulnerability();
    }
    spots = [];
    names = [];
    foreach ( item in level.br_items )
    {
        spots[spots.size] = item.origin;
        names[names.size] = "item_" + item.br_type;
    }
    foreach ( pos in level.br_deployused )
    {
        spots[spots.size] = pos;
        names[names.size] = "deploy";
    }
    foreach ( pos in level.br_lootpoints )
    {
        spots[spots.size] = pos;
        names[names.size] = "lootpoint";
    }
    // br_hazardtest 2: also random ground points over the whole map (no
    // reachability filter), to find what kills a player outside the map
    if ( getdvarint( "br_hazardtest" ) == 2 )
    {
        for ( t = 0; t < 600 && spots.size < 500; t++ )
        {
            ang = randomint( 360 );
            off = anglestoforward( ( 0, ang, 0 ) ) * randomfloat( level.br_startradius );
            g = br_groundpos( level.br_center + ( off[0], off[1], 0 ) );
            if ( !isdefined( g ) )
                continue;
            spots[spots.size] = g;
            if ( isdefined( br_reachablepos( g ) ) )
                names[names.size] = "random_reachable";
            else
                names[names.size] = "random_unreachable";
        }
    }
    for ( i = 0; i < spots.size; i++ )
    {
        if ( !isalive( bot ) )
            break;
        bot.br_hazardtest = names[i];
        bot setorigin( spots[i] + ( 0, 0, 4 ) );
        wait 0.6;
    }
    bot.br_hazardtest = undefined;
    br_log( "hazardtest done;checked=" + spots.size );
}

// Can every item be seen and picked up from a place where a player can stand? First
// the loot of the map, then what a bot drops standing against a wall. Also counts the
// models that go through a wall. Ends with "loottest;done;...".
br_loottest()
{
    level endon( "game_ended" );
    wait 2;
    bot = undefined;
    foreach ( p in level.br_alive )
    {
        if ( p is_bot() )
            bot = p;
    }
    if ( !isdefined( bot ) )
    {
        br_log( "loottest;done;no bot" );
        return;
    }
    // All of them: another bot with a knife would end the match before the test does
    foreach ( p in level.br_alive )
        p freezecontrols( 1 );
    br_testbaseline();
    items = [];
    foreach ( item in level.br_items )
        items[items.size] = item;
    result = "map" + bot br_loottestcheck( items, "map" );

    // Two rounds: the items are thrown with a random turn and push
    for ( round = 0; round < 2; round++ )
    {
        for ( i = 0; i < 12 && i < level.br_lootpoints.size; i++ )
        {
            stand = br_loottestwall( level.br_lootpoints[i] );
            if ( !isdefined( stand ) )
                continue;
            bot setorigin( stand );
            wait 0.05;
            before = level.br_items.size;
            bot br_giveweapon( "ballista_mp", 0, 5, 5 );
            bot br_giveweapon( "svu_mp", 0, 5, 5 );
            bot.br_pool["ar"] = 30;
            bot.br_armor = 50;
            bot.br_sticks = 1;
            bot.br_perksowned[level.br_perklist[0]] = 1;
            bot br_givethrowable( "frag_grenade_mp", 1 );
            bot br_dropeverything();
            bot takeallweapons();
            bot br_giveweapon( "dsr50_mp", 0, 5, 5 );
            bot br_dropweapon( "dsr50_mp" );
            for ( k = before; k < level.br_items.size; k++ )
                level.br_items[k].br_teststand = stand;
            wait 0.05;
        }
        wait 9;         // br_tosscheck() takes up to 3.5, and again if another item moves it
        items = [];
        foreach ( item in level.br_items )
        {
            if ( !isdefined( item.br_baseline ) )
                items[items.size] = item;
        }
        result = result + ";drop" + round + bot br_loottestcheck( items, "drop" );
        br_selftestcleanup();
        wait 0.1;
    }
    br_log( "loottest;done;" + result );
}

// Checks each item from the first place around it where a player can stand and see it
br_loottestcheck( items, kind )
{
    lost = 0;
    walls = 0;
    foreach ( n, item in items )
    {
        seen = self br_loottestfind( item );
        if ( !seen )
        {
            // Something that moves can be in the way (the cable cars of Downhill)
            wait 1;
            seen = self br_loottestfind( item );
            br_log( "loottest;retry;" + item.br_type + ";" + item.origin + ";seen=" + seen );
        }
        free = br_itemfree( item );
        if ( !seen )
            lost++;
        if ( free < 1 )
            walls++;
        if ( !seen || free < 1 )
        {
            from = "-";
            if ( isdefined( item.br_teststand ) )
                from = item.br_teststand;
            br_log( "loottest;" + kind + ";" + item.br_type + ";seen=" + seen + ";free=" + free + ";pos=" + item.origin + ";ang=" + item.angles + ";from=" + from );
        }
        if ( n % 4 == 0 )
            wait 0.05;
    }
    return ";items=" + items.size + ";lost=" + lost + ";walls=" + walls;
}

// Is there a place around the item where a player can stand and see it?
br_loottestfind( item )
{
    if ( isdefined( item.br_teststand ) && self br_loottestsee( item, item.br_teststand ) )
        return 1;
    foreach ( d in strtok( "0 20 28 40 70", " " ) )
    {
        for ( yaw = 0; yaw < 360; yaw = yaw + 30 )
        {
            // Out of the way for a moment: some items are solid for the traces
            // that look for the floor
            pos = item.origin;
            item.origin = pos + ( 0, 0, 5000 );
            stand = br_reachablepos( pos - ( 0, 0, 8 ) + anglestoforward( ( 0, yaw, 0 ) ) * int( d ) );
            item.origin = pos;
            if ( isdefined( stand ) && self br_loottestsee( item, stand ) )
                return 1;
            if ( d == "0" )
                break;
        }
    }
    return 0;
}

// Would a player standing there, looking at the item, get it? (br_finditeminview)
br_loottestsee( item, stand )
{
    return distance( stand, item.origin ) <= 110 && br_itemseen( stand + ( 0, 0, 60 ), item );
}

// Where a player walking from pos towards the nearest wall ends up, against it
br_loottestwall( pos )
{
    best = undefined;
    bestd = 300;
    up = ( 0, 0, 18 );
    for ( yaw = 0; yaw < 360; yaw = yaw + 45 )
    {
        end = playerphysicstrace( pos + up, pos + up + anglestoforward( ( 0, yaw, 0 ) ) * 300 );
        d = distance( end, pos + up );
        if ( d >= bestd )
            continue;
        stand = br_reachablepos( end );
        if ( !isdefined( stand ) )
            continue;
        best = stand;
        bestd = d;
    }
    return best;
}

// Follows the wall of a whole match, with nobody dying: how far it is from the edge that
// hurts ("err", and "off" for the center), "late": times a player was past the wall as it
// is seen for more than 0.15 s without the red screen, and "fast": hits less than a second
// after another. Ends with "walltest;done", once the zone is closed and the wall gone.
br_walltest()
{
    level endon( "game_ended" );
    while ( !isdefined( level.br_wall ) )
        wait 0.05;
    foreach ( p in level.players )
    {
        p enableinvulnerability();
        p.br_walltestpast = 0;
        p.br_walltesthit = 0;
    }
    checks = 0;
    err = 0;
    off = 0;
    touches = 0;
    late = 0;
    hits = 0;
    fast = 0;
    models = 1;
    last = level.br_wall;
    while ( isdefined( level.br_wall ) )
    {
        wall = level.br_wall;
        if ( wall != last )
            models++;
        last = wall;
        // From where the model is, not from the numbers that moved it
        radius = ( wall.br_index + 1 ) * 180 - ( wall.origin[2] - level.br_wallground - 300 ) / 50;
        edge = br_walledge();
        err = max( err, abs( radius - edge["radius"] ) );
        off = max( off, distance2d( wall.origin, edge["center"] ) );
        checks++;
        foreach ( p in level.players )
        {
            if ( p.br_state != "alive" || !isdefined( p.br_walltestpast ) )
                continue;
            if ( distance2d( p.origin, wall.origin ) <= radius )
                p.br_walltestpast = 0;
            else
            {
                p.br_walltestpast++;
                if ( p.br_walltestpast == 1 )
                    touches++;
                if ( p.br_walltestpast == 4 && !p.br_outside )
                    late++;
            }
            if ( isdefined( p.br_lastdmgstorm ) && p.br_lastdmgstorm != p.br_walltesthit )
            {
                hits++;
                if ( p.br_lastdmgstorm - p.br_walltesthit < 1000 )
                    fast++;
                p.br_walltesthit = p.br_lastdmgstorm;
            }
        }
        wait 0.05;
    }
    br_log( "walltest;done;radius=" + int( level.br_stormradius ) + ";checks=" + checks + ";models=" + models + ";err=" + err + ";off=" + off + ";touches=" + touches + ";late=" + late + ";hits=" + hits + ";fast=" + fast );
}

// Takes a bot through several healths, up and down. Ends with "bloodtest;done;bad=".
br_bloodtest()
{
    level endon( "game_ended" );
    bot = level.br_alive[0];
    bot endon( "disconnect" );
    foreach ( p in level.players )
        p enableinvulnerability();
    bad = 0;
    healths = strtok( "125 76 75 38 37 1 41 81 30 110 125", " " );
    bloods = strtok( "0 0 0.25 0.25 0.9 0.9 0.25 0 0.9 0 0", " " );
    foreach ( i, h in healths )
    {
        bot.br_sticks = 0;      // it would use a medkit in the middle
        bot.health = int( h );
        wait 0.3;
        if ( bot.br_blood != float( bloods[i] ) )
            bad++;
        br_log( "bloodtest;health=" + bot.health + ";blood=" + bot.br_blood + ";want=" + bloods[i] );
    }
    wait 1.5;
    br_log( "bloodtest;done;bad=" + bad );
}

// Where a bot out of the zone would walk to. Draws the circles of 12 matches and, for each
// circle, 3 random floors out of it. For each phase, with the point looked for from the
// sky ("sky", br_walkablepos) and on every floor ("floors", br_floorinside): times with no
// target, with one too far out for the bot to stop there, and with no path to it.
// "empty": times no floor was far enough inside the circle. Ends with "zonetest;done".
br_zonetest()
{
    level endon( "game_ended" );
    while ( !isdefined( level.br_floors ) )
        wait 0.5;
    radii = br_zoneradii();
    total = [];
    empty = [];
    bad = [];
    for ( p = 0; p < radii.size - 1; p++ )
    {
        total[p] = 0;
        empty[p] = 0;
        for ( k = 0; k < 6; k++ )
            bad[p * 6 + k] = 0;
    }
    for ( m = 0; m < 12; m++ )
    {
        center = level.br_center;
        radius = level.br_startradius;
        for ( p = 0; p < radii.size - 1; p++ )
        {
            next = level.br_startradius * radii[p + 1];
            center = br_nextzone( center, radius, next, level.br_floors );
            radius = next;
            outside = [];
            inside = 0;
            foreach ( f in level.br_floors )
            {
                d = distance2d( f, center );
                if ( d >= radius * 0.85 )
                    outside[outside.size] = f;
                if ( d < radius * 0.5 )
                    inside = 1;
            }
            for ( i = 0; i < 3 && outside.size > 0; i++ )
            {
                from = outside[randomint( outside.size )];
                total[p]++;
                empty[p] += !inside;
                dir = vectornormalize( ( from[0] - center[0], from[1] - center[1], 0 ) );
                to = br_walkablepos( center + dir * ( radius * 0.4 ) );
                if ( !isdefined( to ) )
                    to = br_walkablepos( center );
                k = br_zonetestcheck( from, to, center, radius );
                if ( k < 3 )
                    bad[p * 6 + k]++;
                wait 0.05;
                to = br_floorinside( center, radius, from );
                k = br_zonetestcheck( from, to, center, radius );
                if ( k < 3 )
                    bad[p * 6 + 3 + k]++;
                if ( k != 3 && ( k != 1 || inside ) )
                {
                    if ( !isdefined( to ) )
                        to = "none";
                    br_log( "zonetest;bad=" + k + ";from=" + from + ";to=" + to + ";center=" + center + ";radius=" + int( radius ) );
                }
                wait 0.05;
            }
        }
    }
    for ( p = 0; p < radii.size - 1; p++ )
    {
        b = p * 6;
        br_log( "zonetest;" + int( radii[p + 1] * 100 + 0.5 ) + ";n=" + total[p] + ";empty=" + empty[p] + ";sky;none=" + bad[b] + ";out=" + bad[b + 1] + ";nopath=" + bad[b + 2] + ";floors;none=" + bad[b + 3] + ";out=" + bad[b + 4] + ";nopath=" + bad[b + 5] );
    }
    br_log( "zonetest;done" );
}

// 0: no target, 1: it is too far out, 2: there is no path to it, 3: good
br_zonetestcheck( from, to, center, radius )
{
    if ( !isdefined( to ) )
        return 0;
    if ( !findpath( from, to, undefined, 0, 1 ) )
        return 2;
    if ( distance2d( to, center ) >= radius * 0.6 )
        return 1;
    return 3;
}

// Draws the circles of 200 matches with the centers anywhere ("random") and as in a real
// match ("floors", br_nextzone). For each:
//   off     matches whose last center is not on ground a player can reach (br_circleground)
//   far     how many of those are more than 200 units away from any floor
//   dry     circles before the last one with no floor in their inner half
//   out     circles that are not whole inside the one before
//   nodrop  supply drops (two per match) with no place to land
//   indoor  supply drops that land under a roof, for lack of a better place
//   spots, most   the play area is cut in squares of an eighth of the first radius: how many
//           of them got a last center, and the most times one of them did
//   dist    from the last center to the map's, on average (100: the first radius)
// "cells" is how many of those squares have any floor. Ends with "circletest;done".
br_circletest()
{
    level endon( "game_ended" );
    while ( !isdefined( level.br_floors ) )
        wait 0.5;
    // The items would stop the traces that look for the ground
    foreach ( item in level.br_items )
        item delete();
    level.br_items = [];
    radii = br_zoneradii();
    cells = [];
    foreach ( f in level.br_floors )
        cells[br_circlecell( f )] = 1;
    for ( m = 0; m < 2; m++ )
    {
        name = "random";
        floors = undefined;
        if ( m )
        {
            name = "floors";
            floors = level.br_floors;
        }
        off = 0;
        far = 0;
        dry = 0;
        out = 0;
        nodrop = 0;
        indoor = 0;
        most = 0;
        dist = 0;
        spots = [];
        for ( n = 0; n < 200; n++ )
        {
            center = level.br_center;
            radius = level.br_startradius;
            for ( i = 1; i < radii.size; i++ )
            {
                nextradius = level.br_startradius * radii[i];
                next = br_nextzone( center, radius, nextradius, floors );
                if ( distance2d( next, center ) + nextradius > radius + 1 )
                    out++;
                if ( nextradius > 0 && br_circlegap( next ) >= nextradius * 0.5 )
                    dry++;
                center = next;
                radius = nextradius;
                if ( i != 1 && i != 3 )
                    continue;
                drop = br_droppos( center, radius );
                if ( !isdefined( drop ) )
                {
                    nodrop++;
                    continue;
                }
                sky = br_groundpos( drop );
                if ( !isdefined( sky ) || abs( sky[2] - drop[2] ) >= 24 )
                    indoor++;
            }
            if ( !br_circleground( center ) )
            {
                off++;
                if ( br_circlegap( center ) > 200 )
                    far++;
                if ( m )
                    br_log( "circletest;bad=" + center + ";gap=" + int( br_circlegap( center ) ) );
            }
            cell = br_circlecell( center );
            if ( !isdefined( spots[cell] ) )
                spots[cell] = 0;
            spots[cell]++;
            most = max( most, spots[cell] );
            dist += distance2d( center, level.br_center ) / level.br_startradius / 2;
            wait 0.05;
        }
        br_log( "circletest;" + name + ";n=200;off=" + off + ";far=" + far + ";dry=" + dry + ";out=" + out + ";nodrop=" + nodrop + ";spots=" + spots.size + ";cells=" + cells.size + ";most=" + most + ";dist=" + int( dist ) + ";indoor=" + indoor );
    }
    br_log( "circletest;done" );
}

// Clicks on and around every floor of the map: how many land on the very point ("exact"),
// how far from it they land on average ("moved") and how far they would if all of them went
// to the nearest node ("node"). Ends with "deploytest;done".
br_deploytest()
{
    level endon( "game_ended" );
    while ( !isdefined( level.br_floors ) || level.br_floors.size == 0 )
        wait 0.5;
    wait 5;
    clicks = 0;
    none = 0;
    exact = 0;
    bad = 0;
    moved = 0;
    nodemoved = 0;
    foreach ( f in level.br_floors )
    {
        click = f + ( randomintrange( -90, 91 ), randomintrange( -90, 91 ), 0 );
        node = br_walkablepos( click );
        pos = br_deploypos( click );
        clicks++;
        if ( !isdefined( pos ) )
            none++;
        else
        {
            d = distance2d( pos, click );
            if ( d < 1 )
                exact++;
            moved += d;
            if ( isdefined( node ) )
                nodemoved += distance2d( node, click );
            if ( !br_connected( pos ) || !br_checkground( pos, 60, 20 ) )
            {
                bad++;
                br_log( "deploytest;BAD;" + pos );
            }
        }
        wait 0.05;
    }
    landed = max( clicks - none, 1 );
    br_log( "deploytest;done;clicks=" + clicks + ";none=" + none + ";exact=" + exact + ";bad=" + bad + ";moved=" + int( moved / landed ) + ";node=" + int( nodemoved / landed ) );
}

// Can a player stand and walk to this exact place, on any floor?
br_circleground( pos )
{
    foreach ( f in level.br_floors )
    {
        if ( distance2d( f, pos ) < 200 && isdefined( br_reachablepos( ( pos[0], pos[1], f[2] ) ) ) )
            return 1;
    }
    return 0;
}

// Distance to the closest floor
br_circlegap( pos )
{
    best = 999999;
    foreach ( f in level.br_floors )
        best = min( best, distance2d( f, pos ) );
    return best;
}

br_circlecell( pos )
{
    side = level.br_startradius / 8;
    return "" + int( ( pos[0] - level.br_center[0] ) / side + 100 ) + "," + int( ( pos[1] - level.br_center[1] ) / side + 100 );
}

// Writes to the log every navigation node where a player or a supply drop can land (a
// click can also land between them, br_deploypos) and every place where loot can
// appear, to draw them over the minimap (tools/draw_map.py). Two separate checks tell
// whether each one is in the play area:
//   to, from  the bots' navigation finds a path to / from the map's spawns
//   walk      the place was reached by br_dumpwalk, which does not use the nodes
br_dumpmap()
{
    while ( !isdefined( level.br_lootready ) )
        wait 0.05;
    // The items would stop the traces that look for the ground
    foreach ( item in level.br_items )
        item delete();
    level.br_items = [];
    corners = getentarray( "minimap_corner", "targetname" );
    foreach ( c in corners )
        br_log( "map;corner;" + c.origin );
    br_log( "map;northyaw;" + getnorthyaw() + ";aspect;" + getdvarfloat( "scr_RequiredMapAspectratio" ) + ";center;" + level.br_center + ";startradius;" + level.br_startradius );
    foreach ( s in level.br_spawnorigins )
        br_log( "map;spawn;" + s );
    foreach ( p in level.br_lootpoints )
        br_log( "map;loot;" + p );
    br_dumpwalk();

    // A path to any of these is enough
    refs = br_farspawns( 4 );
    nodes = getallnodes();
    paths = 0;
    foreach ( n in nodes )
    {
        if ( n.type != "Path" )
            continue;
        paths++;
        g = br_nodeground( n );
        if ( isdefined( g ) )
            br_log( "map;deploy;" + g + br_dumpchecks( g, refs ) );
        if ( paths % 15 == 0 )
            wait 0.05;
    }
    br_log( "map;nodes;" + nodes.size + ";path;" + paths );

    // Loot appears up to 150 units from a node on each axis (br_spawnrandomloot),
    // on the node's floor
    cells = [];
    done = 0;
    foreach ( n in nodes )
    {
        if ( n.type != "Path" || !br_nodeconnected( n ) )
            continue;
        g = br_nodefloor( n );
        if ( !isdefined( g ) )
        {
            br_log( "map;badnode;" + n.origin + ";hazard=" + br_nearhazard( n.origin ) );
            continue;
        }
        br_log( "map;node;" + g + ";roof=" + br_dumproof( g ) );
        x0 = int( ( g[0] + 30000 ) / 64 );
        y0 = int( ( g[1] + 30000 ) / 64 );
        z0 = int( ( g[2] + 30000 ) / 64 );
        for ( x = x0 - 2; x <= x0 + 2; x++ )
        {
            for ( y = y0 - 2; y <= y0 + 2; y++ )
            {
                key = br_dumpcell( x, y, z0 );
                if ( isdefined( cells[key] ) )
                    continue;
                cells[key] = 1;
                p = br_reachablepos( ( x * 64 - 29968, y * 64 - 29968, g[2] ) );
                if ( isdefined( p ) )
                    br_log( "map;lootarea;" + p + br_dumpchecks( p, refs ) + ";roof=" + br_dumproof( p ) );
                done++;
                if ( done % 15 == 0 )
                    wait 0.05;
            }
        }
    }
    br_log( "map;done" );
}

// Is there anything over the place?
br_dumproof( pos )
{
    return !bullettracepassed( pos + ( 0, 0, 70 ), pos + ( 0, 0, 4000 ), 0, undefined );
}

br_dumpchecks( pos, refs )
{
    to = 0;
    from = 0;
    foreach ( r in refs )
    {
        if ( !to && findpath( pos, r, undefined, 0, 1 ) )
            to = 1;
        if ( !from && findpath( r, pos, undefined, 0, 1 ) )
            from = 1;
    }
    return ";to=" + to + ";from=" + from + ";walk=" + br_dumpwalked( pos );
}

br_dumpcell( x, y, z )
{
    return x + "_" + y + "_" + z;
}

// Walks over the whole map from its spawns with the player's hull, 48 units at a
// time: steps, jumps and falls. It does not climb ladders or mantle.
br_dumpwalk()
{
    level.br_walkcells = [];
    queue = [];
    foreach ( s in level.br_spawnorigins )
        queue[queue.size] = playerphysicstrace( s + ( 0, 0, 20 ), s - ( 0, 0, 60 ) );
    dirs = [];
    dirs[0] = ( 48, 0, 0 );
    dirs[1] = ( -48, 0, 0 );
    dirs[2] = ( 0, 48, 0 );
    dirs[3] = ( 0, -48, 0 );
    br_inithazards();
    // Own end counter: queue.size goes down when a used entry is cleared
    head = 0;
    tail = queue.size;
    cells = 0;
    while ( head < tail && cells < 16000 )
    {
        p = queue[head];
        queue[head] = undefined;
        head++;
        key = br_dumpcell( int( ( p[0] + 30000 ) / 48 ), int( ( p[1] + 30000 ) / 48 ), int( ( p[2] + 30000 ) / 48 ) );
        if ( isdefined( level.br_walkcells[key] ) )
            continue;
        level.br_walkcells[key] = p;
        cells++;
        foreach ( d in dirs )
        {
            land = br_dumpstep( p, p + d );
            if ( !isdefined( land ) )
                continue;
            key = br_dumpcell( int( ( land[0] + 30000 ) / 48 ), int( ( land[1] + 30000 ) / 48 ), int( ( land[2] + 30000 ) / 48 ) );
            if ( !isdefined( level.br_walkcells[key] ) )
            {
                queue[tail] = land;
                tail++;
            }
        }
        if ( cells % 40 == 0 )
            wait 0.05;
    }
    br_log( "map;walkcells;" + cells + ";left;" + ( tail - head ) );
}

// One step from p to q. Returns where the player ends up, undefined if blocked.
br_dumpstep( p, q )
{
    foreach ( h in strtok( "18 40 4", " " ) )
    {
        up = ( 0, 0, int( h ) );
        if ( distance( playerphysicstrace( p + up, q + up ), q + up ) > 1 )
            continue;
        land = playerphysicstrace( q + up, q - ( 0, 0, 400 ) );
        if ( land[2] < q[2] - 398 )
            return undefined;
        level.br_testent.origin = land + ( 0, 0, 20 );
        foreach ( t in level.br_hurttriggers )
        {
            if ( level.br_testent istouching( t ) )
                return undefined;
        }
        return land;
    }
    return undefined;
}

// Was the place reached by br_dumpwalk? Being close is not enough (the other side
// of a wall): one step from a reached spot must lead to it.
br_dumpwalked( pos )
{
    x = int( ( pos[0] + 30000 ) / 48 );
    y = int( ( pos[1] + 30000 ) / 48 );
    z = int( ( pos[2] + 30000 ) / 48 );
    for ( i = -1; i <= 1; i++ )
    {
        for ( j = -1; j <= 1; j++ )
        {
            for ( k = -1; k <= 1; k++ )
            {
                c = level.br_walkcells[br_dumpcell( x + i, y + j, z + k )];
                if ( !isdefined( c ) )
                    continue;
                land = br_dumpstep( c, ( pos[0], pos[1], c[2] ) );
                if ( isdefined( land ) && abs( land[2] - pos[2] ) < 30 )
                    return 1;
            }
        }
    }
    return 0;
}

// =====================================================================
//  DAMAGE (br_dmgtest)
//  Measures the real damage of every weapon and throwable. Both bots are
//  frozen and take no damage; every hit that reaches br_onplayerdamage is
//  logged ("dmgtest;hit;..."), already scaled by distance and body part.
//  Guns: magicbullet from known distances at known body parts of bot B.
//  Melee and throwables: bot A uses them for real. br_dmgtestapply lets a few
//  shots through to compare the logged damage with the health lost.
//  Ends with "BR;endgame;dmgtest" (compile_test.ps1 stops there).
// =====================================================================
br_dmgtest()
{
    wait 3;
    bots = [];
    foreach ( p in level.br_alive )
    {
        if ( isdefined( p ) && isalive( p ) && p is_bot() )
            bots[bots.size] = p;
    }
    if ( bots.size < 2 )
    {
        br_log( "dmgtest;skipped;bots=" + bots.size );
        return;
    }
    foreach ( bot in bots )
    {
        bot freezecontrols( 1 );
        bot.br_dmgtest = 1;
    }
    a = bots[0];
    b = bots[1];
    level.br_dmgtesta = a;

    // A spot with a clear horizontal line of fire as long as possible
    spot = undefined;
    yaw = 0;
    maxm = 0;
    lens = strtok( "4200 3000 2000 1200", " " );
    foreach ( l in lens )
    {
        len = int( l );
        for ( i = 0; i < level.br_lootpoints.size && !isdefined( spot ); i++ )
        {
            c = level.br_lootpoints[i];
            for ( y = 0; y < 360 && !isdefined( spot ); y = y + 15 )
            {
                dir = anglestoforward( ( 0, y, 0 ) );
                // Nothing at all in the way: bullets lose damage through thin
                // surfaces that bullettracepassed lets through
                if ( br_dmgtestclear( c + ( 0, 0, 12 ), dir * len ) && br_dmgtestclear( c + ( 0, 0, 48 ), dir * len ) && br_dmgtestclear( c + ( 0, 0, 70 ), dir * len ) )
                {
                    spot = c;
                    yaw = y;
                }
            }
        }
        if ( isdefined( spot ) )
        {
            br_log( "dmgtest;spot;" + spot + ";yaw=" + yaw + ";clear=" + ( len * 0.0254 ) + "m" );
            maxm = len * 0.0254;
            break;
        }
    }
    if ( !isdefined( spot ) )
    {
        br_log( "dmgtest;no spot" );
        return;
    }
    dir = anglestoforward( ( 0, yaw, 0 ) );
    b setorigin( spot );
    // B looks away from the shooter: from the front its arms cover the chest
    b setplayerangles( ( 0, yaw + 180, 0 ) );
    a setorigin( spot + dir * 200 + ( 0, 0, 8 ) );
    wait 1;

    part = getdvarintdefault( "br_dmgtestpart", 0 );    // 0: everything
    if ( getdvarint( "br_dmgtest" ) == 2 )
    {
        br_killtest( a, b, spot, dir, maxm, part );
        return;
    }

    // --- Guns: torso at every distance, every body part at 5 and 40 m ---
    dists = strtok( "1 3 5 8 10 13 15 18 20 23 25 28 30 35 40 45 50 60 75 90 105", " " );
    // tag:height offset (the head tag sits low: aim above it too)
    tags = strtok( "j_head:0 j_head:3 j_head:6 j_neck:0 j_spine4:0 j_spinelower:0 j_shoulder_le:0 j_elbow_le:0 j_hip_le:0 j_knee_le:0 j_ankle_le:0", " " );
    guns = [];
    foreach ( base in level.br_weaponlist )
        guns[guns.size] = base;
    variants = strtok( "mp7_mp hk416_mp scar_mp mk48_mp dsr50_mp svu_mp 870mcs_mp ksg_mp fiveseven_mp", " " );
    atts = strtok( "silencer extbarrel fmj", " " );
    foreach ( base in variants )
    {
        foreach ( att in atts )
        {
            if ( br_dmgtestallowed( base, att ) )
                guns[guns.size] = base + "+" + att;
        }
    }
    if ( part )
    {
        // The guns of this part: every other one, or none
        mine = [];
        foreach ( i, w in guns )
        {
            if ( i % 2 == part - 1 )
                mine[mine.size] = w;
        }
        guns = [];
        if ( part <= 2 )
            guns = mine;
    }
    br_log( "dmgtest;guns;" + guns.size );
    foreach ( w in guns )
    {
        foreach ( d in dists )
        {
            if ( int( d ) <= maxm )
                br_dmgtestfire( a, b, w, "j_spine4", int( d ), dir );
        }
        foreach ( tag in tags )
        {
            br_dmgtestfire( a, b, w, tag, 5, dir );
            br_dmgtestfire( a, b, w, tag, 40, dir );
        }
        br_log( "dmgtest;gunend;" + w );
    }

    // --- Which distance counts: where the bullet starts or where the shooter is ---
    foreach ( w in strtok( "fiveseven_mp mp7_mp scar_mp", " " ) )
    {
        if ( part > 1 )
            break;
        br_dmgtestfire( a, b, w, "j_spine4", 5, dir, 60 );
        br_dmgtestfire( a, b, w, "j_spine4", 60, dir, 5 );
        br_dmgtestfire( a, b, w, "j_spine4", 5, dir );
        br_dmgtestfire( a, b, w, "j_spine4", 60, dir );
    }

    // --- Logged damage against health actually lost ---
    b.br_dmgtestapply = 1;
    applies = strtok( "mp7_mp:j_spine4:3 fiveseven_mp:j_spine4:3 scar_mp:j_knee_le:10 870mcs_mp:j_spine4:20", " " );
    foreach ( s in applies )
    {
        if ( part > 1 )
            break;
        parts = strtok( s, ":" );
        b.health = b.maxhealth;
        before = b.health;
        br_dmgtestfire( a, b, parts[0], parts[1], int( parts[2] ), dir );
        wait 0.3;
        br_log( "dmgtest;apply;" + s + ";before=" + before + ";after=" + b.health + ";max=" + b.maxhealth );
        b.health = b.maxhealth;
    }
    b.br_dmgtestapply = undefined;

    // --- Melee: bot A hits B from 40 units with each weapon in hand ---
    melee = strtok( "knife_mp mp7_mp fiveseven_mp ksg_mp dsr50_mp mk48_mp", " " );
    foreach ( base in strtok( "fiveseven_mp mp7_mp", " " ) )
    {
        if ( br_dmgtestallowed( base, "tacknife" ) )
            melee[melee.size] = base + "+tacknife";
    }
    foreach ( w in melee )
    {
        if ( part && part != 3 )
            break;
        for ( n = 0; n < 2; n++ )
            br_dmgtestmelee( a, b, dir, w );
    }

    // --- Throwables dropped at known distances (magicgrenade) ---
    magic = strtok( "frag_grenade_mp:5 sticky_grenade_mp:3.5 concussion_grenade_mp:2.5 flash_grenade_mp:2.5", " " );
    gdists = strtok( "0.5 1.5 3 4.5 6 8", " " );
    foreach ( s in magic )
    {
        if ( part && part != 3 )
            break;
        parts = strtok( s, ":" );
        foreach ( d in gdists )
        {
            level.br_dmgtestshot = parts[0] + ";" + d + ";magic";
            br_log( "dmgtest;shot;" + level.br_dmgtestshot );
            a setorigin( spot + dir * 400 + ( 0, 0, 8 ) );
            a magicgrenade( parts[0], spot + dir * ( float( d ) / 0.0254 ) + ( 0, 0, 6 ), ( 0, 0, 0 ) );
            wait float( parts[1] );
        }
    }

    // --- Throwables used for real by bot A (lethal = button 1, tactical = 2) ---
    thrown = strtok( "satchel_charge_mp:1 claymore_mp:1 bouncingbetty_mp:1 hatchet_mp:1 proximity_grenade_mp:2 frag_grenade_mp:1", " " );
    foreach ( s in thrown )
    {
        if ( part && part != 4 )
            break;
        parts = strtok( s, ":" );
        foreach ( d in strtok( "3 6", " " ) )
            br_dmgtestthrow( a, b, dir, spot, parts[0], int( d ), int( parts[1] ) );
    }

    level.br_dmgtestshot = undefined;
    br_log( "dmgtest;done" );
    wait 1;
    br_log( "endgame;dmgtest" );
}

// br_dmgtest 2: bot A shoots bot B until it dies, with every gun and rarity, at 5, 10, 20
// and 40 m to the torso and at 10 m to the head, without armor and with all of it. Every
// hit goes through the whole br_onplayerdamage and takes real health; only the last one
// is held back, so that the match goes on. At the end, one real death.
// "killtest;gun;rarity;meters;tag;armor;shots;armor left;hits of each shot;body part"
br_killtest( a, b, spot, dir, maxm, part )
{
    b.br_dmgtest = undefined;
    count = 0;
    foreach ( i, w in level.br_weaponlist )
    {
        if ( part && i % 8 != part - 1 )
            continue;
        rarities = 5;
        if ( level.br_weapons[w].tier == 0 )
            rarities = 1;
        for ( r = 0; r < rarities; r++ )
        {
            a.br_rarity[w] = r;
            foreach ( s in strtok( "5:j_spine4:0 10:j_spine4:0 20:j_spine4:0 40:j_spine4:0 10:j_head:3", " " ) )
            {
                p = strtok( s, ":" );
                if ( int( p[0] ) > maxm )
                    continue;
                br_killtestrun( a, b, spot, dir, w, r, int( p[0] ), p[1] + ":" + p[2], 0 );
                br_killtestrun( a, b, spot, dir, w, r, int( p[0] ), p[1] + ":" + p[2], level.br_maxarmor );
                count = count + 2;
            }
        }
        a.br_rarity[w] = undefined;
    }
    // A real death, with a legendary Ballista and no armor: one shot
    b.br_armor = 0;
    b.health = b.maxhealth;
    a.br_rarity["ballista_mp"] = 4;
    br_dmgtestfire( a, b, "ballista_mp", "j_spine4", 10, dir );
    wait 0.2;
    br_log( "killtest;real;dead=" + ( !isalive( b ) ) );
    br_log( "killtest;done;" + count );
}

br_killtestrun( a, b, spot, dir, w, r, d, tag, armor )
{
    b setorigin( spot );
    b.health = b.maxhealth;
    b.br_armor = armor;
    b.br_killtest = 0;       // 1 once a hit kills
    b.br_killtestloc = "none";
    wait 0.05;
    hits = "";
    shots = 0;
    // Out of range (shotguns): three shots without a hit are enough
    while ( !b.br_killtest && shots < 60 && ( shots < 3 || hits != "0,0,0," ) )
    {
        shots++;
        b.br_killtesthits = 0;
        br_dmgtestfire( a, b, w, tag, d, dir, d, 0.05 );
        hits = hits + b.br_killtesthits + ",";
    }
    br_log( "killtest;" + w + ";" + r + ";" + d + ";" + tag + ";" + armor + ";" + shots + ";" + b.br_armor + ";" + hits + ";" + b.br_killtestloc );
    b.br_killtest = undefined;
}

// From br_onplayerdamage, with what this hit takes off after the armor
br_killtestrecord( idamage, shitloc )
{
    if ( self.br_killtest )
        return 0;            // pellets of the shot that already killed
    self.br_killtesthits++;
    self.br_killtestloc = shitloc;
    if ( idamage < self.health )
        return idamage;
    self.br_killtest = 1;
    return 0;
}

br_dmgtestallowed( base, att )
{
    if ( !isdefined( level.br_allowedatt[base] ) )
        return 0;
    foreach ( x in level.br_allowedatt[base] )
    {
        if ( x == att )
            return 1;
    }
    return 0;
}

br_dmgtestclear( start, delta )
{
    tr = bullettrace( start, start + delta, 0, undefined );
    return tr["fraction"] == 1;
}

br_dmgtestfire( a, b, w, tag, d, dir, ad, pause )
{
    parts = strtok( tag, ":" );
    target = b gettagorigin( parts[0] );
    if ( parts.size > 1 )
        target = target + ( 0, 0, int( parts[1] ) );
    start = target + dir * ( d / 0.0254 );
    level.br_dmgtestshot = w + ";" + d + ";" + tag;
    // The shooter stands 1.5 m to the side of where the bullet starts (damage
    // falloff may use its position), never in the line of fire: its body there
    // from the previous shot would take damage off the bullet (penetration).
    // ad: put the shooter at another distance (to tell which one counts)
    if ( !isdefined( ad ) )
        ad = d;
    else
        level.br_dmgtestshot = level.br_dmgtestshot + ";shooter=" + ad;
    br_log( "dmgtest;shot;" + level.br_dmgtestshot );
    side = anglestoright( vectortoangles( dir ) ) * 60;
    eye = a geteye();
    a setorigin( target + dir * ( ad / 0.0254 ) + side - ( 0, 0, eye[2] - a.origin[2] ) );
    magicbullet( w, start, target, a );
    if ( !isdefined( pause ) )
        pause = 0.1;
    wait pause;
}

br_dmgtestmelee( a, b, dir, w )
{
    a setorigin( b.origin + dir * 40 );
    a giveweapon( w );
    a switchtoweapon( w );
    wait 1.5;
    a setplayerangles( vectortoangles( b.origin + ( 0, 0, 40 ) - a geteye() ) );
    level.br_dmgtestshot = "melee;" + w + ";cur=" + a getcurrentweapon();
    br_log( "dmgtest;shot;" + level.br_dmgtestshot );
    a freezecontrols( 0 );
    a pressmelee();
    wait 1;
    a freezecontrols( 1 );
    if ( w != "knife_mp" )
        a takeweapon( w );
}

br_dmgtestthrow( a, b, dir, spot, w, d, button )
{
    a setorigin( spot + dir * ( d / 0.0254 ) + ( 0, 0, 8 ) );
    a br_givethrowable( w, 2 );
    wait 0.5;
    a setplayerangles( vectortoangles( b.origin + ( 0, 0, 30 ) - a geteye() ) );
    a.br_dmgtestlast = undefined;
    a thread br_dmgtestcatch();
    level.br_dmgtestshot = w + ";" + d + ";throw";
    br_log( "dmgtest;shot;" + level.br_dmgtestshot );
    a freezecontrols( 0 );
    a pressattackbutton( button );
    wait 2;
    a freezecontrols( 1 );
    // A walks away so its own explosives (C4) do not hit it
    a setorigin( spot + dir * 600 + ( 0, 0, 8 ) );
    wait 1;
    // C4 needs its owner; claymore, Betty and shock only go off when the enemy
    // moves (velocity > 3) and B stands still: set them off by hand
    if ( w == "satchel_charge_mp" || w == "claymore_mp" || w == "bouncingbetty_mp" || w == "proximity_grenade_mp" )
    {
        if ( !isdefined( a.br_dmgtestlast ) )
            a.br_dmgtestlast = br_dmgtestnearestgrenade( b.origin );
        if ( isdefined( a.br_dmgtestlast ) )
        {
            br_log( "dmgtest;detonate;" + w + ";dist=" + int( distance( a.br_dmgtestlast.origin, b.origin ) * 2.54 ) / 100.0 );
            a.br_dmgtestlast detonate( a );
        }
    }
    wait 4;
    a notify( "br_dmgtestcatch" );
    br_log( "dmgtest;thrown;" + w + ";" + d + ";fired=" + isdefined( a.br_dmgtestlast ) );
}

br_dmgtestnearestgrenade( pos )
{
    best = undefined;
    foreach ( g in getentarray( "grenade", "classname" ) )
    {
        if ( distance( g.origin, pos ) < 400 && ( !isdefined( best ) || distance( g.origin, pos ) < distance( best.origin, pos ) ) )
            best = g;
    }
    return best;
}

br_dmgtestcatch()
{
    self endon( "br_dmgtestcatch" );
    self waittill( "grenade_fire", ent, name );
    self.br_dmgtestlast = ent;
}

// Called by br_onplayerdamage for the test bots: log the hit, take no damage
// (unless br_dmgtestapply and it does not kill)
br_dmgtestrecord( einflictor, eattacker, idamage, smeansofdeath, sweapon, shitloc )
{
    dist = "?";
    if ( isdefined( einflictor ) && isdefined( einflictor.origin ) && einflictor != eattacker )
        dist = int( distance( einflictor.origin, self.origin ) * 2.54 ) / 100.0;
    shot = "none";
    if ( isdefined( level.br_dmgtestshot ) )
        shot = level.br_dmgtestshot;
    who = "b";
    if ( isdefined( level.br_dmgtesta ) && self == level.br_dmgtesta )
        who = "a";
    if ( isdefined( eattacker ) && eattacker == self )
        who = who + "_self";
    att = "?";
    if ( isdefined( eattacker ) && isdefined( eattacker.origin ) )
        att = int( distance( eattacker.origin, self.origin ) * 2.54 ) / 100.0;
    // What the reduction makes of this hit, with a common gun and with a legendary one
    red = self br_reducedamage( einflictor, undefined, idamage, smeansofdeath, sweapon );
    leg = red;
    if ( isdefined( eattacker ) && isplayer( eattacker ) )
    {
        old = eattacker.br_rarity[sweapon];
        eattacker.br_rarity[sweapon] = 4;
        leg = self br_reducedamage( einflictor, eattacker, idamage, smeansofdeath, sweapon );
        eattacker.br_rarity[sweapon] = old;
    }
    br_log( "dmgtest;hit;" + shot + ";att=" + att + ";w=" + sweapon + ";mod=" + smeansofdeath + ";loc=" + shitloc + ";dmg=" + idamage + ";infl=" + dist + ";who=" + who + ";hp=" + self.health + ";red=" + red + ";leg=" + leg );
    if ( isdefined( self.br_dmgtestapply ) && idamage < self.health )
        return idamage;
    return 0;
}
