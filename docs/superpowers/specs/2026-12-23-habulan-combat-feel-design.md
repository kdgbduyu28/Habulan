# Combat feel and immersion (approved 2026-12-23, "go all")

**Why:** the owner finds the motion stiff, dislikes one repeated attack pattern, and wants sound and
impacts that pull the player in.

**Approaches:** (1) use the ~75 clips already in the KayKit models with better blending and timing
(**picked**); (2) custom Blender animation (distinctive, slow); (3) effects and sound only (keeps the
repeated swing).

**Goals**
- Movement: physics interpolation, feet matched to ground speed, strafe/back steps on lock, leaning,
  take-off and landing, skid.
- Sprint: keep holding Dodge after a dodge. 7.5 m/s, drains stamina, wider view, dust. A sprinting
  jump goes no further than a running one, so level gaps and puzzles still hold.
- Dodge: four directions while locked on, fast start easing out over the same distance, quick turn
  instead of a snap, an attack pressed during it comes out as a dodge attack.
- Totoy: several three-hit routes, never the same route or move twice running; a pause mid-combo
  gives another finisher; sprint, dodge and jump attacks; own clips for bash and counter.
- Nene and Boy Teks: varied shots, kicks and card throws. Nene's left click stays the slingshot.
- Impact: weapon trails, a step into each swing that never leaves the ground, recoil away from the
  hit, pauses and shakes graded light / finisher / heavy.
- Sound: several takes per swing, hit, block and step; steps by surface; enemy sounds from their
  position; big hits duck the music; a drum layer in fights. CC0 or made by our own script only.

**Non-goals:** new models, new enemies, new buttons, damage rebalancing.
**Limits:** Compatibility renderer, web and Android; combo damage and total combo time unchanged;
FOV widening and shake follow the existing Screen shake setting. No release until the owner plays it.

**Sound is a main part of this pass (owner, 2026-12-23).** Hits are layered (weapon + body + weight);
Totoy's rattan, Nene's rubber, Teks's cards and each spell have their own sounds; every enemy kind has
a voice for its wind-up, hurt and death; caves get their own bed and echo; tuko calls, twigs and
drips come from round the hero; the fight drums have a boss version and end on a gong; low health
brings a heartbeat. New sounds are synthesised by `tools/dev/make_combat_audio.py` or cut from the
Kenney RPG pack the game already uses.

## Camera (added mid-build at the owner's request)

Separate vertical lag, look-ahead when running, a lens that widens in a sprint (off with camera shake), gentle lock-on framing the player can push aside, a wall arm that goes in fast and comes out slowly, a curved stick response and a short touch glide. Settings: camera distance, and whether it swings behind you.

## Places (added mid-build at the owner's request)

Every mood mixes 3 to 6 looping beds of different lengths, each swelling on its own clock, so no two places sound alike and the mix never repeats as a whole. Calls come from points round the hero (owl, night birds, tuko, creaks, whispers, drips, chimes, ratchets). Campfires crackle from where they burn. Insects, frogs and birds fall silent when a fight starts and creep back after it.
