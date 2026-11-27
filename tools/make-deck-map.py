# Builds L_Deck, the greybox map for walking and flying the rig (backlogs F5 and F11), and the sky's cloud material.
# Run it headless from the project root, with the Python plugin switched on for that run only (the project itself does
# not enable it), after building the editor target:
#
#   & "C:\Program Files\Epic Games\UE_5.8\Engine\Binaries\Win64\UnrealEditor-Cmd.exe" "$PWD\Gasp.uproject" `
#       -run=pythonscript -script="$PWD\tools\make-deck-map.py" -EnablePlugins=PythonScriptPlugin `
#       -unattended -nullrhi -nosplash -nopause -nosound
#
# M_GaspSkyLayer (/Game/Sky): the cloud material AGaspSky puts on its planes. Translucent, unlit, two-sided, fogged per
# pixel (the planes are 600 km wide, so per-vertex fog would fog them whole). Parameters: Colour (emissive), Opacity,
# NoiseScale (cm) and NoiseAmount (0-1), which thin and darken the plane in wavy east-west bands made from a few sines
# (a small custom-HLSL node, about 20 instructions). No textures. F18 adds Drift (cm, the bands' east-west offset: the
# sky moves it by the wind shear between each deck and the viewer), EdgeFade (0 off; above 0 the plane fades out
# towards a round edge, for the small cloud wisps near the rig) and NearFade (cm, 0 off: the plane fades out within
# NearFade to 2 x NearFade of the camera, so a wisp never fills the screen).
#
# -script="...make-deck-map.py --material-only" rebuilds the material and leaves L_Deck alone.
#
# L_Deck: one GaspRig 3 km up (its deck, railings, cabin and motion all come from C++), a player start on the deck
# 4 m aft of the middle facing the bow, and one GaspSky at the origin (the sun, sky, sky light, fog, exposure, and the
# cloud decks and the deep, all placed from the atmosphere model in C++). The world settings' game mode is
# GaspPlayGameMode, which spawns the first-person player.
# Re-running replaces both.

import sys

import unreal

MAP_PATH = "/Game/Maps/L_Deck"
MATERIAL_DIR = "/Game/Sky"
MATERIAL_NAME = "M_GaspSkyLayer"
RIG_HEIGHT_CM = 300000.0  # 3 km above the world origin: game altitude 0, the 1 bar level (F8, Sim/GaspWorldAltitude.h)


def spawn(actor_class, location, rotation=unreal.Rotator(0.0, 0.0, 0.0), label=None):
    actors = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    actor = actors.spawn_actor_from_class(actor_class, location, rotation)
    if actor is None:
        raise RuntimeError("could not spawn " + str(actor_class))
    if label:
        actor.set_actor_label(label)
    return actor


def make_sky_material():
    path = MATERIAL_DIR + "/" + MATERIAL_NAME
    mel = unreal.MaterialEditingLibrary
    if unreal.EditorAssetLibrary.does_asset_exist(path):
        material = unreal.EditorAssetLibrary.load_asset(path)
        mel.delete_all_material_expressions(material)
    else:
        tools = unreal.AssetToolsHelpers.get_asset_tools()
        material = tools.create_asset(MATERIAL_NAME, MATERIAL_DIR, unreal.Material, unreal.MaterialFactoryNew())
    if material is None:
        raise RuntimeError("could not make " + path)

    material.set_editor_property("blend_mode", unreal.BlendMode.BLEND_TRANSLUCENT)
    material.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_UNLIT)
    material.set_editor_property("two_sided", True)
    material.set_editor_property("compute_fog_per_pixel", True)
    # F18: the wisps round the rig are one instanced mesh.
    material.set_editor_property("used_with_instanced_static_meshes", True)

    def expression(cls, x, y):
        return mel.create_material_expression(material, cls, x, y)

    def scalar(name, value, x, y):
        node = expression(unreal.MaterialExpressionScalarParameter, x, y)
        node.set_editor_property("parameter_name", name)
        node.set_editor_property("default_value", value)
        return node

    def connect(source, output, target, target_input):
        if not mel.connect_material_expressions(source, output, target, target_input):
            raise RuntimeError("could not connect %s to %s.%s" % (source.get_name(), target.get_name(), target_input))

    colour = expression(unreal.MaterialExpressionVectorParameter, -700, -200)
    colour.set_editor_property("parameter_name", "Colour")
    colour.set_editor_property("default_value", unreal.LinearColor(0.8, 0.75, 0.62, 1.0))
    opacity = scalar("Opacity", 0.5, -700, 100)
    noise_scale = scalar("NoiseScale", 60000.0, -1300, 300)
    noise_amount = scalar("NoiseAmount", 0.7, -700, 450)
    edge_fade = scalar("EdgeFade", 0.0, -1300, 600)
    near_fade = scalar("NearFade", 0.0, -1300, 700)
    drift = expression(unreal.MaterialExpressionVectorParameter, -1300, 450)
    drift.set_editor_property("parameter_name", "Drift")
    drift.set_editor_property("default_value", unreal.LinearColor(0.0, 0.0, 0.0, 0.0))

    # Bands: wavy east-west stripes (the way the zonal winds blow) from a few sines of world X and Y, in [0, 1].
    # Pure arithmetic, about 20 instructions: no textures.
    position = expression(unreal.MaterialExpressionWorldPosition, -1300, 150)
    bands = expression(unreal.MaterialExpressionCustom, -1000, 200)
    bands.set_editor_property("output_type", unreal.CustomMaterialOutputType.CMOT_FLOAT1)
    bands.set_editor_property("description", "GaspCloudBands")
    custom_inputs = []
    for name in ("P", "S", "D"):
        custom_input = unreal.CustomInput()
        custom_input.set_editor_property("input_name", name)
        custom_inputs.append(custom_input)
    bands.set_editor_property("inputs", custom_inputs)
    bands.set_editor_property("code", "\n".join([
        "float2 q = (float2(P.xy) - D.xy) / S;",
        "float wave = sin(q.x * 0.21 + 1.9 * sin(q.y * 0.29));",
        "float broad = sin(q.y + 0.9 * sin(q.x * 0.13) + 0.6 * wave);",
        "float fine = sin(q.y * 2.9 + 1.4 * sin(q.x * 0.37 + q.y * 0.5));",
        "return saturate(0.5 + 0.35 * broad + 0.2 * fine);",
    ]))
    connect(position, "", bands, "P")
    connect(noise_scale, "", bands, "S")
    connect(drift, "", bands, "D")

    # F18: the fade, 1 everywhere unless EdgeFade or NearFade is set (UV is the plane's own 0-1 square).
    uv = expression(unreal.MaterialExpressionTextureCoordinate, -1300, 800)
    camera = expression(unreal.MaterialExpressionCameraPositionWS, -1300, 900)
    fade = expression(unreal.MaterialExpressionCustom, -1000, 700)
    fade.set_editor_property("output_type", unreal.CustomMaterialOutputType.CMOT_FLOAT1)
    fade.set_editor_property("description", "GaspCloudFade")
    fade_inputs = []
    for name in ("UV", "E", "P", "C", "N"):
        custom_input = unreal.CustomInput()
        custom_input.set_editor_property("input_name", name)
        fade_inputs.append(custom_input)
    fade.set_editor_property("inputs", fade_inputs)
    fade.set_editor_property("code", "\n".join([
        "float a = 1.0;",
        "if (E > 0.0) { float r = saturate((1.0 - length(float2(UV.xy) - 0.5) * 2.0) / E); a = r * r; }",
        "if (N > 0.0) { a *= saturate(length(float3(P) - float3(C)) / N - 1.0); }",
        "return a;",
    ]))
    connect(uv, "", fade, "UV")
    connect(edge_fade, "", fade, "E")
    connect(position, "", fade, "P")
    connect(camera, "", fade, "C")
    connect(near_fade, "", fade, "N")

    # Shade = 1 - NoiseAmount x bands: thins and darkens the plane in stripes.
    patch = expression(unreal.MaterialExpressionMultiply, -500, 350)
    connect(noise_amount, "", patch, "A")
    connect(bands, "", patch, "B")
    shade = expression(unreal.MaterialExpressionOneMinus, -350, 350)
    connect(patch, "", shade, "")

    emissive = expression(unreal.MaterialExpressionMultiply, -200, -150)
    connect(colour, "", emissive, "A")
    connect(shade, "", emissive, "B")
    shaded = expression(unreal.MaterialExpressionMultiply, -350, 150)
    connect(opacity, "", shaded, "A")
    connect(shade, "", shaded, "B")
    alpha = expression(unreal.MaterialExpressionMultiply, -200, 150)
    connect(shaded, "", alpha, "A")
    connect(fade, "", alpha, "B")

    mel.connect_material_property(emissive, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)
    mel.connect_material_property(alpha, "", unreal.MaterialProperty.MP_OPACITY)

    mel.recompile_material(material)
    if not unreal.EditorAssetLibrary.save_loaded_asset(material, False):
        raise RuntimeError("could not save " + path)
    unreal.log("GaspDeckMap: saved " + path)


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
    sky_class = unreal.load_class(None, "/Script/Gasp.GaspSky")
    mode_class = unreal.load_class(None, "/Script/Gasp.GaspPlayGameMode")
    if rig_class is None or sky_class is None or mode_class is None:
        raise RuntimeError("Gasp classes not found: build the editor target first")

    world = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).get_editor_world()
    world.get_world_settings().set_editor_property("default_game_mode", mode_class)

    spawn(rig_class, unreal.Vector(0.0, 0.0, RIG_HEIGHT_CM), label="Rig")

    # Player start: capsule centre about 1 m above the deck, 4 m aft of the middle, facing the bow (+X).
    spawn(unreal.PlayerStart, unreal.Vector(-400.0, 0.0, RIG_HEIGHT_CM + 100.0), label="PlayerStart")

    # The whole sky: sun, sky atmosphere, sky light, fog, exposure, cloud decks and the deep (F11, Play/Sky/GaspSky.h).
    spawn(sky_class, unreal.Vector(0.0, 0.0, 0.0), label="Sky")

    if not levels.save_current_level():
        raise RuntimeError("could not save " + MAP_PATH)
    unreal.log("GaspDeckMap: saved " + MAP_PATH)


make_sky_material()
if "--material-only" not in " ".join(sys.argv):
    make_deck()
