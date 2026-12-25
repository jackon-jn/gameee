# Raijin

The glaive is the drumstick of the thunder god. Six thunder drums hang in an open arch behind the wielder. Every blow beats the next drum, and the drum answers with a bolt that strikes the enemy. After six beats all drums fly round the enemy and are struck together.

**Before a public release:** the blade, the ring with three commas and the hooks follow the weapon Narukami of another game. They have to be replaced or changed enough to be ours.

Motion: `src/shared/WeaponPacks/Raijin/{Motion,Clips,Turns}.luau`, from `art/raijin/clips.json`. Numbers: `src/shared/WeaponPacks/Raijin/init.luau`. Look and sound: `src/client/WeaponPacks/Raijin/`. Model: `art/raijin/`.

## Shape and colours
- One long curved blade with a clouded temper line, on a slim shaft. Below it an open ring holds the sign of thunder, three commas. Two crescent hooks stand behind the ring, on one side only.
- The shaft is dark violet lacquer. Head, collar and foot are antique gold with cloud scrolls. The foot is a flared knob, the end that beats a drum.
- The drums are short and thick: lacquered body, gold studs round a pale skin, the three commas on the skin, a gold cloud scroll as a mount.
- Three colours: storm violet, antique gold, pale gold lightning with a dark violet layer beneath it. Only the three commas give light.

## Fighter
Medium weight. A drummer: wide and low, both hands on the shaft, blows that start at the hips. The rhythm is uneven: don, don, ka-ka, a rest, DON.

## The combo
| Click | Beat | Move | What the drum does |
|---|---|---|---|
| 1 | don | cut from high right to low left with a step | first drum, bolt from the upper left |
| 2 | don | rising cut from low left to high right | second drum, bolt from the upper right |
| 3 | ka | short flat cut from right to left | third drum, short and quick |
| 4 | ka | flat cut back, low stance | fourth drum, short and quick |
| 5 | don | whole turn, wide cut | fifth drum, bolt splits to those nearby |
| 6 | DON | leap, both hands overhead, struck down to the ground | the summon |

Source clips and times are added once the motion is chosen.

## The beat and the bolt
- A slash is a thin crescent that runs to a point at both ends, violet with a pale gold edge. Short jagged tongues break out of its outer edge and are gone in 0.1 s.
- When the blow lands the drum jumps forward, its skin rings, its three commas light up and stay lit. A thick bolt with hard corners leaps from the drum to the enemy and ends in a flat star of tapered streaks.
- The lit drums count the blows. A blow into the air beats its drum as well, but throws no bolt.
- The arch is open in the middle and wider than the wielder, so it never hides the enemy. Drums fade when they come near the camera.

## The summon (sixth blow, after a full weapon)
| Second | What happens |
|---|---|
| 0.00 | the glaive strikes the ground; enemies within 12 studs are dragged to the middle and held; the six drums leave the arch |
| 0.00 to 0.35 | they grow and stand round the enemy, skins turned inward |
| 0.40, 0.60, 0.80 | a roll: two drums at a time are struck, a bolt crosses the middle each time |
| 0.80 to 1.25 | every skin is drawn back, light gathers in the commas |
| 1.25 | all six are struck: six bolts meet in the enemy and one great bolt falls from above |
| to 2.6 | a zigzag scorch glows on the ground and goes dark, the drums break into gold clouds |

The drums grow with the height of the enemy.

## Draw and put away
- First time (1.5 s): the drums appear one after another round the wielder in a quickening roll, a bolt leaps from each to the next. From the last one lightning runs into the raised hands and forges the glaive from foot to point. The foot strikes the ground: DON.
- Later (0.4 s): two quick beats, one bolt along the shaft.
- Put away: the arch closes like a fan and is gone, the glaive goes to the back.
- On the back: the glaive alone.

## Worn while held
The arch of six drums, breathing slowly. A small crackle climbs the back of the blade now and then. Three small commas turn round the left wrist.

## Block
One drum comes forward and grows into a great drum before the wielder. The skin is see-through, so the enemy stays visible. A blocked hit beats the skin: it dents and rings. A perfect block is a full DON that throws the blow back with a bolt. A broken guard tears the skin and the hoop rolls away.

## Sound
Each drum has its own pitch, so the combo is a rhythm: don, don, ka-ka, don, DON. Anime swings beneath, one dry crack of thunder at each bolt, a long low roll after the last.

## Rules it keeps
- No key of its own: left click attacks, right click blocks.
- No dark, grey or white screen. The weapon does not grow and does not glow as a whole.
- Not to be confused with ZeroSecond (cyan rays), VoidGate (dark round doors) or Constellation (linked stars).
