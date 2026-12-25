# Review of the Ludo export

The working edition retains all ten sections. The [original](../archive/LUDO_ORIGINAL.md) is preserved byte for byte. The working document repairs 18 flattened tables, presents the map as a nineteenth table, removes the pasted chat interruption, finishes the broken first-priority asset item and applies Section 10’s corrections to earlier text.

## Decisions for the first implementation

| Issue | Decision and reason |
|---|---|
| Trust at the floor | Track how much was actually lost. At −2 a miss costs zero, so apologising cannot create trust. |
| Fish timing | A new handover must start before 11:00. The dialogue freezes the clock. An extension goes to the day after the original deadline at 11:00. Close unaccepted day-one fish leads overnight to prevent stale commitments. |
| No bite | A completed wait without a bite costs 10 game minutes, matching a pre-bite cancellation. Warn without charging if no species qualifies at that spot. |
| Rubber time | Three ten-minute actions end at 08:00 when started at 07:30. Each tree has an independent timer. |
| Bicycle imbalance | Two racks hold at most three slots each after upgrading. A difference of four is impossible. Use three for the strongest warning and potential spill. A sack cannot be divided between racks. |
| Early sleep | Intercept time jumps past 18:00 on day 21. Play the welcome once, save attendance, then resume sleep. This preserves a no-favour path to day 22. |
| Optional details | Pak Din buys all sale produce while at the kedai. Fruit gives one item per interaction. Cancelling paddy work gives no pay or time cost. Treat these choices as tunable gameplay simplifications. |
| Bisik coverage | Use test-only fixtures to exercise the two-note cap. Only one authored rumour exists. The story does not depend on accepting it. |

## What needs playtesting

- The 140 m walk in 35 seconds implies 4 m/s. Check whether the character looks rushed. Tune walk animation and effective scene scale before changing travel times.
- The 16-minute day measures continuous free movement. Time pauses and activity costs can shorten or lengthen the real session.
- The signature promise appears only on day one. Once the opening works, the highest-value optional content is another invitation using the same rules in weeks two and three. Keep it out of the first trip.
- The GDD’s fish, produce prices, weather schedule and compressed harvest are design choices. Use local review for dialogue and farming details.
- The 43 starter assertions cover pure decisions only. They do not exercise a scene, a save file, actual audio, Android lifecycle, touch input, packaging or frame rate. Those checks remain open.
