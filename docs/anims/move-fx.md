# Movement sounds and dust (R6)

First pass (2026-12-21). Style picked by the user: light and clean. Soft dust puffs, thin wind lines on dash and glide, a water ripple, quiet sounds. Everything is in `src/client/Systems/CharacterAnims/MoveFx.luau`; `CharacterAnims` fires it for every character on this client, so no network is used.

## Sounds
Free Creator Store audio, each checked in Studio. MoveFx adds its names to `Sounds.IDS` only where the name is free, so the owner of `Sounds` can take them over.
- Footsteps: earth floors (grass, ground, mud, sand, snow, fabric, wood) play `MoveStepGround1-3`; every other floor plays `MoveStepStone1-4`. Volume rises with speed (0.18 walking to 0.35 sprinting).
- Jump: a quiet cloth flap. Landing: a footstep, louder with the fall, plus a body fall on hard landings. Roll: body fall + cloth.
- Flip, vault, ledge, wall run: cloth flaps; wall-run steps play stone steps.
- Entering water: the existing `Splash`.
- Dash and double jump already play `Whoosh` in Movement, so MoveFx adds none.
- Other players' sounds play at 60% volume and fade out by 70 studs.

## Dust and wind
- Dust: one shared ParticleEmitter (soft smoke texture, warm light tan 214,196,160) on a Terrain attachment, moved to each puff. Puffs: 1 per sprint step, 3 on a jump, 2 to 8 on a landing (by fall speed), 9 on a roll, 5 on a dash on the ground.
- Water: one ripple ring where the character enters water.
- Wind: two thin white trails from the sides of the torso while dashing or gliding.
- Budget: no Neon, no shadows. Particle counts scale with the `QualityTier` attribute (`VisualDirection.TIERS[..].motes`); Performance gets no particles. Characters farther than 160 studs from the camera get no effects.
