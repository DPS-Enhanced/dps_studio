-- The game's own prop files Studio asks for (data_file lines in fxmanifest.lua). The game loads these
-- only with their own interior, so their props cannot be placed anywhere else until they are asked for.
-- One prop from each: the panel checks it and the log says which files did not come in.
StudioPropFiles = {
    { file = 'mp_residential',   prop = 'mp_b_stn_sofa3seat_01' },
    { file = 'm24_1_dlc_int_01', prop = 'm24_1_int_01_m241_bed' },
    { file = 'sum_int_mp_yacht', prop = 'sum_mpapyacht_mirror1' },
}
