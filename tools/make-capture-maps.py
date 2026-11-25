# Builds the greybox maps the capture harness (backlog S6) loads. Run it headless from the project root, with the
# Python plugin switched on for that run only (the project itself does not enable it):
#
#   & "C:\Program Files\Epic Games\UE_5.8\Engine\Binaries\Win64\UnrealEditor-Cmd.exe" "$PWD\Gasp.uproject" `
#       -run=pythonscript -script="$PWD\tools\make-capture-maps.py" -EnablePlugins=PythonScriptPlugin `
#       -unattended -nullrhi -nosplash -nopause -nosound
#
# L_Empty: a 2 km square floor (wide enough to reach the horizon from a standing camera), a 1 m reference cube,
# a low sun, a sky atmosphere and a sky light. Nothing else.
# Re-running replaces the map.

import unreal

MAP_PATH = "/Game/Maps/Capture/L_Empty"


def spawn(actor_class, location, rotation=unreal.Rotator(0.0, 0.0, 0.0), label=None):
    actors = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    actor = actors.spawn_actor_from_class(actor_class, location, rotation)
    if label:
        actor.set_actor_label(label)
    return actor


def make_empty():
    levels = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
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

    plane = unreal.load_asset("/Engine/BasicShapes/Plane")
    cube = unreal.load_asset("/Engine/BasicShapes/Cube")
    material = unreal.load_asset("/Engine/BasicShapes/BasicShapeMaterial")

    # Floor: the engine plane is 1 m square, so scale 2000 makes it 2 km.
    floor = spawn(unreal.StaticMeshActor, unreal.Vector(0.0, 0.0, 0.0), label="Floor")
    floor.static_mesh_component.set_static_mesh(plane)
    floor.static_mesh_component.set_material(0, material)
    floor.set_actor_scale3d(unreal.Vector(2000.0, 2000.0, 1.0))

    # A 1 m cube standing on the floor, so the shot has shape and a shadow.
    block = spawn(unreal.StaticMeshActor, unreal.Vector(0.0, 0.0, 50.0), label="ReferenceCube")
    block.static_mesh_component.set_static_mesh(cube)
    block.static_mesh_component.set_material(0, material)

    # Low sun (pitch -25 degrees) driving the sky atmosphere.
    sun = spawn(unreal.DirectionalLight, unreal.Vector(0.0, 0.0, 500.0), unreal.Rotator(0.0, -25.0, 130.0), label="Sun")
    sun.light_component.set_editor_property("atmosphere_sun_light", True)
    sun.light_component.set_editor_property("mobility", unreal.ComponentMobility.MOVABLE)

    spawn(unreal.SkyAtmosphere, unreal.Vector(0.0, 0.0, 0.0), label="SkyAtmosphere")

    sky_light = spawn(unreal.SkyLight, unreal.Vector(0.0, 0.0, 300.0), label="SkyLight")
    sky_light.light_component.set_editor_property("mobility", unreal.ComponentMobility.MOVABLE)
    sky_light.light_component.set_editor_property("real_time_capture", True)

    if not levels.save_current_level():
        raise RuntimeError("could not save " + MAP_PATH)
    unreal.log("GaspCaptureMaps: saved " + MAP_PATH)


make_empty()
