// =====================================================================
//  Battle Royale T6 - Player-facing texts: languages and lookup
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
#include scripts\mp\br\br_bots;
#include scripts\mp\br\br_rules;
#include scripts\mp\br\br_debug;
#include scripts\mp\br\br_tests;

// Every player gets the texts in their own game language. br_detectlang() reads
// the client dvar loc_language (the game's language setting, 0-15) with
// getclientdvar; no LUI is needed for it. Until a player answers (and for bots)
// the server default br_lang is used ("en" by default).
// Adding a language: write scripts/mp/br/lang/br_text_<code>.gsc (copy of
// br_text_en.gsc, with the loc_language values it covers) and add its line
// below. Keys it lacks, and loc_language values no file claims, use English.
//
// loc_language values (game's internal name):
//   0 english      1 french       2 frenchcan    3 german
//   4 austrian     5 italian      6 spanish      7 british
//   8 russian      9 polish      10 korean      11 japanese
//  12 czech       13 fulljap     14 portuguese  15 mexicanspanish
// The Steam release ships English, French, German, Italian, Spanish, Russian,
// Japanese and Polish; the rest exist in the engine only.
br_initlang()
{
    level.br_text = [];
    level.br_loclangs = [];

    scripts\mp\br\lang\br_text_en::br_text_en();
    scripts\mp\br\lang\br_text_es::br_text_es();
    // scripts\mp\br\lang\br_text_ru::br_text_ru();     <- one line per new language

    level.br_lang = getdvar( "br_lang" );
    if ( !isdefined( level.br_text[level.br_lang] ) )
        level.br_lang = "en";
}

// The loc_language values that a language file covers, e.g. "6 15" for Spanish
br_setlocvalues( lang, values )
{
    foreach ( v in strtok( values, " " ) )
        level.br_loclangs[int( v )] = lang;
}

br_settext( lang, key, text )
{
    if ( !isdefined( level.br_text[lang] ) )
        level.br_text[lang] = [];
    level.br_text[lang][key] = text;
}

// Text for a key in a language; English if that language lacks it, and the
// key itself if English lacks it too (so a typo shows up on screen)
br_tl( lang, key )
{
    if ( isdefined( level.br_text[lang] ) && isdefined( level.br_text[lang][key] ) )
        return level.br_text[lang][key];
    if ( isdefined( level.br_text["en"][key] ) )
        return level.br_text["en"][key];
    return key;
}

// Text in the server default language (logs and things every player shares)
br_t( key )
{
    return br_tl( level.br_lang, key );
}

br_tf( key, a, b )
{
    return br_fill( br_t( key ), a, b );
}

// Text in the language of the player "self"
br_pt( key )
{
    return br_tl( self br_playerlang(), key );
}

br_ptf( key, a, b )
{
    return br_fill( self br_pt( key ), a, b );
}

br_playerlang()
{
    if ( isdefined( self.br_lang ) )
        return self.br_lang;
    return level.br_lang;
}

// Asks the player's game for its language setting (loc_language) a few times
// after connecting, until it answers
br_detectlang()
{
    self endon( "disconnect" );
    if ( self is_bot() )
        return;
    self thread br_langresponse();
    for ( i = 0; i < 15; i++ )
    {
        wait 2;
        if ( isdefined( self.br_langreported ) )
            return;
        self getclientdvar( "loc_language" );
    }
    br_log( "playerlang;" + self.name + ";no answer;" + level.br_lang );
}

br_langresponse()
{
    self endon( "disconnect" );
    for ( ;; )
    {
        self waittill( "get_client_dvar_response", name, value );
        if ( name != "loc_language" || !isdefined( value ) || value == "" )
            continue;
        n = int( value );
        lang = "en";
        if ( isdefined( level.br_loclangs[n] ) )
            lang = level.br_loclangs[n];
        self.br_langreported = 1;
        br_log( "playerlang;" + self.name + ";loc_language=" + value + ";" + lang );
        if ( self br_playerlang() != lang )
        {
            self.br_lang = lang;
            self br_refreshlanghud();
        }
        else
            self.br_lang = lang;
        return;
    }
}

// Fills "%1" with a and "%2" with b
br_fill( s, a, b )
{
    out = "";
    i = 0;
    while ( i < s.size )
    {
        if ( s[i] == "%" && i + 1 < s.size && ( s[i + 1] == "1" || s[i + 1] == "2" ) )
        {
            if ( s[i + 1] == "1" )
                out = out + a;
            else
                out = out + b;
            i = i + 2;
            continue;
        }
        out = out + s[i];
        i++;
    }
    return out;
}

// Name of a loot item or crate for the player "self" (see br_newitem)
br_itemname( item )
{
    a = item.br_namearg;
    if ( isdefined( a ) && isdefined( item.br_nameargkey ) )
        a = self br_pt( a );
    return self br_ptf( item.br_namekey, a );
}
