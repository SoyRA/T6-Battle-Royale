// =====================================================================
//  Battle Royale T6 - Texts in English (language code "en")
//  Called by br_initlang() in br_lang.gsc. To add a language, copy this file,
//  set its code and loc_language values, translate the texts and register it
//  there (see the comment over br_initlang).
//  Missing keys fall back to English. Plain ASCII in en/es (the Latin font
//  has no accents); %1 and %2 are filled in by br_fill().
// =====================================================================
#include scripts\mp\br\br_lang;

br_text_en()
{
    // english, british
    br_setlocvalues( "en", "0 7" );
    br_settext( "en", "plain", "%1" );
    // Alert next to the minimap: title _t and line _l
    br_settext( "en", "alert_supply_t", "Supplies incoming" );
    br_settext( "en", "alert_supply_l", "A crate is dropping: find it on the map" );
    br_settext( "en", "alert_zone_t", "The zone is closing" );
    br_settext( "en", "alert_zone_l", "Head to the safe circle" );
    br_settext( "en", "alert_left3_t", "3 left" );
    br_settext( "en", "alert_left3_l", "You are in the final three" );
    br_settext( "en", "alert_left2_t", "Final duel" );
    br_settext( "en", "alert_left2_l", "Only two of you left" );
    br_settext( "en", "crate_name", "^3Supply crate" );
    br_settext( "en", "died_outside_zone", "%1 died outside the zone." );
    br_settext( "en", "rarity0", "^7Common" );
    br_settext( "en", "rarity1", "^2Uncommon" );
    br_settext( "en", "rarity2", "^5Rare" );
    br_settext( "en", "rarity3", "^6Epic" );
    br_settext( "en", "rarity4", "^3Legendary" );
    br_settext( "en", "choose_deploy", "DEPLOY IN:" );
    br_settext( "en", "waiting_players", "WAITING FOR PLAYERS" );
    br_settext( "en", "deploy_chosen", "^2Deploy point chosen." );
    br_settext( "en", "deploy_invalid", "^1You cannot deploy there." );
    br_settext( "en", "alive", "ALIVE: %1 / %2" );
    br_settext( "en", "alive_lobby", "PLAYERS: %1" );
    br_settext( "en", "kills", "KILLS: %1" );
    br_settext( "en", "outside_zone", "OUTSIDE THE ZONE" );
    br_settext( "en", "outside_dist", "Distance: %1 m" );
    br_settext( "en", "att_needprimary", "Equip a primary weapon to use the attachment." );
    br_settext( "en", "att_incompatible", "Attachment not compatible with this weapon." );
    br_settext( "en", "att_already", "The weapon already has that attachment." );
    br_settext( "en", "att_dupweapon", "You already carry that weapon with that attachment." );
    br_settext( "en", "att_max", "3 attachments per weapon at most." );
    br_settext( "en", "perk_gained", "Perk: ^3%1" );
    br_settext( "en", "perk_item", "Perk: %1" );
    br_settext( "en", "health_full", "Health is full." );
    br_settext( "en", "armor_item", "^5Armor +%1" );
    br_settext( "en", "medkit_item", "^2Medkit" );
    br_settext( "en", "hold_open_crate", "Hold ^3[{+activate}]^7 to open the crate" );
    br_settext( "en", "press_pickup", "Press ^3[{+activate}]^7 to pick up" );
    br_settext( "en", "hold_pickup", "Hold ^3[{+activate}]^7 to pick up" );
    br_settext( "en", "press_destroy", "Press ^3[{+activate}]^7 to destroy" );
    br_settext( "en", "hold_destroy", "Hold ^3[{+activate}]^7 to destroy" );
    br_settext( "en", "armor_max", "Armor is at maximum." );
    br_settext( "en", "medkits_max", "Medkits are at maximum." );
    br_settext( "en", "perk_owned", "You already have that perk." );
    br_settext( "en", "specialist_item", "Specialist: all perks" );
    br_settext( "en", "specialist_gained", "^3Specialist^7: you have all the perks" );
    br_settext( "en", "specialist_owned", "You already have all the perks." );
    br_settext( "en", "zone_closes_in", "ZONE CLOSES IN:" );
    br_settext( "en", "zone_closing", "ZONE CLOSING:" );
    br_settext( "en", "zone_closed", "ZONE CLOSED" );
    br_settext( "en", "lethal_frag", "Frag grenade" );
    br_settext( "en", "lethal_semtex", "Semtex" );
    br_settext( "en", "lethal_hatchet", "Combat axe" );
    br_settext( "en", "tac_flash", "Flashbang" );
    br_settext( "en", "tac_concussion", "Concussion grenade" );
    br_settext( "en", "tac_smoke", "Smoke grenade" );
    br_settext( "en", "att_reflex", "Reflex sight" );
    br_settext( "en", "att_holo", "EOTech sight" );
    br_settext( "en", "att_acog", "ACOG sight" );
    br_settext( "en", "att_extclip", "Extended clip" );
    br_settext( "en", "att_silencer", "Suppressor" );
    br_settext( "en", "att_grip", "Grip" );
    br_settext( "en", "ammo_ar", "Rifle ammo" );
    br_settext( "en", "ammo_smg", "SMG ammo" );
    br_settext( "en", "ammo_shotgun", "Shotgun shells" );
    br_settext( "en", "ammo_sniper", "Sniper ammo" );
    br_settext( "en", "perk_lightweight", "Lightweight" );
    br_settext( "en", "perk_flakjacket", "Flak Jacket" );
    br_settext( "en", "perk_toughness", "Toughness" );
    br_settext( "en", "perk_fasthands", "Fast Hands" );
    br_settext( "en", "perk_dexterity", "Dexterity" );
    br_settext( "en", "perk_extreme", "Extreme Conditioning" );
    br_settext( "en", "perk_deadsilence", "Dead Silence" );
    br_settext( "en", "perk_awareness", "Awareness" );
    br_settext( "en", "att_max_pistol", "2 attachments on a pistol at most." );
    br_settext( "en", "throw_max", "You already carry the most of that grenade." );
    br_settext( "en", "lethal_betty", "Bouncing Betty" );
    br_settext( "en", "lethal_c4", "C4" );
    br_settext( "en", "lethal_claymore", "Claymore" );
    br_settext( "en", "tac_shock", "Shock Charge" );
    br_settext( "en", "tac_trophy", "Trophy System" );
    br_settext( "en", "att_dualoptic", "Hybrid optic" );
    br_settext( "en", "att_vzoom", "Variable zoom" );
    br_settext( "en", "att_is", "Iron sights" );
    br_settext( "en", "att_dualclip", "Fast mag" );
    br_settext( "en", "att_extbarrel", "Long barrel" );
    br_settext( "en", "att_steadyaim", "Laser sight" );
    br_settext( "en", "att_fastads", "Quickdraw" );
    br_settext( "en", "att_stalker", "Adjustable stock" );
    br_settext( "en", "att_fmj", "FMJ" );
    br_settext( "en", "att_swayreduc", "Ballistics CPU" );
    br_settext( "en", "att_tacknife", "Tactical knife" );
    br_settext( "en", "perk_tacmask", "Tactical Mask" );
    br_settext( "en", "inv_empty", "This weapon has no attachments." );
    br_settext( "en", "inv_dupweapon", "You already carry that weapon in the other slot." );
    br_settext( "en", "inv_next", "Next" );
    br_settext( "en", "inv_drop", "Drop" );
    br_settext( "en", "inv_close", "Close" );
    br_settext( "en", "sb_place", "Place" );
    br_settext( "en", "sb_alive", "Alive" );
    br_settext( "en", "sb_mode", "Battle Royale" );
    br_settext( "en", "sb_about", "Find weapons and armor, stay in the zone and outlive everyone." );
    br_settext( "en", "deploy_key", "CLICK" );
    br_settext( "en", "deploy_hint", "to choose where to land" );
}
