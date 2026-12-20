# Multiplayer

Up to eight drivers race the same night highway at once. One of you hosts (Jed, on his Mac), the
rest join (friends on Windows, Mac, Linux or iPhone). It works across all of them: the game talks
plain UDP on one port.

## How a race works

Everyone drives **the same road**: the host picks the seed and every machine builds the same
highway from it. Traffic and police are your own (they react to how you drive), so nobody can
crash into anybody. Your rivals show up as **live ghosts**: their real car and paint from their
garage, see-through, with a glow pool in their grid colour and a name tag with their place
("P2 SNIPZ"). Lag never decides a race: every player's result is measured on their own machine
(score, metres, time from GO) and the host only ranks the numbers.

The host's game picks the moment of GO and sends it ahead; every client knows the host's clock
from a ping exchange, so 3-2-1-GO lands within a frame or two everywhere.

### Race types
- **SCORE DUEL**: two minutes, highest banked score wins. Normal gap/combo scoring. No police.
- **DRAG RUN**: first to 5 km wins (time from GO). Police are out. A wreck costs you the time it
  takes to get going again; get BUSTED and you're ranked by how far you got.
- **KNOCKOUT**: every 30 seconds the driver with the lowest **banked** score is cut. Bank before
  the cut. The last one driving wins. Cut drivers watch the race (the camera follows the leader;
  A/D, arrows or the d-pad switch drivers, touch has ◀ ▶).

Online runs never end on wrecks (a wreck wipes your live combo and slows you down), and the
slow-mo on big near misses is off (it would bend the shared clock).

### Series
The host picks **1, 3 or 5 rounds**. Each round pays points by place: 10, 6, 4, 3, 2, 1, 0, 0.
Between rounds the podium shows the round, the series standings and your night (rating move, XP,
head-to-head). Everyone readies up and the next round starts; inside a series it also starts by
itself after 25 seconds. After the last round READY means a rematch; the host can go back to the
lobby to change the race type.

### What you keep
On your own machine (`multiplayer.cfg` next to your save): your racing name, an Elo **rating**
(starts at 1000, shown in the lobby), rounds and wins, and a **head-to-head** record against each
rival name. Each round also pays normal run XP and credits through the usual progression, plus a
placing bonus (up to 200 XP for first, only with 2+ drivers, at most 1000 bonus XP a day), so
farming a friend's empty client gets you almost nothing.

### In the race
- The left block shows your place (P2 / 4) and the gap to the driver ahead and behind (points,
  or metres in the drag). The right board lists everyone live. A ticker says who took the lead,
  who you passed, who wrecked, who got cut.
- The last 10 seconds of a duel (and the last 5 before a cut when you're the one going) pulse red.
- **Emotes:** keys 1-4, the d-pad, or the four buttons on touch: GG, SEND IT, TOO SLOW, NICE LINE.
  They show over your ghost on everyone's screen (a few every few seconds at most).
- **Esc / pad Back / II** opens a menu, but the race keeps running: online races don't pause.

## Playing

1. Everyone starts the game. On the title press **F** (pad **X**, or tap **PLAY WITH FRIENDS**).
2. Type your racing name (it's kept).
3. The host types a port (default **24778**) and picks **OPEN ROOM**. The room shows the host's
   address on the local network (e.g. `192.168.1.20:24778`).
4. Friends type that address in **HOST ADDRESS** (`host:port`; the port can be left off when it's
   24778) and pick **JOIN**. Names work as well as numbers (a playit.gg address, a Tailscale
   name). The last address is remembered. A name that doesn't resolve, or no answer within 10
   seconds, ends the attempt with a message saying which.
5. In the room: the host picks the race type (Q/E or the RACE button) and rounds; everyone picks
   **READY UP** (CHANGE CAR goes to the garage and back). The host's **START** works once everyone
   is ready.

A different game version can't join: the joiner sees "The host runs SendIt X, you run Y. Update
both to the same version." Someone who joins during a round waits in the room for the next one.
If the host leaves mid-round, everyone else gets a message, finishes the round alone and still
sees a result. A driver who drops out mid-round is DNF (in a knockout, the drop counts as the next
cut).

## Reaching the host over the internet

On the same Wi-Fi nothing else is needed. Across the internet pick one of these (all free, no
router settings):

### Option A: playit.gg tunnel (friends install nothing)
1. The host installs the playit agent (playit.gg) and adds a tunnel of type **UDP** pointing to
   local port **24778**.
2. playit gives an address like `something.gl.joinmc.link:41234`. Friends paste exactly that into
   **HOST ADDRESS**.

### Option B: Tailscale
1. Everyone installs Tailscale and logs in; the host shares the machine with the friends.
2. Friends join with the host's Tailscale address: `100.x.y.z:24778` or its MagicDNS name. Tailscale
   passes UDP directly. (Tailscale Funnel only carries TCP, so it can't carry the game.)

### Option C: port forwarding
Forward UDP 24778 on the host's router to the host's machine and share the public IP.

The macOS firewall may ask the first time the host opens a room: allow incoming connections. On
Windows, a friend who hosts gets a Windows Defender Firewall prompt: allow it on private networks.
On iPhone the first join asks for Local Network access: allow it.

## How it works (for developers)

- Transport: Godot high-level multiplayer over `ENetMultiplayerPeer` (UDP), range-coder
  compression, host-authoritative. The host binds `0.0.0.0:<port>`. A join resolves a hostname with
  `IP.resolve_hostname_queue_item` (IPv4 first, then any; never blocks a frame) and gives up after
  10 s without the host's welcome. The client says hello again every 2 s until the room has it.
- `scripts/net/net_session.gd` (`/root/NetSession`, survives scene reloads): host / join / leave,
  the room (`NetRoom`), ready-ups, ping/pong clock sync, START (seed + GO on the host's clock), state
  relay (20 Hz, unreliable ordered, channel 1), and the host's round book: knockout cuts
  (`MpRules.knockout_pick` on the scores every racer reports at the cut), finals, the deadline,
  `MpRules.rank`, series points. Everything that arrives goes through `NetProtocol` /
  `NetSession.clean_*` first; a `--mp-fuzz` client sprays junk at the host in the net smoke.
- `scripts/net/mp_race.gd` (`MpRace`, on the `mp_run` screen): holds the run to the shared GO,
  sends our state, draws rivals (`GhostCar` through a `SnapshotBuffer`, ~100 ms behind), the live
  order and ticker (`MpHud`), the drag line and cut reports, spectating, the podium (`MpPodium`)
  and the booking (rating, head-to-head, XP) on this machine.
- Pure, unit-tested rules: `scripts/modes/mp_rules.gd`, `scripts/modes/mp_rating.gd`,
  `scripts/net/net_protocol.gd`, `scripts/net/net_room.gd`, `scripts/net/snapshot_buffer.gd`.
- Launch flags (after `--`): `--mp-host[=port]`, `--mp-join=host:port`, `--mp-name=NAME`,
  `--mp-type=duel|drag|knockout`, `--mp-rounds=1|3|5`, `--mp-file=<path>` (the multiplayer save).
  Proof runs: `--mp-autoready`, `--mp-expect=N` (the host starts once N are in and ready),
  `--mp-round-s=`, `--mp-ko-s=`, `--mp-drag-m=` (shorter rounds), `--mp-exit-after=N` (quit after
  the Nth round's results), `--mp-host-quit-at=<s>`, `--mp-fake-version=`, `--mp-fuzz`, and
  `--mp-demo=N` (an offline round against N bot ghosts, for captures and `tools/perf.sh`;
  `--mp-demo-cut-me` makes you the first knockout cut).

## Proofs

- `tools/net_smoke.sh` (part of `tools/gate.sh`): real headless Godot processes on 127.0.0.1, all
  driven by the autopilot. A 3-peer two-round SCORE DUEL (one client fuzzing the host first), a
  3-peer KNOCKOUT with two cuts, a 2-peer DRAG RUN, the host quitting mid-round, a wrong-version
  join and a join to nobody. Every peer must print the same `MP_RESULTS` (and `MP_SERIES`,
  `MP_ELIM`) lines, and every process must exit 0 with no engine errors.
- Unit tests: `tests/test_mp_rules.gd`, `tests/test_mp_rating.gd`, `tests/test_net_protocol.gd`,
  `tests/test_net_snapshots.gd`.
