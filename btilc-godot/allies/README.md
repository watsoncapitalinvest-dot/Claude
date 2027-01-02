# Chinatown rescue party • Yellow markings

All five supporting fighters wear yellow. The original color-based folder IDs are retained for compatibility. Egg and Wang are unchanged.
Rows in right_all.png and left_all.png follow the preview and atlas.json character order. Individual folders have right.png and left.png plus a combined side.png with right above left. Each side row has 20 frames. Frame indices start at zero. Use nearest filtering, no margins and 128 × 128 cells.

- 0 ready, 1–4 run, 5 block, 6 punch, 7 kick, 8 crouch, 9 jump.
- 10–12 signature sequence, 13 stagger, 14 down, 15–19 swim.
- Ground anchor (64,120), swim anchor (64,64). Apply travel and jump height separately. Suggested sequences and milliseconds per frame are in atlas.json.
- directions.png has one row of eight standing views clockwise from north. overhead.png has one row per direction in that order. Loop columns 0–3 at 8 fps for a subtle step cycle. Columns 0 and 2 share the neutral frame. The steps are derived from the turnarounds. Combat and swimming are side-view only.
- Left and westward views are mirrored. Magic and sword effects are part of the image. Each standard set has 72 cells as separate transparent PNGs.

Egg Shen casts a purple palm blast. Wang Chi performs a flying split kick. The remaining folders use visual identifiers from the group shot and costume designs. Brown_Headband uses a hammer fist, Staff wears yellow and thrusts a pole, Orange_Headband uses a flying knee, Yellow_Wrap delivers a double palm strike and Blue_Sash slashes with a sword. The latter represents the man mostly hidden at far right. Hidden details and move choices are artistic interpretations. No engine-specific scripts or hitboxes are included.

## Egg Shen and the armored knights

The new Egg replaces his old artwork in the regular sheets and the combined party atlases. The other six characters keep their original poses. Egg's quick palm blast and his sustained puppet cast are separate moves.

- Egg_Shen/side_extended.png keeps the 20 original columns and adds the six cast frames in columns 20–25. Standard side.png stays at 20 columns for existing imports. Each row faces right then left, respectively.
- Egg_Shen/puppet_side.png is the same six-frame cast by itself. Play 0–1 to prepare, cycle 2–3–4–3 to maintain the spell, then 5–0 to release. Use puppet_clean.png for separate lighting. Beam starts near (46,63) and passes the fist at (102,60) facing right. Mirror x around 63.5 for left.
- Egg_Shen/puppet_overhead.png has one hold pose for each heading clockwise from north. Switch from the standard movement sheet to the matching hold pose and back. The clean version omits the beam. Hand coordinates are in atlas.json.
- Duel contains two 128 × 128 knight sheets with right and left rows. Use columns 0–3 for guard, windup, thrust and block. Lo Pan's existing hand gesture is included as a two-column strip facing right then left. The violet and green 192 × 32 light strips can be rotated and scaled from the left midpoint to reach each knight. Use clean poses when drawing the full beam separately.
- The preview shows one suggested exchange. The knights, sword choreography and timing interpret the stills. No gameplay logic or collision data is included.
