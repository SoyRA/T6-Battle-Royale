// =====================================================================
//  Battle Royale T6 - Bots: looting, staying in the zone, healing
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
#include scripts\mp\br\br_hud;
#include scripts\mp\br\br_lang;
#include scripts\mp\br\br_rules;
#include scripts\mp\br\br_debug;
#include scripts\mp\br\br_tests;

// =====================================================================
//  BOTS
//  BO2's own bot AI keeps doing the fighting: it shoots with the current
//  weapon while it has ammo and only melees without it. This layer adds
//  goals on top of it with addgoal(): the zone (priority 4, the same as
//  combat) and loot (priority 2: above wandering, below combat). With nothing
//  to pick up nearby, it walks around the zone.
//  Bots pick items up through br_pickup(), the same path as humans, so a
//  bot and a player can never both get the same item.
// =====================================================================
br_botthink()
{
    self endon( "disconnect" );
    self endon( "death" );
    self.br_bottarget = undefined;
    self.br_botskip = [];
    self.br_botroampos = undefined;
    self.br_botroamend = undefined;
    self.br_botlootprio = 2;
    self.br_botgoalprio = 2;
    for ( ;; )
    {
        wait 0.5;
        if ( level.br_gameover || self.br_state != "alive" )
            continue;
        if ( getdvarintdefault( "br_bottrace", 0 ) )
            self br_bottrace();

        // 0) Anything wanted within reach is picked up on the way, whatever the
        // bot is doing: otherwise an unarmed bot runs past loot while it goes
        // for another item or chases somebody with the knife
        if ( self br_botgrabnear() )
            continue;

        // 1) Zone: outside the circle (or the next one) everything else waits
        if ( self br_botzone() )
            continue;

        // 2) Heal when hurt and nobody is shooting at us
        if ( self.health < level.br_maxhealth - 45 && self.br_sticks > 0 && !self br_bothasenemy() )
        {
            self br_botrelease();
            self br_botstoproam();
            br_log( "botheal;" + self.name + ";health=" + self.health );
            self br_usemedkit();
            continue;
        }

        // 3) Fighting: BO2's combat AI drives; unarmed bots still try to loot
        if ( self br_bothasenemy() && self br_botarmed() )
        {
            self br_botrelease();
            self br_botstoproam();
            continue;
        }

        // 4) Loot. BO2's own goals (enemy_patrol, cover, flee: priority 2-4) win
        // over a priority 2 loot goal, even without a visible enemy: an unarmed
        // bot could spend the whole match without a weapon, or two of them stand
        // facing each other across a counter. So the unarmed drop the chase and
        // loot at priority 4, unless an enemy is within knife reach.
        self.br_botlootprio = 2;
        knife = self br_bothasenemy() && distance( self.origin, self.bot.threat.entity.origin ) <= 150;
        if ( !knife && ( !self br_botarmed() || self br_bothasenemy() ) )
        {
            self cancelgoal( "flee" );
            self.br_botlootprio = 4;
            self cancelgoal( "enemy_patrol" );
            self cancelgoal( "cover" );
            if ( !self br_botarmed() )
                self br_botforgetenemy();
            if ( isdefined( self.br_bottarget ) && self.br_botgoalprio != 4 )
                self br_botrelease();   // re-issue the current target at the new priority
        }
        self br_botloot();
    }
}

br_bothasenemy()
{
    return isdefined( self.bot ) && isdefined( self.bot.threat ) && isdefined( self.bot.threat.entity );
}

// With no weapon, BO2's AI chases whoever the bot sees, knife in hand, and asks for it
// again on every frame. Between that and our goal (the zone, or a weapon) the bot stood
// still for up to half a minute. Out of knife reach, it forgets that enemy for a while.
br_botforgetenemy()
{
    if ( !self br_bothasenemy() || distance( self.origin, self.bot.threat.entity.origin ) <= 150 )
        return;
    self maps\mp\bots\_bot_combat::threat_ignore( self.bot.threat.entity, 3 );
    self maps\mp\bots\_bot_combat::bot_clear_enemy();
    self cancelgoal( "enemy_patrol" );
}

br_botarmed()
{
    for ( i = 0; i < 2; i++ )
    {
        w = self.br_slots[i];
        if ( isdefined( w ) && self getweaponammoclip( w ) + self getweaponammostock( w ) > 0 )
            return 1;
    }
    return 0;
}

// --- Zone ---------------------------------------------------------------
// Returns 1 while the bot is walking back into the zone
br_botzone()
{
    if ( !isdefined( level.br_stormcenter ) )
        return 0;
    center = level.br_stormcenter;
    radius = level.br_stormradius;
    // Once the next circle is known, aim for it (it is inside the current one)
    if ( isdefined( level.br_stormnextcenter ) )
    {
        center = level.br_stormnextcenter;
        radius = level.br_stormnextradius;
    }
    d = distance2d( self.origin, center );
    // Start walking in beyond 85% of the radius and keep going until 60%:
    // a single threshold made bots stop right at the edge and step out again
    limit = radius * 0.85;
    if ( isdefined( self.br_botzonetime ) )
        limit = radius * 0.6;
    instorm = distance2d( self.origin, level.br_stormcenter ) > level.br_stormradius;
    // The last circle closes to nothing: being next to its center is being in, or the
    // bots would keep walking to a zone that is not there instead of playing
    if ( radius <= 0 )
    {
        limit = 200;
        if ( instorm && level.br_stormradius > 0 )
            limit = min( limit, level.br_stormradius * 0.6 );
    }
    if ( d < limit )
    {
        self br_botleavezone();
        return 0;
    }
    // In the storm: whoever is in a fight fights, BO2's combat AI drives. The rest get
    // out. Walking away from somebody who is shooting is no way to survive either.
    if ( instorm && self br_botarmed() && self br_botinfight() )
    {
        self br_botleavezone();
        return 0;
    }
    // The zone is gone, so there is nowhere to go before using a medkit
    if ( level.br_stormradius <= 0 && self.health < level.br_maxhealth - 45 && self.br_sticks > 0 )
    {
        self br_botleavezone();
        return 0;
    }
    // Unarmed and still safe inside the current circle: get a weapon first.
    // Walking to the next circle stops all looting, so bots deployed far from
    // the center would walk unarmed until someone knifes them.
    if ( !instorm && !self br_botarmed() )
    {
        self br_botleavezone();
        if ( !isdefined( self.br_botzonelootlog ) )
        {
            self.br_botzonelootlog = 1;
            br_log( "botzoneloot;" + self.name + ";dist=" + int( d ) + ";radius=" + int( radius ) );
        }
        return 0;
    }
    // BO2's combat goals have the same priority as ours and outlive the fight: the bot
    // would look for an enemy it no longer sees until the storm kills it
    if ( instorm )
    {
        self cancelgoal( "enemy_patrol" );
        self cancelgoal( "cover" );
        self cancelgoal( "flee" );
        if ( !self br_botarmed() )
            self br_botforgetenemy();
    }
    refresh = 3000;
    if ( instorm )
        refresh = 1000;
    if ( !isdefined( self.br_botzonetime ) || gettime() - self.br_botzonetime > refresh )
    {
        // The same target until the bot is in or the circle changes: choosing again on
        // the way could turn the bot around
        choose = !isdefined( self.br_botzonetime ) || !isdefined( self.br_botzonepos ) || self.br_botzonecenter != center;
        if ( choose )
        {
            self.br_botzonepos = br_floorinside( center, radius, self.origin );
            self.br_botzonecenter = center;
        }
        self br_botrelease();
        self br_botstoproam();
        self.br_botzonetime = gettime();
        target = "none";    // for the log
        if ( isdefined( self.br_botzonepos ) )
        {
            target = self.br_botzonepos;
            self addgoal( target, 64, 4, "br_zone" );
        }
        if ( choose )
            br_log( "botzone;" + self.name + ";dist=" + int( d ) + ";radius=" + int( radius ) + ";target=" + target );
        if ( instorm )
            br_log( "botstorm;" + self.name + ";pos=" + self.origin + ";target=" + target + ";hasgoal=" + self hasgoal( "br_zone" ) + ";enemy=" + self br_bothasenemy() );
    }
    return 1;
}

br_botleavezone()
{
    if ( !isdefined( self.br_botzonetime ) )
        return;
    self cancelgoal( "br_zone" );
    self.br_botzonetime = undefined;
}

// Has an enemy it can see, or saw a moment ago
br_botinfight()
{
    if ( !self br_bothasenemy() || !isalive( self.bot.threat.entity ) )
        return 0;
    seen = self.bot.threat.time_recent_sight;
    return isdefined( seen ) && gettime() - seen < 1500;
}

// --- Loot ---------------------------------------------------------------
br_botloot()
{
    item = self.br_bottarget;
    if ( !isdefined( item ) )
    {
        self br_botrelease();
        item = self br_botpickitem();
        if ( !isdefined( item ) )
        {
            if ( !self br_botarmed() && ( !isdefined( self.br_botnoitemlog ) || gettime() - self.br_botnoitemlog > 10000 ) )
            {
                self.br_botnoitemlog = gettime();
                br_log( "botnoitem;" + self.name + ";pos=" + self.origin + ";skipped=" + self.br_botskip.size );
            }
            self br_botroam();
            return;
        }
        self br_botstoproam();
        self.br_bottarget = item;
        item.br_botclaim = self;     // other bots leave it alone; humans do not care
        self.br_botdeadline = gettime() + 8000 + int( distance( self.origin, item.origin ) / 150 * 1000 );
        self.br_botstartpos = self.origin;
        self.br_botretries = 0;
        self.br_botgoalprio = self.br_botlootprio;
        self addgoal( item.origin, 24, self.br_botlootprio, "br_loot" );
        return;
    }

    if ( gettime() > self.br_botdeadline )
    {
        // Could not reach it: do not try this one again
        self.br_botskip[self.br_botskip.size] = item;
        br_log( "botskip;" + self.name + ";" + item.br_type + ";pos=" + self.origin + ";item=" + item.origin + ";moved=" + int( distance( self.origin, self.br_botstartpos ) ) + ";armed=" + self br_botarmed() );
        self br_botrelease();
        return;
    }

    // About the reach of a human (110, br_finditeminview). With less, items on
    // tables and counters (~50 units up) are out of reach for a bot standing
    // next to them.
    if ( distance( self.origin, item.origin ) > 100 )
    {
        // The engine drops a goal it finds no path to, sometimes only from where the bot
        // was. Ask for it again a few times, then leave the item: the bot used to stand
        // there until the deadline.
        if ( !self hasgoal( "br_loot" ) )
        {
            self.br_botretries++;
            if ( self.br_botretries > 3 )
                self.br_botdeadline = 0;
            else
                self addgoal( item.origin, 24, self.br_botgoalprio, "br_loot" );
        }
        return;
    }

    if ( item.br_type == "crate" )
    {
        // Hold use for the whole opening time, standing still
        self addgoal( self.origin, 24, 4, "br_loot" );
        self pressusebutton( 3.5 );
        self br_pickup( item );
        wait 3.6;
        br_log( "botcrate;" + self.name + ";opened=" + !isdefined( item ) );
        self br_botrelease();
        return;
    }

    if ( item.br_type == "weapon" && self br_swapnotready() )
        return;     // br_pickup would refuse it now; try again next tick
    self br_pickup( item );
    // If the item is still there, br_pickup refused it (e.g. a bad attachment)
    if ( isdefined( item ) )
        self.br_botskip[self.br_botskip.size] = item;
    else
        br_log( "botloot;" + self.name + ";" + self br_botinventorylog() );
    self br_botrelease();
}

// Picks up the nearest wanted item within reach (not crates: they take 3 s).
// Returns 1 if it took something.
br_botgrabnear()
{
    best = undefined;
    bestd = 0;
    foreach ( item in level.br_items )
    {
        if ( !isdefined( item ) || item.br_type == "crate" )
            continue;
        d = distance( self.origin, item.origin );
        if ( d > 100 || ( isdefined( best ) && d >= bestd ) )
            continue;
        if ( isdefined( item.br_botclaim ) && item.br_botclaim != self && isalive( item.br_botclaim ) )
            continue;
        if ( br_botinlist( self.br_botskip, item ) || !self br_botwants( item ) )
            continue;
        best = item;
        bestd = d;
    }
    if ( !isdefined( best ) )
        return 0;
    if ( best.br_type == "weapon" && self br_swapnotready() )
        return 0;
    wastarget = isdefined( self.br_bottarget ) && self.br_bottarget == best;
    type = best.br_type;
    self br_pickup( best );
    if ( isdefined( best ) )
    {
        self.br_botskip[self.br_botskip.size] = best;   // refused (e.g. a bad attachment)
        return 0;
    }
    br_log( "botgrab;" + self.name + ";" + type + ";target=" + wastarget + ";" + self br_botinventorylog() );
    if ( wastarget )
        self br_botrelease();
    return 1;
}

br_botrelease()
{
    if ( isdefined( self.br_bottarget ) && isdefined( self.br_bottarget.br_botclaim ) && self.br_bottarget.br_botclaim == self )
        self.br_bottarget.br_botclaim = undefined;
    self.br_bottarget = undefined;
    self cancelgoal( "br_loot" );
}

// Nothing to pick up nearby: walk to another place of the zone, where there may be
// something, or somebody. Any item, enemy or closing zone on the way comes first.
br_botroam()
{
    if ( !isdefined( level.br_floors ) || !isdefined( level.br_stormcenter ) )
        return;
    if ( isdefined( self.br_botroampos ) && gettime() < self.br_botroamend && distance( self.origin, self.br_botroampos ) > 150 && self hasgoal( "br_roam" ) )
        return;
    // Not again at once if the last place was no good
    if ( isdefined( self.br_botroamend ) && gettime() < self.br_botroamnext )
        return;
    center = level.br_stormcenter;
    radius = level.br_stormradius;
    if ( isdefined( level.br_stormnextcenter ) )
    {
        center = level.br_stormnextcenter;
        radius = level.br_stormnextradius;
    }
    // The farthest of three, or bots would keep to the same corner
    best = undefined;
    for ( i = 0; i < 3; i++ )
    {
        pos = br_randomfloor( center, radius * 0.8, level.br_floors );
        if ( isdefined( pos ) && ( !isdefined( best ) || distance( self.origin, pos ) > distance( self.origin, best ) ) )
            best = pos;
    }
    if ( !isdefined( best ) )
        return;
    self.br_botroampos = best;
    self.br_botroamnext = gettime() + 2000;
    self.br_botroamend = gettime() + 5000 + int( distance( self.origin, best ) / 150 * 1000 );
    self addgoal( best, 64, self.br_botlootprio, "br_roam" );
    br_log( "botroam;" + self.name + ";pos=" + self.origin + ";to=" + best );
}

br_botstoproam()
{
    if ( !isdefined( self.br_botroampos ) )
        return;
    self.br_botroampos = undefined;
    self cancelgoal( "br_roam" );
}

// The wanted item inside the zone, that no other bot is going for, that is best worth the
// walk. Unarmed bots look for weapons first.
br_botpickitem()
{
    armed = self br_botarmed();
    best = undefined;
    bestscore = 0;
    foreach ( item in level.br_items )
    {
        if ( !isdefined( item ) )
            continue;
        if ( isdefined( item.br_botclaim ) && item.br_botclaim != self && isalive( item.br_botclaim ) )
            continue;
        if ( br_botinlist( self.br_botskip, item ) )
            continue;
        if ( !self br_botwants( item ) )
            continue;
        d = distance( self.origin, item.origin );
        if ( d > 2500 )
            continue;
        if ( isdefined( level.br_stormcenter ) && distance2d( item.origin, level.br_stormcenter ) > level.br_stormradius * 0.9 )
            continue;
        // Another floor is a longer walk than it looks
        score = d + abs( self.origin[2] - item.origin[2] ) * 2;
        if ( !armed && item.br_type == "weapon" )
            score = score * 0.3;
        else if ( armed )
            score = score * self br_botworth( item );
        if ( !isdefined( best ) || score < bestscore )
        {
            best = item;
            bestscore = score;
        }
    }
    return best;
}

// How far an armed bot goes for an item: with 0.5, twice as far as for the rest
br_botworth( item )
{
    switch ( item.br_type )
    {
        case "crate":
        case "specialist":
            return 0.4;
        case "weapon":
            return 0.7 - item.br_rarity * 0.1;
        case "armor":
            if ( self.br_armor < 50 )
                return 0.5;
            break;
        case "health":
            if ( self.br_sticks == 0 )
                return 0.5;
            break;
    }
    return 1;
}

br_botwants( item )
{
    switch ( item.br_type )
    {
        case "weapon":
            // Unarmed counts both empty slots and weapons without ammo: any weapon will do
            if ( !isdefined( self.br_slots[0] ) || !isdefined( self.br_slots[1] ) || !self br_botarmed() )
                return 1;
            // Both slots full: only a better rarity than the weapon in hand
            cur = self getcurrentweapon();
            return isdefined( self.br_rarity[cur] ) && item.br_rarity > self.br_rarity[cur];
        case "ammo":
            for ( i = 0; i < 2; i++ )
            {
                if ( isdefined( self.br_slots[i] ) && br_ammotypeof( self.br_slots[i] ) == item.br_ammotype )
                    return 1;
            }
            return 0;
        case "armor":
            return self.br_armor < level.br_maxarmor;
        case "health":
            return self.br_sticks < level.br_maxsticks;
        case "perk":
            return !isdefined( self.br_perksowned[item.br_perk] );
        case "specialist":
            return !self br_hasallperks();
        case "attachment":
            return isdefined( self.br_slots[0] ) || isdefined( self.br_slots[1] );
        case "throwable":
            // Only to fill an empty slot or top up the same grenade. Taking a
            // different one drops the one in hand, and the bot would go back
            // for that one: an endless swap.
            if ( isdefined( level.br_lethals[item.br_weapon] ) )
                return !isdefined( self.br_lethal ) || !self hasweapon( self.br_lethal ) || ( self.br_lethal == item.br_weapon && self getweaponammoclip( item.br_weapon ) < br_throwablecap( item.br_weapon ) );
            return !isdefined( self.br_tactical ) || !self hasweapon( self.br_tactical ) || ( self.br_tactical == item.br_weapon && self getweaponammoclip( item.br_weapon ) < br_throwablecap( item.br_weapon ) );
        case "crate":
            return !isdefined( item.br_opening );
    }
    return 0;
}

br_botinlist( list, item )
{
    foreach ( other in list )
    {
        if ( isdefined( other ) && other == item )
            return 1;
    }
    return 0;
}

br_botinventorylog()
{
    s = "w=";
    for ( i = 0; i < 2; i++ )
    {
        if ( isdefined( self.br_slots[i] ) )
            s = s + self.br_slots[i] + " ";
    }
    return s + ";armor=" + self.br_armor + ";sticks=" + self.br_sticks;
}
