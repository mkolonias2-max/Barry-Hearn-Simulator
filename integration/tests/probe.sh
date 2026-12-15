#!/usr/bin/env bash
set -euo pipefail
workspace="$RUNNER_TEMP/host/launcher"
java="$workspace/src/main/java/com/mkolonias/snooker"
cp integration/tests/ReplayProbe.java "$java/"
sed -i 's/com.unity3d.player.UnityPlayerActivity/com.mkolonias.snooker.ReplayProbe/g' \
   "$java/TableBridge.java" "$RUNNER_TEMP/host/unityLibrary/src/main/AndroidManifest.xml"
# Use a test scene only on the emulator, without changing production scripts.
cp integration/tests/probe.gd "$workspace/tableAssets/probe.gd"
cat > "$workspace/tableAssets/Probe.tscn" <<'SCENE'
[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://probe.gd" id="1"]
[node name="Probe" type="Node"]
script = ExtResource("1")
SCENE
printf '[application]\nrun/main_scene="res://Probe.tscn"\n' > "$workspace/tableAssets/override.cfg"
