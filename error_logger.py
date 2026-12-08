import os
import time
from datetime import datetime

# Délai minimum entre deux instantanés d'état du même type (joueur, partie).
STATE_LOG_INTERVAL = 5.0  # secondes
# Nombre de fois qu'une même erreur est écrite avant d'être masquée.
MAX_SAME_ERROR = 3


class ErrorLogger:
    def __init__(self):
        # Create logs directory if it doesn't exist
        if not os.path.exists('game_logs'):
            os.makedirs('game_logs')

        # Create a new log file with today's date
        self.timestamp = datetime.now().strftime('%Y-%m-%d_%H-%M-%S')
        self.log_file = f'game_logs/game_errors_{self.timestamp}.txt'

        self._error_counts = {}      # (type, lieu, message) -> nombre d'occurrences
        self._last_state_log = {}    # type d'instantané -> heure du dernier écrit

        with open(self.log_file, 'w', encoding='utf-8') as f:
            f.write('='*50 + '\n')
            f.write(f'Game Session Started at {datetime.now().strftime("%Y-%m-%d %H:%M:%S")}\n')
            f.write('='*50 + '\n\n')

    def _state_log_due(self, kind):
        """Vrai si l'instantané `kind` n'a pas été écrit depuis STATE_LOG_INTERVAL."""
        now = time.monotonic()
        last = self._last_state_log.get(kind)
        if last is not None and now - last < STATE_LOG_INTERVAL:
            return False
        self._last_state_log[kind] = now
        return True

    def log_error(self, error_type, message, location="", attributes=None):
        """Log an error with full details.

        `attributes` peut être un dict d'informations ou le texte d'un
        traceback (traceback.format_exc()). Une même erreur n'est écrite que
        MAX_SAME_ERROR fois, pour ne pas remplir le disque à chaque image.
        """
        key = (error_type, location, str(message))
        count = self._error_counts.get(key, 0) + 1
        self._error_counts[key] = count
        if count > MAX_SAME_ERROR:
            return

        timestamp = datetime.now().strftime('%H:%M:%S')
        with open(self.log_file, 'a', encoding='utf-8') as f:
            f.write(f'\nERROR REPORT - {timestamp}\n')
            f.write('='*30 + '\n')
            f.write(f'Error Type: {error_type}\n')
            if location:
                f.write(f'Location: {location}\n')
            f.write(f'Message: {message}\n')

            if isinstance(attributes, dict):
                f.write('\nAdditional Information:\n')
                for key_name, value in attributes.items():
                    f.write(f'  {key_name}: {value}\n')
            elif attributes:
                f.write('\nTraceback:\n')
                f.write(str(attributes).rstrip() + '\n')

            if count == MAX_SAME_ERROR:
                f.write('\n(Cette erreur se répète : les occurrences suivantes ne seront plus écrites.)\n')

            f.write('-'*50 + '\n')

    def log_player_state(self, player):
        """Log player state information (au plus une fois toutes les STATE_LOG_INTERVAL s)"""
        if not self._state_log_due('player'):
            return
        timestamp = datetime.now().strftime('%H:%M:%S')
        with open(self.log_file, 'a', encoding='utf-8') as f:
            f.write(f'\nPLAYER STATE - {timestamp}\n')
            f.write('-'*30 + '\n')
            f.write(f'Position: ({player.x:.2f}, {player.y:.2f})\n')
            f.write(f'Health: {player.health}\n')
            f.write(f'Angle: {player.angle:.2f}\n')

            # Log all health-related attributes
            health_attrs = {
                attr: getattr(player, attr)
                for attr in dir(player)
                if 'health' in attr.lower() and not callable(getattr(player, attr))
            }
            if health_attrs:
                f.write('\nHealth-related attributes:\n')
                for attr, value in health_attrs.items():
                    f.write(f'  {attr}: {value}\n')

            f.write('-'*30 + '\n')

    def log_npc_state(self, npc):
        """Log NPC state information"""
        with open(self.log_file, 'a', encoding='utf-8') as f:
            f.write(f'\nNPC State - {datetime.now().strftime("%H:%M:%S")}\n')
            f.write('-'*30 + '\n')
            f.write(f'NPC Type: {npc.__class__.__name__}\n')
            f.write(f'Position: ({npc.x}, {npc.y})\n')
            # Log all attributes of the NPC
            f.write('Attributes:\n')
            for attr in dir(npc):
                if not attr.startswith('__'):
                    try:
                        value = getattr(npc, attr)
                        if not callable(value):
                            f.write(f'  {attr}: {value}\n')
                    except Exception:
                        f.write(f'  {attr}: <error reading attribute>\n')
            f.write('-'*30 + '\n')

    def log_game_state(self, game_instance):
        """Log general game state (au plus une fois toutes les STATE_LOG_INTERVAL s)"""
        if not self._state_log_due('game'):
            return
        with open(self.log_file, 'a', encoding='utf-8') as f:
            f.write(f'\nGame State - {datetime.now().strftime("%H:%M:%S")}\n')
            f.write('-'*30 + '\n')
            f.write(f'FPS: {game_instance.clock.get_fps():.1f}\n')
            f.write(f'Player Position: ({game_instance.player.x:.2f}, {game_instance.player.y:.2f})\n')
            f.write(f'Current Map: {game_instance.map.current_mission}\n')
            f.write(f'Active NPCs: {len(game_instance.object_handler.npc_list)}\n')
            f.write('-'*30 + '\n')
