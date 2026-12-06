# Taste

- Prefers the assistant to leave Godot `.tscn` scene files untouched (make changes in the `.gd` scripts instead), believing edits to scenes break them. Confidence: 0.9
- Wants minimal changes: keep existing code intact and don't add or remove behavior beyond what was explicitly asked (e.g. corrected an extra `finish_minigame()` call he never requested). Confidence: 0.75
- Uses Godot installed through Steam in `D:\SteamLibrary` (so look there for the editor binary when validating/checking scripts). Confidence: 0.6
- Prefers the assistant to ask clarifying questions about unclear design/gameplay before writing code, rather than guessing at the implementation. Confidence: 0.6
