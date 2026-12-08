"""Tests de non-régression pour les bugs corrigés en novembre 2026.

Lancement (depuis la racine du projet) :
    venv\\Scripts\\python.exe tests\\test_regressions.py

Le jeu tourne sans fenêtre ni son (pilotes SDL « dummy ») ; rien n'est écrit
dans game_logs/.
"""
import math
import os
import sys
import tempfile
import traceback

PROJECT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.environ["SDL_VIDEODRIVER"] = "dummy"
os.environ["SDL_AUDIODRIVER"] = "dummy"
os.chdir(PROJECT)
sys.path.insert(0, PROJECT)

import pygame as pg  # noqa: E402
import error_logger  # noqa: E402

RealErrorLogger = error_logger.ErrorLogger


class MemoryLogger:
    """Remplace ErrorLogger pendant les tests : garde les erreurs en mémoire."""

    def __init__(self):
        self.errors = []

    def log_error(self, error_type, message, location="", attributes=None):
        self.errors.append((error_type, location, str(message)))

    def log_player_state(self, player):
        pass

    def log_npc_state(self, npc):
        pass

    def log_game_state(self, game):
        pass


error_logger.ErrorLogger = MemoryLogger
import main  # noqa: E402
main.ErrorLogger = MemoryLogger

from settings import WIDTH, HALF_WIDTH  # noqa: E402
from raycasting import has_line_of_sight  # noqa: E402

GAME = main.Game()


def fresh_mission(mission=1):
    """Démarre une mission et retourne le jeu."""
    GAME.error_logger.errors.clear()
    assert GAME.new_mission(mission)
    GAME.menu.menu_active = False
    GAME.player.health = 100
    return GAME


def face(player, x, y):
    player.angle = math.atan2(y - player.y, x - player.x) % math.tau


# --------------------------------------------------------------------------- #

def test_npc_stays_in_map():
    """Bug : un ennemi s'envolait à l'infini (~17 s), « Result too large »."""
    g = fresh_mission(1)
    g.player.health = 10**9  # On veut observer les ennemis, pas mourir
    for _ in range(2400):  # 40 secondes à 60 images/s
        g.check_events()
        g.update()
        g.draw()
    for npc in g.object_handler.npc_list:
        assert 0 < npc.x < g.map.cols and 0 < npc.y < g.map.rows, (npc.x, npc.y)
    assert not g.error_logger.errors, g.error_logger.errors[:3]


def test_enemy_visible_after_full_turns():
    """Bug : après un tour complet, un ennemi juste devant devenait invisible."""
    g = fresh_mission(1)
    npc = g.object_handler.npc_list[0]
    base = math.atan2(npc.y - g.player.y, npc.x - g.player.x)
    for turns in (-2, -1, 0, 1, 2, 3):
        g.player.angle = base + turns * math.tau
        npc.get_sprite()
        assert abs(npc.screen_x - HALF_WIDTH) < 1, (turns, npc.screen_x)


def test_line_of_sight():
    """Bug : les ennemis voyaient (et tiraient) à travers les murs."""
    world = fresh_mission(1).map.world_map
    # Mission 1 : bloc de murs en x = 3..5, y = 2..4
    assert not has_line_of_sight(world, 1.5, 3.5, 7.5, 3.5)   # bloc entre les deux
    assert has_line_of_sight(world, 1.5, 6.5, 7.5, 6.5)       # couloir dégagé
    assert has_line_of_sight(world, 7.5, 6.5, 1.5, 6.5)       # même chose à l'envers
    assert not has_line_of_sight(world, 2.5, 1.5, 4.5, 6.5)   # diagonale à travers le bloc
    assert has_line_of_sight(world, 2.5, 2.5, 2.5, 2.7)       # même case


def place(g, npc, player_pos, npc_pos):
    g.player.x, g.player.y = player_pos
    npc.x, npc.y = npc_pos
    npc.health, npc.alive = 100, True
    npc.ray_cast_value = npc.can_see_player()
    npc.get_sprite()


def test_shot_needs_aim_and_sight():
    """Bug : tout ennemi à moins de 3 cases était touché, même dans le dos."""
    g = fresh_mission(1)
    npc = g.object_handler.npc_list[0]
    g.object_handler.npc_list[:] = [npc]

    # Visé, visible -> touché une fois, et la balle est consommée
    place(g, npc, (1.5, 6.5), (6.5, 6.5))
    face(g.player, npc.x, npc.y)
    npc.get_sprite()
    g.player.shot = True
    npc.check_hit()
    assert npc.health == 100 - g.weapon.damage
    assert g.player.shot is False

    # Ennemi dans le dos -> pas touché
    place(g, npc, (3.5, 6.5), (2.0, 6.5))
    face(g.player, 10, 6.5)
    npc.get_sprite()
    g.player.shot = True
    npc.check_hit()
    assert npc.health == 100

    # Visé mais derrière un mur -> pas touché
    place(g, npc, (1.5, 3.5), (7.5, 3.5))
    face(g.player, npc.x, npc.y)
    npc.get_sprite()
    g.player.shot = True
    npc.check_hit()
    assert npc.health == 100


def test_click_does_not_bypass_ammo():
    """Bug : le clic gauche tirait même sans munitions ou pendant le rechargement."""
    g = fresh_mission(1)
    g.weapon.current_ammo = 0
    g.player.shot = False
    click = pg.event.Event(pg.MOUSEBUTTONDOWN, button=1, pos=(0, 0))
    g.player.single_fire_event(click)
    assert g.player.shot is False


def render_center(g, with_npc):
    npc = g.object_handler.npc_list[0]
    g.raycasting.update()
    if with_npc:
        npc.get_sprite()
    g.object_renderer.draw()
    rect = pg.Rect(HALF_WIDTH - 60, 300, 120, 300)
    return pg.image.tobytes(g.screen.subsurface(rect), "RGB")


def test_enemy_hidden_behind_wall():
    """Bug : ennemis visibles à travers les murs, et dessinés deux fois."""
    g = fresh_mission(1)
    npc = g.object_handler.npc_list[0]
    g.object_handler.npc_list[:] = [npc]

    # Derrière le bloc de murs : l'image doit être identique avec ou sans ennemi
    place(g, npc, (1.5, 3.5), (7.5, 3.5))
    face(g.player, npc.x, npc.y)
    assert render_center(g, True) == render_center(g, False)

    # Couloir dégagé : l'ennemi doit apparaître
    place(g, npc, (1.5, 6.5), (6.5, 6.5))
    face(g.player, npc.x, npc.y)
    assert render_center(g, True) != render_center(g, False)


def test_logger_writes_traceback_and_stops_spam():
    """Bug : tracebacks jamais écrits, et 6 Mo de logs répétés à chaque image."""
    old_cwd = os.getcwd()
    with tempfile.TemporaryDirectory() as tmp:
        os.chdir(tmp)
        try:
            log = RealErrorLogger()
            for _ in range(50):
                log.log_error("Test Error", "boom", "test", "Traceback (most recent call last):\n  ligne 1\n")
            log.log_game_state(GAME)
            log.log_game_state(GAME)
            text = open(log.log_file, encoding="utf-8").read()
        finally:
            os.chdir(old_cwd)
    assert text.count("ERROR REPORT") == 3, text.count("ERROR REPORT")
    assert "Traceback (most recent call last)" in text
    assert text.count("Game State") == 1


# --------------------------------------------------------------------------- #

def run():
    tests = [(name, fn) for name, fn in globals().items() if name.startswith("test_")]
    failures = 0
    for name, fn in tests:
        try:
            fn()
            print(f"OK    {name}")
        except Exception:
            failures += 1
            print(f"ÉCHEC {name}")
            traceback.print_exc()
    print(f"\n{len(tests) - failures}/{len(tests)} tests réussis")
    return failures


if __name__ == "__main__":
    sys.exit(1 if run() else 0)
