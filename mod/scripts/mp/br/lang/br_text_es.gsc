// =====================================================================
//  Battle Royale T6 - Texts in Spanish (language code "es")
//  Called by br_initlang() in br_lang.gsc. To add a language, copy this file,
//  set its code and loc_language values, translate the texts and register it
//  there (see the comment over br_initlang).
//  Missing keys fall back to English. Plain ASCII in en/es (the Latin font
//  has no accents); %1 and %2 are filled in by br_fill().
// =====================================================================
#include scripts\mp\br\br_lang;

br_text_es()
{
    // spanish, mexicanspanish
    br_setlocvalues( "es", "6 15" );
    br_settext( "es", "plain", "%1" );
    // Alert next to the minimap: title _t and line _l
    br_settext( "es", "alert_supply_t", "Suministros en camino" );
    br_settext( "es", "alert_supply_l", "Va a caer una caja: buscala en el mapa" );
    br_settext( "es", "alert_zone_t", "La zona se cierra" );
    br_settext( "es", "alert_zone_l", "Dirigete al circulo seguro" );
    br_settext( "es", "alert_left3_t", "Quedan 3" );
    br_settext( "es", "alert_left3_l", "Estas entre los tres ultimos" );
    br_settext( "es", "alert_left2_t", "Ultimo duelo" );
    br_settext( "es", "alert_left2_l", "Solo quedais dos" );
    br_settext( "es", "crate_name", "^3Caja de suministros" );
    br_settext( "es", "died_outside_zone", "%1 murio fuera de la zona." );
    br_settext( "es", "rarity0", "^7Comun" );
    br_settext( "es", "rarity1", "^2Poco comun" );
    br_settext( "es", "rarity2", "^5Raro" );
    br_settext( "es", "rarity3", "^6Epico" );
    br_settext( "es", "rarity4", "^3Legendario" );
    br_settext( "es", "choose_deploy", "DESPLIEGUE EN:" );
    br_settext( "es", "waiting_players", "ESPERANDO JUGADORES" );
    br_settext( "es", "deploy_chosen", "^2Punto de despliegue elegido." );
    br_settext( "es", "deploy_invalid", "^1No se puede desplegar ahi." );
    br_settext( "es", "alive", "VIVOS: %1 / %2" );
    br_settext( "es", "alive_lobby", "JUGADORES: %1" );
    br_settext( "es", "kills", "BAJAS: %1" );
    br_settext( "es", "outside_zone", "FUERA DE LA ZONA" );
    br_settext( "es", "outside_dist", "Distancia: %1 m" );
    br_settext( "es", "att_needprimary", "Equipa un arma principal para usar el accesorio." );
    br_settext( "es", "att_incompatible", "Accesorio incompatible con esta arma." );
    br_settext( "es", "att_already", "El arma ya tiene ese accesorio." );
    br_settext( "es", "att_dupweapon", "Ya llevas esa arma con ese accesorio." );
    br_settext( "es", "att_max", "Maximo 3 accesorios por arma." );
    br_settext( "es", "perk_gained", "Ventaja: ^3%1" );
    br_settext( "es", "perk_item", "Ventaja: %1" );
    br_settext( "es", "health_full", "Salud completa." );
    br_settext( "es", "armor_item", "^5Blindaje +%1" );
    br_settext( "es", "medkit_item", "^2Botiquin" );
    br_settext( "es", "hold_open_crate", "Manten ^3[{+activate}]^7 para abrir la caja" );
    br_settext( "es", "press_pickup", "Pulsa ^3[{+activate}]^7 para recoger" );
    br_settext( "es", "hold_pickup", "Manten ^3[{+activate}]^7 para recoger" );
    br_settext( "es", "press_destroy", "Pulsa ^3[{+activate}]^7 para destruir" );
    br_settext( "es", "hold_destroy", "Manten ^3[{+activate}]^7 para destruir" );
    br_settext( "es", "armor_max", "Blindaje al maximo." );
    br_settext( "es", "medkits_max", "Botiquines al maximo." );
    br_settext( "es", "perk_owned", "Ya tienes esa ventaja." );
    br_settext( "es", "specialist_item", "Especialista: todas las ventajas" );
    br_settext( "es", "specialist_gained", "^3Especialista^7: tienes todas las ventajas" );
    br_settext( "es", "specialist_owned", "Ya tienes todas las ventajas." );
    br_settext( "es", "zone_closes_in", "CIERRE DE LA ZONA:" );
    br_settext( "es", "zone_closing", "LA ZONA SE CIERRA:" );
    br_settext( "es", "zone_closed", "ZONA CERRADA" );
    br_settext( "es", "lethal_frag", "Granada" );
    br_settext( "es", "lethal_semtex", "Semtex" );
    br_settext( "es", "lethal_hatchet", "Hacha de combate" );
    br_settext( "es", "tac_flash", "Granada cegadora" );
    br_settext( "es", "tac_concussion", "Granada de conmocion" );
    br_settext( "es", "tac_smoke", "Granada de humo" );
    br_settext( "es", "att_reflex", "Mira Reflex" );
    br_settext( "es", "att_holo", "Mira EOTech" );
    br_settext( "es", "att_acog", "Mira ACOG" );
    br_settext( "es", "att_extclip", "Cargador ampliado" );
    br_settext( "es", "att_silencer", "Silenciador" );
    br_settext( "es", "att_grip", "Empunadura" );
    br_settext( "es", "ammo_ar", "Municion de rifle" );
    br_settext( "es", "ammo_smg", "Municion de subfusil" );
    br_settext( "es", "ammo_shotgun", "Cartuchos de escopeta" );
    br_settext( "es", "ammo_sniper", "Municion de francotirador" );
    br_settext( "es", "perk_lightweight", "Peso ligero" );
    br_settext( "es", "perk_flakjacket", "Chaleco antibalas" );
    br_settext( "es", "perk_toughness", "Dureza" );
    br_settext( "es", "perk_fasthands", "Manos agiles" );
    br_settext( "es", "perk_dexterity", "Destreza" );
    br_settext( "es", "perk_extreme", "Condicion extrema" );
    br_settext( "es", "perk_deadsilence", "Silencio mortal" );
    br_settext( "es", "perk_awareness", "Conciencia" );
    br_settext( "es", "att_max_pistol", "Maximo 2 accesorios en una pistola." );
    br_settext( "es", "throw_max", "Ya llevas el maximo de esa granada." );
    br_settext( "es", "lethal_betty", "Bouncing Betty" );
    br_settext( "es", "lethal_c4", "C4" );
    br_settext( "es", "lethal_claymore", "Claymore" );
    br_settext( "es", "tac_shock", "Carga de choque" );
    br_settext( "es", "tac_trophy", "Sistema Trophy" );
    br_settext( "es", "att_dualoptic", "Mira hibrida" );
    br_settext( "es", "att_vzoom", "Zoom variable" );
    br_settext( "es", "att_is", "Mira de hierro" );
    br_settext( "es", "att_dualclip", "Cargador rapido" );
    br_settext( "es", "att_extbarrel", "Canon largo" );
    br_settext( "es", "att_steadyaim", "Mira laser" );
    br_settext( "es", "att_fastads", "Desenfundado rapido" );
    br_settext( "es", "att_stalker", "Culata" );
    br_settext( "es", "att_fmj", "Balas blindadas" );
    br_settext( "es", "att_swayreduc", "CPU balistica" );
    br_settext( "es", "att_tacknife", "Cuchillo tactico" );
    br_settext( "es", "perk_tacmask", "Mascara tactica" );
    br_settext( "es", "inv_empty", "Esta arma no lleva accesorios." );
    br_settext( "es", "inv_dupweapon", "Ya llevas esa misma arma en el otro hueco." );
    br_settext( "es", "inv_next", "Siguiente" );
    br_settext( "es", "inv_drop", "Soltar" );
    br_settext( "es", "inv_close", "Cerrar" );
    br_settext( "es", "sb_place", "Puesto" );
    br_settext( "es", "sb_alive", "Vivo" );
    br_settext( "es", "sb_mode", "Batalla campal" );
    br_settext( "es", "sb_about", "Busca armas y blindaje, no salgas de la zona y sobrevive a todos." );
    br_settext( "es", "deploy_key", "CLIC" );
    br_settext( "es", "deploy_hint", "para elegir donde caer" );
}
