# Janji Kampung — Version 1.0 Game Design Document

> Working edition for the IDE. See [Review and decisions](REVIEW.md) for all editorial choices. The unmodified Ludo export is archived separately.

## Document status

| Field | Decision |
| --- | --- |
| Version | 1.0 design baseline |
| Platform | Android, landscape |
| Engine | Godot 4, typed GDScript |
| Mode | Offline, single-player |
| Perspective | Third-person 3D |
| Performance target | Stable 30 FPS on mid-range Android; optional 60 FPS |
| Language | Malay UI and dialogue; English development documentation |
| Save | One local autosave slot |
| Scope | One compact connected kampung and one pekan street |

**Core premise:** Mat Salim is a young adult in his early twenties. He already lives in a fictional kampung near Pendang, Kedah, knows its neighbours and shortcuts, and is family to Mak Cik Timah. The family kenduri takes place on day 21. Mat remains in the village afterward.

**Non-negotiable rule:** Every player reaches the kenduri, including a player who declines every favour. The game never requires a daily errand.

**Visual baseline:** Stylised low-poly 3D, large flat facets, predominantly solid colours, realistic environmental proportions, dusty teal, curry-yellow and sambal-red accents. Weather, water and vegetation provide motion without photorealism.

---

## 1. First Playable Trip

### 1.1 Starting state

Day 1 begins at **07:00**, immediately after overnight rain has stopped.

- Weather: overcast.
- Ground: wet.
- Water: high.
- Mat stands on the steps of the family home.
- Mak Cik Timah stands under the porch.
- Mat has the starting inventory listed in Section 7.
- The first-day tutorial does not require a promise or a catch.
- A subtle direction marker can point to the kedai during the tutorial; it can be disabled.

#### First 15 seconds

| Time | Player experience |
| --- | --- |
| 0–5 seconds | Camera settles behind Mat. Birds and water dripping from the roof are audible. |
| 5–10 seconds | Movement pad appears at bottom left. Camera-control hint appears on the right: **“Seret untuk lihat”**. |
| 10–15 seconds | Mak Cik Timah says: **“Pagi, Mat. Licin lagi jalan tu.”** The player can move, look around, or tap **“Cakap”** near her. |

Optional conversation:

> **Mat:** “Saya pi kedai sat.”\
> **Mak Cik Timah:** “Haa, pelan-pelan. Kalau jumpa orang, kirim salam.”

No objective is added.

#### First minute

The direct walk from home to kedai takes approximately **35 game minutes**, or **35 real seconds**, excluding interaction.

At the kedai, Mat can approach Pak Din and Mak Cik Zaleha. Their conversation is audible when Mat enters the interaction radius:

> **Mak Cik Zaleha:** “Ikan untuk makan tengah hari esok tak ada lagi.”\
> **Pak Din:** “Tengoklah kalau ada rezeki kat parit.”

A small prompt appears: **“Dengar”**. Holding it for **3 real seconds** records an overheard note if the daily cap permits.

The player can instead ignore them, speak normally, or continue to the titi.

#### First five minutes

A typical interactive route, excluding extended free exploration:

| Elapsed real time | Action |
| --- | --- |
| 0:00–1:00 | Walk home → kedai; overhear or ignore the conversation. |
| 1:00–2:00 | Optionally speak to Mak Cik Zaleha; walk kedai → titi. |
| 2:00–3:30 | Meet friend Lan; optionally fish at the nearby parit. |
| 3:30–4:30 | Return home, optionally stopping at the kedai to deliver. |
| 4:30–5:00 | Speak to Mak Cik Timah or use the bed and choose **“Tidur sampai esok”**. |

Travel times are game-clock times and therefore equal the same number of real seconds at normal speed. Conversations, menus and the fishing activity pause the clock.

The player can take longer, take another route or stay out. Sleep is available at any time and advances to the next morning; it is not mandatory during the first five minutes.

### 1.2 The titi encounter

Lan is at the titi on day 1 from **07:00–12:00**, including rainy weather.

> **Lan:** “Mat! Air naik sikit hari ni. Hang nak duduk sini ka?”\
> **Choices:**
>
> - **“Duduk dengan Lan”**
> - **“Jom mancing”**
> - **“Aku jalan dulu”**

#### Friend-only route

Choosing **“Duduk dengan Lan”** starts a short optional lepak scene. The clock advances **20 game minutes** after the scene.

> **Lan:** “Dulu kita dok lompat kat sini. La ni jambatan pun dah tukar papan.”\
> **Mat:** “Hang yang jatuh dulu, bukan aku.”\
> **Lan:** “Haa, ingat lagi!”

Lan remembers that Mat spent time with him. The player receives no money and makes no promise, but Lan greets Mat warmly the next day. Mat can then go home and sleep.

### 1.3 The fish opportunity

If Mat speaks to Mak Cik Zaleha after hearing the conversation:

> **Mak Cik Zaleha:** “Kalau ada seekor ikan untuk makan esok, bolehlah. Tapi tak payah susah-susah.”\
> **Choices:**
>
> - **“Saya cuba bawa sebelum pukul sebelas esok.”**
> - **“Saya tanya saja.”**
> - **“Maaf, saya tak dapat janji.”**

The first choice creates an accepted promise due on **day 2 at 11:00**. The other choices create no obligation or penalty.

Any one fish species from Section 6 satisfies the promise. The player may deliver on day 1 or before the deadline on day 2. This fish handover earns trust and a memory, with no cash reward.

### 1.4 Tomorrow’s three outcomes

| Day 1 choice | Day 2 result |
| --- | --- |
| Mat accepts and delivers a fish | Mak Cik Zaleha says: **“Terima kasih, Mat. Cukup untuk lauk hari ni.”** Her trust increases once. |
| Mat accepts but catches nothing | The promise is still active at 07:00. She says: **“Tak apa, kalau belum dapat. Bagitahu saya sebelum pukul sebelas.”** The player can deliver, reschedule or let it become missed. |
| Mat never volunteers | No promise exists and no trust is lost. She greets him normally: **“Pagi, Mat. Hang dah makan?”** |

Sleeping without a catch does not instantly fail the promise. Its deadline is day 2 at 11:00.

---

## 2. Janji and Bisik Warung

### 2.1 Definitions

- **Overheard note:** An unconfirmed need recorded through Bisik Warung.
- **Confirmed need:** The source has explained what they need. Mat has not promised.
- **Promise:** A commitment Mat explicitly accepts.
- **Trust:** A small relationship value associated with a specific villager.
- **Memory:** A named record of a meaningful event, used for dialogue and invitations.

Only accepted promises can be missed.

### 2.2 Listening rules

- A listening interaction requires two designated NPCs to be present and talking.
- Hold **“Dengar”** for 3 real seconds within interaction range. The fish rumour is offered on day 1 only, while both speakers are together at the kedai before 11:00. It can be confirmed and accepted on day 1 wherever Zaleha is present. Unaccepted fish leads close overnight without penalty, overriding the generic three-reset expiry.
- Releasing early records nothing.
- At most **two new overheard notes** may be recorded per game day.
- Rehearing an existing note does not consume the cap or create a duplicate.
- Notes can be viewed under **“Catatan”**.
- A note expires after **three morning resets** if not confirmed. Expiry has no penalty.
- No Bisik Warung interaction is available in the surau area after **19:00**.

### 2.3 Promise transition table

| State | Trigger and player-facing dialogue | Deadline and effect |
| --- | --- | --- |
| **Overheard** | Complete **“Dengar”**. UI: **“Catatan didengar”**. | No deadline; no trust effect. |
| **Confirmed** | Speak to the source and select **“Tanya tentang…”**. NPC explains need. | No obligation. A polite refusal or leaving has no penalty. |
| **Accepted** | Select an explicit commitment such as **“Saya boleh bantu”**. UI: **“Janji diterima”**. | Deadline is shown before confirmation. Acceptance alone grants no reward. |
| **Rescheduled** | Before the deadline, speak to the source and select **“Minta masa lagi”**. | One extension per promise: deadline moves to **11:00 on the day after the original deadline**. No trust change. Source must be available. |
| **Kept** | Deliver the specified item or complete the specified action by the deadline. UI: **“Janji ditepati”**. | Trust +1, one memory and any stated payment, awarded once. |
| **Missed** | Clock reaches the deadline, including during a sleep time-skip, while the promise is incomplete. UI on waking or immediately: **“Janji terlepas”**. | Trust −1 once, subject to the floor; record a missed-promise memory. |
| **Repaired** | After missing, speak to the source and select **“Minta maaf”**. | Restore the actual point lost on that instance once (zero at the trust floor); memory changes to repaired. No original payment or kept reward. |

Trust ranges from **−2 to +3**, starts at **0**, and is clamped to that range.

A repaired promise is not converted into a kept promise. Apology is always available when the source is present; it does not require an item or money.

### 2.4 Deadline and delivery rules

- Promise deadlines are explicit in the acceptance dialogue and ledger.
- Open delivery before the clock reaches the deadline. Confirmation inside that paused transaction remains valid. Expiry wins over any fresh interaction at the deadline.
- The clock pauses during dialogue and delivery selection.
- Required items are removed only after the player confirms **“Serah”**.
- A rescheduled deadline replaces the original deadline.
- Sleeping processes deadlines crossed during the time-skip before the next morning begins.
- An NPC being absent does not pause the deadline. For the first fish promise, Mak Cik Zaleha is available at the kedai until 11:00 on day 2 in both normal and rainy schedules.

### 2.5 Ledger UI

Tabs:

- **“Janji”** — accepted and rescheduled commitments.
- **“Catatan”** — overheard and confirmed needs.
- **“Selesai”** — kept, missed and repaired records.

Each accepted entry shows:

- NPC name.
- Required action or item.
- Due day and time.
- Reschedule availability.
- Current status.

The ledger does not auto-track a route unless the player taps **“Tunjuk arah”**.

### 2.6 Save fields and reward safety

Each promise instance saves:

- Stable instance ID and template ID.
- Source NPC ID.
- State.
- Creation day.
- Deadline day and minute.
- Reschedule-used flag.
- Required item or action ID and quantity.
- Reward-applied flag.
- Trust-effect-applied flag.
- Repair-applied flag and actual missed trust loss (0 or 1).
- Memory-event ID.

When a promise is kept, item removal, state change and reward flags are committed together before autosave. Loading a kept promise cannot award it again.

### 2.7 Worked example

1. Day 1: Mat records `R_FISH_MEAL_D1`.
2. He confirms the need with Mak Cik Zaleha.
3. He accepts `P_FISH_MEAL_D1`, due day 2 at 11:00.
4. He catches nothing and sleeps.
5. At day 2, 07:00, the promise remains accepted.
6. At 09:00 he speaks to her and selects **“Minta masa lagi”**.
7. The new deadline is day 3 at 11:00.
8. He delivers one fish before then. Trust increases once; the promise cannot pay or increase trust again.

---

## 3. People

### 3.1 Cast

Schedules use the nearest named landmark. NPC movement between schedule blocks may be represented by a short walk; they are interactable while walking. Rainy schedules apply during rain or heavy rain at the start of a block.

| NPC | Role and relationships | Normal schedule | Rainy schedule | Remembers and invitations |
| --- | --- | --- | --- | --- |
| **Mak Cik Timah** | Mat’s family; friends with Zaleha. | 07:00–12:00 home; 12:00–17:00 warung; 17:00–22:00 home. | Home all day. | Remembers kenduri contribution and shared meals. Invites Mat to eat at home from 18:00. |
| **Lan** | Mat’s childhood friend; helps Rahim at times. | 07:00–12:00 titi; 12:00–17:00 bengkel; 17:00–22:00 takraw court. | 07:00–12:00 titi shelter; 12:00–22:00 bengkel. | Remembers lepak and takraw. Invites Mat to sit at the titi or play takraw when present. |
| **Pak Din** | Kedai owner; knows everyone; Zaleha’s neighbour. | 07:00–17:00 kedai; 17:00–22:00 warung. | 07:00–17:00 kedai; 17:00–22:00 home-side warung shelter. | Remembers deliveries and purchases. May invite Mat to lepak after 17:00. |
| **Mak Cik Zaleha** | Timah’s friend; buys supplies from Pak Din. | 07:00–11:00 kedai; 11:00–17:00 home near surau; 17:00–22:00 warung. | 07:00–11:00 kedai; 11:00–22:00 home near surau. | Remembers fish promise outcomes. May invite Mat for a shared meal if trust ≥1. |
| **Abang Rahim** | Bengkel mechanic; Lan’s older cousin. | 07:00–17:00 bengkel; 17:00–22:00 warung. | 07:00–22:00 bengkel. | Remembers kapcai purchases and repairs. Offers upgrades whenever present at bengkel. |
| **Kak Suri** | Paddy worker and jentuai operator; neighbour of Timah. | 07:00–12:00 bendang; 12:00–17:00 fruit grove; 17:00–22:00 home near bendang. | 07:00–17:00 home near bendang; 17:00–22:00 home near bendang. | Remembers harvest participation. Invites Mat to help during a harvest-ready, non-rainy work block. |

At 22:00 all NPCs are unavailable until 07:00. Mat can still move or sleep.

### 3.2 Three branching conversations

#### Conversation A: A promise

> **Zaleha:** “Kalau ada seekor ikan untuk makan esok, bolehlah.”\
> **“Saya boleh bantu.”** → Opens deadline confirmation; accepting creates a promise.\
> **“Saya tanya saja.”** → Need remains confirmed; no penalty.\
> **“Maaf, saya tak dapat janji.”** → Conversation ends; no penalty.

#### Conversation B: Friendship

> **Lan:** “Hang nak duduk sat ka?”\
> **“Boleh.”** → Lepak scene; record `M_LAN_LEPAK`.\
> **“Lain kali, na.”** → No penalty.

#### Conversation C: Repair

> **Zaleha:** “Semalam saya tunggu juga, Mat.”\
> **“Maaf. Saya patut bagitahu.”** → Repair missed promise once.\
> **“Saya kena pi dulu.”** → Promise remains missed; repair remains available later.

---

## 4. Map and Travel

### 4.1 Layout

The playable map is approximately **600 m east–west by 450 m north–south**. Distances are approximate route lengths, not straight-line measurements.

| North to south | West | Centre | East |
|---|---|---|---|
| Groves | Rubber | Fruit | Sawit |
| Main lane | Home and Timah | Kedai and warung | Bengkel |
| Water's edge | Surau and Zaleha | Titi and parit | Takraw and padang |
| Field paths | Bendang and Suri | Tali air | Anak sungai |
| River road | | | Sungai bridge |
| Southern end | | | Pekan and pasar malam |

Arrange neighbouring landmarks along lanes and paths. This is a schematic layout. Use the route table to tune actual distances.

The kedai and warung share a small village-centre cluster. The surau and Zaleha’s home share a lane. The takraw court sits beside the padang.

### 4.2 Route table

Times assume normal conditions and no stops. One game minute equals one real second.

| Route | Approx. distance | Walk | Bicycle | Kapcai | Notes |
| --- | ---: | ---: | ---: | ---: | --- |
| Home → kedai | 140 m | 35 min | 20 min | 12 min | Main lane. |
| Kedai → titi | 100 m | 25 min | 14 min | 9 min | Parking beside titi. |
| Titi → home | 160 m | 40 min | 23 min | 14 min | Via surau lane. |
| Kedai → bengkel | 100 m | 25 min | 14 min | 9 min | Road. |
| Titi → bendang | 120 m | 30 min | 18 min | 12 min | Kapcai uses road edge. |
| Home → rubber grove | 120 m | 30 min | 18 min | 11 min | Grove entrance parking. |
| Rubber → fruit grove | 100 m | 25 min | 15 min | 10 min | Shared dirt track. |
| Fruit grove → sawit | 120 m | 30 min | 18 min | 11 min | Shared dirt track. |
| Titi → sungai bridge | 180 m | 45 min | 26 min | 16 min | Passes anak sungai. |
| Sungai bridge → pekan | 160 m | 40 min | 23 min | 14 min | Road. |
| Kedai → takraw court | 120 m | 30 min | 18 min | 11 min | Passes titi. |

These are tuning targets. Physical movement speed and route geometry must be adjusted until measured in-game times are close to the table.

### 4.3 Shortcuts

- **Home → titi via surau footpath:** 120 m, 30 minutes walking. Walking and bicycle only; bicycle must be pushed across the narrow section.
- **Titi → bendang via batas:** 80 m, 20 minutes walking. Walking only; closed when water is high.
- **Rubber → fruit grove:** The shared dirt track above; available to all modes, slower when wet.

Mat already knows these paths. They appear on the map from the start.

### 4.4 Waterway definitions

| Waterway | Representation | Gameplay |
| --- | --- | --- |
| **Parit** | Small roadside drainage channel beside titi. | Accessible starter fishing spot. |
| **Tali air** | Managed irrigation channel beside bendang. | Fishing and paddy-water landmark. |
| **Anak sungai** | Narrow natural stream flowing toward the sungai. | Fishing; crossed by a small bridge. |
| **Sungai** | Main river near the pekan route. | Fishing and larger bridge landmark. |

High water closes the batas shortcut and changes fishing availability; it does not physically simulate flowing water.

### 4.5 Vehicles and recovery

- Mat starts with a bicycle and kapcai parked at home.
- Tap **“Naik”** near a vehicle and **“Turun”** when stopped.
- Vehicles can be parked at marked roadside or activity-area parking spots.
- Loads remain with their assigned vehicle until unloaded or retrieved.
- If stuck, pause menu → **“Bantu saya”** → **“Kembali ke jalan”** moves Mat and the current vehicle to the nearest safe parking point. Time advances 10 game minutes; no money or items are lost.
- **“Panggil basikal”** or **“Panggil kapcai”** at home returns that vehicle and its load to home parking after 30 game minutes. No charge.

---

## 5. Clock and Environment

### 5.1 Clock

- Normal active day: **07:00–23:00**, equal to **16 real minutes** if the clock runs continuously.
- Scale: **1 game minute = 1 real second**.
- The clock continues while walking, riding and idle.
- The clock pauses during dialogue, inventory, map, ledger, shops, pause menu and hands-on activity screens.
- At 23:00 Mat automatically sleeps and wakes at 07:00 the next day. Apply the day-21 kenduri guard below before any sleep or time jump.
- At home, **“Tidur sampai esok”** is available at any time. It skips to 07:00 the next day, processing deadlines and environment transitions.
- Day number increments on waking, not at midnight.
- On day 21, if Mat has not attended the kenduri, any advance that crosses 18:00 stops at the event. This includes early sleep, activity costs and automatic sleep. Offer the optional setup contribution before the welcome. Record attendance once, save it with the event outcome and resume any pending sleep afterward. If interrupted, restore the pending event or completed attendance as saved. Never let day 22 start before attendance. Keep day 21’s pasar malam available after the welcome if Mat stays awake.

### 5.2 Weather

A pre-authored 21-day sequence ensures testability; after day 21, a fixed repeating seven-day sequence is used.

| Day | Weather |
| --- | --- |
| 1 | Overcast after overnight rain |
| 2–3 | Sunny |
| 4 | Rain |
| 5–6 | Sunny |
| 7 | Overcast |
| 8 | Rain |
| 9–10 | Sunny |
| 11 | Heavy rain |
| 12–13 | Sunny |
| 14 | Overcast |
| 15 | Rain |
| 16–17 | Sunny |
| 18 | Overcast |
| 19 | Rain |
| 20–21 | Sunny |

From day 22, repeat: sunny, sunny, overcast, rain, sunny, heavy rain, overcast.

Daily weather lasts 07:00–23:00. Overnight weather is represented by the next morning’s state rules.

### 5.3 Wetness and water

| State | Transition | Cues | Consequences |
| --- | --- | --- | --- |
| **Wet ground** | Starts wet on day 1. Rain or heavy rain makes ground wet immediately. | Darker ground, puddles, wet-road highlights. | Dirt-track travel takes 25% longer; rubber tapping unavailable. |
| **Dry ground** | Two consecutive non-rainy mornings after the most recent rainy day. | Puddles disappear, lighter ground. | Rubber tapping available. |
| **High water** | Starts high on day 1; heavy rain makes water high immediately. | Raised water mesh and stronger water ambience. | Batas shortcut closed; fishing availability changes. |
| **Normal water** | On the second consecutive non-rainy morning after high water. | Lower water mesh. | Batas shortcut opens. |
| **Rain day without high water** | Ordinary rain wets ground but does not raise normal water to high. | Rain and wet surfaces. | No rubber tapping; rain-dependent fish available. |

After day 1’s initial wet/high state, day 2 is the first non-rainy morning and day 3 is the second; both ground and water return to dry/normal on day 3.

### 5.4 Paddy

Three adjacent fields use staggered, compressed **12-day cycles**:

| Stage | Duration | Appearance |
| --- | ---: | --- |
| Young | 4 days | Short bright green plants. |
| Growing | 4 days | Taller green plants. |
| Ready | 4 days | Golden plants; harvest interaction available. |

Initial stages on day 1:

- Field A: ready, day 1 of its stage.
- Field B: growing, day 1 of its stage.
- Field C: young, day 1 of its stage.

After a field’s ready stage ends, it returns to young whether or not Mat helped. This is a compressed gameplay cycle, not a claim about real paddy growing times. Rain prevents the player’s harvest interaction for that day; it does not stop the stage clock.

### 5.5 Example days

#### Sunny day 3

- 07:00: Ground dry; water normal.
- 07:00–07:30: Walk home → rubber grove.
- 07:30–08:00: Tap three trees, ten game minutes per tree.
- 08:00–11:10: Explore or socialise. Latex becomes available at 10:40, 10:50 and 11:00 respectively.
- 11:10 onward: Collect latex, then transport it.

#### Rainy day 4

- 07:00: Ground wet; normal water remains normal because this is ordinary rain.
- 07:00–07:35: Walk home → kedai.
- 07:35–08:00: Walk kedai → titi.
- Fish at the parit or sit with Lan under shelter.
- Rubber tapping and paddy harvesting are unavailable; other social and travel options remain usable.

---

## 6. Hands-on Activities

### 6.1 Shared rules

- Activity controls appear only during the activity.
- The clock pauses while the player is manipulating an activity; on completion or cancellation, the listed game-time cost is applied.
- **“Batal”** is always visible.
- Rewards go into Mat’s bag unless the interaction explicitly transfers them to a vehicle.
- If capacity is insufficient, the game shows **“Ruang penuh”** before granting the item. The player can leave it at the source and return; no reward is lost or duplicated.
- Each activity has clear visual and audio feedback; no gesture requires device tilt.

### 6.2 Fishing

#### Fish

| Fish | Availability | Sale value |
| --- | --- | ---: |
| Ikan puyu | Parit or tali air; any weather. | RM3 |
| Ikan sepat | Parit or tali air; normal water. | RM2 |
| Ikan haruan | Parit or anak sungai; high water or rain. | RM5 |
| Ikan lampam | Anak sungai or sungai; normal water. | RM4 |

All four count for the first fish promise.

#### Interaction

1. Equip the starting rod and approach a fishing marker.
2. Tap **“Mancing”**.
3. Drag from the rod toward a marked water zone and release to cast.
4. Wait 4–8 real seconds. A bite starts the tension phase. A no-bite outcome ends the cast and costs 10 game minutes.
5. Hold **“Tarik”** while a tension bar is green; release when it turns red.
6. Maintain control for 5 seconds total to land the fish.

A successful attempt advances **30 game minutes**. Cancelling before a bite advances 10 minutes; cancelling or failing after a bite advances 20 minutes. Failure consumes no bait and yields no fish.

Each attempt uses a seeded selection from currently available fish; there is a **25% chance of no bite** after the wait. The player can repeat indefinitely, subject to time and capacity. If the eligible list is empty, explain the water conditions and block the cast before charging time. A high-water sungai has no eligible species in this edition.

Feedback: float movement, water ripple, tension colour plus icon, and a short sound. Accessible mode can slow tension changes.

### 6.3 Menoreh getah

- Available only when ground is dry.
- Three marked trees can be tapped per day.
- Tap **“Menoreh”**, then drag along a visible curved guide within 6 real seconds.
- Two successful strokes complete a tree. Each tree advances **10 game minutes**.
- An inaccurate stroke can be retried; cancelling advances 5 minutes and does not start that tree.
- Latex becomes collectible **180 game minutes** after tapping.
- Return and tap **“Kutip lateks”**: each tree yields one latex container, worth **RM4**.
- Uncollected latex remains until collected; a tree cannot be tapped again while its container remains.
- Sell latex at the kedai. Containers occupy one slot each.

Feedback: a pale cut line and latex drip. The activity does not require realistic tapping expertise.

### 6.4 Buah lerai and sawit

- At the sawit grove, tap **“Kutip buah lerai”**.
- Tap or drag across three visible fruit clusters within 10 real seconds.
- Completion advances 30 game minutes and produces one **sawit sack**, worth **RM6**.
- A sack occupies **two slots** and cannot fit in Mat’s bag; transfer it directly to a parked bicycle or kapcai.
- If neither parked vehicle can take a whole sack (two free slots in one bicycle rack or two free kapcai slots), the full sack stays at the grove pickup point.
- Sell at the kedai by selecting **“Jual hasil”**.
- Maximum two sacks generated per day. Uncollected sacks persist and count toward a maximum of two waiting sacks.
- Cancelling before completion advances 10 minutes and produces nothing.

Feedback: visible clusters disappear into a sack; the sack appears on the vehicle when loaded.

### 6.5 Tuai padi with Kak Suri

Available when a field is ready, weather is not rainy, and Kak Suri is at the bendang.

Mat does not operate the jentuai. His real role is to **gather filled grain sacks from a safe collection point and stack them at the field edge** while Suri operates the machine in a separate, inaccessible lane.

1. Speak to Suri and select **“Tolong tuai”**.
2. The jentuai moves along a fixed harvest lane as background animation.
3. Tap **“Angkat”** at the safe collection point.
4. Walk to the marked stack and tap **“Letak”**.
5. Repeat for three sacks.

Completion advances **60 game minutes** and pays **RM8** once per ready field per day. A visible barrier prevents entering the machine lane.

Cancelling before completion gives no payment and costs no game time. Discard partial stacks so the player can restart. Carrying a sack slows walking within the activity. Suri thanks Mat and remembers participation on completion.

### 6.6 Smaller activities

| Activity | Interaction and limits | Result |
| --- | --- | --- |
| **Fruit gathering** | Tap **“Kutip”** at a ripe tree; three taps, 15 game minutes. Two fruit per day across the grove. | Each completion gives one fruit, which occupies one slot and sells for RM2. |
| **Takraw** | With Lan at the court in normal weather, tap **“Main takraw”**. Tap a moving marker three times; 30 game minutes. | Friendship memory; no money. Failure still completes the friendly game. |
| **Lepak** | Choose **“Duduk”** with an available NPC; short dialogue, 20 game minutes. | Social memory; no money. |
| **Pasar malam** | Pekan street, days divisible by 3, 18:00–22:00. One food stall and one small goods stall. | Buy food or browse; attendance optional. |

---

## 7. Money and Progression

### 7.1 Starting inventory

| Item | Starting amount |
| --- | ---: |
| Cash | RM20 |
| Fishing rod | 1, permanent tool |
| Empty bag | 4 item slots |
| Bicycle | 1, parked at home |
| Kapcai | 1, parked at home |
| Fuel | Not simulated in version 1.0 |

Tools do not occupy cargo slots. Fish, fruit and latex containers each occupy one slot. Sawit sacks occupy two vehicle slots and cannot be carried in the bag.

### 7.2 Capacity and prices

| Item or service | Price / value |
| --- | ---: |
| Cooked meal at warung or pasar malam | RM3 |
| Fruit sale | RM2 each |
| Fish sale | RM2–RM5, by species |
| Latex sale | RM4 per container |
| Sawit sack sale | RM6 per sack |
| Paddy work payout | RM8 per completed session |
| Bag upgrade: 4 → 6 slots | RM12 |
| Bicycle pannier upgrade: 4 → 6 slots | RM15 |
| Kapcai rack upgrade: 6 → 8 slots | RM20 |
| Kapcai handling tune | RM15 |

- Bicycle starts with **4 cargo slots**.
- Kapcai starts with **6 cargo slots**.
- Vehicle upgrades are purchased from Rahim at the bengkel.
- Bag upgrade is purchased from Pak Din at the kedai. He also buys fish, fruit, latex and sawit there from 07:00 to before 17:00. Label this shared buyer as a simplified game economy.
- Handling tune improves wet-road steering response; it does not increase top speed.
- Meals are optional social purchases. Mat does not need food to survive.

### 7.3 Example budgets

#### Fishing day

- Start RM20.
- Sell one puyu for RM3 and one sepat for RM2.
- Buy a meal for RM3.
- End: **RM22**.

#### Sawit day

- Start RM20.
- Collect and sell two sacks for RM12.
- Buy bicycle pannier upgrade for RM15.
- End: **RM17**.

### 7.4 Recovery at RM0

There is no debt, fuel cost or mandatory food cost. Mat retains his rod and vehicles. He can fish, gather fruit, collect sawit or help with paddy when available. No essential activity requires an upfront payment.

### 7.5 Weeks and kenduri

| Period | Progression |
| --- | --- |
| **Days 1–7** | Learn activity controls and meet the cast. All essential locations and activities are available when conditions permit. |
| **Days 8–14** | Continue chosen activities, build relationships and purchase optional upgrades. |
| **Days 15–20** | Timah mentions preparations. Mat may choose a kenduri contribution, but is never required to do so. |
| **Day 21** | Family kenduri at the pekan street, available from 12:00. If Mat does not attend voluntarily, a short transition at 18:00 brings him there. |
| **Day 22 onward** | Open-ended play; routines, weather cycle, activities, relationships and purchases continue. |

#### Optional contributions

From day 15 through day 20, speak to Timah at home:

1. **“Saya bawa dua ekor ikan.”** Deliver any two fish before day 21.
2. **“Saya tolong susun tempat.”** Complete a short placement interaction at the pekan on day 21.

These are optional kenduri contributions, not Janji with trust penalties. Completing either changes a line at the event. If neither is completed, Timah welcomes Mat normally.

#### Persistence after day 21

Cash, inventory, upgrades, NPC trust, memories, promise history, vehicle locations and environmental state persist. The kenduri does not reset the world.

---

## 8. Android Experience

### 8.1 Controls and camera

- Landscape only.
- Left thumb: virtual movement stick.
- Right thumb: drag to rotate camera.
- Movement and camera dragging work simultaneously using separate touch regions and touch IDs.
- Camera follows behind Mat with adjustable sensitivity and distance.
- Camera collision moves it closer when obstructed.
- Context actions appear on the lower-right side, above the camera touch region: **“Cakap”**, **“Naik”**, **“Mancing”**, **“Kutip”**, as appropriate.
- Tap an action button without cancelling an active movement touch.
- Vehicle steering uses the left stick; right-side camera control remains available.

### 8.2 Accessibility

- Adjustable camera sensitivity.
- Optional camera-follow assistance.
- Left/right control-region swap.
- Optional larger buttons.
- Reduced camera motion.
- Slower fishing tension.
- Colour-independent tension icons.
- Subtitles always available; adjustable text size.
- Tutorial hints and direction marker can be disabled.

### 8.3 Background and resume

- On app background, pause the game immediately and request an autosave.
- On resume, show the pause menu; no game time passes while backgrounded.
- If interruption occurs during an activity, restore Mat at the activity start point with no partial reward or time cost. Completed activity transactions remain completed.
- If the operating system terminates the app before the background save finishes, loading returns to the most recent completed autosave.

### 8.4 Local saves

One local slot, written atomically where supported: write a temporary file, then replace the previous save after successful completion.

Autosave:

- On waking.
- After promise acceptance, rescheduling, completion, miss or repair.
- After purchases and sales.
- After completed activities and kenduri contribution changes.
- On app background.

Pause menu also offers **“Simpan”** and **“Keluar”**.

### 8.5 Asset priorities

#### Priority 1: First playable trip

- Mat, Timah, Lan, Din and Zaleha.
- Home, kedai, titi, parit and basic road pieces.
- Fishing rod, fish, bag and a collection point with a visible pickup.
- Shared animations: idle, walk, talk, sit, cast and reel.
- Ambient sounds: birds, dripping water, parit water and light village ambience.

#### Priority 2: Version 1.0 world and activities

- Rahim and Suri; remaining buildings, vehicles, fields, groves and waterways.
- Reusable cargo: latex container, fruit, sawit sack and padi sack.
- Animations: bicycle and kapcai riding, loading, tapping rubber, gathering, carrying, stacking and takraw.
- Jentuai: one low-poly vehicle with a looping movement animation; no driving system.
- Ambient sounds: rain, insects, warung voices, motorcycle, harvesting and evening ambience.

#### Priority 3: Polish

- Alternate clothing colours, extra foliage, laundry, utensils, weather effects and kenduri decorations.
- Additional dialogue gestures and activity feedback sounds.

### 8.6 Performance approach

Target **30 FPS** on mid-range Android. Establish actual device measurements during testing rather than assuming a specific device specification.

- Use a compact connected map, shared materials and reused environment pieces.
- Keep lighting simple; use baked lighting where appropriate and a limited number of real-time lights.
- Pool frequently reused effects and activity objects.
- Offer reduced shadows and effects in settings.
- Profile the busiest scenes: rainy village centre, harvest and kenduri.

---

## 9. Development Sequence

### 9.1 Milestone A — First playable trip

**Dependencies:** Prepare touch controls, basic world scene and local save format. Validate Android export early. Desktop development and headless tests can continue if the Android toolchain needs setup.

Build only:

1. Home, kedai, titi and parit route.
2. Mat, Timah, Lan, Din and Zaleha with the day 1 and day 2 schedules needed for the trip.
3. Movement, camera, interaction, clock and sleep.
4. Fish rumour, confirmation, acceptance, delivery, deadline and repair.
5. One fishing spot with the four fish data entries; only species valid for the current conditions can appear.
6. Lan’s lepak scene.
7. Autosave and resume.

**Playable acceptance test:** On an Android device, start a new game and complete each of the three Section 1 outcomes. Also complete the friend-only route. Sleep and reload after each route; day 2 dialogue and promise state must agree with the player’s actions.

### 9.2 Milestone B — Version 1.0 world and activities

**Dependencies:** Milestone A, generalised schedules, item transactions and stable IDs.

Build in this order:

1. Remaining map, shortcuts, parking and recovery.
2. Rain, wetness, water and staggered paddy fields.
3. Vehicles, cargo loading and balance.
4. Rubber, sawit and paddy activities.
5. Remaining villagers, relationships, conversations and invitations.
6. Shops, upgrades, fruit, takraw, lepak and pasar malam.
7. Day 21 kenduri and day 22 free play.
8. Accessibility, settings, optimisation and full regression tests.

**Playable acceptance test:** Starting from a new save, play through day 22 without accepting any promise. Attend the kenduri, continue playing, earn money at RM0 and save/reload. On a separate save, complete each major activity and buy each upgrade.

### 9.3 Milestone C — Future expansions, not required for 1.0

Potential additions:

- More NPCs and promise templates.
- Additional kenduri events and dialogue.
- More fish, crops and seasonal changes.
- Deeper vehicle maintenance and expanded pekan.

**Dependencies:** Shipped and tested 1.0 save migration, performance headroom and production capacity.

**Playable acceptance test for each expansion:** Load a copy of a 1.0 save, encounter the new content, save again and reload without losing existing progress. Future additions must not block access to the kenduri or free play.

### 9.4 Stable IDs

Use immutable, human-readable IDs in data and saves. Display names may change without changing IDs.

| Category | Examples |
| --- | --- |
| NPC | `NPC_MAT`, `NPC_TIMAH`, `NPC_LAN`, `NPC_DIN`, `NPC_ZALEHA`, `NPC_RAHIM`, `NPC_SURI` |
| Locations | `LOC_HOME`, `LOC_KEDAI`, `LOC_TITI`, `LOC_PARIT`, `LOC_BENDANG`, `LOC_PEKAN` |
| Items | `ITEM_PUYU`, `ITEM_SEPAT`, `ITEM_HARUAN`, `ITEM_LAMPAM`, `ITEM_LATEX`, `ITEM_SAWIT_SACK` |
| Promise template | `P_FISH_MEAL_D1` |
| Rumour template | `R_FISH_MEAL_D1` |
| Memory | `M_LAN_LEPAK`, `M_ZALEHA_FISH_KEPT`, `M_ZALEHA_FISH_MISSED` |
| Upgrades | `UPG_BAG_6`, `UPG_BICYCLE_6`, `UPG_KAPCAI_8`, `UPG_KAPCAI_HANDLING` |

For repeatable promises, create an instance ID from the template ID and a monotonically increasing save-local sequence number. Do not reuse an instance ID after completion.

### 9.5 Minimal saved data

Save a schema version and:

- Day, game minute and current weather-cycle position.
- Mat’s safe position, facing and current transport mode.
- Cash, bag contents, vehicle cargo and upgrade flags.
- Vehicle parking locations.
- NPC trust values and relevant memory IDs.
- Rumour records, daily overheard count and promise records from Section 2.
- Daily activity counters and pending world pickups.
- Rubber tree tap times and uncollected latex.
- Paddy field cycle positions and daily harvest-completion flags.
- Kenduri contribution and attendance flags.
- Random seed and state for repeatable activity outcomes.
- Settings and the next promise-instance sequence number.

NPC positions need not be saved individually: reconstruct them from day, time, weather and schedule. On load, place NPCs at the appropriate schedule landmark.

### 9.6 Initial tuning values

These are the 1.0 implementation baseline; change them only with corresponding document and test updates.

| Parameter | Initial value |
| --- | ---: |
| Game-clock rate | 1 game minute per real second |
| Day | 07:00–23:00 |
| Bisik hold | 3 real seconds |
| New overheard notes | 2 per day |
| Trust range | −2 to +3 |
| Promise reschedules | 1 |
| Mat’s starting bag | 4 slots |
| Bicycle starting cargo | 4 slots |
| Kapcai starting cargo | 6 slots |
| Wet dirt-track travel multiplier | 1.25 |
| Fishing no-bite probability | 25% |
| Rubber collection delay | 180 game minutes |
| Sawit daily generation limit | 2 sacks |
| Target frame rate | 30 FPS |

---

## 10. Consistency and Tests

### 10.1 Corrections and implementation clarifications

These decisions resolve conflicts in earlier sections and are authoritative for version 1.0.

#### Travel and the first trip

- The first-trip route uses home → kedai **35**, kedai → titi **25**, and titi → home **40** game minutes. That is **100 real seconds of moving time**, before dialogue and activities.
- The five-minute outline is a plausible guided route, not a timer or guaranteed completion time. Fishing includes its real-time interaction; sleep is available immediately upon returning home.

#### Day 1 fish promise

- On day 1, Zaleha is at the kedai **07:00–11:00**. She can receive the fish there during that block.
- After 11:00, use her scheduled location. On day 2 she is at the kedai until 11:00 in both weather schedules.
- The promise is due day 2 at 11:00. A handover opened before 11:00 freezes the clock until confirmation or cancellation. At 11:00 process expiry before allowing a new handover.
- If Mat sleeps before 11:00 on day 2, the time-skip crosses the deadline and marks the promise missed unless he already delivered or rescheduled.

#### Wetness, water and the sunny example

- Day 1’s overnight rain is treated as the most recent rainy period for recovery. Day 2 is the **first** consecutive non-rainy morning; day 3 is the **second**. Thus day 3 starts dry with normal water.
- Tapping three trees in the sunny example costs **30 game minutes**. If begun at 07:30, the third tree is tapped at **08:00**.
- Each tree’s 180-minute delay begins when that tree is completed. A tree completed at 07:40 can be collected at 10:40; the third, completed at 08:00, at 11:00. Collecting all three at 11:10 remains valid.

#### Vehicle cargo and balance

Cargo is explicitly transferred between Mat’s bag, a parked vehicle and a pickup point using **“Pindah muatan”**. Latex, fish and fruit use one slot each; a sawit sack uses two vehicle slots. A vehicle can carry only its own cargo; Mat’s bag capacity is separate.

For bicycle loading:

- Choose **“Bakul depan”** or **“Rak belakang”** when transferring cargo. Each holds half the bicycle’s current total capacity; after the pannier upgrade, each holds three slots.
- A two-slot sawit sack must fit entirely in one location.
- The difference between front and rear occupied slots is the **imbalance**. At imbalance 0–1, steering is normal; at 2, steering response is reduced. At 3, steering response and speed are reduced and a warning appears. With two 3-slot racks, 3 is the largest possible difference.
- Wet fish and latex add a small visible sway but do not change slot count.
- On wet dirt tracks, a sharp turn with imbalance 3 can spill **one** randomly selected cargo item. A spilled item becomes a world pickup and can be recovered; it is not destroyed. Limit spills to one per 30 game minutes.
- The player uses the movement stick, not physical device tilt. The kapcai uses the same cargo-slot rules but has no balance-spill mechanic in 1.0.

#### Schedules and invitations

- Lan’s day 1 titi presence and rainy shelter exception take priority over generic schedule transitions.
- Takraw is available only when Lan is at the court and weather is not rainy; no separate trust threshold applies.
- Social memories can alter greetings and invitations. They do not block essential work, the kenduri or free play.
- In the first release, the fish rumour is the required fully implemented Bisik template. Additional templates may use the same rules but are not required to reach the kenduri.

#### Prices and rewards

- Sale values are fixed as listed in Sections 6 and 7. The first fish promise has **no cash payment**: it grants the one-time trust and memory effects.
- Harvest work pays RM8 once per ready field per day. Repeat activity attempts after payment are unavailable for that field until the next day.
- The RM0 recovery route does not rely on buying bait, fuel or food.

#### Timing, interruptions and test coverage

- Count activity time once on settlement. Manual cancellation uses its stated cost, or zero when unspecified. Backgrounding is an interruption, never a manual cancellation. Roll back only unsettled actions. A sap container becomes ready after 180 elapsed simulated minutes including time skipped by sleep.
- Traverse time chronologically. Apply crossed deadlines, one-time events and wake resets even if a single action skips hours. Use integer day and minute values. Preserve the remaining fraction of a normal clock tick while paused.
- Keep ledger state, trust, inventory, memories, unique pickups and the applied reward flag in the same save transaction. Save after note and confirmation changes too. Test the two-note cap with three distinct test-only rumour IDs. Only the fish rumour is required in the shipped version.
- Display both riding and wetness feedback clearly. Under the current settings, only the upgraded bicycle reaches imbalance 3. An example spill test uses three fruit in front and an empty rear rack.

### 10.2 Given/When/Then tests

#### First trip: fish delivered

**Given** a new day 1 save and Mat has accepted Zaleha’s fish promise,\
**When** Mat delivers one valid fish before the day 2 deadline,\
**Then** the fish is removed, the promise becomes kept, Zaleha’s trust increases by one once, and her next relevant greeting thanks Mat.

#### First trip: promise accepted, no catch

**Given** Mat accepted the fish promise and has not delivered a fish,\
**When** he sleeps on day 1,\
**Then** the promise remains active at 07:00 on day 2, with an 11:00 deadline and an available reschedule if unused.

#### First trip: no volunteering

**Given** a new game,\
**When** Mat ignores the rumour or politely declines and sleeps,\
**Then** no fish promise exists, Zaleha’s trust remains unchanged, and her day 2 greeting is neutral.

#### Two-note cap

**Given** Mat has recorded two new overheard notes today,\
**When** he completes another listening interaction for a different rumour,\
**Then** no third note is added and the UI says **“Cukup catatan untuk hari ini”**. Rehearing an existing note creates no duplicate.

#### App interruption

**Given** an autosave has completed and Mat begins fishing,\
**When** the app is backgrounded and later resumed,\
**Then** the game is paused and no background time has passed. If the app was terminated, loading restores the last completed save without granting a partial fishing reward.

#### Repeated rewards

**Given** a promise has been kept and its reward applied,\
**When** the player reloads and speaks to the source again,\
**Then** no additional trust, payment or item is awarded.

#### Full bag

**Given** Mat’s bag has no free slots,\
**When** he lands a fish,\
**Then** the game displays **“Ruang penuh”**, leaves the fish at the activity pickup point and does not silently discard or duplicate it. After freeing a slot, Mat can collect it once.

#### Missed promise and repair

**Given** an accepted promise is incomplete and its deadline has arrived,\
**When** the clock reaches or a sleep time-skip crosses that deadline,\
**Then** the promise becomes missed and trust decreases once.\
**When** Mat later apologises to the source,\
**Then** the promise becomes repaired and the missed trust point is restored once, without the original kept reward.

#### Day 22 free play

**Given** Mat has reached day 21 without accepting any promise,\
**When** the kenduri transition completes and he sleeps,\
**Then** day 22 begins in the same village with his money, items, upgrades and relationship history intact, and normal activities remain available.

#### Route and schedule regression

**Given** normal conditions and no interaction stops,\
**When** Mat walks home → kedai → titi,\
**Then** the game clock advances approximately **60 minutes**, and Zaleha and Lan are present at their stated day 1 locations.

#### Rain regression

**Given** the start of day 4,\
**When** the environment loads,\
**Then** it is raining, ground is wet, water is normal, rubber tapping is unavailable, and the ordinary-rain rule does not close the batas shortcut.

#### Early sleep on day 21

**Given** day 21 at 07:00 without a contribution or prior attendance,  
**When** Mat sleeps immediately and reloads after the event,  
**Then** the welcome plays once before day 22, with his possessions and memories intact.

#### Boundary and trust floor

**Given** an active promise with Zaleha’s trust already at −2,  
**When** the deadline passes outside dialogue and Mat apologises twice,  
**Then** no payment is granted and trust stays at −2. In a separate run, opening the handover at 10:59 and confirming in paused dialogue succeeds.

#### Full vehicle racks

**Given** a standard bicycle with one free slot on each rack,  
**When** Mat attempts to load a two-slot sack,  
**Then** it remains at the pickup point. A rack with two adjacent free slots can take the whole sack.
