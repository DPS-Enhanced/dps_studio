/* What the props are called and what they are for. Studio's Place tab and its search read this.
   USES  the groups: a prop is in every group whose words are in its model name.
   SAME  words that mean the same thing: typing one finds the others.
   Tested by tests/props.js. */
(() => {
  'use strict';
  // [key, name, icon, words in the model name (each starts a word), rooms whose own group this is]
  const USES = [
    ['seating', 'Chairs and seats', 'fa-chair', 'lsea|easychair|chairarm|chairstrip|sofacorn|sofa|couch|chair|chairs|stool|stools|barstool|seat|seats|bench|armch|recliner|ottoman|pouf|beanbag|lounger|daybed|offchair|offchairs|deckchair|wheelchair'],
    ['tables', 'Tables and desks', 'fa-table', 'ctal|endt|sidelrg|sidesml|desksetb|table|tables|desk|desks|counter|podium|lectern|tabl|workbench|sidetable|coffeetable|coftable|worktop|dinetable'],
    ['storage', 'Shelves and storage', 'fa-box-archive', 'sideboardl|sideboards|avunitl|avunits|bathcab|dec_pack_wall|offshelfclo|filecabtall|cabinetbrkn|kortzcrate|storebox|shelf|shelves|shelv|cabinet|cab|drawer|drawers|wardrobe|locker|lockers|rack|racks|dresser|cupboard|bookcase|safe|chest|trunk|basket|storage|crate|crates|box|boxes|boxpile|cardbordbox|toolchest|sideboard|filecab|unit'],
    ['lighting', 'Lights', 'fa-lightbulb', 'lamptable|lightpendant|floorlampwait|lampshade|light|lights|lamp|lamps|chandel|chandelier|pendant|lantern|candle|candles|neon|bulb|sconce|spotl|floodl|fairyl|strobe|floorlamp|tablelamp|walllight|lampa|worklight|striplight|led'],
    ['screens', 'TVs and computers', 'fa-tv', 'ster|cctvcam|cctvmount|cctvstation|tv|tvs|gaming|telly|flatscreen|monitor|screen|screens|laptop|computer|comp|pc|phone|phones|console|keyboard|printer|projector|camera|cctv|server|router|radio|speaker|tablet|ipad|hifi|dvd|sreen|scrn|pcs|desktop|modem|tapeplayer|cam|remote', /tech|hacker|computer/],
    ['decor', 'Art and decoration', 'fa-palette', 'artgolddisc|rugwooll|rughidel|artwallrecp|bathart|blankcanvas|photoref|paintbrush|ornaeagle|oegg|blindsclosed|dec_head|dec_plate|acc_bowl|acc_jar|artbook|artpalette|goldbar|art|artwall|artwallm|artwalll|artifact|paint|painting|picture|pictures|pic|pics|frame|poster|posters|statue|vase|vases|sculpt|sculpture|clock|mirror|mirrors|trophy|rug|rugs|carpet|mat|mats|curtain|curtains|blind|blinds|cushion|pillow|ornament|figurine|figure|globe|flag|flags|toy|toys|teddy|plaque|canvas|photo|award|graffiti|deca|balloon|photoframe', /gallery|art|museum/],
    ['living', 'Living room', 'fa-couch', 'sofa|couch|armchair|arm_chair|armch|recliner|ottoman|pouf|beanbag|bean_bag|footstool|coffee_table|coffeetable|coftable|sidetable|side_table|tv_stand|tvstand|tvunit|fireplace|rug|rugs|cushion|pillow|throw|curtain|lounge', /home|house|apartment|villa|mansion|living/],
    ['kitchen', 'Kitchen', 'fa-kitchen-set', 'kitchen|kitch|kit|kitcol|fridge|freezer|oven|cooker|stove|microwave|sink|kettle|toaster|dish|dishwasher|pan|pans|pot|pots|knife|knives|chopping|blender|fryer|grill|extractor|tap|teapot|utensil|washer|bbq', /kitchen/],
    ['bedroom', 'Bedroom and clothes', 'fa-bed', 'bed|beds|bedside|bedsidetable|mattress|bunk|crib|cot|wardrobe|dresser|duvet|pillow|nightstand|clothes|hanger|shoe|shoes|shoebox|hat|hats|cap|caps|jacket|shirt|dress|dressing|mannequin|closet|makeup|perfume|jewel|laundry|daybed|suitcase|luggage', /bedroom|motel|hotel|closet/],
    ['bathroom', 'Bathroom', 'fa-bath', 'toilet|shower|bath|bathroom|towel|towels|basin|soap|loo|urinal|tooth|toothbrush|toothb|shampoo|bathtub|bidet|sponge|toiletries|razor|jacuzzi|hottub|washbasin|bog|bogroll', /bathroom/],
    ['plants', 'Plants', 'fa-seedling', 'palmplant|palmplant1|plant|plants|plantpot|potplant|pot_plant|potted|planter|flower|flowers|fern|bonsai|cactus|vase_flower|bouquet|terrarium|hanging_plant|houseplant|acc_plant|int_plant'],
    ['office', 'Office', 'fa-briefcase', 'office|off|offchair|desk|desks|file|files|filing|filecab|folder|paper|papers|whiteboard|board|binder|clipboard|stapler|pen|pens|pencil|notepad|book|books|printer|photocopier|copier|shredder|watercooler|corp|cd_paper|calendar|stationery|memo|conf|boardroom|briefcase|laptop|cork|noticeboard|ex_prop|ex_mp|telephone', /office|agency|bail|lawyer|company|real estate/],
    ['bar', 'Bar and club', 'fa-martini-glass', 'bar|bars|barstool|bar_stool|beer|beers|wine|whisk|vodka|rum|tequila|champ|cocktail|shot|shots|shotglass|keg|optic|bottle|bott|ba_prop|battle|dj|club|decks|disco|dance|strip|stripper|ashtray|hookah|shisha|jukebox|pub|pint|liquor|drink|drinks|nightclub|lounger|velvet', /bar\b|club|lounge|tequi/],
    ['food', 'Restaurant and food', 'fa-utensils', 'food|pizza|burger|bs_|taco|donut|cake|bread|fruit|veg|meat|steak|fish|sushi|noodle|coffee|cafe|menu|cutlery|plate|plates|tray|napkin|ketchup|sauce|snack|crisp|crisps|candy|choc|icecream|ice_cream|soda|cola|ecola|sprunk|water_bottle|can|cans|vend|vending|hotdog|bean|fries|cup|cups|mug|coffeemachine|popcorn|egg|cheese|berries|restaurant|diner|kfc|tea|juice|lollipop|uwu|chick|bacon|sandwich|salad|donuts|turkey', /restaurant|cafe|diner|pizza|burger|food|kitchen/],
    ['shop', 'Shop', 'fa-store', 'shop|till|tills|register|cashreg|checkout|ret|display|disp|mannequin|shopping|trolley|basket|rack|racks|counter|fridge_shop|cooler|coolers|gondola|store|market|stall|sale|forsale|247|ltd|cashier|scales|price|scanner|perfume|clothes', /shop|store|market|boutique|dealer|showroom/],
    ['garage', 'Garage and tools', 'fa-wrench', 'tool|tools|toolbox|toolchest|drill|saw|hammer|wrench|spanner|jack|lift|carlift|engine|tyre|tyres|tire|tires|wheel|wheels|rim|rims|exhaust|bumper|spoiler|carjack|car_jack|compressor|weld|welder|welding|ladder|workbench|oil|oilcan|petrol|gas|gascan|jerrycan|jerry|fuel|garage|gar|chopshop|spray|paint_can|paintcan|spraycan|mechanic|battery|carcreeper|tun|lsc|cable|toolb|impexp', /garage|mechanic|workshop|custom|tow|car |cars|mod shop|hangar/],
    ['music', 'Music and stage', 'fa-guitar', 'guitar|drum_kit|drumkit|drums|piano|amp|speaker|speakers|mic|microphone|mixer|mixing|studio|dj|turntable|stage|spotl|instrument|record|vinyl|synth|headphone|headset|keyboard_music|el_guitar|stagelight|tripod|boom', /studio|music|comedy|theater|stage|cinema/],
    ['arcade', 'Arcade and games', 'fa-gamepad', 'arcade|pinball|airhockey|air_hockey|dart|darts|dartboard|pool_table|pooltable|poolball|pool_ball|poolcue|pool_cue|pool_rack|snooker|foosball|boardgame|chess|joystick|gamepad|videogame|claw|bowling|bowl_pin|skeeball|jukebox|ticket', /arcade|game/],
    ['casino', 'Casino', 'fa-dice', 'casino|slot|slots|slotmachine|roulette|poker|blackjack|chip|chips|vw_prop|dice|betting|croupier|cards|card|luckywheel|lucky_wheel|wheel_fortune|vwint', /casino/],
    ['gym', 'Gym and sport', 'fa-dumbbell', 'gym|weight|weights|dumbbell|dumbell|barbell|barbells|treadmill|punch|punchbag|punch_bag|yoga|exer|exercise|bike_ex|muscle|golf|tennis|basketball|bskball|ball|balls|football|baseball|boxing|skate|skateboard|surf|surfboard|bball|goal|pullup|curl_bar|hoop|scuba|hockey', /gym|boxing|fight|sport/],
    ['medical', 'Medical', 'fa-kit-medical', 'medic|medical|hospital|hosp|bandage|syringe|stretcher|gurney|defib|firstaid|first_aid|health|medkit|xray|x_ray|wheelchair|pill|pills|pillbottle|medstation|surgical|surgery|scalpel|ambulance|coroner|morgue|bodybag|body_bag|v_med|oxygen|monitor_med|crutch|dentist|lab_coat|skull|ld_health|tablet_pill', /hospital|medical|doctor|clinic|morgue|lifeguard/],
    ['police', 'Police and jail', 'fa-shield-halved', 'police|cop|cops|cs_police|handcuff|cuff|cuffs|cell|jail|prison|evidence|mugshot|badge|riot|barrier_police|fib|cia|sheriff|swat|baton|taser|radar|fingerprint|wanted|noose|detector|metaldetector|metal_detector|mrpd|evd|holding|interrogation|shield|taped|policetape|cctv|walkie|flashlight', /police|jail|prison|fbi|evidence|government|sheriff/],
    ['drugs', 'Drugs and labs', 'fa-flask', 'drug|drugs|weed|coke|cocaine|meth|crack|lsd|acid|bong|joint|spliff|blunt|heroin|pills|chem|chemical|lab|labs|flask|beaker|burner|scale|scales|baggy|bag_weed|cannabis|hydro|grow|growlight|bkr_prop_weed|bkr_prop_coke|bkr_prop_meth|microscope|test_tube|testtube|smug|smuggler|cig|cigs|cigar|pipe_meth', /drug|weed|coke|cocaine|meth|lab\b|acid/],
    ['money', 'Money and heists', 'fa-sack-dollar', 'cash|money|gold|goldbar|bullion|vault|safe|heist|loot|diamond|jewel|jewels|necklace|bank|atm|dollar|moneybag|counterfeit|printer_money|print|keypad|hack|hacking|c4|bomb|explosive|laser|thermite|deposit|keycard|swipe|swipecard|briefcase|duffel|holdall|bag|bags|fakeid|ransom|disptray', /vault|bank|heist|money|counterfeit|fake/],
    ['guns', 'Guns and army', 'fa-gun', 'gun|guns|pistol|rifle|assaultrifle|carbinerifle|carbineriflemk|sniper|snip|shotgun|smg|ammo|grenade|bullet|bullets|mil|military|army|armor|armour|missile|rocket|weapon|weapons|target|gunrack|gun_case|gr_prop|knife|machete|bunker|sandbag|bodyarmour|holster|w_|mg|minigun|launcher|cartridge|mags|boxmag', /gun|bunker|weapon|military|army|armory/],
    ['party', 'Holidays and parties', 'fa-gift', 'xmas|christmas|mpchristmas|santa|gift|gifts|present|presents|snowman|bauble|tinsel|halloween|pumpkin|skeleton|spider|coffin|ghost|balloon|balloons|firework|fireworks|party|confetti|birthday|valentine|wedding|easter|gravestone|gravestones|tumbler|witch|cobweb'],
    ['pets', 'Pets and kids', 'fa-paw', 'pet|pets|petz|dog|dogs|dogtoy|doghouse|cat|catbed|cattree|kennel|fishtank|aquarium|fish_tank|toy|toys|teddy|crib|cradle|playground|swing|slide|sandpit|bird_cage|birdhouse|hamster'],
    ['yard', 'Yard and beach', 'fa-umbrella-beach', 'patio|garden|gard|gard_|bbq|gazebo|parasol|umbrella|deckchair|lounger|hammock|picnic|picnictable|mower|lawnmower|hose|sprinkler|shed|greenhouse|tent|camp|camping|campfire|firepit|fire_pit|beach|byard|rake|wheelbarrow|plastic_chair|jacuzzi|hottub|pool|fountain|coolbox|cooler|poolfloat|watering|decking'],
    ['street', 'Street and signs', 'fa-road', 'sign|signs|cone|cones|roadcone|barrier|barriers|bollard|post|postbox|mailbox|letterbox|news|newspaper|hydrant|dumpster|bin|bins|rub|trash|litter|rubbish|garbage|binbag|busstop|bus_stop|parking|parkingmeter|phonebox|payphone|billboard|traffic|streetlight|fence|fnclink|fncwood|bench|roadpole|trafficcone|wheeliebin|wheelie'],
    ['work', 'Warehouse and building site', 'fa-helmet-safety', 'pallet|pallets|crate|crates|boxpile|forklift|container|barrel|barrels|drum|cement|concrete|scaffold|scafold|scaff|brick|bricks|plank|planks|wood|woodpile|constr|cnst|cons|const|generator|gen|sacktruck|handtruck|hand_truck|worklight|cable|cables|cablereel|pipe|pipes|hardhat|hard_hat|toolbox|skip|sack|sacks|conveyor|conv|machine|machinery|cargo|dock|ind|shovel|spade|pickaxe|mine|logpile|log|logs|storagetank|girder|crane|oildrum', /warehouse|factory|construction|dock|plant\b|foundry|recycling/],
  ];
  const uses = USES.map(([key, label, icon, words, room]) => ({ key, label, icon, room: room || null, re: new RegExp(`_(?:${words.replace(/_+(?=\||$)/g, '')})(?=[_0-9])`) }));

  const SAME = [
    'couch sofa settee loveseat', 'armchair recliner armch', 'chair chairs seat offchair', 'stool barstool footstool', 'tv television telly tvs flatscreen|screen monitor',
    'trash_can garbage_can bin bins wheeliebin dumpster', 'trash_bag garbage_bag binbag', 'trash garbage rubbish rub litter bin bins binbag waste dumpster wheeliebin', 'fridge refrigerator freezer cooler', 'cabinet cupboard cab filecab', 'lamp light lights lighting floorlamp bulb',
    'vending vend vendingmachine', 'arcade pinball videogame game games', 'closet wardrobe dresser', 'stove cooker oven hob', 'faucet tap', 'bathtub bath tub', 'jacuzzi hottub hot_tub',
    'toilet loo bog restroom', 'computer pc laptop comp desktop', 'phone telephone cellphone payphone', 'register till checkout cashier', 'picture pic painting frame photo artwork artwallm artwalll artwall poster', 'plant plants potplant plantpot planter houseplant pot_plant',
    'carpet rug mat rugs', 'curtain curtains drapes blind blinds', 'pool_table pooltable billiards snooker', 'tire tires tyre tyres wheel', 'gas petrol fuel jerrycan', 'truck lorry', 'flashlight torch', 'cone roadcone trafficcone', 'crate crates box boxes cardbordbox boxpile',
    'gun guns pistol rifle shotgun weapon smg sniper', 'ammo bullets cartridge', 'money cash dollar moneybag', 'gold bullion goldbar', 'weed marijuana cannabis', 'coke cocaine', 'cigarette cig cigs cigar smokes', 'beer beers keg pint', 'liquor whisky whiskey vodka rum tequila booze alcohol',
    'soda cola ecola sprunk pop', 'fries chips crisps', 'candy sweets choc chocolate lollipop', 'cup mug cups', 'shelf shelves shelving rack racks bookcase', 'nightstand bedsidetable bedside', 'speaker speakers hifi stereo', 'mic microphone', 'camera cctv cam', 'medical medic med firstaid hospital medkit',
    'stretcher gurney', 'weights weight dumbbell dumbell barbell', 'punchbag punch_bag boxing', 'mailbox postbox letterbox', 'barrel barrels drum oildrum', 'toolbox toolchest tools tool', 'elevator lift', 'christmas xmas mpchristmas', 'grill bbq barbecue', 'umbrella parasol', 'handcuffs cuffs cuff handcuff',
    'body_bag bodybag corpse', 'safe vault', 'counter bar_counter worktop', 'dj decks turntable', 'jukebox', 'fish_tank fishtank aquarium', 'sink basin washbasin', 'washer washing_machine washingmachine laundry', 'sign signs neon billboard', 'whiteboard board noticeboard corkboard', 'suitcase luggage briefcase', 'bag bags duffel holdall rucksack backpack',
    'mannequin dummy manikin', 'generator genset', 'ladder steps', 'motorcycle motorbike', 'candle candles', 'heater radiator', 'fan aircon airconditioner', 'fireplace fire_place firepit', 'newspaper news', 'flower flowers bouquet', 'toy toys teddy dogtoy', 'gym exercise exer treadmill', 'casino slot slots roulette poker blackjack',
  ].map((s) => s.split(/[ |]+/).map((w) => w.replace(/_/g, ' ')));
  const byWord = new Map();
  for (const set of SAME) for (const w of set) byWord.set(w, [...(byWord.get(w) || []), ...set]);

  /* ---- plain names ---- */
  const PREFIX = /^(i45pt_youtool_|ls_quasar_|gcom_dec_pack_|murm_dec_pack_|mp_b_(?:lit_|sh_|tab_(?=side))?|prop_|proc_|v_res_|v_ret_|v_ilev_|v_serv_|v_corp_|v_club_|v_med_|v_ind_|v_\d+_|v_|apa_mp_h_|apa_prop_|apa_|ex_prop_|ex_mp_h_|ex_|bkr_prop_|imp_prop_|ba_prop_|xs_prop_|h4_prop_|h4_|ch_prop_|vw_prop_|sf_prop_|sf_mp_h_|sf_|tr_prop_|tr_int_|reh_prop_|sum_prop_|sum_|gr_prop_|hei_prop_|hei_heist_|hei_|sm_prop_|xm_prop_|xm3_prop_|m\d\d_\d_prop_|m\d\d_\d_|p_|cs_|amb_prop_|amb_cas_|amb_mhc_|amb_|ac_sth_|4bit_kah_|int_)+/;
  const DROP = new Set(['ch', 'cs', 'ld', 'cr', 's', 'mp', 'h', 'str', 'acc', 'fur', 'int', 'x17', 'm52', 'm61', 'm62', 'm32', 'm42', 'vw', 'ba', 'v', 'prop', 'stn', 'din', 'ing', 'props', 'arena', 'hd', 'gta', 'biker', 'battle']);
  const WORD = { tv: 'TV', tvs: 'TVs', cctv: 'CCTV', pc: 'PC', dj: 'DJ', atm: 'ATM', bbq: 'BBQ', lsd: 'LSD', dvd: 'DVD', led: 'LED', sofacorn: 'corner sofa', sofa: 'sofa', rub: 'trash', binbag: 'trash bag', bin: 'trash can', bins: 'trash cans', tyre: 'tire', tyres: 'tires', vend: 'vending machine', till: 'cash register', offchair: 'office chair', barstool: 'bar stool', cardbordbox: 'cardboard box', boxpile: 'pile of boxes', roadcone: 'traffic cone', toolchest: 'tool chest', gascan: 'gas can', jerrycan: 'gas can', petrol: 'gas', cooker: 'stove', chr: 'chair', tabl: 'table', coftable: 'coffee table', coffeetable: 'coffee table', sidetable: 'side table', floorlamp: 'floor lamp', tablelamp: 'table lamp', lampa: 'lamp', lrg: 'large', lrge: 'large', sml: 'small', sm: 'small', lng: 'long', shrt: 'short', kit: 'kitchen', kitch: 'kitchen', off: 'office', gar: 'garage', cab: 'cabinet', filecab: 'file cabinet', shelv: 'shelf', bott: 'bottle', disp: 'display', cons: 'construction', cnst: 'construction', xmas: 'Christmas', potplant: 'potted plant', plantpot: 'potted plant', bog: 'toilet', pic: 'picture', artwallm: 'wall art, medium', artwalll: 'wall art, large', punchbag: 'punching bag', comp: 'computer', flatscreen: 'flat screen TV', sreen: 'screen', scrn: 'screen', gravestones: 'gravestone', dogtoy: 'dog toy', wheeliebin: 'trash can on wheels', postbox: 'mailbox', letterbox: 'mailbox', cig: 'cigarette', poolball: 'pool ball', bskball: 'basketball', bedsidetable: 'nightstand', artgolddisc: 'gold record', artwallrecp: 'wall art', bathart: 'bathroom art', offshelfclo: 'office shelf, closed', filecabtall: 'tall file cabinet', desksetb: 'desk set', cabinetbrkn: 'broken cabinet', floorlampwait: 'floor lamp', palmplant: 'palm', ornaeagle: 'eagle ornament', blankcanvas: 'blank canvas', blindsclosed: 'blinds, closed', kortzcrate: 'art crate', storebox: 'storage box', cctvmount: 'CCTV mount', cctvstation: 'CCTV station', tab: 'table', sofa2seat: 'sofa, 2 seats', sofa3seat: 'sofa, 3 seats', offshelfdark: 'office shelf, dark', bathcab: 'bathroom cabinet', ctal: 'coffee table', endt: 'end table', lsea: 'love seat', ster: 'stereo', oegg: 'jeweled egg', photoref: 'photo', cctvcam: 'CCTV camera', easychair: 'easy chair', chairarm: 'armchair', chairstrip: 'lounge chair', avunitl: 'TV unit, large', avunits: 'TV unit, small', sideboardl: 'sideboard, large', sideboards: 'sideboard, small', sidelrg: 'side table, large', sidesml: 'side table, small', rugwooll: 'wool rug', rughidel: 'hide rug', lamptable: 'table lamp', lightpendant: 'hanging light', bullpupriflemk: 'bullpup rifle part', carbineriflemk: 'carbine rifle part' };
  function nameOf(m) {
    const bare = m.replace(PREFIX, '') || m, words = [], tail = [];
    for (const t of bare.split('_')) {
      if (!t) continue;
      const p = /^([a-z]*?)(\d+[a-z]?\d*)$/.exec(t);
      if (p && !p[1]) { tail.push(p[2].replace(/^0+(?=\d)/, '').toUpperCase()); continue; }
      const w = p && p[1].length > 2 ? p[1] : t;
      if (p && p[1].length > 2) tail.push(p[2].replace(/^0+(?=\d)/, '').toUpperCase());
      if (/^[a-z]$/.test(w)) { tail.push(w.toUpperCase()); continue; }
      if (!DROP.has(w)) words.push(WORD[w] || w);
    }
    let s = (words.length ? words : [bare.replace(/_/g, ' ')]).filter((w, i, a) => w !== a[i - 1]).join(' ');
    s = s.replace(/^trash trash/, 'trash');
    return s.charAt(0).toUpperCase() + s.slice(1) + (words.length && tail.length ? ' ' + tail.join(' ') : '');
  }

  // Parts of maps, weapons, wheels and stunt tracks: never worth showing until someone asks for them by name.
  const PART = /(^|_)(root\d*|vfx|des|mesh|delta|det|deta|detail|details|dummy|shell|camo|cbl|cabling|cablemesh|over|overlay|blends?|terrain|tunnel|tun\d*\w?|stt|stunt|track|wheel|w|additions|structure|test|fragtest|lod|combined|egs|ripple|emis|emissive|decal|slats|geo|reflect|shadow|kitcol\d*|bblock|fnclink|fncwood|facgate|carrier|hall|walls?|floors?|ceil|ceiling|windows?|win\d*|doorframe|beams?|trim|molding|skirting|ext|build|lighton|lightoff|screen_p\d|p\d)(?=_|$)/;
  const part = (m) => PART.test(m);

  /* ---- search ---- */
  const flat = (s) => ' ' + String(s || '').toLowerCase().replace(/[^a-z0-9']+/g, ' ').trim() + ' ';
  // the words of a search, each with everything else it can be called
  function ask(text) {
    const all = flat(text).trim().split(' ').filter(Boolean), out = [];
    // two words that are one thing (pool table, hot tub) are looked for as one
    for (let i = 0; i < all.length; i++) {
      const two = all[i + 1] && `${all[i]} ${all[i + 1]}`;
      if (two && byWord.has(two)) { out.push({ w: two, one: two, also: [all[i] + all[i + 1], ...byWord.get(two)].filter((a) => a !== two) }); i++; } else out.push(word(all[i]));
    }
    out.joined = all.length > 1 ? [all.join(' '), all.join('')] : [];
    return out;
  }
  function word(w) {
    const one = /(ch|sh|ss|x)es$/.test(w) ? w.slice(0, -2) : w.length > 3 && w.endsWith('s') ? w.slice(0, -1) : w;
    return { w, one, also: [...new Set([...(byWord.get(w) || []), ...(byWord.get(one) || [])])].filter((a) => a !== w && a !== one) };
  }
  const whole = (h, a) => h.includes(` ${a} `) || h.includes(` ${a}s `);
  // How well one thing fits: 0 = not at all. `name` counts for more than `rest`. Both come from flat().
  function score(asked, name, rest) {
    let sum = 0;
    for (const q of asked) {
      let s = 0;
      if (whole(name, q.one)) s = 8;
      else if (q.also.some((a) => whole(name, a))) s = 7;
      else if (name.includes(` ${q.one}`)) s = 5;
      else if (rest && (whole(rest, q.one) || q.also.some((a) => whole(rest, a)))) s = 4;
      else if (q.one.length > 3 && name.includes(q.one)) s = 3;
      else if (rest && q.one.length > 2 && rest.includes(` ${q.one}`)) s = 2;
      else if (rest && q.one.length > 3 && rest.includes(q.one)) s = 1;
      if (!s) return 0;
      sum += s;
    }
    return sum / (asked.length || 1) + (asked.joined && asked.joined.some((j) => name.includes(j)) ? 4 : 0);
  }
  const usesOf = (m) => { const n = `_${m}_`; return uses.filter((u) => u.re.test(n)).map((u) => u.key); };
  const roomUses = (text) => { const t = String(text || '').toLowerCase(); return uses.filter((u) => u.room && u.room.test(t)).map((u) => u.key); };
  globalThis.PropWords = { uses, usesOf, part, roomUses, nameOf, flat, ask, score };
})();
