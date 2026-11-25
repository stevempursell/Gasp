# Builds L_Deck, the greybox map for walking the rig (backlog F5). Run it headless from the project root, with the
# Python plugin switched on for that run only (the project itself does not enable it):
#
#   & "C:\Program Files\Epic Games\UE_5.8\Engine\Binaries\Win64\UnrealEditor-Cmd.exe" "$PWD\Gasp.uproject" `
#       -run=pythonscript -script="$PWD\tools\make-deck-map.py" -EnablePlugins=PythonScriptPlugin `
#       -unattended -nullrhi -nosplash -nopause -nosound
#
# L_Deck: one GaspRig 3 km up (its deck, railings, cabin and motion all come from C++), a player start on the deck
# 4 m aft of the middle facing the bow, a low sun, a sky atmosphere with a pale, gas-giant-coloured ground far below,
# and a sky light. The world settings' game mode is GaspPlayGameMode, which spawns the first-person player.
# Re-running replaces the map.

import unreal

MAP_PATH = "/Game/Maps/L_Deck"
RIG_HEIGHT_CM = 300000.0  # 3 km above the sky atmosphere's ground: game altitude 0, the 1 bar level (F8, Sim/GaspWorldAltitude.h)


def spawn(actor_class, location, rotation=unreal.Rotator(0.0, 0.0, 0.0), label=None):
    actors = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    actor = actors.spawn_actor_from_class(actor_class, location, rotation)
    if actor is None:
        raise RuntimeError("could not spawn " + str(actor_class))
    if label:
        actor.set_actor_label(label)
    return actor


def open_clean(levels):
    if unreal.EditorAssetLibrary.does_asset_exist(MAP_PATH):
        # Re-running: open the map and clear it out (deleting and re-creating it fails in a commandlet).
        if not levels.load_level(MAP_PATH):
            raise RuntimeError("could not open " + MAP_PATH)
        actors = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
        for actor in actors.get_all_level_actors():
            if not isinstance(actor, (unreal.WorldSettings, unreal.Brush)):
                actors.destroy_actor(actor)
    elif not levels.new_level(MAP_PATH):
        raise RuntimeError("could not create " + MAP_PATH)


def make_deck():
    levels = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    open_clean(levels)

    rig_class = unreal.load_class(None, "/Script/Gasp.GaspRig")
    mode_class = unreal.load_class(None, "/Script/Gasp.GaspPlayGameMode")
    if rig_class is None or mode_class is None:
        raise RuntimeError("Gasp classes not found: build the editor target first")

    world = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).get_editor_world()
    world.get_world_settings().set_editor_property("default_game_mode", mode_class)

    spawn(rig_class, unreal.Vector(0.0, 0.0, RIG_HEIGHT_CM), label="Rig")

    # Player start: capsule centre about 1 m above the deck, 4 m aft of the middle, facing the bow (+X).
    spawn(unreal.PlayerStart, unreal.Vector(-400.0, 0.0, RIG_HEIGHT_CM + 100.0), label="PlayerStart")

    # Low sun off the starboard bow.
    sun = spawn(unreal.DirectionalLight, unreal.Vector(0.0, 0.0, RIG_HEIGHT_CM + 1000.0), unreal.Rotator(0.0, -20.0, 35.0), label="Sun")
    sun.light_component.set_editor_property("atmosphere_sun_light", True)
    sun.light_component.set_editor_property("mobility", unreal.ComponentMobility.MOVABLE)

    sky = spawn(unreal.SkyAtmosphere, unreal.Vector(0.0, 0.0, 0.0), label="SkyAtmosphere")
    # A pale tan "ground" far below stands in for the cloud tops until F11's sky.
    sky.sky_atmosphere_component.set_editor_property("ground_albedo", unreal.Color(r=190, g=165, b=125, a=255))

    sky_light = spawn(unreal.SkyLight, unreal.Vector(0.0, 0.0, RIG_HEIGHT_CM + 500.0), label="SkyLight")
    sky_light.light_component.set_editor_property("mobility", unreal.ComponentMobility.MOVABLE)
    sky_light.light_component.set_editor_property("real_time_capture", True)

    if not levels.save_current_level():
        raise RuntimeError("could not save " + MAP_PATH)
    unreal.log("GaspDeckMap: saved " + MAP_PATH)


make_deck()
