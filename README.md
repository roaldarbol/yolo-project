# YOLO Template

This repository is for getting started with a YOLO project. It has the required dependencies with *pixi*, *uv* and *nushell* scripts for moving labelled frames to the right places. We use the *label-studio* and * ultralytics* Python packages.

1. Run `pixi run extract-frames <path> --n-frames <n>` to extract frames from videos, which creates a folder named `yolo-project` that contains all the information/structure needed for training a YOLO model.
2. Run `uvx label-studio` to open Label Studio and start labelling frames
3. In Label Studio, once frames are labelled, export the frames for YOLO. Export to the base of the repository
4. Unzip the exported folder
5. Run `pixi run organise <exported-folder-name>` to move all the labels into the correct folders
6. Delete the exported folders.
7. Train model (with a to-be-created Python script)