import pygame as pg
import math
from settings import *
import traceback

class RayCasting:
    def __init__(self, game):
        self.game = game
        self.ray_casting_result = []
        self.objects_to_render = []
        self.textures = self.game.object_renderer.wall_textures

    def get_objects_to_render(self):
        try:
            self.objects_to_render = []
            for ray, values in enumerate(self.ray_casting_result):
                depth, proj_height, texture, offset = values
                
                # Limite la hauteur maximale de projection pour éviter les problèmes de mémoire
                if proj_height > HEIGHT * 5:
                    proj_height = HEIGHT * 5
                
                # Convert offset to integer for subsurface (avec vérification)
                offset_x = int(offset * (TEXTURE_SIZE - SCALE))
                offset_x = max(0, min(offset_x, TEXTURE_SIZE - SCALE - 1))  # Limiter l'offset
                
                if proj_height < HEIGHT:
                    # Mur normal
                    try:
                        wall_column = self.textures[texture].subsurface(
                            offset_x, 0, SCALE, TEXTURE_SIZE
                        )
                        wall_column = pg.transform.scale(wall_column, (SCALE, int(proj_height)))
                    except Exception as e:
                        # Texture de fallback en cas d'erreur
                        wall_column = pg.Surface((SCALE, int(proj_height)))
                        wall_column.fill((128, 128, 128))  # Gris en fallback
                    
                    wall_pos = (ray * SCALE, HALF_HEIGHT - proj_height // 2)
                else:
                    # Mur très proche (occupe tout l'écran en hauteur)
                    try:
                        texture_height = min(TEXTURE_SIZE, TEXTURE_SIZE * HEIGHT / proj_height)
                        
                        # Éviter les valeurs négatives ou trop grandes
                        start_y = HALF_TEXTURE_SIZE - int(texture_height // 2)
                        start_y = max(0, min(start_y, TEXTURE_SIZE - 1))
                        
                        # Assurer texture_height valide
                        texture_height = min(texture_height, TEXTURE_SIZE - start_y)
                        
                        wall_column = self.textures[texture].subsurface(
                            offset_x, start_y, SCALE, int(texture_height)
                        )
                        wall_column = pg.transform.scale(wall_column, (SCALE, HEIGHT))
                    except Exception as e:
                        # Texture de fallback en cas d'erreur
                        wall_column = pg.Surface((SCALE, HEIGHT))
                        wall_column.fill((128, 128, 128))  # Gris en fallback
                        
                    wall_pos = (ray * SCALE, 0)
                
                self.objects_to_render.append((depth, wall_column, wall_pos))
        except Exception as e:
            self.game.error_logger.log_error(
                "Ray Casting Render Error", 
                str(e), 
                "RayCasting.get_objects_to_render", 
                traceback.format_exc()
            )

    def ray_cast(self):
        try:
            self.ray_casting_result = []
            texture_vert, texture_hor = 1, 1
            ox, oy = self.game.player.pos
            x_map, y_map = self.game.player.map_pos
            
            # Angles for casting rays
            ray_angle = self.game.player.angle - HALF_FOV + 0.0001
            
            for ray in range(NUM_RAYS):
                sin_a = math.sin(ray_angle)
                cos_a = math.cos(ray_angle)
                sin_a = 0.000001 if abs(sin_a) < 0.000001 else sin_a  # Éviter division par zéro
                cos_a = 0.000001 if abs(cos_a) < 0.000001 else cos_a
                
                # Horizontals
                y_hor, dy = (y_map + 1, 1) if sin_a > 0 else (y_map - 1e-6, -1)
                depth_hor = (y_hor - oy) / sin_a
                x_hor = ox + depth_hor * cos_a
                delta_depth = dy / sin_a
                dx = delta_depth * cos_a
                
                for i in range(MAX_DEPTH):
                    tile_hor = int(x_hor), int(y_hor)
                    if tile_hor in self.game.map.world_map:
                        texture_hor = self.game.map.world_map[tile_hor]
                        break
                    x_hor += dx
                    y_hor += dy
                    depth_hor += delta_depth
                
                # Verticals
                x_vert, dx = (x_map + 1, 1) if cos_a > 0 else (x_map - 1e-6, -1)
                depth_vert = (x_vert - ox) / cos_a
                y_vert = oy + depth_vert * sin_a
                delta_depth = dx / cos_a
                dy = delta_depth * sin_a
                
                for i in range(MAX_DEPTH):
                    tile_vert = int(x_vert), int(y_vert)
                    if tile_vert in self.game.map.world_map:
                        texture_vert = self.game.map.world_map[tile_vert]
                        break
                    x_vert += dx
                    y_vert += dy
                    depth_vert += delta_depth
                
                # Compare depths
                if depth_vert < depth_hor:
                    depth, texture = depth_vert, texture_vert
                    y_vert %= 1
                    offset = y_vert if cos_a > 0 else (1 - y_vert)
                else:
                    depth, texture = depth_hor, texture_hor
                    x_hor %= 1
                    offset = (1 - x_hor) if sin_a > 0 else x_hor
                
                # Remove fishbowl effect
                depth *= math.cos(self.game.player.angle - ray_angle)
                depth = max(0.00001, depth)  # Éviter les valeurs négatives ou nulles
                
                # Projection
                proj_height = min(int(SCREEN_DIST / depth), 15 * HEIGHT)  # Limiter la hauteur max
                
                # Ray casting result
                self.ray_casting_result.append((depth, proj_height, texture, offset))
                
                # Next ray
                ray_angle += DELTA_ANGLE
        except Exception as e:
            self.game.error_logger.log_error(
                "Ray Casting Error", str(e), "RayCasting.ray_cast", traceback.format_exc()
            )

    def update(self):
        try:
            self.ray_cast()
            self.get_objects_to_render()
        except Exception as e:
            self.game.error_logger.log_error(
                "Ray Casting Update Error", str(e), "RayCasting.update", traceback.format_exc()
            )


def has_line_of_sight(world_map, x0, y0, x1, y1):
    """Vrai si aucun mur ne coupe le segment (x0, y0) -> (x1, y1).

    Parcourt une par une les cases de la grille traversées par le segment
    (algorithme DDA, le même principe que les rayons du rendu) et s'arrête
    au premier mur rencontré.
    """
    map_x, map_y = int(x0), int(y0)
    end_x, end_y = int(x1), int(y1)
    dx, dy = x1 - x0, y1 - y0
    step_x = 1 if dx > 0 else -1
    step_y = 1 if dy > 0 else -1

    # t = position le long du segment (0 = départ, 1 = arrivée).
    # t_delta : longueur en t pour traverser une case entière.
    # t_max   : valeur de t à la prochaine frontière de case.
    if dx:
        t_delta_x = abs(1 / dx)
        t_max_x = ((map_x + 1 - x0) if dx > 0 else (x0 - map_x)) * t_delta_x
    else:
        t_delta_x = t_max_x = math.inf
    if dy:
        t_delta_y = abs(1 / dy)
        t_max_y = ((map_y + 1 - y0) if dy > 0 else (y0 - map_y)) * t_delta_y
    else:
        t_delta_y = t_max_y = math.inf

    while (map_x, map_y) != (end_x, end_y):
        if min(t_max_x, t_max_y) > 1:
            break  # On a dépassé l'arrivée sans croiser de mur
        if t_max_x < t_max_y:
            map_x += step_x
            t_max_x += t_delta_x
        else:
            map_y += step_y
            t_max_y += t_delta_y
        if (map_x, map_y) != (end_x, end_y) and (map_x, map_y) in world_map:
            return False
    return True
