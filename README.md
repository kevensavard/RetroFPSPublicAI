# Retro FPS - Fast-Paced Roguelike Shooter

A high-intensity first-person shooter roguelike built with Godot 4. Features fast-paced movement, wave-based combat, weapon upgrades, and meta-progression.

## Features

- **Fast-Paced Movement**: Dash, slide, wall-run, double jump, and bunny hopping
- **Wave-Based Combat**: Survive increasingly difficult waves of enemies
- **Multiple Weapons**: Pistol, Shotgun, and SMG with unique upgrades
- **Roguelike Progression**: Upgrade system with stackable modifiers
- **Meta-Progression**: Permanent upgrades unlocked with shards
- **Leaderboard**: Global leaderboard powered by Supabase
- **Retro Aesthetic**: Classic CRT-style visuals

## Setup

1. Clone this repository
2. Open the project in Godot 4.x
3. Copy `autoload/Supabase.gd.template` to `autoload/Supabase.gd` and fill in your Supabase credentials
4. Set up your Supabase database with a `leaderboard` table (see Database Setup below)

## Database Setup

### Supabase Table Schema

Create a `leaderboard` table with the following columns:
- `id` (uuid, primary key, default: gen_random_uuid())
- `player_name` (text)
- `score` (integer)
- `upgrades` (text)
- `created_at` (timestamp, default: now())

Create a public view for reading:
```sql
CREATE OR REPLACE VIEW leaderboard_public AS
SELECT player_name, score, upgrades, created_at
FROM leaderboard
ORDER BY score DESC;
```

Grant permissions:
```sql
GRANT SELECT ON leaderboard_public TO anon;
GRANT INSERT ON leaderboard TO anon;
```

## Controls

- **WASD**: Move
- **Space**: Jump / Double Jump
- **Left Shift**: Sprint / Dash (when unlocked)
- **Ctrl**: Slide
- **Mouse**: Look around
- **Left Click**: Fire
- **R**: Reload
- **ESC**: Pause Menu

## Project Structure

```
quick-fps/
├── autoload/          # Singleton scripts
├── scenes/             # Game scenes
│   ├── arena/        # Arena and wave management
│   ├── enemies/      # Enemy types
│   ├── player/       # Player and weapons
│   ├── ui/           # UI menus and HUD
│   └── pickups/      # Pickup items
├── scripts/           # Game logic scripts
└── assets/            # Game assets
```

## License

[Add your license here]

## Credits

- Built with [Godot Engine](https://godotengine.org/)
- Leaderboard backend: [Supabase](https://supabase.com/)

