# Movement sounds and dust (R6)

First pass (2026-12-21). Style picked by the user: light and clean. Soft dust puffs, a clean white puff of air on the dash and the double jump (user, 2026-12-25), a water ripple, quiet sounds. Everything is in `src/client/Systems/CharacterAnims/MoveFx.luau`; `CharacterAnims` fires it for every character on this client, so no network is used.

## Sounds
Free Creator Store audio, each checked in Studio. MoveFx adds its names to `Sounds.IDS` only where the name is free, so the owner of `Sounds` can take them over.
- Footsteps: earth floors (grass, ground, mud, sand, snow, fabric, wood) play `MoveStepGround1-3`; every other floor plays `MoveStepStone1-4`. Volume rises with speed (0.18 walking to 0.35 sprinting).
- Jump: a quiet cloth flap. Landing: a footstep, louder with the fall, plus a body fall on hard landings.
- Flip, ledge, wall run: cloth flaps; wall-run steps play stone steps.
- Entering water: the existing `Splash`.
- Dash and double jump already play `Whoosh` in Movement, so MoveFx adds none.
- Other players' sounds play at 60% volume and fade out by 70 studs.

## Dust and air
- Dust: one shared ParticleEmitter (soft smoke texture, warm light tan 214,196,160) on a Terrain attachment, moved to each puff. Puffs: 1 per sprint step, 3 on a jump, 2 to 8 on a landing (by fall speed).
- Water: one ripple ring where the character enters water.
- Air: one shared ParticleEmitter (`MoveFxAir`, soft white smoke). A dash leaves a big puff at the push-off and four small ones behind the feet along the way, so it stays in view while the camera follows. A double jump leaves one flat puff under the feet. No rings, lines, coloured wind or afterimages: the user rejected those.
- Budget: no Neon, no shadows. Particle counts scale with the `QualityTier` attribute (`VisualDirection.TIERS[..].motes`); Performance gets no dust; the white puff shows on every tier. Characters farther than 160 studs from the camera get no effects.
