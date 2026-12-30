# Bat Arena

A fast arena brawler on Roblox: charge your bat, swing, and knock everyone off a shrinking arena. Released under the Roblox group SRTK GAMES.

▶️ **[Play it on Roblox](https://www.roblox.com/games/139061497005190)**

![Cover art](images/cover.png)

> The full source stays private because the game is live. This repository explains how it works and shows a few selected parts.

## The game

- Hold to charge, release to swing; a full charge sends players flying. Charging in the air lets you float back to safety.
- Bombs that stick to players and explode
- The arena loses its outer ring again and again, so every match ends in the centre
- 5 maps, map voting, matchmaking for up to 6 players, and a results screen
- Bat and bomb skins, crates with shown odds, quests, a battle pass, levels and leaderboards
- Keyboard and mouse, touch and gamepad controls, with configurable keys

## Interesting problems

| Problem | Solution | Code |
|---|---|---|
| Players change servers through matchmaking and could load old data | A lock in MemoryStore: the new server loads only after the old one has finished every save. It expires by itself if a server crashes. | [`SaveLock.luau`](code-samples/SaveLock.luau) |
| Smooth bombs without network traffic | The server sends only the launch. Every client computes the same curve from the shared server clock. | [`BombFlight.client.luau`](code-samples/BombFlight.client.luau) |
| Everyone must see the arena shrink at the same moment | The server controls timing and collisions, clients draw the fall from the same timestamps. | [`ShrinkingArena.server.luau`](code-samples/ShrinkingArena.server.luau) |

The samples are for reading: they depend on other parts of the game. Comments are translated to English, variable names are still Turkish.

## Structure

About 135 active scripts and 22,000 lines of Luau: match flow, combat checks on the server, saving, matchmaking, shop and rewards on the server; camera, effects, input and all windows on the client.

Game idea, design decisions and play testing are mine. I wrote the code together with an AI assistant (Claude), working inside Roblox Studio.

© 2026 SRTK GAMES. All rights reserved: the code and art here are for viewing only.
