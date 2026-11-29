# Native title-screen publication

The README hero must be a genuine, reviewed game framebuffer, not an old alley screenshot, promotional concept art, or software-rendered substitute. Keep the full-width night shot directly below the project heading and link the other three states and capture manifest.

1. Fetch and use a clean checkout of the accepted game source. Use the installed Godot 4.7.2 console executable. Generate radio resources and import the project normally.
2. Set `NIGHTGRID_SOURCE_REVISION` to the exact Git HEAD and `NIGHTGRID_TITLE_CAPTURE_DIR` to a fresh absolute directory outside the checkout. Clear `NIGHTGRID_TITLE_CAPTURE_SHOT`.
3. Run `godot --path . --rendering-method forward_plus --rendering-driver vulkan --resolution 1920x1080 --script res://tools/capture_title_gallery.gd`. No software-capture argument.
4. Run `python tools/check_title_gallery.py <folder> --revision <full-sha> --native-3060`. Review all four PNGs for composition, readable menu, correct car and lighting. This is not a frame-time benchmark.
5. Run `python tools/publish_title_gallery.py <folder> --revision <full-sha> --visual-reviewed` on a clean publication branch with matching game source. It copies the original files and manifest, verifies them again and moves the hero immediately after the README heading. It does not commit or push. The exact twelve generated MBPD radio WAVs and their untracked import sidecars are allowed; modified tracked files or any other untracked game source still block publication.
6. Review the diff, commit README.md and docs/screenshots/title together, then open or update a PR for review. Never replace a reviewed native hero with a software capture. Recapture if game source changes before publication.

The native publisher does not approve #708, #709 or #712; those have independent visual and performance acceptance.
