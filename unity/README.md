# Unity World Integration

This folder contains the Unity-side scaffold for the embedded 3D world.

## What to create in Unity

- `MainMapScene`
- `StadiumScene`
- `WorldBridge` GameObject in `MainMapScene`
- A camera rig with `WorldMapCameraController`
- Building GameObjects with `WorldBuildingInteractable`
- A world-space UI bubble with `WorldSelectionBubble`

## Editor bootstrap

After opening the Unity project, run:

- `Athletics -> Bootstrap World`

This will generate:

- `Assets/Scenes/MainMapScene.unity`
- `Assets/Scenes/StadiumScene.unity`
- `Assets/Scenes/LabOverlay.unity`
- `Assets/Scenes/ShopOverlay.unity`
- `Assets/Scenes/MuseumOverlay.unity`

It also places the core controller objects into each scene so you only need to swap placeholders with your real 3D assets and UI prefabs.

## Flutter bridge

The Flutter app opens Unity through `flutter_unity_widget` and listens for JSON messages such as:

- `{"type":"zone_selected","zone":"lab"}`
- `{"type":"open_zone","zone":"museum"}`
- `{"type":"open_stadium"}`
- `{"type":"close_world"}`

## Notes

- The scripts here are intentionally small and modular so they can be dropped into a Unity project exported as a Library.
- The Unity project itself is not stored in this repo yet, only the bridge scaffold is.
- The generated scenes are a scaffold, not final art. Replace the placeholder geometry with your modeled campus, stadium, lab, shop, museum and runner assets.
