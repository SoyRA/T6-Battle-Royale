// =====================================================================
//  Battle Royale T6 - Data: weapons, perks, attachments, rarities, item models
//  Module of scripts/mp/_br.gsc (not run on its own: _br.gsc includes it)
// =====================================================================
#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;
#include scripts\mp\_br;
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
//  DATA: weapons, perks, attachments, items
// =====================================================================
br_addweapon( base, ammotype, name, tier )
{
    w = spawnstruct();
    w.base = base;
    w.ammotype = ammotype;   // ar, smg, shotgun, sniper
    w.name = name;
    w.tier = tier;           // 0 pistol, 1 primary
    level.br_weapons[base] = w;
    level.br_weaponlist[level.br_weaponlist.size] = base;
}

br_initweapontable()
{
    level.br_weapons = [];
    level.br_weaponlist = [];
    // Pistols (SMG ammo; the Executioner takes shotgun shells)
    br_addweapon( "fiveseven_mp",   "smg", "Five-seven", 0 );
    br_addweapon( "fnp45_mp",       "smg", "Tac-45", 0 );
    br_addweapon( "beretta93r_mp",  "smg", "B23R", 0 );
    br_addweapon( "judge_mp",       "shotgun", "Executioner", 0 );
    br_addweapon( "kard_mp",        "smg", "KAP-40", 0 );
    // SMG
    br_addweapon( "mp7_mp",         "smg", "MP7", 1 );
    br_addweapon( "pdw57_mp",       "smg", "PDW-57", 1 );
    br_addweapon( "vector_mp",      "smg", "Vector K10", 1 );
    br_addweapon( "insas_mp",       "smg", "MSMC", 1 );
    br_addweapon( "qcw05_mp",       "smg", "Chicom CQB", 1 );
    br_addweapon( "evoskorpion_mp", "smg", "Skorpion EVO", 1 );
    br_addweapon( "peacekeeper_mp", "smg", "Peacekeeper", 1 );
    // Assault rifles
    br_addweapon( "tar21_mp",       "ar", "MTAR", 1 );
    br_addweapon( "type95_mp",      "ar", "Type 25", 1 );
    br_addweapon( "sig556_mp",      "ar", "SWAT-556", 1 );
    br_addweapon( "sa58_mp",        "ar", "FAL OSW", 1 );
    br_addweapon( "hk416_mp",       "ar", "M27", 1 );
    br_addweapon( "scar_mp",        "ar", "SCAR-H", 1 );
    br_addweapon( "saritch_mp",     "ar", "SMR", 1 );
    br_addweapon( "xm8_mp",         "ar", "M8A1", 1 );
    br_addweapon( "an94_mp",        "ar", "AN-94", 1 );
    // Shotguns
    br_addweapon( "870mcs_mp",      "shotgun", "R870 MCS", 1 );
    br_addweapon( "saiga12_mp",     "shotgun", "S12", 1 );
    br_addweapon( "ksg_mp",         "shotgun", "KSG", 1 );
    br_addweapon( "srm1216_mp",     "shotgun", "M1216", 1 );
    // LMGs (AR ammo)
    br_addweapon( "mk48_mp",        "ar", "Mk 48", 1 );
    br_addweapon( "qbb95_mp",       "ar", "QBB LSW", 1 );
    br_addweapon( "lsat_mp",        "ar", "LSAT", 1 );
    br_addweapon( "hamr_mp",        "ar", "HAMR", 1 );
    // Snipers
    br_addweapon( "svu_mp",         "sniper", "SVU-AS", 1 );
    br_addweapon( "dsr50_mp",       "sniper", "DSR 50", 1 );
    br_addweapon( "ballista_mp",    "sniper", "Ballista", 1 );
    br_addweapon( "as50_mp",        "sniper", "XPR-50", 1 );

    // Throwables. Tables of names hold text keys (br_lang): each player sees them in their language
    level.br_lethals = [];
    level.br_lethals["frag_grenade_mp"]   = "lethal_frag";
    level.br_lethals["sticky_grenade_mp"] = "lethal_semtex";
    level.br_lethals["hatchet_mp"]        = "lethal_hatchet";
    level.br_lethals["bouncingbetty_mp"]  = "lethal_betty";
    level.br_lethals["satchel_charge_mp"] = "lethal_c4";
    level.br_lethals["claymore_mp"]       = "lethal_claymore";
    level.br_tacticals = [];
    level.br_tacticals["flash_grenade_mp"]      = "tac_flash";
    level.br_tacticals["concussion_grenade_mp"] = "tac_concussion";
    level.br_tacticals["willy_pete_mp"]         = "tac_smoke";
    level.br_tacticals["proximity_grenade_mp"]  = "tac_shock";
    level.br_tacticals["trophy_system_mp"]      = "tac_trophy";
    level.br_maxthrowables = 2;

    // Attachments. Left out on purpose: rangefinder (target finder), sf, rf, mms,
    // gl, ir (dual band) and dw. Which weapon takes which comes from statsTable
    // (below); which ones go together, from attachmentTable.
    level.br_attachments = [];
    level.br_attachments["reflex"]    = "att_reflex";
    level.br_attachments["holo"]      = "att_holo";
    level.br_attachments["acog"]      = "att_acog";
    level.br_attachments["dualoptic"] = "att_dualoptic";
    level.br_attachments["vzoom"]     = "att_vzoom";
    level.br_attachments["is"]        = "att_is";
    level.br_attachments["extclip"]   = "att_extclip";
    level.br_attachments["dualclip"]  = "att_dualclip";
    level.br_attachments["silencer"]  = "att_silencer";
    level.br_attachments["extbarrel"] = "att_extbarrel";
    level.br_attachments["grip"]      = "att_grip";
    level.br_attachments["steadyaim"] = "att_steadyaim";
    level.br_attachments["fastads"]   = "att_fastads";
    level.br_attachments["stalker"]   = "att_stalker";
    level.br_attachments["fmj"]       = "att_fmj";
    level.br_attachments["swayreduc"] = "att_swayreduc";
    level.br_attachments["tacknife"]  = "att_tacknife";
    level.br_attachmentlist = getarraykeys( level.br_attachments );
    level.br_maxatt = [];
    level.br_maxatt[0] = 2;   // pistols
    level.br_maxatt[1] = 3;   // primaries

    // What each attachment goes with: mp/attachmentTable.csv, column 4 the
    // name, column 11 the compatible ones (e.g. extclip does not list dualclip)
    level.br_attcompat = [];
    foreach ( att, key in level.br_attachments )
        level.br_attcompat[att] = strtok( tablelookup( "mp/attachmentTable.csv", 4, att, 11 ), " " );

    // Attachments allowed per weapon, from mp/statsTable.csv (column 8)
    level.br_allowedatt = [];
    if ( isdefined( level.tbl_weaponids ) )
    {
        foreach ( entry in level.tbl_weaponids )
        {
            if ( isdefined( entry["reference"] ) && isdefined( entry["attachment"] ) )
                level.br_allowedatt[entry["reference"] + "_mp"] = strtok( entry["attachment"], " " );
        }
    }

    level.br_ammonames = [];
    level.br_ammonames["ar"] = "ammo_ar";
    level.br_ammonames["smg"] = "ammo_smg";
    level.br_ammonames["shotgun"] = "ammo_shotgun";
    level.br_ammonames["sniper"] = "ammo_sniper";
    level.br_ammoamount = [];
    level.br_ammoamount["ar"] = 30;
    level.br_ammoamount["smg"] = 30;
    level.br_ammoamount["shotgun"] = 8;
    level.br_ammoamount["sniper"] = 5;

    level.br_raritynames = [];
    level.br_raritynames[0] = "rarity0";
    level.br_raritynames[1] = "rarity1";
    level.br_raritynames[2] = "rarity2";
    level.br_raritynames[3] = "rarity3";
    level.br_raritynames[4] = "rarity4";
    level.br_raritycolors = [];
    level.br_raritycolors[0] = "^7";
    level.br_raritycolors[1] = "^2";
    level.br_raritycolors[2] = "^5";
    level.br_raritycolors[3] = "^6";
    level.br_raritycolors[4] = "^3";

    // World models for non-weapon items: the game's own, by name, and two of the mod
    // (mod.ff). None is the model of a throwable that can be looted.
    level.br_itemmodel = [];
    level.br_itemmodel["ammo"]       = "p_glo_scavenger_pack";
    level.br_itemmodel["armor"]      = "br_armor_plate";
    level.br_itemmodel["health"]     = "br_medkit_case";
    level.br_itemmodel["perk"]       = "t6_wpn_tablet_world";
    level.br_itemmodel["attachment"] = getweaponmodel( "sensor_grenade_mp" );
}

// specialties: the perk's whole list as in mp/statsTable.csv, split by "|"
br_addperk( key, name, specialties )
{
    p = spawnstruct();
    p.name = name;           // text key (br_lang)
    p.specialties = strtok( specialties, "|" );
    level.br_perks[key] = p;
}

br_initperktable()
{
    level.br_perks = [];
    // Perks that make sense here, each with everything it gives in BO2
    br_addperk( "lightweight", "perk_lightweight", "specialty_movefaster|specialty_fallheight" );
    br_addperk( "flakjacket",  "perk_flakjacket", "specialty_flakjacket" );
    br_addperk( "toughness",   "perk_toughness", "specialty_bulletflinch" );
    br_addperk( "fasthands",   "perk_fasthands", "specialty_fastweaponswitch|specialty_pin_back|specialty_fasttoss|specialty_fastequipmentuse" );
    br_addperk( "dexterity",   "perk_dexterity", "specialty_fastmantle|specialty_fastladderclimb|specialty_sprintrecovery|specialty_fastmeleerecovery" );
    br_addperk( "extreme",     "perk_extreme", "specialty_longersprint" );
    br_addperk( "tacmask",     "perk_tacmask", "specialty_stunprotection|specialty_flashprotection|specialty_proximityprotection" );
    br_addperk( "deadsilence", "perk_deadsilence", "specialty_quieter" );
    br_addperk( "awareness",   "perk_awareness", "specialty_loudenemies" );
    level.br_perklist = getarraykeys( level.br_perks );
}

// =====================================================================
//  REDUCED DAMAGE
//  Guns: the game's damage (distance and body part already applied) times a
//  factor per rarity, so every gun keeps its own character. 1.25 takes as many shots
//  as the normal game (125 health here, 100 there). To check every gun after changing
//  a value: br_dmgtest (br_tests.gsc).
// =====================================================================
// factors: one per rarity, from common to legendary, or a single one for all of them
br_setdmgfactor( list, factors )
{
    toks = strtok( factors, " " );
    values = [];
    for ( i = 0; i < 5; i++ )
    {
        if ( i < toks.size )
            values[i] = float( toks[i] );
        else
            values[i] = values[i - 1];
    }
    foreach ( base in strtok( list, " " ) )
        level.br_dmgfactor[base] = values;
}

br_addexplosive( weapon, center, edge )
{
    e = spawnstruct();
    e.center = center;   // game's damage at the centre / at the edge (weapon file)
    e.edge = edge;
    level.br_explosives[weapon] = e;
}

br_initdamage()
{
    level.br_dmgfactor = [];
    // Pistols, the Executioner included, are always common
    br_setdmgfactor( "fiveseven_mp fnp45_mp beretta93r_mp kard_mp", "0.45" );
    br_setdmgfactor( "judge_mp", "0.35" );
    br_setdmgfactor( "mp7_mp pdw57_mp vector_mp insas_mp peacekeeper_mp hk416_mp", "0.5 0.58 0.66 0.75 1" );
    br_setdmgfactor( "tar21_mp type95_mp sig556_mp sa58_mp scar_mp saritch_mp an94_mp", "0.45 0.54 0.63 0.72 1" );
    br_setdmgfactor( "mk48_mp qbb95_mp lsat_mp", "0.4 0.48 0.56 0.66 1" );
    br_setdmgfactor( "hamr_mp", "0.45 0.52 0.6 0.68 1" );
    // The ones that fire the fastest get less from legendary
    br_setdmgfactor( "qcw05_mp evoskorpion_mp", "0.5 0.58 0.66 0.75 0.9" );
    br_setdmgfactor( "xm8_mp", "0.45 0.54 0.63 0.72 0.9" );
    // Shotguns: per pellet, and each one is rounded, so close values can give the same damage
    br_setdmgfactor( "saiga12_mp srm1216_mp", "0.35 0.45 0.5 0.6 0.8" );
    br_setdmgfactor( "870mcs_mp ksg_mp", "0.3 0.34 0.38 0.43 0.65" );
    br_setdmgfactor( "svu_mp dsr50_mp ballista_mp", "0.6 0.66 0.73 0.8 1.25" );
    // As much damage as the bolt-action ones, but it fires twice as fast
    br_setdmgfactor( "as50_mp", "0.35 0.4 0.46 0.52 1" );

    // Explosives: the game's centre..edge range is mapped onto these, linearly
    level.br_explosivecenter = 110;
    level.br_explosiveedge = 70;
    level.br_explosives = [];
    br_addexplosive( "frag_grenade_mp", 200, 75 );
    br_addexplosive( "sticky_grenade_mp", 185, 50 );
    br_addexplosive( "satchel_charge_mp", 205, 75 );
    br_addexplosive( "claymore_mp", 200, 50 );
    br_addexplosive( "bouncingbetty_mp", 200, 70 );

    // br_dmgscale: overall multiplier for guns, can be changed during a match
    if ( getdvar( "br_dmgscale" ) == "" )
        setdvar( "br_dmgscale", 1 );
    level.br_hatchetdamage = 80;
    level.br_meleedamage = 25;
    // Flak Jacket multiplies explosive damage by perk_flakJacket / 100 before
    // br_onplayerdamage (maps\mp\gametypes\_class::cac_modified_damage)
    level.br_flakscale = getdvarintdefault( "perk_flakJacket", 35 ) / 100;
}
