# Taste

- Prefers the assistant to leave Godot `.tscn` scene files untouched (make changes in the `.gd` scripts instead), believing edits to scenes break them. Confidence: 0.9
- Wants minimal, tightly scoped changes: keep existing code intact, don't add or remove behavior beyond what was explicitly asked (e.g. corrected an extra `finish_minigame()` call he never requested), and confine edits to the named files ("perbaiki main_menu dan pause_menu tanpa menyentuh scenes lain"). Confidence: 0.8
