<p align="center"><img src=".github/dps-logo.svg" alt="DelPerroSands" width="360"></p>

# dps-studio

Admin toolkit for Qbox servers: build walk-in rooms, place furniture, edit doors, mark spots and inspect objects from one panel opened with `/studio`.

## What it is for

Rooms, doors and portals that the people who use them can run themselves. An admin builds a room
or joins two places with a portal once. After that the owner decides who gets in: people, jobs
and gangs from a rank up, a key item, or a passcode. Owners can hand that job to managers. Staff
do not have to be called every time someone joins a business.

## What it looks like

All of these are from the game. They were taken in October 2026, before version 1.6.0, so the
Portals tab is not in them.

| Rooms | Place | Doors | History |
|---|---|---|---|
| <img src="docs/screenshots/01-rooms.jpg" alt="The Rooms tab with three rooms" width="210"> | <img src="docs/screenshots/02-place-library.jpg" alt="The Place tab: the furniture library with a picture for each piece" width="210"> | <img src="docs/screenshots/10-doors.jpg" alt="The Doors tab: the city's doors and who can open them" width="210"> | <img src="docs/screenshots/11-history.jpg" alt="The History tab: every change, with who and when" width="210"> |

A shell on preview in the sky, before it is used:

![The Shells tab with a shell floating in the sky](docs/screenshots/07-shells.jpg)

Placing a piece. It is see-through until it is put down, and the keys are along the bottom:

<img src="docs/screenshots/04-placing.jpg" alt="A filing cabinet being placed in an office" width="640">

Inspect, and the photo booth at work:

<img src="docs/screenshots/08-inspect.jpg" alt="The Inspect card for a shell" width="280"> <img src="docs/screenshots/13-photo-booth-art.jpg" alt="The photo booth taking a picture of a painting" width="340">

Five pictures from the vehicle booth (December 2026, GTAV Enhanced), as saved, shown here on a dark page:

![A car, a bus, an airport tug, a helicopter and a motorbike, each cut out with no background](docs/screenshots/14-vehicle-photos.jpg)

## Features

Everything below is admin only (ACE `dps.entityselector`) unless it says "all players".

**Rooms**
- Make a room from a housing shell (the shell packs listed in `shared/shells.lua`) or from a real interior (bob74_ipl).
- Each room has a door in the world and a way out inside. Players press **E** at either one. The screen fades and moves them.
- Rooms can be locked. Access can be: everyone, staff, jobs or gangs (with a minimum grade), key items, specific citizen ids, or a passcode. Staff always get in.
- Rename a room, move its door, change its shell or way out, copy it, delete it, or teleport to it.
- **Owners and managers (1.5.0).** Staff set a room's owner once with `/roomowner`: a person, or a job or gang. After that no staff are needed. The owner side (the person, or the owner group's boss rank) and the managers they name change who gets in from the door itself: press **G** at any of the room's doors, or type `/roommanage`. They can add or remove people, add or remove jobs and gangs with a lowest rank, add or remove key items, set a passcode, and open or lock the room. The owner side can also name managers (people, or other groups from a rank up) and, for a group owner, lower the rank that counts as a leader. A group owner follows the rank, not the name. Managers always get into their own room. Every change is in History.
- **Place the shell (1.5.0).** A shell no longer has to sit 60 m under its door. Right after a new room is made, and any time with `/roomshell` at the room, a see-through copy of the shell stands in the world with an outline, a box of lines and a line from the door. Arrows slide it, Page Up / Down lift it, Q and E turn it (Shift for big steps, Alt for small), G brings it to where you stand, H puts it back under the door, Enter saves. The readout shows how far it is from the door, how far under or above, the floor height, the size and the facing. Furniture, the way out and extra doors move and turn with it. `/roomdepth <metres>` is the quick way to only change how far under (or, with a minus, above) the door it sits.
- **Buttons, not just commands (1.6.0).** The panel has a **Portals** tab: New portal at my spot, Add the other side where I stand, move or go to a side, rename, words, cars, who may use it, owner, remove. A room's page has Set the owner, Owner's door menu, See and move the shell, Add another door and Remove an extra door. The typed commands below still work and do the same things.
- **Portals (1.6.0).** A portal joins two places: walk up to either side, press E, arrive at the other. Staff make one a side at a time. `/portal` where you stand starts one and asks for a name. Go to the other place by any means, then `/portal` again, or open `/studio` and press the door button (`/portals`), and choose "Add the other side here". A portal with one side is saved and listed for staff, and shows nothing to players until it has both. A portal is a door: it has the same owner, managers and lock as a room (people, jobs and gangs from a rank up, key items, a passcode), and its owner runs the list from the portal itself with **G**. From the list: move a side, go to a side, rename, change the prompt words, allow cars, lock it (jobs and gangs from a rank up, named people, a passcode) or remove it. Changes show at once, with no restart.
- **Passcodes at the door (1.6.0).** A room or portal with a passcode shows "Enter the code" to people not on its list. The server checks the code; it is never sent to players' games. Five tries a minute.
- **Extra doors (1.5.0).** A shell room can have up to 4 more door pairs, all on the room's own lock. Staff: type `/roomexit` inside at the new door (facing into the room), then `/roomexit` again at the outside spot (facing away). `/roomexit remove` takes one away.
- Interior rooms serve one room per interior and cannot be copied.
- **Finished places, by use.** The interiors of the game are sorted by what they are for: Entertainment, Homes, Offices, Shops and services, Garages and workshops, Warehouses and factories, Crime, Heist places, Police and government, Bases and tunnels. Each has a plain name, a picture and a line that says what is in it. All are teleports. The words are in `shared/interiorkinds.lua`.
- **One search.** Typing in Place or Shells searches every prop, interior and shell at once, whatever button is on, and shows how many of each it found. While a room is being made, typing goes straight to that search. Everyday words work: couch finds sofa, trash finds rubbish, TV finds screen.
- **Props by use.** 30 groups such as Kitchen, Office, Arcade and games, Police and jail. A prop can be in more than one, has a plain name, and the kind that fits the room you are in comes first. The words are in `html/propwords.js`.
- **Drive-in interiors.** The button "A car fits" shows the ones a car can enter. At such a room's door the driver takes the car inside with everyone in it.
- All players: rooms load when you are within 250 m and are removed when you leave. Inside a shell room, and while an admin looks at or walks a shell from the Shells tab, the sun, the moon, the daylight and the rain are off for you only, so none of it gets into a closed room. (The look from outside is new in 1.11.1, not seen in game yet. Before that only the walk was covered.)

**Vehicle photos (1.8.0)**
- One button on the Place tab takes a cut-out picture of every vehicle the server has: the framework's list (`qbx_core`) plus every vehicle model the admin's game has loaded, so add-on packs are covered. A vehicle whose pack is not running is left out and shows up again when the pack is back.
- The first run does 5 vehicles as a check. After that the button does all that are left. **Backspace** stops a run; the button carries on where it stopped.
- **Crash skip.** The booth tells the server which vehicle is up before it loads it. If the admin's game goes down on that vehicle, it is marked `crashed` and later runs leave it out, so one bad model cannot stop the run twice. At the end of a run F8 lists every vehicle left out and why (`empty`, `failed`, `crashed`).
- Each vehicle gets one of 12 showroom paints, always the same one for the same model.
- How it is cut out: the vehicle hangs in the sky in front of a flat pink sheet. One shot with it, one without, and only what changed is kept. The outline is pulled in a pixel and any of the sheet's pink is cleaned off, also where it shows through glass. The vehicle is then centred in a 960 x 540 webp with a see-through background.
- Pictures are saved on your own server, in `photos/vehicles/<model>.webp`, and handed out from your own web address (see Configuration).
- Other scripts get a picture with the `getImages({ 'adder', 'sultan' })` export (a table of model to address) or `VehiclePhoto('adder')`, called on Studio's folder name. Studio also provides the name `jg-vehiclestudio`, so a script that asks that resource for `getImages` is answered by Studio.

**Ped photos (1.10.0)**
- One button on the Place tab takes a full-body, cut-out picture of every ped the clothing screen offers. The list comes from [dps_appearance](https://github.com/DPS-Enhanced/dps_appearance) (its `PedModels` export), and its Model cards show the pictures. Without dps_appearance there is no button.
- The first run does 5 peds as a check. **Backspace** stops a run; the button carries on where it stopped. Crash skip works as it does for vehicles.
- Pictures are 384 x 384 webp in `photos/peds/<model>.webp`, on your own server and address like the vehicle pictures. The `photos/peds` folder must exist.
- Other scripts get the list on the game side with the `PedPhotos()` export: `{ base = address, have = { model = version } }`. A picture is at `<base>/<model>.webp`.

**Interior and street photos (1.15.0, used in game 28 December)**

The button "Interior and street photos" in the Shells tab photographs every closed room of the game that `dps_housing` offers, up to four pictures each, by day and in the room's own light, and the street door of every place from two sides. The first run is a test: 10 interiors and every street door. Later runs do what is left. Backspace stops, and a place that takes the game down is skipped next time. A street door that moves counts as a new one. The pictures show on the real estate screen.

**Shell photos (1.11.0; the midnight light of 1.12.3 is not seen in game yet)**
- One button on the Shells tab takes pictures of the inside of every shell. Many shells are sealed boxes, so the camera goes inside: up to four views, picked so that between them they see every room, and one from above with the roof left out.
- The booth brings its own lamps and takes a picture again with more or less light until it is neither dark nor washed out. It stops `night_natural_disasters` while it runs and holds midnight on that admin's screen, so no sun shines through the walls; the weather script comes back on by itself, also when the admin leaves (1.12.7). It starts again with its own first weather and time.
- The first run does 10 shells as a check. **Backspace** stops a run; the button carries on where it stopped. Crash skip works as it does for vehicles. A shell with no floor to stand on is left out and says so.
- The list shows the first picture. The shell you pick shows a large one, a row of small ones to click, and a short line: the number of rooms, when `dps_housing` knows it, then the type and whether it is furnished.
- Pictures are webp in `photos/shells/<model>_1.webp` to `_4.webp` and `<model>_top.webp`, on your own server and address. The `photos/shells` folder must exist.

**Looks and furniture**
- Every room holds saved looks (named sets of furniture), up to 12. Make a new look (blank or a copy), rename, switch or delete it.
- Interior rooms also keep a style per look (bob74_ipl presets: default, full, empty, custom).
- Place any library object. It goes where you look and sits right: flat on the floor or a table, under the ceiling, or with its
  back to the wall. Look at a wall below the top of the piece and it stands there, higher up and it hangs there. It stops at walls and
  other pieces. **G** switches the snap off and on. Fine tune moves it half an inch and 1 degree (Shift: 4 inches and 15 degrees).
- Point and click (**M** in Place). Look at a piece: click moves it, **C** copies it, **R** swaps it for another, **X** removes it.
  **Z** takes back your own last change, up to 50 of them in each room, and never touches what somebody else did.
  **F** flies the view, up to about 100 feet from where you stand. A look holds up to 400 pieces.
- Hide library pieces from the Place list for every admin.
- Practical props only (1.8.6, not seen in game yet). The groups "Other props" and "Map pieces" and every `proc_` model (ground cover the game scatters itself) are left out of the Place list, the group chips and the photo booth. A search by name still finds them, and a room that already holds one keeps it. From 1.8.7 the wild growth in "Plants and garden" is left out the same way (grass, bushes, hedges, ivy, trees, cactus, wild flowers: 349 pieces); pot plants, planters, cut flowers, Christmas trees and garden tools stay (192 pieces). The lists are at the top of `html/app.js` (`LIB_OFF_GROUPS`, `LIB_OFF_NAME`, `LIB_WILD`, `LIB_WILD_KEEP`).

**Shells**
- Preview any shell in the sky, orbit the camera, and walk inside before you use it.
- **You start in a room (1.12.0, tested in game).** Studio measures every floor of the shell and starts you where there are walls round you, not in the gap under the house. **H** goes to the next floor first, then to other spots. If a place does not hold you, the next one is tried.
- **Find front doors (1.13.0, used in game 28 December).** A home can only be made in a shell once its front door is known. This takes ten shells at a time, goes along their walls and stands you in front of the best guess, marked in orange. **E** takes it, the **arrow keys** show the next guess, **Enter** takes the spot you stand on, facing into the room, **Delete** skips the shell and **Backspace** stops. dps_housing saves it, with the name and type it has for that shell; Prepare a shell changes those later. The game log says which guess was right. Needs dps_housing.
- **Check all shells (1.12.0, not seen in game yet).** One button stands you in every shell in turn and sees if the floor holds. **Backspace** stops it; the button carries on where it stopped. A shell that takes the game down is marked and left out of later runs. The shell you pick shows its result, and when all are done the button checks the bad ones again. The numbers behind each result are in the game log and in `dps_studio_shellcheck`.

**Inspect**
- Hold middle mouse to see the model name, type, hash, coordinates, heading and whether you are in an interior. The card stays 8 seconds after release. The last 30 scans are kept in the Inspect tab, and each one is saved to the Spots tab when you let go (1.12.1), under Tags.

**Spots**
- `/spot` and `/pos` save your position to the database. The Spots tab lists the last 400 and can teleport you to them.

**Doors (ox_doorlock)**
- List ox_doorlock doors, change name, locked state, access, auto lock, lockpick and range (1 to 10).
- Make new doors (look at the door and click; click a second door for a double door) and remove doors.
- Door access can be "Everyone" or "Staff only" on top of ox_doorlock's own groups, items, characters and passcode.
- A room can own doors. Changing the room's access updates all of them.

**Voices (1.14.0, not seen in game yet)**
- The voice library of `dps-voice`. Every written line is kept there after the first time it is said, with who said it, the type of voice, mood, topic and area. Search it and press Enter to hear a line. Only you hear it.
- *Put it on a ped*: aim at someone who stays put and click. They say the line when a player walks up (about 13 ft), everyone near hears it, then they stay quiet for two minutes. *On peds* lists them, to go there or take the line off.
- *Live talk* shows what people with a model behind them said lately. It goes away by itself unless you press Keep.
- *Labels* changes what search and scripts find the line by. Needs `dps-voice` 1.4.0 or newer; without it the tab says so.

**History**
- Every room change and door change is logged with who and when. Put a room back to before a change, restore a removed room, or restore a door. The server keeps 200 snapshots per room. Older lines keep their text but cannot be restored.

**Photo booth**
- The Place tab can take a picture of every library piece. Each piece is placed alone in the sky and photographed twice (with and without it), then cut out and uploaded to Fivemanage. Pieces over 12 m, or pieces that never load or show nothing, are left out of Place. The booth also tells the server which piece is up before it loads it: if the admin's game goes down on that piece, it is marked `crashed` and left out of Place, so one bad model costs one crash and not every run after it (1.8.5, not seen in game yet). Backspace stops. The next run continues with the pieces still missing.
- Fixed in 1.10.0, not seen in game yet: many furniture pictures came out as a piece-shaped cut of sky. `screencapture` answers one request behind on GTAV Enhanced, so the picture with the piece and the one without were swapped. The furniture and ped booths now share one stage (`client/stage.lua`) that asks twice, as the vehicle booth does, and hangs the same pink sheet behind the piece. Pictures taken before 1.10.0 are not redone on their own.
- The subject is lit from every side: eight lamps around it on top of the midday sun (1.10.1, `LIGHT` and `LAMPS` in `client/stage.lua`).
- 1.10.2: a ped the game cannot create (it throws) is skipped, and a booth that breaks puts the admin back instead of hanging. Messages on screen no longer end up in a picture. Brighter lamps, and no pink left between fingers.
- The DPS HUD and the panel are put away before the first picture and come back when the run ends.

**Map flyover**
- `/mapflyover` flies a top-down camera over every map pack listed in `flyover/targets.json` that has no picture yet. Pictures (1600 x 900 webp) are saved as text files in `flyover/shots/<pack>.txt`. Backspace stops. The next run continues.

**Club crowds**
- `/crowd` makes a venue where you stand and marks its dance spots and staff spots (DJ, bartender, bouncer). Each player's game shows the dancers and staff only while that player is inside the venue. Everybody sees the same people, and they change each day. Each one is put on the measured floor and shown once the feet are on it. A venue holds up to 80 dance spots and 12 staff spots, and shows at most 45 dancers. The crowd level is `off`, `light` or `packed`.
- The After Hours dance spots, the dances and the patron models come from PichotM's `fivem-nightclub-ped` (MIT licence).

## Prerequisites

Required (set in `fxmanifest.lua`):
- `ox_lib`
- `oxmysql`

Used by the code, needed for the matching feature:
- `qbx_core` (job and gang lists and player data for door pickers and room access)
- A shell pack listed in `shared/shells.lua` (only the shells of packs that are started are offered, and the shell list is empty without one)
- `ox_doorlock` (Doors tab, door access hook, room doors). [dps_doorlock](https://github.com/DPS-Enhanced/dps_doorlock) answers to that name
- `ox_inventory` (key item list and the key item check on room doors)
- `screencapture` (photo booth, vehicle photos and `/mapflyover`)
- `bob74_ipl` (interior rooms and interior styles)
- A weather sync resource that answers `qb-weathersync:client:DisableSync` and `qb-weathersync:client:EnableSync` (used for no sun and rain inside rooms, and to hold the clock in the booths and the flyover)
- A Fivemanage image key for the furniture photo booth (see Configuration)
- A web server that serves the `photos` folder, for vehicle photos (see Configuration)

The Doors tab button runs `/doorlock`. The panel's fleet button runs `/fleet`. Those commands come from other resources.

The code does not state a minimum game build. It needs Lua 5.4 (`lua54 'yes'`).

## On its own, and with other scripts

**On its own.** With only `ox_lib`, `oxmysql` and Qbox, Studio builds portals, marks spots,
inspects objects and saves looks. A portal is the simplest useful thing it does: stand at an
office door, save one side, walk to the roof, save the other. Players now walk between them, and
the owner decides who may.

**With shell packs.** Studio turns the shells of every started pack listed in `shared/shells.lua`
into rooms anywhere on the map: an office above a shop, a back room behind a bar, a gang
safehouse. Studio does not sell or rent homes. Furniture comes from Studio's own library
(`html/library.json`). Each shell shows up in Studio with notes on what it is good for. A ghost of the shell is shown while you place it, so a shell can be set
inside a real building without trapping players in a wall.

**With ox_doorlock.** Real doors on the map get the same owner, manager and lock rules as Studio
rooms, edited from the same panel.

**With an ox_inventory based inventory.** A room or portal can ask for a key item. Hand out the
item and you have handed out the key.

**With bob74_ipl.** The game's own closed interiors (offices, clubhouses, bunkers) become rooms
with a door wherever you want it. Each interior can be used once.

## Works with

| Resource | How |
|---|---|
| qbx_core | Job and gang lists, ranks and player data, for access rules and the owner pickers. |
| Shell packs listed in `shared/shells.lua` | The shells of every pack that is started are offered for rooms. |
| dps_core | Studio's log lines go to its record when it is running. It also keeps sun and rain out of rooms. |
| dps_hud | The HUD goes away while Studio is in use. |
| ox_doorlock, or [dps_doorlock](https://github.com/DPS-Enhanced/dps_doorlock) | The Doors tab edits its doors, and room doors use its access hook. |
| ox_inventory, or [dps-inventory](https://github.com/DaemonAlex/dps-inventory) | Key items: the item list for the picker and the check at a door. |
| bob74_ipl | Game interiors used as rooms, with their styles. Each interior can be used once. |
| screencapture | The photo booth, vehicle photos and `/mapflyover`. |
| A qb-weathersync style weather resource | No sun and rain inside rooms. Holds the clock in the booths and the flyover. |
| [dps-fleet](https://github.com/DaemonAlex/dps-fleet) | The panel's fleet button opens it. |

Each of these is optional except `ox_lib` and `oxmysql`. A missing one switches off its own
feature and nothing else.

## Recent changes

- **28 December 2026, 1.24.0.** New room: Back from "where does it lead?" opens the name again, filled in. The door stays where it was marked. Not seen in game yet.
- **28 December 2026, 1.23.0.** A test: Studio asks the game for three of its own prop files (apartment furniture, one office, the yacht) that otherwise load only with their own interior. The log says for each if it came in. Not proven in game yet.
- **28 December 2026, 1.22.0.** 898 more pieces in the Place list: every piece the real estate furniture list and the furniture store use, and props from the game's own files that were missing, among them the newest update's paintings and statues, sofas, lamps, rugs and doors. The log now tells apart props the game has not loaded and props from packs that are not running. Not seen in game yet.
- **28 December 2026, 1.21.0.** Point and click: look at a piece to move, copy, swap or remove it. Pieces snap to floors, walls,
  ceilings and tables. Undo for your own last changes. A view that flies. First step of one decorating tool for rooms and
  homes. Not seen in game yet.
- **28 December 2026, 1.20.0.** One search over props, interiors and shells, with everyday words. Props are in 30 groups by
  use with plain names. Decorate and Build are one list now, Props. Not seen in game yet.
- **28 December 2026, 1.19.0.** The interior list says what a place is and what to use it for, with a picture, in place of
  the name of a game update. One search over shells and interiors. A new room starts with an empty search. Not seen in game yet.
- **28 December 2026, 1.18.1.** "Go inside" in the Shells tab keeps the screen dark until the place is loaded (15 seconds at
  most), uses the measured floors of `dps_housing` 2.29.1 and checks there is a floor. When there is none it takes the admin
  back and says so. Before, big places could leave them hanging in the air. Not seen in game yet.
- **28 December 2026, 1.18.0.** Pictures of homes in real buildings (MLOs): the camera looks for the rooms inside the
  outline the agent walked, on every floor, and takes up to four. An admin can also walk round and take up to four by
  hand, for a building or a game interior. The camera stays out of pits under the floor. A new try that fails keeps the
  pictures that are there. Export `PlacePhotos({ home = id } or { room = label }, own)`. Needs `dps_housing` 2.29.0.
  Not seen in game yet.
- **28 December 2026, 1.17.4.** Shells tab: the line over the list keeps its width next to the buttons. Shells the photo
  booth skipped get a "Try again" button; before, they counted as done. Not seen in game yet.
- **28 December 2026, 1.17.3.** Interior photos: the camera no longer goes to a part of a room that has no measured
  floor at its height (it stood in the sky over the Union Depository vault). Needs `dps_housing` 2.28.3. Not seen in
  game yet.
- **28 December 2026, 1.17.2.** Interior photos: rooms of our own maps work (the Little Italy loft). A room the game does
  not notice is named to it, and is never photographed from outside. A mostly black view is passed over for a better one,
  and the ground floor comes before the beams. Needs `dps_housing` 2.28.2. Used in game 28 December.
- **28 December 2026, 1.17.1.** One way to hold the admin's body and one way to let go (`client/body.lua`), for every screen
  that moves them. A limp or falling body stands up before it is frozen, and lands on measured ground. The game log
  says how the body was at each step. Used in game 28 December.
- **28 December 2026, 1.17.0.** Interior photos are quicker: the best two views of a room, taken as soon as they are
  sharp, from the floors `dps_housing` measured. A dark picture is brightened after it is taken, a blank wall is thrown
  away. Used in game 28 December: 348 of 382 pictures good.
- **28 December 2026, 1.16.2.** Interior photos: the camera tells the game which room it is in, so a room is never half
  drawn. It finds the floor in tall rooms and rooms with levels, lights a dark room with bright windows, leaves out views
  from outside, the screen stays black between pictures, and it waits until the picture stops getting sharper. It picks the angles with
  depth and furniture, never with something right in front of the camera, and no longer waits on a floor that is not there. Used in game 28 December.
- **28 December 2026, 1.16.1.** Interior photos wait until the room is loaded and sharp, and the camera stays inside
  the room. A room or a street that will not load is skipped, not photographed empty. Needs `dps_housing` 2.27.0. Used in game 28 December.
- **28 December 2026, 1.16.0.** Making a room is easier to follow. "Pick a shell" opens the shell list at once, and
  everyone can go in until you change it in the room. A refused name stays on screen with the reason. Every step,
  every refusal and every screen error goes to the server log. Not seen in game yet.
December 2026, version 1.8.0:

- **Vehicle photos.** A cut-out picture of every vehicle, taken in game, saved on the server and served from its own address. It replaces jg-vehiclestudio, whose own capture returns a blank frame on GTAV Enhanced.
- **`getImages` and `VehiclePhoto` exports.** Studio provides `jg-vehiclestudio`, so scripts that ask that resource for pictures get these.
- **Pictures asked for twice.** On GTAV Enhanced `screencapture` (with `protocol 'nui'`) answered each request with the frame from the request before it. The vehicle booth asks twice with the scene held still and uses the second answer.

December 2026, for the DPS server on GTAV Enhanced:

- **Sixty more empty shells (26 December, 1.10.4).** Fifteen apartments, from a studio to a penthouse, from the `ajd-apartment-shells` pack ([AJTheDev](https://github.com/AlexJamesDean/ajd-free-fivem-apartment-shells)), and 45 low, mid and high end homes from the `unfurnished-shells` pack ([Geckomacabre](https://github.com/Geckomacabre/unfurnished-shells)). The packs are not part of this repo. Not seen in game yet.
- **Eight prop packs in the Place list (26 December, 1.9.0).** Second hand furniture, wall art, Boho bathroom, Kawaii, picnic and garden, a beach coffee bar, daybeds and a coffin table: 217 pieces, each under the right heading. `tools/build_library.py --add` puts a new pack in the list without a full rebuild. Not seen in game yet.
- **Who is falling (1.12.5).** Anybody who falls within 150 m of you is written to the game log: model, place, and the script that made them.
- **Lower rooms count as rooms (1.12.9).** The shell check and the photo booth accept a room from 5 ft 11 in high. `barbers_shell` (only its door was solid) and `k4_house7_empty` (all black) are off the list.
- **Shell photos are not burnt out (1.12.8).** The booth switches off the game's glow and automatic brightness on that admin's screen, measures the shell without the dark round it, and tries up to seven light strengths.
- **Shell booth no longer flashes (1.12.7).** The weather script set the clock at the same time as the booth. It is stopped while the pictures are taken.
- **No more flashing, and no HUD (26 December, 1.8.8).** Studio asked to hold the clock at midnight inside a shell, the game pulled it back, and the light flashed between the two. Studio no longer asks. The DPS HUD is away while the panel is open and while you place, edit or walk. Going to a place yourself keeps it, because you need the map. Not seen in game yet.
- **No rain in the booths (21 December, 1.8.4).** Both photo booths cleared the rain once at the start and nothing held the weather after that, so rain or a storm came back mid run. Both now set a clear sky and no rain every frame, for the admin taking the pictures only, and hand the weather back at the end. Not seen in game yet.
- **No more fall loop (20 December, 1.8.3).** Walking into a shell with nothing to stand on put you back and dropped you again, for ever. After three falls you are now taken back to the panel and told the shell has no floor to stand on.
- **The 13 `k4_box_` shells left out (26 December, 1.11.2).** They are empty boxes, not homes. The house builder in `dps_housing` builds its rooms inside them and finds them by name, so the K4MB1 Empty pack must stay running.
- **`apart_luxe_1` left out (20 December, 1.8.2).** The Jordqn luxury apartment shell crashes the Enhanced game the moment it is built, so it is no longer offered. The other three Jordqn shells stay.
- **Three more shells (20 December).** The list now has the two furnished shells (`furnitured_lowapart`, `furnitured_motel`) from the `furnished_shells` pack and the store shell from the `shell_store3` pack.
- **Shell list per pack.** `shared/shells.lua` lists every shell the server streams, by pack (K4MB1 Empty, Exclusive, Garages, Illegal Operations, Misc and Premium, dps_shells and the others). It also lists the 16 K4MB1 starter shells, which come from either the `K4MB1-StarterShells` resource or the copy inside dps_housing (the same models, so whichever is started offers them), and the three Quasar packs, plus the three lab shells that come with qs-drugs-creator and the two interiors that come with qs-motorhome. The four K4MB1 storey shells (`k4_1story_empty` to `k4_4story_empty`) are left out because the player falls through their floor on Enhanced. Nine shells are left out because they crash the Enhanced game when built: `free_shell1`, `furnitured_midapart` and seven furnished Fury shells (`cozy_shell_f`, `midshell1_f`, `midshell2_f`, `starter_shell_f`, `fury_shell07`, `fury_shell08`, `fury_shell09`).
- **Shell names in the log.** The game log names each shell before Studio loads it and before it builds it, so a crash on a bad model names the model.
- **`ShellList` export.** Every streamed shell, for [dps_housing](https://github.com/DPS-Enhanced/dps_housing), which sells them as homes.
- **`ShellPack(model)` export.** Which pack a shell model comes from.
- **The record.** Studio's log lines go to the `dps_core` record (`/dpslogs`) when `dps_core` is running.

12 November 2026, version 1.6.0:

- **Owners and managers.** A room or portal has an owner, who can be a person or a group. The owner sets who gets in and can name managers to do it for them. Group leaders manage by rank until the owner says otherwise.
- **Portals.** Two places joined like a door. Make one side, go wherever the other side is, and finish it later from the Portals tab. A portal takes the same lock rules as a room.
- **Locks.** People, jobs and gangs from a rank up, key items, and a passcode.
- **Place the shell.** A ghost of the shell is shown while you move and turn it into place, so a shell can sit inside a real building. Each room keeps its own depth.
- **Buttons for everything.** Room tools (owner, manage, move the shell, add or remove an exit) are buttons in the panel. Nothing needs a typed command.
- **`/studio`.** The panel opens with `/studio`. It was `/admin`.
- **Esc.** Pressing Esc while Studio is in use closes the Studio screen and never opens the game's pause menu.
- **Leave game (1.10.3).** A button at the bottom of the panel puts you back where you stood and takes you out to the FiveM menu. While Studio is in use, each Esc press is written to the game log with what held it. Not seen in game yet.
- **Shell notes.** Most listed shells carry a note on their pack, use and type.
- **Game interiors.** The interior list reads from `bob74_ipl`. Only closed interiors are listed, and each can be used once.

## Author

Made by [DaemonAlex](https://github.com/DaemonAlex) for DelPerroSands.

## Other DPS scripts

All of these are made for DelPerroSands and run together on one Qbox server. Each one works on
its own. The ones marked "pairs with" do more when both are running.

| Script | What it does |
|---|---|
| [dps-inventory](https://github.com/DaemonAlex/dps-inventory) | The inventory: ox_inventory with equipment slots, backpacks, armour plates and a self status panel, in the DelPerroSands colours. |
| [dps-medical](https://github.com/DaemonAlex/dps-medical) | Patient records, illness and diagnostic tests. A companion to wasabi_ambulance. Pairs with dps-inventory: symptoms and diagnoses show on the status panel. |
| [dps-insurance](https://github.com/DaemonAlex/dps-insurance) | Ties m-Insurance into the MDT, impound, hospital and medical chart, and raises premiums for incidents other scripts report. Pairs with dps-medical and dps-fuel. |
| [dps-shops](https://github.com/DaemonAlex/dps-shops) | Shop clerks who greet, react to robberies, talk back through dps-ainpcs and remember trouble, plus player-owned stores with delivery runs. Pairs with dps-ainpcs. |
| [dps-fleet](https://github.com/DaemonAlex/dps-fleet) | Vehicle browser and workshop on one panel: extras, liveries and mods for emergency vehicles. |
| [dps-parking](https://github.com/DaemonAlex/dps-parking) | Parking with valet, impound, violations and reserved spots. |
| [dps-vehiclepersistence](https://github.com/DaemonAlex/dps-vehiclepersistence) | Vehicles stay where they were parked. Pairs with dps-parking. |
| [dps-towjob](https://github.com/DaemonAlex/dps-towjob) | Queue-based tow job with jg-mechanic integration. |
| [dps-services](https://github.com/DaemonAlex/dps-services) | Request a tow and follow it live on the lb-phone and lb-tablet. Pairs with dps-towjob. |
| [dps-autoshops](https://github.com/DaemonAlex/dps-autoshops) | Self-service repair shops when no mechanic is on duty. |
| [dps-cityworker](https://github.com/DaemonAlex/dps-cityworker) | City infrastructure job and career. |
| [dps-ainpcs](https://github.com/DaemonAlex/dps-ainpcs) | NPCs you can talk to, with trust, quests and intel. Other scripts can make their own NPCs talk (dps-shops clerks). |
| [dps-badpeds](https://github.com/DaemonAlex/dps-badpeds) | Police interaction with NPCs: stops, arrests, intel and jail records. |
| [dps-gangwars](https://github.com/DaemonAlex/dps-gangwars) | Ambient gang NPCs, territory population and war reinforcements. |
| [dps-rotations](https://github.com/DaemonAlex/dps-rotations) | Moves dealers, harvests and other spots on a fixed schedule. |
| [dps-trains](https://github.com/DaemonAlex/dps-trains) | The train system. Pairs with dps-trains-stock, dps-traintools and dps-transitapp. |
| [dps-transitapp](https://github.com/DaemonAlex/dps-transitapp) | Live train arrival boards on the lb-phone. |
| [dps-faceplant](https://github.com/DaemonAlex/dps-faceplant) | City help, reports and staff tools on the lb-phone and lb-tablet. |
| [dps-chat](https://github.com/DaemonAlex/dps-chat) | A command box for voice-only servers. No chat feed. |
| [dps-filmmode](https://github.com/DaemonAlex/dps-filmmode) | One key hides every HUD layer and gives a smooth free camera for recording. |
| [dps-fuel](https://github.com/DaemonAlex/dps-fuel) | Gas station drive-offs for the ox_fuel nozzle: ripped hose, pump fire, station camera and a police call, by odds. Pairs with dps-insurance. |
| [dps-voice](https://github.com/DaemonAlex/dps-voice) | Spoken lines for NPCs, station announcements, dispatch and shops, from local voice models first. Pairs with dps-ainpcs. |
| [dps-bags](https://github.com/DaemonAlex/dps-bags) | Real bags for ox_inventory: the bag you carry shows on your character. |
| [dps-items](https://github.com/DaemonAlex/dps-items) | Item rules for ox_inventory: locked items, glovebox seats and an exploit watch. |
| [dps-furniture](https://github.com/DaemonAlex/dps-furniture) | Puts streamed furniture packs into the qs-housing furniture shop. |
| [dps-shellbrowser](https://github.com/DaemonAlex/dps-shellbrowser) | Staff tool to look at every qs-housing shell and set its door. |
| [dps-signs](https://github.com/DaemonAlex/dps-signs) | Rotates city messages across the SmartSigns road boards. |
| [dps-stationclear](https://github.com/DaemonAlex/dps-stationclear) | Hides map props that are in the way and keeps stray game peds off chosen spots. |
| [dps-citymap](https://github.com/DaemonAlex/dps-citymap) | A ready-made map of the whole city, cut into tiles for in-game screens. |
| [dps-cayo](https://github.com/DaemonAlex/dps-cayo) | Switches on the game's own Cayo Perico island, and nothing else. |
| [dps-aviation](https://github.com/DaemonAlex/dps-aviation) | Flight behaviour: aircraft idle instead of cutting out, sane taxi speed, a real start sequence. |
| [dps-airlines](https://github.com/DaemonAlex/dps-airlines) | Airlines job: passenger flights, cargo, charters, flight school and maintenance. |
| [dps-traintools](https://github.com/DaemonAlex/dps-traintools) | Rider tools for trains: board, sit, get off at a stop, ambient passengers. Pairs with dps-trains. |
| [dps-trains-stock](https://github.com/DaemonAlex/dps-trains-stock) | Train models and carriage sets for the train system. No scripts. Pairs with dps-trains. |
| [dps-traintracks](https://github.com/DaemonAlex/dps-traintracks) | Extra train track data. No scripts. Pairs with dps-trains. |
| [dps-crossings](https://github.com/DaemonAlex/dps-crossings) | Level crossings that close when a train comes. Pairs with dps-trains. |
| [dps-transit](https://github.com/DaemonAlex/dps-transit) | Passenger rail planning and scheduling (older system; dps-trains runs today). |
| [dps-maritime](https://github.com/DaemonAlex/dps-maritime) | Dock work and boat deliveries with progression. |
| [dps-maritime-maps](https://github.com/DaemonAlex/dps-maritime-maps) | Map files for the Jetsam docks, the map half of dps-maritime. |
| [dps-proracing](https://github.com/DaemonAlex/dps-proracing) | Circuit racing with lobbies, an AI practice grid and lap times. |
| [dps-carmenu](https://github.com/DaemonAlex/dps-carmenu) | Staff vehicle browser and spawner over the live Qbox vehicle list. |
| [dps-clothingbrowser](https://github.com/DaemonAlex/dps-clothingbrowser) | Staff tool to browse, identify and export clothing and uniforms. |
| [dps-lootpeds](https://github.com/DaemonAlex/dps-lootpeds) | Loot dead NPCs, with loot tables per model. |
| [dps-hookers](https://github.com/DaemonAlex/dps-hookers) | Adults-only RP (18+), adapted from MH Hookers by MaDHouSe. |
| [dps-weatherbridge](https://github.com/DaemonAlex/dps-weatherbridge) | Lets qb-weathersync and Renewed-Weathersync scripts work with night_natural_disasters. |
| [dps-fixes](https://github.com/DaemonAlex/dps-fixes) | Small server fixes kept in one resource. |
| [dps-bucketfix](https://github.com/DaemonAlex/dps-bucketfix) | Puts players back in the main world after spawning. |
| [dps-unfocus](https://github.com/DaemonAlex/dps-unfocus) | One key that frees a player stuck in a menu. |
| [dps-welcomecam](https://github.com/DaemonAlex/dps-welcomecam) | Aims the first camera a new player sees. |
| [dps-handlingdump](https://github.com/DaemonAlex/dps-handlingdump) | Developer tool: saves the stock handling of every vanilla vehicle. |
| [dps-weaponsounds](https://github.com/DaemonAlex/dps-weaponsounds) | Custom weapon sounds (planning; no code yet). |
| [dps-events](https://github.com/DaemonAlex/dps-events) | Playtime reward events (planning; no code yet). |

## Installation

1. Put the folder in your resources directory as `dps-studio`.
2. `html/library.json` (the prop library) ships with the resource. After adding a prop pack, put it in the list with `tools/build_library.py --add` (how is at the top of that file).
3. Keep the resource folder writable by the server if you use `/mapflyover` (it writes `flyover/shots/`).
4. Add to `server.cfg`, after its dependencies:
   ```
   ensure ox_lib
   ensure oxmysql
   ensure qbx_core
   ensure ox_inventory
   ensure dps_doorlock
   ensure screencapture
   ensure bob74_ipl
   ensure dps-studio
   ```
5. Give admins the permission. `group.admin` is the usual group:
   ```
   add_ace group.admin dps.entityselector allow
   add_ace group.admin command.doorlock allow
   ```
   `dps.entityselector` opens Studio and every admin action. `command.doorlock` is also needed to make or remove doors from the Doors tab.
6. Optional, for the photo booth, set the key in `server.cfg` (keep it private):
   ```
   set dps:fivemanage_image "your_key"
   ```
7. Optional, for vehicle photos: serve the resource's `photos` folder from a web address and set that address in `server.cfg`. The pictures are then at `<address>/vehicles/<model>.webp`.
   ```
   set dps:photo_base "https://your.address/img"
   ```
   The web server must be able to read the folder. If it cannot read inside your resources directory, make `photos` a link to a folder it can read, and keep that link when you update the resource.
8. Start the server. The tables are created on first start.

**SQL tables** (created automatically with `CREATE TABLE IF NOT EXISTS`):
`dps_studio_rooms`, `dps_studio_history`, `dps_studio_spots`, `dps_studio_thumbs`, `dps_studio_hidden`, `dps_studio_doors`, `dps_studio_meta`, `dps_studio_portals`, `dps_studio_carphotos`, `dps_studio_pedphotos`, `dps_studio_shellphotos`, `dps_studio_shellcheck`, `dps_studio_crowds`.

It also reads `ox_doorlock` (the ox_doorlock table must exist).

On first start the server imports `import/portals.json`, `import/spots.txt` and `import/pos_captures.txt` once (marked in `dps_studio_meta`). Delete those files' contents if you do not want that data. The import waits until a shell pack is started and `html/library.json` can be read. If not, it runs again on the next start.

## Configuration

There is no config file. These values are at the top of the files. Change them in the file.

| File | Constant | Default | What it does |
|---|---|---|---|
| `shared/logic.lua` | `Studio.MAX_PIECES` | `400` | Most pieces in one look. |
| `shared/logic.lua` | `Studio.MAX_LOOKS` | `12` | Most saved looks in one room. |
| `shared/logic.lua` | `Studio.DEPTH` | `60.0` | How far under its door a shell room sits (metres). |
| `server/main.lua` | `ACE` | `dps.entityselector` | Permission for Studio. |
| `server/flyover.lua` | `ACE` | `dps.entityselector` | Permission for `/mapflyover`. |
| `server/main.lua` | `KEEP_SNAPSHOTS` | `200` | Restorable history snapshots kept per room. |
| `server/main.lua` | `FM_URL` | Fivemanage base64 upload URL | Where booth pictures are uploaded. |
| `client/stage.lua` | `SPOT` | `vec3(-2650, -4650, 1250)` | Sky spot used for photos. |
| `client/booth.lua` | `FOV` | `40.0` | Booth camera field of view. |
| `client/booth.lua` | `BIG` | `12.0` | Pieces larger than this (metres) are not photographed and are left out of Place. |
| `client/flyover.lua` | `FOV` | `60.0` | Flyover camera field of view. |
| `client/panel.lua` | `BASE` | `vec3(-2200, -4200, 1100)` | Sky spot used for shell previews. |

Other settings:
- Convar `dps:fivemanage_image`: Fivemanage key for furniture photo uploads. Default empty.
- Convar `dps:photo_base`: the web address that serves the `photos` folder. Default empty. Without it the vehicle button says so and `getImages` returns nothing.
- Convar `dps:log`: when `1`, every Studio action is written to the server console, and a vehicle whose cut comes out empty also leaves its plain shot in `photos/debug/`.
- `client/carbooth.lua`: `PAINTS` (the 12 paints), `FOV` (22), `SPOT` (the sky spot). Do not add a paint close to the sheet's pink (255, 0, 255): it would be cleaned off.
- `flyover/targets.json`: list of map packs for `/mapflyover`. Each entry has `name`, `x`, `y`, `z`, `h` (camera height) and `n`.
- Door limits in the code: door name 1 to 40 characters, auto lock up to 3600 seconds, range 1.0 to 10.0.
- Room names: letters, numbers, `-` or `_`, up to 32. Door words 1 to 40 characters. Look names 1 to 30.

## Commands and keys

| Command or key | Who | What it does |
|---|---|---|
| `/studio` | Admins (`dps.entityselector`) | Opens or closes the Studio panel. Tabs: Rooms, Place, Shells, Inspect, Spots, Doors, Portals, Voices, History. |
| `/mapflyover` | Admins (`dps.entityselector`) | Starts the map flyover. Needs `screencapture`. |
| `/spot [words]` | Admins | Saves your position with the nearest prop, street and area. Default key **Page Up**. |
| `/pos` | Admins | Saves your position and shows a `vector4(...)` card for 12 seconds. Default key **F3**. |
| `/roommanage` | A room's owner and managers | At a room door or inside: who gets in (people, jobs and gangs from a rank up, passcode, open or locked) and, for the owner side, who else manages. Also **G** at any of the room's doors. |
| `/roomowner` | Admins | At a room: set its owner (a person, a job or gang, or nobody). |
| `/roomexit` | Admins | Add one more door to a shell room: run inside at the spot, then outside at the spot. `/roomexit remove`, `/roomexit cancel`. |
| `/roomshell` | Admins | See the room's shell in the world and move or turn it. `/roomshell reset` puts it back under the door. |
| `/roomdepth <metres>` | Admins | How far under its door the shell sits (minus = above), 20 to 1500. `/roomdepth default`. |
| `studio_roomdepth <room name> <metres>` | Server console, or admins | The same as `/roomdepth`, by room name. |
| `/roomlight <timecycle> <0-1>` | Admins | Tries an indoor light for you only. `/roomlight off` undoes it. `/roomlight info` writes the clock and weather to your game log. |
| `/crowd` | Admins | Club crowds. `/crowd new <name> [words]`, `dance`, `staff dj\|bartender\|bouncer`, `level off\|light\|packed`, `undo [staff]`, `size <m>`, `info`, `show`, `delete`. |
| `/portal [name]` | Admins | One side of a new portal where you stand; again elsewhere to finish one that is waiting. With a name it skips the name box. |
| `/portals` | Admins | The portals list: add the other side, move, rename, words, cars, lock, go to, remove. Also the door button on the panel. |
| Middle mouse (hold) | Admins | Inspects the object you aim at and saves it to the Spots tab when you let go. Rebindable in key settings (`+studio_scan`). |
| **E** at a room door | All players | Enter or leave a room (if allowed). |
| **Backspace** | Admins | Leaves previews, placing, door picking, the photo booth and the flyover. |
| **Tab** (placing) | Admins | Switches between follow mode and fine tune. |
| **M**, **L** (Place tab) | Admins | Point and click in the room, or the list of its pieces. |
| **C**, **R**, **X**, **Z**, **F** (point and click) | Admins | Copy, swap, remove, undo, fly. |
| **G**, **F** (placing) | Admins | Snap on or off, fly. |
| **Left click / Enter** (placing) | Admins | Saves the piece. |
| **Delete or X** (move or remove) | Admins | Removes the piece you look at. |
| **G** (walking a shell while making a room) | Admins | Marks the way out here. |

Page Up and F3 do nothing while you are placing or walking a shell.

## Troubleshooting

- **Something in the panel did not work.** Look in the server log for `[dps_studio] panel:`. It shows each button, each
  form and each reason. Plain steps need `setr dps:log 1`. Refusals and errors are always written.
- **"Studio needs the admin permission (dps.entityselector)."** Your player does not have the ACE. Add the `add_ace` line and reconnect.
- **"Studio is still starting, try again in a moment."** The server is still loading tables and rooms. Wait for the `ready:` line in the console.
- **`import waits: no shell pack is started, or html/library.json could not be read. It runs again next start.`** No shell pack from `shared/shells.lua` is started, or `html/library.json` could not be read. The import runs again on the next start.
- **`library: html/library.json could not be read, no furniture can be placed`.** The file is missing or broken. Furniture comes only from this file, so until it can be read no furniture can be placed.
- **"That shell is not in the housing list."** The shell is not in `shared/shells.lua`, or its pack is not started.
- **"The photo booth needs screencapture running" / "The vehicle booth needs screencapture running" / "The map flyover needs screencapture running".** Start `screencapture` before `dps-studio`.
- **"No Fivemanage key on the server".** Set the `dps:fivemanage_image` convar.
- **F8 line `[dps-studio] vehicle <model>: nothing in the cut`.** The two shots of that vehicle were the same. The line says if the vehicle was still there. The model is marked and skipped on later runs.
- **Vehicle pictures are saved but do not show.** Open `<dps:photo_base>/vehicles/<model>.webp` in a browser. If it does not load, the web server cannot read the `photos` folder.
- **"Upload failed (HTTP ...)"** or console line `photo upload for <model> failed`. Fivemanage refused the upload. Check the key.
- **"Making doors needs the door permission (command.doorlock)" / "Removing doors needs the door permission (command.doorlock)".** Add `command.doorlock` to the admin group.
- **"ox_doorlock did not save the door".** ox_doorlock is not running or did not save the new door within 3 seconds.
- **"ox_doorlock refused the change: ...".** ox_doorlock's `editDoor` raised an error.
- **Staff only or Everyone doors do not work.** The authorization hook is registered only when `ox_doorlock` is started. Restart `ox_doorlock` or Studio after starting it.
- **"That interior is not in the list" / "That interior now belongs to ...".** Interior rooms must use an interior from the list, and each interior serves one room. Check that `bob74_ipl` is started.
- **"This look is full (400 pieces)".** Remove pieces or make a new look.
- **"That change is too old to put back".** The snapshot was pruned (past 200 per room).
- **`room <name> has unreadable data and was skipped`.** The row in `dps_studio_rooms` is not valid JSON.
- **"This room did not load. Try again in a moment."** The shell model did not load in 15 seconds. You stay where you are.
- **"Get out of the vehicle first".** Room doors and teleports do not work from a vehicle. The exceptions are a drive-in interior and a portal that allows cars: there the driver takes the car through.
