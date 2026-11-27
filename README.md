res://
├── addons/                  # Plugin eksternal (Dialogue Manager, State Charts, dll.)
├── assets/                  # Aset mentah bersama (global)
│   ├── audio/
│   │   ├── bgm/
│   │   └── sfx/
│   ├── fonts/
│   └── sprites/
├── autoloads/               # Singleton global (GameManager, AudioManager, EventBus)
├── entities/                # Objek berulang (bahan makanan, pisau, karakter MC, mentor)
│   ├── ingredients/
│   │   ├── onion.tscn
│   │   ├── onion.gd
│   │   └── onion.png
│   └── chef/
├── minigames/               # Setiap minigame berdiri sendiri sebagai modul
│   ├── base/                # Class induk (BaseMinigame.gd) & komponen bersama
│   ├── chop_it/
│   │   ├── chop_it.tscn
│   │   ├── chop_it.gd
│   │   ├── perfectionist_habit.gd
│   │   └── assets/          # Aset khusus minigame ini
│   ├── heat_it/
│   ├── mix_it/
│   └── time_it/
├── narrative/               # File dialog (.dialogue) & data progres cerita
├── stages/                  # Scene utama (MainMenu, KitchenHub, Cutscene)
└── ui/                      # Komponen HUD, timer, bar suhu, dan menu pause

|                              |                                |                                                       |                                           |
| ---------------------------- | ------------------------------ | ----------------------------------------------------- | ----------------------------------------- |
| **Elemen**                   | **Gaya Penamaan**              | **Contoh Benar**                                      | **Contoh Salah**                          |
| **Folder & Nama File**       | `snake_case`                   | `chop_it_minigame.tscn`, `base_minigame.gd`           | `ChopIt.tscn`, `BaseMinigame.gd`          |
| **Node di Scene Tree**       | `PascalCase`                   | `CuttingBoard`, `TimerBar`, `MentorSprite`            | `cutting_board`, `timerBar`               |
| **Class (**`class_name`**)** | `PascalCase`                   | `class_name BaseMinigame`                             | `class_name base_minigame`                |
| **Variabel & Fungsi**        | `snake_case`                   | `var pan_temperature: float`, `func start_habit()`    | `var panTemperature`, `func StartHabit()` |
| **Variabel/Fungsi Privat**   | `_snake_case`                  | `var _habit_timer: float`, `func _on_timer_timeout()` | `var privateTimer`                        |
| **Signal**                   | `snake_case` (lampau)          | `signal minigame_completed`, `signal habit_triggered` | `signal onMinigameComplete`               |
| **Konstanta (**`const`**)**  | `CONSTANT_CASE`                | `const MAX_TEMPERATURE := 220.0`                      | `const maxTemp = 220.0`                   |
| **Enum & Nilainya**          | `PascalCase` & `CONSTANT_CASE` | `enum State { IDLE, COOKING, DISTRACTED }`            | `enum state { idle, cooking }`            |
