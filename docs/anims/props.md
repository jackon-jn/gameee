# Rigged things that are no animals

Motion: `src/shared/PropPoses.luau` (pure, with a spec). Shown by `Creatures.prop`.

## Heart (Fire 9, Drumming Heart)
Model: `art/abilities/creatures/heart.py`; coal, a drum's gold hoop, fire in the veins. It hangs over the left shoulder for
as long as the ability lasts and beats when the server beats.
- The two small chambers squeeze first (top at 0.05 s), then the big ones (top at 0.13 s). They wring toward the tip.
- At rest again after 0.34 s; the fastest beats are 0.35 s apart.
- Source: small chambers about 0.1 s, then big ones about 0.3 s, then rest about 0.4 s, at 75 beats a minute
  ([Lumen](https://courses.lumenlearning.com/pgcc-ap2/chapter/cardiac-cycle/), [JoVE](https://www.jove.com/v/15274)).
  Ours is faster, with the same order.
- Tuned by eye, no source found: how far it twists.

## Hand (Fire 11, Cautery)
Model: `art/abilities/creatures/hand.py`; cooled coal, hot fingertips, a sun branded in the palm. It rushes in from the
caster's side, lays the palm on the wound (0.17 s), presses, and peels off (from 0.62 s).
- The wrist leads; palm, knuckles and tips follow one after the other, and nothing stops at the same moment.
- Source: [follow through and overlapping action](https://en.wikipedia.org/wiki/Follow_through_and_overlapping_action),
  [Lasseter 1987](https://www.evl.uic.edu/aej/527/papers/lasseter.pdf).
- Tuned by eye, no source found: how far the fingers spread on contact.
