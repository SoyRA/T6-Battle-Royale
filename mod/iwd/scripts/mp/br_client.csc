// =====================================================================
//  Battle Royale T6 - client script (runs on each player's game)
//  Goes in mp_br.iwd: clients download it with the mod and Plutonium runs it.
//
//  The LUI HUD (br_zonemap.lua) draws the zone on the minimap, which turns with the
//  player, but LUI cannot read where the player is (no Engine function gives
//  the view). This writes it to the client dvar br_view: "x y yaw" (world
//  units, degrees).
// =====================================================================

main()
{
    level thread br_viewloop();
}

br_viewloop()
{
    // Wait for the local client's first snapshot, like the game's own client
    // scripts (clientscripts\mp\_utility::waitforclient, inlined here)
    while ( !clienthassnapshot( 0 ) )
        wait 0.01;
    for ( ;; )
    {
        pos = getlocalclientpos( 0 );
        angles = getlocalclientangles( 0 );
        if ( isdefined( pos ) && isdefined( angles ) )
            setdvar( "br_view", int( pos[0] ) + " " + int( pos[1] ) + " " + angles[1] );
        // In client scripts this runs every frame, even above 60 FPS
        wait 0.016;
    }
}
