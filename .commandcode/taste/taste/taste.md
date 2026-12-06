# Taste
- Prefers the assistant to leave Godot `.tscn` scene files untouched (make changes in the `.gd` scripts instead), believing edits to scenes break them. Confidence: 0.9
- Wants minimal changes: keep existing code intact and don't add or remove behavior beyond what was explicitly asked (e.g. corrected an extra `finish_minigame()` call he never requested). Confidence: 0.75
- Uses Godot installed through Steam in `D:\SteamLibrary` (so look there for the editor binary when validating/checking scripts). Confidence: 0.6
- Prefers the assistant to ask clarifying questions about unclear design/gameplay before writing code, rather than guessing at the implementation. Confidence: 0.6
- Prioritizes player-facing clarity and playability over merely working code: complains when mechanics are not obvious to the player and pushes to make the rhythm, the "bad habit" confrontation, habit indicators, and the scoring system explicitly legible on screen. Confidence: 0.8
- Wants narrative dialogue to double as pacing: use dialogue to explain the bad habits and stretch out the session so the game doesn't feel too short. Confidence: 0.6
