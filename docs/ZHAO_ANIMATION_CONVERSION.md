# Zhao Unity animation conversion status

## Initial investigation (before native-resource integration)

The supplied Drive ZIP was inspected in GitHub Actions run 51133743510. It
contains 62 Unity YAML `.anim` clips. A streaming extractor in
`tools/convert_unity_curves.py` was tested on all 62 in run 51134350005; it
produced intermediate gzip JSON with transform key values and paths, not Godot
Animation resources. The intermediate output is deliberately not retained in
Git; reproduce it by downloading the supplied archive and running the tool.

Important limitations before using these curves:

* Unity and Godot coordinate systems and the imported FBX bone-local basis must
  be reconciled and checked against the actual rig, including root transforms.
* The extractor preserves sampled transform key values, but does not preserve
  Unity's tangent/weight interpolation, animation events, float curves, or
  other Unity data. It is not yet a lossless converter.
* At that investigation stage no clip had yet been wired into gameplay. See the later integration status below.

The launcher's default manifest is `releases/latest/download/version.json`.
At inspection, the latest non-prerelease release was `demo-v0.5.45`. The
web-only v0.5.46 prerelease therefore does not publish an update to the phone
launcher. Before any future release, test the mounted PCKs, publish a new
non-prerelease release with a new manifest and package hashes, verify the
latest manifest and package downloads anonymously, and distinguish that from
an actual physical-device test. The compatible launcher APK is reused by the
release workflow; it does not itself contain these content packs.

## Native resources and rig validation

Sixteen requested clips were converted into Godot Animation resources with
linear interpolation. CRC32 recovers hashed paths using named paths in the
same archive. The imported FBX basis requires an X reflection (position x
negated; quaternion y and z negated), verified with idle and attack pose
screenshots. Runtime playback removes horizontal root displacement because
the CharacterBody controls world movement; source resources retain the keys.
The real pose, mounted-pack, and browser checks run in GitHub Actions.
