# Lantern Hound (Fire 7)

A solid, rigged dog of coal and flame. Model: `art/abilities/creatures/hound.py`. Motion: `src/shared/Quadruped.luau`
(pure, with a spec). Shown by `src/client/AbilityFx/Creatures`. Rule for every ability model: 3D, rigged, with its own
animation, and the motion is researched before it is built.

- **Start:** leaps up out of the fire it was called from (0.6 s), legs drawn up.
- **Moves:** stands, trots, gallops; the speed picks the gait. Paws are placed by two-bone IK, so they do not slide.
- **Reacts to:** the server position (glides between its 10 updates a second), turns, a bite (0.5 s) and a feast (1.6 s of wagging).
- **Loose parts:** ears, tail and the lantern under the collar lag behind every change of pace.
- **End:** burns away, coal first, flames last.

## What the sources say
- Footfall order and duty: [UCSD CSE169 slides](https://cseweb.ucsd.edu/classes/wi17/cse169-a/slides/CSE169_13.pdf).
  Trot: diagonal pairs, half a cycle apart. Rotary gallop: left hind 0, right hind 0.1, right fore 0.5, left fore 0.6.
- A dog's gallop has two moments in the air, and the back folds just over the loin:
  [Canine gait](https://en.wikipedia.org/wiki/Canine_gait).
- Hips and chest bounce like two balls out of step, the head follows, the tail comes last:
  [Animating four-legged beasts](https://www.gamedeveloper.com/art/animating-four-legged-beasts).

## Tuned by eye, no source found
Joint angle limits, strides a second, and the exact timing of the back.
