# Bearicado Island

A first-person winter village defense game for Mac and Solana Seeker.

## December 2026 Seeker entry

**0.21.4** smooths the backs and sides of the villagers’ trousers. The coat leaves room for the trailing leg, and the cloth folds around the knee as the boot lifts.

**0.21.3** gives villagers a separate running stride. Each side of the coat lifts as the knee comes up, keeping the thigh full through the swing. Edda carries the supply tin by its handle on the way to the handoff.

**0.21.2** streams SOL prices to the Mac and Android games. Villagers plant their boots while walking and carrying supplies, and rest on one knee when injured.

**0.21.1** revises Mara’s sled pull. She shifts her weight onto the planted boot, rolls off her toes and takes a short balancing step if a sudden stop leaves her stretched out. The crew’s trousers now bend continuously from hip to boot.

The price of SOL changes the route home. As the river freezes, bears cut across the ice to reach Mara’s sled. A bear close enough to make her duck can stop the convoy. Push it back and the trip resumes. On later nights, bring SOLdium home to keep the river open. Your island carries on after each fourteen-night season. Wallet deeds work across Mac and Android.

The Android widget and alerts introduced in 0.18.0 use the CoinGecko SOL feed through [our server](https://bearicado.termbook.xyz/island/current). An active alert can open a defense or expedition without advancing the current story. See [Android setup and template provenance](android/README.md) and [the deployed service](server/README.md).

## Play

The title screen opens on the village. Choose **Play** on your first visit or **Continue** after a checkpoint. **About**, **Settings** and **Credits** are the other title options. Twelve villagers are counting on you to survive fourteen nights.

### Before the bell

You have a minute in the yard. Follow the gold diamond from timber to supplies. It then shows where to go next. If you turn away, the diamond becomes an arrow at the screen edge. When you get close, the action replaces the objective. You can still collect supplies first or ring the bell early.

Hold **E** at the timber bench and at the supply crates. On touchscreens, hold the hand button. The last step lines you up with the handle. Keep holding to lift the item and stow it. Release early to put it back. Both pickups carry through the night’s checkpoints. Press and hold again at the bench for the **Trading Post**, or at the crates for **Crew**. You can also use **Pause → Trading Post** while preparing. Time pauses while you assign villagers. Six villagers can work the gate, the river and supply runs. You can follow the people you assign as they carry boards, fit them and deliver crates.

On a trip outside the village from Night 3 onward, collect both supplies and follow the diamond to the site. The watch begins when you get there. Ringing the bell or letting dusk fall takes you straight there instead. On a village night, use the bell to start immediately or wait until dusk. During a village attack, one bell means the gate and two mean the river. Follow the diamond to the entrance most at risk or choose the other side yourself.

SOLdium is a fictional salt that keeps the river from freezing. A drop in SOL reduces the salt in the water, allowing the ice to spread and more bears to cross. Both platforms get SOL's price, 24-hour high and low from the same CoinGecko feed. The server subscribes to [CoinGecko SOL/USD](https://docs.coingecko.com/websocket/cgsimpleprice) once and sends new readings to open games over a secure WebSocket. The 24-hour high and low come from periodic market snapshots, updated with any new extremes between snapshots. If the stream drops, the games reconnect and check the last server reading every 30 seconds until service resumes. The top right shows SOL and the change from the 24-hour high or low. When a warning is due, a scroll opens and types out the effect on the river. The game keeps running while you read.

| Conditions at departure | Effect across each encounter |
| --- | --- |
| 3% below the high | Ice forms at the banks. One extra bear. |
| 5% below the high | Bears reach the river first in village defenses. Three extra bears. |
| 7% below the high | Both entrances come under attack from the start of a village defense. Five extra bears. |
| 3% above the low with a drop under 3% | Up to two fewer bears and extra supplies |

The highest applicable warning wins. Pack limits still apply. A worsening forecast in the yard gives you at least 30 seconds to prepare. The weather locks when you leave. Further price changes affect the next watch. If a reading is invalid or more than 15 minutes old, the game uses normal pack sizes and labels the price offline or last seen.

For example, $47 against a $50 high is a 6% drop. Expect 21 bears at the crossing instead of the usual 18. Timber from the yard reinforces the sled. If a bear breaks through, the current task shows the sled’s remaining strength. The sled must make it home. Once it does, turn back to protect the bridge.

A completed settlement supply run stores one reserve of SOLdium. It turns back up to two extra bears at the next frozen village defense. Calm nights, expeditions and journeys leave the reserve intact. Reserves do not stack.

### When the market changes

**Play** or **Continue** always leads to the campaign. A second action appears only during an active alert. A 5% drop from the 24-hour high opens **Defend the river**. At 7% you have to defend both entrances. A recovery of at least 3% from the low opens an expedition if SOL is less than 3% below the high. Look for the blue glow on your blade.

Your first expedition takes you to East Bank to collect medicine and return to the clinic. Once you hold land, the destination rotates daily among your secured routes. Depending on where you go, you might rescue a fisher, light signal fires, restart the forge or help one of the four later settlements. Your first successful expedition and your first successful defense each earn eight timber per UTC day. Replaying an event keeps its original reward recorded.

### The winter

1. **East Bank**. Cross the ice from the village dock to the timber mill. Free Mara’s sled, stay beside it on the way back and lower the ramp when she reaches the cable. Rescue Iven, the lookout, with the winch. Then hold the village with the timber you brought home. Saving the bridge delivers 12 logs. A breach leaves 6. Hold **E** at the gate or river for 1.3 seconds to spend six logs on a brace. Each adds 48 strength. You can split two braces between entrances or double up at one. Unused logs expire when the attack starts.
2. **Pine Ridge**. Light three signal fires, help Tova to her feet and escort her home. Carry timber to keep the last fire burning through Old Red’s attack.
3. **Nights 3–14**. Protect the village and return to the land you secured. A breach can injure villagers or cost your repair stock. A broken entrance starts the next village watch 20 strength down. Old Red returns on Nights 5, 10 and 14. After Night 14, select **Next season**. If every villager is lost, **Rebuild** restarts the same season.

At the last fire, watch for Old Red to plant his feet. He picks a straight line and charges. Double-tap **A** or **D** to sidestep, or move behind solid cover. A missed charge gives you just over two seconds to get back to the fire.

An unclaimed route takes priority when it becomes available. Otherwise the following nights take you back to places you know, with timber paid at dawn for a successful watch. After the first season, Nights 3 and 9 also rotate through the later districts you have claimed.

| Night | Destination | Task | Timber |
| --- | --- | --- | --- |
| 6 | Frozen Harbour | Help the injured villager reach shelter and stoke the fire | 8 |
| 8 | Mountain Pass | Raise the ore, haul it to the furnace and cast iron | 12 |
| 11 | Pine Ridge | Carry a flame between two fires in 13 seconds. Return for another flame if it dies | 10 |
| 13 | East Bank | Collect medicine and cross the bridge to the clinic to treat wounded villagers | 8 |

The game saves between sections. **Retry section** restores the checkpoint. Clearing a route opens the map. **Link wallet** and **Claim territory** are required before advancing past new land. Cancelling keeps the cleared route ready for another attempt. Use **Pause → Island map** in the yard for route details, standings or a replay of either opening journey.

| Route | Area | How to secure it | Benefit in later defenses |
| --- | --- | --- | --- |
| East Bank | 120 m² | Bring Mara and Iven home and defend the village | 12 timber at dawn if the bridge holds |
| Pine Ridge | 196 m² | Rescue the patrol and keep the last fire burning | 8 timber at dawn if the gate holds |
| Frozen Harbour | 140 m² | From Night 3, fit the beacon lens, guard it until the boat arrives, tie the line and bring the medicine ashore | 3 extra repair timber per night |
| Mountain Pass | 165 m² | From Night 5, raise the ore, protect the forge and cast iron | 25 extra gate strength per night |

The four routes total 621 m². Each of the following districts adds 72 m² and four timber per successful village dawn while its supply route holds. Opportunities start on the fourth night of the indicated season and can return on later watches. Secure the parent route first.

| Season | District | Parent | Work on site |
| --- | --- | --- | --- |
| 2 | North Woods | Pine Ridge | Release the brake, push the logs to the mill and lock the trolley. Clear bears off the track if it stalls |
| 3 | East Cove | East Bank | Haul both nets in either order. Take each catch back to the shed and guard the first basket while fetching the second |
| 4 | Salt Flats | Mountain Pass | Open both sluices before the first refreezes. Light the kiln and protect it until the SOLdium is ready |
| 5 | West Wharf | Frozen Harbour | Raise the freight, walk beside it, clear the landing and lower it at the second winch |

Each new route needs both the work and the defense. The timber pickup raises the strength of the load or machinery from 100 to 145. If a bear attacks it, the diamond warns you where to return. Losing the load costs the night and the route comes up again. Finishing the work unlocks a wallet claim only after the last bear is gone. Returning to a settlement pays for the work without changing the area you own.

The current map totals 909 m². Seasons continue after every district is claimed. Larger holdings attract larger groups and later seasons add a wave to village defenses. A breach cuts trade on that side. Hold it through a successful defense to restore deliveries from the next watch. A relief mission alone cannot repair a supply line. The new season keeps deeds, timber, improvements and road damage and replenishes the roster.

On village defense nights from Night 3 onward, the diamond can lead to an optional delivery after both pickups. Collect the parcel and ring the bell before dusk to earn its benefit. East Bank provides a spare brace. Pine Ridge heals one injured villager or provides four repair timber if everyone is well. Frozen Harbour adds twelve supplies. Mountain Pass adds thirty gate strength for the night. Skip the trip by ringing the bell early.

## Wallet deeds on Mac and Android

1. **Link wallet** from Settings or the cleared territory. Sign a message for Bearicado Island. The server verifies the signature, checks for Seeker Genesis Token cosmetics and reads finalized Devnet holdings. This step does not move funds.
2. Select **Claim territory**. Mac opens a short-lived local browser page for Phantom or Solflare. Android uses a Mobile Wallet Adapter wallet. Approve the transaction on **Solana Devnet** with the linked account. Account rent and the network fee require [Devnet test SOL](https://faucet.solana.com/).
3. **View deed** opens the finalized mint in Solana Explorer. **Continue** resumes the game. If interrupted, link the same wallet to restore and check before approving anything again. Legacy Android message receipts and old local markers cannot grant ownership.
4. On another device choose **Settings → Link wallet**. A fresh signature restores the same deeds and verified rewards. Timber, equipment purchases, night checkpoints and damage are saved on the device. The map can resume at the season of the most advanced deed.

Each deed uses the existing [Solana Token-2022 program](https://solana.com/docs/tokens/extensions/non-transferrable-tokens). Each wallet can hold one non-transferable token per parcel with fixed metadata and supply one. A friend can earn their own East Bank. The original East Bank metadata says “River outpost”. Bearicado checks mission completion on the device. There is no custom game program that proves victories on-chain. Standings total the area last verified by the server and carry no financial reward.

## Trading Post

Collect timber at the lantern-lit stall on the left. Release and hold **E** or the action button again. **Pause → Trading Post** also opens it during preparation. Buy blade appearances or a permanent gate brace with timber. On a village defense night, spend 18 timber for 20 extra strength at both entrances. This purchase lasts one watch.

Select **DeFi rewards** to use an existing finalized Solana mainnet transaction from the linked wallet. Choose the provider, paste the public transaction signature and select **Verify receipt**. Sign the verification message. The server reads the transaction and checks the signer, program, operation and balance changes. Equip the unlocked item to use the ability. Only the equipped ability applies. Trading and staking take place outside the game. Neither is required to play or claim.

| Activity | Ability |
| --- | --- |
| [Jupiter](https://jup.ag/swap) v6 swap | Ember reduces the repair hold from 0.60 to 0.36 seconds |
| [Marinade](https://marinade.finance/) liquid staking deposit with an mSOL credit | Frost halves the first hit in each encounter |

## Android

Turn on **Settings → Island alerts** and allow notifications. To add the widget, long-press the Android home screen, choose **Widgets** and find **Bearicado Island**. The widget works without alerts. A verified Seeker Genesis Token enables violet and gold gear and banners for 30 minutes. Link again to refresh.

## Controls

The wooden button at the top right pauses the game, including the countdown. Choose **Resume** to continue.

| Action | Mac | Android |
| --- | --- | --- |
| Move and sprint | Drag the left stick or use WASD or arrows. Shift to sprint | Left stick, push to its edge to sprint |
| Sidestep during an encounter | Double-tap A or D, or a left or right arrow | Flick left or right twice, returning to centre between flicks |
| Look | Right-drag or use Tab to toggle mouse look | Drag the right side |
| Face the next pickup or bell | Click the compass or press C | Tap the compass |
| Fire or strike | Click or F | Fire or Strike |
| Reload the rifle | R | Reload |
| Switch rifle or sword | X | Switch |
| Work at the gold marker or repair a post | Hold E or the right action button | Hold the action button |
| Activate Aurora after three sword hits | Q | Aurora |
| Pause or resume | Escape | Pause or Resume |

One timber repairs up to twenty points of damage. An entrance shows a meter only while it needs repairs. The short amber arc under the crosshair shows how much health a bear has after a hit. A copper flash marks a defeat. A side marker warns of an attack from outside your view and clears when the danger passes.

## Verification

```sh
godot --headless --path game --editor --import
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/entry.gd
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/movement.gd
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/contact.gd
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/journey.gd
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/journey.gd -- --winter
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/journey.gd -- --red
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/journey.gd -- --storm
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/controls.gd
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/weather.gd
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/notice.gd
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/ice_watch.gd
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/haul.gd
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/checkpoints.gd
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/pack.gd
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/pressure.gd
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/expansion.gd
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/winter_watch.gd
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/territory.gd
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/sites.gd -- --bell --storm
BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script res://tests/sites.gd -- --revisit
for suite in sites site_rules island seasons crew duties delivery settlements faces soundscape pack wildlife dispatch; do
  BEARRICADE_NO_SAVE=1 godot --headless --path game --fixed-fps 60 --script "res://tests/$suite.gd" || exit 1
done
node --test tools/wallet/claim.test.js
```

To check the trouser shape with the graphics renderer, run `godot --path game --windowed --resolution 640x360 --disable-vsync --script res://tests/trousers.gd`. It measures the rear and side outlines of both legs on all twelve villagers during push-off.

To rebuild the bundled browser wallet page, run `npm ci --prefix tools/wallet` and `npm run build --prefix tools/wallet`. The exported game includes the bundle. Run `node --test tools/wallet/parcel.test.js` with a local Solana test validator listening on port 19899 to verify all eight deeds, their quoted costs and rejection of duplicate claims. Regenerate the Android layouts after changing a parcel with `node tools/wallet/templates.js`. The browser and gameplay tests use simulated wallet responses. The validator test uses an ephemeral keypair.

`sites.gd` follows the diamond to the six territory encounters after the opening journeys. `--bell --storm` checks the faster departure and harsher weather. `--revisit` walks all eight routes with every settlement present. These tests supply wallet results in memory and leave player saves untouched.

`ice_watch.gd` checks 280 combinations of season, night and market against the actual pack sizes. It also checks interruption, sled warnings, forecast locking and reserve use. `playtest.gd` opens an isolated Mac run with a labelled 6% drop and no saved progress. Neither script is shipped in the game.

`pressure.gd` plays ten trials across the river crossing and the last fire. It varies reaction time, turn speed, timing and aim, then reports health, enemy contact, quiet stretches and the outcome. The scripted player knows where the bears are. Use these trials to compare changes and test the difficulty with people separately.

On the Android debug build, `tools/android/frames.py` records SurfaceFlinger presentation times independently of the game. `bearicadoTrace` and `bearicadoBenchmark` are optional debug intent extras. The benchmark sets up eight bears for the performance check.

## Source

- `game/` contains the Godot project, the combat loop, and the editable arena and character meshes.
- `android/` contains the Kotlin host and Mobile Wallet Adapter bridge. Follow [the Android guide](android/README.md) to build the APK.
- `server/` contains the TypeScript and MongoDB service. Follow [the server guide](server/README.md) to start training mode, configure the CoinGecko feed, or run the database integration tests.
- `shared/` contains the data definitions for callouts, raids, and defense plans.
- `art/` contains [the character concept](art/concepts/characters.png) and [asset credits](art/credits.md).

Players can start without a wallet. Continuing past cleared land requires its wallet deed. Network features use the deployed HTTPS service. CoinGecko credentials, if configured, stay on the server.
