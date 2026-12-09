# Sistema de batalha

- `battle.gd` / `scenes/battle/battle.tscn` — cena de batalha (tudo montado por codigo). Rode com F6 para testar sozinha.
- `battle_launcher.gd` (autoload `BattleLauncher`) — `await BattleLauncher.start_battle(encounter)` abre a batalha por cima do mundo.
- `player_data.gd` (autoload `PlayerData`) — HP/FP, acoes desbloqueadas e qual acao esta em cada botao (A/B/X/Y).
- `action_database.gd` — catalogo de acoes. Nova acao = uma linha em `_build()`.
- `enemy_database.gd` — catalogo de inimigos. Novo inimigo = uma linha em `_build()`.
- `../action_command.gd` — os minigames de timing (barra, sincronizado, defesa, mash).

Controles na batalha: botoes A/B/X/Y = J/K/U/I ou Z/X/C/V (ou A/B/X/Y do controle); esquerda/direita trocam o alvo.
Menu do personagem no mundo: Tab (ou Select do controle).
