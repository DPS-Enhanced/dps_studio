-- SHARED. The shell packs on this server: resource name and the shell models it streams.
-- Add a pack here when its resource is ensured in server.cfg. Pack, use and type for the
-- search come from ShellMeta (shared/shellmeta.lua); shells missing there still show.
StudioPacks = {
    ['K4MB1-EmptyHousingPack'] = {
        -- left out, the player falls through the floor on Enhanced (20 Dec 2026): k4_1story_empty,
        -- k4_2story_empty, k4_3story_empty, k4_4story_empty
        'k4_apa1_empty', 'k4_apa2_empty', 'k4_apa3_empty',
        'k4_box_extra_large_1x', 'k4_box_extra_large_2x', 'k4_box_extra_large_3x', 'k4_box_extra_large_4x',
        'k4_box_large_1x', 'k4_box_large_2x', 'k4_box_large_3x', 'k4_box_large_4x',
        'k4_box_medium_1x', 'k4_box_medium_2x', 'k4_box_medium_3x', 'k4_box_small_1x', 'k4_box_small_2x',
        'k4_classic6_empty', 'k4_highend6_empty', 'k4_highend7_empty',
        'k4_house12_empty', 'k4_house13_empty', 'k4_house1_empty', 'k4_house2_empty', 'k4_house3_empty',
        'k4_house7_empty', 'k4_house7_empty2', 'k4_house8_empty', 'k4_house9_empty',
        'k4_manor1_empty', 'k4_michael_empty', 'k4_modern10_empty', 'k4_modern3_empty', 'k4_modern4_empty',
        'k4_modern6_empty', 'k4_modern8_empty', 'k4_modern9_empty', 'k4_ranch2_empty', 'k4_richman1_empty',
        'k4_trevor1_empty', 'k4_v16mid4_empty', 'k4_vwhouse2_empty', 'k4_vwmansion1_empty',
        'k4_vwmansion2a_empty', 'k4_vwmansion4_empty', 'k4_vwmansion4b_empty',
    },
    ['K4MB1-ExclusiveHousingPack'] = {
        'k4_apa1_shell', 'k4_apa2_shell', 'k4_apa3_shell', 'k4_house10_shell', 'k4_house11_shell', 'k4_house12_shell',
        'k4_house13_shell', 'k4_house14_shell', 'k4_house1_shell', 'k4_house2_shell', 'k4_house3_shell', 'k4_house4_shell',
        'k4_house5_shell', 'k4_house6_shell', 'k4_house7_shell', 'k4_house8_shell', 'k4_house9_shell', 'k4_loft1_shell',
        'k4_loft2_shell', 'k4_loft3_shell', 'k4_manor1_shell', 'k4_manor2_shell', 'k4_modern10_shell', 'k4_modern1_shell',
        'k4_modern2_shell', 'k4_modern3_shell', 'k4_modern4_shell', 'k4_modern5_shell', 'k4_modern6_shell', 'k4_modern7_shell',
        'k4_modern8_shell', 'k4_modern9_shell', 'k4_penthouse2_shell', 'k4_penthouse_shell', 'k4_vwmansion2a_shell',
        'k4_vwmansion2b_shell', 'k4_vwmansion3_shell', 'k4_vwmansion4b_shell', 'k4_vwmansion4_shell', 'k4_vwmansion5_shell',
        'k4_vwmansion6_shell', 'k4_vwmansion7_shell',
    },
    ['dps_shells'] = {
        -- left out, it crashes the Enhanced game when built (7 Dec 2026): free_shell1
        'appartment', 'barbers_shell', 'caravan_shell', 'frankelientje', 'unfurnished_free_shell1',
        'gunshop_shell', 'methlab_shell', 'micheal_shell', 'moto_shell01_shell', 'pb_haus_shell_001',
        'playerhouse_appartment_motel', 'playerhouse_hotel', 'playerhouse_tier1', 'playerhouse_tier1_full',
        'playerhouse_tier2', 'playerhouse_tier3', 'tante_shell', 'traphouse_shell', 'trevors_shell',
    },
    ['housing_pack'] = {
        -- left out, they crash the Enhanced game when built (7 Dec 2026): cozy_shell_f, midshell1_f,
        -- midshell2_f, starter_shell_f, fury_shell07, fury_shell08, fury_shell09
        'cozy_shell_u', 'fury_shell04', 'fury_shell06', 'jap_shell_f', 'jap_shell_u', 'loft_shell',
        'midshell1_u', 'midshell2_u', 'skyview_shell_f', 'skyview_shell_u', 'starter_shell_u',
    },
    -- the same 16 models ship inside dps_housing (listed below); whichever resource is started offers them
    ['K4MB1-StarterShells'] = {
        -- left out, it crashes the Enhanced game when built (8 Dec 2026): furnitured_midapart
        'container_shell', 'modernhotel_shell', 'shell_frankaunt', 'shell_garagem',
        'shell_lester', 'shell_michael', 'shell_office1', 'shell_ranch', 'shell_store1', 'shell_trailer',
        'shell_trevor', 'shell_v16low', 'shell_v16mid', 'shell_warehouse1', 'standardmotel_shell',
    },
    ['K4MB1-GaragesPack'] = {
        'k4_garage1_shell', 'k4_garage2_shell', 'k4_garage3_shell', 'k4_garage4_shell', 'k4_garage5_shell',
        'k4_garage6_shell', 'k4_garage7_shell', 'k4_garage8_shell', 'k4_garage9_shell', 'k4_garage10_shell',
    },
    ['K4MB1-IllegalOperationsPack'] = {
        'k4_bunker_shell', 'k4_container2_shell', 'k4_guns_shell', 'k4_hideout_shell', 'k4_labacid_shell',
        'k4_labcoke_shell', 'k4_labcoke2_shell', 'k4_labempty_shell', 'k4_labempty2_shell', 'k4_labempty2b_shell',
        'k4_labempty3_shell', 'k4_labempty4_shell', 'k4_labmeth_shell', 'k4_labmeth2_shell', 'k4_labweed_shell',
        'k4_labweed2_shell', 'k4_laundry_shell', 'k4_stashhouse3_shell', 'k4_stashhouse4_shell',
    },
    ['K4MB1-MiscPack'] = {
        'k4_basement1_shell', 'k4_basement2_shell', 'k4_basement3_shell', 'k4_basement4_shell', 'k4_basement5_shell',
        'k4_biker1_shell', 'k4_biker2_shell', 'k4_biker3_shell', 'k4_container_shell',
        'k4_office1_shell', 'k4_office2_shell', 'k4_office3_shell', 'k4_office4_shell', 'k4_office5_shell',
        'k4_office6_shell', 'k4_office7_shell', 'k4_office8_shell', 'k4_stashhouse1_shell', 'k4_stashhouse2_shell',
        'k4_storage_shell', 'k4_store1_shell', 'k4_store2_shell', 'k4_store3_shell', 'k4_store4_shell',
        'k4_store5_shell', 'k4_studio_shell', 'k4_textile_shell', 'k4_truckwarehouse_shell',
        'k4_warehouse1_shell', 'k4_warehouse2_shell', 'k4_warehouse3_shell', 'k4_warehouse4_shell',
        'k4_warehouse5_shell', 'k4_warehouse6_shell',
    },
    ['K4MB1-PremiumHousingPack'] = {
        'k4_classic1_shell', 'k4_classic2_shell', 'k4_classic3_shell', 'k4_classic4_shell', 'k4_classic5_shell',
        'k4_classic6_shell', 'k4_hotel1_shell', 'k4_hotel2_shell', 'k4_hotel3_shell', 'k4_motel1_shell',
        'k4_motel2_shell', 'k4_motel3_shell', 'k4_richman1_shell', 'k4_richman2_shell', 'k4_richman3_shell',
        'k4_vwhouse1_shell', 'k4_vwhouse2_shell', 'k4_vwmansion1_shell',
    },
    ['ra_rosewood_apartment'] = { 'rosewood_apart' },
    ['qs_wooden_shell_pack'] = {
        'qs_wooden_shell_01', 'qs_wooden_shell_02', 'qs_wooden_shell_03', 'qs_wooden_shell_04', 'qs_wooden_shell_05',
    },
    ['qs_everyday_homes'] = {
        'qs_housing_shell_med_01', 'qs_housing_shell_med_02', 'qs_housing_shell_med_03',
        'qs_housing_shell_small_01', 'qs_housing_shell_small_02',
    },
    ['qs_modern_garages_living'] = {
        'qs_garage_shell_med_01', 'qs_garage_shell_med_02', 'qs_garage_shell_med_03',
        'qs_garage_shell_small_01', 'qs_garage_shell_small_02',
    },
    -- left out, it crashes the Enhanced game when built (20 Dec 2026): apart_luxe_1
    ['jordqn_free_shells'] = { 'coke_business_empty', 'motel_low', 'warehouse_small' },
    ['dc_hotelshell'] = { 'dchotel_shell' },
    ['Shell5'] = { 'pata_shell5' },
    ['furnished_shells'] = { 'furnitured_lowapart', 'furnitured_motel' },
    ['shell_store3'] = { 'shell_store3' },
    ['ajd-apartment-shells'] = {
        'ajd_apt_studio_s', 'ajd_apt_studio_m', 'ajd_apt_studio_l',
        'ajd_apt_one_bed_s', 'ajd_apt_one_bed_m', 'ajd_apt_one_bed_l',
        'ajd_apt_two_bed_s', 'ajd_apt_two_bed_m', 'ajd_apt_two_bed_l',
        'ajd_apt_three_bed_s', 'ajd_apt_three_bed_m', 'ajd_apt_three_bed_l',
        'ajd_apt_penthouse_s', 'ajd_apt_penthouse_m', 'ajd_apt_penthouse_l',
    },
    ['unfurnished-shells'] = {
        'shell_low_apartment1', 'shell_low_apartment2', 'shell_low_duo_01', 'shell_low_duo_02', 'shell_low_duo_03',
        'shell_low_duo_04', 'shell_low_flat_01', 'shell_low_flat_02', 'shell_low_flat_03', 'shell_low_flat_04',
        'shell_low_motel', 'shell_low_row_01', 'shell_low_row_02', 'shell_low_studio', 'shell_low_trailer',
        'shell_mid_bungalow', 'shell_mid_duo_01', 'shell_mid_duo_02', 'shell_mid_duo_03', 'shell_mid_flat_01',
        'shell_mid_flat_02', 'shell_mid_house2', 'shell_mid_house3', 'shell_mid_loft', 'shell_mid_row_01',
        'shell_mid_row_02', 'shell_mid_row_03', 'shell_mid_row_04', 'shell_mid_row_05', 'shell_mid_townhouse',
        'shell_high_condo', 'shell_high_duo_01', 'shell_high_duo_02', 'shell_high_duo_03', 'shell_high_estate',
        'shell_high_flat_01', 'shell_high_flat_02', 'shell_high_mansion', 'shell_high_penthouse', 'shell_high_row_01',
        'shell_high_row_02', 'shell_high_row_03', 'shell_high_row_04', 'shell_high_row_05', 'shell_high_villa',
    },
    -- the lab shells that come with qs-drugs-creator and the interiors that come with qs-motorhome
    ['K4MB1-QuasarDrugs'] = { 'k4mb1_basement5_shell', 'shell_coke1', 'shell_weed' },
    ['K4MB1-Motorhomes'] = { 'container2_shell', 'default_housing3_k4mb1' },
    -- the K4MB1 starter shells that ship inside dps_housing
    ['dps_housing'] = {
        -- left out, it crashes the Enhanced game when built (8 Dec 2026): furnitured_midapart
        'container_shell', 'modernhotel_shell', 'shell_frankaunt', 'shell_garagem',
        'shell_lester', 'shell_michael', 'shell_office1', 'shell_ranch', 'shell_store1', 'shell_trailer',
        'shell_trevor', 'shell_v16low', 'shell_v16mid', 'shell_warehouse1', 'standardmotel_shell',
    },
}

---The shell models of every listed pack whose resource is started, sorted by name.
---@return string[]
function Studio_ShellList()
    local out, seen = {}, {}
    for res, models in pairs(StudioPacks) do
        if GetResourceState(res) == 'started' then
            for _, m in ipairs(models) do
                if not seen[m] then seen[m] = true; out[#out + 1] = m end
            end
        end
    end
    table.sort(out)
    return out
end

exports('ShellList', Studio_ShellList)

local packNames = {
    ['K4MB1-EmptyHousingPack'] = 'K4MB1 Empty pack', ['K4MB1-ExclusiveHousingPack'] = 'K4MB1 Exclusive pack',
    ['K4MB1-StarterShells'] = 'K4MB1 Starter pack', ['housing_pack'] = 'Housing pack',
    ['K4MB1-GaragesPack'] = 'K4MB1 Garages pack', ['K4MB1-IllegalOperationsPack'] = 'K4MB1 Illegal pack',
    ['K4MB1-MiscPack'] = 'K4MB1 Misc pack', ['K4MB1-PremiumHousingPack'] = 'K4MB1 Premium pack',
    ['dps_shells'] = 'Free shells', ['ra_rosewood_apartment'] = 'Rosewood apartment',
    ['qs_wooden_shell_pack'] = 'Quasar wooden pack', ['qs_everyday_homes'] = 'Quasar everyday homes',
    ['qs_modern_garages_living'] = 'Quasar garages', ['jordqn_free_shells'] = 'Jordqn free shells',
    ['dc_hotelshell'] = 'DC hotel', ['Shell5'] = 'Pata shell', ['dps_housing'] = 'K4MB1 Starter pack',
    ['furnished_shells'] = 'Furnished shells', ['shell_store3'] = 'Store shell',
    ['ajd-apartment-shells'] = 'AJD apartments', ['unfurnished-shells'] = 'Unfurnished shells',
}

---The pack a shell comes from, as a short name; nil if it is in no listed pack.
exports('ShellPack', function(model)
    for res, models in pairs(StudioPacks) do
        for _, m in ipairs(models) do
            if m == model then return packNames[res] or res end
        end
    end
end)
