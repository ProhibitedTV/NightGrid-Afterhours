# Measured named staff badge review

The actual socket survey at df3bdb4 retained the four tracked GLB hashes and six joints per actor (Spine, Spine1, Spine2, Hips, LeftHand, RightHand). All four expose Spine2 through both Idle and Walk. The new native-only reviewer reuses the original four 240x340 printed badge textures. It tests nine possible chest offsets on the positive-X side of that measured socket; candidate card dimensions are 54 x 76.5 x 2 mm. Each position needs nine garment-front ray intersections at each of eight animation poses, with a fixed back clearance between 2 and 18 mm. Non-garment foreground surfaces, gaps and insufficient evidence reject the candidate. This is a sampled fit, not continuous collision proof or final art approval.

Godot's MeshInstance3D.bake_mesh_from_current_skeleton_pose snapshots actual animated mesh geometry and can stall the renderer; used only in this explicit native review, never in gameplay. The reviewer mounts a real card with the existing role texture through BoneAttachment3D only if the sampled gate succeeds, then retains Idle and Walk closeups at all eight phases and checks attachment translation, orientation and scale. The four exact model SHA-256 pins from the retained motion survey gate the review; changed source models require a new survey. Nothing is written into runtime asset folders. If the candidate blocks, inspect surface/material evidence and native framing instead of guessing. No radio or tablet is mounted without a role-appropriate hand clip and fit.

After the frozen lighting campaign, from a clean integrated checkout with the installed native Godot 4.7.2 console executable, run:

    godot --path . --script res://tools/qa/review_synaxis_role_badges.gd -- Z:/NightGrid-Afterhours/Visual/Evidence/synaxis-badge-review-001

Use a new external directory and native Forward+. No command is authorized for tonight's frozen campaign itself. CI tests synthetic clearance/occluder witnesses and parses the native script only. No new source mesh, approved atlas, lighting receiver, collision or character choreography is changed.
